import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the preference questionnaire and preference-tag routes under `api/play/*`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 19). Each test drives the real
/// `PlayExperienceService` through a recording transport and pins the HTTP method, the query/body
/// parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60PlayPreferenceContractTests: XCTestCase {
    private final class PreferenceRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let preferenceBase = URL(string: "https://play.test/")!

    private func preferenceService(_ t: PreferenceRecorder) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: preferenceBase), transport: t,
                              enabled: [.reads, .preference, .tags])
    }

    private func preferenceEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func preferenceQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func preferenceQueryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first { $0.name == key }?.value
    }

    private func preferenceJSON(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    private func preferenceWire(_ json: String) throws -> PlayWireValue {
        try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
    }

    private func preferenceOwner() throws -> PlayExperienceSession {
        try PlayExperienceSession(accountID: 23, epoch: 2, namespace: "k60-preference", token: "test-token")
    }

    // MARK: GET /api/play/preference/{nodeId}

    func testPreferenceIsGetOnNodePathWithScopeAndDecodesStepsAndInheritedTags() async throws {
        let t = PreferenceRecorder()
        t.reply = preferenceEnvelope(#"{"nodeId":701,"steps":[{"key":"PACE","type":"single","title":"How do you like to walk?","options":[{"key":"SLOW","text":"Slow, look at everything"},{"key":"FAST","text":"Fast, see more stops"}]},{"key":"DROP","type":"discard","title":"Which one would you skip?","options":[{"key":"FOOD","text":"Street food"},{"key":"SHOP","text":"Old shops"},{"key":"TEMPLE","text":"Temples"}]}],"inheritedTags":[{"id":81,"tagCode":"WALKER","tagValue":"Slow walker","status":1}]}"#)
        let questionnaire = try await preferenceService(t).preference(scope: .activity(55), nodeID: 701, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/preference/701")
        XCTAssertEqual(preferenceQueryNames(request), ["activityId"])
        XCTAssertEqual(preferenceQueryValue(request, "activityId"), "55")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(questionnaire.nodeID, 701)
        XCTAssertEqual(questionnaire.steps.map(\.id), ["PACE", "DROP"])
        XCTAssertEqual(questionnaire.steps.map(\.type), ["single", "discard"])
        XCTAssertEqual(questionnaire.steps.first?.title, "How do you like to walk?")
        XCTAssertEqual(questionnaire.steps.last?.options.map(\.id), ["FOOD", "SHOP", "TEMPLE"])
        XCTAssertEqual(questionnaire.steps.first?.options.first?.text, "Slow, look at everything")
        XCTAssertEqual(questionnaire.inheritedTags.map(\.id), [81])
        XCTAssertEqual(questionnaire.inheritedTags.first?.code, "WALKER")
        XCTAssertEqual(questionnaire.inheritedTags.first?.value, "Slow walker")
        XCTAssertEqual(questionnaire.inheritedTags.first?.status, 1)
    }

    // MARK: POST /api/play/preference/{nodeId}/submit

    func testPreferenceSubmitIsJSONPostWithScopeChoicesAndRouteAdvanceAndDecodesEvaluation() async throws {
        let t = PreferenceRecorder()
        t.reply = preferenceEnvelope(#"{"needsTiebreak":false,"evaluation":{"resultCode":"SLOW_WALKER","title":"You take your time","body":"You notice the carved lintels most people miss."},"progress":{"nodeId":701,"done":true},"pendingTag":{"id":82,"tagCode":"PACE","tagValue":"Slow walker","status":0},"tagDisclosure":{"purpose":"Suggest routes that fit your pace","recipientLabel":"Route host"},"availableTagValues":["Slow walker","Fast walker"]}"#)
        let review = PlayPreferenceReview(choices: ["PACE": "SLOW", "DROP": "SHOP"], reusedTagCode: nil,
                                          advance: try PlayRouteAdvance(actionID: "pref-route-701", expectedVersion: 4),
                                          session: try preferenceOwner(), generation: 1)
        let submission = try await preferenceService(t).submitPreference(scope: .topic(12), nodeID: 701, review: review, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/preference/701/submit")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertTrue(preferenceQueryNames(request).isEmpty)
        let body = preferenceJSON(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "choices", "routeActionId", "expectedRouteVersion"])
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(body["choices"] as? [String: String], ["PACE": "SLOW", "DROP": "SHOP"])
        XCTAssertEqual(body["routeActionId"] as? String, "pref-route-701")
        XCTAssertEqual(body["expectedRouteVersion"] as? Int, 4)
        XCTAssertFalse(submission.needsTiebreak)
        XCTAssertNil(submission.tiebreak)
        XCTAssertEqual(submission.evaluation["resultCode"].text, "SLOW_WALKER")
        XCTAssertEqual(submission.evaluation["title"].text, "You take your time")
        XCTAssertEqual(submission.progress["nodeId"].tolerantInteger, 701)
        XCTAssertEqual(submission.pendingTag?.id, 82)
        XCTAssertEqual(submission.pendingTag?.value, "Slow walker")
        XCTAssertEqual(submission.availableTagValues, ["Slow walker", "Fast walker"])
        XCTAssertTrue(submission.canDiscloseTag)
    }

    func testPreferenceSubmitWithReusedTagSendsReuseCodeAndNoChoices() async throws {
        let t = PreferenceRecorder()
        t.reply = preferenceEnvelope(#"{"needsTiebreak":true,"tiebreak":{"key":"TIE","type":"single","title":"One more: rain or sun?","options":[{"key":"RAIN","text":"Rain"},{"key":"SUN","text":"Sun"}]}}"#)
        let review = PlayPreferenceReview(choices: [:], reusedTagCode: "WALKER", advance: nil, session: try preferenceOwner(), generation: 1)
        let submission = try await preferenceService(t).submitPreference(scope: .activity(55), nodeID: 701, review: review, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        let body = preferenceJSON(request)
        XCTAssertEqual(Set(body.keys), ["activityId", "choices", "reuseTagCode"])
        XCTAssertEqual(body["reuseTagCode"] as? String, "WALKER")
        XCTAssertEqual((body["choices"] as? [String: Any])?.count, 0)
        XCTAssertTrue(submission.needsTiebreak)
        XCTAssertEqual(submission.tiebreak?.id, "TIE")
        XCTAssertEqual(submission.tiebreak?.options.map(\.id), ["RAIN", "SUN"])
    }

    // MARK: POST /api/play/tag/{tagId}/confirm and /correct

    func testTagConfirmIsPostWithoutBodyOnTagPathAndRequiresConfirmedStatus() async throws {
        let t = PreferenceRecorder()
        t.reply = preferenceEnvelope(#"{"id":82,"tagCode":"PACE","tagValue":"Slow walker","status":1}"#)
        let tag = try PlayPreferenceTag(preferenceWire(#"{"id":82,"tagCode":"PACE","tagValue":"Slow walker","status":0}"#))
        let confirmed = try await preferenceService(t).writePreferenceTag(tag, correctedValue: nil, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/tag/82/confirm")
        XCTAssertNil(request.httpBody)
        XCTAssertTrue(preferenceQueryNames(request).isEmpty)
        XCTAssertEqual(confirmed.id, 82)
        XCTAssertEqual(confirmed.code, "PACE")
        XCTAssertEqual(confirmed.value, "Slow walker")
        XCTAssertEqual(confirmed.status, 1)
    }

    func testTagCorrectIsJSONPostWithTagValueOnTagPathAndKeepsCorrectedValue() async throws {
        let t = PreferenceRecorder()
        t.reply = preferenceEnvelope(#"{"id":82,"tagCode":"PACE","tagValue":"Fast walker","status":1}"#)
        let tag = try PlayPreferenceTag(preferenceWire(#"{"id":82,"tagCode":"PACE","tagValue":"Slow walker","status":0}"#))
        let corrected = try await preferenceService(t).writePreferenceTag(tag, correctedValue: "Fast walker", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/tag/82/correct")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = preferenceJSON(request)
        XCTAssertEqual(Set(body.keys), ["tagValue"])
        XCTAssertEqual(body["tagValue"] as? String, "Fast walker")
        XCTAssertEqual(corrected.id, 82)
        XCTAssertEqual(corrected.value, "Fast walker")
    }
}

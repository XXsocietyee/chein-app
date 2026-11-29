import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the creator domain (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 4).
/// Drives `CreatorContentService` and `CreatorStudioService` through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
final class K60CreatorContractTests: XCTestCase {
    private actor Recorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private let reply: Data
        init(_ json: String) { reply = Data(json.utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let baseURL = URL(string: "https://8120.example.test/prod-api/")!

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func bodyKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }

    private func studio(_ t: Recorder) throws -> CreatorStudioService {
        CreatorStudioService(configuration: try APIConfiguration(baseURL: baseURL), transport: t, token: { "creator-token" })
    }

    private func firstRequest(_ t: Recorder) async throws -> URLRequest {
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        return try XCTUnwrap(requests.first)
    }

    private let ticketJSON = #"{"ticketId":41,"topicId":12,"topicName":"West Lake Night Walk","title":"Station 3 clue is wrong","note":"Two players reported it","status":"OPEN","stage":"FIX_DRAFTED","version":3,"baseline":{"configVersion":7,"contentRevisionId":90},"current":{"draftConfigVersion":8,"publishedConfigVersion":7},"evidence":{"fixDrafted":true,"fixPublished":false,"retestedByAuthor":false},"canCloseFixed":false,"resolution":null,"fixedConfigVersion":null,"closeReason":null,"createdAt":"2026-11-28 10:00:00","closedAt":null,"feedback":[{"feedbackId":301,"topicId":12,"topicName":"West Lake Night Walk","nodeId":3,"nodeName":"Broken Bridge","category":"QUESTION","content":"The answer does not match the sign","configVersion":7,"contentRevisionId":90,"createdAt":"2026-11-27 21:15:00","ticketId":41}]}"#

    // MARK: CreatorContentService

    func testCenterIsPostFormWithoutFieldsAndDecodesProfileMetricAndIncome() async throws {
        let t = Recorder(envelope(#"{"applyStatus":"approved","profile":{"creatorName":"阿青工作室","bio":"Night walks around West Lake","rejectReason":null},"metric":{"contentCount":6,"viewCount":1520,"likeCount":233},"recentIncome":[{"date":"2026-11-27","amount":"12.50","source":"topic"},{"date":"2026-11-26","amount":3,"source":"tip"}]}"#))
        let service = CreatorContentService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let center = try await service.center(token: "creator-token")
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/center")
        XCTAssertNil(request.url?.query)
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertFalse(body.contains("Content-Disposition"))
        XCTAssertEqual(center.status, .approved)
        XCTAssertEqual(center.creatorName, "阿青工作室")
        XCTAssertEqual(center.bio, "Night walks around West Lake")
        XCTAssertNil(center.rejectReason)
        XCTAssertEqual(center.metric?.contentCount, 6)
        XCTAssertEqual(center.metric?.viewCount, 1520)
        XCTAssertEqual(center.metric?.likeCount, 233)
        XCTAssertEqual(center.recentIncome.count, 2)
        XCTAssertEqual(center.recentIncome.first?.date, "2026-11-27")
        XCTAssertEqual(center.recentIncome.first?.amount, "12.50")
        XCTAssertEqual(center.recentIncome.first?.source, "topic")
        XCTAssertEqual(center.recentIncome.last?.amount, "3")
    }

    // MARK: CreatorStudioService (U08-03 / U08-04)

    func testFeedbackIsGetWithTopicCursorLimitAndDecodesItems() async throws {
        let t = Recorder(envelope(#"{"items":[{"feedbackId":301,"topicId":12,"topicName":"West Lake Night Walk","nodeId":3,"nodeName":"Broken Bridge","category":"QUESTION","content":"The answer does not match the sign","configVersion":7,"contentRevisionId":90,"createdAt":"2026-11-27 21:15:00","ticketId":null}],"hasMore":true,"nextCursor":"c301"}"#))
        let page = try await studio(t).feedback(topicID: 12, cursor: "c0", limit: 20)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/" + CreatorStudioRoute.feedback)
        XCTAssertEqual(CreatorStudioRoute.feedback, "api/creator/feedback")
        XCTAssertEqual(queryNames(request), ["topicId", "cursor", "limit"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(page.items.count, 1)
        XCTAssertEqual(page.items.first?.feedbackId, 301)
        XCTAssertEqual(page.items.first?.nodeName, "Broken Bridge")
        XCTAssertEqual(page.items.first?.category, "QUESTION")
        XCTAssertEqual(page.items.first?.configVersion, 7)
        XCTAssertNil(page.items.first?.ticketId)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextCursor, "c301")
    }

    func testTicketsIsGetWithTopicStatusAndDecodesTicketEvidence() async throws {
        let t = Recorder(envelope("{\"items\":[" + ticketJSON + "],\"hasMore\":false,\"nextCursor\":null}"))
        let page = try await studio(t).tickets(topicID: 12, status: "OPEN")
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/maintenance/tickets")
        XCTAssertEqual(queryNames(request), ["topicId", "status"])
        let ticket = try XCTUnwrap(page.items.first)
        XCTAssertEqual(ticket.ticketId, 41)
        XCTAssertEqual(ticket.title, "Station 3 clue is wrong")
        XCTAssertEqual(ticket.knownStage, .fixDrafted)
        XCTAssertEqual(ticket.version, 3)
        XCTAssertEqual(ticket.baseline.configVersion, 7)
        XCTAssertEqual(ticket.current.draftConfigVersion, 8)
        XCTAssertTrue(ticket.evidence.fixDrafted)
        XCTAssertFalse(ticket.evidence.fixPublished)
        XCTAssertFalse(ticket.canCloseFixed)
        XCTAssertFalse(ticket.isClosed)
        XCTAssertEqual(ticket.feedback.first?.ticketId, 41)
        XCTAssertFalse(page.hasMore)
    }

    func testTicketDetailIsGetByIDWithoutQuery() async throws {
        let t = Recorder(envelope(ticketJSON))
        let ticket = try await studio(t).ticket(id: 41)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/maintenance/tickets/41")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(ticket.topicName, "West Lake Night Walk")
        XCTAssertEqual(ticket.note, "Two players reported it")
    }

    func testOpenTicketIsPostJSONWithRequestTopicTitleNoteFeedbackIDs() async throws {
        let t = Recorder(envelope(ticketJSON))
        let open = CreatorTicketOpenRequest(requestId: "0123456789abcdef0123456789abcdef", topicId: 12, title: "Station 3 clue is wrong", note: "Two players reported it", feedbackIds: [301])
        let outcome = try await studio(t).openTicket(open)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/maintenance/tickets")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["requestId", "topicId", "title", "note", "feedbackIds"])
        guard case .applied(let ticket) = outcome else { return XCTFail("expected an applied ticket") }
        XCTAssertEqual(ticket.ticketId, 41)
    }

    func testCloseTicketIsPostJSONWithRequestVersionResolutionReason() async throws {
        let t = Recorder(envelope(ticketJSON))
        let close = CreatorTicketCloseRequest(requestId: "fedcba9876543210fedcba9876543210", expectedVersion: 3, resolution: .noChange, reason: "Sign was replaced")
        let outcome = try await studio(t).closeTicket(id: 41, close)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/maintenance/tickets/41/close")
        XCTAssertEqual(try bodyKeys(request), ["requestId", "expectedVersion", "resolution", "reason"])
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["resolution"] as? String, "NO_CHANGE")
        XCTAssertEqual(body["expectedVersion"] as? Int, 3)
        guard case .applied = outcome else { return XCTFail("expected an applied ticket") }
    }

    func testOpenRequestReceiptIsGetByRequestIDAndDecodesAppliedTicket() async throws {
        let t = Recorder(envelope("{\"state\":\"APPLIED\",\"ticket\":" + ticketJSON + "}"))
        let state = try await studio(t).openRequest("0123456789abcdef0123456789abcdef")
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/maintenance/requests/0123456789abcdef0123456789abcdef")
        XCTAssertNil(request.url?.query)
        guard case .applied(let ticket) = state else { return XCTFail("expected an applied receipt") }
        XCTAssertEqual(ticket.ticketId, 41)
    }

    func testPostGameOutcomeIsGetWithCohortWindowTopicAndDecodesReport() async throws {
        let t = Recorder(envelope(#"{"source":"SERVER","scope":{"kind":"CREATOR","topicIds":[12],"cohortRule":"FIRST_FINISH","omittedMetrics":["CITY_VALUE"],"omittedReason":"NOT_TOPIC_SCOPED"},"report":{"cohortDate":"2026-11-20","windowDays":7,"mature":true,"windowStart":"2026-11-20","windowEnd":"2026-11-27","computedAt":"2026-11-28 02:00:00","sourceWatermarks":{"cms_activity":"2026-11-28 01:00:00","cms_roam":null},"cohort":{"eligibleMembers":40,"freeMembers":4,"retainedMembers":9,"notMatureMembers":0,"retentionRate":0.225,"freeRetentionRate":null},"metrics":{"REPLAY":{"metricCode":"REPLAY","members":9,"facts":11,"serverFinal":true}},"repeatSignupV1":{"definitionVersion":"v1","windowDays":30,"available":false,"unknownReason":"NOT_MATURE"},"identityBasis":"MEMBER","basisVersion":"b2","testExclusionBasis":"NO_SERVER_MARKER：no test flag on rows","metricCodes":["REPLAY"]}}"#))
        let outcome = try await studio(t).postGameOutcome(cohortDate: "2026-11-20", windowDays: 7, topicID: 12)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/analytics/post-game-outcome")
        XCTAssertEqual(queryNames(request), ["cohortDate", "windowDays", "topicId"])
        XCTAssertEqual(outcome.source, "SERVER")
        XCTAssertEqual(outcome.scope.topicIds, [12])
        XCTAssertEqual(outcome.scope.omittedMetrics, ["CITY_VALUE"])
        XCTAssertEqual(outcome.report.cohortDate, "2026-11-20")
        XCTAssertEqual(outcome.report.windowDays, 7)
        XCTAssertTrue(outcome.report.mature)
        XCTAssertEqual(outcome.report.sourceWatermarks.count, 2)
        XCTAssertEqual(outcome.report.cohort?.eligibleMembers, 40)
        XCTAssertEqual(outcome.report.cohort?.retentionRate, 0.225)
        XCTAssertNil(outcome.report.cohort?.freeRetentionRate)
        XCTAssertEqual(outcome.report.metrics["REPLAY"]?.facts, 11)
        XCTAssertEqual(outcome.report.repeatSignupV1?.available, false)
        XCTAssertEqual(outcome.report.testExclusionBasis, "NO_SERVER_MARKER")
        XCTAssertEqual(outcome.report.metricCodes, ["REPLAY"])
    }
}

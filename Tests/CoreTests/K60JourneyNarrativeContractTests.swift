import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the journey record reads and journey writes under `api/play/journey/*`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 19). Reads and the ask go through the
/// real `JourneyNarrativeService`; opening completion and thought sync go through the real
/// `PlayExperienceService`. Each test pins the HTTP method, the query/body parameter names and the
/// fields decoded from a realistic fixture. All of these stay dormant in production capability sets.
@MainActor final class K60JourneyNarrativeContractTests: XCTestCase {
    private final class NarrativeRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let narrativeBase = URL(string: "https://journey.test/")!

    private func narrative(_ t: NarrativeRecorder) throws -> JourneyNarrativeService {
        JourneyNarrativeService(configuration: try APIConfiguration(baseURL: narrativeBase), transport: t,
                                readsEnabled: true, asksEnabled: true)
    }

    private func journeyPlay(_ t: NarrativeRecorder, _ enabled: Set<PlayExperienceCapability>) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: narrativeBase), transport: t, enabled: enabled)
    }

    private func narrativeEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func narrativeQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var fields: [String: String] = [:]
        for item in parts.queryItems ?? [] { fields[item.name] = item.value ?? "" }
        return fields
    }

    private func narrativeJSON(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    // MARK: GET /api/play/journey/casebook

    func testCasebookIsGetWithTopicAndActivityAndDecodesFactsRelationsAndLog() async throws {
        let t = NarrativeRecorder()
        t.reply = narrativeEnvelope(#"{"facts":[{"label":"The ferryman lied about the time"},{"label":"The lantern was lit from inside"}],"costs":[{"label":"Lost 1 HP at the bridge"}],"relations":[{"key":"FERRY","name":"Ferryman","state":"guarded","value":-1,"line":"He avoids your eyes."}],"log":[{"text":"Reached the stone bridge","kind":"node","at":1764400000000,"hpDelta":0,"luckDelta":0},{"text":"Failed the river check","kind":"check","at":null,"hpDelta":-1,"luckDelta":0}],"found":2,"total":5}"#)
        let scope = try JourneyNarrativeScope(scope: .activity(55), topicID: 12)
        let document = try await narrative(t).read(.casebook, scope: scope, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/journey/casebook")
        XCTAssertEqual(narrativeQuery(request), ["topicId": "12", "activityId": "55"])
        XCTAssertNil(request.httpBody)
        guard case .casebook(let casebook) = document else { return XCTFail("expected casebook") }
        XCTAssertEqual(casebook.facts, ["The ferryman lied about the time", "The lantern was lit from inside"])
        XCTAssertEqual(casebook.costs, ["Lost 1 HP at the bridge"])
        XCTAssertEqual(casebook.relations.first?.name, "Ferryman")
        XCTAssertEqual(casebook.relations.first?.state, "guarded")
        XCTAssertEqual(casebook.relations.first?.value, -1)
        XCTAssertEqual(casebook.relations.first?.line, "He avoids your eyes.")
        XCTAssertEqual(casebook.log.map(\.kind), ["node", "check"])
        XCTAssertEqual(casebook.log.first?.at, 1_764_400_000_000)
        XCTAssertNil(casebook.log.last?.at)
        XCTAssertEqual(casebook.log.last?.hpDelta, -1)
        XCTAssertTrue(casebook.effects.isEmpty)
        XCTAssertEqual(casebook.found, 2)
        XCTAssertEqual(casebook.total, 5)
    }

    // MARK: GET /api/play/journey/backpack

    func testBackpackIsGetWithExplicitZeroActivityForTopicRunAndDecodesNodes() async throws {
        let t = NarrativeRecorder()
        t.reply = narrativeEnvelope(#"{"nodes":[{"nodeId":41,"reward":"Bridge postcard","status":"claimed","claimableAt":null},{"nodeId":42,"reward":"Gate stamp","status":"pending","claimableAt":1764403600000},{"nodeId":43,"reward":null,"status":"none"}]}"#)
        let scope = try JourneyNarrativeScope(scope: .topic(12), topicID: 12)
        let document = try await narrative(t).read(.backpack, scope: scope, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/journey/backpack")
        XCTAssertEqual(narrativeQuery(request), ["topicId": "12", "activityId": "0"])
        guard case .backpack(let items) = document else { return XCTFail("expected backpack") }
        XCTAssertEqual(items.map(\.id), [41, 42, 43])
        XCTAssertEqual(items.map(\.status), ["claimed", "pending", "none"])
        XCTAssertEqual(items.first?.reward, "Bridge postcard")
        XCTAssertEqual(items[1].claimableAt, 1_764_403_600_000)
        XCTAssertNil(items.last?.reward)
    }

    // MARK: GET /api/play/journey/stage-end

    func testStageEndIsGetWithChapterIDAndDecodesChangedOpenAndStats() async throws {
        let t = NarrativeRecorder()
        t.reply = narrativeEnvelope(#"{"changed":["The ferry now runs at night","The gatekeeper trusts you"],"open":"Chapter 2: The night market","costs":[{"label":"Used one hint"}],"hp":2,"luck":3,"stateVersion":6}"#)
        let scope = try JourneyNarrativeScope(scope: .activity(55), topicID: 12)
        let document = try await narrative(t).read(.stage(chapterID: 7), scope: scope, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/journey/stage-end")
        XCTAssertEqual(narrativeQuery(request), ["topicId": "12", "activityId": "55", "chapterId": "7"])
        guard case .stage(let stage) = document else { return XCTFail("expected stage") }
        XCTAssertEqual(stage.changed, ["The ferry now runs at night", "The gatekeeper trusts you"])
        XCTAssertEqual(stage.open, "Chapter 2: The night market")
        XCTAssertEqual(stage.costs, ["Used one hint"])
        XCTAssertEqual(stage.hp, 2)
        XCTAssertEqual(stage.luck, 3)
        XCTAssertEqual(stage.stateVersion, 6)
    }

    // MARK: GET /api/play/journey/ending

    func testEndingIsGetWithScopeAndDecodesSummaryEpiloguesBadgeAndArchive() async throws {
        let t = NarrativeRecorder()
        t.reply = narrativeEnvelope(#"{"title":"The lantern keeper","summary":"You found who lit the lantern.","epilogues":[{"key":"FERRY","name":"Ferryman","state":"ally","value":2,"line":"He rows you home for free."}],"exhibits":["Brass key","Torn ticket"],"costs":[],"badge":{"title":"Night walker"},"found":5,"total":5,"archive":{"identity":[{"label":"Role","value":"Detective"}],"notes":[{"title":"Bridge","text":"The ferryman lied."}],"photos":[{"title":"Gate","url":"https://cdn.test/gate.jpg"}]},"chapter":{"chapterId":7,"title":"Old Town"}}"#)
        let scope = try JourneyNarrativeScope(scope: .activity(55), topicID: 12)
        let document = try await narrative(t).read(.ending, scope: scope, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/journey/ending")
        XCTAssertEqual(narrativeQuery(request), ["topicId": "12", "activityId": "55"])
        guard case .ending(let ending) = document else { return XCTFail("expected ending") }
        XCTAssertEqual(ending.title, "The lantern keeper")
        XCTAssertEqual(ending.summary, "You found who lit the lantern.")
        XCTAssertEqual(ending.epilogues.first?.state, "ally")
        XCTAssertEqual(ending.epilogues.first?.line, "He rows you home for free.")
        XCTAssertEqual(ending.exhibits, ["Brass key", "Torn ticket"])
        XCTAssertTrue(ending.costs.isEmpty)
        XCTAssertEqual(ending.badgeTitle, "Night walker")
        XCTAssertEqual(ending.found, 5)
        XCTAssertEqual(ending.total, 5)
        XCTAssertEqual(ending.identity, [JourneyRecordLine(title: "Role", text: "Detective")])
        XCTAssertEqual(ending.notes, [JourneyRecordLine(title: "Bridge", text: "The ferryman lied.")])
        XCTAssertEqual(ending.photos.first?.text, "https://cdn.test/gate.jpg")
        XCTAssertEqual(ending.chapter["chapterId"].tolerantInteger, 7)
    }

    // MARK: POST /api/play/journey/ask

    func testAskIsJSONPostWithScopeNodeAndQuestionAndDecodesReceipt() async throws {
        let t = NarrativeRecorder()
        t.reply = narrativeEnvelope(#"{"nodeId":34,"questionId":"q1","q":"Who lit the lantern?","a":"The keeper's daughter, every night at nine.","stateVersion":3}"#)
        let scope = try JourneyNarrativeScope(scope: .activity(55), topicID: 12)
        let receipt = try await narrative(t).ask(scope: scope, nodeID: 34, questionID: "q1", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/journey/ask")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertTrue(narrativeQuery(request).isEmpty)
        let body = narrativeJSON(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "activityId", "nodeId", "questionId"])
        XCTAssertEqual(body["activityId"] as? Int, 55)
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(body["nodeId"] as? Int, 34)
        XCTAssertEqual(body["questionId"] as? String, "q1")
        XCTAssertEqual(receipt.nodeID, 34)
        XCTAssertEqual(receipt.questionID, "q1")
        XCTAssertEqual(receipt.question, "Who lit the lantern?")
        XCTAssertEqual(receipt.answer, "The keeper's daughter, every night at nine.")
        XCTAssertEqual(receipt.stateVersion, 3)
    }

    // MARK: POST /api/play/journey/opening/complete

    func testOpeningCompleteIsJSONPostWithScopeChapterAndExpectedVersion() async throws {
        let t = NarrativeRecorder()
        t.reply = narrativeEnvelope(#"{"routeMode":"BRANCH_GRAPH","sessionId":50,"status":"ACTIVE","version":5,"nodeStates":{"41":"PLAYABLE"},"opening":{"chapterId":7,"ready":true,"complete":true}}"#)
        try await journeyPlay(t, [.journeyOpening]).completeOpening(scope: .activity(55), topicID: 12, chapterID: 7, expectedVersion: 4, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/journey/opening/complete")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = narrativeJSON(request)
        XCTAssertEqual(Set(body.keys), ["activityId", "topicId", "chapterId", "expectedVersion"])
        XCTAssertEqual(body["activityId"] as? Int, 55)
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(body["chapterId"] as? Int, 7)
        XCTAssertEqual(body["expectedVersion"] as? Int, 4)
        // The reply is not trusted; the coordinator reads `opening.complete` back from route state.
        let opening = try JSONDecoder().decode(PlayJourneyOpening.self, from: Data(#"{"chapterId":7,"ready":true,"complete":true}"#.utf8))
        XCTAssertEqual(opening, PlayJourneyOpening(chapterID: 7, ready: true, complete: true))
    }

    // MARK: POST /api/play/journey/thought/sync

    func testThoughtSyncIsJSONPostWithTopicAndClaimsAndDecodesNewerRouteState() async throws {
        let t = NarrativeRecorder()
        t.reply = narrativeEnvelope(#"{"routeMode":"LINEAR","sessionId":50,"version":3,"status":"ACTIVE","currentNodeId":42,"thoughts":[{"key":"lantern","name":"Who keeps the light"},{"key":"ferry","name":"The late ferry"}]}"#)
        let route = try await journeyPlay(t, [.thoughtClaims]).syncChapterThoughts(scope: .topic(12), topicID: 12, claims: ["lantern", "ferry"],
                                                                                    sessionID: 50, previousVersion: 2, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/journey/thought/sync")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = narrativeJSON(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "claim"])
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(body["claim"] as? [String], ["lantern", "ferry"])
        XCTAssertEqual(route.sessionID, 50)
        XCTAssertEqual(route.version, 3)
        XCTAssertEqual(route.status, "ACTIVE")
        XCTAssertEqual(route.currentNodeID, 42)
        XCTAssertEqual(route.thoughts.compactMap { $0["key"].text }, ["lantern", "ferry"])
        XCTAssertFalse(route.isBranch)
    }
}

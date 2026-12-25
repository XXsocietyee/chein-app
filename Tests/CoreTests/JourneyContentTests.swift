import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class JourneyFakeHTTP: HTTPTransport {
    var requests: [URLRequest] = []
    var responses: [(String, Int)] = []
    var fail = false
    var beforeResponse: (() -> Void)?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request); beforeResponse?()
        if fail { throw URLError(.networkConnectionLost) }
        guard !responses.isEmpty else { throw URLError(.badServerResponse) }
        let item = responses.removeFirst(); return (Data(item.0.utf8), item.1)
    }
}
@MainActor final class JourneyContentTests: XCTestCase {
    private let encounter = #"{"code":200,"data":{"allowedActions":["check"],"check":{"checkId":"c&1","skill":"Observe","tier":"hard","mods":[{"label":"Torch","value":0,"held":true}]}}}"#
    private let rolled = #"{"code":200,"data":{"settled":false,"rerolled":false,"dice":[4,19],"kept":19,"total":21,"success":true,"luck":2,"hp":8,"text":"must be hidden","failCostLabel":"hidden"}}"#
    private let settled = #"{"code":200,"data":{"settled":true,"rerolled":false,"dice":[19],"kept":19,"total":21,"success":true,"text":"Server ending","failCostLabel":"Server cost"}}"#
    private func session(_ epoch: UInt64 = 1) throws -> PlayExperienceSession {
        try PlayExperienceSession(accountID: 7, epoch: epoch, namespace: "CN.fixture", token: "fixture-token")
    }
    private func api(_ http: JourneyFakeHTTP, enabled: Bool = true) throws -> JourneyContentService {
        JourneyContentService(configuration: try APIConfiguration(baseURL: URL(string: "https://fixture.example")!), transport: http,
                              readsEnabled: enabled, checksEnabled: enabled, collectEnabled: enabled)
    }
    func testDormantServiceNeverInvokesHTTP() async throws {
        let http = JourneyFakeHTTP()
        let service = try api(http, enabled: false)
        do { _ = try await service.encounter(topicID: 2, nodeID: 3, token: "fixture-token"); XCTFail() } catch {}
        XCTAssertTrue(http.requests.isEmpty)
    }
    func testCheckAndCollectionFlagsCannotEnableEachOther() async throws {
        let http = JourneyFakeHTTP()
        let configuration = try APIConfiguration(baseURL: URL(string: "https://fixture.example")!)
        let checksOnly = JourneyContentService(configuration: configuration, transport: http, checksEnabled: true)
        let collectionOnly = JourneyContentService(configuration: configuration, transport: http, collectEnabled: true)
        let egg = try XCTUnwrap(JourneyEgg(raw: .object(["id": .integer(1), "lat": .number(31), "lng": .number(121), "text": .string("Egg")])))
        do { try await checksOnly.collect(topicID: 12, egg: egg, token: "fixture-token"); XCTFail() }
        catch { XCTAssertEqual(error as? PlayExperienceError, .disabled) }
        do {
            _ = try await collectionOnly.act(JourneyCheckReview(session: session(), topicID: 12, nodeID: 34, checkID: "c&1", action: .roll, receipt: nil))
            XCTFail()
        } catch { XCTAssertEqual(error as? PlayExperienceError, .disabled) }
        XCTAssertTrue(http.requests.isEmpty)
    }
    func testAllowedActionsAndReceiptTruth() throws {
        let raw = try JSONDecoder().decode(PlayWireValue.self, from: Data(encounter.utf8))["data"]
        XCTAssertEqual(JourneyCheckProblem(encounter: raw)?.mods.first?.value, 0)
        XCTAssertNil(JourneyCheckProblem(encounter: .object(["check": raw["check"]])))
        let receipt = try JourneyCheckReceipt(JSONDecoder().decode(PlayWireValue.self, from: Data(rolled.utf8))["data"])
        XCTAssertTrue(receipt.canReroll); XCTAssertEqual(receipt.text, ""); XCTAssertEqual(receipt.failCostLabel, "")
        let missing = try JourneyCheckReceipt(.object(["settled": .bool(false), "rerolled": .bool(false)]))
        XCTAssertNil(missing.luck); XCTAssertFalse(missing.canReroll); XCTAssertNil(missing.success)
    }
    /// MP playkit-view `checkReceiptView`: breakdown rows in order, named mods only when they add up, hidden receipts show nothing.
    func testBreakdownRowsAndHiddenDetailsFollowMiniProgram() throws {
        func receipt(_ json: String) throws -> JourneyCheckReceipt { try JourneyCheckReceipt(JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))) }
        let open = try receipt(#"{"settled":false,"rerolled":false,"dice":[12],"total":15,"dc":12,"mods":[{"label":"夜色","value":1,"applied":true}],"breakdown":{"die":12,"skill":{"label":"敏捷","value":2},"situational":{"applied":1},"momentum":-1}}"#)
        XCTAssertEqual(open.breakdownRows.map(\.label), [.die, .skill("敏捷"), .mod("夜色"), .momentum])
        XCTAssertEqual(open.breakdownRows.map(\.value), ["12", "+2", "+1", "-1"])
        // MP pages/play/utils/playkit-view.js:432-435: a hidden breakdown.skill hides the whole receipt (d941d6e6d).
        let hiddenSkill = try receipt(#"{"settled":false,"rerolled":false,"mods":[{"label":"夜色","value":3,"applied":true}],"breakdown":{"situational":{"applied":2},"skill":{"hidden":true}}}"#)
        XCTAssertTrue(hiddenSkill.detailsHidden); XCTAssertTrue(hiddenSkill.breakdownRows.isEmpty)
        // playkit-view.js:455: named mods that do not add up to the applied value collapse into 条件修正.
        let capped = try receipt(#"{"settled":false,"rerolled":false,"mods":[{"label":"夜色","value":3,"applied":true}],"breakdown":{"situational":{"applied":2}}}"#)
        XCTAssertEqual(capped.breakdownRows.map(\.label), [.situational])
        XCTAssertEqual(capped.breakdownRows.map(\.value), ["+2"])
        let hidden = try receipt(#"{"settled":false,"rerolled":false,"detailsHidden":true,"dice":[9],"total":11,"dc":12}"#)
        XCTAssertTrue(hidden.detailsHidden); XCTAssertNil(hidden.total); XCTAssertTrue(hidden.dice.isEmpty); XCTAssertTrue(hidden.breakdownRows.isEmpty)
    }
    func testExactGETAndMultipartActions() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (rolled, 200), (rolled, 200), (settled, 200)]
        let service = try api(http)
        _ = try await service.encounter(topicID: 12, nodeID: 34, token: "fixture-token")
        let request = http.requests[0]
        XCTAssertEqual(request.httpMethod, "GET"); XCTAssertEqual(request.url?.path, "/api/play/encounter")
        XCTAssertEqual(Set(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!.map(\.name)), ["topicId", "nodeId"])
        for action in JourneyCheckAction.allCases {
            _ = try await service.act(JourneyCheckReview(session: session(), topicID: 12, nodeID: 34, checkID: "c&1", action: action, receipt: nil))
            let req = http.requests.last!, body = String(data: http.requests.last!.httpBody!, encoding: .utf8)!
            XCTAssertEqual(req.url?.path, "/api/play/check/" + action.rawValue)
            XCTAssertTrue(req.value(forHTTPHeaderField: "Content-Type")!.contains("multipart/form-data"))
            for key in ["topicId", "nodeId", "checkId"] { XCTAssertTrue(body.contains("name=\"\(key)\"")) }
            XCTAssertFalse(body.contains("activityId")); XCTAssertFalse(body.contains("outcome")); XCTAssertTrue(body.contains("c&1"))
        }
    }
    func testProbeFailureSilentOneAttempt() async throws {
        let http = JourneyFakeHTTP(); http.fail = true
        let owner = try session(), model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); await model.probe(nodeDone: false)
        XCTAssertEqual(http.requests.count, 1); XCTAssertFalse(model.visible); XCTAssertNil(model.issue)
        // QA-482: no check is offered before arrival, so arriving asks once more, and only once.
        await model.probe(nodeDone: false, arrived: true); await model.probe(nodeDone: false, arrived: true)
        XCTAssertEqual(http.requests.count, 2); XCTAssertFalse(model.visible); XCTAssertNil(model.issue)
    }
    func testReviewCancellationAndSettledRecovery() async throws {
        // Source recovery recognizes the exact “已结算” marker, not a paraphrase.
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (#"{"code":409,"msg":"这次检定已结算过了"}"#, 200), (settled, 200)]
        let journal = JourneyMemoryCheckJournal(), owner = try session()
        let model = JourneyCheckCoordinator(scope: .activity(5), topicID: 12, nodeID: 34, service: try api(http), journal: journal, currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll)
        let cancelled = try XCTUnwrap(model.review); model.cancelReview(); await model.confirm(cancelled)
        XCTAssertNil(model.review); XCTAssertNil(model.pending)
        XCTAssertNil(try journal.pending(session: owner, scope: .activity(5), topicID: 12, nodeID: 34))
        XCTAssertEqual(http.requests.count, 1)
        try model.prepare(.roll); let approved = try XCTUnwrap(model.review)
        await model.confirm(cancelled); XCTAssertEqual(model.review, approved); XCTAssertEqual(http.requests.count, 1)
        await model.confirm(approved)
        XCTAssertTrue(model.receipt?.settled == true); XCTAssertEqual(http.requests.last?.url?.path, "/api/play/check/settle")
        XCTAssertEqual(http.requests.count, 3)
        XCTAssertEqual(http.requests.map { $0.url?.path }, ["/api/play/encounter", "/api/play/check/roll", "/api/play/check/settle"])
        let recovery = try XCTUnwrap(http.requests.last), body = String(decoding: try XCTUnwrap(recovery.httpBody), as: UTF8.self)
        for (key, value) in ["topicId": "12", "nodeId": "34", "checkId": "c&1"] {
            XCTAssertTrue(body.contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"))
        }
        XCTAssertFalse(model.unknown); XCTAssertNil(model.pending)
        XCTAssertNil(try journal.pending(session: owner, scope: .activity(5), topicID: 12, nodeID: 34))
    }
    func testUnrecognizedRollRejectionDoesNotAttemptSettlement() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (#"{"code":409,"msg":"这次检定已经结算过了"}"#, 200)]
        let owner = try session(), model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll); await model.confirm(try XCTUnwrap(model.review))
        XCTAssertEqual(model.issue, "这次检定已经结算过了"); XCTAssertNil(model.receipt)
        XCTAssertFalse(model.unknown); XCTAssertNil(model.pending)
        XCTAssertEqual(http.requests.count, 2); XCTAssertEqual(http.requests.last?.url?.path, "/api/play/check/roll")
    }
    func testUnknownOutcomeLocksRollAndSurvivesClose() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200)]
        let owner = try session(), model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll); http.fail = true; await model.confirm(model.review!)
        model.close(); model.reopen(); XCTAssertTrue(model.unknown)
        XCTAssertThrowsError(try model.prepare(.roll)); XCTAssertNotNil(model.pending)
        http.fail = false; http.responses = [(settled, 200)]
        try model.prepare(.settle, recoverUnknown: true); await model.confirm(model.review!)
        XCTAssertFalse(model.unknown); XCTAssertTrue(model.receipt?.settled == true)
    }
    func testSessionChangeInvalidatesImmutableReview() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200)]
        var owner: PlayExperienceSession? = try session()
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll); let review = model.review!
        owner = try session(2); await model.confirm(review)
        XCTAssertEqual(http.requests.count, 1); XCTAssertNil(model.problem); XCTAssertNil(model.review)
    }
    func testCompanionScopeAndEggPayloadNoRewards() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(#"{"code":200,"data":{"line":"  Hello  "}}"#, 200), (#"{"code":200,"data":null}"#, 200)]
        let service = try api(http)
        let line = try await service.companion(scope: .activity(5), token: "fixture-token")
        XCTAssertEqual(line, "Hello"); XCTAssertEqual(http.requests[0].url?.query, "activityId=5")
        let egg = JourneyEgg(raw: .object(["id": .integer(1), "lat": .number(31), "lng": .number(121), "text": .string("Egg")]))!
        try await service.collect(topicID: nil, egg: egg, token: "fixture-token")
        let body = String(data: http.requests[1].httpBody!, encoding: .utf8)!
        XCTAssertFalse(body.contains("topicId")); XCTAssertFalse(body.contains("latitude")); XCTAssertFalse(body.contains("reward"))
        XCTAssertTrue(body.contains("name=\"eggId\"")); XCTAssertTrue(body.contains("name=\"content\""))
    }
    func testEggCooldownSeenScopeAndNoLiveCollection() async throws {
        let http = JourneyFakeHTTP(), store = JourneyMemoryEggSeenStorage()
        let owner = try session(), model = JourneyAmbientCoordinator(scope: .topic(12), service: try api(http, enabled: false), store: store, currentSession: { owner })
        let raw: PlayWireValue = .object(["id": .integer(1), "lat": .number(31), "lng": .number(121), "radius": .integer(9999), "text": .string("Egg")])
        let egg = JourneyEgg(raw: raw)!
        XCTAssertEqual(egg.radius, 1000)
        model.project(eggs: [egg], topicID: 12)
        let now = Date(timeIntervalSince1970: 1000)
        await model.accept(position: JourneyAmbientPosition(latitude: 31, longitude: 121), now: now)
        XCTAssertEqual(model.eggBubble?.id, 1); XCTAssertTrue(model.collected.isEmpty); XCTAssertTrue(http.requests.isEmpty)
        model.tick(now: now.addingTimeInterval(7)); XCTAssertNil(model.eggBubble)
        await model.accept(position: JourneyAmbientPosition(latitude: 31, longitude: 121), now: now.addingTimeInterval(181))
        XCTAssertNil(model.eggBubble)
        XCTAssertEqual(try store.seen(in: JourneyAmbientScope(accountID: 7, region: "CN.fixture", session: .topic(12))), [1])
        XCTAssertTrue(try store.seen(in: JourneyAmbientScope(accountID: 7, region: "US.fixture", session: .topic(12))).isEmpty)
        XCTAssertTrue(try store.seen(in: JourneyAmbientScope(accountID: 7, region: "CN.fixture", session: .activity(12))).isEmpty)
    }
    func testInFlightOldAccountResultIsDropped() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (rolled, 200)]
        var owner: PlayExperienceSession? = try session()
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll)
        http.beforeResponse = { owner = nil }
        await model.confirm(model.review!)
        XCTAssertNil(model.receipt); XCTAssertNil(model.problem); XCTAssertFalse(model.visible)
    }
    func testPersistentUnknownRestoresAndFencesDifferentCheck() async throws {
        let journal = JourneyMemoryCheckJournal(), owner = try session()
        try journal.save(checkID: "other-check", session: owner, scope: .topic(12), topicID: 12, nodeID: 34)
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200)]
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), journal: journal, currentSession: { owner })
        await model.probe(nodeDone: false)
        XCTAssertTrue(model.unknown); XCTAssertFalse(model.canRecover)
        XCTAssertThrowsError(try model.prepare(.roll))
        XCTAssertEqual(try journal.pending(session: owner, scope: .topic(12), topicID: 12, nodeID: 34), "other-check")
        XCTAssertNil(try journal.pending(session: owner, scope: .activity(12), topicID: 12, nodeID: 34))
    }
    func testBusinessFailurePreservesServerText() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (#"{"code":403,"msg":"Server says no luck"}"#, 200)]
        let owner = try session(), model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll); await model.confirm(model.review!)
        XCTAssertEqual(model.issue, "Server says no luck"); XCTAssertFalse(model.unknown); XCTAssertNil(model.receipt)
    }

    func testOldAccountCannotTriggerSettledRecoveryRequest() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (#"{"code":409,"msg":"已结算"}"#, 200)]
        var owner: PlayExperienceSession? = try session()
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll)
        http.beforeResponse = { owner = nil }; await model.confirm(model.review!)
        XCTAssertEqual(http.requests.count, 2); XCTAssertNil(model.receipt)
    }

    func testCheckRecoveryAndPendingHideOldOwnerWithoutErasingJournal() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200)]
        let original = try session(), journal = JourneyMemoryCheckJournal()
        var owner: PlayExperienceSession? = original
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), journal: journal, currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll)
        http.fail = true
        await model.confirm(try XCTUnwrap(model.review))
        XCTAssertTrue(model.canRecover); XCTAssertNotNil(model.pending)
        let requestCount = http.requests.count
        let persisted = try journal.pending(session: original, scope: .topic(12), topicID: 12, nodeID: 34)
        XCTAssertNotNil(persisted)
        owner = try session(2)
        XCTAssertNil(model.pending); XCTAssertFalse(model.available); XCTAssertFalse(model.canRecover)
        XCTAssertEqual(http.requests.count, requestCount)
        XCTAssertEqual(try journal.pending(session: original, scope: .topic(12), topicID: 12, nodeID: 34), persisted)
        owner = nil
        XCTAssertNil(model.pending); XCTAssertFalse(model.available); XCTAssertFalse(model.canRecover)
    }
    func testServerIssueHidesImmediatelyWhenSessionChanges() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (#"{"code":403,"msg":"Original owner issue"}"#, 200)]
        var owner: PlayExperienceSession? = try session()
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll)
        await model.confirm(try XCTUnwrap(model.review))
        XCTAssertEqual(model.issue, "Original owner issue")
        owner = try session(2)
        XCTAssertNil(model.issue); XCTAssertFalse(model.available)
        XCTAssertEqual(http.requests.count, 2)
    }
    func testCancelledProbeDoesNotConsumeOptionalReadOpportunity() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200)]
        let owner = try session()
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), currentSession: { owner })
        let task = Task { @MainActor in await model.probe(nodeDone: false) }
        task.cancel(); await task.value
        XCTAssertTrue(http.requests.isEmpty)
        XCTAssertNil(model.problem)
        await model.probe(nodeDone: false)
        XCTAssertEqual(http.requests.count, 1)
        XCTAssertNotNil(model.problem)
    }
    func testCancelledConfirmationKeepsReviewAndDoesNotCreateJournal() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200), (rolled, 200)]
        let owner = try session(), journal = JourneyMemoryCheckJournal()
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), journal: journal, currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll)
        let approved = try XCTUnwrap(model.review)
        let task = Task { @MainActor in await model.confirm(approved) }
        task.cancel(); await task.value
        XCTAssertEqual(http.requests.count, 1)
        XCTAssertEqual(model.review, approved)
        XCTAssertNil(model.pending); XCTAssertFalse(model.unknown); XCTAssertFalse(model.acting)
        XCTAssertNil(try journal.pending(session: owner, scope: .topic(12), topicID: 12, nodeID: 34))
        await model.confirm(approved)
        XCTAssertEqual(http.requests.count, 2); XCTAssertNotNil(model.receipt)
    }
    func testCancelledUnknownRecoveryPreservesOriginalJournalAndReview() async throws {
        let http = JourneyFakeHTTP(); http.responses = [(encounter, 200)]
        let owner = try session(), journal = JourneyMemoryCheckJournal()
        let model = JourneyCheckCoordinator(scope: .topic(12), topicID: 12, nodeID: 34, service: try api(http), journal: journal, currentSession: { owner })
        await model.probe(nodeDone: false); try model.prepare(.roll)
        http.fail = true
        await model.confirm(try XCTUnwrap(model.review))
        let originalPending = model.pending, originalRequestCount = http.requests.count
        let originalJournal = try journal.pending(session: owner, scope: .topic(12), topicID: 12, nodeID: 34)
        try model.prepare(.settle, recoverUnknown: true)
        let recovery = try XCTUnwrap(model.review)
        let task = Task { @MainActor in await model.confirm(recovery) }
        task.cancel(); await task.value
        XCTAssertEqual(http.requests.count, originalRequestCount)
        XCTAssertEqual(model.review, recovery); XCTAssertEqual(model.pending, originalPending)
        XCTAssertTrue(model.unknown)
        XCTAssertEqual(try journal.pending(session: owner, scope: .topic(12), topicID: 12, nodeID: 34), originalJournal)
    }

}

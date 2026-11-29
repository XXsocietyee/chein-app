import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the remaining play runtime routes (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 21):
/// door scan entry, shared (team) help, advanced help receipt, the advanced time window, the author support matrix,
/// post-game feedback, sensor results and the paused-run save/clear pair.
/// Each test drives the real Core sender through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60PlayRuntimeExtrasContractTests: XCTestCase {
    private final class ExtrasRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let extrasBase = URL(string: "https://runtime.test/")!

    private func extrasEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func extrasWire(_ json: String) throws -> PlayWireValue {
        try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
    }

    private func extrasQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        return Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    }

    private func extrasJSONKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    private func extrasForm(_ request: URLRequest) -> [String: String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        let items = URLComponents(string: "?" + text)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    private func runtimeClient(_ t: ExtrasRecorder) throws -> PlayRuntimeClient {
        try PlayRuntimeClient(configuration: try APIConfiguration(baseURL: extrasBase), transport: t, token: "test-token")
    }

    // MARK: api/play/scan-entry (DoorReferralService)

    func testScanEntryIsMultipartPostWithCodeOnlyAndDecodesDestination() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope(#"{"action":"play","topicId":71,"activityId":"41","nodeId":7}"#)
        let session = DoorReferralSession(accountID: 9001, epoch: UUID(), token: "test-token", restored: true)
        let service = DoorReferralService(configuration: try APIConfiguration(baseURL: extrasBase), transport: t,
                                          scanEnabled: true, currentSession: { session })
        let code = "0123456789abcdef0123456789abcdef"
        let result = try await service.scan(code: code, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/scan-entry")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"code\"\r\n\r\n" + code + "\r\n"))
        XCTAssertEqual(body.components(separatedBy: "Content-Disposition").count, 2)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(result.action, "play")
        XCTAssertEqual(result.topicID, 71)
        XCTAssertEqual(result.activityID, 41)
        XCTAssertEqual(result.nodeID, 7)
        XCTAssertNotNil(result.destination)
    }

    // MARK: api/play/help/shared (PlayCoopHelp)

    func testSharedHelpUseIsJSONPostWithTeamRuntimeOperationLevelAndRequestID() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope(#"{"operation":"USE","level":1,"hint":"Look under the bench","pointsCharged":0,"freeRemaining":1,"levels":[{"level":1,"type":"TEXT","unlocked":true}]}"#)
        let cooperation = try extrasWire(#"{"gameSessionId":88,"authorityEpoch":3,"questions":[{"questKey":"q1","nodeId":42,"runtimeInstance":"ri-42","completedAt":null,"cancelledAt":null}]}"#)
        XCTAssertTrue(PlayCoopHelp.canHelp(cooperation, questKey: "q1"))
        let body = try XCTUnwrap(PlayCoopHelp.body(activityID: 41, cooperation: cooperation, questKey: "q1", operation: .use, level: 1, requestID: "coop-k60-1"))
        let client = try runtimeClient(t)
        let outcome = await PlayCoopHelp.send(client: client, body: body)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/help/shared")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try extrasJSONKeys(request), ["activityId", "gameSessionId", "nodeId", "runtimeInstance", "authorityEpoch", "capabilities", "operation", "requestId", "level"])
        let sent = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        XCTAssertTrue(sent.contains("\"capabilities\":\"game.teamCooperation@1\""))
        XCTAssertTrue(sent.contains("\"operation\":\"USE\""))
        guard case .ok(let data) = outcome else { return XCTFail("expected shared help reply") }
        XCTAssertEqual(data["hint"].text, "Look under the bench")
        XCTAssertEqual(data["freeRemaining"].integer, 1)
        XCTAssertEqual(PlayCoopHelp.freeText(data["freeRemaining"]).isEmpty, false)
        XCTAssertEqual(PlayCoopHelp.rows(data["levels"]).rows.map(\.state), [.unlocked])
    }

    func testSharedHelpViewSendsNoRequestIDOrLevel() throws {
        let cooperation = try extrasWire(#"{"gameSessionId":88,"authorityEpoch":3,"questions":[{"questKey":"q1","nodeId":42,"runtimeInstance":"ri-42","completedAt":null,"cancelledAt":null}]}"#)
        let body = try XCTUnwrap(PlayCoopHelp.body(activityID: 41, cooperation: cooperation, questKey: "q1", operation: .view, level: nil, requestID: nil))
        XCTAssertEqual(Set(body.keys), ["activityId", "gameSessionId", "nodeId", "runtimeInstance", "authorityEpoch", "capabilities", "operation"])
    }

    // MARK: api/play/help/advanced/receipt (UGGameplayReader)

    func testAdvancedHelpReceiptIsGetWithSessionAndNodeAndDecodesScoreBreakdown() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope(#"{"scoreState":"SCORED","baseScore":100,"bonus":10,"bonusSource":"TIME","helpDeduction":20,"skipDeduction":0,"netScore":90,"pointsCharged":5,"skipped":false,"assisted":true,"levels":[{"level":1,"type":"TEXT","free":true,"pointsCharged":0},{"level":2,"type":"ANSWER","free":false,"pointsCharged":5}]}"#)
        let reader = try UGGameplayReader(configuration: APIConfiguration(baseURL: URL(string: "https://runtime.test")!), transport: t,
                                          endpointClass: .nonProduction, capabilities: UGCapability(granted: [.helpReceipt]))
        let scope = try UGSessionScope(accountID: 9001, epoch: 1, namespace: "cn")
        let presentation = try await reader.advancedReceipt(sessionID: "501", nodeID: "42", token: "test-token", scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/help/advanced/receipt")
        XCTAssertEqual(extrasQuery(request), ["sessionId": "501", "nodeId": "42"])
        XCTAssertNil(request.httpBody)
        guard case .ready(let fact)? = presentation.phase else { return XCTFail("expected a ready receipt") }
        XCTAssertEqual(fact.scoreState, "SCORED")
        XCTAssertEqual(fact.baseScore.literal, 100)
        XCTAssertEqual(fact.bonus.literal, 10)
        XCTAssertEqual(fact.bonusSource, "TIME")
        XCTAssertEqual(fact.helpDeduction.literal, 20)
        XCTAssertEqual(fact.skipDeduction.literal, 0)
        XCTAssertEqual(fact.netScore.literal, 90)
        XCTAssertEqual(fact.pointsCharged.literal, 5)
        XCTAssertEqual(fact.skipped, false)
        XCTAssertEqual(fact.assisted, true)
        XCTAssertEqual(fact.levels?.count, 2)
        XCTAssertFalse(fact.detailMissing)
        XCTAssertEqual(fact.renderedNetScore, 90)
    }

    // MARK: api/play/advanced/time-window (NativePlatformService)

    func testTimeWindowIsGetWithActivityTopicNodeAndDecodesServerClockWindow() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope(#"{"activityId":0,"topicId":71,"nodeId":701,"enabled":true,"notificationProvider":"LOCAL_ONLY","timeZone":"Asia/Shanghai","serverNow":1764400000000,"openNow":false,"nextOpenAt":1764403600000,"nextCloseAt":1764407200000,"windowVersion":"tw-3"}"#)
        let owner = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-cn", token: "test-token")
        let service = NativePlatformService(configuration: try APIConfiguration(baseURL: extrasBase), transport: t, owner: owner,
                                            remindersEnabled: true, current: { owner })
        let window = try await service.timeWindow(activityID: 0, topicID: 71, nodeID: 701)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/advanced/time-window")
        XCTAssertEqual(extrasQuery(request), ["activityId": "0", "topicId": "71", "nodeId": "701"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(window.timeZone, "Asia/Shanghai")
        XCTAssertFalse(window.openNow)
        XCTAssertEqual(window.windowVersion, "tw-3")
        XCTAssertEqual(window.serverNow, Date(timeIntervalSince1970: 1_764_400_000))
        XCTAssertEqual(window.nextOpenAt, Date(timeIntervalSince1970: 1_764_403_600))
        XCTAssertEqual(window.nextCloseAt, Date(timeIntervalSince1970: 1_764_407_200))
        XCTAssertEqual(window.countdownSeconds, 3600)
    }

    // MARK: api/play/theme/support-matrix (ProjectAuthorInputReader)

    func testSupportMatrixIsBareGetAndDecodesTypesAddonsAndConstraints() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope(#"{"schemaVersion":1,"types":[{"key":"qaText","section":"qa","completionProof":true,"tools":{"hint":true}},{"key":"sort","section":"sort","tools":{}}],"addons":[{"key":"timer","section":"timer","tools":{}}],"constraints":{"maxNodes":30},"legacyProofs":{"1":"answer"},"zeroHpPolicies":{"generic":["WAIT"]}}"#)
        let context = RuntimeDependencyContext(market: .china, baseURL: extrasBase, role: "player",
            session: try .init(accountID: 9001, epoch: 2, namespace: "author-k60", token: "test-token", role: "player"))
        let session = try ProjectEditSession(accountID: 9001, epoch: 2, storageNamespace: "author-k60")
        let reader = try ProjectAuthorInputReader(context: context, session: session,
                                                  routes: [try ProjectAuthorInputReadRoute.support.businessRoute], transport: t, current: { true })
        let inputs = try await reader.runtimeStructureInputs(draft: ProjectEditDraft(), session: session)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/theme/support-matrix")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(inputs.matrix["types"]?.array?.count, 2)
        XCTAssertEqual(inputs.matrix["addons"]?.array?.count, 1)
        XCTAssertEqual(inputs.matrix["constraints"]?.object?["maxNodes"]?.integer, 30)
        XCTAssertNotNil(inputs.matrix["legacyProofs"]?.object)
        XCTAssertTrue(inputs.templates.isEmpty)
    }

    // MARK: api/play/feedback/submit (JourneyLoopSource)

    func testRunFeedbackIsJSONPostWithRunNodeCategoryContentRequestIDAndDecodesReceipt() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope(#"{"feedbackId":31,"runId":7,"nodeId":11,"category":"PLACE","contentRevisionId":5,"state":"RECEIVED","replayed":false}"#)
        let source = try JourneyLoopSource(configuration: APIConfiguration(baseURL: URL(string: "https://runtime.test")!), transport: t,
                                           nowMillis: { 1_764_400_000_000 }, entropy: { "k60feed1" })
        let draft = PostGameFeedbackDraft(runID: "7", nodeID: "11", category: .place, content: " 入口被围挡 ")
        let envelope = try await source.runFeedback(draft, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/feedback/submit")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try extrasJSONKeys(request), ["runId", "nodeId", "category", "content", "requestId"])
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: String])
        XCTAssertEqual(body["category"], "PLACE")
        XCTAssertEqual(body["content"], "入口被围挡")
        XCTAssertEqual(body["requestId"]?.hasPrefix("runfb-"), true)
        guard case .received(let receipt) = PostGameFeedbackOutcome.classify(envelope) else { return XCTFail("expected a received receipt") }
        XCTAssertEqual(receipt.feedbackID, "31")
        XCTAssertEqual(receipt.runID, "7")
        XCTAssertEqual(receipt.nodeID, "11")
        XCTAssertEqual(receipt.category, "PLACE")
        XCTAssertEqual(receipt.contentRevisionID, "5")
        XCTAssertFalse(receipt.replayed)
    }

    // MARK: api/play/sensor-result (PlayExperienceService)

    func testSensorResultIsJSONPostWithScopeNodeTypePayloadAndRouteAdvance() async throws {
        let t = PlayRecoveryRecordingTransport()
        t.responses["/api/play/sensor-result"] = .reply(extrasEnvelope(#"{"nodeId":701,"done":true,"sensorType":"steps","xp":12}"#), 200)
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: extrasBase), transport: t, enabled: [.classicCompletion])
        let advance = try PlayRouteAdvance(actionID: "k60-sensor-1", expectedVersion: 3)
        let data = try await service.complete(scope: .topic(71), nodeID: 701,
                                              evidence: .sensor(type: "steps", payload: ["steps": .int(1200), "windowSec": .int(600)]),
                                              advance: advance, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/sensor-result")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try extrasJSONKeys(request), ["topicId", "nodeId", "sensorType", "payload", "routeActionId", "expectedRouteVersion"])
        let json = try JSONDecoder().decode(PlayWireValue.self, from: request.httpBody ?? Data())
        XCTAssertEqual(json["sensorType"].text, "steps")
        XCTAssertEqual(json["payload"]["steps"].integer, 1200)
        XCTAssertEqual(json["expectedRouteVersion"].integer, 3)
        XCTAssertEqual(data["done"].bool, true)
        XCTAssertEqual(data["xp"].integer, 12)
    }

    // MARK: api/play/run-session/save + clear (PlayRuntimeClient)

    func testRunSessionSaveIsFormPostWithElapsedSavedAtAndOneScope() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope(#"{"saved":true}"#)
        let client = try runtimeClient(t)
        let saved = await PlayRunSessionSave.save(client: client, scope: .activity(41), elapsedSeconds: 754, savedAt: 1_764_400_000_000)
        XCTAssertTrue(saved)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/run-session/save")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(extrasForm(request), ["activityId": "41", "elapsedSeconds": "754", "savedAt": "1764400000000"])
    }

    func testRunSessionClearIsFormPostWithSavedAtAndOneScope() async throws {
        let t = ExtrasRecorder()
        t.reply = extrasEnvelope("null")
        let client = try runtimeClient(t)
        let cleared = await PlayRunSessionClear.clear(client: client, scope: .topic(71), savedAt: 1_764_400_000_000)
        XCTAssertTrue(cleared)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/run-session/clear")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(extrasForm(request), ["topicId": "71", "savedAt": "1764400000000"])
    }
}

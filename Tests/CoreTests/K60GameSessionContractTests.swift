import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the `/api/game/session/...` domain (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real Core sender through a recording transport and pins the HTTP method, the URL path,
/// the query/body parameter names and the fields decoded from a realistic fixture envelope.
@MainActor final class K60GameSessionContractTests: XCTestCase {
    private final class Recorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let base = URL(string: "https://game.test/")!
    private let token = "test-token"
    private let hashA = String(repeating: "a", count: 64)
    private let hashB = String(repeating: "b", count: 64)

    private func playService(_ t: Recorder, enabled: Set<PlayExperienceCapability>) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: base), transport: t, enabled: enabled)
    }

    private func runtimeClient(_ t: Recorder) throws -> PlayRuntimeClient {
        try PlayRuntimeClient(configuration: APIConfiguration(baseURL: base), transport: t, token: token)
    }

    private func gapService(_ t: Recorder) -> PlayerGapService {
        PlayerGapService(baseURL: base, accountID: 7, token: { "test-token" }, transport: t)
    }

    /// Query item names in the exact order they are sent.
    private func queryNames(_ request: URLRequest) -> [String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return (parts.queryItems ?? []).map(\.name)
    }

    private func queryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first(where: { $0.name == key })?.value
    }

    private func bodyObject(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func bodyKeys(_ request: URLRequest) throws -> Set<String> {
        Set(try bodyObject(request).keys)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    // MARK: 1. api/game/session/view

    func testDirectorViewIsGetWithActivityAndClubPerspectiveAndDecodesProjection() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"activityId":41,"sessionId":501,"perspective":"CLUB","revision":3,"status":"RUNNING","availableActions":["BROADCAST","FINISH","NOT_A_DIRECTOR_ACTION"],"currentChapterId":81,"playMode":"ROUTE","club":{"stations":[{"nodeId":11,"status":"OPEN"},{"nodeId":12,"status":"PAUSED"}],"teams":[{"teamId":61}],"leaderboardVisible":true}}"#)
        let value = try await playService(t, enabled: [.reads]).directorProjection(activityID: 41, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/game/session/view")
        XCTAssertEqual(queryNames(request), ["activityId", "perspective"])
        XCTAssertEqual(queryValue(request, "activityId"), "41")
        XCTAssertEqual(queryValue(request, "perspective"), "CLUB")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.activityID, 41)
        XCTAssertEqual(value.sessionID, 501)
        XCTAssertEqual(value.revision, 3)
        XCTAssertEqual(value.status, "RUNNING")
        XCTAssertEqual(value.availableActions, ["BROADCAST", "FINISH"])
        XCTAssertEqual(value.currentChapterID, 81)
        XCTAssertEqual(value.playMode, "ROUTE")
        XCTAssertEqual(value.stations.count, 2)
        XCTAssertEqual(value.teams.count, 1)
        XCTAssertEqual(value.leaderboardVisible, true)
    }

    private let teamProjection = #"{"activityId":5,"sessionId":61,"revision":7,"status":"RUNNING","availableActions":["TRADE_OPEN"],"perspective":"PLAYER","player":{"playMode":"ROUTE","scope":"TEAM","teamId":3,"authorityEpoch":2,"hp":8,"hpMax":10,"used":1,"capacity":6,"contents":[{"kind":"ITEM","id":"rope","name":"Rope","quantity":1}],"cooperation":{"gameSessionId":61,"authorityEpoch":2,"questions":[{"questKey":"q1","nodeId":34,"runtimeInstance":"r1"}]},"quests":[],"world":{"itemCatalog":[{"id":"rope","name":"Rope"}],"tradeTargets":[{"teamId":4,"disabled":false}]}}}"#

    func testTeamBackpackViewIsGetWithActivityAndPlayerPerspectiveAndDecodesSnapshot() async throws {
        let t = Recorder()
        t.reply = envelope(teamProjection)
        let read = await PlayTeamBackpackRead.read(client: try runtimeClient(t), activityID: 5)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/game/session/view")
        XCTAssertEqual(queryNames(request), ["activityId", "perspective"])
        XCTAssertEqual(queryValue(request, "perspective"), "PLAYER")
        guard case .loaded(let snapshot) = read else { return XCTFail("expected a TEAM backpack snapshot") }
        XCTAssertEqual(snapshot.activityID, 5)
        XCTAssertEqual(snapshot.sessionID, 61)
        XCTAssertEqual(snapshot.teamID, 3)
        XCTAssertEqual(snapshot.revision, 7)
        XCTAssertEqual(snapshot.authorityEpoch, 2)
        XCTAssertTrue(snapshot.backpack.isTeam)
        XCTAssertEqual(snapshot.backpack.items.map(\.id), ["rope"])
    }

    // MARK: 2. api/game/session/command

    private func broadcastCommand() throws -> PlayDirectorCommand {
        try PlayDirectorCommand(activityID: 41, nodeID: nil, expectedRevision: 3, requestID: "k60-broadcast-1", action: .broadcast,
                                payload: ["targetType": .string("ALL"), "content": .string("全体到钟楼集合")])
    }

    func testDirectorCommandIsPostJSONWithExactBodyAndDecodesReceipt() async throws {
        let t = Recorder(), command = try broadcastCommand()
        t.reply = envelope(#"{"activityId":41,"requestId":"k60-broadcast-1","action":"BROADCAST","outcome":"APPLIED","receiptId":9001,"revision":4,"result":{"delivered":12}}"#)
        let receipt = try await playService(t, enabled: [.reads, .directorCommands]).directorCommand(command, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/game/session/command")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["activityId", "nodeId", "expectedRevision", "requestId", "action", "payload"])
        XCTAssertEqual(body["activityId"] as? Int, 41)
        XCTAssertTrue(body["nodeId"] is NSNull)
        XCTAssertEqual(body["expectedRevision"] as? Int, 3)
        XCTAssertEqual(body["requestId"] as? String, "k60-broadcast-1")
        XCTAssertEqual(body["action"] as? String, "BROADCAST")
        let payload = try XCTUnwrap(body["payload"] as? [String: Any])
        XCTAssertEqual(Set(payload.keys), ["targetType", "content"])
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.revision, 4)
        XCTAssertEqual(receipt.result["delivered"].integer, 12)
    }

    func testTeamItemCommandIsPostJSONWithAuthorityEpochAndDecodesReceipt() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"activityId":5,"requestId":"k60-item-use-1","action":"ITEM_USE","outcome":"APPLIED","receiptId":902,"revision":8}"#)
        let client = PlayTeamItemCommandClient(service: try playService(t, enabled: [.reads, .playerCommands]))
        let answer = await client.submit(activityID: 5, action: "ITEM_USE", contentID: "rope", revision: 7, authorityEpoch: 2,
                                         requestID: "k60-item-use-1", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/game/session/command")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try bodyKeys(request), ["activityId", "nodeId", "requestId", "expectedRevision", "action", "payload", "authorityEpoch"])
        let body = try XCTUnwrap(request.httpBody)
        XCTAssertTrue(PlayTeamItemCommandBody.accepts(body))
        let payload = try XCTUnwrap(try bodyObject(request)["payload"] as? [String: Any])
        XCTAssertEqual(payload["contentId"] as? String, "rope")
        guard case .applied(let receipt) = answer else { return XCTFail("expected an applied TEAM item receipt") }
        XCTAssertEqual(receipt.activityID, 5)
        XCTAssertEqual(receipt.requestID, "k60-item-use-1")
        XCTAssertEqual(receipt.action, "ITEM_USE")
        XCTAssertEqual(receipt.receiptID, 902)
        XCTAssertEqual(receipt.revision, 8)
        XCTAssertNil(receipt.reason)
    }

    // MARK: 3. api/game/session/receipt

    func testDirectorReceiptIsGetWithActivityAndRequestIDAndDecodesOutcome() async throws {
        let t = Recorder(), command = try broadcastCommand()
        t.reply = envelope(#"{"activityId":41,"requestId":"k60-broadcast-1","action":"BROADCAST","outcome":"PENDING","receiptId":null,"revision":3}"#)
        let receipt = try await playService(t, enabled: [.reads]).directorReceipt(command, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/game/session/receipt")
        XCTAssertEqual(queryNames(request), ["activityId", "requestId"])
        XCTAssertEqual(queryValue(request, "activityId"), "41")
        XCTAssertEqual(queryValue(request, "requestId"), "k60-broadcast-1")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.outcome, "PENDING")
        XCTAssertEqual(receipt.revision, 3)
        XCTAssertEqual(receipt.result, .null)
    }

    // MARK: 4. api/game/session/recap/export

    func testRecapExportIsGetWithActivityAndDecodesNormalizedRecap() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"schemaVersion":"GAME_RECAP_EXPORT_V1","generatedAt":"2026-11-28 20:15:00","activityId":41,"sessionId":501,"recap":{"schemaVersion":"GAME_RECAP_V1","generatedAt":"2026-11-28 20:15:00","exportAvailable":true,"metrics":[{"key":"total_players","label":"参与人数","unit":"人","value":24}],"stations":[{"nodeId":11,"nodeName":"钟楼","arrivedPlayers":20,"submissionCount":18,"normalCompletedCount":15,"fallbackCompletedCount":2,"rejectedCount":1,"pauseEventCount":0}],"funnel":{"paidPlayers":24,"arrivedPlayers":22,"taskSubmitters":20,"normalCompleters":15,"fallbackCompleters":2,"finishedTeams":5},"hints":{"level1Uses":3,"level2Uses":1,"answerReveals":0},"incidents":{"merchantPauseEvents":0,"merchantFallbackCompletions":2,"playerRejectedSubmissions":1},"collaboration":{"eligibleTeams":6,"completedTeams":5,"ratePercent":83},"takeovers":{"count":1}}}"#)
        let value = try await playService(t, enabled: [.reads]).directorRecapExport(activityID: 41, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/game/session/recap/export")
        XCTAssertEqual(queryNames(request), ["activityId"])
        XCTAssertEqual(queryValue(request, "activityId"), "41")
        XCTAssertEqual(value["schemaVersion"].text, "GAME_RECAP_EXPORT_V1")
        XCTAssertEqual(value["sessionId"].integer, 501)
        XCTAssertEqual(value["generatedAt"].text, "2026-11-28 20:15:00")
        let recap = value["recap"]
        XCTAssertEqual(recap["exportAvailable"].bool, true)
        XCTAssertEqual(recap["metrics"].array?.first?["key"].text, "TOTAL_PLAYERS")
        XCTAssertEqual(recap["metrics"].array?.first?["value"].integer, 24)
        XCTAssertEqual(recap["stations"].array?.first?["nodeName"].text, "钟楼")
        XCTAssertEqual(recap["funnel"]["finishedTeams"].integer, 5)
        XCTAssertEqual(recap["collaboration"]["ratePercent"].integer, 83)
        XCTAssertEqual(recap["takeovers"]["count"].integer, 1)
    }

    // MARK: 5. api/game/session/shared/preview

    func testSharedPreviewIsPostJSONWithActivityActionPayloadAndDecodesPreview() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"previewOnly":true,"expectedRevision":4,"authorityEpoch":2,"result":{"tradeKey":"t1","accepted":true}}"#)
        let preview = await PlayThemeGameplayExchange.sharedPreview(client: try runtimeClient(t), activityID: 5, action: "TRADE_OPEN",
                                                                    payload: ["tradeKey": .string("t1")])
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/game/session/shared/preview")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["activityId", "action", "payload"])
        XCTAssertEqual(body["activityId"] as? Int, 5)
        XCTAssertEqual(body["action"] as? String, "TRADE_OPEN")
        let payload = try XCTUnwrap(body["payload"] as? [String: Any])
        XCTAssertEqual(payload["tradeKey"] as? String, "t1")
        XCTAssertEqual(preview.error, "")
        let data = try XCTUnwrap(preview.data)
        XCTAssertEqual(data["expectedRevision"].integer, 4)
        XCTAssertEqual(data["authorityEpoch"].integer, 2)
        XCTAssertEqual(data["previewOnly"].bool, true)
        XCTAssertEqual(data["result"]["tradeKey"].text, "t1")
    }

    // MARK: 6. api/game/session/shared/control

    func testSharedControlIsGetWithActivityAndDecodesControlSummary() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"revision":3,"run":{"authorityEpoch":2,"operationStatus":"RUNNING","authorityMode":"ONLINE"},"teams":[{"teamId":61},{"teamId":62}],"stations":[{"nodeId":11}],"availableActions":["OFFLINE_ANCHOR"],"offlineAnchorAvailable":true,"offlineAnchor":{"epoch":2,"at":1700000000000,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)"}}"#)
        let read = await gapService(t).sharedControl(activityID: 5)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/game/session/shared/control")
        XCTAssertEqual(queryNames(request), ["activityId"])
        XCTAssertEqual(queryValue(request, "activityId"), "5")
        XCTAssertNil(request.httpBody)
        guard case .ready(let data) = read else { return XCTFail("expected a validated staff control view") }
        let summary = try XCTUnwrap(SharedRunControlSummary(data))
        XCTAssertEqual(summary.revision, 3)
        XCTAssertEqual(summary.authorityEpoch, 2)
        XCTAssertEqual(summary.operationStatus, "RUNNING")
        XCTAssertEqual(summary.authorityMode, "ONLINE")
        XCTAssertEqual(summary.teamCount, 2)
        XCTAssertEqual(summary.stationCount, 1)
        XCTAssertTrue(summary.offlineAnchorAvailable)
        XCTAssertEqual(summary.anchoredAt, 1_700_000_000_000)
    }

    func testPlanFallbackStatusReadsSharedControlWithActivityAndDecodesEligibility() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"revision":3,"run":{"authorityEpoch":2},"teams":[],"stations":[],"availableActions":["PLAN_FALLBACK"],"world":{"fallbackAvailable":true,"fallbackDisabledReason":""}}"#)
        let status = try await playService(t, enabled: [.reads]).planFallbackStatus(activityID: 41, expectedRevision: 3, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/game/session/shared/control")
        XCTAssertEqual(queryNames(request), ["activityId"])
        XCTAssertEqual(queryValue(request, "activityId"), "41")
        XCTAssertTrue(status.known)
        XCTAssertTrue(status.available)
        XCTAssertEqual(status.controlRevision, 3)
    }

    // MARK: 7. api/game/session/shared/export

    func testSharedExportIsGetWithActivityAndDecodesExportSummary() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"revision":3,"authorityEpoch":2,"activityId":5,"sessionId":41,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)","manual":{"needsReview":true,"nextSequence":4}}"#)
        let read = await gapService(t).sharedExport(activityID: 5)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/game/session/shared/export")
        XCTAssertEqual(queryNames(request), ["activityId"])
        XCTAssertEqual(queryValue(request, "activityId"), "5")
        XCTAssertNil(request.httpBody)
        guard case .ready(let data) = read else { return XCTFail("expected a validated export view") }
        let summary = try XCTUnwrap(SharedRunExportSummary(data))
        XCTAssertEqual(summary.revision, 3)
        XCTAssertEqual(summary.authorityEpoch, 2)
        XCTAssertEqual(summary.sessionID, 41)
        XCTAssertEqual(summary.configHash, hashA)
        XCTAssertEqual(summary.highWaterHash, hashB)
        XCTAssertTrue(summary.manualNeedsReview)
        XCTAssertEqual(summary.manualNextSequence, 4)
    }

    // MARK: 8. api/game/session/shared/export/anchor

    func testSharedExportAnchorIsPostJSONWithActivityOnlyAndDecodesAnchor() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"activityId":5,"sessionId":41,"authorityEpoch":2,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)","anchor":{"epoch":2,"at":1700000000000,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)"}}"#)
        let result = await gapService(t).anchorSharedRun(activityID: 5)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/game/session/shared/export/anchor")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["activityId"])
        XCTAssertEqual(body["activityId"] as? Int, 5)
        guard case .anchored(let data) = result else { return XCTFail("expected an anchored export") }
        XCTAssertEqual(data["sessionId"].integer, 41)
        XCTAssertEqual(data["authorityEpoch"].integer, 2)
        XCTAssertEqual(data["anchor"]["epoch"].integer, 2)
        XCTAssertEqual(data["anchor"]["at"].integer, 1_700_000_000_000)
        XCTAssertEqual(data["anchor"]["configHash"].text, hashA)
    }

    // MARK: 9. api/game/session/ prefix (PlayExperienceService.sharedPlanRequest)

    func testSharedPlanRequestBuildsGameSessionPrefixViewWithActivityAndPlayerPerspective() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"activityId":41,"sessionId":501,"perspective":"PLAYER","revision":6,"status":"RUNNING","player":{"playMode":"ROUTE","scope":"TEAM","teamId":3}}"#)
        let raw = try await playService(t, enabled: [.reads]).sharedPlanRequest(activityID: 41, token: token, finalCheck: {})
        let request = try XCTUnwrap(t.requests.first)
        let path = try XCTUnwrap(request.url?.path)
        XCTAssertTrue(path.hasPrefix("/api/game/session/"))
        XCTAssertEqual(path, "/api/game/session/view")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(queryNames(request), ["activityId", "perspective"])
        XCTAssertEqual(queryValue(request, "activityId"), "41")
        XCTAssertEqual(queryValue(request, "perspective"), "PLAYER")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(raw["sessionId"].integer, 501)
        XCTAssertEqual(raw["revision"].integer, 6)
        XCTAssertEqual(raw["player"]["scope"].text, "TEAM")
        XCTAssertEqual(raw["player"]["teamId"].integer, 3)
    }
}

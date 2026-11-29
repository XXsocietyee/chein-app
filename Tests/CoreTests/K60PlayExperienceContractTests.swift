import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the `PlayExperienceService` routes under `api/play/*`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 18). Each test drives the real
/// Core service through a recording transport and pins the HTTP method, the query/body parameter
/// names and the fields decoded from a realistic fixture.
@MainActor final class K60PlayExperienceContractTests: XCTestCase {
    private final class ExperienceRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let experienceBase = URL(string: "https://play.test/")!

    private func experience(_ t: ExperienceRecorder) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: experienceBase), transport: t,
                              enabled: [.reads, .hints, .tags])
    }

    private func experienceEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func experienceQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func experienceQueryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first { $0.name == key }?.value
    }

    private func experienceMultipartNames(_ request: URLRequest) -> Set<String> {
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var names: Set<String> = []
        for chunk in body.components(separatedBy: "name=\"").dropFirst() {
            if let end = chunk.firstIndex(of: "\"") { names.insert(String(chunk[..<end])) }
        }
        return names
    }

    private func experienceJSONKeys(_ request: URLRequest) -> Set<String> {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [] }
        return Set(object.keys)
    }

    // MARK: reads

    func testNodesIsGetWithTopicIDAndDecodesRouteAndExtras() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"topicId":12,"topicName":"Old Town Walk","topicDesc":"Six stops by the canal","mode":1,"playable":true,"registered":true,"total":2,"doneCount":1,"timeNote":"About 90 min","nodes":[{"nodeId":41,"name":"Stone bridge","done":true,"address":"Canal Rd 3"},{"nodeId":42,"name":"Old gate","done":false,"hint1":"Look up at the lintel","hintCost":10}],"publishedConfigVersion":7}"#)
        let document = try await experience(t).nodes(scope: .topic(12), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/nodes")
        XCTAssertEqual(experienceQueryNames(request), ["topicId"])
        XCTAssertEqual(experienceQueryValue(request, "topicId"), "12")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(document.base.topicID, 12)
        XCTAssertEqual(document.base.topicName, "Old Town Walk")
        XCTAssertEqual(document.base.topicDescription, "Six stops by the canal")
        XCTAssertEqual(document.base.mode, 1)
        XCTAssertEqual(document.base.playable, true)
        XCTAssertEqual(document.base.registered, true)
        XCTAssertEqual(document.base.total, 2)
        XCTAssertEqual(document.base.doneCount, 1)
        XCTAssertEqual(document.base.timeNote, "About 90 min")
        XCTAssertEqual(document.base.nodes.map(\.id), [41, 42])
        XCTAssertEqual(document.base.nodes.first?.name, "Stone bridge")
        XCTAssertEqual(document.base.nodes.first?.done, true)
        XCTAssertEqual(document.extras[42]?.hint1, "Look up at the lintel")
        XCTAssertEqual(document.extras[42]?.hintCost, 10)
        XCTAssertEqual(document.contentVersion, "p7")
    }

    func testHistoryIsGetWithTopicAndZeroActivityAndDecodesVisitedChapters() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"readOnly":true,"mode":2,"storyUnlocked":2,"storyTotal":5,"chapters":[{"chapterId":3,"name":"The canal","sortId":1,"description":"Where it began","blocks":[{"type":"text","content":"The water was still."}]}],"nodes":[{"nodeId":41,"name":"Stone bridge","chapterId":3,"address":"Canal Rd 3","fragmentText":"A torn ticket","visitTime":1764380000000,"visitedByTeam":true}]}"#)
        let history = try await experience(t).freeExplorationHistory(topicID: 12, activityID: nil, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/history")
        XCTAssertEqual(experienceQueryNames(request), ["topicId", "activityId"])
        XCTAssertEqual(experienceQueryValue(request, "activityId"), "0")
        XCTAssertEqual(history.storyUnlocked, 2)
        XCTAssertEqual(history.storyTotal, 5)
        let chapter = try XCTUnwrap(history.chapters.first)
        XCTAssertEqual(chapter.chapterID, 3)
        XCTAssertEqual(chapter.name, "The canal")
        XCTAssertEqual(chapter.sortID, 1)
        XCTAssertEqual(chapter.description, "Where it began")
        XCTAssertEqual(chapter.blocks.count, 1)
        let node = try XCTUnwrap(history.nodes.first)
        XCTAssertEqual(node.nodeID, 41)
        XCTAssertEqual(node.chapterID, 3)
        XCTAssertEqual(node.address, "Canal Rd 3")
        XCTAssertEqual(node.fragmentText, "A torn ticket")
        XCTAssertEqual(node.visitTime, .epochMilliseconds(1764380000000))
        XCTAssertEqual(node.visitedByTeam, true)
    }

    func testRouteStateIsGetWithActivityIDAndDecodesBranchGraph() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"routeState":{"routeMode":"BRANCH_GRAPH","sessionId":77,"status":"ACTIVE","version":4,"currentNodeId":42,"recommendedNodeId":43,"nodeStates":{"41":"COMPLETED","42":"PLAYABLE","43":"DISCOVERED_LOCKED"},"lockReasons":{"43":"Finish the gate first"}}}"#)
        let route = try await experience(t).route(scope: .activity(41), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/route-state")
        XCTAssertEqual(experienceQueryNames(request), ["activityId"])
        XCTAssertEqual(experienceQueryValue(request, "activityId"), "41")
        XCTAssertTrue(route.isBranch)
        XCTAssertEqual(route.sessionID, 77)
        XCTAssertEqual(route.status, "ACTIVE")
        XCTAssertEqual(route.version, 4)
        XCTAssertEqual(route.currentNodeID, 42)
        XCTAssertEqual(route.recommendedNodeID, 43)
        XCTAssertEqual(route.nodeStates[41], "COMPLETED")
        XCTAssertEqual(route.nodeStates[43], "DISCOVERED_LOCKED")
        XCTAssertEqual(route.lockReasons[43], "Finish the gate first")
    }

    func testEndingIsGetWithTopicIDAndDecodesOpenerAndFragments() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"opener":"The canal kept its secret.","fragments":[{"step":1,"name":"Stone bridge","nodeId":41,"text":"A torn ticket"},{"step":2,"name":"Old gate","nodeId":42}]}"#)
        let ending = try await experience(t).ending(scope: .topic(12), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/ending")
        XCTAssertEqual(experienceQueryNames(request), ["topicId"])
        XCTAssertEqual(ending.opener, "The canal kept its secret.")
        XCTAssertTrue(ending.hasStory)
        XCTAssertEqual(ending.fragments.map(\.step), [1, 2])
        XCTAssertEqual(ending.fragments.first?.name, "Stone bridge")
        XCTAssertEqual(ending.fragments.first?.nodeId, 41)
        XCTAssertEqual(ending.fragments.first?.text, "A torn ticket")
        XCTAssertNil(ending.fragments[1].text)
    }

    func testLeaderboardIsGetWithActivityIDAndDecodesRowsAndMe() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"list":[{"memberId":5,"rank":1,"nickname":"Lin","score":980,"rankPercentage":"Top 1%"},{"memberId":2,"rank":2,"nickname":"Me","score":760,"rankPercentage":"Top 10%"}],"me":{"memberId":2,"rank":2,"nickname":"Me","score":760,"rankPercentage":"Top 10%"}}"#)
        let board = try await experience(t).leaderboard(scope: .activity(41), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/leaderboard")
        XCTAssertEqual(experienceQueryNames(request), ["activityId"])
        XCTAssertEqual(board.entries.map(\.id), [5, 2])
        XCTAssertEqual(board.entries.first?.rank, 1)
        XCTAssertEqual(board.entries.first?.name, "Lin")
        XCTAssertEqual(board.entries.first?.score, 980)
        XCTAssertEqual(board.entries.first?.rankPercentage, "Top 1%")
        XCTAssertEqual(board.me.id, 2)
        XCTAssertEqual(board.me.rank, 2)
        XCTAssertEqual(board.me.score, 760)
    }

    func testRunSessionIsGetWithTopicIDAndDecodesPausedRecord() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"runState":"PAUSED","elapsedSeconds":620,"savedAt":1764380000000}"#)
        let paused = try await experience(t).readPaused(scope: .topic(12), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/run-session")
        XCTAssertEqual(experienceQueryNames(request), ["topicId"])
        let record = try XCTUnwrap(paused.record)
        XCTAssertEqual(record.elapsedSeconds, 620)
        XCTAssertEqual(record.savedAt, 1764380000000)
        XCTAssertEqual(paused.endedAt, 0)
    }

    func testRunSessionListIsGetWithoutQueryAndDecodesContinueRows() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"[{"activityId":0,"topicId":12,"elapsedSeconds":300,"title":"Old Town Walk"},{"activityId":41,"topicId":12,"elapsedSeconds":-5,"title":"Club night"},{"title":"No scope"}]"#)
        let runs = try await experience(t).pausedList(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/run-session/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(runs.count, 2)
        XCTAssertEqual(runs[0].scope, .topic(12))
        XCTAssertEqual(runs[0].elapsedSeconds, 300)
        XCTAssertEqual(runs[0].title, "Old Town Walk")
        XCTAssertEqual(runs[1].scope, .activity(41))
        XCTAssertNil(runs[1].elapsedSeconds)
        XCTAssertEqual(runs[1].title, "Club night")
    }

    func testOperatingSystemIsGetOnTopicPathAndKeepsTopicEcho() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"topicId":12,"osName":"Canal OS","modules":[{"key":"radio","title":"Night radio"}]}"#)
        let raw = try await experience(t).operatingSystem(topicID: 12, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/os/12")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(raw["topicId"].integer, 12)
        XCTAssertEqual(raw["osName"].text, "Canal OS")
        XCTAssertEqual(raw["modules"].array?.count, 1)
        XCTAssertEqual(raw["modules"].array?.first?["title"].text, "Night radio")
    }

    func testActionContextIsGetWithScopeAndNodeAndDecodesSharedRuntime() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"routeSessionId":77,"expectedRouteVersion":4,"runtimeInstance":"rt-canal-1","authorityEpoch":3}"#)
        let context = try await experience(t).actionContext(scope: .activity(41), nodeID: 42, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/action-context")
        XCTAssertEqual(experienceQueryNames(request), ["activityId", "nodeId"])
        XCTAssertEqual(experienceQueryValue(request, "nodeId"), "42")
        XCTAssertEqual(context.routeSessionID, 77)
        XCTAssertEqual(context.expectedRouteVersion, 4)
        XCTAssertEqual(context.runtimeInstance, "rt-canal-1")
        XCTAssertEqual(context.authorityEpoch, 3)
    }

    func testContentManifestIsGetWithTopicAndRevisionAndDecodesStationsAndAssets() async throws {
        let t = ExperienceRecorder()
        let sha = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        t.reply = experienceEnvelope(#"{"status":"REVISION","topicId":12,"contentRevisionId":5,"revisionNo":2,"schemaVersion":1,"contentSha256":""# + sha + #"","onlineRequired":false,"requiredCapabilities":[{"key":"camera"}],"stations":[{"nodeId":42,"nodeName":"Old gate","scope":"ROUTE","scanReady":true}],"assets":[{"assetKey":"node:42:storyImg","url":"https://cdn.test/gate.jpg","bytes":2048,"mime":"image/jpeg","priority":1,"scope":"START","textAlternative":"The old gate at dusk","verified":false}]}"#)
        let manifest = try await experience(t).contentManifest(scope: .topic(12), revisionID: 5, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/content-manifest")
        XCTAssertEqual(experienceQueryNames(request), ["topicId", "revisionId"])
        XCTAssertEqual(experienceQueryValue(request, "revisionId"), "5")
        XCTAssertEqual(manifest.status, .revision)
        XCTAssertEqual(manifest.topicID, 12)
        XCTAssertNil(manifest.activityID)
        XCTAssertEqual(manifest.contentRevisionID, 5)
        XCTAssertEqual(manifest.revisionNo, 2)
        XCTAssertEqual(manifest.schemaVersion, 1)
        XCTAssertEqual(manifest.contentSha256, sha)
        XCTAssertFalse(manifest.onlineRequired)
        XCTAssertEqual(manifest.requiredCapabilityKeys, ["camera"])
        let station = try XCTUnwrap(manifest.stations.first)
        XCTAssertEqual(station.nodeID, 42)
        XCTAssertEqual(station.nodeName, "Old gate")
        XCTAssertEqual(station.scope, .route)
        XCTAssertTrue(station.scanReady)
        let asset = try XCTUnwrap(manifest.assets.first)
        XCTAssertEqual(asset.assetKey, "node:42:storyImg")
        XCTAssertEqual(asset.url?.absoluteString, "https://cdn.test/gate.jpg")
        XCTAssertNil(asset.sha256)
        XCTAssertEqual(asset.bytes, 2048)
        XCTAssertEqual(asset.mime, "image/jpeg")
        XCTAssertEqual(asset.priority, 1)
        XCTAssertEqual(asset.scope, .start)
        XCTAssertEqual(asset.textAlternative, "The old gate at dusk")
        XCTAssertFalse(asset.verified)
    }

    func testActionReceiptIsGetWithScopeNodeAndActionIDAndDecodesConfirmedAndPending() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"routeActionId":"act-canal-1","nodeId":42,"applied":true,"routeVersion":5}"#)
        let confirmed = try await experience(t).originalActionReceipt(scope: .topic(12), nodeID: 42, routeActionID: "act-canal-1", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/action-receipt")
        XCTAssertEqual(experienceQueryNames(request), ["topicId", "nodeId", "routeActionId"])
        XCTAssertEqual(experienceQueryValue(request, "routeActionId"), "act-canal-1")
        guard case .confirmed(let payload) = confirmed else { return XCTFail("expected confirmed receipt") }
        XCTAssertEqual(payload["nodeId"].integer, 42)
        XCTAssertEqual(payload["applied"].bool, true)
        XCTAssertEqual(payload["routeVersion"].integer, 5)
        t.reply = Data(#"{"code":520,"msg":"pending"}"#.utf8)
        let pending = try await experience(t).originalActionReceipt(scope: .topic(12), nodeID: 42, routeActionID: "act-canal-1", token: "test-token")
        XCTAssertEqual(pending, .pending)
    }

    // MARK: hints

    func testHintUnlockIsMultipartPostWithScopeAndNodeAndDecodesHints() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"hints":["Look up at the lintel","Count the lions"],"cost":10,"hintCount":2}"#)
        let receipt = try await experience(t).hint(scope: .topic(12), nodeID: 42, level: nil, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/hint/unlock")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertEqual(experienceMultipartNames(request), ["topicId", "nodeId"])
        XCTAssertEqual(receipt.hints, ["Look up at the lintel", "Count the lions"])
        XCTAssertEqual(receipt.cost, 10)
        XCTAssertEqual(receipt.hintCount, 2)
        XCTAssertNil(receipt.level)
    }

    func testPuzzleHintIsMultipartPostWithLevelAndDecodesScoreCap() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"hint":"The year is on the bell","level":2,"cost":0,"scoreCap":80}"#)
        let receipt = try await experience(t).hint(scope: .activity(41), nodeID: 42, level: 2, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/puzzle/hint")
        XCTAssertEqual(experienceMultipartNames(request), ["activityId", "nodeId", "level"])
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("name=\"level\"\r\n\r\n2\r\n"))
        XCTAssertEqual(receipt.hints, ["The year is on the bell"])
        XCTAssertEqual(receipt.level, 2)
        XCTAssertEqual(receipt.cost, 0)
        XCTAssertEqual(receipt.scoreCap, 80)
    }

    func testPuzzleRevealIsMultipartPostWithRouteAdvanceFields() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"nodeId":42,"answer":"1907","revealed":true,"score":0}"#)
        let advance = try PlayRouteAdvance(actionID: "act-canal-2", expectedVersion: 4)
        let raw = try await experience(t).reveal(scope: .topic(12), nodeID: 42, advance: advance, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/puzzle/reveal")
        XCTAssertEqual(experienceMultipartNames(request), ["topicId", "nodeId", "routeActionId", "expectedRouteVersion"])
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("name=\"routeActionId\"\r\n\r\nact-canal-2\r\n"))
        XCTAssertTrue(body.contains("name=\"expectedRouteVersion\"\r\n\r\n4\r\n"))
        XCTAssertEqual(raw["answer"].text, "1907")
        XCTAssertEqual(raw["revealed"].bool, true)
    }

    // MARK: help ladder

    func testHelpIsGetWithRunAndNodeAndReturnsLayer() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"runId":77,"nodeId":42,"freeLeft":1,"rows":[{"level":1,"title":"Nudge","cost":0},{"level":2,"title":"Strong hint","cost":20}]}"#)
        let reply = try await experience(t).help(.view, runID: 77, nodeID: 42, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/help")
        XCTAssertEqual(experienceQueryNames(request), ["runId", "nodeId"])
        XCTAssertEqual(experienceQueryValue(request, "runId"), "77")
        guard case .ok(let data) = reply else { return XCTFail("expected help layer") }
        XCTAssertEqual(data["freeLeft"].integer, 1)
        XCTAssertEqual(data["rows"].array?.count, 2)
    }

    func testHelpReceiptIsGetWithRunAndNodeAndReturnsUsedLevels() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"runId":77,"nodeId":42,"usedLevels":[1],"skipped":false}"#)
        let reply = try await experience(t).help(.receipt, runID: 77, nodeID: 42, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/help/receipt")
        XCTAssertEqual(experienceQueryNames(request), ["runId", "nodeId"])
        guard case .ok(let data) = reply else { return XCTFail("expected help receipt") }
        XCTAssertEqual(data["usedLevels"].array?.count, 1)
        XCTAssertEqual(data["skipped"].bool, false)
    }

    func testHelpUseIsJSONPostWithLevelActionAndRequestID() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"level":1,"hint":"Look up at the lintel","charged":0,"freeLeft":0}"#)
        let reply = try await experience(t).help(.use(level: 1, requestID: "help-use-1"), runID: 77, nodeID: 42, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/help/use")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(experienceJSONKeys(request), ["runId", "nodeId", "level", "action", "requestId"])
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("\"action\":\"HELP\""))
        XCTAssertTrue(body.contains("\"requestId\":\"help-use-1\""))
        guard case .ok(let data) = reply else { return XCTFail("expected help use reply") }
        XCTAssertEqual(data["hint"].text, "Look up at the lintel")
        XCTAssertEqual(data["freeLeft"].integer, 0)
    }

    func testHelpSkipIsJSONPostWithRunNodeAndRequestIDAndKeepsRefusalReason() async throws {
        let t = ExperienceRecorder()
        t.reply = Data(#"{"code":409,"msg":"Already skipped","reasonCode":"HELP_ALREADY_SKIPPED"}"#.utf8)
        let reply = try await experience(t).help(.skip(requestID: "help-skip-1"), runID: 77, nodeID: 42, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/help/skip")
        XCTAssertEqual(experienceJSONKeys(request), ["runId", "nodeId", "requestId"])
        XCTAssertEqual(reply, .refused(code: 409, reason: "HELP_ALREADY_SKIPPED", message: "Already skipped"))
    }

    // MARK: tags

    func testTagRevokeIsPostWithoutBodyOnTagPathAndKeepsRevokedEcho() async throws {
        let t = ExperienceRecorder()
        t.reply = experienceEnvelope(#"{"id":8,"status":"REVOKED","tagKey":"night_owl"}"#)
        let raw = try await experience(t).revokeTag(tagID: 8, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/tag/8/revoke")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(raw["id"].integer, 8)
        XCTAssertEqual(raw["status"].text, "REVOKED")
        XCTAssertEqual(raw["tagKey"].text, "night_owl")
    }
}

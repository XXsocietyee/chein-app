import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the G6 AI routes (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 11):
/// roam / topic NPC profile and event line (`utils/roam-npc-coordinator.js`, `pages/topic/index/index.js`), the shared
/// NPC chat shell (`subpackageMember/components/cy/npc-chat`), the V2 AI theme draft (`pages/publish/simple`,
/// `pages/publish/utils/ai-theme-draft-journal.js`) and the author-write receipt (`utils/author-write-recovery.js`).
/// Drives the real `G6CapabilitySource` through a recording transport. Synthetic hosts and tokens only.
@MainActor final class K60AINPCThemeDraftContractTests: XCTestCase {
    private final class G6Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let g6Token = "synthetic-g6-token"
    private let chatRequestID = "0f8fad5b-d9cb-469f-a165-70867728950e"
    private let prepareKey = "1b9d6bcd-bbfd-4b2d-9b5d-ab8dfbbd4bed"
    private let serverRequestID = "td2_0123456789abcdef0123456789abcdef"

    private func g6Source(_ t: G6Recorder) throws -> G6CapabilitySource {
        G6CapabilitySource(configuration: try APIConfiguration(baseURL: URL(string: "https://ai.example.test")!), transport: t,
                           admission: { _ in }) // wire format only; AIFeatureRoutesTests checks the gate
    }

    private func g6Query(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var out: [String: String] = [:]
        for item in parts.queryItems ?? [] { out[item.name] = item.value ?? "" }
        return out
    }

    private func g6Body(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: NPC

    func testNPCProfileGlobalIsGetWithScopeGlobalAndDecodesFirstProfileID() async throws {
        let t = G6Recorder()
        t.replies = [#"{"code":200,"data":{"npcs":[{"profileId":31,"name":"西湖说书人","avatar":"https://cdn.example.test/npc31.png"}]}}"#]
        let envelope = try await g6Source(t).npcGlobalProfile(token: g6Token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/profile")
        XCTAssertEqual(g6Query(request), ["scope": "global"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), g6Token)
        XCTAssertTrue(envelope.ok)
        XCTAssertEqual(G6RoamNPCCoordinator.profileID(in: envelope), "31")
    }

    func testNPCProfileNodeIsGetWithScopeNodeAndNodeIDAndBuildsStoryCharacters() async throws {
        let t = G6Recorder()
        t.replies = [#"{"code":200,"data":{"npcs":[{"profileId":"41","name":"茶馆掌柜","avatar":"https://cdn.example.test/npc41.png"},{"profileId":"42","name":"茶馆掌柜"},{"profileId":"43","name":"船娘阿秀"}]}}"#]
        let envelope = try await g6Source(t).npcNodeProfiles(nodeID: 21, token: g6Token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/profile")
        XCTAssertEqual(g6Query(request), ["scope": "node", "nodeId": "21"])
        let rows = try XCTUnwrap(G6StoryCharacters.rows(in: envelope, place: " 湖滨茶馆 "))
        let characters = G6StoryCharacters.build(rows)
        XCTAssertEqual(characters.map(\.id), ["c-41", "c-43"])
        XCTAssertEqual(characters.map(\.name), ["茶馆掌柜", "船娘阿秀"])
        XCTAssertEqual(characters.first?.avatar, "https://cdn.example.test/npc41.png")
        XCTAssertEqual(characters.first?.place, "湖滨茶馆")
    }

    func testNPCEventIsGetWithProfileEventTypeAndCacheOnlyAndDecodesLine() async throws {
        let t = G6Recorder()
        t.replies = [#"{"code":200,"data":{"line":"欢迎回到断桥，今天的雾很适合听故事。"}}"#]
        let envelope = try await g6Source(t).npcEventLine(profileID: "31", eventType: "roam_milestone_25", token: g6Token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/event")
        XCTAssertEqual(g6Query(request), ["profileId": "31", "eventType": "roam_milestone_25", "cacheOnly": "true"])
        XCTAssertEqual(G6RoamNPCCoordinator.line(in: envelope), "欢迎回到断桥，今天的雾很适合听故事。")
    }

    func testNPCChatIsPostJSONWithRequestIDBizIDTrimmedMessageAndDecodesReply() async throws {
        let t = G6Recorder()
        t.replies = [#"{"code":200,"data":{"requestId":"0f8fad5b-d9cb-469f-a165-70867728950e","outcomeStatus":"SUCCEEDED","safetyDecision":"PASS","safeText":"往前走两百米就是雷峰塔的观景台。"}}"#]
        let envelope = try await g6Source(t).npcChat(requestID: chatRequestID, bizID: 7, message: "  下一站怎么走？  ", token: g6Token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/chat")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.timeoutInterval, 30)
        let body = try g6Body(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "bizId", "message"])
        XCTAssertEqual(body["requestId"] as? String, chatRequestID)
        XCTAssertEqual(body["bizId"] as? Int, 7)
        XCTAssertEqual(body["message"] as? String, "下一站怎么走？")
        let reply = G6NPCChat.reply(envelope, requestID: chatRequestID)
        XCTAssertEqual(reply.state, .delivering)
        XCTAssertEqual(reply.safeText, "往前走两百米就是雷峰塔的观景台。")
    }

    func testNPCChatRequestIsGetWithRequestIDScopeBizIDAndNeverResends() async throws {
        let t = G6Recorder()
        t.replies = [#"{"code":200,"data":{"requestId":"0f8fad5b-d9cb-469f-a165-70867728950e","outcomeStatus":"FAILED","errorCode":"RATE_LIMITED","safeText":"今天聊得有点多，明天再来吧。"}}"#]
        let envelope = try await g6Source(t).npcChatRequest(requestID: chatRequestID, scope: "roam", bizID: 7, token: g6Token)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/chat/request")
        XCTAssertEqual(g6Query(request), ["requestId": chatRequestID, "scope": "roam", "bizId": "7"])
        XCTAssertNil(request.httpBody)
        let reply = G6NPCChat.reply(envelope, requestID: chatRequestID)
        XCTAssertEqual(reply.state, .rateLimited)
        XCTAssertEqual(reply.safeText, "今天聊得有点多，明天再来吧。")
    }

    // MARK: AI theme draft V2

    func testThemeDraftPrepareIsPostJSONWithPrepareKeyIdeaProductTypeAndDecodesView() async throws {
        let t = G6Recorder()
        t.replies = [#"{"code":200,"data":{"requestId":"td2_0123456789abcdef0123456789abcdef","state":"PREPARED","reasonCode":null,"productType":2,"replayed":false,"contextAvailable":true,"resultAvailable":false,"executeBefore":"2026-11-29T10:15:00Z","resultExpiresAt":null,"result":null}}"#]
        let envelope = try await g6Source(t).aiDraftPrepare(prepareKey: prepareKey, idea: "  西湖夜游，寻找断桥传说  ", productType: 2, token: g6Token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/theme/draft/prepare")
        let body = try g6Body(request)
        XCTAssertEqual(Set(body.keys), ["prepareKey", "idea", "productType"])
        XCTAssertEqual(body["prepareKey"] as? String, prepareKey)
        XCTAssertEqual(body["idea"] as? String, "西湖夜游，寻找断桥传说")
        XCTAssertEqual(body["productType"] as? Int, 2)
        let view = try XCTUnwrap(G6AIThemeDraftView(envelope.data))
        XCTAssertEqual(view.requestID, serverRequestID)
        XCTAssertEqual(view.state, "PREPARED")
        XCTAssertEqual(view.productType, 2)
        XCTAssertFalse(view.resultAvailable)
        XCTAssertTrue(view.contextAvailable)
        XCTAssertNotNil(view.executeBefore)
        XCTAssertNil(view.resultExpiresAt)
    }

    func testThemeDraftExecuteIsPostJSONWithOnlyRequestIDAndDecodesSucceededResult() async throws {
        let t = G6Recorder()
        t.replies = [#"{"code":200,"data":{"requestId":"td2_0123456789abcdef0123456789abcdef","state":"SUCCEEDED","reasonCode":null,"productType":2,"replayed":false,"contextAvailable":true,"resultAvailable":true,"executeBefore":"2026-11-29T10:15:00Z","resultExpiresAt":"2026-11-30T10:00:00Z","result":{"title":"断桥夜话","subtitle":"雾里寻白娘子","nodes":[{"name":"断桥残雪"}]}}}"#]
        let envelope = try await g6Source(t).aiDraftExecute(requestID: serverRequestID, token: g6Token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/theme/draft/execute")
        let body = try g6Body(request)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual(body["requestId"] as? String, serverRequestID)
        let view = try XCTUnwrap(G6AIThemeDraftView(envelope.data))
        XCTAssertEqual(view.state, "SUCCEEDED")
        XCTAssertTrue(view.resultAvailable)
        XCTAssertNotNil(view.resultExpiresAt)
        let resultJSON = try XCTUnwrap(view.resultJSON)
        let result = try XCTUnwrap(try JSONSerialization.jsonObject(with: resultJSON) as? [String: Any])
        XCTAssertEqual(result["title"] as? String, "断桥夜话")
        XCTAssertEqual((result["nodes"] as? [Any])?.count, 1)
    }

    func testThemeDraftRequestIsGetByRequestIDOrByPrepareKeyAndDecodesView() async throws {
        let t = G6Recorder()
        let processing = #"{"code":200,"data":{"requestId":"td2_0123456789abcdef0123456789abcdef","state":"PROCESSING","reasonCode":null,"productType":1,"replayed":true,"contextAvailable":true,"resultAvailable":false,"executeBefore":"2026-11-29T10:15:00Z","resultExpiresAt":null,"result":null}}"#
        t.replies = [processing, processing]
        let source = try g6Source(t)
        let byID = try await source.aiDraftRequest(requestID: serverRequestID, prepareKey: nil, token: g6Token)
        _ = try await source.aiDraftRequest(requestID: nil, prepareKey: prepareKey, token: g6Token)
        XCTAssertEqual(t.requests.map { $0.httpMethod ?? "" }, ["GET", "GET"])
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/ai/theme/draft/request", "/api/ai/theme/draft/request"])
        XCTAssertEqual(g6Query(t.requests[0]), ["requestId": serverRequestID])
        XCTAssertEqual(g6Query(t.requests[1]), ["prepareKey": prepareKey])
        let view = try XCTUnwrap(G6AIThemeDraftView(byID.data))
        XCTAssertEqual(view.state, "PROCESSING")
        XCTAssertTrue(view.replayed)
        XCTAssertEqual(view.productType, 1)
    }

    func testThemeDraftRecoveryIsGetWithOptionalBeforeIDAndDecodesItems() async throws {
        let t = G6Recorder()
        let page = #"{"code":200,"data":{"items":[{"cursor":"9","prepareKey":"1b9d6bcd-bbfd-4b2d-9b5d-ab8dfbbd4bed","requestId":"td2_0123456789abcdef0123456789abcdef","state":"SUCCEEDED","reasonCode":null,"productType":2,"createdAt":"2026-11-28T08:05:00Z","executeBefore":"2026-11-28T08:20:00Z","resultExpiresAt":"2026-11-29T08:05:00Z"},{"cursor":"7","prepareKey":"2c9d6bcd-bbfd-4b2d-9b5d-ab8dfbbd4bed","requestId":"td2_fedcba9876543210fedcba9876543210","state":"FAILED","reasonCode":"QUOTA_EXHAUSTED","productType":1,"createdAt":"2026-11-27T21:40:00Z","executeBefore":"2026-11-27T21:55:00Z","resultExpiresAt":null}],"nextCursor":null}}"#
        t.replies = [page, #"{"code":200,"data":{"items":[],"nextCursor":null}}"#]
        let source = try g6Source(t)
        let first = try await source.aiDraftRecovery(beforeID: nil, token: g6Token)
        _ = try await source.aiDraftRecovery(beforeID: "7", token: g6Token)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/ai/theme/draft/recovery", "/api/ai/theme/draft/recovery"])
        XCTAssertEqual(t.requests[0].httpMethod, "GET")
        XCTAssertNil(t.requests[0].url?.query)
        XCTAssertEqual(g6Query(t.requests[1]), ["beforeId": "7"])
        let decoded = try XCTUnwrap(G6AIThemeDraftRecoveryPage(first.data, before: nil))
        XCTAssertEqual(decoded.items.map(\.cursor), ["9", "7"])
        XCTAssertEqual(decoded.items[0].state, "SUCCEEDED")
        XCTAssertEqual(decoded.items[1].reasonCode, "QUOTA_EXHAUSTED")
        XCTAssertEqual(decoded.items[1].productType, 1)
        XCTAssertEqual(decoded.items[0].createdAtText, "2026-11-28 08:05")
        XCTAssertNil(decoded.nextCursor)
    }

    // MARK: author-write receipt

    func testAuthorWriteReceiptIsGetWithOperationAndRequestIDAndDecidesFoundOrReplay() async throws {
        let t = G6Recorder()
        t.replies = [
            #"{"code":200,"data":{"operation":"NPC_CHAT_DELETE","requestId":"aw-7f3c2a","state":"FOUND","response":{"deleted":3}}}"#,
            #"{"code":200,"data":{"operation":"NPC_CHAT_DELETE","requestId":"aw-7f3c2a","state":"UNKNOWN"}}"#
        ]
        let intent = G6AuthorWrite.Intent(owner: "9", bucket: "npc-delete", requestId: "aw-7f3c2a", operation: "NPC_CHAT_DELETE",
                                          endpoint: "/api/ai/npc/chat/data/delete", bodyJSON: #"{"requestId":"aw-7f3c2a"}"#)
        let source = try g6Source(t)
        let found = try await source.authorWriteReceipt(operation: intent.operation, requestID: intent.requestId, token: g6Token)
        let unknown = try await source.authorWriteReceipt(operation: intent.operation, requestID: intent.requestId, token: g6Token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/author-write/receipt")
        XCTAssertEqual(g6Query(request), ["operation": "NPC_CHAT_DELETE", "requestId": "aw-7f3c2a"])
        XCTAssertNil(request.httpBody)
        guard case .found(let responseJSON) = G6AuthorWrite.decide(found, intent: intent) else { return XCTFail("expected FOUND") }
        let response = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(responseJSON)) as? [String: Any])
        XCTAssertEqual(response["deleted"] as? Int, 3)
        XCTAssertEqual(G6AuthorWrite.decide(unknown, intent: intent), .replay)
    }
}

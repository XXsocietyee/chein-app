import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the player-to-shop-NPC chat (MP `pages/play/index` NPC dialogue):
/// `POST api/ai/npc/shop-chat` (JSON) and `POST api/ai/npc/voice-chat` (multipart).
/// Drives the real `ShopNPCHTTPClient` through the real `ShopNPCAuthenticatedHTTPTransport` and a recording
/// `HTTPTransport`. Gates are opened only through this test's own grants. Synthetic host and token only.
@MainActor final class K60ShopNPCChatContractTests: XCTestCase {
    private final class K60ShopNPCRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let shopRequestID = "3F2504E0-4F89-41D3-9A0C-0305E82C3301"

    private func shopScope() -> ShopNPCScope {
        ShopNPCScope(sessionID: "k60:play:session:8", accountID: "31", roleID: "player", accessRevision: 1, nodeID: ShopNPCNodeID(17)!)
    }

    private func shopGrants(voice: Bool) -> ShopNPCGrants {
        var value = ShopNPCGrants()
        value.server = true; value.provider = true; value.legal = true; value.access = true
        if voice { value.voiceTransmission = true; value.voiceFormatVerified = true }
        return value
    }

    private func shopClient(_ t: K60ShopNPCRecorder, voice: Bool, enabled: Bool = true) throws -> ShopNPCHTTPClient {
        let binding = try ShopNPCHostSession(scope: shopScope(), token: "synthetic-npc-token")
        let grants = shopGrants(voice: voice)
        let adapter = ShopNPCAuthenticatedHTTPTransport(configuration: try APIConfiguration(baseURL: URL(string: "https://npc.example.test/")!),
            transport: t, productionWritesEnabled: enabled, currentSession: { binding }, currentGrants: { grants })
        return ShopNPCHTTPClient(transport: adapter)
    }

    private func shopFormNames(_ request: URLRequest) -> Set<String> {
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return [] }
        let pattern = try? NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..., in: text)
        let matches = pattern?.matches(in: text, range: range) ?? []
        return Set(matches.compactMap { Range($0.range(at: 1), in: text).map { String(text[$0]) } })
    }

    func testShopChatIsJSONPostWithRequestIDNodeIDMessageAndDecodesReplyRelationEffects() async throws {
        let t = K60ShopNPCRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":{"requestId":"3F2504E0-4F89-41D3-9A0C-0305E82C3301","outcomeStatus":"SUCCEEDED","safetyDecision":"PASS","retryable":false,"safeText":"欢迎光临，今天的桂花拿铁第二杯半价。","relation":{"name":"店长阿梅","state":"ally","value":62,"line":"老朋友又来啦"},"effects":[{"type":"INC","key":"relation.trust","delta":2},{"type":"ADD_TAG","key":"tag.regular","label":"熟客"}]}}"#]
        let requestID = try XCTUnwrap(UUID(uuidString: shopRequestID))
        let reply = try await shopClient(t, voice: false).text("今天有什么推荐？", requestID: requestID, scope: shopScope())
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/shop-chat")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-npc-token")
        let bodyData = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["requestId", "nodeId", "message"])
        XCTAssertEqual(body["requestId"] as? String, shopRequestID)
        XCTAssertEqual(body["nodeId"] as? Int, 17)
        XCTAssertEqual(body["message"] as? String, "今天有什么推荐？")
        XCTAssertEqual(reply.requestID, requestID)
        XCTAssertEqual(reply.outcome, .succeeded)
        XCTAssertEqual(reply.safetyDecision, "PASS")
        XCTAssertFalse(reply.retryable)
        XCTAssertEqual(reply.text, "欢迎光临，今天的桂花拿铁第二杯半价。")
        XCTAssertNil(reply.asr)
        let relation = try XCTUnwrap(reply.relation)
        XCTAssertEqual(relation.name, "店长阿梅")
        XCTAssertEqual(relation.state, .ally)
        XCTAssertEqual(relation.value, 62)
        XCTAssertEqual(relation.line, "老朋友又来啦")
        XCTAssertEqual(reply.effects.count, 2)
        XCTAssertEqual(reply.effects[0].type, .inc)
        XCTAssertEqual(reply.effects[0].key, "relation.trust")
        XCTAssertEqual(reply.effects[0].delta, 2)
        XCTAssertEqual(reply.effects[1].type, .addTag)
        XCTAssertEqual(reply.effects[1].key, "tag.regular")
        XCTAssertEqual(reply.effects[1].label, "熟客")
    }

    func testVoiceChatIsMultipartPostWithFileNodeIDRequestIDAndDecodesASRAndReply() async throws {
        let t = K60ShopNPCRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","asr":"有没有不含咖啡因的饮品","data":{"requestId":"3F2504E0-4F89-41D3-9A0C-0305E82C3301","outcomeStatus":"SUCCEEDED","safetyDecision":"PASS","retryable":false,"safeText":"可以试试我们的洛神花茶。"}}"#]
        let requestID = try XCTUnwrap(UUID(uuidString: shopRequestID))
        let clip = try ShopNPCVoiceClip(bytes: Data("SYNTHETIC-AUDIO-BYTES".utf8), duration: 3)
        let reply = try await shopClient(t, voice: true).voice(clip, requestID: requestID, scope: shopScope())
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/voice-chat")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-npc-token")
        let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary=ShopNPC-"))
        XCTAssertEqual(shopFormNames(request), ["file", "nodeId", "requestId"])
        let bodyData = try XCTUnwrap(request.httpBody)
        let text = String(decoding: bodyData, as: UTF8.self)
        XCTAssertTrue(text.contains("filename=\"voice.m4a\""))
        XCTAssertTrue(text.contains("Content-Type: audio/mp4"))
        XCTAssertTrue(text.contains("SYNTHETIC-AUDIO-BYTES"))
        XCTAssertTrue(text.contains("name=\"nodeId\"\r\n\r\n17"))
        XCTAssertTrue(text.contains("name=\"requestId\"\r\n\r\n" + shopRequestID))
        XCTAssertEqual(reply.asr, "有没有不含咖啡因的饮品")
        XCTAssertEqual(reply.text, "可以试试我们的洛神花茶。")
        XCTAssertEqual(reply.outcome, .succeeded)
        XCTAssertNil(reply.relation)
        XCTAssertTrue(reply.effects.isEmpty)
    }

    func testRejectedReplyKeepsRetryAfterErrorCodeAndNotRunSafetyDecision() async throws {
        let t = K60ShopNPCRecorder()
        t.replies = [#"{"code":200,"data":{"requestId":"3F2504E0-4F89-41D3-9A0C-0305E82C3301","outcomeStatus":"REJECTED","safetyDecision":"NOT_RUN","retryable":true,"retryAfterSeconds":3600,"errorCode":"DAILY_LIMIT","safeText":"今天聊得够多啦，明天再来吧。"}}"#]
        let requestID = try XCTUnwrap(UUID(uuidString: shopRequestID))
        let reply = try await shopClient(t, voice: false).text("再聊一句", requestID: requestID, scope: shopScope())
        XCTAssertEqual(t.requests.first?.url?.path, "/api/ai/npc/shop-chat")
        XCTAssertEqual(reply.outcome, .rejected)
        XCTAssertTrue(reply.retryable)
        XCTAssertEqual(reply.retryAfterSeconds, 3600)
        XCTAssertEqual(reply.errorCode, "DAILY_LIMIT")
        XCTAssertEqual(reply.safetyDecision, "NOT_RUN")
        XCTAssertEqual(reply.text, "今天聊得够多啦，明天再来吧。")
    }

    func testClosedProductionGateAndTextOnlyGrantsSendNothing() async throws {
        let t = K60ShopNPCRecorder()
        let requestID = try XCTUnwrap(UUID(uuidString: shopRequestID))
        do {
            _ = try await shopClient(t, voice: false, enabled: false).text("你好", requestID: requestID, scope: shopScope())
            XCTFail("closed production gate must not dispatch shop-chat")
        } catch {
            XCTAssertEqual(error as? ShopNPCFailure, .disabled)
        }
        let clip = try ShopNPCVoiceClip(bytes: Data("SYNTHETIC-AUDIO-BYTES".utf8), duration: 3)
        do {
            _ = try await shopClient(t, voice: false).voice(clip, requestID: requestID, scope: shopScope())
            XCTFail("text-only grants must not dispatch voice-chat")
        } catch {
            XCTAssertEqual(error as? ShopNPCFailure, .disabled)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}

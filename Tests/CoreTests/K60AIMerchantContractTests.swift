import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 27): merchant AI insight
/// (MP `pages/merchant/marketing/ai-insight`) and the merchant NPC chat. Both stay behind their own gates; the
/// tests open the gates on their own service instance only. Synthetic host and token only.
@MainActor final class K60AIMerchantContractTests: XCTestCase {
    @MainActor private final class AIMerchantRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let aiMerchantBase = URL(string: "https://aimerchant.example.test/")!

    private func insightService(_ wire: AIMerchantRecorder, insight: Bool) throws -> MerchantMarketingService {
        let scope = try MerchantMarketingScope(namespace: "k60-ai-merchant", accountID: 700, epoch: 1, token: "synthetic-ai-merchant-token")
        return MerchantMarketingService(configuration: try APIConfiguration(baseURL: aiMerchantBase), transport: wire, gates: .init(reads: true, insight: insight), currentSession: { scope })
    }

    // MARK: api/ai/merchant/insight

    func testMerchantInsightIsBodylessPostAndDecodesFactsInterpretationAndSuggestions() async throws {
        let wire = AIMerchantRecorder()
        wire.replies = [#"{"code":200,"msg":"操作成功","data":{"facts":{"windowDays":30,"exposure":1280,"visits":312,"redemptions":41},"ai":{"opportunity":"周末下午到店人数最高","problem":"工作日上午几乎没有核销","suggestions":[{"title":"周末下午加一个打卡点","reason":"周末客流集中","timeSlot":"周六 14:00-17:00","audience":"城市漫游玩家","type":"topic_coop"},{"title":"更新店铺装修","type":"decor"},{"title":"写一篇探店内容","type":"unknown_kind"}]},"aiError":null,"generatedAt":"2026-11-30 09:12:00","recommendedTopics":[{"id":70,"name":"老城夜游"}],"recommendedPartners":[]}}"#]
        let value = try await insightService(wire, insight: true).insight()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/merchant/insight")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-ai-merchant-token")
        XCTAssertEqual(value.facts["visits"].integer, 312)
        XCTAssertEqual(value.opportunity, "周末下午到店人数最高")
        XCTAssertEqual(value.problem, "工作日上午几乎没有核销")
        XCTAssertNil(value.aiError)
        XCTAssertEqual(value.generatedAt, "2026-11-30 09:12:00")
        XCTAssertEqual(value.recommendedTopics.count, 1)
        XCTAssertTrue(value.recommendedPartners.isEmpty)
        XCTAssertEqual(value.suggestions.map(\.title), ["周末下午加一个打卡点", "更新店铺装修", "写一篇探店内容"])
        XCTAssertEqual(value.suggestions[0].timeSlot, "周六 14:00-17:00")
        XCTAssertEqual(value.suggestions[0].audience, "城市漫游玩家")
        XCTAssertEqual(value.suggestions[0].destination, .topicCooperation)
        XCTAssertEqual(value.suggestions[1].destination, .decoration)
        XCTAssertNil(value.suggestions[2].destination)
    }

    func testMerchantInsightWithoutFactsIsMalformedAndClosedGateSendsNothing() async throws {
        let wire = AIMerchantRecorder()
        wire.replies = [#"{"code":200,"data":{"ai":{"opportunity":"x"}}}"#]
        do {
            _ = try await insightService(wire, insight: true).insight()
            XCTFail("insight without facts accepted")
        } catch let error as MerchantMarketingFailure {
            XCTAssertEqual(error, .malformed)
        }
        let closed = AIMerchantRecorder()
        do {
            _ = try await insightService(closed, insight: false).insight()
            XCTFail("closed insight gate sent a request")
        } catch let error as MerchantMarketingFailure {
            XCTAssertEqual(error, .unavailable)
        }
        XCTAssertTrue(closed.requests.isEmpty)
    }

    // MARK: api/ai/npc/merchant-chat

    private func npcScope() -> MerchantNPCScope {
        MerchantNPCScope(accountID: 7, namespace: "k60-npc", epoch: UUID(), merchantRowID: PublicMerchantRowID(9)!, accessRevision: UUID())
    }

    private func npcClient(_ wire: AIMerchantRecorder, scope: MerchantNPCScope, chat: Bool) throws -> MerchantNPCHTTPClient {
        var grants = MerchantNPCGrants()
        grants.server = chat; grants.provider = chat; grants.legal = chat
        let transport = MerchantNPCAuthenticatedTransport(configuration: try APIConfiguration(baseURL: aiMerchantBase), transport: wire, enabled: true,
                                                          currentScope: { _ in scope }, token: { "synthetic-ai-merchant-token" }, grants: { grants })
        return MerchantNPCHTTPClient(transport: transport)
    }

    func testMerchantChatIsJSONPostWithRequestIDBizIDAndMessageAndDecodesReply() async throws {
        let scope = npcScope()
        let id = UUID()
        let wire = AIMerchantRecorder()
        wire.replies = ["{\"code\":200,\"msg\":\"ok\",\"data\":{\"requestId\":\"\(id.uuidString)\",\"outcomeStatus\":\"SUCCEEDED\",\"safetyDecision\":\"PASS\",\"safeText\":\"欢迎来店里坐坐，招牌是桂花拿铁。\",\"errorCode\":null,\"retryable\":false,\"retryAfterSeconds\":null,\"audioUrl\":\"https://cdn.example.test/npc/9.mp3\"}}"]
        let reply = try await npcClient(wire, scope: scope, chat: true).chat(message: "你们店有什么推荐？", requestID: id, scope: scope)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/merchant-chat")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-ai-merchant-token")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["requestId", "bizId", "message"])
        XCTAssertEqual(body["requestId"] as? String, id.uuidString)
        XCTAssertEqual(body["bizId"] as? Int, 9)
        XCTAssertEqual(body["message"] as? String, "你们店有什么推荐？")
        XCTAssertEqual(reply.requestID, id)
        XCTAssertTrue(reply.succeeded)
        XCTAssertEqual(reply.safeText, "欢迎来店里坐坐，招牌是桂花拿铁。")
        XCTAssertEqual(reply.successAudioURL, "https://cdn.example.test/npc/9.mp3")
        XCTAssertFalse(reply.canRetry)
    }

    func testMerchantChatForbiddenIsDispatchDenialAndClosedGrantSendsNothing() async throws {
        let scope = npcScope()
        let wire = AIMerchantRecorder()
        wire.replies = [#"{"code":403,"msg":"无权访问"}"#]
        do {
            _ = try await npcClient(wire, scope: scope, chat: true).chat(message: "hi", requestID: UUID(), scope: scope)
            XCTFail("403 business code accepted")
        } catch let denial as MerchantNPCGameDispatchDenial {
            XCTAssertEqual(denial, .forbidden)
        }
        let closed = AIMerchantRecorder()
        do {
            _ = try await npcClient(closed, scope: scope, chat: false).chat(message: "hi", requestID: UUID(), scope: scope)
            XCTFail("closed chat grant sent a request")
        } catch let error as MerchantNPCFailure {
            XCTAssertEqual(error, .disabled)
        }
        XCTAssertTrue(closed.requests.isEmpty)
        let dormant = MerchantNPCHTTPClient()
        do {
            _ = try await dormant.chat(message: "hi", requestID: UUID(), scope: scope)
            XCTFail("shipped dormant client sent a chat")
        } catch let error as MerchantNPCFailure {
            XCTAssertEqual(error, .disabled)
        }
    }
}

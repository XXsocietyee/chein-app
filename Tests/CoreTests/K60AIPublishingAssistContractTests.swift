import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the AI publishing helpers and NPC chat data (receipt
/// `docs/release/receipts/k60-contracts-r3.md`, slice 11): the pre-publish safety precheck (`pages/publish/fabu`
/// `_buildPrecheckReq` / `_classifyAiIssues`), "fill template with AI" (互动 template editor), the club AI route
/// design, and the privacy page's NPC chat data export / log deletion. Drives `PublishingAuxiliaryService` through
/// `AISafetyPrecheckRunner`, `AITemplateFillRunner`, `ClubAIDesignGenerator`, and the compliance
/// `AccountComplianceService` / `NPCChatLogDeletionService`, all through recording transports. Synthetic sessions only.
@MainActor final class K60AIPublishingAssistContractTests: XCTestCase {
    private final class AssistRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    @MainActor private final class AssistJournal: OperationPendingJournal {
        var records: [String: OperationPendingRecord] = [:]
        func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? { records[ownerKey + targetKey] }
        func write(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = record }
        func clear(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = nil }
    }

    private let assistSession = PublishingSession(namespace: "k60-assist", accountID: 901, epoch: UUID(), role: "club", region: .china)
    private let assistBaseURL = URL(string: "https://assist.example.test")!

    private func assistService(_ t: AssistRecorder) throws -> PublishingAuxiliaryService {
        let configuration = try APIConfiguration(baseURL: assistBaseURL)
        let credential = try PublishingCredentials(session: assistSession, token: "synthetic-assist-token")
        let approval = try OperationEndpointApproval(baseURL: assistBaseURL, namespace: assistSession.namespace, accountID: assistSession.accountID,
                                                     paths: ["api/ai/template/fill", "api/ai/club/design", "api/ai/safety/precheck"])
        return PublishingAuxiliaryService(configuration: configuration, transport: t, approval: approval,
                                          journal: AssistJournal(), credentials: { credential })
    }

    private func assistBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: safety precheck

    func testSafetyPrecheckIsPostJSONWithTheFourDTOKeysAndClassifiesIssues() async throws {
        let t = AssistRecorder()
        t.replies = [#"{"code":200,"data":{"issues":[{"level":"error","type":"sensitive_word","message":"正文含有联系方式"},{"level":"error","type":"timeline_conflict","message":"第2站 22:00 后已打烊"},{"level":"warn","type":"missing_cover","message":"缺少封面"},{"level":"error","type":"empty","message":""}]}}"#]
        let session = assistSession
        let runner = AISafetyPrecheckRunner(service: try assistService(t), session: { session })
        let verdict = await runner.run(AISafetyPrecheckRequest.fields(text: "周六一起去断桥夜跑，加我微信"))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/safety/precheck")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try assistBody(request)
        XCTAssertEqual(Set(body.keys), ["title", "subtitle", "description", "nodes"])
        XCTAssertEqual(body["description"] as? String, "周六一起去断桥夜跑，加我微信")
        XCTAssertEqual((body["nodes"] as? [Any])?.count, 0)
        XCTAssertEqual(verdict.blocking.map(\.type), ["sensitive_word"])
        XCTAssertEqual(verdict.advisory.map(\.message), ["第2站 22:00 后已打烊"])
        XCTAssertNil(verdict.skip)
        XCTAssertFalse(verdict.allowsPublish)
    }

    func testSafetyPrecheckQuotaMessageSkipsWithoutBlocking() async throws {
        let t = AssistRecorder()
        t.replies = [#"{"code":429,"msg":"今日AI次数已用完"}"#]
        let session = assistSession
        let runner = AISafetyPrecheckRunner(service: try assistService(t), session: { session })
        let verdict = await runner.run(AISafetyPrecheckRequest.fields(text: "西湖夜游"))
        XCTAssertEqual(t.requests.first?.url?.path, "/api/ai/safety/precheck")
        XCTAssertEqual(verdict.skip, .quota)
        XCTAssertTrue(verdict.allowsPublish)
    }

    // MARK: template fill

    func testTemplateFillIsPostJSONWithShopNameExtraNoteCategoryRewardPlayStyleAndDecodesSuggestion() async throws {
        let t = AssistRecorder()
        t.replies = [#"{"code":200,"data":{"traceId":"tr-fill-0001","template":{"title":"湖滨茶馆寻香记","description":"在茶馆里找到三种茶香","ruleInstructions":"向掌柜说出暗号","questionName":"龙井产自哪座山？","questionAnswer":"狮峰山","hint1":"看墙上的老照片","hint2":"","medalName":"寻香人","validationMethod":2}}}"#]
        let session = assistSession
        let runner = AITemplateFillRunner(service: try assistService(t), session: { session })
        XCTAssertTrue(runner.isConfigured)
        let outcome = await runner.run(AITemplateFillRequest(venue: " 湖滨茶馆 ", idea: "闻香识茶的轻互动", category: "茶饮", reward: "免费续杯", playStyle: "解谜"))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/template/fill")
        let body = try assistBody(request)
        XCTAssertEqual(Set(body.keys), ["shopName", "extraNote", "category", "reward", "playStyle"])
        XCTAssertEqual(body["shopName"] as? String, "湖滨茶馆")
        XCTAssertEqual(body["extraNote"] as? String, "闻香识茶的轻互动")
        XCTAssertEqual(body["category"] as? String, "茶饮")
        XCTAssertNil(body["validationMethod"])
        guard case .suggestion(let suggestion) = outcome else { return XCTFail("expected a suggestion") }
        XCTAssertEqual(suggestion.traceID, "tr-fill-0001")
        XCTAssertEqual(suggestion.values["title"], "湖滨茶馆寻香记")
        XCTAssertEqual(suggestion.values["questionAnswer"], "狮峰山")
        XCTAssertEqual(suggestion.values["medalName"], "寻香人")
        XCTAssertNil(suggestion.values["hint2"])
        XCTAssertEqual(suggestion.rows.map(\.key), ["title", "description", "ruleInstructions", "questionName", "questionAnswer", "hint1", "medalName"])
    }

    // MARK: club AI design

    func testClubDesignIsPostJSONWithIdeaClubStyleDurationAndDecodesPlan() async throws {
        let t = AssistRecorder()
        t.replies = [#"{"code":200,"data":{"traceId":"tr-club-0001","parseError":null,"plan":{"title":"运河慢跑寻味","subtitle":"拱宸桥到小河直街","storyline":"沿运河跑完三站，每站找一份老字号点心。","fitReason":"适合周末晨跑社","tags":["晨跑","美食"],"risks":["雨天路滑"],"estDurationMin":90,"nodes":[{"merchantName":"拱宸桥头点心铺","address":"拱墅区桥弄街12号","roleText":"起点补给","task":"拍下招牌","businessTime":"07:00-20:00"}]},"merchantSuggestions":["小河直街茶铺"],"promoCopy":"周六早上，一起跑向运河的香味。"}}"#]
        let session = assistSession
        let generator = ClubAIDesignGenerator(service: try assistService(t))
        let input = try ClubAIDesignInput(idea: " 运河晨跑+老字号 ", style: "轻松", minutes: 90)
        let outcome = await generator.generate(input, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/club/design")
        let body = try assistBody(request)
        XCTAssertEqual(Set(body.keys), ["idea", "clubStyle", "targetDurationMin"])
        XCTAssertEqual(body["idea"] as? String, "运河晨跑+老字号")
        XCTAssertEqual(body["clubStyle"] as? String, "轻松")
        XCTAssertEqual(body["targetDurationMin"] as? Int, 90)
        guard case .acknowledged(let value) = outcome else { return XCTFail("expected an answer") }
        let plan = try ClubAIDesignResult(value: value)
        XCTAssertEqual(plan.title, "运河慢跑寻味")
        XCTAssertEqual(plan.fitReason, "适合周末晨跑社")
        XCTAssertEqual(plan.tags, ["晨跑", "美食"])
        XCTAssertEqual(plan.risks, ["雨天路滑"])
        XCTAssertEqual(plan.minutes, 90)
        XCTAssertEqual(plan.nodes.first?.name, "拱宸桥头点心铺")
        XCTAssertEqual(plan.nodes.first?.businessTime, "07:00-20:00")
        XCTAssertEqual(plan.merchantSuggestions, ["小河直街茶铺"])
        XCTAssertEqual(plan.traceID, "tr-club-0001")
    }

    // MARK: NPC chat data (privacy page)

    private let npcSession = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "k60-npc-data")
    private let npcBaseURL = URL(string: "https://npc-data.example.test")!

    func testNPCChatDataExportIsGetWithoutBodyOrQueryAndDecodesRecordsAndRetention() async throws {
        let t = AssistRecorder()
        t.replies = [#"{"code":200,"data":{"retentionDays":180,"retentionPolicy":"对话记录保存180天后自动删除","records":[{"id":9001,"userId":7,"userMsg":"断桥为什么叫断桥？","npcReply":"冬天雪化时桥面像断开一样。","createTime":"2026-11-20 19:32:05"},{"id":"9002","userId":"7","userMsg":"下一站在哪？","npcReply":null,"createTime":1795600000000}]}}"#]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("journal.json")
        let session = npcSession
        let approval = try OperationEndpointApproval(baseURL: npcBaseURL, namespace: session.namespace, accountID: session.accountID, paths: [NPCChatData.path])
        let service = AccountComplianceService(configuration: try APIConfiguration(baseURL: npcBaseURL), transport: t,
            journal: ComplianceFileJournal(url: url), current: { session }, token: { "synthetic-npc-token" }, npcChatDataReadApproval: { approval })
        let value = try await service.readNPCChatData(session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/chat/data/export")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(value.retentionDays, 180)
        XCTAssertEqual(value.retentionPolicy, "对话记录保存180天后自动删除")
        XCTAssertEqual(value.records.map(\.id), ["9001", "9002"])
        XCTAssertEqual(value.records[0].userMessage, "断桥为什么叫断桥？")
        XCTAssertEqual(value.records[0].sourceTime, "2026-11-20 19:32:05")
        XCTAssertNil(value.records[1].npcReply)
        XCTAssertEqual(value.records[1].sourceTime, "1795600000000")
    }

    func testNPCChatDataDeleteIsPostWithEmptyJSONBodyAndDecodesDeletedCount() async throws {
        let t = AssistRecorder()
        t.replies = [#"{"code":200,"data":{"deleted":3}}"#]
        let session = npcSession
        let approval = try OperationEndpointApproval(baseURL: npcBaseURL, namespace: session.namespace, accountID: session.accountID, paths: [NPCChatLogDeletion.path])
        let service = NPCChatLogDeletionService(configuration: try APIConfiguration(baseURL: npcBaseURL), transport: t,
                                                current: { session }, token: { "synthetic-npc-token" }, approval: { approval })
        let outcome = try await service.delete(session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/npc/chat/data/delete")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self), "{}")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(outcome, .deleted(count: 3))
    }
}

import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the community-trust domain (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 10).
/// Drives `CommunityTrustPlayerService`, `MemberReportProgressReader` and `CommunityMemberReportClient` through a
/// recording transport. MP pages: `subpackageMember/report-mine`, `subpackageMember/report-detail`,
/// `merchant-correction-sheet`, `safety-rating-sheet`.
@MainActor final class K60CommunityTrustContractTests: XCTestCase {
    private final class TrustRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let trustBase = URL(string: "https://trust.example.test/")!

    private func trustService(_ t: TrustRecorder) -> CommunityTrustPlayerService {
        CommunityTrustPlayerService(client: PlayerCapabilityClient(baseURL: trustBase, token: "synthetic-trust-token", transport: t))
    }

    private func trustQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func trustBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func ok(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }

    // MARK: Merchant correction (BL-67)

    func testContributionTaxonomyIsGetWithoutQueryAndDecodesKnownIssueTypesOnly() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"contributionTypes\":[\"ISSUE_REPORT\",\"PHOTO\"],\"issueTypes\":[\"CLOSED\",\"ADDRESS\",\"NOT_A_CODE\",\"BUSINESS_TIME\"]}")]
        let issues = try await trustService(t).contributionIssueTypes()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/community-trust/contributions/taxonomy")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-trust-token")
        XCTAssertEqual(issues.map(\.code), ["CLOSED", "ADDRESS", "BUSINESS_TIME"])
        XCTAssertEqual(issues.map(\.label), ["已停业或关门", "地址不对", "营业时间不对"])
    }

    func testContributionSubmitIsPostJSONWithExactKeysAndDecodesReceipt() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"id\":\"3107\",\"reviewStatus\":\"PENDING\",\"merchantId\":88}")]
        let receipt = try await trustService(t).submitContribution(merchantID: 88, issueType: "ADDRESS",
            description: "  门牌号已改为 12 号  ", idempotencyKey: "mct-88-k60abcd1")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/community-trust/contributions/submit")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try trustBody(request)
        XCTAssertEqual(Set(body.keys), ["merchantId", "contributionType", "issueType", "description", "idempotencyKey"])
        XCTAssertEqual(body["merchantId"] as? Int, 88)
        XCTAssertEqual(body["contributionType"] as? String, "ISSUE_REPORT")
        XCTAssertEqual(body["issueType"] as? String, "ADDRESS")
        XCTAssertEqual(body["description"] as? String, "门牌号已改为 12 号")
        XCTAssertEqual(body["idempotencyKey"] as? String, "mct-88-k60abcd1")
        XCTAssertEqual(receipt.id, "3107")
        XCTAssertEqual(receipt.statusText, "待审核")
        XCTAssertEqual(receipt.text, "受理编号 3107，当前状态：待审核。")
    }

    // MARK: Safety rating (BL-89)

    func testSafetyTaxonomyIsGetWithoutQueryAndDecodesLevelTabsInOrder() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"levels\":[\"safe\",\"NEUTRAL\",\"UNSAFE\",\"SAFE\",\"OTHER\"]}")]
        let tabs = try await trustService(t).safetyLevels()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/community-trust/safety/taxonomy")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(tabs.map(\.key), ["SAFE", "NEUTRAL", "UNSAFE"])
        XCTAssertEqual(tabs.map(\.label), ["安心", "一般", "不安心"])
    }

    func testSafetyRatingIsPostJSONWithLevelReasonKeyAndDecodesReceiptText() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"ratingId\":521,\"overallLevel\":\"SAFE\",\"ratingPeriod\":\"2026-11\"}")]
        let text = try await trustService(t).submitSafetyRating(merchantID: 88, level: "SAFE",
            reason: " 店内灯光明亮，店员会引导 ", idempotencyKey: "safety-88-k60abcd1")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/community-trust/safety/ratings")
        let body = try trustBody(request)
        XCTAssertEqual(Set(body.keys), ["merchantId", "overallLevel", "reason", "idempotencyKey"])
        XCTAssertEqual(body["merchantId"] as? Int, 88)
        XCTAssertEqual(body["overallLevel"] as? String, "SAFE")
        XCTAssertEqual(body["reason"] as? String, "店内灯光明亮，店员会引导")
        XCTAssertEqual(body["idempotencyKey"] as? String, "safety-88-k60abcd1")
        XCTAssertEqual(text, "你的感受：安心 · 评价周期 2026-11 · 受理编号 521")
    }

    // MARK: Report appeal (BL-52, report-detail)

    func testReportAppealIsPostJSONWithReportReasonRequestIDAndDecodesStage() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"reportId\":9901,\"stage\":\"APPEALED\",\"version\":4}")]
        let text = try await trustService(t).appeal(reportID: 9901, reason: " 处理结论没有说明依据 ", requestID: "rpa-9901-k60abcd1",
            stageLabel: { CommunityTrustPlayerService.stageLabels[$0] })
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/community-trust/reports/appeal")
        let body = try trustBody(request)
        XCTAssertEqual(Set(body.keys), ["reportId", "reason", "requestId"])
        XCTAssertEqual(body["reportId"] as? Int, 9901)
        XCTAssertEqual(body["reason"] as? String, "处理结论没有说明依据")
        XCTAssertEqual(body["requestId"] as? String, "rpa-9901-k60abcd1")
        XCTAssertEqual(text, "举报编号 9901 · 当前阶段：申诉中")
    }

    // MARK: Report progress (report-mine) and member report submit

    private func progressReader(_ t: TrustRecorder) throws -> MemberReportProgressReader {
        let context = RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://trust.example.test/native")!, role: "player",
            session: try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-trust", token: "synthetic-trust-token", role: "player"))
        let approval = try MemberReportProgressApproval(context: context, expiresAt: Date().addingTimeInterval(600))
        return MemberReportProgressReader(approval: approval, transport: t, current: { context }, selected: { _ in approval })
    }

    func testReportsMineIsGetWithoutQueryAndDecodesReportMineListFields() async throws {
        let t = TrustRecorder()
        t.replies = [ok("[{\"id\":9901,\"targetType\":\"MERCHANT\",\"targetId\":88,\"reasonCode\":\"FRAUD\",\"policyVersion\":\"P-2026-10\",\"description\":\"收了押金不退\",\"evidenceAssetIds\":[],\"anonymityPolicy\":\"SUBJECT_HIDDEN\",\"stage\":\"INVESTIGATING\",\"publicStage\":\"IN_REVIEW\",\"version\":2,\"createTime\":\"2026-11-20 10:00:00\",\"estimatedResolveAt\":1795000000000,\"decisionSummary\":null,\"timeline\":[{\"eventType\":\"SUBMITTED\",\"fromStage\":null,\"toStage\":\"SUBMITTED\",\"publicNote\":null,\"createTime\":1794900000000}]},{\"id\":9800,\"targetType\":\"CLUB\",\"targetId\":12,\"reasonCode\":\"OTHER\",\"policyVersion\":\"P-2026-10\",\"stage\":\"RESOLVED\",\"version\":5,\"decisionSummary\":\"已提醒俱乐部\"}]")]
        let rows = try await progressReader(t).history()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/community-trust/reports/mine")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].id, 9901)
        XCTAssertEqual(rows[0].targetKey, "MERCHANT")
        XCTAssertEqual(rows[0].reasonCode, "FRAUD")
        XCTAssertEqual(rows[0].stageKey, "INVESTIGATING")
        XCTAssertFalse(rows[0].isDecided)
        XCTAssertEqual(rows[0].createTime, .text("2026-11-20 10:00:00"))
        XCTAssertEqual(rows[0].estimatedResolveAt, .milliseconds(1_795_000_000_000))
        XCTAssertEqual(rows[0].timeline?.count, 1)
        XCTAssertEqual(rows[0].timeline?.first?.stageKey, "SUBMITTED")
        XCTAssertEqual(rows[1].targetKey, "CLUB")
        XCTAssertTrue(rows[1].isDecided)
        XCTAssertEqual(rows[1].decisionSummary, "已提醒俱乐部")
        XCTAssertNil(rows[1].createTime)
    }

    func testReportsTaxonomyIsGetWithoutQueryAndDecodesPolicyAndReasonLabels() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"policyVersion\":\"P-2026-10\",\"reasons\":[{\"code\":\"FRAUD\",\"label\":\"诈骗或押金不退\"},{\"code\":\"OTHER\",\"label\":\"其他\"}]}")]
        let taxonomy = try await progressReader(t).taxonomy()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/community-trust/reports/taxonomy")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(taxonomy.policyVersion, "P-2026-10")
        XCTAssertEqual(taxonomy.reasons.map(\.code), ["FRAUD", "OTHER"])
        XCTAssertEqual(taxonomy.reasons.first?.label, "诈骗或押金不退")
    }

    func testReportsSubmitIsPostJSONWithExactDraftKeysAndAcceptsCode200() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"id\":9902,\"stage\":\"SUBMITTED\"}")]
        let configuration = try APIConfiguration(baseURL: trustBase)
        let client = CommunityMemberReportClient(configuration: configuration, transport: t)
        let draft = try CommunityMemberReportDraft(targetType: .member, targetID: 4021, reasonCode: "HARASSMENT",
            policyVersion: "P-2026-10", description: " 私信里反复骚扰 ", requestID: "rpt-member-4021-k60-abcd")
        try await client.submit(draft, token: "synthetic-trust-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/community-trust/reports/submit")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try trustBody(request)
        XCTAssertEqual(Set(body.keys), ["targetType", "targetId", "reasonCode", "policyVersion", "description", "requestId"])
        XCTAssertEqual(body["targetType"] as? String, "MEMBER")
        XCTAssertEqual(body["targetId"] as? Int, 4021)
        XCTAssertEqual(body["reasonCode"] as? String, "HARASSMENT")
        XCTAssertEqual(body["policyVersion"] as? String, "P-2026-10")
        XCTAssertEqual(body["description"] as? String, "私信里反复骚扰")
        XCTAssertEqual(body["requestId"] as? String, "rpt-member-4021-k60-abcd")
    }

    // MARK: Merchant safety summary (BL-66, `subpackageMember/components/cy/profile/merchant-safety-summary`)

    func testMerchantSafetyIsGetOnMerchantIDPathAndDecodesSummaryNote() async throws {
        let t = TrustRecorder()
        t.replies = [ok("{\"merchantId\":12,\"sampleStatus\":\"SUFFICIENT\",\"level\":\"UNSAFE\",\"sampleCount\":\"9\",\"windowDays\":30,\"policyVersion\":\"safety-v1\"}")]
        let summary = await trustService(t).merchantSafety(merchantID: 12)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/community-trust/safety/merchants/12")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-trust-token")
        let shown = try XCTUnwrap(summary)
        XCTAssertEqual(shown.level, "UNSAFE")
        XCTAssertEqual(shown.text, "部分到访用户感到不安全")
        XCTAssertEqual(shown.note, "近 30 天 9 人反馈，仅代表用户感受，不构成安全保证")
    }

    func testMerchantSafetyWithoutWindowDropsScopeDaysAndInsufficientSampleShowsNothing() async throws {
        let t = TrustRecorder()
        t.replies = [
            ok("{\"sampleStatus\":\"SUFFICIENT\",\"level\":\"SAFE\",\"sampleCount\":4}"),
            ok("{\"sampleStatus\":\"INSUFFICIENT\",\"level\":\"SAFE\",\"sampleCount\":2,\"windowDays\":30}"),
            ok("{\"sampleStatus\":\"SUFFICIENT\",\"level\":\"UNKNOWN\",\"sampleCount\":5}")
        ]
        let service = trustService(t)
        let noWindow = await service.merchantSafety(merchantID: 7)
        XCTAssertEqual(noWindow?.note, "4 人反馈，仅代表用户感受，不构成安全保证")
        XCTAssertEqual(noWindow?.text, "到访用户感到安全")
        let insufficient = await service.merchantSafety(merchantID: 7)
        XCTAssertNil(insufficient)
        let unknownLevel = await service.merchantSafety(merchantID: 7)
        XCTAssertNil(unknownLevel)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, Array(repeating: "/api/community-trust/safety/merchants/7", count: 3))
    }

    func testMerchantSafetyWithoutPositiveIDSendsNothingAndFailureShowsNothing() async throws {
        let t = TrustRecorder()
        let service = trustService(t)
        let zero = await service.merchantSafety(merchantID: 0)
        XCTAssertNil(zero)
        XCTAssertTrue(t.requests.isEmpty)
        t.replies = ["{\"code\":500,\"msg\":\"policy off\"}"]
        let failed = await service.merchantSafety(merchantID: 12)
        XCTAssertNil(failed)
        XCTAssertEqual(t.requests.count, 1)
    }
}

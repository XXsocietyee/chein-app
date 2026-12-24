import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the compliance domain (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 10).
/// Drives `AccountComplianceService` (consent latest + write with readback) and `UsageConsentReadService`
/// (privacy-page usage records) through recording transports. Synthetic sessions only.
@MainActor final class K60ComplianceContractTests: XCTestCase {
    private final class ConsentRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let consentSession = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "k60-compliance")

    private func consentService(_ t: ConsentRecorder) throws -> AccountComplianceService {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("journal.json")
        let session = consentSession
        return AccountComplianceService(configuration: try APIConfiguration(baseURL: URL(string: "https://compliance.example.test")!),
            transport: t, journal: ComplianceFileJournal(url: url), current: { session }, token: { "synthetic-compliance-token" },
            readsEnabled: true, writesEnabled: true, legalApproved: { _, _ in true }, authoritativeMerchantID: { 41 })
    }

    private func consentBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    func testConsentsLatestIsPostJSONWithDocTypeAndSceneAndDecodesConsent() async throws {
        let t = ConsentRecorder()
        t.replies = [#"{"code":200,"data":{"docType":"privacy_policy","docVersion":"2026-11-01","scene":"roam_location","scopeType":null,"scopeId":null,"eventType":"AGREE","occurredAt":"2026-11-20 09:30:00"}}"#]
        let service = try consentService(t)
        let consent = try await service.latest(.roamLocation, session: consentSession)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/compliance/consents/latest")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try consentBody(request)
        XCTAssertEqual(Set(body.keys), ["docType", "scene", "docVersion"])
        XCTAssertEqual(body["docVersion"] as? String, "v2.1")
        XCTAssertEqual(body["docType"] as? String, "privacy_policy")
        XCTAssertEqual(body["scene"] as? String, "roam_location")
        let value = try XCTUnwrap(consent)
        XCTAssertEqual(value.docVersion, "2026-11-01")
        XCTAssertEqual(value.eventType, "AGREE")
        XCTAssertEqual(value.occurredAt, "2026-11-20 09:30:00")
        XCTAssertNil(value.scopeId)
        XCTAssertTrue(value.matches(.roamLocation, event: .agree))
    }

    func testConsentsIsPostJSONWithSubjectEventRequestIDThenReadsLatestBack() async throws {
        let t = ConsentRecorder()
        t.replies = [#"{"code":200}"#,
                     #"{"code":200,"data":{"docType":"privacy_policy","docVersion":"2026-11-01","scene":"roam_location","eventType":"REVOKE","occurredAt":"2026-11-29 10:00:00"}}"#]
        let service = try consentService(t)
        let record = try await service.consent(.roamLocation, event: .revoke, requestID: "k60-consent-0001", session: consentSession)
        XCTAssertEqual(t.requests.count, 2)
        let write = t.requests[0]
        XCTAssertEqual(write.httpMethod, "POST")
        XCTAssertEqual(write.url?.path, "/api/compliance/consents")
        let body = try consentBody(write)
        XCTAssertEqual(Set(body.keys), ["docType", "scene", "eventType", "requestId", "docVersion"])
        XCTAssertEqual(body["eventType"] as? String, "REVOKE")
        XCTAssertEqual(body["requestId"] as? String, "k60-consent-0001")
        XCTAssertEqual(body["docVersion"] as? String, "v2.1")
        XCTAssertEqual(t.requests[1].url?.path, "/api/compliance/consents/latest")
        XCTAssertEqual(record.eventType, "REVOKE")
        XCTAssertEqual(record.occurredAt, "2026-11-29 10:00:00")
    }

    // MARK: Usage records (privacy page history)

    private final class UsageRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func usageService(_ t: UsageRecorder) throws -> UsageConsentReadService {
        let base = URL(string: "https://usage.example.test/native")!
        let captured = RuntimeDependencyContext(market: .china, baseURL: base, role: "player",
            session: try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-usage", token: "synthetic-usage-token", role: "player"))
        let endpoint = try OperationEndpointApproval(baseURL: base, namespace: "k60-usage", accountID: 7, paths: Set(UsageConsentReadRoute.paths))
        let grant = try UsageConsentReadApproval(market: .china, endpoint: endpoint)
        return UsageConsentReadService(configuration: try APIConfiguration(baseURL: base), transport: t, captured: captured,
                                       approval: grant, current: { captured })
    }

    func testUsageRecordsIsGetWithBeforeIDAndDecodesEvidencePage() async throws {
        let t = UsageRecorder()
        t.replies = [#"{"code":200,"data":{"accountId":7,"scene":"app_launch","readOnly":true,"nativeMarketBinding":"UNPROVEN","items":[{"id":31,"docType":"privacy_policy","docVersion":"2026-11-01","eventType":"AGREE","requestId":"launch-31","occurredAt":1794000000000},{"id":30,"docType":"user_service_agreement","docVersion":"2026-10-01","eventType":"REVOKE","requestId":"launch-30","occurredAt":null}],"nextBeforeId":null}}"#]
        let service = try usageService(t)
        let page = try await service.history(before: 40)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/compliance/usage-records")
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.map(\.name), ["beforeId"])
        XCTAssertEqual(items.first?.value, "40")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(page.accountId, 7)
        XCTAssertTrue(page.readOnly)
        XCTAssertEqual(page.items.count, 2)
        XCTAssertEqual(page.items[0].docVersion, "2026-11-01")
        XCTAssertEqual(page.items[0].requestId, "launch-31")
        XCTAssertNotNil(page.items[0].displayDate)
        XCTAssertEqual(page.items[1].eventType, "REVOKE")
        XCTAssertNil(page.items[1].occurredAt)
        XCTAssertNil(page.nextBeforeId)
    }

    /// QA-444: the server answers a closed switch with HTTP 200 and code 403 inside. That hides the row; signed out does not.
    func testAClosedSwitchIsNotOfferedAndSignedOutIsAFailure() async throws {
        let answers: [(String, UsageConsentReadFailure)] = [
            (#"{"msg":"功能未开放","code":403}"#, .unavailable),
            (#"{"msg":"404","code":404}"#, .unavailable),
            (#"{"msg":"请先登录","code":401}"#, .failed),
            (#"{"msg":"同意记录暂不可用","code":500}"#, .failed)
        ]
        for (answer, expected) in answers {
            let t = UsageRecorder()
            t.replies = [answer]
            let service = try usageService(t)
            do { _ = try await service.history(); XCTFail(answer) }
            catch { XCTAssertEqual(error as? UsageConsentReadFailure, expected, answer) }
        }
        let t = UsageRecorder()
        t.replies = [#"{"msg":"记录不存在","code":404}"#]
        do { _ = try await usageService(t).original(requestId: "launch-31"); XCTFail("expected missing") }
        catch { XCTAssertEqual(error as? UsageConsentReadFailure, .missing) }
    }

    /// The Release table sends both reads and nothing beside them.
    func testReleaseSendsBothUsageRecordReads() {
        for path in UsageConsentReadRoute.paths {
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing("/" + path), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path), path)
        }
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/compliance/usage-records/other"))
    }

    func testUsageRecordsRequestIsGetWithRequestIDAndDecodesSourceDocument() async throws {
        let t = UsageRecorder()
        t.replies = [#"{"code":200,"data":{"accountId":7,"scene":"app_launch","readOnly":true,"nativeMarketBinding":"UNPROVEN","record":{"id":31,"docType":"privacy_policy","docVersion":"2026-11-01","eventType":"AGREE","requestId":"launch-31","occurredAt":1794000000000},"latestRecordId":31,"document":{"docType":"privacy_policy","version":"2026-11-01","availability":"SOURCE_AVAILABLE","title":"隐私政策","content":"我们只在你同意后使用定位。","publishedAt":1793000000000}}}"#]
        let service = try usageService(t)
        let detail = try await service.original(requestId: "launch-31")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/compliance/usage-records/request")
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.map(\.name), ["requestId"])
        XCTAssertEqual(detail.record.id, 31)
        XCTAssertEqual(detail.latestRecordId, 31)
        XCTAssertEqual(detail.document.availability, "SOURCE_AVAILABLE")
        XCTAssertEqual(detail.document.title, "隐私政策")
        XCTAssertEqual(detail.document.content, "我们只在你同意后使用定位。")
        XCTAssertEqual(detail.document.publishedAt, 1_793_000_000_000)
    }
}

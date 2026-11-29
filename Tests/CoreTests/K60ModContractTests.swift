import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 7: `api/mod-settlement/mine*` (creator-own reads) and
/// `api/mod-upgrade/` (version list). Receipt `docs/release/receipts/k60-contracts-c-r3.md`.
/// Reads only: no settlement write route exists in Core, and the upgrade stage write stays behind its approval.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
private final class K60ModRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [Data] = []
    var status = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let reply = replies.isEmpty ? Data() : replies.removeFirst()
        return (reply, status)
    }
}

@MainActor final class K60ModContractTests: XCTestCase {
    private let base = URL(string: "https://mod.example.test")!
    private let settlementID = "ms_" + String(repeating: "a1", count: 32)
    private let olderSettlementID = "ms_" + String(repeating: "b2", count: 32)
    private let incomeKey = "MOD" + String(repeating: "c", count: 29)
    private let fixtureDigest = String(repeating: "d4", count: 32)

    private func makeContext(role: String = "player") throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: base, role: role,
              session: try .init(accountID: 7, epoch: 1, namespace: "k60-mod", token: "test-only-k60-mod-token", role: role))
    }

    private func makeReader(_ recorder: K60ModRecorder) throws -> ModSettlementReader {
        let session = ModSettlementReadSession(context: try makeContext(), viewerRevision: 1)
        return ModSettlementReader(configuration: try APIConfiguration(baseURL: base), transport: recorder, current: { session })
    }

    private func envelope(_ data: [String: Any]) throws -> Data {
        let root: [String: Any] = ["code": 200, "msg": "ok", "data": data]
        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    private func envelope(rows: [[String: Any]]) throws -> Data {
        let root: [String: Any] = ["code": 200, "msg": "ok", "data": rows]
        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    private func settlementRow(id: String, state: String) -> [String: Any] {
        var row: [String: Any] = ["id": id, "orderKey": "MODORDER-20261128-0001", "currency": "CNY", "state": state,
            "creatorId": 7, "amount": 4200, "retainedAmount": 800, "version": 3, "frozen": false,
            "draftDigest": fixtureDigest, "createdAt": "2026-11-20T08:00:00Z", "updatedAt": "2026-11-28T09:30:00.250Z"]
        if state != "DRAFT" { row["intentKey"] = "MS" + String(repeating: "e", count: 30) }
        if state == "SUCCEEDED" { row["providerTransferId"] = "wxpay:transfer:1001" }
        return row
    }

    private func incomeFact(revision: Int, refunded: Int) -> [String: Any] {
        ["source": "MOD_PURCHASE", "orderKey": incomeKey, "creatorId": 7, "modReleaseId": "release-night-run-v2",
         "currency": "CNY", "creatorAmount": 1800, "refundedAmount": refunded, "chargebackAmount": 0,
         "revision": revision, "paidAt": "2026-11-26T12:00:00Z", "disputed": false]
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first(where: { $0.name == key })?.value
    }

    func testOverviewReadsTheLedgerWithLimitThenQualificationAndDecodesRows() async throws {
        let recorder = K60ModRecorder()
        recorder.replies = [try envelope(rows: [settlementRow(id: settlementID, state: "SUCCEEDED")]),
                            try envelope(["creatorId": 7, "revision": 2, "reviewApproved": true,
                                          "expiresAt": "2027-11-28T00:00:00Z", "providerId": "wxpay-merchant-transfer", "currency": "CNY"])]
        let reader = try makeReader(recorder)
        let overview = try await reader.overview(expectedScope: reader.scope)
        XCTAssertEqual(recorder.requests.count, 2)
        let list = recorder.requests[0], qualification = recorder.requests[1]
        XCTAssertEqual(list.httpMethod, "GET")
        XCTAssertNil(list.httpBody)
        XCTAssertEqual(list.url?.path, "/api/mod-settlement/mine")
        XCTAssertEqual(queryNames(list), ["limit"])
        XCTAssertEqual(queryValue(list, "limit"), "100")
        XCTAssertEqual(list.value(forHTTPHeaderField: "Authorization"), "test-only-k60-mod-token")
        XCTAssertEqual(list.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertTrue(ModSettlementOwnReadRoute.accepts(list, baseURL: base))
        XCTAssertEqual(qualification.httpMethod, "GET")
        XCTAssertEqual(qualification.url?.path, "/api/mod-settlement/mine/qualification")
        XCTAssertEqual(queryNames(qualification), [])
        XCTAssertTrue(ModSettlementOwnReadRoute.accepts(qualification, baseURL: base))
        let row = try XCTUnwrap(overview.records.first)
        XCTAssertEqual(row.id, settlementID)
        XCTAssertEqual(row.state, .succeeded)
        XCTAssertEqual(row.amount, 4200)
        XCTAssertEqual(row.retainedAmount, 800)
        XCTAssertEqual(row.currency, "CNY")
        XCTAssertTrue(row.isProviderConfirmedPaid)
        XCTAssertEqual(row.providerTransferId, "wxpay:transfer:1001")
        let qualified = try XCTUnwrap(overview.qualification)
        XCTAssertTrue(qualified.reviewApproved)
        XCTAssertEqual(qualified.providerId, "wxpay-merchant-transfer")
        XCTAssertEqual(qualified.presentationKey(now: Date(timeIntervalSince1970: 1_800_000_000)), "modSettlement.qualification.valid")
    }

    func testNextPageIsGetWithLimitAndBeforeAndDecodesOlderDraftRow() async throws {
        let recorder = K60ModRecorder()
        recorder.replies = [try envelope(rows: [settlementRow(id: olderSettlementID, state: "DRAFT")])]
        let reader = try makeReader(recorder)
        let rows = try await reader.page(before: settlementID, expectedScope: reader.scope)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/mod-settlement/mine")
        XCTAssertEqual(queryNames(request), ["limit", "before"])
        XCTAssertEqual(queryValue(request, "before"), settlementID)
        XCTAssertEqual(rows.map(\.id), [olderSettlementID])
        XCTAssertEqual(rows.first?.state, .draft)
        XCTAssertNil(rows.first?.intentKey)
    }

    func testDetailIsGetByIDWithoutQueryAndDecodesTheRecord() async throws {
        let recorder = K60ModRecorder()
        recorder.replies = [try envelope(settlementRow(id: settlementID, state: "PENDING"))]
        let reader = try makeReader(recorder)
        let row = try await reader.detail(id: settlementID, expectedScope: reader.scope)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/mod-settlement/mine/" + settlementID)
        XCTAssertEqual(queryNames(request), [])
        XCTAssertTrue(ModSettlementOwnReadRoute.accepts(request, baseURL: base))
        XCTAssertEqual(row.state, .pending)
        XCTAssertEqual(row.version, 3)
        XCTAssertFalse(row.isProviderConfirmedPaid)
    }

    func testIncomePageIsGetWithoutQueryAndDecodesCreatorAllocationFacts() async throws {
        let recorder = K60ModRecorder()
        recorder.replies = [try envelope(["schema": "mod-creator-income-page-v1", "creatorId": 7,
                                          "facts": [incomeFact(revision: 2, refunded: 300)], "nextCursor": incomeKey])]
        let reader = try makeReader(recorder)
        let page = try await reader.incomePage(expectedScope: reader.scope)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.url?.path, "/api/mod-settlement/mine/income")
        XCTAssertEqual(queryNames(request), [])
        XCTAssertTrue(ModSettlementOwnReadRoute.accepts(request, baseURL: base))
        XCTAssertEqual(page.nextCursor, incomeKey)
        let fact = try XCTUnwrap(page.facts.first)
        XCTAssertEqual(fact.modReleaseId, "release-night-run-v2")
        XCTAssertEqual(fact.creatorAmount, 1800)
        XCTAssertEqual(fact.refundedAmount, 300)
        XCTAssertEqual(fact.revision, 2)
        XCTAssertFalse(fact.disputed)
    }

    func testIncomePageWithCursorSendsOnlyBefore() async throws {
        let recorder = K60ModRecorder()
        recorder.replies = [try envelope(["schema": "mod-creator-income-page-v1", "creatorId": 7, "facts": [[String: Any]]()])]
        let reader = try makeReader(recorder)
        let cursor = "MOD" + String(repeating: "f", count: 29)
        let page = try await reader.incomePage(before: cursor, expectedScope: reader.scope)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(queryNames(request), ["before"])
        XCTAssertEqual(queryValue(request, "before"), cursor)
        XCTAssertEqual(page.facts.count, 0)
        XCTAssertNil(page.nextCursor)
    }

    func testIncomeDetailThenRevisionsAreGetWithOrderKeyAndAsOf() async throws {
        let recorder = K60ModRecorder()
        recorder.replies = [try envelope(["schema": "mod-creator-income-detail-v1", "creatorId": 7, "current": incomeFact(revision: 2, refunded: 300)]),
                            try envelope(["schema": "mod-creator-income-revisions-v1", "creatorId": 7, "orderKey": incomeKey, "asOfRevision": 2,
                                          "revisions": [incomeFact(revision: 2, refunded: 300), incomeFact(revision: 1, refunded: 0)]])]
        let reader = try makeReader(recorder)
        let current = try await reader.incomeDetail(orderKey: incomeKey, expectedScope: reader.scope)
        let history = try await reader.incomeRevisions(anchor: current, expectedScope: reader.scope)
        XCTAssertEqual(recorder.requests.count, 2)
        let detail = recorder.requests[0], revisions = recorder.requests[1]
        XCTAssertEqual(detail.httpMethod, "GET")
        XCTAssertEqual(detail.url?.path, "/api/mod-settlement/mine/income/" + incomeKey)
        XCTAssertEqual(queryNames(detail), [])
        XCTAssertTrue(ModSettlementOwnReadRoute.accepts(detail, baseURL: base))
        XCTAssertEqual(revisions.httpMethod, "GET")
        XCTAssertEqual(revisions.url?.path, "/api/mod-settlement/mine/income/" + incomeKey + "/revisions")
        XCTAssertEqual(queryNames(revisions), ["asOf"])
        XCTAssertEqual(queryValue(revisions, "asOf"), "2")
        XCTAssertTrue(ModSettlementOwnReadRoute.accepts(revisions, baseURL: base))
        XCTAssertEqual(current.refundedAmount, 300)
        XCTAssertEqual(history.revisions.map(\.revision), [2, 1])
        XCTAssertEqual(history.revisions.map(\.refundedAmount), [300, 0])
        XCTAssertNil(history.nextBeforeRevision)
    }

    func testIncomeEnvelopeWithAnUnknownFieldIsRefused() async throws {
        let recorder = K60ModRecorder()
        var fact = incomeFact(revision: 2, refunded: 0)
        fact["buyerPaidAmount"] = 2500
        recorder.replies = [try envelope(["schema": "mod-creator-income-page-v1", "creatorId": 7, "facts": [fact], "nextCursor": incomeKey])]
        let reader = try makeReader(recorder)
        do {
            _ = try await reader.incomePage(expectedScope: reader.scope)
            XCTFail("an income fact with an extra field must not decode")
        } catch let issue as ModSettlementIssue {
            XCTAssertEqual(issue, .malformed)
        }
    }

    func testUpgradeVersionsIsGetUnderTheLicenseWithBeforeAndDecodesThePage() async throws {
        let context = try makeContext(role: "merchant"), recorder = K60ModRecorder()
        let source = ModInstallationIdentity(licenseId: "old-license", moduleId: "module", releaseId: "old", contentHash: fixtureDigest, termsHash: fixtureDigest)
        let page = ModUpgradeVersionPage(schema: "mod-upgrade-versions-v1", source: source, sourceTitle: "夜跑外滩 v1", candidates: [], nextCursor: "offer-50")
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(page))
        recorder.replies = [try JSONSerialization.data(withJSONObject: ["code": 200, "data": encoded] as [String: Any])]
        let approval = try ModUpgradeApproval(context: context, expiresAt: Date().addingTimeInterval(600), readApprovalReference: "k60-reviewed-read")
        let service = try ModUpgradeService(lease: .init(context: context, current: { context }), approval: approval, currentApproval: { approval }, transport: recorder)
        let decoded = try await service.versions(source: source, before: "offer-51")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.url?.path, "/api/mod-upgrade/licenses/old-license/versions")
        XCTAssertEqual(queryNames(request), ["before"])
        XCTAssertEqual(queryValue(request, "before"), "offer-51")
        XCTAssertEqual(decoded.sourceTitle, "夜跑外滩 v1")
        XCTAssertEqual(decoded.nextCursor, "offer-50")
        XCTAssertEqual(decoded.source, source)
        XCTAssertFalse(service.canStage)
    }
}

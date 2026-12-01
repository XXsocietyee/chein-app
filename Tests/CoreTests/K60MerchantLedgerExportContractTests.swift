import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 26): club/merchant direct
/// ledger (`components/cy/club-direct-ledger`), the free-explore reference settlement merchant list and both CSV
/// exports (`components/cy/fe-reference-range`), and the merchant bundle reservations page
/// (`pages/merchant/bundle-reservations`). Reads and the no-show mark only; no money write is sent and no switch
/// is changed. Synthetic host and token only.
@MainActor final class K60MerchantLedgerExportContractTests: XCTestCase {
    private final class LedgerExportRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let ledgerBase = URL(string: "https://ledger.example.test/")!
    private let ledgerToken = "synthetic-ledger-token"

    private func ledgerQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var out: [String: String] = [:]
        for item in parts.queryItems ?? [] { out[item.name] = item.value ?? "" }
        return out
    }

    private func assertLedgerGet(_ request: URLRequest, _ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "GET", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertNil(request.httpBody, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-ledger-token", file: file, line: line)
    }

    // MARK: api/club-direct-merchant/{club,merchant}

    func testClubDirectLedgerIsGetWithClubAndTopicAndDecodesRowsAndTotals() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":[{"id":5,"redemptionId":901,"topicId":12,"payerClubId":7001,"merchantMemberId":9002,"status":"OPEN","perHeadFeeSnapshot":"18.50","claimId":3301,"createTime":"2026-11-28T19:20:11"},{"id":6,"redemptionId":902,"topicId":12,"payerClubId":7001,"merchantMemberId":9002,"status":"SETTLED","perHeadFeeSnapshot":20,"payVoucherNo":"PV-6","createTime":"2026-11-27 10:00:00"},{"id":7,"redemptionId":903,"topicId":12,"payerClubId":7001,"merchantMemberId":9002,"status":"REFUNDED","perHeadFeeSnapshot":"5","refundVoucherNo":"RV-7","createTime":"2026-11-26 09:30:00"}]}"#]
        let service = PayoutReceiverService(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        let ledger = try await service.directLedger(.club(clubID: 7001, topicID: 12), token: ledgerToken)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertLedgerGet(request, "/api/club-direct-merchant/club")
        XCTAssertEqual(ledgerQuery(request), ["clubId": "7001", "topicId": "12"])
        XCTAssertEqual(ledger.rows.map(\.id), [5, 6, 7])
        XCTAssertEqual(ledger.rows[0].redemptionID, 901)
        XCTAssertEqual(ledger.rows[0].amountCents, 1850)
        XCTAssertEqual(ledger.rows[0].timeText, "2026-11-28 19:20")
        XCTAssertNil(ledger.rows[0].voucher)
        XCTAssertNotNil(ledger.rows[0].claimNumber)
        XCTAssertEqual(ledger.rows[1].voucher, "PV-6")
        XCTAssertEqual(ledger.rows[2].voucher, "RV-7")
        XCTAssertEqual(ledger.activeCount, 2)
        XCTAssertEqual(ledger.openCents, 1850)
        XCTAssertEqual(ledger.settledCents, 2000)
        XCTAssertEqual(ledger.refundDueCents, 0)
    }

    func testClubDirectLedgerRowForAnotherClubIsMalformed() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"data":[{"id":5,"redemptionId":901,"topicId":12,"payerClubId":7002,"merchantMemberId":9002,"status":"OPEN","perHeadFeeSnapshot":"18.50"}]}"#]
        let service = PayoutReceiverService(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        do {
            _ = try await service.directLedger(.club(clubID: 7001, topicID: nil), token: ledgerToken)
            XCTFail("a row paid by another club must not be shown")
        } catch { XCTAssertEqual(error as? PayoutReceiverIssue, .malformed) }
        XCTAssertEqual(ledgerQuery(try XCTUnwrap(t.requests.first)), ["clubId": "7001"])
    }

    func testMerchantDirectLedgerIsGetWithTopicOnlyAndDecodesRefundDue() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"data":[{"id":8,"redemptionId":904,"topicId":12,"payerClubId":7003,"merchantMemberId":9002,"status":"REFUND_DUE","perHeadFeeSnapshot":"12.00","payVoucherNo":"PV-8","createTime":"2026-11-29 08:00:00"}]}"#]
        let service = PayoutReceiverService(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        let ledger = try await service.directLedger(.merchant(topicID: 12), token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        assertLedgerGet(request, "/api/club-direct-merchant/merchant")
        XCTAssertEqual(ledgerQuery(request), ["topicId": "12"])
        XCTAssertEqual(ledger.rows.count, 1)
        XCTAssertEqual(ledger.rows[0].status, "REFUND_DUE")
        XCTAssertEqual(ledger.rows[0].voucher, "PV-8")
        XCTAssertEqual(ledger.refundDueCents, 1200)
        XCTAssertEqual(ledger.activeCount, 0)
    }

    func testMerchantDirectLedgerWithoutTopicSendsNoQuery() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"data":[]}"#]
        let service = PayoutReceiverService(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        let ledger = try await service.directLedger(.merchant(topicID: nil), token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        assertLedgerGet(request, "/api/club-direct-merchant/merchant")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(ledger.rows.isEmpty)
    }

    // MARK: api/fe/reference-settlement/merchant (+ exports)

    func testReferenceSettlementMerchantListIsGetWithTrimmedRangeAndDecodesItems() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":[{"id":61,"title":"武康路寻光 · 11 月","counterpartName":"黄浦读书会","amountText":"¥48.00","statusText":"待对方结清","canSettle":false,"canDispute":true}]}"#]
        let client = ClubFEReferenceSettlementClient(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        let items = try await client.list(role: .merchant, from: "2026-11-01", to: " 2026-11-30 ", token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        assertLedgerGet(request, "/api/fe/reference-settlement/merchant")
        XCTAssertEqual(ledgerQuery(request), ["from": "2026-11-01", "to": "2026-11-30"])
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].id, 61)
        XCTAssertEqual(items[0].counterpartName, "黄浦读书会")
        XCTAssertEqual(items[0].amountText, "¥48.00")
        XCTAssertEqual(items[0].statusText, "待对方结清")
        XCTAssertFalse(items[0].canSettle)
        XCTAssertTrue(items[0].canDispute)
    }

    func testPayerExportIsGetWithFromToAndDecodesFileURL() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"data":{"url":"https://files.example.test/fe/payer-202611.csv"}}"#]
        let client = ClubFEReferenceExportClient(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        let url = try await client.exportPayerCSV(range: FEReferenceRangeFilter(fromDate: "2026-11-01", toDate: "2026-11-30"), token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        assertLedgerGet(request, "/api/fe/reference-settlement/payer/export")
        XCTAssertEqual(ledgerQuery(request), ["from": "2026-11-01", "to": "2026-11-30"])
        XCTAssertEqual(url, "https://files.example.test/fe/payer-202611.csv")
    }

    func testMerchantExportIsGetWithOnlyTheSetBoundAndMissingURLIsEmpty() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"data":{}}"#]
        let client = ClubFEReferenceExportClient(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        let url = try await client.exportMerchantCSV(range: FEReferenceRangeFilter(fromDate: "2026-11-01"), token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        assertLedgerGet(request, "/api/fe/reference-settlement/merchant/export")
        XCTAssertEqual(ledgerQuery(request), ["from": "2026-11-01"])
        XCTAssertEqual(url, "")
    }

    func testMerchantExportRefusalKeepsServerSentence() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":403,"msg":"当前身份不能导出"}"#]
        let client = ClubFEReferenceExportClient(configuration: try APIConfiguration(baseURL: ledgerBase), transport: t)
        do {
            _ = try await client.exportMerchantCSV(range: FEReferenceRangeFilter(), token: ledgerToken)
            XCTFail("refusal must surface")
        } catch let refusal as MPGapServerRefusal {
            XCTAssertEqual(refusal.code, 403)
            XCTAssertEqual(refusal.message, "当前身份不能导出")
        }
        XCTAssertNil(try XCTUnwrap(t.requests.first).url?.query)
    }

    /// The coop-center builder swaps a reversed range and drops a malformed day (MP `rangeQuery`).
    func testMerchantExportBuilderSwapsReversedRangeAndDropsBadDay() throws {
        let swapped = try MerchantCoopCoverageA.referenceSettlementMerchantExport(baseURL: ledgerBase, from: "2026-11-30", to: "2026-11-01")
        XCTAssertEqual(swapped.httpMethod, "GET")
        XCTAssertEqual(swapped.url?.path, "/api/fe/reference-settlement/merchant/export")
        XCTAssertEqual(ledgerQuery(swapped), ["from": "2026-11-01", "to": "2026-11-30"])
        XCTAssertNil(swapped.httpBody)
        let partial = try MerchantCoopCoverageA.referenceSettlementMerchantExport(baseURL: ledgerBase, from: "11/01", to: "2026-11-30")
        XCTAssertEqual(ledgerQuery(partial), ["to": "2026-11-30"])
    }

    // MARK: api/free-explore/bundle/merchant/*

    func testBundleReservationsIsGetWithMillisecondWindowAndDecodesRows() async throws {
        let t = LedgerExportRecorder()
        // core-green r3 run 21: the BOOKED start was "2026-11-30 10:30", a year after `now` (2025-11-30 18:53 China time), so
        // `canMarkNoShow` was rightly false. The fixture now starts earlier on the same day as `now`, like the NO_SHOW row.
        t.replies = [#"{"code":200,"msg":"操作成功","data":[{"id":7101,"status":"BOOKED","startAt":"2025-11-30 10:30","timeText":"11-30 10:30"},{"id":"7102","status":"NO_SHOW","startAt":1764470000000}]}"#]
        let service = MerchantBusinessService(configuration: try APIConfiguration(baseURL: ledgerBase), readTransport: t)
        let now = Date(timeIntervalSince1970: 1_764_500_000)
        let rows = try await service.bundleReservations(now: now, token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        assertLedgerGet(request, "/api/free-explore/bundle/merchant/reservations")
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        let window = MerchantBundleReservation.window(now: now)
        XCTAssertEqual(ledgerQuery(request), ["from": String(window.from), "to": String(window.to)])
        XCTAssertEqual(window.from, 1_764_500_000_000 - 2 * 86_400_000)
        XCTAssertEqual(window.to - window.from, 9 * 86_400_000)
        XCTAssertEqual(rows.map(\.id), [7101, 7102])
        XCTAssertEqual(rows.map(\.status), [.booked, .noShow])
        XCTAssertEqual(rows[1].start, Date(timeIntervalSince1970: 1_764_470_000))
        XCTAssertTrue(rows[0].canMarkNoShow(now: now))
        XCTAssertFalse(rows[1].canMarkNoShow(now: now))
    }

    func testBundleReservationsWithUnknownStatusIsMalformed() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"data":[{"id":7101,"status":"LOST","startAt":"2026-11-30 10:30"}]}"#]
        let service = MerchantBusinessService(configuration: try APIConfiguration(baseURL: ledgerBase), readTransport: t)
        do {
            _ = try await service.bundleReservations(now: Date(timeIntervalSince1970: 1_764_500_000), token: ledgerToken)
            XCTFail("unknown status must not be shown")
        } catch { XCTAssertEqual(error as? MerchantBusinessFailure, .malformed) }
    }

    func testBundleNoShowIsPostWithEmptyJSONOnTheReservationPath() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":200,"msg":"已记为未到店","data":{"id":7101,"status":"NO_SHOW"}}"#]
        let service = MerchantBusinessService(configuration: try APIConfiguration(baseURL: ledgerBase), readTransport: t)
        try await service.markBundleNoShow(7101, token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/merchant/reservation/7101/no-show")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-ledger-token")
        let bodyData = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        XCTAssertTrue(body.isEmpty)
    }

    func testBundleNoShowRefusalKeepsSentenceAndZeroIDSendsNothing() async throws {
        let t = LedgerExportRecorder()
        t.replies = [#"{"code":409,"msg":"预约尚未开始"}"#]
        let service = MerchantBusinessService(configuration: try APIConfiguration(baseURL: ledgerBase), readTransport: t)
        do { try await service.markBundleNoShow(7101, token: ledgerToken); XCTFail("refusal must surface") }
        catch { XCTAssertEqual(error as? MerchantBusinessFailure, .rejected(409, "预约尚未开始")) }
        do { try await service.markBundleNoShow(0, token: ledgerToken); XCTFail("id 0 must not be sent") }
        catch { XCTAssertEqual(error as? MerchantBusinessFailure, .invalid) }
        XCTAssertEqual(t.requests.count, 1)
    }
}

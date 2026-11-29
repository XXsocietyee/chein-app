import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the free-explore reference settlement (receipt `docs/release/receipts/k60-contracts-r3.md`,
/// slice 12): MP `pages/club/settlement/index` + `components/cy/fe-reference-settlement`. Drives the real
/// `ClubFEReferenceSettlementClient`. `settle` and `dispute` are money writes: only the request shape is pinned,
/// with the payout derivation opened inside the test and restored after; the switch itself is unchanged.
@MainActor final class K60FEReferenceSettlementContractTests: XCTestCase {
    private final class FERecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":200,\"msg\":\"操作成功\"}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func feClient(_ t: FERecorder) throws -> ClubFEReferenceSettlementClient {
        ClubFEReferenceSettlementClient(configuration: try APIConfiguration(baseURL: URL(string: "https://fe-settle.example.test/")!), transport: t)
    }

    private func feQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var out: [String: String] = [:]
        for item in parts.queryItems ?? [] { out[item.name] = item.value ?? "" }
        return out
    }

    private func feBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    func testPayerListIsGetWithTrimmedFromToAndDecodesItems() async throws {
        let t = FERecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":[{"id":42,"title":"武康路寻光 · 11 月","counterpartName":"梧桐咖啡","amountText":"¥36.00","statusText":"待结清","canSettle":true,"canDispute":true},{"id":43,"title":"外滩夜游 · 11 月","amountText":"¥0.00","statusText":"已结清","canSettle":false,"canDispute":false}]}"#]
        let items = try await feClient(t).list(role: .payer, from: " 2026-11-01 ", to: "2026-11-29", token: "synthetic-fe-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/fe/reference-settlement/payer")
        XCTAssertEqual(feQuery(request), ["from": "2026-11-01", "to": "2026-11-29"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-fe-token")
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].id, 42)
        XCTAssertEqual(items[0].title, "武康路寻光 · 11 月")
        XCTAssertEqual(items[0].counterpartName, "梧桐咖啡")
        XCTAssertEqual(items[0].amountText, "¥36.00")
        XCTAssertEqual(items[0].statusText, "待结清")
        XCTAssertTrue(items[0].canSettle)
        XCTAssertTrue(items[0].canDispute)
        XCTAssertNil(items[1].counterpartName)
        XCTAssertFalse(items[1].canSettle)
    }

    func testPayerListWithoutDatesSendsNoQuery() async throws {
        let t = FERecorder()
        t.replies = [#"{"code":200,"data":[]}"#]
        let items = try await feClient(t).list(role: .payer, token: "synthetic-fe-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.url?.path, "/api/fe/reference-settlement/payer")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(items.isEmpty)
    }

    func testSettleIsPostJSONWithPositiveIDsAndTrimmedVoucherOnlyWhenPayoutIsOpen() async throws {
        let saved = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = saved }
        ReleaseMoneyWriteSwitch.testDerivation = nil
        let closed = FERecorder()
        let withheld = try await feClient(closed).markSettled(ids: [42], token: "synthetic-fe-token", allowsMoneyWrite: true)
        XCTAssertFalse(withheld)
        XCTAssertTrue(closed.requests.isEmpty)

        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payout }
        let t = FERecorder()
        let sent = try await feClient(t).markSettled(ids: [42, 0, 44], voucherNo: " PZ-20261129-01 ", token: "synthetic-fe-token", allowsMoneyWrite: true)
        XCTAssertTrue(sent)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/fe/reference-settlement/settle")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try feBody(request)
        XCTAssertEqual(Set(body.keys), ["ids", "voucherNo"])
        XCTAssertEqual(body["ids"] as? [Int], [42, 44])
        XCTAssertEqual(body["voucherNo"] as? String, "PZ-20261129-01")

        let caller = FERecorder()
        let notAsked = try await feClient(caller).markSettled(ids: [42], token: "synthetic-fe-token", allowsMoneyWrite: false)
        XCTAssertFalse(notAsked)
        XCTAssertTrue(caller.requests.isEmpty)
    }

    func testDisputeIsPostJSONWithIDAndTrimmedNoteOnlyWhenPayoutIsOpen() async throws {
        let saved = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = saved }
        ReleaseMoneyWriteSwitch.testDerivation = nil
        let closed = FERecorder()
        let withheld = try await feClient(closed).dispute(id: 42, note: "金额不符", token: "synthetic-fe-token", allowsMoneyWrite: true)
        XCTAssertFalse(withheld)
        XCTAssertTrue(closed.requests.isEmpty)

        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payout }
        let t = FERecorder()
        let sent = try await feClient(t).dispute(id: 42, note: "  金额不符，应为 30 元  ", token: "synthetic-fe-token", allowsMoneyWrite: true)
        XCTAssertTrue(sent)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/fe/reference-settlement/dispute")
        let body = try feBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "note"])
        XCTAssertEqual(body["id"] as? Int, 42)
        XCTAssertEqual(body["note"] as? String, "金额不符，应为 30 元")
    }
}

import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the `api/pay/*` domain (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// Money writes are request shape only; the payment switch is set through the TEST derivation and reset in `defer`.
@MainActor final class K60PayContractTests: XCTestCase {
    private final class PayRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let payBase = URL(string: "https://pay.test/")!

    private func payFormNames(_ request: URLRequest) -> [String] {
        let text = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return text.components(separatedBy: "form-data; name=\"").dropFirst().compactMap { part in
            part.split(separator: "\"").first.map(String.init)
        }
    }

    func testAlipayOrderIsMultipartPostWithIDOnlyAndRefusedWhilePaymentIsOffRequestShape() throws {
        let configuration = try APIConfiguration(baseURL: payBase)
        let previous = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = previous }
        ReleaseMoneyWriteSwitch.testDerivation = { _ in false }
        XCTAssertThrowsError(try AlipayAppPayService.makeRequest(.order, configuration: configuration, token: "test-token", registrationID: 9001))
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let request = try AlipayAppPayService.makeRequest(.order, configuration: configuration, token: "test-token", registrationID: 9001)
        XCTAssertEqual(AlipayAppPayRoute.order.routePath, "/api/pay/alipay/order")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/pay/alipay/order")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(payFormNames(request), ["id"])
        let body = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        XCTAssertEqual(RegistrationAlipayFormID.registrationID(inFormBody: body), 9001)
        let reply = Data(#"{"code":200,"msg":"ok","data":{"registrationId":9001,"registrationNo":"R20261129000901","orderString":"app_id=2021000000000000&biz_content=synthetic&sign=fixture"}}"#.utf8)
        let outcome = AlipayAppPayService.decodeOrder(reply, status: 200, registrationID: 9001)
        XCTAssertEqual(outcome, .order(AlipayAppPayOrder(registrationID: 9001, registrationNo: "R20261129000901",
                                                         orderString: "app_id=2021000000000000&biz_content=synthetic&sign=fixture")))
        let expired = Data(#"{"code":500,"msg":"订单已过期","errorCode":"ORDER_EXPIRED"}"#.utf8)
        XCTAssertEqual(AlipayAppPayService.decodeOrder(expired, status: 200, registrationID: 9001), .expired(message: "订单已过期"))
    }

    func testAlipayQueryIsMultipartPostWithIDOnlyAndDecodesPaidStatusesAndTradeStatus() async throws {
        let t = PayRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"registrationId":9001,"paid":false,"paymentStatus":1,"registrationStatus":1,"tradeStatus":"TRADE_CLOSED"}}"#.utf8)
        let result = await AlipayAppPayService.query(configuration: try APIConfiguration(baseURL: payBase), transport: t,
                                                     token: "test-token", registrationID: 9001)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/pay/alipay/query"))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/pay/alipay/query")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(payFormNames(request), ["id"])
        let query = try XCTUnwrap(result)
        XCTAssertFalse(query.paid)
        XCTAssertEqual(query.paymentStatus, 1)
        XCTAssertEqual(query.registrationStatus, 1)
        XCTAssertEqual(query.tradeStatus, "TRADE_CLOSED")
        XCTAssertFalse(query.isPaid)
        XCTAssertTrue(query.buyerDidNotPay)
    }
}

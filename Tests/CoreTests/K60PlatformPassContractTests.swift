import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the platform-pass domain (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// Drives the real `PlatformPass` client through a recording transport: overview, library, pass orders
/// (list + detail) are reads; cancel / confirm / refund-apply / pay are money writes and are pinned for
/// request shape only (the order-write builders, and pay through the TEST-only payment derivation that is
/// reset afterwards; no Release switch changes).
final class K60PlatformPassContractTests: XCTestCase {
    private final class PassRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let passBase = URL(string: "https://pass.test")!

    private func passClient(_ t: PassRecorder) throws -> PlatformPass {
        try PlatformPass(configuration: APIConfiguration(baseURL: passBase), transport: t)
    }

    private func passEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func passQueryNames(_ request: URLRequest) -> [String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return (parts.queryItems ?? []).map(\.name)
    }

    private func passJSONBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private let paidOrderRow = #"{"orderNo":"PP20261102001","planCode":"MONTH","validDays":30,"status":"PAID","priceFen":1990,"paidTime":"2026-11-02 09:30:00","validTo":"2026-12-02 09:30:00","refund":{"reviewStatus":"NONE"}}"#

    // MARK: api/platform-pass

    func testOverviewIsBareGetAndDecodesPlansHoldingChannelsAndTerms() async throws {
        let t = PassRecorder()
        t.reply = passEnvelope(#"{"enabled":true,"libraryCount":24,"plans":[{"planCode":"MONTH","title":"月卡","priceFen":1990,"validDays":30},{"planCode":"YEAR","title":"年卡","priceFen":16800,"validDays":365}],"channels":{"jsapi":{"available":true},"xpay":{"available":false}},"holding":{"active":true,"validTo":"2026-12-02 09:30:00","coverageEnd":"2026-12-02 09:30:00","planLabel":"月卡","daysTotal":30,"daysRemaining":3,"teammateBenefit":true,"badge":"EXPIRING"},"terms":["有效期：30 天","到期不自动续费","开通后未游玩可申请退款","本人使用，同行好友享折扣"]}"#)
        let overview = try await passClient(t).overview(token: "test-token", viewerIsMerchant: false)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/platform-pass")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertTrue(overview.enabled)
        XCTAssertEqual(overview.libraryCount, 24)
        XCTAssertEqual(overview.plans.map(\.code), ["MONTH", "YEAR"])
        XCTAssertEqual(overview.plans.map(\.priceFen), [1990, 16800])
        XCTAssertEqual(overview.plans.first?.validDays, 30)
        XCTAssertTrue(overview.jsapiAvailable)
        XCTAssertFalse(overview.xpayAvailable)
        XCTAssertTrue(overview.holding.active)
        XCTAssertEqual(overview.holding.planLabel, "月卡")
        XCTAssertEqual(overview.holding.daysTotal, 30)
        XCTAssertEqual(overview.holding.daysRemaining, 3)
        XCTAssertTrue(overview.holding.teammateBenefit)
        XCTAssertTrue(overview.holding.expiring)
        XCTAssertEqual(overview.terms.period, "30 天")
        XCTAssertEqual(overview.terms.renewal, "到期不自动续费")
        XCTAssertEqual(overview.terms.refund, "开通后未游玩可申请退款")
        XCTAssertEqual(overview.terms.seat, "本人使用，同行好友享折扣")
    }

    func testOverviewForMerchantSendsNothing() async throws {
        let t = PassRecorder()
        let overview = try await passClient(t).overview(token: "test-token", viewerIsMerchant: true)
        XCTAssertTrue(overview.merchantBlocked)
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: api/platform-pass/library

    func testLibraryIsGetWithLimitAndProductTypeAndDecodesCards() async throws {
        let t = PassRecorder()
        t.reply = passEnvelope(#"{"enabled":true,"covered":true,"rows":[{"topicId":990014,"name":"外滩夜行","productType":2,"totalTime":5400,"addressName":"上海","imgUrl":"https://cdn.pass.test/c.jpg"}]}"#)
        let library = try await passClient(t).library(kind: "free", token: "test-token", viewerIsMerchant: false)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/platform-pass/library")
        XCTAssertEqual(passQueryNames(request), ["limit", "productType"])
        XCTAssertTrue(request.url?.query?.contains("productType=2") == true)
        XCTAssertTrue(library.enabled)
        XCTAssertTrue(library.covered)
        let card = try XCTUnwrap(library.cards.first)
        XCTAssertEqual(card.id, "990014")
        XCTAssertEqual(card.title, "外滩夜行")
        XCTAssertEqual(card.cover, "https://cdn.pass.test/c.jpg")
        XCTAssertEqual(card.city, "上海")
        XCTAssertEqual(card.kind, "自由探索")
        XCTAssertEqual(card.productType, 2)
        XCTAssertEqual(card.minuteCount, 90)
        XCTAssertTrue(card.free)
    }

    // MARK: api/platform-pass/orders (GET list) and api/platform-pass/orders/{orderNo}

    func testPassOrdersIsGetWithLimitAndDecodesSubscriptionRows() async throws {
        let t = PassRecorder()
        t.reply = passEnvelope("[" + paidOrderRow + #",{"orderNo":"PP20261101009","planCode":"YEAR","validDays":365,"status":"PENDING","priceFen":16800,"createdTime":"2026-11-01 20:00:00"}]"#)
        let orders = try await passClient(t).passOrders(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/platform-pass/orders")
        XCTAssertEqual(passQueryNames(request), ["limit"])
        XCTAssertTrue(request.url?.query?.contains("limit=20") == true)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(orders.map(\.orderNo), ["PP20261102001", "PP20261101009"])
        XCTAssertEqual(orders[0].name, "城瘾30天通行证")
        XCTAssertEqual(orders[0].status, .paid)
        XCTAssertEqual(orders[0].stateText, "已开通")
        XCTAssertEqual(orders[0].amount, MoneyDisplay.yuan(fen: 1990))
        XCTAssertEqual(orders[0].time, MPParityChinaClock.dotDay("2026-11-02 09:30:00"))
        XCTAssertFalse(orders[0].validTo.isEmpty)
        XCTAssertTrue(orders[0].canRefund)
        XCTAssertEqual(orders[1].name, "城瘾通行证 · 365 天")
        XCTAssertEqual(orders[1].status, .pending)
        XCTAssertTrue(orders[1].canResume)
        XCTAssertTrue(orders[1].canCancel)
        XCTAssertEqual(orders[1].validTo, "")
    }

    func testPassOrderDetailIsBareGetWithOrderNoInPathAndDecodesRefund() async throws {
        let t = PassRecorder()
        t.reply = passEnvelope(#"{"orderNo":"PP20261102001","planCode":"MONTH","validDays":30,"status":"REFUNDED","priceFen":1990,"paidTime":"2026-11-02 09:30:00","refund":{"reviewStatus":"APPROVED","refundedFen":1990,"decidedTime":"2026-11-05 10:00:00"}}"#)
        let order = try await passClient(t).passOrderDetail(orderNo: "PP20261102001", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/platform-pass/orders/PP20261102001")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(order.orderNo, "PP20261102001")
        XCTAssertEqual(order.status, .refunded)
        XCTAssertEqual(order.stateText, "已退款")
        XCTAssertEqual(order.refundText, "")
        XCTAssertEqual(order.refundDetail, .refunded(amount: MoneyDisplay.yuan(fen: 1990), time: MPParityChinaClock.dotDay("2026-11-05 10:00:00")))
        XCTAssertFalse(order.canRefund)
    }

    func testPassOrderDetailRefusesPathBreakingOrderNoBeforeSending() async throws {
        let t = PassRecorder()
        do {
            _ = try await passClient(t).passOrderDetail(orderNo: "PP1/cancel", token: "test-token")
            XCTFail("order number with a slash must be refused")
        } catch {
            XCTAssertEqual(error as? APIError, .invalidRequest)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: api/platform-pass/orders/{orderNo}/cancel | confirm | refund-apply (request shape only)

    func testCancelIsJSONPostWithEmptyObjectBody() throws {
        let request = try PlatformPass.passOrderCancelRequest(baseURL: passBase, orderNo: "PP20261101009", token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/platform-pass/orders/PP20261101009/cancel")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try passJSONBody(request).count, 0)
        XCTAssertEqual(PlatformPass.orderWriteKind(request.url?.path ?? ""), .cancel)
        XCTAssertFalse(PlatformPass.orderWriteEnabled(.cancel))
    }

    func testConfirmIsJSONPostWithEmptyObjectBody() throws {
        let request = try PlatformPass.passOrderConfirmRequest(baseURL: passBase, orderNo: "PP20261101009", token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/platform-pass/orders/PP20261101009/confirm")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try passJSONBody(request).count, 0)
        XCTAssertEqual(PlatformPass.orderWriteKind(request.url?.path ?? ""), .confirm)
        XCTAssertFalse(PlatformPass.orderWriteEnabled(.confirm))
    }

    func testRefundApplyIsJSONPostWithTrimmedReasonOnlyAndDecodesOrderEnvelope() throws {
        let request = try PlatformPass.passOrderRefundApplyRequest(baseURL: passBase, orderNo: "PP20261102001", reason: "  行程取消  ", token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/platform-pass/orders/PP20261102001/refund-apply")
        let body = try passJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["reason"])
        XCTAssertEqual(body["reason"] as? String, "行程取消")
        XCTAssertEqual(PlatformPass.orderWriteKind(request.url?.path ?? ""), .refundApply)
        XCTAssertFalse(PlatformPass.orderWriteEnabled(.refundApply))
        let reply = passEnvelope(#"{"orderNo":"PP20261102001","planCode":"MONTH","validDays":30,"status":"PAID","priceFen":1990,"paidTime":"2026-11-02 09:30:00","refund":{"reviewStatus":"PENDING"}}"#)
        let order = try PlatformPass.decodeOrderEnvelope(reply)
        XCTAssertEqual(order.status, .paid)
        XCTAssertEqual(order.refundText, "退款审核中")
        XCTAssertFalse(order.canRefund)
    }

    // MARK: api/platform-pass/orders/{orderNo}/pay (request shape only)

    func testPayIsJSONPostWithJSCodeOnlyAndRefusedWhilePaymentIsOff() async throws {
        defer { ReleaseMoneyWriteSwitch.testDerivation = nil }
        ReleaseMoneyWriteSwitch.testDerivation = nil
        let closed = PassRecorder()
        do {
            _ = try await passClient(closed).payPassOrder(orderNo: "PP20261101009", jsCode: "js-code", token: "test-token")
            XCTFail("pay must stay refused while payment is off")
        } catch {
            XCTAssertEqual(error as? PlatformPassWriteRefusal, .unreachable)
        }
        XCTAssertTrue(closed.requests.isEmpty)

        ReleaseMoneyWriteSwitch.testDerivation = { kind in kind != .virtualGoods }
        let t = PassRecorder()
        t.reply = passEnvelope(#"{"orderNo":"PP20261101009"}"#)
        let receipt = try await passClient(t).payPassOrder(orderNo: "PP20261101009", jsCode: "js-code", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/platform-pass/orders/PP20261101009/pay")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(Set(try passJSONBody(request).keys), ["jsCode"])
        XCTAssertEqual(receipt.orderNo, "PP20261101009")
    }
}

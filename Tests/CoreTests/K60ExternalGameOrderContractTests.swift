import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for external-game paid orders (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 24).
/// Money write: request shape only. `ReleaseMoneyWriteSwitch` is opened only through the test derivation inside a test
/// and restored after it; the installed switch is unchanged. `orders/{orderNo}` and `orders/{orderNo}/confirm-test`
/// have path helpers but no Core sender, so they are pinned as never sent.
final class K60ExternalGameOrderContractTests: XCTestCase {
    private final class OrderRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func orderClient(_ t: OrderRecorder) throws -> ExternalGameReviewClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://example.test/")!)
        return ExternalGameReviewClient(configuration: configuration, transport: t, nowMillis: { 1_700_000_000_000 }, entropy: { "k60order1" })
    }

    private func orderBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func orderJSON() -> String {
        "{\"code\":200,\"msg\":\"ok\",\"data\":{\"orderNo\":\"EGO_20261130_01\",\"gameId\":\"rpg.one\",\"amountFen\":1990,"
            + "\"creatorShareBps\":7000,\"channelFeeBearer\":1,\"channelFeeFen\":12,\"creatorNetFen\":1381,\"platformShareFen\":597,"
            + "\"provider\":\"TEST_WALLET\",\"state\":\"PAID\",\"licenseStatus\":\"ACTIVE\"}}"
    }

    func testPurchaseIsJSONPostWithGameProviderRequestIDAndDecodesOrderFact() async throws {
        let previous = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = previous }
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = OrderRecorder()
        t.replies = [orderJSON()]
        let order = try await orderClient(t).purchaseGame(gameID: "rpg.one", token: "game-token")
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/external-game/orders")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "game-token")
        let body = try orderBody(request)
        XCTAssertEqual(Set(body.keys), ["gameId", "provider", "requestId"])
        XCTAssertEqual(body["gameId"] as? String, "rpg.one")
        XCTAssertEqual(body["provider"] as? String, "TEST_WALLET")
        XCTAssertEqual(body["requestId"] as? String, "ego-k60order1")
        let fact = try XCTUnwrap(order)
        XCTAssertEqual(fact.orderNo, "EGO_20261130_01")
        XCTAssertEqual(fact.gameID, "rpg.one")
        XCTAssertEqual(fact.amountFen, 1990)
        XCTAssertEqual(fact.creatorShareBps, 7000)
        XCTAssertEqual(fact.channelFeeBearer, 1)
        XCTAssertEqual(fact.channelFeeFen, 12)
        XCTAssertEqual(fact.creatorNetFen, 1381)
        XCTAssertEqual(fact.platformShareFen, 597)
        XCTAssertEqual(fact.provider, "TEST_WALLET")
        XCTAssertEqual(fact.state, "PAID")
        XCTAssertEqual(fact.licenseStatus, "ACTIVE")
    }

    func testPurchaseKeepsCallerRequestIDAndProviderAndDefaultsMissingSplitFields() async throws {
        let previous = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = previous }
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = OrderRecorder()
        t.replies = ["{\"code\":200,\"data\":{\"orderNo\":\"EGO_02\",\"gameId\":\"rpg.two\"}}"]
        let order = try await orderClient(t).purchaseGame(gameID: "rpg.two", provider: "WECHAT", requestID: "ego-retry-0001", token: "game-token")
        let body = try orderBody(try XCTUnwrap(t.requests.first))
        XCTAssertEqual(body["provider"] as? String, "WECHAT")
        XCTAssertEqual(body["requestId"] as? String, "ego-retry-0001")
        let fact = try XCTUnwrap(order)
        XCTAssertEqual(fact.amountFen, 0)
        XCTAssertEqual(fact.creatorShareBps, 7000)
        XCTAssertEqual(fact.provider, "TEST_WALLET")
        XCTAssertEqual(fact.state, "PENDING")
        XCTAssertEqual(fact.licenseStatus, "PENDING")
    }

    func testPurchaseSendsNothingWhilePaymentSwitchIsOffAndRejectedOrderIsNil() async throws {
        let previous = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = previous }
        ReleaseMoneyWriteSwitch.testDerivation = nil
        let t = OrderRecorder()
        t.replies = [orderJSON()]
        let closed = try await orderClient(t).purchaseGame(gameID: "rpg.one", token: "game-token")
        XCTAssertNil(closed)
        XCTAssertTrue(t.requests.isEmpty)

        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        t.replies = ["{\"code\":400,\"msg\":\"游戏未开启付费\"}"]
        let refused = try await orderClient(t).purchaseGame(gameID: "rpg.one", token: "game-token")
        XCTAssertNil(refused)
        XCTAssertEqual(t.requests.count, 1)
    }

    func testOrderDetailAndConfirmTestHavePathsButAreNeverSent() async throws {
        XCTAssertEqual(ExternalGameReviewPaths.orders, "/api/external-game/orders")
        XCTAssertEqual(ExternalGameReviewPaths.orderDetail("EGO_01"), "/api/external-game/orders/EGO_01")
        XCTAssertEqual(ExternalGameReviewPaths.confirmOrderTest("EGO_01"), "/api/external-game/orders/EGO_01/confirm-test")
        let confirmKey = ChinaReviewedRouteCapability.externalGameGrantKey(
            ChinaReviewedRouteCapability.normalized(ExternalGameReviewPaths.confirmOrderTest("EGO_01")))
        XCTAssertEqual(confirmKey, "/api/external-game/orders/{}/confirm-test")
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/external-game/orders"), .payment)
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/external-game/orders/{}/confirm-test"), .payment)
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/external-game/orders/{}"))

        let previous = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = previous }
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = OrderRecorder()
        t.replies = [orderJSON()]
        _ = try await orderClient(t).purchaseGame(gameID: "rpg.one", token: "game-token")
        let paths = t.requests.map { $0.url?.path ?? "" }
        XCTAssertEqual(paths, ["/api/external-game/orders"])
        XCTAssertFalse(paths.contains { $0.hasSuffix("/confirm-test") })
    }
}

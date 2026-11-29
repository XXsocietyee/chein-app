import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 23) for the US Stripe channel
/// (`StripePayService`, `ApiStripePayController`). Money writes: request shape only. The payment switch is opened only
/// through the TEST derivation and restored in `defer`; nothing is sent. The reply fixtures go through the real decoders.
final class K60StripePayContractTests: XCTestCase {
    private let stripeBase = URL(string: "https://stripe-pay.test/prod-api/")!
    private let stripeToken = "k60-stripe-test-token"

    private func stripeForm(_ request: URLRequest) throws -> [String: String] {
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        var fields: [String: String] = [:]
        for pair in body.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let key = String(parts[0]).removingPercentEncoding ?? ""
            let value = parts.count > 1 ? (String(parts[1]).removingPercentEncoding ?? "") : ""
            fields[key] = value
        }
        return fields
    }

    private func stripeRequest(_ route: StripePayRoute, body: some StripePayFormBody) throws -> URLRequest {
        let configuration = try APIConfiguration(baseURL: stripeBase)
        let previous = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = previous }
        ReleaseMoneyWriteSwitch.testDerivation = { _ in false }
        XCTAssertThrowsError(try StripePayService.makeRequest(route, body: body, configuration: configuration, token: stripeToken))
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        return try StripePayService.makeRequest(route, body: body, configuration: configuration, token: stripeToken)
    }

    private func assertStripePost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), stripeToken)
    }

    // MARK: api/pay/stripe/intent

    func testStripeIntentIsFormPostWithIDOnlyAndDecodesCentsRequestShape() throws {
        let request = try stripeRequest(.intent, body: try StripeIntentRequest(registrationID: 9101))
        XCTAssertEqual(StripePayRoute.intent.routePath, "/api/pay/stripe/intent")
        assertStripePost(request, path: "/api/pay/stripe/intent")
        XCTAssertEqual(try stripeForm(request), ["id": "9101"])
        let data: [String: Any] = ["registrationId": 9101, "registrationNo": "R20261129009101", "paymentIntentId": "pi_k60_fixture",
                                   "clientSecret": "pi_k60_fixture_secret_dummy", "status": "requires_payment_method", "amount": 2450,
                                   "currency": "usd", "publishableKey": "pk_test_dummy", "checkoutAvailable": true]
        let intent = try XCTUnwrap(StripeIntent.decode(data))
        XCTAssertEqual(intent.paymentIntentID, "pi_k60_fixture")
        XCTAssertEqual(intent.registrationID, 9101)
        XCTAssertEqual(intent.amountMinor, 2450)
        XCTAssertEqual(intent.amount, Decimal(string: "24.5"))
        XCTAssertEqual(intent.currency, "USD")
        XCTAssertEqual(intent.status, "requires_payment_method")
        XCTAssertTrue(intent.checkoutAvailable)
        XCTAssertFalse(intent.alreadySettling)
        var cny = data
        cny["currency"] = "CNY"
        XCTAssertNil(StripeIntent.decode(cny))
    }

    // MARK: api/pay/stripe/applepay

    func testStripeApplePayIsFormPostWithIDAndRawPassKitTokenAndNeverTokenIDRequestShape() throws {
        let intent = try StripeIntentRequest(registrationID: 9101)
        let token = Data(#"{"version":"EC_v1","data":"c3ludGhldGlj","signature":"ZHVtbXk="}"#.utf8)
        let body = try StripeApplePayConfirmRequest(intent: intent, paymentData: token, paymentMethodDisplayName: "Visa 0000",
                                                    paymentNetwork: "Visa", transactionIdentifier: "K60TXN0001")
        let request = try stripeRequest(.applePay, body: body)
        XCTAssertEqual(StripePayRoute.applePay.routePath, "/api/pay/stripe/applepay")
        assertStripePost(request, path: "/api/pay/stripe/applepay")
        let fields = try stripeForm(request)
        XCTAssertEqual(Set(fields.keys), ["id", "paymentData", "transactionIdentifier", "paymentNetwork", "paymentMethodDisplayName"])
        XCTAssertNil(fields["tokenId"])
        XCTAssertEqual(fields["id"], "9101")
        XCTAssertEqual(fields["paymentData"], String(decoding: token, as: UTF8.self))
        XCTAssertEqual(fields["transactionIdentifier"], "K60TXN0001")
        let confirmed = try XCTUnwrap(StripeConfirmResult.decode(["status": "succeeded", "paymentStatus": 2, "registrationStatus": 2]))
        XCTAssertEqual(confirmed.status, "succeeded")
        XCTAssertEqual(confirmed.paymentStatus, 2)
        XCTAssertEqual(confirmed.registrationStatus, 2)
        XCTAssertTrue(confirmed.authorizedOrProcessing)
        XCTAssertNil(StripeConfirmResult.decode(["paymentStatus": 2]))
    }

    // MARK: api/pay/stripe/checkout

    func testStripeCheckoutIsFormPostWithIDOnlyAndDecodesStripeHostedURLRequestShape() throws {
        let request = try stripeRequest(.checkout, body: try StripeIntentRequest(registrationID: 9101))
        XCTAssertEqual(StripePayRoute.checkout.routePath, "/api/pay/stripe/checkout")
        assertStripePost(request, path: "/api/pay/stripe/checkout")
        XCTAssertEqual(try stripeForm(request), ["id": "9101"])
        let session = try XCTUnwrap(StripeCheckoutSession.decode(["checkoutUrl": "https://checkout.stripe.com/c/pay/cs_test_k60",
                                                                  "amount": 2450, "currency": "USD"]))
        XCTAssertEqual(session.url.host, "checkout.stripe.com")
        XCTAssertEqual(session.amountMinor, 2450)
        XCTAssertNil(StripeCheckoutSession.decode(["checkoutUrl": "https://pay.example.test/c/pay/cs_test_k60", "currency": "USD"]))
    }
}

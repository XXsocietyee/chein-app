import Foundation
import XCTest
@testable import Questify

@MainActor final class WP07CommerceLeaseTests: XCTestCase {
    private let base = URL(string: "https://composition.example.test")!

    private func context() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: base, role: "player",
              session: try .init(accountID: 7, epoch: 1, namespace: "tests", token: "synthetic-token", role: "player"))
    }

    private func request(_ path: String, body: [String: Any]? = nil, emptyBody: Bool = false) -> URLRequest {
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("synthetic-token", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        } else if emptyBody {
            request.httpBody = Data()
        }
        return request
    }

    func testBothGrantsListTheFourRoutesAndWritesStayClosed() throws {
        let paths = ChinaReviewedRouteCapability.wp07CommerceOwnerGrant
        XCTAssertEqual(paths, Set([
            "/api/marketing/group-checkout/quote",
            "/api/marketing/group-checkout/create",
            "/api/marketing/product/activate",
            "/api/coupon/usability"
        ]))
        XCTAssertTrue(ReviewedProductionGateLeases.wp07CommercePaths.isSubset(of: ReviewedProductionGateLeases.playPaths))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/marketing/group-checkout/quote"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/coupon/usability"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/marketing/group-checkout/create"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/marketing/product/activate"))
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/marketing/group-checkout/create"), .payment)
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/marketing/product/activate"), .payment)
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/marketing/group-checkout/quote"))
        XCTAssertEqual(ChinaReviewedRouteCapability.wiredPatternCount, 680)
        XCTAssertEqual(ChinaReviewedRouteCapability.missingCount, 338)  // 12-26: club/badge/original-receipt is served (server #985) (339 -> 338); 12-24: compliance/usage-records is served (340 -> 339); 12 workshop stubs + 334 G7-routes rows with no backend controller (docs/parity-g7/routes.md; release review 12-22: 3 club receipts are served); release review 12-22 b: chengyin master d498bc17 serves the 5 native/blacklist routes and user/follow-list (346 -> 340)
        ReleaseMoneyWriteSwitch.testDerivation = nil
        XCTAssertFalse(MPCommerceGate.purchasesEnabled)
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(host: "www.chengyinhub.com"), "owner 2026-12-01: v1 without IAP")
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(host: nil))
    }

    func testLeaseAdmitsQuoteAndUsabilityAndRefusesPricedOrWriteBodies() throws {
        let gates = ReviewedProductionGateLeases()
        gates.notePlayerWrites(true)
        let context = try context()
        let grant = try XCTUnwrap(gates.playerWriters(context))
        func accepts(_ request: URLRequest) -> Bool {
            ReviewedProductionFormMutationRoute.acceptsPlayerWrite(request, baseURL: base, token: "synthetic-token", context: context, grant: grant)
        }
        XCTAssertTrue(accepts(request("api/marketing/group-checkout/quote", body: ["productId": 15, "quantity": 2])))
        XCTAssertTrue(accepts(request("api/coupon/usability", emptyBody: true)))
        XCTAssertTrue(accepts(request("api/coupon/usability")))
        XCTAssertFalse(accepts(request("api/marketing/group-checkout/quote", body: ["productId": 15, "price": 12])))
        XCTAssertFalse(accepts(request("api/marketing/group-checkout/quote", body: ["productId": 15, "card": "4242"])))
        XCTAssertFalse(accepts(request("api/marketing/group-checkout/create", body: ["productId": 15])))
        XCTAssertFalse(accepts(request("api/marketing/product/activate", body: ["topicId": 3])))
    }

    /// G2-wp-commerce: MP `market/pass` index.js:100-104. A refused group/school quote is a reason with no retry button.
    func testRefusedGroupQuoteIsUnavailableWithTheReasonNotRequote() {
        let known = MPParityPassDetailModel.refusedQuote(WP07CommerceRejection(code: 409, reasonCode: "PRODUCT_NOT_ON_SALE"))
        guard case .unavailable(let reason) = known else { return XCTFail("expected unavailable, got \(known)") }
        XCTAssertNotNil(reason)
        XCTAssertNotEqual(known, .requote)
        let generic = MPParityPassDetailModel.refusedQuote(WP07CommerceRejection(code: 500, reasonCode: nil))
        XCTAssertEqual(generic, .unavailable(reason: nil))
    }
}

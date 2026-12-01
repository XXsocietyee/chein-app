import XCTest
@testable import QuestifyCore

/// G2-wp-money WP-05: catalog-only money paths with no backend route stay refused on China production even when the
/// installed host turns the money kinds on (owner 2026-11-25), so no write can leave for a route that does not exist.
final class G2MoneyCatalogOnlyRouteTests: XCTestCase {
    override func tearDown() { ReleaseMoneyWriteSwitch.testDerivation = nil; super.tearDown() }

    func testMissingMoneyRoutesStayClosedWithMoneyOn() {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 != .virtualGoods }
        XCTAssertTrue(ReleaseMoneyWriteSwitch.paymentEnabled)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/pay/create"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/asset/withdraw"))
        // The real routes keep following their switches.
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/registration/pay"))
    }

    func testMissingMoneyRoutesStayClosedWithMoneyOff() {
        ReleaseMoneyWriteSwitch.testDerivation = nil
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/pay/create"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/asset/withdraw"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/registration/pay"))
    }
}

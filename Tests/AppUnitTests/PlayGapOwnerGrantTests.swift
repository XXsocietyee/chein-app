import XCTest
@testable import Questify

final class PlayGapOwnerGrantTests: XCTestCase {
    func testSwitchesStayClosedOnProduction() {
        XCTAssertFalse(ReviewedAreaSwitch.merchantWrites(host: "www.chengyinhub.com"))
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(host: "WWW.CHENGYINHUB.COM"))  // B: v1 without IAP (393f50f3c)
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(host: nil))
        XCTAssertFalse(ReviewedAreaSwitch.merchantWritesBlocked(host: nil))
        XCTAssertTrue(ReviewedAreaSwitch.merchantWritesBlocked(host: "www.chengyinhub.com"))
        XCTAssertTrue(ReviewedAreaSwitch.moneyPayments(host: "api.example.test"))
    }

    func testGrantDoesNotRaiseTheContractBaseline() {
        XCTAssertEqual(ChinaReviewedRouteCapability.missingCount, 338)  // 12-26: club/badge/original-receipt is served (server #985) (339 -> 338); 12-24: compliance/usage-records is served (340 -> 339); 12 workshop stubs + 334 G7-routes rows with no backend controller (docs/parity-g7/routes.md; release review 12-22: 3 club receipts are served); release review 12-22 b: chengyin master d498bc17 serves the 5 native/blacklist routes and user/follow-list (346 -> 340)
        XCTAssertEqual(ChinaReviewedRouteCapability.wiredPatternCount, 680)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/native/home"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/native/home/return/restore"))  // B: 82eda3a66 marks the whole /api/native/ family backend-absent
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/npc/chat/delete"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/city-game/action-budget/command"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/sms/send"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/city-game/merchant/operations/intent"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/marketing/product/order"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/marketing/product/pay"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/login"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/user/sms/send"))
        let base = URL(string: "https://www.chengyinhub.com/prod-api/")!
        var allowed = URLRequest(url: base.appendingPathComponent("api/native/device/status"))
        XCTAssertTrue(ReviewedPlayGapRoute.accepts(allowed, baseURL: base))
        allowed = URLRequest(url: base.appendingPathComponent("api/marketing/product/order"))
        XCTAssertFalse(ReviewedPlayGapRoute.accepts(allowed, baseURL: base))
    }

    func testProductNamesUseAnEmDashWhenMissing() {
        let payload = PlayWireValue.object(["data": .array([.object(["productId": .integer(4), "productName": .string("  ")])])])
        XCTAssertEqual(PlayGapProduct.parse(payload).first?.name, "—")
    }

    /// WP-02: the audit and guard appeal routes are on the play grant in both lists; the money-area routes are not.
    @MainActor func testCreatorTailRoutesAreGrantedInBothListsAndMoneyStaysOff() {
        for path in PlayerGapService.creatorTailPaths {
            XCTAssertTrue(ReviewedProductionGateLeases.playPaths.contains(path), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path), path)
        }
        XCTAssertFalse(ReviewedProductionGateLeases.playPaths.contains(PlayerGapService.editionEmptyReasonPath))
        // B: mp-club r3 J-18 (4a96d2701) put the non-money club-lead station release and chapter receipt on the play grant.
        for lead in ["api/club/lead/release-station", "api/club/lead/unlock-chapter-receipt"] {
            XCTAssertTrue(ReviewedProductionGateLeases.playPaths.contains(lead), lead)
        }
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(apiHost: "www.chengyinhub.com"))
        XCTAssertFalse(ReviewedAreaSwitch.passwordLogin(apiHost: "www.chengyinhub.com"))
    }
}

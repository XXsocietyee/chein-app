import XCTest
import CheinRoute
import L12Passes
@testable import Questify

/// Review 12-24 (#940): outside the Apple sale, market-membership still shows a pass the player owns (bought in the
/// mini-program), with its dates, no plans and no buying; anything else is the failed state.
@MainActor final class L12OwnedPassReadTests: XCTestCase {
    private func overview(active: Bool, merchant: Bool = false) -> PlatformPassOverview {
        PlatformPassOverview(
            enabled: true, merchantBlocked: merchant, libraryCount: 12,
            plans: [PlatformPassPlan(code: "MONTH", title: "月卡", priceFen: 1990, validDays: 30)],
            holding: PlatformPassHolding(active: active, validTo: "2026-12-29 23:59:59", coverageEnd: nil,
                                         daysTotal: 30, daysRemaining: 18),
            jsapiAvailable: true, xpayAvailable: false)
    }

    func testOwnedPassOutsideTheUSShowsTheActivePage() {
        guard case .loaded(let page) = L12PassesLive.ownedOnly(overview(active: true)) else { return XCTFail("Expected loaded") }
        XCTAssertEqual(page.pageState, "active")
        XCTAssertTrue(page.active)
        XCTAssertNotNil(page.validTo)
        XCTAssertEqual(page.daysRemaining, 18)
        XCTAssertTrue(page.plans.isEmpty)
        XCTAssertFalse(page.purchasesEnabled)
    }

    func testNoPassOutsideTheUSIsTheFailedState() {
        guard case .failed = L12PassesLive.ownedOnly(overview(active: false)) else { return XCTFail("Expected failed") }
    }

    func testMerchantStaysTheMerchantPage() {
        guard case .loaded(let page) = L12PassesLive.ownedOnly(overview(active: true, merchant: true)) else { return XCTFail("Expected loaded") }
        XCTAssertEqual(page.pageState, "merchant")
    }
}

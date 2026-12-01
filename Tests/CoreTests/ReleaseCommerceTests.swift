import XCTest
@testable import QuestifyCore

/// G9-noiap. Owner decision 2026-12-01, "v1 without IAP".
final class ReleaseCommerceTests: XCTestCase {
    func testProductionHostClosesEveryPurchaseAndCashOutKind() {
        XCTAssertTrue(ReleaseCommerce.v1NoPurchase)
        for host in ["www.chengyinhub.com", "WWW.CHENGYINHUB.COM", " https://www.chengyinhub.com/prod-api/ "] {
            XCTAssertTrue(ReleaseCommerce.closes(.payment, host: host), host)
            XCTAssertTrue(ReleaseCommerce.closes(.payout, host: host), host)
            XCTAssertTrue(ReleaseCommerce.closes(.withdrawal, host: host), host)
            XCTAssertTrue(ReleaseCommerce.closes(.virtualGoods, host: host), host)
            XCTAssertFalse(ReleaseCommerce.closes(.refund, host: host), host)
            XCTAssertFalse(ReleaseCommerce.closes(.hostCancelRefund, host: host), host)
            XCTAssertFalse(ReleaseCommerce.showsPurchaseCTA(host: host), host)
            XCTAssertFalse(ReleaseCommerce.showsCashOut(host: host), host)
        }
        // No host is never an open purchase.
        XCTAssertTrue(ReleaseCommerce.closes(.payment, host: nil))
        XCTAssertTrue(ReleaseCommerce.closes(.payment, host: "  "))
    }

    func testTestHostKeepsTheDormantCodeReachableInADebugBuild() {
        // SwiftPM tests build DEBUG: a non-production host keeps the previous host derivation.
        XCTAssertFalse(ReleaseCommerce.closes(.payment, host: "8120.example.test"))
        XCTAssertFalse(ReleaseCommerce.closesInThisBuild(.payment))
        XCTAssertEqual(ReleaseCommerce.closedKinds, [.payment, .payout, .withdrawal, .virtualGoods])
    }

    func testFreeSignUpStaysAndPaidOnlySignUpIsHidden() {
        XCTAssertTrue(ReleaseCommerce.offersFreeSignUp(ticketPrices: [Decimal(0), Decimal(30)], minimumAmount: 0))
        XCTAssertFalse(ReleaseCommerce.offersFreeSignUp(ticketPrices: [Decimal(30), nil], minimumAmount: 30))
        XCTAssertTrue(ReleaseCommerce.offersFreeSignUp(ticketPrices: [], minimumAmount: 0))
        XCTAssertFalse(ReleaseCommerce.offersFreeSignUp(ticketPrices: [], minimumAmount: nil))
        XCTAssertTrue(ReleaseCommerce.hidesPaidSignUp(ticketPrices: [Decimal(30)], minimumAmount: 30, paymentOpen: false))
        XCTAssertFalse(ReleaseCommerce.hidesPaidSignUp(ticketPrices: [Decimal(30)], minimumAmount: 30, paymentOpen: true))
        XCTAssertFalse(ReleaseCommerce.hidesPaidSignUp(ticketPrices: [Decimal(0)], minimumAmount: 0, paymentOpen: false))
    }
}

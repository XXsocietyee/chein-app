import CheinDesign
import L12Passes
import XCTest
@testable import Questify

/// The pass sold through Apple does not open any other payment, and the page only learns phases, never reasons it
/// could show as a price.
@MainActor final class ApplePassAppTests: XCTestCase {
    func testEveryOtherPaymentStaysClosed() {
        XCTAssertTrue(ReleaseCommerce.v1NoPurchase)
        XCTAssertFalse(MPCommerceGate.purchasesEnabled)
        XCTAssertFalse(MPCommerceGate.passesSoldOnIOS)
        XCTAssertFalse(MPCommerceGate.applePassOnSale)
        XCTAssertEqual(ApplePassStorefronts.sold, ["USA"])
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(apiHost: ReleaseCommerce.productionAPIHost))
    }

    func testAClosedSaleIsClosedOnThePage() {
        for reason in [ApplePassClosed.storefront, .merchant, .server, .signedOut, .productMissing] {
            XCTAssertEqual(ApplePassRuntime.phase(.notAvailable(reason)), .closed)
        }
        XCTAssertEqual(ApplePassRuntime.phase(.loading), .closed)
        XCTAssertEqual(ApplePassRuntime.phase(.failed(.load)), .closed)
    }

    func testPhasesReachThePage() {
        XCTAssertEqual(ApplePassRuntime.phase(.ready), .ready)
        XCTAssertEqual(ApplePassRuntime.phase(.buying(planCode: "MONTH")), .buying)
        XCTAssertEqual(ApplePassRuntime.phase(.waitingForApproval), .waitingForApproval)
        XCTAssertEqual(ApplePassRuntime.phase(.delivering), .delivering)
        XCTAssertEqual(ApplePassRuntime.phase(.owned(validTo: nil)), .owned)
        XCTAssertEqual(ApplePassRuntime.phase(.failed(.undelivered)), .failed(.undelivered))
        XCTAssertEqual(ApplePassRuntime.phase(.failed(.otherAccount)), .failed(.otherAccount))
    }
}

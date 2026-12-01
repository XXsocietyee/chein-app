import XCTest
@testable import QuestifyCore

/// G2-launch (App Store 3.1.1): a self-play pass order is a digital good and gets no WeChat / Alipay re-pay in the app.
final class G2LaunchOrderRepayPolicyTests: XCTestCase {
    func testSelfPlayPassIsRecognisedInEveryWireSpelling() {
        XCTAssertTrue(OrderInAppRepayPolicy.isSelfPlayPass("SELF_PASS"))
        XCTAssertTrue(OrderInAppRepayPolicy.isSelfPlayPass("self_play_pass"))
        XCTAssertTrue(OrderInAppRepayPolicy.isSelfPlayPass(" 2 "))
        XCTAssertFalse(OrderInAppRepayPolicy.isSelfPlayPass("GUIDED_TICKET"))
        XCTAssertFalse(OrderInAppRepayPolicy.isSelfPlayPass("EXPLORE_PASS"))
        XCTAssertFalse(OrderInAppRepayPolicy.isSelfPlayPass(nil))
    }

    func testSelfPlayPassRepayStaysClosedWhileVirtualGoodsAreOff() {
        XCTAssertFalse(OrderInAppRepayPolicy.offersInAppRepay(purchaseKind: "SELF_PASS", virtualGoodsEnabled: false))
        XCTAssertTrue(OrderInAppRepayPolicy.offersInAppRepay(purchaseKind: "SELF_PASS", virtualGoodsEnabled: true))
    }

    func testRealWorldTicketsKeepTheirRepay() {
        XCTAssertTrue(OrderInAppRepayPolicy.offersInAppRepay(purchaseKind: "GUIDED_TICKET", virtualGoodsEnabled: false))
        XCTAssertTrue(OrderInAppRepayPolicy.offersInAppRepay(purchaseKind: nil, virtualGoodsEnabled: false))
    }

    func testDecodedIntegerKindTwoMapsToTheSelfPlayPass() throws {
        let json = #"{"id":1,"registrationStatus":1,"paymentStatus":1,"verificationStatus":0,"purchaseKind":2}"#
        let detail = try JSONDecoder().decode(OrderLifecycleDetail.self, from: Data(json.utf8))
        XCTAssertFalse(OrderInAppRepayPolicy.offersInAppRepay(purchaseKind: detail.purchaseKind, virtualGoodsEnabled: false))
    }
}

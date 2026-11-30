import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// G2-wp-money WP-05: whole-order refund (`POST /api/platform-pass/orders/{orderNo}/refund-apply`, MP pass-order index.js:116)
/// stays refused while its order-write switch is off, even with every money kind on for the installed host.
final class G2PassOrderRefundGateTests: XCTestCase {
    override func tearDown() {
        ReleaseMoneyWriteSwitch.testDerivation = nil
        PlatformPass.orderWriteTestDerivation = nil
        super.tearDown()
    }

    private func post(_ path: String) -> URLRequest {
        // Only builds a request value for the capability check; nothing is sent anywhere.
        let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
        var request = URLRequest(url: base.appendingPathComponent(String(path.dropFirst())))
        request.httpMethod = "POST"
        return request
    }

    func testRefundApplyIsRefusedWhileTheOrderWriteSwitchIsOff() {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 != .virtualGoods }
        PlatformPass.orderWriteTestDerivation = nil
        XCTAssertFalse(PlatformPass.orderWriteEnabled(.refundApply))
        XCTAssertTrue(ChinaReviewedRouteCapability.isPlatformPassOrderWrite(post("/api/platform-pass/orders/NO1/refund-apply")))
    }

    func testRefundApplyOpensOnlyWithItsOwnSwitchAndOtherOrderWritesStayRefused() {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 != .virtualGoods }
        PlatformPass.orderWriteTestDerivation = { $0 == .refundApply }
        XCTAssertTrue(PlatformPass.orderWriteEnabled(.refundApply))
        XCTAssertFalse(ChinaReviewedRouteCapability.isPlatformPassOrderWrite(post("/api/platform-pass/orders/NO1/refund-apply")))
        XCTAssertTrue(ChinaReviewedRouteCapability.isPlatformPassOrderWrite(post("/api/platform-pass/orders/NO1/cancel")))
        XCTAssertTrue(ChinaReviewedRouteCapability.isPlatformPassOrderWrite(post("/api/platform-pass/orders/NO1/pay")))
    }
}

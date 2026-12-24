import Foundation
import XCTest
@testable import Questify

@MainActor final class WeChatNativePaymentDriverTests: XCTestCase {
    func testDefaultPaymentBridgeIsUnlinkedAndNeverHandlesCallbacks() throws {
        let driver = WeChatNativePaymentDriver()
        guard !driver.isLinked else { throw XCTSkip("SDK-enabled payment acceptance requires a separate approved run") }
        XCTAssertFalse(driver.isInstalledAndSupported)
        let adapter = WeChatSDKPaymentAdapter(driver: driver, context: { nil })
        XCTAssertFalse(driver.handle(URL(string: "wxSynthetic://pay/reply")!, adapter: adapter))
        let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
        activity.webpageURL = URL(string: "https://example.com/payment/reply")!
        XCTAssertFalse(driver.handle(activity, adapter: adapter)); driver.detach()
    }
    /// The sign-up pay row: a configured provider whose WeChat is missing cannot be used, and an attempt that never
    /// left the app is not started (nil), never the unknown answer that kept the player on 正在确认支付结果.
    func testRegistrationBridgeTreatsMissingWeChatAsNotStarted() async throws {
        let driver = MissingWeChatDriver()
        let adapter = WeChatSDKPaymentAdapter(driver: driver, configuration: try Self.configuration(), allowed: { true },
                                              context: { try? Self.context() })
        XCTAssertTrue(adapter.isConfigured)
        XCTAssertFalse(RegistrationAppPayBridge.canOpen(adapter))
        let outcome = await RegistrationAppPayBridge.launch(adapter, registrationID: 701, parameters: Self.parameters)
        XCTAssertNil(outcome)
        XCTAssertEqual(driver.sends, 0)
        XCTAssertFalse(RegistrationAppPayBridge.canOpen(nil))
        let none = await RegistrationAppPayBridge.launch(nil, registrationID: 701, parameters: Self.parameters)
        XCTAssertNil(none)
    }

    func testRegistrationBridgeKeepsUnknownOnceWeChatTookTheOrder() async throws {
        let driver = MissingWeChatDriver()
        driver.isInstalledAndSupported = true
        let adapter = WeChatSDKPaymentAdapter(driver: driver, configuration: try Self.configuration(), allowed: { true },
                                              context: { try? Self.context() }, timeoutNanoseconds: 1_000_000)
        XCTAssertTrue(RegistrationAppPayBridge.canOpen(adapter))
        let outcome = await RegistrationAppPayBridge.launch(adapter, registrationID: 701, parameters: Self.parameters)
        XCTAssertEqual(outcome, .unknown)
        XCTAssertEqual(driver.sends, 1)
    }

    /// ui-3: a WeChat that cannot open gives way to another offered method; alone, it stays WeChat (the button is off).
    func testMissingWeChatGivesWayToAnotherOfferedMethod() {
        XCTAssertEqual(RegistrationSheetView.skippingMissingWeChat(.wechatPay, options: [.wechatPay, .alipay], weChatOpens: false), .alipay)
        XCTAssertEqual(RegistrationSheetView.skippingMissingWeChat(.wechatPay, options: [.wechatPay], weChatOpens: false), .wechatPay)
        XCTAssertEqual(RegistrationSheetView.skippingMissingWeChat(.wechatPay, options: [.wechatPay, .alipay], weChatOpens: true), .wechatPay)
        XCTAssertEqual(RegistrationSheetView.skippingMissingWeChat(.alipay, options: [.wechatPay, .alipay], weChatOpens: false), .alipay)
    }

    private static let parameters = ["appId": "wxSynthetic", "partnerId": "12345", "prepayId": "synthetic-prepay",
                                     "nonceStr": "synthetic-nonce", "timeStamp": "123", "packageValue": "Sign=WXPay",
                                     "sign": "synthetic-signature"]
    private static func configuration() throws -> WeChatSDKPaymentConfiguration {
        try .init(sdk: .init(appID: "wxSynthetic", universalLink: URL(string: "https://example.com/payment/")!,
            urlCallbacks: [.init(host: "pay", path: "/reply")],
            universalLinkCallbacks: [.init(host: "example.com", path: "/payment/reply")]), merchantIDs: ["12345"])
    }
    private static func context() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: URL(string: "https://example.com/api/")!, role: "player",
              session: try .init(accountID: 7, epoch: 1, namespace: "fixture", token: "synthetic"))
    }
    private final class MissingWeChatDriver: WeChatSDKPaymentDriving {
        var isLinked = true
        var isInstalledAndSupported = false
        var sends = 0
        func register(_ configuration: WeChatSDKConfiguration) -> Bool { return true }
        func send(_ request: WeChatSDKPaymentRequest, launched: @escaping (Bool) -> Void, response: @escaping (Int32) -> Void) {
            sends += 1
            launched(true)
        }
        func detach() {}
    }
}

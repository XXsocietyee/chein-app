import XCTest
#if canImport(QuestifyCore)
import QuestifyCore
#endif
@testable import Questify

/// G9-noiap. Owner decision 2026-12-01, "v1 without IAP": the shipped China Release composition admits no payment,
/// payout, withdrawal or virtual-goods route, and no purchase CTA is constructed. Owned content (refunds without a
/// payment, host cancel, purchased-library reads) stays usable.
@MainActor final class ReleaseCommerceNoPurchaseTests: XCTestCase {
    private let bundle = "invalid.example.questify.ios"
    private let realm = "cn-prod"

    private struct SilentTransport: HTTPTransport {
        func send(_ request: URLRequest) async throws -> (Data, Int) { (Data(#"{"code":200}"#.utf8), 200) }
    }

    /// Every money-moving route `ReleaseMoneyWriteSwitch.kind(for:)` names, except refunds.
    static let purchaseAndCashOutPaths = [
        "/api/registration/pay", "/api/registration/pay/app", "/api/pay/create",
        "/api/merchant/commerce/order", "/api/merchant/commerce/order/status",
        "/api/marketing/group-checkout/create", "/api/marketing/product/activate",
        "/api/marketing/product/orders/9/pay", "/api/platform-pass/orders/9/pay",
        "/api/external-game/orders", "/api/pay/alipay/order",
        "/api/pay/stripe/intent", "/api/pay/stripe/applepay", "/api/pay/stripe/checkout",
        "/api/coop/deposit/create", "/api/coop/deposit/create/app",
        "/api/club/settlement/withdraw", "/api/club/personal-receiver/bind", "/api/club/personal-receiver/unbind",
        "/api/withdrawal/create", "/api/asset/withdraw", "/api/wallet/withdraw", "/api/fund/preflight/bank-withdrawal",
        "/api/cart/add", "/api/cart/order/settlement", "/api/mod-commerce/orders"
    ]

    override func tearDown() {
        ReleaseMoneyWriteSwitch.testDerivation = nil
        super.tearDown()
    }

    /// The shipped composition plus the money derivation `RegionalLaunchConfiguration.composition` installs from it.
    private func shippedChina() throws -> AppCompositionRoot {
        let shipped = RegionalLaunchConfiguration.shippedComposition(
            build: .init(market: "CN", baseURL: ReviewedMarketLaunch.chinaProductionBaseURL, bundleIdentifier: bundle, realm: realm),
            makeTransport: { SilentTransport() })
        let host = try XCTUnwrap(shipped.reviewed?.regional.apiConfiguration?.baseURL.host)
        XCTAssertEqual(host, ReleaseCommerce.productionAPIHost)
        ReviewedAreaSwitch.installReleaseMoneyDerivation(host: host)
        return shipped
    }

    private func player(_ root: AppCompositionRoot) throws -> RuntimeDependencyContext {
        let reviewed = try XCTUnwrap(root.reviewed)
        let base = try XCTUnwrap(reviewed.regional.apiConfiguration?.baseURL)
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: reviewed.storageScope.service, token: "player-token")
        return RuntimeDependencyContext(market: .china, baseURL: base, role: "player", session: session)
    }

    func testOwnerDecisionIsOn() {
        XCTAssertTrue(ReleaseCommerce.v1NoPurchase)
        XCTAssertFalse(MPCommerceGate.purchasesEnabled)
    }

    func testShippedChinaCompositionClosesEveryPurchaseAndCashOutKind() throws {
        _ = try shippedChina()
        XCTAssertFalse(ReleaseMoneyWriteSwitch.paymentEnabled)
        XCTAssertFalse(ReleaseMoneyWriteSwitch.payoutEnabled)
        XCTAssertFalse(ReleaseMoneyWriteSwitch.withdrawalEnabled)
        XCTAssertFalse(ReleaseMoneyWriteSwitch.virtualGoodsEnabled)
        // Refunds need no in-app payment and stay on the host derivation.
        XCTAssertTrue(ReleaseMoneyWriteSwitch.refundEnabled)
        XCTAssertTrue(ReleaseMoneyWriteSwitch.hostCancelRefundEnabled)
    }

    func testShippedChinaCompositionAdmitsNoPaymentRoute() throws {
        _ = try shippedChina()
        for path in Self.purchaseAndCashOutPaths {
            let kind = ReleaseMoneyWriteSwitch.kind(for: path)
            XCTAssertNotNil(kind, path)
            XCTAssertNotEqual(kind, .refund, path)
            XCTAssertTrue(ReleaseMoneyWriteSwitch.blocks(path), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/registration/payment-readiness"))
    }

    func testShippedChinaCompositionApprovesNoDevicePayment() throws {
        let root = try shippedChina()
        let context = try player(root)
        let dependencies = root.sessionDependencies(context)
        XCTAssertNotEqual(dependencies.orderLifecycleConfiguration?.devicePaymentApproved, true)
        XCTAssertNotEqual(dependencies.orderLifecycleConfiguration?.externalCheckoutApproved, true)
        XCTAssertNil(dependencies.selfPlayPayment)
    }

    func testEveryAreaSwitchLabelIsClosedOnTheProductionHost() {
        let host = ReleaseCommerce.productionAPIHost
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(apiHost: host))
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(apiHost: host, testOrDebug: false))
        XCTAssertFalse(ReviewedAreaSwitch.payout(apiHost: host))
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(host: host, testOrDebug: false))
        XCTAssertFalse(ReviewedAreaSwitch.payout(host: host, testOrDebug: false))
        XCTAssertFalse(ReviewedAreaSwitch.moneyPayments(host: host))
        XCTAssertFalse(ReviewedAreaSwitch.payout(host: host))
        let access = ReviewedAreaSwitch.admits(debug: false, apiBaseURL: ReviewedMarketLaunch.chinaProductionBaseURL)
        XCTAssertFalse(access.moneyPayments)
        XCTAssertFalse(access.payout)
        for kind in ReleaseMoneyWriteKind.allCases {
            let open = ReviewedAreaSwitch.releaseMoneyDerivation(kind, host: host)
            XCTAssertEqual(open, kind == .refund || kind == .hostCancelRefund, kind.rawValue)
        }
        // Not purchases: host cancel refunds and reading what the account already bought.
        XCTAssertTrue(ReviewedAreaSwitch.hostCancelRefund(apiHost: host))
        XCTAssertTrue(ReviewedAreaSwitch.ownedPurchaseReads(apiHost: host))
        XCTAssertFalse(ReviewedAreaSwitch.ownedPurchaseReads(apiHost: nil))
    }

    func testNoPurchaseCTAIsConstructedOnTheShippedComposition() throws {
        _ = try shippedChina()
        // Topic self-play pass: not on sale, whatever the runtime factory says; a ¥0 order is still allowed.
        XCTAssertFalse(TopicSelfPlaySaleGate.onSale(factory: nil, hasAPI: true, hasDocument: true))
        XCTAssertFalse(PlayerContentMPContract.selfPlayCreateOpen(price: 12))
        XCTAssertTrue(PlayerContentMPContract.selfPlayCreateOpen(price: 0))
        // Host tip rows, withdrawal entry and the receiver/settlement pages.
        XCTAssertFalse(MPParityAccountLinks.showsHostTips)
        XCTAssertFalse(WalletPayoutCapability.isOn)
        XCTAssertFalse(WalletPayoutCapability.decision(testOrDebug: false, apiHost: ReleaseCommerce.productionAPIHost))
        // The host's cancel-and-refund is not a purchase and stays.
        XCTAssertTrue(ActivityHostCancelRefundGate.open)
        // Paid-only activity: no sign-up CTA; a free ticket keeps the free sign-up.
        let open = ReleaseMoneyWriteSwitch.paymentEnabled
        XCTAssertTrue(ReleaseCommerce.hidesPaidSignUp(ticketPrices: [Decimal(58)], minimumAmount: 58, paymentOpen: open))
        XCTAssertTrue(ReleaseCommerce.hidesPaidSignUp(ticketPrices: [nil], minimumAmount: nil, paymentOpen: open))
        XCTAssertFalse(ReleaseCommerce.hidesPaidSignUp(ticketPrices: [Decimal(58), Decimal(0)], minimumAmount: 0, paymentOpen: open))
        XCTAssertFalse(ReleaseCommerce.hidesPaidSignUp(ticketPrices: [], minimumAmount: 0, paymentOpen: open))
    }

    /// A DEBUG/TEST build on a non-production test host keeps the old derivation, so fixtures and E2E can still
    /// exercise the dormant payment code. Release builds never reach this (`ReleaseCommerce.closes` returns true).
    func testTestHostKeepsTheDormantPaymentCodeReachableInDebugOnly() {
        let testHost = "8120.example.test"
        XCTAssertTrue(ReviewedAreaSwitch.moneyPayments(apiHost: testHost))
        ReviewedAreaSwitch.installReleaseMoneyDerivation(host: testHost)
        XCTAssertTrue(ReleaseMoneyWriteSwitch.paymentEnabled)
        XCTAssertFalse(ReleaseMoneyWriteSwitch.virtualGoodsEnabled)
        XCTAssertFalse(ReleaseCommerce.closesInThisBuild(.payment), "DEBUG/TEST build")
    }

    /// Store copy must not point anywhere to buy (App Store Review Guidelines 3.1.1 / 3.1.3).
    func testNewNoPurchaseCopyPointsNowhereElse() {
        let zh = Locale(identifier: "zh-Hans"), en = Locale(identifier: "en")
        for key in ["registration.noiap.chooseAvailableTicket", "mp.pass.tab.mine", "mp.pass.empty.mine"] {
            let chinese = appLocalized(String.LocalizationValue(stringLiteral: key), locale: zh)
            let english = appLocalized(String.LocalizationValue(stringLiteral: key), locale: en)
            for banned in ["小程序", "官网", "客服", "购买", "支付", "微信"] { XCTAssertFalse(chinese.contains(banned), key) }
            for banned in ["mini", "website", "WeChat", "buy", "purchase", "pay"] {
                XCTAssertFalse(english.lowercased().contains(banned.lowercased()), key)
            }
        }
    }
}

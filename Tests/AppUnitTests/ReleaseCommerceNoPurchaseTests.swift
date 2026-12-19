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

    private func selfPlayTopic(selfPlay: Int, price: String) throws -> TopicDetail {
        let json = #"{"id":992001,"name":"Topic","productType":1,"lifecycle":3,"selfPlay":\#(selfPlay),"selfPlayPrice":\#(price),"omsTicketList":[{"id":5,"name":"Ticket","price":29,"totalInventory":30,"remainingInventory":20}]}"#
        return try JSONDecoder().decode(TopicDetail.self, from: Data(json.utf8))
    }

    /// QA-059: a ¥0 self-play topic opens its sign-up without the external-checkout approval.
    func testFreeSelfPlayOpensWithoutCheckoutApproval() throws {
        let topic = try selfPlayTopic(selfPlay: 1, price: "0.00")
        XCTAssertTrue(TopicSelfPlaySaleGate.flowApproved(topic: topic, externalCheckoutApproved: false))
        XCTAssertEqual(L17TopicsLiveFormat.selfPlayPrice(topic), 0)
    }

    func testPaidSelfPlayStaysClosed() throws {
        let topic = try selfPlayTopic(selfPlay: 1, price: "29")
        XCTAssertFalse(TopicSelfPlaySaleGate.flowApproved(topic: topic, externalCheckoutApproved: false))
        XCTAssertEqual(L17TopicsLiveFormat.selfPlayPrice(topic), 29)
        XCTAssertFalse(try selfPlayTopic(selfPlay: 1, price: "0.5").selfPlayPrice == 0)
        XCTAssertFalse(TopicSelfPlaySaleGate.flowApproved(topic: try selfPlayTopic(selfPlay: 1, price: "0.5"), externalCheckoutApproved: false))
    }

    func testSelfPlayOffIsHidden() throws {
        let topic = try selfPlayTopic(selfPlay: 0, price: "0")
        XCTAssertFalse(TopicSelfPlaySaleGate.flowApproved(topic: topic, externalCheckoutApproved: false))
        XCTAssertFalse(TopicSelfPlaySaleGate.flowApproved(topic: topic, externalCheckoutApproved: true))
        XCTAssertNil(L17TopicsLiveFormat.selfPlayPrice(topic))
    }

    /// The sign-up grants create and consent, never `registration/pay/app`.
    func testSelfPlaySignupRoutesIssueNoPayment() throws {
        let routes = ReviewedProductionGateLeases.selfPlaySignupRoutes()
        XCTAssertNil(routes[.topicSelfPlayPay])
        XCTAssertEqual(Set(routes.keys), [.topicSelfPlayRead, .topicSelfPlayCreate, .topicSelfPlayConsentRead, .topicSelfPlayConsentWrite])
        XCTAssertFalse(routes.values.contains { $0.isEmpty })
        let paths = routes.values.flatMap { $0.map(\.path) }
        XCTAssertFalse(paths.contains { ReleaseMoneyWriteSwitch.blocks("/" + $0) }, "\(paths)")
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        XCTAssertNoThrow(try BusinessRuntimeConfiguration(market: .china, baseURL: base, namespace: "ns", accountID: 7, routes: routes))
    }

    /// No notice URL, no document: the flow (and the 免费开玩 entry) stays hidden.
    func testEmptyNoticeURLHidesSelfPlay() throws {
        XCTAssertNil(SignupNoticeDocumentProvider.configured(""))
        XCTAssertNil(SignupNoticeDocumentProvider.configured("  "))
        XCTAssertNil(SignupNoticeDocumentProvider.configured(nil))
        let test = try XCTUnwrap(URL(string: "https://test.example/"))
        let path = "api/agreement/get?type=activity_host_data_sharing"
        XCTAssertEqual(SignupNoticeDocumentProvider.noticeURL(path, baseURL: test)?.absoluteString,
                       "https://test.example/api/agreement/get?type=activity_host_data_sharing")
        XCTAssertNil(SignupNoticeDocumentProvider.noticeURL(path, baseURL: try XCTUnwrap(URL(string: "http://127.0.0.1:8099"))))
        XCTAssertNil(SignupNoticeDocumentProvider.noticeURL("http://notice.example/a", baseURL: test))
        XCTAssertEqual(SignupNoticeDocumentProvider.noticeURL("https://notice.example/a", baseURL: test)?.absoluteString, "https://notice.example/a")
    }

    func testNoticeVersionTakesTheNewerAgreeOnRecord() {
        XCTAssertEqual(SignupNoticeDocumentProvider.newer("v2.1", nil), "v2.1")
        XCTAssertEqual(SignupNoticeDocumentProvider.newer("v2.1", "v2.0"), "v2.1")
        XCTAssertEqual(SignupNoticeDocumentProvider.newer("v2.1", "v2.1"), "v2.1")
        XCTAssertEqual(SignupNoticeDocumentProvider.newer("v2.1", "v2.2"), "v2.2")
        XCTAssertEqual(SignupNoticeDocumentProvider.newer("v2.1", "v2.10"), "v2.10")
        XCTAssertEqual(SignupNoticeDocumentProvider.newer("v2.1", "latest"), "v2.1")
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

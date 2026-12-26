import XCTest
@testable import Questify

@MainActor final class WP08ReceiveNativeURLAuditTests: XCTestCase {
    private let host = "link.example.test"

    override func tearDown() {
        DeepLinkSafetyAudit.verifiedHTTPSHosts = []
        DeepLinkSafetySnapshot.latestIntake = nil
        super.tearDown()
    }

    func testUnsafeSchemeIsInertNoNavigation() throws {
        let session = AppSession()
        DeepLinkSafetyAudit.verifiedHTTPSHosts = [host]
        for raw in ["http://\(host)/topic?topicId=108", "javascript:alert(1)", "file:///tmp/topic"] {
            session.receiveNativeURL(try XCTUnwrap(URL(string: raw)))
            XCTAssertNil(session.nativeEntry, raw)
            XCTAssertNil(session.pendingDeepLink, raw)
        }
        XCTAssertEqual(DeepLinkSafetySnapshot.latestIntake?.lastEvaluatedOutcome, .rejectedUntrustedHostOrScheme)
        XCTAssertEqual(DeepLinkSafetySnapshot.latestIntake?.opensPaymentOrPasswordRoutes, false)
    }

    func testUnauthenticatedProtectedLinkDoesNotNavigate() throws {
        let session = AppSession()
        XCTAssertNil(session.account)
        DeepLinkSafetyAudit.verifiedHTTPSHosts = [host]
        let url = try XCTUnwrap(URL(string: "https://\(host)/club/workspace?clubId=88"))
        let decision = DeepLinkSafetyAudit.classify(
            url: url,
            session: DeepLinkAndUniversalLinkSafetyAudit.SessionContext(
                realmIdentifier: "cn", isAuthenticated: false, accountID: 0),
            verifiedHTTPSHosts: [host]
        )
        XCTAssertEqual(decision, .authenticationRequired(target: .clubWorkspace(clubID: 88)))
        session.receiveNativeURL(url)
        XCTAssertNil(session.nativeEntry)
        XCTAssertNil(session.pendingDeepLink)
        XCTAssertEqual(DeepLinkSafetySnapshot.latestIntake?.lastEvaluatedOutcome, .rejectedAuthenticationRequired)
    }

    func testWrongRealmRejected() throws {
        let session = AppSession()
        DeepLinkSafetyAudit.verifiedHTTPSHosts = [host]
        let opposed = session.operationalMarket == .unitedStates ? "cn-prod" : "us-prod"
        let url = try XCTUnwrap(URL(string: "https://\(host)/topic?topicId=108&realm=\(opposed)"))
        let explicit = DeepLinkSafetyAudit.classify(
            url: try XCTUnwrap(URL(string: "https://\(host)/topic?topicId=108&realm=us-prod")),
            session: DeepLinkAndUniversalLinkSafetyAudit.SessionContext(
                realmIdentifier: "cn", isAuthenticated: true, accountID: 7),
            verifiedHTTPSHosts: [host]
        )
        XCTAssertEqual(explicit, .rejected(.crossRealmRejected(linkRealm: .unitedStates, sessionRealm: .china)))
        session.receiveNativeURL(url)
        XCTAssertNil(session.nativeEntry)
        XCTAssertNil(session.pendingDeepLink)
        XCTAssertEqual(DeepLinkSafetySnapshot.latestIntake?.lastEvaluatedOutcome, .rejectedCrossMarketRealm)
    }

    func testSafePublicTopicLinkRoutes() throws {
        let session = AppSession()
        DeepLinkSafetyAudit.verifiedHTTPSHosts = [host]
        session.receiveNativeURL(try XCTUnwrap(URL(string: "https://\(host)/topic?topicId=108")))
        guard case .content(let target) = session.nativeEntry?.intent else {
            return XCTFail("expected a public topic route, got \(String(describing: session.nativeEntry?.intent))")
        }
        XCTAssertEqual(target.kind, .topic)
        XCTAssertEqual(target.id, 108)
        XCTAssertNil(session.pendingDeepLink)
        XCTAssertEqual(DeepLinkSafetySnapshot.latestIntake?.lastEvaluatedOutcome, .acceptedReadOnlyRoute)
        XCTAssertEqual(DeepLinkSafetySnapshot.latestIntake?.opensPaymentOrPasswordRoutes, false)
    }

    func testPaymentAndPasswordRoutesDoNotNavigate() throws {
        let session = AppSession()
        DeepLinkSafetyAudit.verifiedHTTPSHosts = [host]
        let raws = [
            "https://\(host)/pay",
            "https://\(host)/payment/checkout",
            "https://\(host)/password",
            "https://\(host)/login",
            "https://\(host)/api/registration/pay/app",
            "https://\(host)/api/login",
            "https://user:secret@\(host)/topic?topicId=108",
            "https://\(host)/topic?topicId=108&password=nope",
            "weixin://wap/pay",
        ]
        for raw in raws {
            session.receiveNativeURL(try XCTUnwrap(URL(string: raw)))
            XCTAssertNil(session.nativeEntry, raw)
            XCTAssertNil(session.pendingDeepLink, raw)
        }
        XCTAssertEqual(DeepLinkSafetySnapshot.latestIntake?.lastEvaluatedOutcome, .rejectedPaymentOrPasswordRoute)
        XCTAssertNil(DeepLinkSafetyAudit.navigationIntent(for: .orderDetail(orderID: "ORD-9001")))
        XCTAssertNil(DeepLinkSafetyAudit.navigationIntent(for: .memberOrders))
    }

    func testCheinLinkStillRecordsPendingWithoutOpeningPayment() throws {
        let session = AppSession()
        session.receiveNativeURL(try XCTUnwrap(URL(string: "chein://roam/go")))
        XCTAssertEqual(session.pendingDeepLink, .roamGo)
        XCTAssertNil(session.nativeEntry)
    }

    /// links-1226: a WeChat pay return (`wx<AppID>://pay/…`) and an Alipay return the waiting adapter accepts go on to
    /// the payment drivers; before, the safety intake took them as inert and the pay step only ended by its timeout.
    func testProviderReturnsReachThePaymentDrivers() throws {
        XCTAssertTrue(DeepLinkSafetyIntake.isProviderReturn(scheme: "wx1234567890abcdef", alipayWaiting: false))
        XCTAssertTrue(DeepLinkSafetyIntake.isProviderReturn(scheme: "chein-alipay-unset", alipayWaiting: true))
        XCTAssertFalse(DeepLinkSafetyIntake.isProviderReturn(scheme: "chein-alipay-unset", alipayWaiting: false))
        for scheme in ["chein", "chengyin", "https", "http", "weixin", "javascript", "file"] {
            XCTAssertFalse(DeepLinkSafetyIntake.isProviderReturn(scheme: scheme, alipayWaiting: false), scheme)
        }
        XCTAssertFalse(DeepLinkSafetyIntake.isProviderReturn(scheme: "chein", alipayWaiting: true))
        let session = AppSession()
        let pay = try XCTUnwrap(URL(string: "wx1234567890abcdef://pay/?returnKey=&ret=0"))
        XCTAssertFalse(session.consumeDeepLinkSafetyAudit(pay))
        // Nothing waits on that payment here: the drivers refuse it and nothing opens a payment page.
        XCTAssertNil(session.pendingDeepLink)
    }

    /// links-1226: a closed chein link opens 无法打开此页面 instead of nothing; it never opens the closed page.
    func testClosedCheinLinkSaysSoAndOpensNothingClosed() throws {
        for raw in ["chein://login", "chein://mp/pages/pay/index", "chengyin://mp/pages/coop/withdraw/apply",
                    "chein://mp/subpackageMember/signup/index?password=x"] {
            let session = AppSession()
            session.receiveNativeURL(try XCTUnwrap(URL(string: raw)))
            XCTAssertEqual(session.nativeEntry?.intent, NativeEntryIntent.routeError(.unsupported), raw)
            XCTAssertNil(session.pendingDeepLink, raw)
        }
        // The display-only withdrawal page still opens (QA-163).
        let session = AppSession()
        session.receiveNativeURL(try XCTUnwrap(URL(string: "chein://mp/pages/coop/withdraw/index")))
        XCTAssertNotEqual(session.nativeEntry?.intent, NativeEntryIntent.routeError(.unsupported))
    }
}

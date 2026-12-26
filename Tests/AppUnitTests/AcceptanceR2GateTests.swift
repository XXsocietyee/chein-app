import XCTest
#if canImport(QuestifyApp)
@testable import QuestifyApp
#if canImport(QuestifyCore)
import QuestifyCore
#elseif canImport(Core)
import Core
#endif
#else
@testable import Questify
#endif

/// Acceptance R2 (flows 08-11): F-12 growth, F-13 withdrawal entry, F-14 topic publish on the TEST host,
/// F-16 merchant workbench reads, F-17 payout account reload, F-18 verification result ids.
@MainActor final class AcceptanceR2GateTests: XCTestCase {
    static let base = "https://api.example.com"
    static let token = "synthetic-7"

    final class Vault: AppTokenStorage {
        var value: String?
        func read() throws -> String? { value }
        func write(_ token: String) throws { value = token }
        func clear() throws { value = nil }
    }
    final class Wire: HTTPTransport {
        var requests: [URLRequest] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(#"{"code":200,"data":{}}"#.utf8), 200)
        }
    }

    private func composition(gates: Bool, wire: Wire) throws -> AppCompositionRoot {
        let suite = "acceptance-r2-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let build = RegionalLaunchConfiguration.BuildMetadata(market: "CN", baseURL: Self.base,
            bundleIdentifier: "com.questify.ios", realm: "acceptance-r2-" + UUID().uuidString.lowercased())
        let deployment = try ReviewedAppDeployment(market: .china, baseURL: Self.base, approvedBaseURLs: [.china: [Self.base]],
            verifiedCapabilities: [.domesticChinaPhone], bundleIdentifier: "com.questify.ios", realm: build.realm!,
            reads: [], productionGatesEnabled: gates)
        let vault = Vault()
        return RegionalLaunchConfiguration.makeComposition(reviewed: deployment, build: build,
            storage: .init(defaults: defaults, tokenStore: { _ in vault }), makeTransport: { wire })
    }

    private func context(_ root: AppCompositionRoot, role: String = "player") throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: try XCTUnwrap(URL(string: Self.base)), role: role,
            session: try PlayExperienceSession(accountID: 7, epoch: 1, namespace: root.reviewed?.storageScope.service ?? "unconfigured",
                token: Self.token, role: role))
    }

    // MARK: F-12 growth center

    /// The Growth Center's own reads were never given an approval, so every card said 成长功能暂不可用.
    /// The reviewed production gate bundle now issues one (non-money own-account reads), stable per viewer.
    func testGrowthReadApprovalIsIssuedWithTheReviewedProductionGates() throws {
        let root = try composition(gates: true, wire: Wire())
        for role in ["player", "club", "merchant"] {
            let viewer = try context(root, role: role)
            let approval = try XCTUnwrap(root.growthNormalReadApproval(viewer), role)
            XCTAssertTrue(approval.matches(viewer))
            XCTAssertTrue(root.growthNormalReadApproval(viewer) === approval, "the transport's identity fence needs a stable lease")
        }
        XCTAssertNil(root.growthNormalReadApproval(try context(root, role: "guest")))
    }

    func testGrowthReadApprovalStaysClosedWithoutProductionGates() throws {
        let root = try composition(gates: false, wire: Wire())
        XCTAssertNil(root.growthNormalReadApproval(try context(root)))
    }

    // MARK: F-13 withdrawal entry (owner rule: money is TEST/DEBUG only)

    func testWithdrawalEntryOpensOnlyForTestOrDebugOffTheProductionHost() {
        XCTAssertTrue(WalletPayoutCapability.decision(testOrDebug: true, apiHost: "8120.example.test"), "DEBUG/TEST build on the TEST host")
        XCTAssertTrue(WalletPayoutCapability.decision(testOrDebug: false, apiHost: "8120.example.test"), "Release build on a test host")
        // Owner 2026-12-01 (v1 without IAP): withdrawal is off on the production host.
        XCTAssertFalse(WalletPayoutCapability.decision(testOrDebug: false, apiHost: ReviewedAreaSwitch.productionAPIHost), "production release")
        XCTAssertFalse(WalletPayoutCapability.decision(testOrDebug: true, apiHost: ReviewedAreaSwitch.productionAPIHost), "production host")
        XCTAssertFalse(WalletPayoutCapability.decision(testOrDebug: true, apiHost: "WWW.CHENGYINHUB.COM"))
        XCTAssertFalse(WalletPayoutCapability.decision(testOrDebug: true, apiHost: nil))
        XCTAssertFalse(WalletPayoutCapability.decision(testOrDebug: true, apiHost: "  "))
    }

    /// The runtime flag follows the withdrawal switch the composition installs from its own host.
    func testRuntimeWithdrawalEntryFollowsTheInstalledHostDerivation() {
        defer { ReleaseMoneyWriteSwitch.testDerivation = nil }
        ReleaseMoneyWriteSwitch.testDerivation = nil
        XCTAssertFalse(WalletPayoutCapability.isOn)
        ReviewedAreaSwitch.installReleaseMoneyDerivation(host: "8120.example.test")
        XCTAssertTrue(WalletPayoutCapability.isOn)
        ReviewedAreaSwitch.installReleaseMoneyDerivation(host: ReviewedAreaSwitch.productionAPIHost)
        XCTAssertFalse(WalletPayoutCapability.isOn, "owner 2026-12-01: no withdrawal in v1")
        ReviewedAreaSwitch.installReleaseMoneyDerivation(host: nil)
        XCTAssertFalse(WalletPayoutCapability.isOn)
    }

    // MARK: F-14 topic publish on the TEST host

    /// A DEBUG e2e run names the production base URL; the TEST-only topic edit-request routes are admitted only while
    /// the e2e composition says so. Production keeps them closed.
    func testTopicPublishRoutesOpenOnlyForTheE2ETestHost() throws {
        defer { TestHostOnlyRouteAdmission.testHostActive = false }
        let production = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        func submitGranted() -> Bool {
            ReviewedProductionGateLeases.projectEditorRoutes(baseURL: production)[.projectWrite]?
                .contains(where: { $0.path == ProjectEditRequestContract.submitPath }) == true
        }
        TestHostOnlyRouteAdmission.testHostActive = false
        // B: G7-routes (a1fc77109, bd5b8a63c) marks the edit-request routes `.missing` (no controller on the production
        // jar), so without the TEST host they are closed again; only the E2E admission opens them.
        XCTAssertFalse(submitGranted())
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + ProjectEditRequestContract.submitPath))
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertTrue(submitGranted())
        for path in [ProjectEditRequestContract.submitPath, ProjectEditRequestContract.readPath,
                     ProjectEditRequestContract.resumePostProcessingPath, TopicPublicationPath.status] {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path), path)
        }
    }

    // MARK: QA-078 community feed on the TEST host

    private func shippedChinaComposition(wire: Wire) throws -> AppCompositionRoot {
        let suite = "qa-078-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let base = ReviewedMarketLaunch.chinaProductionBaseURL
        let build = RegionalLaunchConfiguration.BuildMetadata(market: "CN", baseURL: base,
            bundleIdentifier: "com.questify.ios", realm: "qa-078-" + UUID().uuidString.lowercased())
        let deployment = try ReviewedAppDeployment(market: .china, baseURL: base, approvedBaseURLs: [.china: [base]],
            verifiedCapabilities: [.domesticChinaPhone], bundleIdentifier: "com.questify.ios", realm: build.realm!,
            reads: [], productionGatesEnabled: true, playerWritesEnabled: true)
        return RegionalLaunchConfiguration.makeComposition(reviewed: deployment, build: build,
            storage: .init(defaults: defaults, tokenStore: { _ in Vault() }), makeTransport: { wire })
    }

    private func feedRequest(token: String?) throws -> URLRequest {
        var request = URLRequest(url: try XCTUnwrap(URL(string: "https://www.chengyinhub.com/prod-api/api/v1/community/feeds/LATEST?limit=20")))
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue(token, forHTTPHeaderField: "Authorization") }
        return request
    }

    /// The TEST log line `composition refused or failed GET /prod-api/api/v1/community/feeds/LATEST: notConfigured`.
    func testTheTestHostSendsTheExactFeedRequestForAGuestAPlayerAndAMerchant() async throws {
        defer { TestHostOnlyRouteAdmission.testHostActive = false }
        TestHostOnlyRouteAdmission.testHostActive = true
        let wire = Wire()
        let transport = try shippedChinaComposition(wire: wire).transport()
        transport.current = { .init(epoch: 1, accountID: nil, role: nil, token: nil, viewerRevision: 1) }
        _ = try await transport.send(try feedRequest(token: nil))
        for role in ["player", "merchant"] {
            transport.current = { .init(epoch: 1, accountID: 7, role: role, token: Self.token, viewerRevision: 1) }
            _ = try await transport.send(try feedRequest(token: Self.token))
        }
        XCTAssertEqual(wire.requests.map { $0.url?.path }, Array(repeating: "/prod-api/api/v1/community/feeds/LATEST", count: 3))
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: Self.token, viewerRevision: 1) }
        do {
            _ = try await transport.send(try feedRequest(token: "someone-else"))
            XCTFail("a foreign token must not ride the TEST admission")
        } catch {}
        XCTAssertEqual(wire.requests.count, 3)
    }

    /// Coordinator 2026-12-22 (#823; name kept for the CI manifest): without the TEST host a guest reads exactly the five
    /// `@Anonymous` community routes; the member-only reads and every write stay closed, and a wrong token is refused.
    func testWithoutTheTestHostTheGuestFeedStaysClosed() async throws {
        TestHostOnlyRouteAdmission.testHostActive = false
        let wire = Wire()
        let transport = try shippedChinaComposition(wire: wire).transport()
        transport.current = { .init(epoch: 1, accountID: nil, role: nil, token: nil, viewerRevision: 1) }
        _ = try await transport.send(try feedRequest(token: nil))
        for entry in ReleaseReviewedRouteAdmission.guestCommunityReadRawRoutes {
            _ = try await transport.send(try reviewedRequest(entry, token: nil))
        }
        XCTAssertEqual(wire.requests.count, 1 + ReleaseReviewedRouteAdmission.guestCommunityReadRawRoutes.count)
        XCTAssertTrue(wire.requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == nil })
        for entry in ["GET /api/v1/community/me/posts", "GET /api/v1/community/drafts", "GET /api/v1/community/notifications",
                      "POST /api/v1/community/reports"] {
            do { _ = try await transport.send(try reviewedRequest(entry, token: nil)); XCTFail(entry) } catch {}
        }
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: Self.token, viewerRevision: 1) }
        do { _ = try await transport.send(try feedRequest(token: "someone-else")); XCTFail("a wrong token stays refused") } catch {}
        XCTAssertEqual(wire.requests.count, 1 + ReleaseReviewedRouteAdmission.guestCommunityReadRawRoutes.count)
    }

    // MARK: Release route review 12-22

    private func reviewedRequest(_ entry: String, token: String?) throws -> URLRequest {
        let parts = entry.split(separator: " ", maxSplits: 1).map(String.init)
        let relative = String(parts[1].dropFirst()).replacingOccurrences(of: "{}", with: "42")
        var request = URLRequest(url: try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)).appendingPathComponent(relative))
        request.httpMethod = parts[0]
        if let token { request.setValue(token, forHTTPHeaderField: "Authorization") }
        if parts[0] == "POST" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data("{}".utf8)
            // Server #438 blacklist writes (12-22 b): the route's own audit reason and the `NativeBlacklistCommand` body.
            if parts[1].hasPrefix("/api/native/blacklist/") {
                request.setValue(parts[1].hasSuffix("/settle") ? "SELF_CONFIRMED_SETTLE" : "SELF_CONFIRMED_UNBLOCK",
                                 forHTTPHeaderField: "X-Audit-Log-Reason")
                request.httpBody = Data(#"{"expected_block_id":30,"peer_id":9,"request_id":"0f8fad5b-d9cb-469f-a165-70867728950e"}"#.utf8)
            }
            // 12-26 requests: the notice click's one body, and the one-field form of 接受 / 拒绝 a message request.
            if parts[1] == "/api/official/broadcast/{}/click" { request.httpBody = IMBroadcastClick.body }
            if parts[1].hasPrefix("/api/im/dm/request/"), let token,
               let form = IMDMRequestDecision.request(baseURL: try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)),
                                                      conversationID: 42, accept: parts[1].hasSuffix("/accept"), token: token) {
                request = form
            }
        }
        return request
    }

    /// With the TEST host off, as in Release, the shipped China composition sends every route chengyin master serves that
    /// used to be TEST-only: the composition gate, the scoped gates it skips for exactly these routes, and the production
    /// wire guard under it all pass, once per request, with the viewer's own token. A foreign token and a guest do not.
    func testTheShippedCompositionSendsTheReleaseReviewedRoutesWithoutTheTestHost() async throws {
        TestHostOnlyRouteAdmission.testHostActive = false
        let wire = Wire()
        let transport = try shippedChinaComposition(wire: wire).transport()
        let entries = ReleaseReviewedRouteAdmission.signedInRawRoutes + ReleaseReviewedRouteAdmission.communityReadRawRoutes
        for entry in entries {
            let role = entry.contains(" /api/merchant/") ? "merchant" : "player"
            transport.current = { .init(epoch: 1, accountID: 7, role: role, token: Self.token, viewerRevision: 1) }
            _ = try await transport.send(try reviewedRequest(entry, token: Self.token))
        }
        XCTAssertEqual(wire.requests.count, entries.count)
        // Review of #823: a club or player account that checks tickets for a shop asks the shop access question too.
        for role in ["player", "club"] {
            transport.current = { .init(epoch: 1, accountID: 7, role: role, token: Self.token, viewerRevision: 1) }
            _ = try await transport.send(try reviewedRequest("POST /api/merchant/access/me", token: Self.token))
        }
        XCTAssertEqual(wire.requests.count, entries.count + 2)
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: Self.token, viewerRevision: 1) }
        do {
            _ = try await transport.send(try reviewedRequest("POST /api/im/send", token: "someone-else"))
            XCTFail("a foreign token must not ride the release-reviewed admission")
        } catch {}
        transport.current = { .init(epoch: 1, accountID: nil, role: nil, token: nil, viewerRevision: 1) }
        do {
            _ = try await transport.send(try reviewedRequest("POST /api/im/send", token: nil))
            XCTFail("a guest has no signed-in route")
        } catch {}
        XCTAssertEqual(wire.requests.count, entries.count + 2)
        // What chengyin master does not serve stays closed without the TEST host.
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: Self.token, viewerRevision: 1) }
        for path in TestHostOnlyRouteAdmission.rawPaths {
            do { _ = try await transport.send(try reviewedRequest("POST " + path, token: Self.token)); XCTFail(path) } catch {}
        }
        XCTAssertEqual(wire.requests.count, entries.count + 2)
    }

    /// Review of #823: a transport cut down to one task (here the merchant overview) never sends a release-reviewed route.
    func testANarrowedMerchantOverviewTransportRefusesTheReleaseReviewedRoutes() async throws {
        TestHostOnlyRouteAdmission.testHostActive = false
        let wire = Wire()
        let root = try shippedChinaComposition(wire: wire)
        let transport = root.transport()
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: Self.token, viewerRevision: 1) }
        let context = RuntimeDependencyContext(market: .china, baseURL: base, role: "player",
            session: try PlayExperienceSession(accountID: 7, epoch: 1, namespace: root.reviewed?.storageScope.service ?? "unconfigured",
                token: Self.token, role: "player"))
        let narrowed = transport.scopedForMerchantOverview(approval: try .init(market: .china, baseURL: base,
            namespace: root.reviewed?.storageScope.service ?? "unconfigured", accountID: 7), context: context, approved: { true })
        narrowed.current = transport.current
        for entry in ["POST /api/im/send", "POST /api/user/update", "GET /api/v1/community/feeds/LATEST"] {
            do { _ = try await narrowed.send(try reviewedRequest(entry, token: Self.token)); XCTFail(entry) } catch {}
        }
        XCTAssertTrue(wire.requests.isEmpty)
        // The same request on the full transport goes out.
        _ = try await transport.send(try reviewedRequest("POST /api/im/send", token: Self.token))
        XCTAssertEqual(wire.requests.count, 1)
    }

    // MARK: F-16 merchant workbench reads

    private func merchantRequest(_ path: String, events: Bool = false) throws -> URLRequest {
        let url = try XCTUnwrap(URL(string: Self.base)).appendingPathComponent(path)
        var request = try AuthRequestBuilder.makeFormRequest(url: url, fields: [:], token: Self.token, includesBody: false)
        if events {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data("{}".utf8)
        }
        return request
    }

    func testCompositionAdmitsTheMerchantWorkbenchReadsForASignedInMerchant() async throws {
        let wire = Wire()
        let transport = try composition(gates: true, wire: wire).transport()
        transport.current = { .init(epoch: 1, accountID: 7, role: "merchant", token: Self.token, viewerRevision: 1) }
        _ = try await transport.send(try merchantRequest("api/merchant/dashboard"))
        _ = try await transport.send(try merchantRequest("api/merchant/todo-summary"))
        _ = try await transport.send(try merchantRequest("api/merchant/events", events: true))
        XCTAssertEqual(wire.requests.compactMap { $0.url?.path }, ["/api/merchant/dashboard", "/api/merchant/todo-summary", "/api/merchant/events"])
    }

    func testMerchantWorkbenchReadsStayClosedForPlayersAndWithoutGates() async throws {
        for (gates, role) in [(true, "player"), (false, "merchant")] {
            let wire = Wire()
            let transport = try composition(gates: gates, wire: wire).transport()
            transport.current = { .init(epoch: 1, accountID: 7, role: role, token: Self.token, viewerRevision: 1) }
            do { _ = try await transport.send(try merchantRequest("api/merchant/dashboard")); XCTFail("\(gates) \(role)") } catch {}
            XCTAssertTrue(wire.requests.isEmpty)
        }
        let base = try XCTUnwrap(URL(string: Self.base))
        var withBody = try merchantRequest("api/merchant/dashboard"); withBody.httpBody = Data("{\"merchantId\":31}".utf8)
        XCTAssertFalse(ReviewedMerchantWorkbenchReadRoute.accepts(withBody, baseURL: base, token: Self.token))
        XCTAssertFalse(ReviewedMerchantWorkbenchReadRoute.accepts(try merchantRequest("api/merchant/orders"), baseURL: base, token: Self.token))
        XCTAssertFalse(ReviewedMerchantWorkbenchReadRoute.accepts(try merchantRequest("api/merchant/access/me"), baseURL: base, token: Self.token))
        XCTAssertFalse(ReviewedMerchantWorkbenchReadRoute.accepts(try merchantRequest("api/merchant/dashboard"), baseURL: base, token: "synthetic-8"))
    }

    // MARK: F-17 payout account reload

    func testEverySettledPayoutAccountStateOffersReload() {
        XCTAssertFalse(PayoutPageState<Int>.loading.needsSeparateReload)
        XCTAssertFalse(PayoutPageState<Int>.failed(.network).needsSeparateReload, "the failure card carries its own reload")
        XCTAssertTrue(PayoutPageState<Int>.empty.needsSeparateReload)
        XCTAssertTrue(PayoutPageState<Int>.ready(1).needsSeparateReload)
    }

    // MARK: F-18 verification result

    func testConfirmedVerificationAlwaysEndsOnAnIdentifiedResult() {
        XCTAssertEqual(NativeVerificationOutcome.make(phase: .result, outcome: .redeemed, issueKey: nil), .redeemed)
        XCTAssertEqual(NativeVerificationOutcome.make(phase: .result, outcome: .failed, issueKey: nil), .rejected)
        XCTAssertEqual(NativeVerificationOutcome.make(phase: .choosing, outcome: .needsChoice, issueKey: nil), .choose)
        // An invalid code the server refuses (or a failed send) is a result too, never a blank screen.
        XCTAssertEqual(NativeVerificationOutcome.make(phase: .result, outcome: nil, issueKey: "verification.failed"), .failed("verification.failed"))
        XCTAssertEqual(NativeVerificationOutcome.make(phase: .result, outcome: .needsChoice, issueKey: "verification.notConfigured"), .failed("verification.notConfigured"))
        XCTAssertEqual(NativeVerificationOutcome.make(phase: .result, outcome: nil, issueKey: nil), .failed("verification.failed"))
        for phase: NativeVerificationWorkflow.Phase in [.idle, .loading, .reviewing, .submitting, .unknown, .disabled] {
            XCTAssertNil(NativeVerificationOutcome.make(phase: phase, outcome: .redeemed, issueKey: nil), phase.rawValue)
        }
        XCTAssertEqual(NativeVerificationOutcome.redeemed.identifier, "verification.result.redeemed")
        XCTAssertEqual(NativeVerificationOutcome.rejected.identifier, "verification.result.rejected")
        XCTAssertEqual(NativeVerificationOutcome.failed("x").identifier, "verification.result.failed")
        XCTAssertEqual(NativeVerificationOutcome.choose.identifier, "verification.result.choose")
        XCTAssertTrue(NativeVerificationOutcome.failed("x").isFailure)
        XCTAssertFalse(NativeVerificationOutcome.rejected.isFailure)
    }
}

import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

final class ChinaReviewedRouteCapabilityTests: XCTestCase {
    func testEveryCallSiteHasOneMark() {
        XCTAssertEqual(ChinaReviewedRouteCapability.callSiteCount, 998)  // 12-24: + privacy/analytics state and set (server #469)
        XCTAssertEqual(ChinaReviewedRouteCapability.liveInProductionCount, 660)  // 12-26: club/badge/original-receipt is served (server #985) (659 -> 660); 12-24: compliance/usage-records is served (658 -> 659); 12-24: chengyin master 7695a38b (server #469) serves privacy/analytics state and set (656 -> 658); G7-routes 2026-12-01: 337 rows have no controller on chengyin master or wave2-1130 (984 -> 647); release review 12-22: chengyin master ebff74be serves club admission/receipt, roles/assign-receipt, roles/revoke-receipt (647 -> 650); 12-22 b: chengyin master d498bc17 (server #438) serves native/blacklist list, current, receipt, unblock, settle and user/follow-list (650 -> 656)
        XCTAssertEqual(ChinaReviewedRouteCapability.newBackendOnlyCount, 0)
        // Channels contract 8.1: the five /api/native/blacklist/* routes are live (375 -> 370).
        XCTAssertEqual(ChinaReviewedRouteCapability.missingCount, 338)  // 12-26: club/badge/original-receipt is served (server #985) (339 -> 338); 12-24: compliance/usage-records is served (340 -> 339); 12 workshop stubs (2026-11-13) + 334 G7-routes rows with no backend controller (docs/parity-g7/routes.md); release review 12-22 b: chengyin master d498bc17 serves the 5 native/blacklist routes and user/follow-list (346 -> 340)
        XCTAssertEqual(ChinaReviewedRouteCapability.liveInProductionCount
                + ChinaReviewedRouteCapability.newBackendOnlyCount
                + ChinaReviewedRouteCapability.missingCount,
            ChinaReviewedRouteCapability.callSiteCount
        )
        // 672 + H8 help use/skip + H1 template binding, binding-status, media attribution + in-game channel resolve/summary.
        XCTAssertEqual(ChinaReviewedRouteCapability.wiredPatternCount, 680)
        XCTAssertEqual(
            ChinaReviewedRouteCapability.productionBackendCommit,
            "014fc0d83afe9f53cf4a8b1f9544bcf634e9ce6c"
        )
        XCTAssertEqual(
            ChinaReviewedRouteCapability.publicSnapshotCommit,
            "147754ba8740abf208bda75cf86ed5901cac4c02"
        )
    }

    func testRouterPrefixesStayUnsentAndPurchasedChildrenStayConcrete() {
        XCTAssertNil(ChinaReviewedRouteCapability.mark(for: "/api/workshop/purchased"))
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/workshop/v2/purchased/list"), .liveInProduction)
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/workshop/v2/purchased/detail"), .liveInProduction)
        let closed = [
            "/api/workshop/purchased", "/api/workshop/v2/purchased/list", "/api/workshop/v2/purchased/detail",
            "/api/reward-pledge/versions", "/api/friend/channel-invite", "/api/friend/team-invite",
            "/api/merchant/payout-account/save"
        ]
        for path in closed {
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            let url = URL(string: "https://www.chengyinhub.com/prod-api" + path)!
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(URLRequest(url: url))) { error in
                XCTAssertEqual(error as? APIError, .notConfigured)
            }
        }
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/reward-pledge/versions/ver1/hold"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/reward-pledge/versions/ver1/withdraw"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/friend/channel-invite/picker"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/friend/channel-invite/command"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/friend/team-invite/picker"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/original-request"))  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.channelsSocialOwnerGrant.contains("/api/friend/channel-invite"))
        XCTAssertFalse(ChinaReviewedRouteCapability.channelsSocialOwnerGrant.contains("/api/friend/team-invite"))
        XCTAssertTrue(NativeFriendChannelInviteApproval.reads.contains("api/friend/channel-invite/picker"))
        XCTAssertTrue(NativeFriendChannelInviteApproval.writes.contains("api/friend/channel-invite/command"))
        XCTAssertFalse(NativeFriendChannelInviteApproval.reads.contains("api/friend/channel-invite"))
        XCTAssertTrue(NativeFriendTeamInviteApproval.paths.contains("api/friend/team-invite/landing"))
        XCTAssertTrue(NativeFriendTeamInviteApproval.paths.contains("api/team/original-request"))
        XCTAssertFalse(NativeFriendTeamInviteApproval.paths.contains("api/friend/team-invite"))
        XCTAssertFalse(ReleaseMoneyWriteSwitch.payoutEnabled)
        XCTAssertFalse(ReleaseMoneyWriteSwitch.paymentEnabled)
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(
            URLRequest(url: URL(string: "https://8120.example.test/api/workshop/v2/purchased/list")!)))
    }

    func testTemplatedAndConcreteRoutesRejectBarePrefixes() {
        for bare in [
            "/api/channels/member-state-requests",
            "/api/friend/channel-invite",
            "/api/friend/team-invite",
            "/api/reward-pledge/versions",
            "/api/rewards/noncash/subjects",
            "/api/rewards/noncash/versions",
            "/api/merchant/payout-account/save"
        ] {
            XCTAssertNil(ChinaReviewedRouteCapability.mark(for: bare), bare)
        }
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsRewardPledge("/api/rewards/noncash/subjects"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsRewardPledge("/api/rewards/noncash/versions"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsRewardPledge("/api/rewards/noncash/subjects/42"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsRewardPledge("/api/rewards/noncash/versions/ver1"))
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/channels/member-state-requests/{}"), .missing)  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/reward-pledge/versions/{}/hold"), .missing)  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/reward-pledge/versions/{}/withdraw"), .missing)  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/rewards/noncash/subjects/{}"), .missing)  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/rewards/noncash/versions/{}"), .missing)  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        for p in [
            "/api/friend/channel-invite/picker", "/api/friend/channel-invite/command",
            "/api/friend/channel-invite/batch", "/api/friend/channel-invite/notice",
            "/api/friend/channel-invite/landing", "/api/friend/channel-invite/mine",
            "/api/friend/channel-invite/receipt", "/api/friend/team-invite/picker",
            "/api/friend/team-invite/landing", "/api/friend/team-invite/mine"
        ] {
            // G7-routes (a1fc77109): no /api/friend controller on chengyin master or wave2-1130; the MP never calls these.
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: p), .missing, p)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(p), p)
        }
    }

    func testPasswordBankAndVirtualGoodsStayHiddenByCapability() {
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/login"), .liveInProduction)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/login"))
        XCTAssertEqual(ChinaReviewedRouteCapability.hidingCapability(for: "api/login"), .usernamePassword)
        XCTAssertTrue(ChinaReviewedRouteCapability.isHiddenFromChinaReviewed("/api/login"))

        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/withdrawal/create"), .liveInProduction)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/withdrawal/create"))
        XCTAssertEqual(ChinaReviewedRouteCapability.hidingCapability(for: "/api/fund/preflight/bank-withdrawal"), .merchantPayout)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/fund/preflight/{}/confirm"))

        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/withdrawal/list"), .liveInProduction)
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/withdrawal/list"))
        XCTAssertNil(ChinaReviewedRouteCapability.hidingCapability(for: "/api/withdrawal/list"))

        for path in ["/api/cart/list", "/api/product/info", "/api/product/list", "/api/registration/pay", "/api/registration/pay/app"] {
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), .liveInProduction, path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            XCTAssertEqual(ChinaReviewedRouteCapability.hidingCapability(for: path), .digitalContentPayment, path)
        }
        // Live on TEST r2 f37301c79, but still never admitted: virtual goods stay forced off.
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/pay/create"), .missing)  // G7-routes: no backend controller (docs/parity-g7/routes.md)
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/pay/create"))
    }

    func testHiddenRoutesAreNotOfferedOnChinaOrWithoutAHost() throws {
        let china = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        let fixture = try XCTUnwrap(URL(string: "https://example.test/native"))
        let hidden = [
            "/api/login", // d1092e29f admitted the public map-layer read
            "/api/withdrawal/create", "/api/fund/preflight/bank-withdrawal",
            "/api/cart/list", "/api/product/info", "/api/registration/pay", "/api/registration/pay/app",
            "/api/pay/create", "/api/approved-topic-release/v1/prepare"
        ]
        for path in hidden {
            XCTAssertFalse(ChinaReviewedRouteCapability.offersFeature(path, baseURL: nil), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.offersFeature(path, baseURL: china), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.offersFeature(path, baseURL: fixture), path)
        }
        XCTAssertTrue(ChinaReviewedRouteCapability.offersFeature("/api/activity/list", baseURL: china))
        XCTAssertTrue(ChinaReviewedRouteCapability.offersFeature("/api/withdrawal/list", baseURL: china))
        XCTAssertTrue(ChinaReviewedRouteCapability.offersFeature("/api/login/phone", baseURL: china))
        XCTAssertNil(ReviewedMarketLaunch.approvedBaseURLs[.unitedStates])

        let paid = try RegionalConfiguration(
            market: .china,
            baseURL: ReviewedMarketLaunch.chinaProductionBaseURL,
            approvedBaseURLs: ReviewedMarketLaunch.approvedBaseURLs,
            verifiedCapabilities: [.domesticChinaPhone, .digitalContentPayment, .merchantPayout, .usernamePassword]
        )
        // G7-routes (a1fc77109): ApiMapController has no /public-layers mapping, so even a fully verified China build hides it.
        XCTAssertFalse(paid.showsRoute("/api/map/public-layers"))
        XCTAssertFalse(paid.showsRoute("/api/login"))
        XCTAssertFalse(paid.showsRoute("/api/withdrawal/create"))
        XCTAssertFalse(paid.showsRoute("/api/cart/list"))
        XCTAssertFalse(paid.showsRoute("/api/registration/pay"))
        XCTAssertTrue(paid.showsRoute("/api/play/help"))
        XCTAssertTrue(paid.showsRoute("/api/team/command"))
        XCTAssertFalse(paid.showsRoute("/api/friend/request")) // G7-routes (a1fc77109): no /api/friend controller
        XCTAssertTrue(paid.showsRoute("/api/activity/list"))
        XCTAssertTrue(paid.showsRoute("/api/withdrawal/list"))
        XCTAssertTrue(paid.showsRoute("/api/login/phone"))
        let offline = try RegionalConfiguration(market: .china)
        XCTAssertFalse(offline.showsRoute("/api/activity/list"))
        let other = try RegionalConfiguration(
            market: .china,
            baseURL: "https://example.test/native",
            approvedBaseURLs: [.china: ["https://example.test/native"]]
        )
        XCTAssertTrue(other.showsRoute("/api/map/public-layers"))
        XCTAssertFalse(other.showsRoute("/api/cart/list"))
        XCTAssertFalse(other.showsRoute("/api/withdrawal/create"))
        XCTAssertFalse(other.showsRoute("/api/login"))
    }

    func testMissingAndNewBackendRoutesStayDark() {
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/play/help"), .liveInProduction)
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/play/help"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/play/help/receipt"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/command"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/command/query"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/command/cancel"))
        XCTAssertNil(ChinaReviewedRouteCapability.mark(for: "/api/author-write/receipt"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/author-write/receipt"))
    }

    func testLiveRoutesAndPrefixChildrenAreAdmitted() {
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/play/nodes"), .liveInProduction)
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/play/nodes"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/play/os/15"))
        XCTAssertEqual(ChinaReviewedRouteCapability.normalized("/api/play/os/15"), "/api/play/os/{}")
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/coupon/command-receipt"))
        // 2026-11-13 backend-final-gaps: served on TEST r2; the app feature is still not wired (listed for follow-up).
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/coupon/command-receipt"), .missing)  // G7-routes: no backend controller (docs/parity-g7/routes.md)
    }

    func testOnlyTheChinaProductionHostIsGated() async throws {
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        let live = base.appendingPathComponent("api/withdrawal/list")
        let hidden = base.appendingPathComponent("api/login")
        XCTAssertTrue(ChinaReviewedRouteCapability.targetsChinaProduction(live))
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(live))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(hidden))
        let other = try XCTUnwrap(URL(string: "https://example.com/prod-api/api/login"))
        XCTAssertFalse(ChinaReviewedRouteCapability.targetsChinaProduction(other))
        XCTAssertNil(ReviewedMarketLaunch.approvedBaseURLs[.unitedStates])

        let wire = ChinaRouteRecorder()
        let transport = ChinaReviewedProductionTransport(underlying: wire)
        do {
            _ = try await transport.send(URLRequest(url: hidden))
            XCTFail("password login must not leave the device")
        } catch APIError.notConfigured {
        }
        XCTAssertEqual(wire.calls, 0)
        let allowed = try await transport.send(URLRequest(url: live))
        XCTAssertEqual(allowed.1, 204)
        XCTAssertEqual(wire.calls, 1)
        _ = try await transport.send(URLRequest(url: other))
        XCTAssertEqual(wire.calls, 2)

        try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(URLRequest(url: other))
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(URLRequest(url: hidden))) { error in
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
    }

    // MARK: G7-routes cross-check (docs/parity-g7/routes.md)

    /// Every route a production-admitted screen can call goes through `admitsChinaProductionCall`. Whatever it
    /// admits must be served: never backend-missing, and `.liveInProduction` wherever the catalog marks it.
    func testG7EveryAdmittedProductionRouteIsLiveAndServed() {
        var admitted = 0, refused = 0
        for path in ChinaReviewedRouteCapability.admissionCandidatePaths.sorted() {
            let concrete = path.replacingOccurrences(of: "{}", with: "12")
            for probe in [path, concrete] where ChinaReviewedRouteCapability.admitsChinaProductionCall(probe) {
                admitted += 1
                XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(probe), probe)
                if let mark = ChinaReviewedRouteCapability.mark(for: probe) {
                    XCTAssertEqual(mark, .liveInProduction, probe)
                }
                if let mark = ChinaReviewedRouteCapability.mark(for: ChinaReviewedRouteCapability.normalized(probe)) {
                    XCTAssertEqual(mark, .liveInProduction, probe)
                }
            }
            if !ChinaReviewedRouteCapability.admitsChinaProductionCall(path) { refused += 1 }
        }
        XCTAssertGreaterThan(admitted, 300)
        XCTAssertGreaterThan(refused, 300)
    }

    /// A `.missing` row is never admitted, whatever owner grant lists it, and its concrete children are refused too.
    func testG7NoMissingRowIsAdmitted() {
        for path in ChinaReviewedRouteCapability.admissionCandidatePaths
        where ChinaReviewedRouteCapability.mark(for: path) == .missing {
            XCTAssertTrue(ChinaReviewedRouteCapability.isBackendMissing(path), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            let concrete = path.replacingOccurrences(of: "{}", with: "12") + (path.hasSuffix("/") ? "probe" : "")
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(concrete), concrete)
        }
        // A served sibling keeps working: an exact live row wins over a `{}` row, and action segments stay served.
        for live in ["/api/team/my", "/api/im/send", "/api/club/event-ops/waitlist/join", "/api/merchant/reviews/public",
                     "/api/workshop/v2/purchased/list", "/api/city/nodes/12/complete"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(live), live)
        }
        // The CB93 rewrites still reach a served route.
        XCTAssertEqual(ChinaReviewedRouteAdaptation.productionPath(forMissing: "/api/join-request/submit"), "/api/club/join")
        XCTAssertEqual(ChinaReviewedRouteAdaptation.productionPath(forMissing: "/api/space/leave"), "/api/club/quit")
    }

    /// One route per family with no controller: the production transport sends none of them, a fixture host still
    /// does, and `offersFeature` hides the entry on the China host only.
    func testG7UnservedFamiliesNeverLeaveTheDeviceOnTheChinaHost() async throws {
        let china = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        let fixture = try XCTUnwrap(URL(string: "https://example.test/native"))
        let samples = [
            "/api/activity/create-requests/read", "/api/approved-topic-release/v1/prepare", "/api/asset/withdraw",
            "/api/channel-platform/admission/requests/probe", "/api/channel/12/board", "/api/channels/probe",
            "/api/city-game/probe", "/api/city-value/visits", "/api/city/walking/target",
            "/api/club-compensation/quality/evidence", "/api/club/activity/cancel", "/api/common/uploadOSS/receipt",
            "/api/coupon/command-receipt", "/api/free-explore/bundle/transfer",
            "/api/friend/probe", "/api/growth/leaderboard/anonymous", "/api/guilds/12/12/channels",
            "/api/im/appeals", "/api/invite/revoke", "/api/join-request/approve",
            "/api/location-share/personal", "/api/map/public-layers", "/api/marketing/product",
            "/api/merchant/authoring/draft-selection/list", "/api/native/device/status", "/api/npc/chat/delete",
            "/api/official/v2/events", "/api/onboarding/get", "/api/pay/create",
            "/api/play/advanced/time-window", "/api/privacy/progress", "/api/progress/meter",
            "/api/project/state-requests/context", "/api/registration/original-event", "/api/reward-pledge",
            "/api/rewards/noncash", "/api/space/join-pause", "/api/support/tickets",
            "/api/team/original-request", "/api/template/author-requests/read", "/api/topic/attribute-author",
            "/api/ugc/block", "/api/us/auth/apple/challenges", "/api/native/home/return",
            "/api/welcome-screen/get", "/api/workshop/owned", "/api/external-game/sessions/start",
            "/api/mod-commerce/probe", "/api/mod-installation/probe", "/api/mod-owned-report/probe",
            "/api/mod-settlement/probe", "/api/mod-upgrade/probe", "/api/coop/candidates/reject",
            "/api/creator/analytics/post-game-outcome", "/api/member/attributes", "/api/roam/territory/checkin"
        ]
        let wire = ChinaRouteRecorder()
        let transport = ChinaReviewedProductionTransport(underlying: wire)
        for path in samples {
            XCTAssertTrue(ChinaReviewedRouteCapability.isBackendMissing(path), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.offersFeature(path, baseURL: china), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.isHiddenFromChinaReviewed(path), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.offersFeature(path, baseURL: fixture), path)
            let url = china.appendingPathComponent(String(path.dropFirst()))
            do {
                _ = try await transport.send(URLRequest(url: url))
                XCTFail("sent without a backend: \(path)")
            } catch APIError.notConfigured {
            }
        }
        XCTAssertEqual(wire.calls, 0)
        _ = try await transport.send(URLRequest(url: fixture.appendingPathComponent("api/friend/probe")))
        XCTAssertEqual(wire.calls, 1)
    }
}

private final class ChinaRouteRecorder: HTTPTransport {
    var calls = 0
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        calls += 1
        return (Data(), 204)
    }
}

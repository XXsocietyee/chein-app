import XCTest
@testable import QuestifyCore

/// Release route review 12-22. Every test runs with `TestHostOnlyRouteAdmission.testHostActive = false`, the constant a
/// Release build compiles, and checks the routes chengyin master serves against the production wire guard
/// (`refuseUnwiredChinaProduction`, which every reviewed transport calls) and the production route table.
final class ReleaseReviewedRouteAdmissionTests: XCTestCase {
    override func setUp() {
        super.setUp()
        TestHostOnlyRouteAdmission.testHostActive = false
    }

    override func tearDown() {
        TestHostOnlyRouteAdmission.testHostActive = false
        super.tearDown()
    }

    private var base: URL { URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)! }

    /// `METHOD /path` with `{}` filled by a numeric id, as the app sends it.
    private func request(_ entry: String, token: String? = "synthetic-token", body: Data? = nil) throws -> URLRequest {
        let parts = entry.split(separator: " ", maxSplits: 1).map(String.init)
        let relative = String(parts[1].dropFirst()).replacingOccurrences(of: "{}", with: "42")
        var request = URLRequest(url: base.appendingPathComponent(relative))
        request.httpMethod = parts[0]
        if let token { request.setValue(token, forHTTPHeaderField: "Authorization") }
        if parts[0] == "POST" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body ?? Data("{}".utf8)
        } else {
            request.httpBody = body
        }
        return request
    }

    private var allEntries: [String] {
        ReleaseReviewedRouteAdmission.signedInRawRoutes + ReleaseReviewedRouteAdmission.communityReadRawRoutes
    }

    func testEveryReviewedRoutePassesTheProductionWireGuardInRelease() throws {
        XCTAssertEqual(ReleaseReviewedRouteAdmission.signedInRawRoutes.count, 47)
        for entry in allEntries {
            let sent = try request(entry)
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(sent, baseURL: base), entry)
            XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(sent), entry)
            XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(
                ChinaReviewedRouteAdaptation.adapt(sent) ?? sent), entry)
        }
    }

    func testNoReviewedRouteMovesMoneyIsForcedOffOrIsMarkedMissing() {
        for entry in allEntries {
            let path = String(entry.split(separator: " ", maxSplits: 1)[1])
            XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: path), entry)
            XCTAssertNil(ChinaReviewedRouteCapability.forcedOff(path), entry)
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), entry)
        }
        for path in ReleaseReviewedRouteAdmission.rawPaths {
            XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: path), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
    }

    func testTheChecksStayStrict() throws {
        // No Authorization header: not a signed-in route (guests have `admitsGuestCommunityRead` for five reads only).
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("POST /api/im/send", token: nil), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("GET /api/v1/community/feeds/LATEST", token: nil), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("POST /api/im/send", token: ""), baseURL: base))
        // Exact METHOD.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("GET /api/im/send"), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("POST /api/v1/community/feeds/LATEST"), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("DELETE /api/v1/community/posts/{}"), baseURL: base))
        // A community read is a GET without a body.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(
            try request("GET /api/v1/community/posts/{}", body: Data("{}".utf8)), baseURL: base))
        // Only the app's own feed modes and reference types, no wildcard segment.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("GET /api/v1/community/feeds/ANY"), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("GET /api/v1/community/reference-options/WALLET"), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("GET /api/v1/community/feeds"), baseURL: base))
        // Not a prefix rule: a child or a sibling is refused.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("POST /api/im/send/extra"), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("POST /api/merchant/finance/withdraw"), baseURL: base))
        // `..` and `//`.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/im/../pay/create", method: "POST"))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api//im/send", method: "POST"))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "", method: "POST"))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/im/send", method: nil))
        // Same scheme, host and port as the base, and below the base path.
        var other = try request("POST /api/im/send")
        other.url = URL(string: "https://evil.example/prod-api/api/im/send")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        other.url = URL(string: "http://www.chengyinhub.com/prod-api/api/im/send")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        other.url = URL(string: "https://www.chengyinhub.com:8443/prod-api/api/im/send")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        other.url = URL(string: "https://www.chengyinhub.com/api/im/send")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        other.url = URL(string: "https://user:pw@www.chengyinhub.com/prod-api/api/im/send")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        // Money routes stay out.
        for path in ["api/pay/create", "api/wallet/withdraw", "api/registration/pay", "api/external-game/orders",
                     "api/registration/cancel-refund", "api/withdrawal/create"] {
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: path, method: "POST"), path)
        }
    }

    /// Coordinator 2026-12-22 (#823): a guest reads exactly the five `@Anonymous` community routes in Release.
    func testAGuestReadsTheFiveAnonymousCommunityRoutesOnly() throws {
        XCTAssertEqual(ReleaseReviewedRouteAdmission.guestCommunityReadRawRoutes.count, 4 + SquareFeedMode.allCases.count)
        for entry in ReleaseReviewedRouteAdmission.guestCommunityReadRawRoutes {
            let guest = try request(entry, token: nil)
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(guest, baseURL: base), entry)
            XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(guest), entry)
            // With a token it is a signed-in read, never a guest one.
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(try request(entry), baseURL: base), entry)
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(try request(entry, token: ""), baseURL: base), entry)
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(
                try request(entry, token: nil, body: Data("{}".utf8)), baseURL: base), entry)
        }
        for entry in ["GET /api/v1/community/me/posts", "GET /api/v1/community/drafts", "GET /api/v1/community/notifications",
                      "GET /api/v1/community/me/bookmarks", "GET /api/v1/community/me/enforcements",
                      "GET /api/v1/community/notification-preferences", "GET /api/v1/community/posts/{}/revisions",
                      "GET /api/v1/community/reference-options/TOPIC", "GET /api/v1/community/feeds/ANY",
                      "POST /api/v1/community/reports", "POST /api/v1/community/posts/{}/comments"] {
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(try request(entry, token: nil), baseURL: base), entry)
            if !ChinaReviewedRouteCapability.admitsChinaProductionCall(String(entry.split(separator: " ")[1]).replacingOccurrences(of: "{}", with: "42")) {
                XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(try request(entry, token: nil)), entry)
            }
        }
        var other = try request("GET /api/v1/community/capabilities", token: nil)
        other.url = URL(string: "https://evil.example/prod-api/api/v1/community/capabilities")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(other, baseURL: base))
        other.url = URL(string: "https://www.chengyinhub.com/api/v1/community/capabilities")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(other, baseURL: base))
    }

    func testMerchantReadsNeedAMerchantViewer() throws {
        let dashboard = try request("POST /api/merchant/dashboard")
        XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsViewer(role: "merchant", request: dashboard, baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsViewer(role: "player", request: dashboard, baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsViewer(role: nil, request: dashboard, baseURL: base))
        // Review of #823: the shop access question is open to every signed-in role (ticket checking for a shop).
        let access = try request("POST /api/merchant/access/me")
        for role in ["player", "club", "merchant"] {
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsViewer(role: role, request: access, baseURL: base), role)
        }
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsViewer(role: nil, request: access, baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsViewer(role: "player", request: try request("POST /api/merchant/access/me/extra"), baseURL: base))
        let send = try request("POST /api/im/send")
        for role in ["player", "club", "merchant"] {
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsViewer(role: role, request: send, baseURL: base), role)
        }
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsViewer(role: "admin", request: send, baseURL: base))
    }

    /// The routes chengyin master does not serve stay TEST-only and refused in Release.
    func testTheTestOnlyRoutesStayClosedInRelease() throws {
        XCTAssertTrue(TestHostOnlyRouteAdmission.signedInRawRoutes.isEmpty)
        for path in TestHostOnlyRouteAdmission.rawPaths {
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), .missing, path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            XCTAssertFalse(ReleaseReviewedRouteAdmission.paths.contains(ChinaReviewedRouteCapability.normalized(path)), path)
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(try request("POST " + path)), path)
        }
        // The two lists never overlap.
        let release = ReleaseReviewedRouteAdmission.signedInRoutes
        XCTAssertTrue(release.isDisjoint(with: TestHostOnlyRouteAdmission.signedInRoutes))
        XCTAssertTrue(ReleaseReviewedRouteAdmission.paths.isDisjoint(with: TestHostOnlyRouteAdmission.paths))
    }

    /// Wrong `.missing` rows corrected: chengyin master serves these.
    func testRowsTheServerServesAreNotMissing() {
        for path in ["/api/club/admission/receipt", "/api/club/roles/assign-receipt", "/api/club/roles/revoke-receipt"] {
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), .liveInProduction, path)
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), path)
        }
        for path in ["/api/external-game/submissions", "/api/external-game/submissions/mine", "/api/external-game/submissions/42",
                     "/api/external-game/submissions/42/cancel", "/api/external-game/submissions/42/resubmit",
                     "/api/external-game/catalog", "/api/external-game/catalog/rpg.one", "/api/external-game/catalog/rpg.one/package",
                     "/api/external-game/signing-key", "/api/external-game/reports"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
        // The children master does not serve stay refused; paid orders stay behind their money switch as well.
        for path in ["/api/external-game/catalog/rpg.one/monetization", "/api/external-game/creator/summary",
                     "/api/external-game/entitlements/mine", "/api/external-game/nodes/7/binding", "/api/external-game/orders",
                     "/api/external-game/orders/EGO_01", "/api/external-game/orders/EGO_01/confirm-test",
                     "/api/external-game/sessions/start", "/api/external-game/sessions/EGS_01/result"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.isBackendMissing(path), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/external-game/orders"), .payment)
    }
}

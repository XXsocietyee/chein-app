import XCTest
@testable import QuestifyCore

/// Acceptance R2 F-14: the TEST-only topic publish routes reach the production route table only while a DEBUG/TEST
/// e2e run says the requests are rewritten to TEST. Off by default; Release compiles a constant false.
final class AcceptanceR2TestHostRouteTests: XCTestCase {
    override func tearDown() {
        TestHostOnlyRouteAdmission.testHostActive = false
        super.tearDown()
    }

    /// G7-routes (a1fc77109, docs/parity-g7/routes-confirmed-missing.txt): /api/topic/edit-requests/* has no
    /// controller on chengyin master or feature/wave2-integrated-1130 (ApiTopicController maps no edit-requests),
    /// so production refuses them. Only the DEBUG/TEST E2E host admission (constant false in Release) opens them.
    /// G9-ct2: /api/topic/publish-status IS served (chengyin master and wave2-1130 ApiTopicStateKeyController.java:267,
    /// `@GetMapping("/publish-status")` under `/api/topic`), is not in routes-confirmed-missing.txt, and stays
    /// .liveInProduction (P2-6, f85a43975), so production admits it with or without the TEST host.
    func testTopicEditRequestRoutesAreRefusedOnProductionWithoutABackend() {
        TestHostOnlyRouteAdmission.testHostActive = false
        let served = "/api/topic/publish-status"
        for path in TestHostOnlyRouteAdmission.rawPaths where path != served {
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), .missing, path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: served), .liveInProduction)
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(served))
        TestHostOnlyRouteAdmission.testHostActive = true
        for path in TestHostOnlyRouteAdmission.rawPaths {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
    }

    /// Release route review 12-22: publish-status is served on chengyin master and moved to `ReleaseReviewedRouteAdmission`;
    /// the three edit-request routes stay TEST-only (test name kept for the CI manifest).
    func testOnlyTheFourTopicPublishRoutesAreListedAndNoneMovesMoney() {
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertEqual(TestHostOnlyRouteAdmission.paths.count, 3)
        XCTAssertFalse(TestHostOnlyRouteAdmission.paths.contains("/api/topic/publish-status"))
        XCTAssertFalse(TestHostOnlyRouteAdmission.admits(ChinaReviewedRouteCapability.normalized("/api/pay/create")))
        XCTAssertFalse(TestHostOnlyRouteAdmission.admits(ChinaReviewedRouteCapability.normalized("/api/wallet/withdraw")))
        for path in TestHostOnlyRouteAdmission.rawPaths {
            XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: ChinaReviewedRouteCapability.normalized(path)), path)
            XCTAssertNil(ChinaReviewedRouteCapability.forcedOff(path), path)
        }
    }

    /// Owner decision #15: the TEST host admits community reads (feed, post detail, comments); production never does.
    func testCommunityReadsOpenOnlyOnTheTestHostAndOnlyAsBodylessGets() {
        let reads = ["api/v1/community/feeds/LATEST", "api/v1/community/feeds/NEARBY", "api/v1/community/posts/42",
                     "api/v1/community/posts/42/comments", "api/v1/community/capabilities"]
        TestHostOnlyRouteAdmission.testHostActive = false
        for path in reads {
            XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: path, method: "GET", body: nil), path)
        }
        TestHostOnlyRouteAdmission.testHostActive = true
        for path in reads {
            XCTAssertTrue(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: path, method: "GET", body: nil), path)
            XCTAssertTrue(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: path, method: "GET", body: Data()), path)
        }
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: "api/v1/community/posts/42/actions", method: "POST", body: Data("{}".utf8)))
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: "api/v1/community/posts", method: "GET", body: Data("{}".utf8)))
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: "api/v1/community/../pay/create", method: "GET", body: nil))
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: "api/pay/create", method: "GET", body: nil))
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(relative: "api/creativesquare/list", method: "GET", body: nil))
    }

    /// QA-078: the exact request from the TEST log, `GET /prod-api/api/v1/community/feeds/LATEST`, against the shipped base.
    func testTheShippedFeedRequestShapeIsAdmittedOnTheTestHost() throws {
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        let feed = try XCTUnwrap(URL(string: "https://www.chengyinhub.com/prod-api/api/v1/community/feeds/LATEST?limit=20"))
        XCTAssertEqual(base.appendingPathComponent("api/v1/community/feeds/LATEST").path, "/prod-api/api/v1/community/feeds/LATEST")
        var request = URLRequest(url: feed)
        request.httpMethod = "GET"
        request.setValue("synthetic-token", forHTTPHeaderField: "Authorization")
        TestHostOnlyRouteAdmission.testHostActive = false
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(request, baseURL: base))
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertTrue(TestHostOnlyRouteAdmission.admitsCommunityRead(request, baseURL: base))
        var other = request
        other.url = URL(string: "https://evil.example/prod-api/api/v1/community/feeds/LATEST?limit=20")
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(other, baseURL: base))
        other.url = URL(string: "https://www.chengyinhub.com/api/v1/community/feeds/LATEST")
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(other, baseURL: base))
        var write = request
        write.httpMethod = "POST"
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsCommunityRead(write, baseURL: base))
    }

    /// QA-078: the production wire guard under every reviewed composition refused this exact request with `notConfigured`.
    func testTheProductionWireGuardPassesTheFeedReadOnlyOnTheTestHost() throws {
        defer { TestHostOnlyRouteAdmission.testHostActive = false }
        var request = URLRequest(url: try XCTUnwrap(URL(string: "https://www.chengyinhub.com/prod-api/api/v1/community/feeds/LATEST?limit=20")))
        request.httpMethod = "GET"
        // Coordinator 2026-12-22 (#823): the guest feed is one of the five `@Anonymous` reads Release admits too.
        TestHostOnlyRouteAdmission.testHostActive = false
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        var own = request
        own.url = URL(string: "https://www.chengyinhub.com/prod-api/api/v1/community/me/posts")
        if !ChinaReviewedRouteCapability.admitsChinaProductionCall(try XCTUnwrap(own.url)) {
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(own))
        }
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(own))
        var write = request
        write.httpMethod = "POST"
        write.httpBody = Data("{}".utf8)
        if !ChinaReviewedRouteCapability.admitsChinaProductionCall(try XCTUnwrap(write.url)) {
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(write))
        }
    }

    /// QA-260: the finished-walk archive (ApiRoamController POST /api/roam/session/records) was a TEST-host signed-in route.
    /// Release route review 12-22: chengyin master serves it, so it is a Release-reviewed signed-in route now.
    func testRoamSessionRecordsArchiveIsASignedInTestHostRoute() {
        TestHostOnlyRouteAdmission.testHostActive = false
        XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/roam/session/records", method: "POST"))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/roam/session/records", method: "GET"))
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsSignedInRoute(relative: "api/roam/session/records", method: "POST"))
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: ChinaReviewedRouteCapability.normalized("/api/roam/session/records")))
    }
}

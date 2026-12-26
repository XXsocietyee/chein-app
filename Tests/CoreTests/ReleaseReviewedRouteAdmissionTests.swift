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
            // Server #438 writes: the route's own audit reason and the `NativeBlacklistCommand` body.
            if parts[1].hasPrefix("/api/native/blacklist/") {
                request.setValue(parts[1].hasSuffix("/settle") ? "SELF_CONFIRMED_SETTLE" : "SELF_CONFIRMED_UNBLOCK",
                                 forHTTPHeaderField: "X-Audit-Log-Reason")
                request.httpBody = body ?? Self.blacklistCommand
            }
            // 使用数据 set: the one field the client sends.
            if parts[1] == "/api/privacy/analytics/set" { request.httpBody = body ?? Self.usageDataSet }
            if parts[1] == "/api/privacy/analytics/state", body?.isEmpty == true { request.httpBody = nil }
            // 12-26 requests: the notice click sends its one fixed body.
            if parts[1] == "/api/official/broadcast/{}/click" { request.httpBody = body ?? IMBroadcastClick.body }
            // 12-26 requests: 接受 / 拒绝 send their one-field form.
            if parts[1].hasPrefix("/api/im/dm/request/"), let form = IMDMRequestDecision.request(
                baseURL: base, conversationID: 42, accept: parts[1].hasSuffix("/accept"), token: token ?? "synthetic-token") {
                request = form
                if token == nil { request.setValue(nil, forHTTPHeaderField: "Authorization") }
            }
        } else {
            request.httpBody = body
        }
        return request
    }

    /// `NativeBlacklistCommand.body()` for peer 9, block 30 (sorted keys, lower-case request id).
    static let blacklistCommand = Data(#"{"expected_block_id":30,"peer_id":9,"request_id":"0f8fad5b-d9cb-469f-a165-70867728950e"}"#.utf8)

    /// `PlayerGapService.privacyAnalyticsSet(enabled: true)`: sorted keys, a JSON boolean.
    static let usageDataSet = Data(#"{"enabled":true}"#.utf8)

    private var allEntries: [String] {
        ReleaseReviewedRouteAdmission.signedInRawRoutes + ReleaseReviewedRouteAdmission.communityReadRawRoutes
    }

    func testEveryReviewedRoutePassesTheProductionWireGuardInRelease() throws {
        XCTAssertEqual(ReleaseReviewedRouteAdmission.signedInRawRoutes.count, 62)  // the two club role receipts (12-26) + 47 + the six server #438 routes (12-22 b) + 使用数据 state and set (server #469, 12-24) + the notice click, the two message-request decisions and the review log (12-26) + the own pass read (12-26)
        for entry in allEntries {
            let sent = try request(entry)
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(sent, baseURL: base), entry)
            // The store character pages are an AI feature: reviewed, but not sent while `PlayerLaunch.aiFeaturesEnabled` is false.
            if AIFeatureRoutes.contains(path: sent.url?.path ?? "") {
                XCTAssertTrue(entry.contains("/api/merchant/npc/"), entry)
                XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(sent), entry)
                continue
            }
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

    /// Coordinator 12-26: the member's own pass is readable; nothing that sells, quotes or pays one is.
    func testTheOwnPassReadIsOneExactSignedInRead() throws {
        func admits(_ request: URLRequest) -> Bool { ReleaseReviewedRouteAdmission.admitsSignedInRoute(request, baseURL: base) }
        let read: URLRequest = try request("GET /api/platform-pass")
        XCTAssertTrue(admits(read))
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(read))
        for refused in [try request("GET /api/platform-pass", token: nil), try request("POST /api/platform-pass"),
                        try request("GET /api/platform-pass", body: Data("{}".utf8)), try request("GET /api/platform-pass/library"),
                        try request("POST /api/platform-pass/orders")] {
            XCTAssertFalse(admits(refused), refused.url?.path ?? "")
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(refused), refused.url?.path ?? "")
        }
        var query: URLRequest = read
        query.url = try XCTUnwrap(URL(string: try XCTUnwrap(read.url).absoluteString + "?storefront=CHN"))
        XCTAssertFalse(admits(query))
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
        // chengyin #469 (使用数据) is on master since 12-22: nothing signed-in is TEST-only any more.
        XCTAssertEqual(TestHostOnlyRouteAdmission.signedInRawRoutes, [])
        XCTAssertTrue(TestHostOnlyRouteAdmission.signedInRoutes.isEmpty)
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertFalse(TestHostOnlyRouteAdmission.admitsSignedInRoute(relative: "api/privacy/analytics/set", method: "POST"))
        TestHostOnlyRouteAdmission.testHostActive = false
        for entry in TestHostOnlyRouteAdmission.signedInRawRoutes {
            let path = String(entry.split(separator: " ", maxSplits: 1)[1])
            XCTAssertFalse(TestHostOnlyRouteAdmission.admitsSignedInRoute(relative: String(path.dropFirst()), method: "POST"), entry)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), entry)
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(try request(entry)), entry)
        }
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

    /// Release route review 12-22 b: server #438 (chengyin master d498bc17). The follow list and the five blacklist routes
    /// pass the production wire guard with the method and body the Swift clients send, and only then.
    static let serverPR438Routes = [
        "GET /api/user/follow-list", "GET /api/native/blacklist/list", "GET /api/native/blacklist/current",
        "GET /api/native/blacklist/receipt", "POST /api/native/blacklist/unblock", "POST /api/native/blacklist/settle",
    ]

    func testTheServerPR438RoutesAreAdmittedInReleaseWithTheirMethodOnly() throws {
        let wrongMethod = [
            "GET /api/user/follow-list": "POST", "GET /api/native/blacklist/list": "POST",
            "GET /api/native/blacklist/current": "POST", "GET /api/native/blacklist/receipt": "DELETE",
            "POST /api/native/blacklist/unblock": "GET", "POST /api/native/blacklist/settle": "PUT",
        ]
        for entry in Self.serverPR438Routes {
            let path = String(entry.split(separator: " ", maxSplits: 1)[1])
            XCTAssertTrue(ReleaseReviewedRouteAdmission.signedInRawRoutes.contains(entry), entry)
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), .liveInProduction, entry)
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), entry)
            XCTAssertNil(RePoint10Routes.mapping(for: path), entry)
            XCTAssertFalse(TestHostOnlyRouteAdmission.paths.contains(path), entry)
            XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: path), entry)
            // The signed-in member, the right method: admitted by the reviewed table and the production wire guard.
            let sent = try request(entry)
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(sent, baseURL: base), entry)
            XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(sent), entry)
            // The wrong method.
            let method = try XCTUnwrap(wrongMethod[entry])
            var wrong = sent
            wrong.httpMethod = method
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(wrong, baseURL: base), "\(method) \(entry)")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: String(path.dropFirst()), method: method,
                                                                           body: sent.httpBody), "\(method) \(entry)")
            // A guest: no Authorization header, or an empty one. Neither the signed-in nor the guest admission takes it.
            for token in [nil, ""] as [String?] {
                let guest = try request(entry, token: token)
                XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(guest, baseURL: base), entry)
                XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsGuestCommunityRead(guest, baseURL: base), entry)
            }
        }
        // The blacklist list itself is still offered by the route table (the grant `channelsSocialOwnerGrant` names it).
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/native/blacklist/list"))
    }

    func testTheServerPR438RoutesKeepTheBodyTheClientSends() throws {
        // The reads are GETs without a body.
        for entry in Self.serverPR438Routes where entry.hasPrefix("GET ") {
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request(entry, body: Data("{}".utf8)), baseURL: base), entry)
        }
        for entry in ["POST /api/native/blacklist/unblock", "POST /api/native/blacklist/settle"] {
            let good = try request(entry)
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(good, baseURL: base), entry)
            // Not the command object.
            for body in [#"{}"#, #"{"peer_id":9,"expected_block_id":30}"#,
                         #"{"peer_id":9,"expected_block_id":30,"request_id":"0f8fad5b-d9cb-469f-a165-70867728950e","viewer_id":7}"#,
                         #"{"peer_id":true,"expected_block_id":30,"request_id":"0f8fad5b-d9cb-469f-a165-70867728950e"}"#,
                         #"{"peer_id":9.5,"expected_block_id":30,"request_id":"0f8fad5b-d9cb-469f-a165-70867728950e"}"#,
                         #"{"peer_id":0,"expected_block_id":30,"request_id":"0f8fad5b-d9cb-469f-a165-70867728950e"}"#,
                         #"{"peer_id":9,"expected_block_id":30,"request_id":"not-a-uuid"}"#, #"[]"#] {
                XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request(entry, body: Data(body.utf8)), baseURL: base), body)
            }
            var noReason = good
            noReason.setValue(nil, forHTTPHeaderField: "X-Audit-Log-Reason")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(noReason, baseURL: base), entry)
            var otherReason = good
            otherReason.setValue(entry.hasSuffix("/settle") ? "SELF_CONFIRMED_UNBLOCK" : "SELF_CONFIRMED_SETTLE",
                                 forHTTPHeaderField: "X-Audit-Log-Reason")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(otherReason, baseURL: base), entry)
            var form = good
            form.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(form, baseURL: base), entry)
            var query = good
            query.url = URL(string: (good.url?.absoluteString ?? "") + "?peer_id=9")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(query, baseURL: base), entry)
            var stream = good
            stream.httpBody = nil
            stream.httpBodyStream = InputStream(data: Self.blacklistCommand)
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(stream, baseURL: base), entry)
        }
        // The request the Swift client builds is admitted as it is.
        let command = NativeBlacklistCommand(requestID: UUID(uuidString: "0F8FAD5B-D9CB-469F-A165-70867728950E")!, peerID: 9, expectedBlockID: 30)
        XCTAssertTrue(ReleaseReviewedRouteAdmission.isBlacklistCommand(try command.body()))
        XCTAssertEqual(try command.body(), Self.blacklistCommand)
    }

    /// 使用数据 (chengyin #469, master 7695a38b): admitted in Release with the method, token and body the client sends, and
    /// only then. `state`: no body or `{}`. `set`: exactly `{"enabled": <JSON boolean>}`.
    func testTheUsageDataRoutesAreAdmittedInReleaseWithTheirBodyOnly() throws {
        for path in ["/api/privacy/analytics/state", "/api/privacy/analytics/set"] {
            XCTAssertTrue(ReleaseReviewedRouteAdmission.signedInRawRoutes.contains("POST " + path), path)
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), .liveInProduction, path)
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), path)
        }
        let state = "POST /api/privacy/analytics/state", set = "POST /api/privacy/analytics/set"
        for (entry, body) in [(state, Data("{}".utf8)), (state, Data()), (set, Self.usageDataSet), (set, Data(#"{"enabled":false}"#.utf8))] {
            let sent = try request(entry, body: body)
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(sent, baseURL: base), entry)
            XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(sent), entry)
        }
        // No token, an empty token, or the wrong method.
        for entry in [state, set] {
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request(entry, token: nil), baseURL: base), entry)
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request(entry, token: ""), baseURL: base), entry)
            for method in ["GET", "PUT", "DELETE"] {
                var wrong = try request(entry)
                wrong.httpMethod = method
                XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(wrong, baseURL: base), "\(method) \(entry)")
            }
        }
        // Wrong bodies.
        for body in [#"{"enabled":true,"memberId":7}"#, #"{"enabled":1}"#, #"{"enabled":"true"}"#, #"{"enabled":null}"#,
                     "{}", "[true]", "true", "enabled=true"] {
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request(set, body: Data(body.utf8)), baseURL: base), body)
        }
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/privacy/analytics/set", method: "POST"))
        for body in [#"{"enabled":true}"#, #"{"memberId":7}"#, "[]", "null"] {
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request(state, body: Data(body.utf8)), baseURL: base), body)
        }
        // A form body, a query or a stream is not what the client sends.
        var form = try request(set)
        form.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(form, baseURL: base))
        var query = try request(set)
        query.url = URL(string: base.appendingPathComponent("api/privacy/analytics/set").absoluteString + "?memberId=7")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(query, baseURL: base))
        var stream = try request(set)
        stream.httpBody = nil
        stream.httpBodyStream = InputStream(data: Self.usageDataSet)
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(stream, baseURL: base))
    }

    /// The receipt reads after a club role change: open in Release on the production host for the member's own token, with
    /// POST only. The role list and the two writes stay on the wired route table.
    func testTheClubRoleReceiptsAreAdmittedInRelease() throws {
        let bodies = [
            "/api/club/roles/assign-receipt": #"{"clubId":81,"expiresAtEpochMs":null,"requestId":"r","roleCode":"CLUB_OPERATOR","targetMemberId":704}"#,
            "/api/club/roles/revoke-receipt": #"{"assignmentId":181,"clubId":81,"reasonSHA256":"h","requestId":"r","roleCode":"CLUB_OPERATOR","targetMemberId":704,"version":2}"#,
        ]
        for (path, body) in bodies {
            let sent = try request("POST " + path, body: Data(body.utf8))
            XCTAssertEqual(sent.url?.host, base.host)
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(sent, baseURL: base), path)
            XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(sent), path)
            for role in ["player", "club"] {
                XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsViewer(role: role, request: sent, baseURL: base), path)
            }
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(try request("POST " + path, token: nil)), path)
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(try request("GET " + path)), path)
        }
        for path in ["/api/club/roles/assign", "/api/club/roles/revoke", "/api/club/roles/list"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            XCTAssertFalse(ReleaseReviewedRouteAdmission.signedInRawRoutes.contains("POST " + path), path)
        }
    }

    /// Wrong `.missing` rows corrected: chengyin master serves these.
    /// 12-26 requests (wish 4 of #1429): the official notice click is admitted in Release exactly as
    /// `IMBroadcastClick.request` writes it, signed in; any other body, method, query or content type is refused.
    func testTheNoticeClickIsAdmittedWithItsOneBodyOnly() throws {
        var sent = try XCTUnwrap(IMBroadcastClick.request(baseURL: base, id: 42))
        sent.setValue("synthetic-token", forHTTPHeaderField: "Authorization")
        XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(sent, baseURL: base))
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(sent))
        var guest = sent
        guest.setValue(nil, forHTTPHeaderField: "Authorization")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(guest, baseURL: base))
        var other = sent
        other.httpBody = Data(#"{"channel":"push"}"#.utf8)
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        other.httpBody = Data("{}".utf8)
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        other.httpBody = nil
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
        var form = sent
        form.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(form, baseURL: base))
        var query = sent
        query.url = URL(string: base.appendingPathComponent("api/official/broadcast/42/click").absoluteString + "?channel=inapp")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(query, baseURL: base))
        var read = sent
        read.httpMethod = "GET"
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(read, baseURL: base))
        // Only the click: the stats of a notice and the publisher's broadcast stay out.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/official/broadcast/42/stats", method: "GET"))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/official/broadcast", method: "POST", body: IMBroadcastClick.body))
    }

    /// 12-26 requests (wish 2 of #1429): the review log is one bodiless signed-in GET of a numeric task, without a query.
    func testTheReviewLogIsOneSignedInReadWithoutQueryOrBody() throws {
        let sent = try request("GET /api/audit/{}/detail")
        XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(sent, baseURL: base))
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(sent))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("GET /api/audit/{}/detail", token: nil), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("GET /api/audit/{}/detail", body: Data("{}".utf8)), baseURL: base))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(try request("POST /api/audit/{}/detail"), baseURL: base))
        var query = sent
        query.url = URL(string: base.appendingPathComponent("api/audit/42/detail").absoluteString + "?bizType=1")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(query, baseURL: base))
        var word = sent
        word.url = base.appendingPathComponent("api/audit/abc/detail")
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(word, baseURL: base))
        // Appeals and the other audit routes are not opened by this.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/audit/appeal", method: "POST", body: Data("{}".utf8)))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/audit/42", method: "GET"))
    }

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

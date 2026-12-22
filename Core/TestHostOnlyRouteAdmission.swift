import Foundation

/// Acceptance R2 F-14. Routes the China production backend does not serve yet (true gaps in `RePoint10Routes`) but the
/// TEST backend does: the topic edit-request (publish / cloud-draft) receipts and publish-status. A DEBUG
/// `--e2e-test-host` run names the production base URL and only rewrites it to the TEST host after every route guard has
/// run, so the production route table refused them and the topic review sheet fell back to "发布暂不可用".
///
/// Only the DEBUG E2E composition turns this on (`RegionalLaunchConfiguration.composition`). Release compiles a constant
/// false, so production never admits these paths. No path here moves money.
public enum TestHostOnlyRouteAdmission {
    #if DEBUG
    /// Keep the ordinary production table closed. Only the exact request approved in the
    /// signed-in TEST composition may also cross the inner reviewed transport.
    @TaskLocal static var studioRequest: URLRequest?

    static func admitsStudioRequest(_ request: URLRequest) -> Bool {
        guard testHostActive, let approved = studioRequest, let target = request.url,
              let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL),
              request.httpBodyStream == nil, !request.httpShouldHandleCookies,
              request.url?.absoluteString == approved.url?.absoluteString,
              request.httpMethod == approved.httpMethod, request.httpBody == approved.httpBody,
              request.allHTTPHeaderFields == approved.allHTTPHeaderFields,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              AuthRequestBuilder.isValidToken(token), target.fragment == nil else { return false }
        let urls = request.httpMethod == "GET" ? [
            "api/studio/channel/state", "api/studio/channel/report", "api/studio/vault/read", "api/studio/submissions/status", "api/studio/submissions/copy",
            "api/studio/trial/status", "api/studio/public-review/status", "api/studio/companion/state",
            "api/studio/preview/schema", "api/studio/crew/status", "api/studio/crew/phrases", "api/studio/catalog",
            "api/studio/directory/report", "api/studio/directory/reports",
            "api/studio/directory/my-clips", "api/studio/directory/clip",
            "api/studio/directory/signing", "api/studio/directory/list", "api/studio/directory/status", "api/studio/directory/history",
            "api/studio/publisher/status", "api/studio/publisher/topics", "api/studio/publisher/metrics", "api/studio/retest/plan",
            "api/studio/releases/default", "api/studio/releases/mine", "api/studio/releases/journey", "api/studio/releases/info", "api/studio/sites/status",
            "api/studio/sites/photos", "api/studio/sites/landmarks", "api/studio/submissions/history", "api/studio/submissions/compare"
        ] :
            ["api/studio/public-review/apply", "api/studio/public-review/withdraw", "api/studio/companion/act",
            "api/studio/season/history", "api/studio/season/status", "api/studio/season/claim", "api/studio/season/appeal", "api/studio/season/receipt",
            "api/studio/adaptation/status", "api/studio/adaptation/change",
            "api/studio/adaptation/adopt", "api/studio/adaptation/origin",
            "api/studio/memory/save-card", "api/studio/memory/cards", "api/studio/memory/remove-card",
            "api/studio/memory/share-card", "api/studio/memory/revoke-card",
            "api/studio/memory/read", "api/studio/memory/remember", "api/studio/memory/clear",
            "api/studio/crew/create", "api/studio/crew/join", "api/studio/crew/leave",
            "api/studio/crew/phrases/suggest", "api/studio/crew/phrases/send",
             "api/studio/directory/report", "api/studio/directory/change", "api/studio/directory/launch", "api/studio/publisher/apply", "api/studio/publisher/withdraw",
             "api/studio/preview", "api/studio/channel/start", "api/studio/channel/answer",
             "api/studio/releases/default", "api/studio/releases/launch-default", "api/studio/releases/observation",
             "api/studio/releases/listing", "api/studio/releases/launch", "api/studio/sites/bind", "api/studio/sites/search", "api/studio/retest/save",
             "api/studio/channel/mute", "api/studio/channel/report",
             "api/studio/channel/signal", "api/studio/submissions/submit", "api/studio/submissions/revise", "api/studio/submissions/withdraw",
             "api/studio/vault/open", "api/studio/vault/save", "api/studio/vault/restore", "api/studio/vault/delete"]
        return ["GET", "POST"].contains(request.httpMethod ?? "") && urls.contains {
            target.absoluteString.split(separator: "?", maxSplits: 1).first.map(String.init)
                == base.appendingPathComponent($0).absoluteString
        }
    }
    #endif

    public static let rawPaths: [String] = [
        "/api/topic/edit-requests/read",
        "/api/topic/edit-requests/submit",
        "/api/topic/edit-requests/resume-post-processing",
        "/api/topic/publish-status"
    ]
    public static let paths: Set<String> = Set(rawPaths.map(ChinaReviewedRouteCapability.normalized))

    #if DEBUG || TEST
    /// DEBUG/TEST only. Off by default; a unit test that turns it on must turn it off again.
    nonisolated(unsafe) public static var testHostActive = false
    #else
    public static let testHostActive = false
    #endif

    /// `path` is a `ChinaReviewedRouteCapability.normalized` key.
    public static func admits(_ path: String) -> Bool {
        testHostActive && paths.contains(path)
    }

    /// Owner decision #15 (2026-12-19): community reads (feeds, post detail, comments, capabilities) open on the TEST host
    /// for any viewer, as the MP reads them. GET with no body under `api/v1/community/` only; writes keep the player grant.
    /// `relative` is the path below the API base, without a leading slash.
    public static func admitsCommunityRead(relative: String, method: String?, body: Data?) -> Bool {
        testHostActive && method == "GET" && (body?.isEmpty ?? true) && relative.hasPrefix("api/v1/community/")
            && !relative.contains("..") && !relative.contains("//")
    }

    /// QA-078: the request as the app sends it, e.g. `GET https://www.chengyinhub.com/prod-api/api/v1/community/feeds/LATEST?limit=20`
    /// against the `…/prod-api/` base. Same scheme, host and port as the base; the path below the base path is the relative path.
    public static func admitsCommunityRead(_ request: URLRequest, baseURL: URL) -> Bool {
        guard testHostActive, let url = request.url, url.fragment == nil, url.user == nil, url.password == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              request.httpBodyStream == nil else { return false }
        let base = baseURL.path.hasSuffix("/") ? String(baseURL.path.dropLast()) : baseURL.path
        guard url.path.hasPrefix(base + "/") else { return false }
        let relative = String(url.path.dropFirst(base.count + 1))
        return admitsCommunityRead(relative: relative, method: request.httpMethod, body: request.httpBody)
    }

    /// QA round 13 (12-20): signed-in player routes the mini-program calls and the TEST backend serves (controller checked
    /// in XXsocietyee/chengyin), which the production lease table refused on the TEST host with `notConfigured`. Each entry
    /// is `METHOD /normalized/path` (numeric segments are `{}`). Admitted only on the TEST host, only with the signed-in
    /// viewer's own token; Release compiles `testHostActive` to false, so production never admits these. No path moves money.
    public static let signedInRawRoutes: [String] = [
        // QA-166 post / comment report (ApiCommunityPostController @PostMapping("/reports"); MP square report sheet).
        "POST /api/v1/community/reports",
        // QA-170 帖文处置与申诉 appeal (ApiCommunityPostController @PostMapping("/appeals"); MP post-governance submit).
        // The list read GET /api/v1/community/me/enforcements is already admitted as a TEST-host community read (OD #15).
        "POST /api/v1/community/appeals",
        // QA-171 profile save: nickname / bio / preferences (ApiUmsMemberController @RequestMapping("/api/user") @PostMapping("/update");
        // MP gerenziliao save). Avatar / picture uploads (api/common/uploadOSS) stay on the player write grant's avatar approval.
        "POST /api/user/update",
        // QA-161 merchant workbench reads (切换到商家端 → MerchantHomeView): access, overview cards, upcoming runs, orders
        // (ApiMerchantOperatorController @PostMapping("/access/me"); ApiMerchantController @RequestMapping("/api/merchant")
        // /dashboard /todo-summary /events /upcoming-runs /orders /coupon-summary /marketing-home).
        "POST /api/merchant/access/me",
        "POST /api/merchant/dashboard",
        "POST /api/merchant/todo-summary",
        "POST /api/merchant/events",
        "POST /api/merchant/upcoming-runs",
        "POST /api/merchant/orders",
        "POST /api/merchant/coupon-summary",
        "POST /api/merchant/marketing-home",
        // QA-161 merchant ledger / settlement / verify records, display only (ApiMerchantController /finance/overview
        // /finance/redemptions /finance/redemption-detail /finance/settlement-entries /finance/public-transfer-batches
        // /finance/public-transfer-batch-detail; ApiMerchantDeskController /arrivals/today). No path moves money.
        "POST /api/merchant/finance/overview",
        "POST /api/merchant/finance/redemptions",
        "POST /api/merchant/finance/redemption-detail",
        "POST /api/merchant/finance/settlement-entries",
        "POST /api/merchant/finance/public-transfer-batches",
        "POST /api/merchant/finance/public-transfer-batch-detail",
        "POST /api/merchant/desk/arrivals/today",
        // QA-161 merchant aftercare / customers / reviews / team reads (ApiMerchantAftercareController /list /detail
        // /manual-case-detail; ApiMerchantCrmController /customers/list /customers/{customerMemberId}/detail;
        // ApiMerchantReviewController /manage; ApiMerchantOperatorController /operators/list /operators/roles).
        "POST /api/merchant/aftercare/list",
        "POST /api/merchant/aftercare/detail",
        "POST /api/merchant/aftercare/manual-case-detail",
        "POST /api/merchant/crm/customers/list",
        "POST /api/merchant/crm/customers/{}/detail",
        "POST /api/merchant/reviews/manage",
        "POST /api/merchant/operators/list",
        "POST /api/merchant/operators/roles",
        // QA-161 merchant brand-center reads (ApiMerchantController /info /business-status /coop-profile /npc/profile
        // /npc/voice/status; ApiMerchantNodeController @RequestMapping("/api/merchant/city-node") /list;
        // ApiPredictSettleController @RequestMapping("/api/merchant/predict") /inbox).
        "POST /api/merchant/info",
        "POST /api/merchant/business-status",
        "POST /api/merchant/coop-profile",
        "POST /api/merchant/npc/profile",
        "POST /api/merchant/npc/voice/status",
        "POST /api/merchant/city-node/list",
        "POST /api/merchant/predict/inbox",
        // QA-175 game import: 导入游戏 → 提交审核 / 我的提交 / 已发布目录 (ApiExternalGameController @RequestMapping("/api/external-game"):
        // @PostMapping("/submissions"), @GetMapping("/submissions/mine"), @GetMapping("/submissions/{id}"),
        // @PostMapping("/submissions/{id}/cancel"), @PostMapping("/submissions/{id}/resubmit"), @GetMapping("/catalog"),
        // @GetMapping("/signing-key")). Catalog game ids are not numeric, so catalog/{gameId} detail + package stay refused.
        "POST /api/external-game/submissions",
        "GET /api/external-game/submissions/mine",
        "GET /api/external-game/submissions/{}",
        "POST /api/external-game/submissions/{}/cancel",
        "POST /api/external-game/submissions/{}/resubmit",
        "GET /api/external-game/catalog",
        "GET /api/external-game/signing-key",
        // QA-190 DM send (ApiImController @RequestMapping("/api/im") @PostMapping("/send") and @PostMapping("/send-receipt");
        // MP pages/im/chat sendText → im/send, then send-receipt for the same client_message_id).
        "POST /api/im/send",
        "POST /api/im/send-receipt",
        // QA-191 club 进入频道 (ApiClubController @RequestMapping("/api/club") @PostMapping("/chat"), JSON {"id"}; MP club detail
        // enterChat). Members only; the server creates the group on first entry.
        "POST /api/club/chat",
        // QA-260 finished-walk tile archive (ApiRoamController @RequestMapping("/api/roam") @PostMapping("/session/records"),
        // form sessionId / clientSessionKey / records; MP pages/roam/index _archiveFinishedRecords). Refused before with notConfigured.
        "POST /api/roam/session/records",
        // QA-165 member / activity report (ApiCommunityTrustController @RequestMapping("/api/community-trust")
        // @PostMapping("/reports/submit"); MP report sheet). The taxonomy read stays where it is.
        "POST /api/community-trust/reports/submit",
        // QA-192 设置 › 投诉建议 reads (ApiCoopController @RequestMapping("/api/coop") @PostMapping("/complaint/topics") and
        // @PostMapping("/complaint/mine"); MP subpackageMember/complaint). The report write keeps its WP-06 approval.
        "POST /api/coop/complaint/topics",
        "POST /api/coop/complaint/mine",
    ]
    public static let signedInRoutes: Set<String> = Set(signedInRawRoutes.compactMap { entry in
        let parts = entry.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        return parts[0] + " " + ChinaReviewedRouteCapability.normalized(parts[1])
    })

    /// `relative` is the path below the API base, without a leading slash.
    public static func admitsSignedInRoute(relative: String, method: String?) -> Bool {
        guard testHostActive, let method, !relative.contains(".."), !relative.contains("//") else { return false }
        return signedInRoutes.contains(method.uppercased() + " " + ChinaReviewedRouteCapability.normalized(relative))
    }

    /// The request as the app sends it against the production base (rewritten to TEST later). Needs an Authorization header.
    public static func admitsSignedInRoute(_ request: URLRequest, baseURL: URL) -> Bool {
        guard testHostActive, let url = request.url, url.fragment == nil, url.user == nil, url.password == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              request.value(forHTTPHeaderField: "Authorization")?.isEmpty == false else { return false }
        let base = baseURL.path.hasSuffix("/") ? String(baseURL.path.dropLast()) : baseURL.path
        guard url.path.hasPrefix(base + "/") else { return false }
        return admitsSignedInRoute(relative: String(url.path.dropFirst(base.count + 1)), method: request.httpMethod ?? "GET")
    }

    /// Both TEST routes are lookups. The server creates team channels at team creation/join only.
    public static func admitsTeamChannelRead(_ request: URLRequest, baseURL: URL) -> Bool {
        guard testHostActive, let url = request.url, request.httpBodyStream == nil, !request.httpShouldHandleCookies,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              AuthRequestBuilder.isValidToken(token) else { return false }
        if request.httpMethod == "GET" {
            let prefix = baseURL.appendingPathComponent(InGameChannelService.summaryPath).absoluteString + "?scope=team&team_id="
            guard request.httpBody == nil, url.absoluteString.hasPrefix(prefix) else { return false }
            let id = String(url.absoluteString.dropFirst(prefix.count))
            return Int(id).map { $0 > 0 && String($0) == id } == true
        }
        let prefix = "multipart/form-data; boundary="
        guard request.httpMethod == "POST",
              url.absoluteString == baseURL.appendingPathComponent(InGameChannelService.resolvePath).absoluteString,
              let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(prefix),
              let body = request.httpBody, body.count <= 4096, let text = String(data: body, encoding: .utf8),
              let field = text.range(of: "name=\"team_id\"\r\n\r\n"),
              let line = text[field.upperBound...].range(of: "\r\n"),
              let id = Int(text[field.upperBound..<line.lowerBound]), id > 0,
              let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: InGameChannelScope.team(id: id).fields,
                    token: token, boundary: String(type.dropFirst(prefix.count))) else { return false }
        return canonical.httpBody == body
    }
}

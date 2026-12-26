import Foundation
import CoreFoundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Release route review 12-22. The routes `TestHostOnlyRouteAdmission` opened only on the TEST host although the real
/// server serves them. Each entry was checked against chengyin `origin/master` (`masterCommit`): controller, class-level
/// plus method-level mapping, the same HTTP method, and Spring Security (`SecurityConfig.anyRequest().authenticated()`:
/// every entry needs a signed-in member). `Tests/ContractChecks/server-routes-master.json` holds the exported master
/// routes and `check_release_routes.py` fails when a TEST-only route turns out to be served or a route here is not.
///
/// Unlike the TEST-host admission this one is on in Release. The checks are the same as before: exact METHOD plus
/// normalized path, same scheme, host and port as the API base, no `..` or `//`, and the signed-in member's own
/// Authorization header (the composition compares it with the current viewer's token). No route here moves money
/// (`ReleaseMoneyWriteSwitch.kind(for:)` is nil for all of them, tested), none is forced off, and nothing here opens a
/// path prefix: a community read names its one variable segment from the app's own closed list.
public enum ReleaseReviewedRouteAdmission {
    /// The chengyin master commit these routes were checked against (12-24 re-export: every earlier route still served).
    public static let masterCommit = "2004748003ee04c1ffdbee1fe40d43f83c8e815e"

    /// Paths the production route table admits by path. `GET /api/topic/publish-status`: ApiTopicStateKeyController
    /// `@RequestMapping("/api/topic")` `@GetMapping("/publish-status")`; already `.liveInProduction`.
    public static let rawPaths: [String] = [
        "/api/topic/publish-status"
    ]
    public static let paths: Set<String> = Set(rawPaths.map(ChinaReviewedRouteCapability.normalized))

    /// `path` is a `ChinaReviewedRouteCapability.normalized` key.
    public static func admits(_ path: String) -> Bool {
        paths.contains(path)
    }

    /// `METHOD /normalized/path` (numeric segments are `{}`), as in `TestHostOnlyRouteAdmission.signedInRawRoutes` before.
    /// Controller names are chengyin master classes under `web/controller/api`.
    public static let signedInRawRoutes: [String] = [
        // QA-166 post / comment report; QA-170 appeal (ApiCommunityPostController @RequestMapping("/api/v1/community")
        // @PostMapping("/reports"), @PostMapping("/appeals")). Server runtime flag: sys_config feature.flag.communityPostWrite
        // and feature.flag.communityPostPilotMembers (CommunityPostFeatureGate); off answers a feature-unavailable reply.
        "POST /api/v1/community/reports",
        "POST /api/v1/community/appeals",
        // QA-171 profile save (ApiUmsMemberController @RequestMapping("/api/user") @PostMapping("/update")).
        "POST /api/user/update",
        // QA-161 merchant workbench reads (ApiMerchantOperatorController @RequestMapping("/api/merchant") /access/me;
        // ApiMerchantController @RequestMapping("/api/merchant") /dashboard /todo-summary /events /upcoming-runs /orders
        // /coupon-summary /marketing-home). The server checks the merchant permission of the signed-in member.
        "POST /api/merchant/access/me",
        "POST /api/merchant/dashboard",
        "POST /api/merchant/todo-summary",
        "POST /api/merchant/events",
        "POST /api/merchant/upcoming-runs",
        "POST /api/merchant/orders",
        "POST /api/merchant/coupon-summary",
        "POST /api/merchant/marketing-home",
        // QA-161 ledger / settlement / verify records, display reads only (ApiMerchantController /finance/*;
        // ApiMerchantDeskController @RequestMapping("/api/merchant/desk") /arrivals/today). None of them pays, refunds,
        // withdraws or issues anything.
        "POST /api/merchant/finance/overview",
        "POST /api/merchant/finance/redemptions",
        "POST /api/merchant/finance/redemption-detail",
        "POST /api/merchant/finance/settlement-entries",
        "POST /api/merchant/finance/public-transfer-batches",
        "POST /api/merchant/finance/public-transfer-batch-detail",
        "POST /api/merchant/desk/arrivals/today",
        // QA-161 aftercare / customers / reviews / team reads (ApiMerchantAftercareController @RequestMapping("/api/merchant/aftercare");
        // ApiMerchantCrmController @RequestMapping("/api/merchant/crm"); ApiMerchantReviewController
        // @RequestMapping("/api/merchant/reviews"); ApiMerchantOperatorController /operators/list /operators/roles).
        "POST /api/merchant/aftercare/list",
        "POST /api/merchant/aftercare/detail",
        "POST /api/merchant/aftercare/manual-case-detail",
        "POST /api/merchant/crm/customers/list",
        "POST /api/merchant/crm/customers/{}/detail",
        "POST /api/merchant/reviews/manage",
        "POST /api/merchant/operators/list",
        "POST /api/merchant/operators/roles",
        // QA-161 brand-center reads (ApiMerchantController /info /business-status /coop-profile /npc/profile /npc/voice/status;
        // ApiMerchantNodeController @RequestMapping("/api/merchant/city-node") /list;
        // ApiPredictSettleController @RequestMapping("/api/merchant/predict") /inbox).
        "POST /api/merchant/info",
        "POST /api/merchant/business-status",
        "POST /api/merchant/coop-profile",
        "POST /api/merchant/npc/profile",
        "POST /api/merchant/npc/voice/status",
        "POST /api/merchant/city-node/list",
        "POST /api/merchant/predict/inbox",
        // QA-175 game import (ApiExternalGameController @RequestMapping("/api/external-game")). These exact routes skip
        // `ReviewedProductionFormMutationRoute.admitsExternalGame`, so the server and the import form decide monetization,
        // not that gate. catalog/{gameId} detail and package use the owner grant.
        "POST /api/external-game/submissions",
        "GET /api/external-game/submissions/mine",
        "GET /api/external-game/submissions/{}",
        "POST /api/external-game/submissions/{}/cancel",
        "POST /api/external-game/submissions/{}/resubmit",
        "GET /api/external-game/catalog",
        "GET /api/external-game/signing-key",
        // QA-190 DM send (ApiImController @RequestMapping("/api/im") @PostMapping("/send"), @PostMapping("/send-receipt")).
        "POST /api/im/send",
        "POST /api/im/send-receipt",
        // QA-191 club 进入频道 (ApiClubController @RequestMapping("/api/club") @PostMapping("/chat")).
        "POST /api/club/chat",
        // Club role receipts (ApiClubRoleController @RequestMapping("/api/club") @PostMapping("/roles/assign-receipt"),
        // @PostMapping("/roles/revoke-receipt")). Reads: what became of the member's own assign or revoke request. Without
        // them a role change that was applied stays unconfirmed in Release. The writes themselves are wired already.
        "POST /api/club/roles/assign-receipt",
        "POST /api/club/roles/revoke-receipt",
        // QA-260 finished-walk tile archive (ApiRoamController @RequestMapping("/api/roam") @PostMapping("/session/records")).
        "POST /api/roam/session/records",
        // QA-165 member / activity report (ApiCommunityTrustController @RequestMapping("/api/community-trust")
        // @PostMapping("/reports/submit")).
        "POST /api/community-trust/reports/submit",
        // QA-192 设置 › 投诉建议 reads (ApiCoopController @RequestMapping("/api/coop") /complaint/topics /complaint/mine).
        "POST /api/coop/complaint/topics",
        "POST /api/coop/complaint/mine",
        // Release route review 12-22 b, server #438 (chengyin master d498bc17). 关注 / 粉丝: ApiUmsMemberController
        // @RequestMapping("/api/user") @GetMapping("/follow-list"), query `kind`, `cursor`, `limit` and nothing else; the
        // server answers only the signed-in member's own list (`selectOwnFollowPage`).
        "GET /api/user/follow-list",
        // 黑名单 (ApiAuthorWriteReceiptController @RequestMapping("/api")): three GET reads with query parameters, and the
        // two JSON POST writes that remove only the viewer's own block (adding stays on `api/im/block`). No money.
        "GET /api/native/blacklist/list",
        "GET /api/native/blacklist/current",
        "GET /api/native/blacklist/receipt",
        "POST /api/native/blacklist/unblock",
        "POST /api/native/blacklist/settle",
        // 隐私与定位 › 你的数据 › 使用数据 (chengyin #469, merged into master 2026-12-22 as 7695a38b; ApiPrivacyAnalyticsController
        // @RequestMapping("/api/privacy/analytics") @PostMapping("/state"), @PostMapping("/set")). The server reads and changes
        // only the signed-in member's own row (`getAppUserId`). No money. Bodies: `privacyAnalyticsBodyFits`.
        "POST /api/privacy/analytics/state",
        "POST /api/privacy/analytics/set",
        // 12-26 requests (wish 4 of #1429): the official notice click (ApiOfficialEventController @RequestMapping("/api/official")
        // @PostMapping("/broadcast/{id}/click")). It only counts a click of the signed-in member (`markClicked`); no money.
        // Body: exactly `IMBroadcastClick.body` (`exactJSONBodies`).
        "POST /api/official/broadcast/{}/click",
        // 12-26 requests (wish 1 of #1429): 接受 / 拒绝 a message request (ApiImController @RequestMapping("/api/im")
        // @PostMapping("/dm/request/accept"), @PostMapping("/dm/request/decline"), form `conversation_id`). The server lets
        // only the request's recipient decide (`lockOwnIncoming`), both are idempotent and move no money.
        // Body: `IMDMRequestDecision.request`, exactly (`conversationForms`).
        "POST /api/im/dm/request/accept",
        "POST /api/im/dm/request/decline",
        // 12-26 requests (wish 2 of #1429): the review log of a review result card (ApiAuditController
        // @RequestMapping("/api/audit") @GetMapping("/{taskId}/detail")). The server answers only the task's own submitter
        // (403 otherwise). A GET with no body and no query (`bodylessReads`, `exactReads`), as `IMReviewAuditDetail` sends it.
        "GET /api/audit/{}/detail",
        // Owner rule, coordinator 12-26: who bought a pass in the mini-program may see it in the China app
        // (ApiPlatformPassController @RequestMapping("/api/platform-pass") @GetMapping). The signed-in member's own read:
        // no query, no body. Buying, quoting, paying and `/library` stay refused.
        "GET /api/platform-pass",
    ]

    /// Server #438 reads: a GET with no body, as `ProfileFollowListService` and `NativeBlacklistService` send them.
    static let bodylessReads: Set<String> = Set([
        "GET /api/user/follow-list",
        "GET /api/native/blacklist/list",
        "GET /api/native/blacklist/current",
        "GET /api/native/blacklist/receipt",
        "GET /api/audit/{}/detail",
        "GET /api/platform-pass",
    ].compactMap(ReleaseReviewedRouteAdmission.key))

    /// 12-26 requests: reads that take no query at all.
    static let exactReads: Set<String> = Set([
        "GET /api/audit/{}/detail",
        "GET /api/platform-pass",
    ].compactMap(ReleaseReviewedRouteAdmission.key))

    /// Server #438 writes (`consumes = "application/json"`, `@RequestHeader("X-Audit-Log-Reason")`): the reason each route
    /// requires. The body is the `NativeBlacklistCommand` object, nothing else (`isBlacklistCommand`).
    static let blacklistWriteReasons: [String: String] = Dictionary(uniqueKeysWithValues: [
        ("POST /api/native/blacklist/unblock", "SELF_CONFIRMED_UNBLOCK"),
        ("POST /api/native/blacklist/settle", "SELF_CONFIRMED_SETTLE"),
    ].compactMap { (entry: (String, String)) -> (String, String)? in
        ReleaseReviewedRouteAdmission.key(entry.0).map { ($0, entry.1) }
    })

    /// A JSON object of exactly `peer_id` and `expected_block_id` (positive integers, no bool or fraction) and `request_id`
    /// (a UUID), at most 1 KB: the three fields the server reads, and the only body `NativeBlacklistCommand.body()` writes.
    static func isBlacklistCommand(_ body: Data?) -> Bool {
        guard let body, !body.isEmpty, body.count <= 1024,
              let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any],
              Set(fields.keys) == ["peer_id", "expected_block_id", "request_id"],
              let id = fields["request_id"] as? String, UUID(uuidString: id) != nil,
              let peer = fields["peer_id"] as? NSNumber, let expected = fields["expected_block_id"] as? NSNumber else { return false }
        return [peer, expected].allSatisfy { (number: NSNumber) -> Bool in
            CFGetTypeID(number) != CFBooleanGetTypeID() && number.int64Value > 0 && number.stringValue == String(number.int64Value)
        }
    }

    /// 12-26 requests: routes whose JSON body has one fixed form, byte for byte as the app writes it. JSON content type,
    /// no query, no stream.
    static let exactJSONBodies: [String: Data] = Dictionary(uniqueKeysWithValues: [
        ("POST /api/official/broadcast/{}/click", IMBroadcastClick.body),
    ].compactMap { (entry: (String, Data)) -> (String, Data)? in
        ReleaseReviewedRouteAdmission.key(entry.0).map { ($0, entry.1) }
    })

    /// 12-26 requests: routes sent as the one-field multipart form `conversation_id=<positive id>`, byte for byte as
    /// `IMDMRequestDecision.request` writes it (`AuthRequestBuilder.makeFormRequest`), no query, no stream.
    static let conversationForms: Set<String> = Set([
        "POST /api/im/dm/request/accept",
        "POST /api/im/dm/request/decline",
    ].compactMap(ReleaseReviewedRouteAdmission.key))

    /// The form body with the boundary of its Content-Type: one positive integer `conversation_id`, nothing else.
    static func isConversationForm(_ request: URLRequest) -> Bool {
        let prefix = "multipart/form-data; boundary="
        guard request.httpBodyStream == nil, request.url?.query == nil,
              let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(prefix),
              let body = request.httpBody, !body.isEmpty, body.count <= 512, let url = request.url,
              let text = String(data: body, encoding: .utf8) else { return false }
        let boundary = String(type.dropFirst(prefix.count))
        let marker = "--\(boundary)\r\nContent-Disposition: form-data; name=\"conversation_id\"\r\n\r\n"
        guard text.hasPrefix(marker) else { return false }
        let rest: Substring = text.dropFirst(marker.count)
        guard let end = rest.range(of: "\r\n") else { return false }
        let raw = String(rest[rest.startIndex..<end.lowerBound])
        guard raw.utf8.count <= 18, let id = Int64(raw), id > 0, String(id) == raw,
              let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: ["conversation_id": raw],
                                                                      token: nil, boundary: boundary) else { return false }
        return canonical.httpBody == body
    }

    /// 使用数据, as `PlayerGapService.privacyAnalyticsState` / `privacyAnalyticsSet` send them (JSON, no query).
    static let privacyAnalyticsState = "POST /api/privacy/analytics/state"
    static let privacyAnalyticsSet = "POST /api/privacy/analytics/set"

    /// `state`: no body, or the empty JSON object `{}`. `set`: a JSON object with the one field `enabled`, a JSON boolean
    /// (not a number, not a string), and nothing else. At most 64 bytes. Any other route: nil (not a 使用数据 route).
    static func privacyAnalyticsBodyFits(_ entry: String, _ body: Data?) -> Bool? {
        guard entry == privacyAnalyticsState || entry == privacyAnalyticsSet else { return nil }
        if entry == privacyAnalyticsState, body?.isEmpty ?? true { return true }
        guard let body, !body.isEmpty, body.count <= 64,
              let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else { return false }
        if entry == privacyAnalyticsState { return fields.isEmpty }
        guard fields.count == 1, let enabled = fields["enabled"] as? NSNumber else { return false }
        return CFGetTypeID(enabled) == CFBooleanGetTypeID()
    }

    /// Community reads (ApiCommunityPostController, all `@GetMapping` under `/api/v1/community`). Server runtime flags:
    /// sys_config feature.flag.communityPostRead and feature.flag.communityPostPilotMembers. With a token these need the
    /// signed-in member's own token; a guest (no Authorization) reads only `guestCommunityReadRawRoutes` in Release, and
    /// any other community read only on the TEST host. `{mode}` and `{type}` come from the app's own closed lists.
    public static let communityReadRawRoutes: [String] = [
        "GET /api/v1/community/capabilities",
        "GET /api/v1/community/guidelines/active",
        "GET /api/v1/community/posts/{}",
        "GET /api/v1/community/posts/{}/comments",
        "GET /api/v1/community/posts/{}/revisions",
        "GET /api/v1/community/drafts",
        "GET /api/v1/community/me/posts",
        "GET /api/v1/community/me/bookmarks",
        "GET /api/v1/community/me/enforcements",
        "GET /api/v1/community/notifications",
        "GET /api/v1/community/notification-preferences",
    ] + SquareFeedMode.allCases.map { (mode: SquareFeedMode) -> String in "GET /api/v1/community/feeds/" + mode.rawValue }
      + ["ACTIVITY", "TOPIC", "ROUTE", "CLUB", "POI", "MEMBER"].map { (type: String) -> String in "GET /api/v1/community/reference-options/" + type }

    /// Coordinator decision 2026-12-22 (for the owner, #823): guests read the community in Release too, exactly the five
    /// reads chengyin master marks `@Anonymous` in ApiCommunityPostController (capabilities, guidelines/active,
    /// posts/{id}, posts/{id}/comments, feeds/{mode} with the `SquareFeedMode` modes). No Authorization header, no body,
    /// same scheme, host, port and base path. The other community reads and every write keep the member's own token.
    public static let guestCommunityReadRawRoutes: [String] = [
        "GET /api/v1/community/capabilities",
        "GET /api/v1/community/guidelines/active",
        "GET /api/v1/community/posts/{}",
        "GET /api/v1/community/posts/{}/comments",
    ] + SquareFeedMode.allCases.map { (mode: SquareFeedMode) -> String in "GET /api/v1/community/feeds/" + mode.rawValue }
    static let guestCommunityReads: Set<String> = Set(guestCommunityReadRawRoutes.compactMap(ReleaseReviewedRouteAdmission.key))

    /// A guest community read as the app sends it: GET, no Authorization header at all, no body, below the API base.
    public static func admitsGuestCommunityRead(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, url.fragment == nil, url.user == nil, url.password == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              (request.httpMethod ?? "GET").uppercased() == "GET",
              request.value(forHTTPHeaderField: "Authorization") == nil,
              request.httpBody?.isEmpty ?? true, request.httpBodyStream == nil else { return false }
        let base = baseURL.path.hasSuffix("/") ? String(baseURL.path.dropLast()) : baseURL.path
        guard url.path.hasPrefix(base + "/") else { return false }
        let relative = String(url.path.dropFirst(base.count + 1))
        guard !relative.isEmpty, !relative.contains(".."), !relative.contains("//") else { return false }
        return guestCommunityReads.contains("GET " + ChinaReviewedRouteCapability.normalized(relative))
    }

    public static let signedInRoutes: Set<String> = Set((signedInRawRoutes + communityReadRawRoutes).compactMap(ReleaseReviewedRouteAdmission.key))
    static let communityReads: Set<String> = Set(communityReadRawRoutes.compactMap(ReleaseReviewedRouteAdmission.key))

    static func key(_ entry: String) -> String? {
        let parts = entry.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        return parts[0] + " " + ChinaReviewedRouteCapability.normalized(parts[1])
    }

    /// `relative` is the path below the API base, without a leading slash. A community read is a GET with no body.
    public static func admitsSignedInRoute(relative: String, method: String?, body: Data? = nil) -> Bool {
        guard let method, !relative.isEmpty, !relative.contains(".."), !relative.contains("//") else { return false }
        let entry = method.uppercased() + " " + ChinaReviewedRouteCapability.normalized(relative)
        guard signedInRoutes.contains(entry) else { return false }
        if communityReads.contains(entry) || bodylessReads.contains(entry) { return body?.isEmpty ?? true }
        if blacklistWriteReasons[entry] != nil { return isBlacklistCommand(body) }
        if let fits = privacyAnalyticsBodyFits(entry, body) { return fits }
        if let exact = exactJSONBodies[entry] { return body == exact }
        // A form needs its Content-Type to be read: only the request form below admits it.
        if conversationForms.contains(entry) { return false }
        return true
    }

    /// The viewer role the composition must hold for `request` in Release (it also needs the reviewed production gates,
    /// player writes on, and a complete signed-in viewer): the merchant workbench reads need a merchant viewer, every
    /// other route a player, club or merchant viewer. `api/merchant/access/me` asks "what may I do for this shop?" and
    /// the server answers for every member, so a player or club account that checks tickets for a shop
    /// (`.directVerification`) reaches it too (review of #823).
    public static func admitsViewer(role: String?, request: URLRequest, baseURL: URL) -> Bool {
        guard let role, ["player", "club", "merchant"].contains(role), let url = request.url else { return false }
        let base = baseURL.path.hasSuffix("/") ? String(baseURL.path.dropLast()) : baseURL.path
        guard url.path.hasPrefix(base + "/") else { return false }
        let relative = String(url.path.dropFirst(base.count + 1))
        return !relative.hasPrefix("api/merchant/") || relative == "api/merchant/access/me" || role == "merchant"
    }

    /// The request as the app sends it against the API base. Needs a non-empty Authorization header; the composition
    /// then requires it to be the current viewer's own token.
    public static func admitsSignedInRoute(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, url.fragment == nil, url.user == nil, url.password == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              request.value(forHTTPHeaderField: "Authorization")?.isEmpty == false else { return false }
        let base = baseURL.path.hasSuffix("/") ? String(baseURL.path.dropLast()) : baseURL.path
        guard url.path.hasPrefix(base + "/") else { return false }
        let relative = String(url.path.dropFirst(base.count + 1))
        let entry = (request.httpMethod ?? "GET").uppercased() + " " + ChinaReviewedRouteCapability.normalized(relative)
        if communityReads.contains(entry) || bodylessReads.contains(entry) || blacklistWriteReasons[entry] != nil,
           request.httpBodyStream != nil { return false }
        // Server #438 writes: JSON, the route's own audit reason, no query.
        if let reason = blacklistWriteReasons[entry],
           request.value(forHTTPHeaderField: "Content-Type") != "application/json"
            || request.value(forHTTPHeaderField: "X-Audit-Log-Reason") != reason || url.query != nil { return false }
        // 使用数据: JSON as `PlayerGapService.makeRequest` writes it, no query, no stream; a body needs the JSON content type.
        if privacyAnalyticsBodyFits(entry, nil) != nil,
           request.httpBodyStream != nil || url.query != nil
            || (!(request.httpBody?.isEmpty ?? true) && request.value(forHTTPHeaderField: "Content-Type") != "application/json") { return false }
        // 12-26 requests: a read without a query.
        if exactReads.contains(entry), url.query != nil { return false }
        // 12-26 requests: the one-field `conversation_id` form, exactly.
        if conversationForms.contains(entry) {
            return signedInRoutes.contains(entry) && !relative.contains("..") && !relative.contains("//") && isConversationForm(request)
        }
        // 12-26 requests: a fixed JSON body, JSON content type, no query, no stream.
        if exactJSONBodies[entry] != nil,
           request.httpBodyStream != nil || url.query != nil
            || request.value(forHTTPHeaderField: "Content-Type") != "application/json" { return false }
        return admitsSignedInRoute(relative: relative, method: request.httpMethod ?? "GET", body: request.httpBody)
    }
}

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// P0-8: exact requests emitted by `TeamHTTPService.submit` (`TeamWriteContract` fields, sorted-key JSON): join by invite
/// code, quit, kick, disband and join-mode, the five membership writes MP `pages/team/detail` and `pages/team/join` send.
/// `api/team/create`, invite-code rotation and every other team route are not matched.
enum ReviewedTeamMembershipWriteRoute {
    static let approvalPaths: Set<String> = ["api/team/join", "api/team/quit", "api/team/kick", "api/team/disband", "api/team/join-mode"]

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == "application/json",
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.query == nil,
              let body = request.httpBody, body.count <= 512,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return false }
        guard let path = approvalPaths.first(where: { parts.path == baseURL.appendingPathComponent($0).path }) else { return false }
        return canonicalBody(path: path, object: object) == body
    }

    /// The one body each path may carry, re-encoded the way `TeamHTTPService` encodes it. Nil refuses the request.
    static func canonicalBody(path: String, object: [String: Any]) -> Data? {
        let canonical: [String: Any]
        if path == "api/team/join" {
            guard object.count == 1, let code = object["inviteCode"] as? String, TeamLookup.validInvite(code),
                  code == code.trimmingCharacters(in: .whitespacesAndNewlines), code.count <= 64 else { return nil }
            canonical = ["inviteCode": code]
        } else {
            guard let teamID = positiveInteger(object["teamId"]) else { return nil }
            switch path {
            case "api/team/quit", "api/team/disband":
                guard object.count == 1 else { return nil }
                canonical = ["teamId": teamID]
            case "api/team/kick":
                guard object.count == 2, let memberID = positiveInteger(object["memberId"]) else { return nil }
                canonical = ["teamId": teamID, "memberId": memberID]
            case "api/team/join-mode":
                guard object.count == 2, let mode = positiveInteger(object["joinMode"]),
                      mode == TeamJoinMode.invitation.rawValue || mode == TeamJoinMode.publicApplication.rawValue else { return nil }
                canonical = ["teamId": teamID, "joinMode": mode]
            default:
                return nil
            }
        }
        return try? JSONSerialization.data(withJSONObject: canonical, options: [.sortedKeys])
    }

    /// A JSON integer only: booleans and strings are refused.
    private static func positiveInteger(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number as CFTypeRef) != CFBooleanGetTypeID(),
              let exact = value as? Int, exact > 0, number.doubleValue == Double(exact) else { return nil }
        return exact
    }
}

/// Exact requests emitted by `NearbyTeamHTTPWriteAdapter` for apply, withdraw and handle (`NearbyTeamRequest.action`:
/// sorted-key JSON, `teamId` / `memberId` positive, `approved` a JSON boolean). `kick`, `quit`, `disband` and the
/// other team mutations are not matched.
enum ReviewedNearbyTeamWriteRoute {
    static let approvalPaths: Set<String> = ["api/team/apply", "api/team/withdraw", "api/team/handle"]

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        if acceptsContractHandle(request, baseURL: baseURL, token: token) { return true }
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == "application/json",
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.query == nil,
              let body = request.httpBody, body.count <= 1024,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let teamID = object["teamId"] as? Int, teamID > 0 else { return false }
        func exactPath(_ path: String) -> Bool { parts.path == baseURL.appendingPathComponent(path).path }
        func canonical(_ value: [String: Any]) -> Bool {
            (try? JSONSerialization.data(withJSONObject: value, options: .sortedKeys)) == body
        }
        if exactPath("api/team/apply") {
            if object.count == 1 { return body.count <= 96 && canonical(["teamId": teamID]) }
            guard object.count == 2, let rawMessage = object["message"] as? String else { return false }
            let trimmed = rawMessage.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed == rawMessage, trimmed.count <= NearbyTeamRequest.maxApplyMessageLength else { return false }
            return canonical(["teamId": teamID, "message": trimmed])
        }
        if exactPath("api/team/withdraw") {
            return body.count <= 96 && object.count == 1 && canonical(["teamId": teamID])
        }
        guard exactPath("api/team/handle"), object.count == 3,
              let memberID = object["memberId"] as? Int, memberID > 0,
              let approved = object["approved"] as? Bool else { return false }
        return canonical(["teamId": teamID, "memberId": memberID, "approved": approved])
    }

    /// `AccountPublishMPContract.teamHandleRequest`: `api/team/command` with string ids, `action` `handle`, and a 32-hex `requestId`.
    private static func acceptsContractHandle(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == AccountPublishMPContract.jsonContentType,
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil, url.query == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              url.path == baseURL.appendingPathComponent(AccountPublishMPContract.teamCommandPath).path,
              let body = request.httpBody, body.count <= 1024,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              Set(object.keys) == ["memberId", "approved", "targetId", "action", "requestId"],
              object["action"] as? String == "handle",
              let memberID = object["memberId"] as? String,
              let targetID = object["targetId"] as? String,
              let approved = object["approved"] as? Bool,
              let requestID = object["requestId"] as? String,
              let contract = try? AccountPublishMPContract.teamHandleRequest(
                baseURL: baseURL, memberID: memberID, approved: approved, targetID: targetID, requestID: requestID, token: token),
              contract.httpBody == body else { return false }
        return true
    }
}

/// Anonymous receiver-side read of a shared footprint: exactly `RoamShareToken.request` (GET, one lowercase-hex `token`
/// query item, no Authorization, cookie or body).
enum ReviewedRoamShareSnapshotReadRoute {
    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard request.httpMethod == "GET", request.httpBody == nil, request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization") == nil,
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              request.value(forHTTPHeaderField: "Content-Type") == nil,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil,
              parts.path == baseURL.appendingPathComponent(RoamShareSnapshot.path).path,
              let items = parts.queryItems, items.count == 1, items[0].name == "token",
              let value = items[0].value, RoamShareToken(value) != nil else { return false }
        return true
    }
}

/// QA-216: the guest form of the two preset official-route reads `RoamService.officialRoutes` / `.officialRoute` send
/// (`GET api/preset/route/list`, `GET api/preset/route/info?id=<1-18 digits>`). The backend serves both `permitAll` and the
/// MP official-route pages read them signed out. Only a request with no credential of any kind matches; a signed-in
/// viewer's copy carries its token and stays on `ReviewedOrientOfficialRoute`. The platform topic half of the list is the
/// existing public `api/topic/list` catalogue read.
enum ReviewedOfficialPresetRoutePublicRead {
    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard request.httpMethod == "GET", request.httpBody == nil, request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization") == nil,
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              request.value(forHTTPHeaderField: "Content-Type") == nil,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil else { return false }
        if parts.path == baseURL.appendingPathComponent("api/preset/route/list").path {
            return parts.query == nil
        }
        if parts.path == baseURL.appendingPathComponent("api/preset/route/info").path {
            guard let items = parts.queryItems, items.count == 1, items[0].name == "id", let id = items[0].value else { return false }
            return OfficialRouteReader.isValidID(id)
        }
        return false
    }
}

/// Exact requests emitted by `MerchantMarketingService.home()` (with the fixed 30-day window) and `.insight()`.
/// `api/merchant/access/me` and the query-less `marketing-home` stay on the coupon-management read lease. Settlement,
/// subscription, commerce and prediction-inbox routes are not matched.
enum ReviewedMerchantMarketingReadRoute {
    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBody == nil, request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == nil,
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil else { return false }
        func exactPath(_ path: String) -> Bool { parts.path == baseURL.appendingPathComponent(path).path }
        if exactPath("api/merchant/marketing-home") {
            guard let items = parts.queryItems, items.count == 1, items[0].name == "windowDays",
                  items[0].value == String(MerchantMarketingHome.windowDays) else { return false }
            return true
        }
        return exactPath("api/ai/merchant/insight") && parts.query == nil
    }
}

enum ReviewedProductionFormMutationRoute {
    /// MP im/list and chat `markRead` (`IMExpandedService.markInboxConversationRead`): urlencoded `conversation_id=<id>` only.
    static func acceptsInboxRead(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              let url = request.url, url.query == nil, url.fragment == nil,
              url.absoluteString == baseURL.appendingPathComponent("api/im/read").absoluteString,
              request.value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded;",
              let body = request.httpBody, body.count <= 64,
              let text = String(data: body, encoding: .utf8), text.hasPrefix("conversation_id=") else { return false }
        let raw = String(text.dropFirst("conversation_id=".count))
        guard let id = Int(raw), id > 0 else { return false }
        return String(id) == raw
    }

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        if acceptsInboxRead(request, baseURL: baseURL, token: token) { return true }
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              let url = request.url, url.query == nil, url.fragment == nil,
              let type = request.value(forHTTPHeaderField: "Content-Type"),
              type.hasPrefix("multipart/form-data; boundary="),
              let body = request.httpBody, body.count <= 1024,
              let text = String(data: body, encoding: .utf8) else { return false }
        let boundary = String(type.dropFirst("multipart/form-data; boundary=".count))
        let requiredKeys: Set<String>
        let positiveKey: String
        let requiredTypeField: String?
        switch url.absoluteString {
        case baseURL.appendingPathComponent("api/registration/cancel").absoluteString,
             baseURL.appendingPathComponent("api/registration/cancel-refund").absoluteString:
            requiredKeys = ["id"]; positiveKey = "id"; requiredTypeField = nil
        case baseURL.appendingPathComponent("api/coupon/qr-token").absoluteString,
             baseURL.appendingPathComponent("api/coupon/status").absoluteString:
            requiredKeys = ["couponHistoryId"]; positiveKey = "couponHistoryId"; requiredTypeField = nil
        case baseURL.appendingPathComponent("api/verify/citynode/issue").absoluteString:
            requiredKeys = ["poiId"]; positiveKey = "poiId"; requiredTypeField = nil
        case baseURL.appendingPathComponent("api/topic/like").absoluteString:
            requiredKeys = ["id", "type"]; positiveKey = "id"; requiredTypeField = "0"
        case baseURL.appendingPathComponent("api/im/delete").absoluteString,
             baseURL.appendingPathComponent("api/im/read").absoluteString:
            requiredKeys = ["conversation_id"]; positiveKey = "conversation_id"; requiredTypeField = nil
        case baseURL.appendingPathComponent("api/im/mute").absoluteString:
            requiredKeys = ["conversation_id", "muted"]; positiveKey = "conversation_id"; requiredTypeField = nil
        case baseURL.appendingPathComponent("api/im/report").absoluteString:
            requiredKeys = ["message_id", "reason"]; positiveKey = "message_id"; requiredTypeField = nil
        case baseURL.appendingPathComponent("api/im/block").absoluteString,
             baseURL.appendingPathComponent("api/im/unblock").absoluteString,
             baseURL.appendingPathComponent("api/im/start").absoluteString:
            requiredKeys = ["target_member_id"]; positiveKey = "target_member_id"; requiredTypeField = nil
        // 1128 gap #10 (M-17c; MP subpackageMember profile onFollow → POST /api/user/follow/action, BE
        // ApiUmsMemberController.java:910): the profile 关注 / 取消关注 final state, `follow` "1" or "0" only.
        case baseURL.appendingPathComponent("api/user/follow/action").absoluteString:
            requiredKeys = ["follow_member_id", "follow"]; positiveKey = "follow_member_id"; requiredTypeField = nil
        // 1128 gap #10: the member action re-reads the target profile before and after the write (SocialMemberActionAccess).
        case baseURL.appendingPathComponent("api/user/public-info").absoluteString:
            requiredKeys = ["member_id"]; positiveKey = "member_id"; requiredTypeField = nil
        default:
            return acceptsMyProjectMutation(request, baseURL: baseURL, token: token)
        }
        var fields: [String: String] = [:]
        for key in requiredKeys {
            let marker = "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n"
            guard let range = text.range(of: marker),
                  let end = text[range.upperBound...].range(of: "\r\n") else { return false }
            fields[key] = String(text[range.upperBound..<end.lowerBound])
        }
        guard let rawID = fields[positiveKey], let id = Int(rawID), id > 0, String(id) == rawID else { return false }
        if requiredKeys.contains("follow"), fields["follow"] != "0", fields["follow"] != "1" { return false }
        if let requiredTypeField, fields["type"] != requiredTypeField { return false }
        guard let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: token, boundary: boundary) else { return false }
        return canonical.httpBody == body
    }
}

/// Handover 23 non-money paths. Merchant intent and marketing order/pay are not in this set.
enum ReviewedPlayGapRoute {
    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, url.fragment == nil, url.user == nil, url.password == nil else { return false }
        let base = baseURL.path
        let path = url.path
        guard path == base || path.hasPrefix(base.hasSuffix("/") ? base : base + "/") else { return false }
        let relative = path.dropFirst(base.count)
        let key = ChinaReviewedRouteCapability.normalized(String(relative))
        return ChinaReviewedRouteCapability.playGapOwnerGrant.contains(key)
    }
}

/// Team lobby (`/api/orient/team/lobby`) and opening-lobby seat reads (`/api/play/player-journey/seats`,
/// `/api/play/seat-invitations*`) aligned with `integration/backend-app-r2`: signed-in `Authorization: <token>`
/// GET requests with positive integer query/path identifiers.
enum ReviewedTeamLobbyAndSeatsReadRoute {
    static func acceptsRead(url: URL, parts: URLComponents, baseURL: URL) -> Bool {
        guard url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port else { return false }
        func exact(_ path: String) -> Bool { parts.path == baseURL.appendingPathComponent(path).path }
        func positive(_ raw: String?) -> Bool {
            guard let raw, !raw.isEmpty, raw.utf8.count <= 18,
                  raw.utf8.allSatisfy({ (48...57).contains($0) }),
                  let value = Int(raw), value > 0, String(value) == raw else { return false }
            return true
        }
        let items = parts.queryItems ?? []
        if exact("api/orient/team/lobby") {
            guard items.count == 2 else { return false }
            var values: [String: String] = [:]
            for item in items {
                guard let value = item.value, values[item.name] == nil else { return false }
                values[item.name] = value
            }
            return values.count == 2 && positive(values["ownerType"]) && positive(values["ownerId"])
        }
        if exact("api/play/player-journey/seats") || exact("api/play/seat-invitations") {
            return items.count == 1 && items[0].name == "registrationId" && positive(items[0].value)
        }
        let invitationPrefix = baseURL.appendingPathComponent("api/play/seat-invitations").path + "/"
        if items.isEmpty, parts.query == nil, parts.path.hasPrefix(invitationPrefix) {
            let suffix = String(parts.path.dropFirst(invitationPrefix.count))
            guard !suffix.isEmpty, suffix.utf8.count <= 64,
                  suffix != "invite", suffix != "claim",
                  suffix.utf8.allSatisfy({
                      (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 95 || $0 == 45
                  }) else { return false }
            return true
        }
        return false
    }
}



/// 官方活动 · 我的 tab and the publisher check (`PlayerContentOfficialReader.myEvents` / `.canPublish`, the mini-program's
/// `pages/activity/list/index.js`): `GET api/official/my-events` and `GET api/official/can-publish`, no query, no body,
/// no Content-Type, the signed-in member's own token. chengyin master `ApiOfficialEventController` `@GetMapping("/my-events")`
/// (`myEvents(uid())`) and `@GetMapping("/can-publish")` (whitelist check): both only read the caller's own facts.
/// Every other official path, method or shape is not matched here.
enum ReviewedOfficialPlayerReadRoute {
    static let paths: [String] = ["api/official/my-events", "api/official/can-publish"]

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "GET", request.httpBody == nil, request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == nil,
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.query == nil else { return false }
        return paths.contains { parts.path == baseURL.appendingPathComponent($0).path }
    }
}

/// 官方活动 · 去探索 · 完成任务 of an old (V1) event (`L11CheckoutLive.completeOfficialEvent`, the mini-program's
/// official-detail `doComplete`): `POST api/official/events/{id}/complete`, a positive id, no query, no body, the signed-in
/// member's own token. chengyin master `ApiOfficialEventController` `@PostMapping("/events/{id}/complete")` →
/// `OfficialEventServiceImpl.completeTask`, which writes no progress or reward and answers with its sentence. Not money.
enum ReviewedOfficialLegacyCompleteRoute {
    static func path(eventID: Int) -> String { "api/official/events/\(eventID)/complete" }

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBody == nil, request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == nil,
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.query == nil else { return false }
        let prefix = baseURL.appendingPathComponent("api/official/events").path + "/"
        let suffix = "/complete"
        guard parts.path.hasPrefix(prefix), parts.path.hasSuffix(suffix) else { return false }
        let id = String(parts.path.dropFirst(prefix.count).dropLast(suffix.count))
        guard (1...18).contains(id.count), id.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(id), value > 0, String(value) == id else { return false }
        return parts.path == baseURL.appendingPathComponent(path(eventID: value)).path
    }
}

/// 票夹 · companion seats (`WalletSeatInvitationSource`, the mini-program's `signup/index.js` `getSeatTickets`):
/// `POST api/play/seat-invitations/claim-phone` with the JSON body `{}`, the signed-in member's own token and nothing else.
/// chengyin master `ApiRegistrationSeatInvitationController` `@PostMapping("/claim-phone")` `claimByVerifiedPhone(requireMember())`:
/// it claims only the seats sent to the member's own verified phone, is idempotent and moves no money. The companion read
/// `GET …/mine` is already admitted by `ReviewedTeamLobbyAndSeatsReadRoute`. Every other seat write is not matched here.
enum ReviewedSeatClaimPhoneRoute {
    static let path = "api/play/seat-invitations/claim-phone"

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "POST", request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == "application/json",
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.query == nil,
              parts.path == baseURL.appendingPathComponent(path).path else { return false }
        return request.httpBody == Data("{}".utf8)
    }
}

import Foundation

/// Checked avatar upload. The ordinary profile transport is not an implicit avatar capability.
@MainActor final class ReviewedProfileAvatarDispatch: ProfileAvatarDispatching {
    var isConfigured: Bool { true }
    private let sendRequest: (URLRequest) async throws -> (Data, Int)
    init(sendRequest: @escaping (URLRequest) async throws -> (Data, Int)) { self.sendRequest = sendRequest }
    func send(_ request: URLRequest, authorization: ProfileAvatarDispatchAuthorization) async throws -> (Data, Int) {
        try authorization.forward(request) {}
        return try await sendRequest(request)
    }
}

/// Exact-route allowlist for the orient board, official organizer, preset official routes, host-cancel and team-report
/// requests that the Core `*HTTPAccess` types build. Anything that differs in method, path, query, headers or body
/// shape is refused. Reads need a signed-in viewer; every POST additionally needs `productionGatesEnabled` (China).
enum ReviewedOrientOfficialRoute {
    enum Kind: Equatable { case read, write }

    static func kind(_ request: URLRequest, baseURL: URL, token: String?) -> Kind? {
        guard let token, AuthRequestBuilder.isValidToken(token), request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              let url = request.url, url.fragment == nil,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil else { return nil }
        if request.httpMethod == "GET" {
            guard request.httpBody == nil, request.value(forHTTPHeaderField: "Content-Type") == nil else { return nil }
            return acceptsRead(url: url, parts: parts, baseURL: baseURL) ? .read : nil
        }
        if request.httpMethod == "POST" {
            if acceptsHostCancel(request, url: url, baseURL: baseURL, token: token) { return .write }
            guard url.query == nil, request.value(forHTTPHeaderField: "Content-Type") == "application/json",
                  let body = request.httpBody, body.count <= 4096,
                  let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  (try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys)) == body else { return nil }
            return acceptsWrite(url: url, object: object, baseURL: baseURL) ? .write : nil
        }
        return nil
    }

    private static func positive(_ raw: String?) -> Bool {
        guard let raw, let value = Int(raw), value > 0 else { return false }
        return String(value) == raw
    }
    private static func positiveInt(_ any: Any?) -> Int? {
        guard let n = any as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.intValue > 0,
              n.doubleValue == Double(n.intValue) else { return nil }
        return n.intValue
    }

    private static func acceptsRead(url: URL, parts: URLComponents, baseURL: URL) -> Bool {
        func exact(_ path: String) -> Bool { parts.path == baseURL.appendingPathComponent(path).path && sameOrigin(url, baseURL) }
        let items = parts.queryItems ?? []
        if exact("api/orient/team/detail") {
            return items.count == 1 && items[0].name == "teamId" && positive(items[0].value)
        }
        if exact("api/orient/team/ranking") {
            return items.count == 2 && items[0].name == "ownerType" && positive(items[0].value)
                && items[1].name == "ownerId" && positive(items[1].value)
        }
        if ReviewedTeamLobbyAndSeatsReadRoute.acceptsRead(url: url, parts: parts, baseURL: baseURL) { return true }
        if exact("api/preset/route/list") || exact("api/official/my-published") { return items.isEmpty && parts.query == nil }
        if exact("api/preset/route/info") {
            return items.count == 1 && items[0].name == "id" && OfficialRouteReader.isValidID(items[0].value ?? "")
        }
        let prefix = baseURL.appendingPathComponent("api/official/v2/events").path + "/"
        if parts.path.hasPrefix(prefix), parts.path.hasSuffix("/publish-check"), parts.query == nil, sameOrigin(url, baseURL) {
            let id = String(parts.path.dropFirst(prefix.count).dropLast("/publish-check".count))
            return positive(id)
        }
        // 官方活动邀约 (MP pages/activity/official-inbox/index.js:62): the signed-in member's own party inbox, also the
        // read-back of its accept / decline / withdraw (`OfficialActionProductionApproval.readPaths`). Exact path, no query.
        if exact("api/official/v2/party-inbox") { return parts.query == nil }
        // 我发布的 · 全部触达数据 (MP official-mine/index.js:162): the publisher's own notice stats, one positive id, no query.
        let stats = baseURL.appendingPathComponent("api/official/broadcast").path + "/"
        if parts.path.hasPrefix(stats), parts.path.hasSuffix("/stats"), parts.query == nil, sameOrigin(url, baseURL) {
            return positive(String(parts.path.dropFirst(stats.count).dropLast("/stats".count)))
        }
        return false
    }


    /// The host's cancel preview and cancel as `ActivityHostCancelHTTPAccess` builds them (QA-495): form fields, rebuilt byte
    /// for byte, so an extra, missing or repeated field is refused.
    private static func acceptsHostCancel(_ request: URLRequest, url: URL, baseURL: URL, token: String) -> Bool {
        func exact(_ path: String) -> Bool { url.absoluteString == baseURL.appendingPathComponent(path).absoluteString }
        let cancels = exact("api/activity/cancel")
        let prefix = "multipart/form-data; boundary="
        guard sameOrigin(url, baseURL), cancels || exact("api/activity/cancel_preview"),
              let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(prefix),
              let body = request.httpBody, body.count <= 4096, let text = String(data: body, encoding: .utf8) else { return false }
        let boundary = String(type.dropFirst(prefix.count))
        var fields: [String: String] = [:]
        for key in ["id", "reason", "scope"] {
            let marker = "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n"
            guard let start = text.range(of: marker) else { continue }
            guard let end = text[start.upperBound...].range(of: "\r\n") else { return false }
            fields[key] = String(text[start.upperBound..<end.lowerBound])
        }
        guard positive(fields["id"]) else { return false }
        // The same switches as 我的项目 · 取消活动 (`acceptsMyProjectMutation`).
        if let scope = fields["scope"] {
            guard scope == ActivityHostCancelScope.merchant.rawValue, ReviewedAreaSwitch.merchantWrites(apiHost: url.host) else { return false }
        }
        if cancels {
            guard ReviewedAreaSwitch.hostCancelRefund(apiHost: url.host), let reason = fields["reason"],
                  !reason.isEmpty, reason == ActivityHostCancelRules.trimmedReason(reason),
                  reason.count <= ActivityHostCancelRules.reasonLimit else { return false }
        } else if fields["reason"] != nil {
            return false
        }
        let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: token, boundary: boundary)
        return canonical?.httpBody == body
    }

    private static func acceptsWrite(url: URL, object: [String: Any], baseURL: URL) -> Bool {
        guard sameOrigin(url, baseURL) else { return false }
        func exact(_ path: String) -> Bool { url.absoluteString == baseURL.appendingPathComponent(path).absoluteString }
        let keys = Set(object.keys)
        // topic-detail 开局前准备 · 开始游玩 (`PlayerContentGapService.checkOrientSafety`): asks whether a start is allowed now.
        if exact(PlayerContentMPContract.safetyCheckPath) { return keys == ["topicId"] && positiveInt(object["topicId"]) != nil }
        if exact("api/team/report") {
            guard keys == ["teamId", "reason"], positiveInt(object["teamId"]) != nil, let reason = object["reason"] as? String else { return false }
            return !reason.isEmpty && reason == TeamReportRules.trimmedReason(reason) && reason.count <= TeamReportRules.reasonLimit
        }
        func hex32(_ any: Any?) -> Bool {
            guard let text = any as? String, text.count == 32 else { return false }
            return text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
        }
        if exact("api/official/command/query") { return keys == ["requestId"] && hex32(object["requestId"]) }
        if exact("api/official/command") || exact("api/official/command/cancel") {
            guard keys.isSuperset(of: ["targetId", "action", "requestId"]), keys.count <= 24, hex32(object["requestId"]),
                  positive(object["targetId"] as? String),
                  let action = object["action"] as? String, OfficialOrganizerAction(rawValue: action) != nil || OfficialAttendanceAction(rawValue: action) != nil else { return false }
            return object.values.allSatisfy { $0 is String }
        }
        return false
    }
}

/// The review requests of a theme, an event and a place, exactly as their clients build them; `api/comment/delete`, posts
/// (owner type 3), replies and any other field are not matched.
/// - list: `TopicReviewListClient.fields` (owner type 1) and `RoamPlaceCommentClient.list` (owner type 4), multipart;
/// - review: `ContextualReviewDraft.fields` (owner types 1 and 2), multipart, always with its request id;
/// - place: `PlayerContentMPContract.commentAdd` (owner type 4), url-encoded.
enum ReviewedCommentRoute: Equatable {
    case list
    case review(ContextualReviewTarget)
    case place(Int)

    /// What the session's review approval is asked for; a place review rides on the same signed-in player approval.
    var approvedTarget: ContextualReviewTarget {
        if case .review(let target) = self { return target }
        return .topic(1)
    }

    static func kind(_ request: URLRequest, baseURL: URL, token: String?) -> ReviewedCommentRoute? {
        guard request.httpMethod == "POST", request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Authorization") == token,
              let url = request.url, ReviewedOrientOfficialRoute.sameOrigin(url, baseURL),
              let type = request.value(forHTTPHeaderField: "Content-Type"),
              let body = request.httpBody, body.count <= 32_768 else { return nil }
        func exact(_ path: String) -> Bool { url.absoluteString == baseURL.appendingPathComponent(path).absoluteString }
        if exact(TopicReviewListClient.path) {
            guard let fields = multipart(body, type: type, url: url, token: token) else { return nil }
            return acceptsList(fields) ? .list : nil
        }
        guard exact(PlayerContentMPContract.commentAddPath), let token, AuthRequestBuilder.isValidToken(token) else { return nil }
        if let fields = multipart(body, type: type, url: url, token: token) { return review(fields) }
        return place(body, type: type, baseURL: baseURL)
    }

    private static func positive(_ raw: String?) -> Int? {
        guard let raw, let value = Int(raw), value > 0, String(value) == raw else { return nil }
        return value
    }

    /// The fields of a `makeFormRequest` body; nil unless building them again gives the same bytes.
    private static func multipart(_ body: Data, type: String, url: URL, token: String?) -> [String: String]? {
        let prefix = "multipart/form-data; boundary="
        guard type.hasPrefix(prefix) else { return nil }
        let boundary = String(type.dropFirst(prefix.count))
        var fields: [String: String] = [:]
        for key in ["owner_type", "owner_id", "pageNum", "pageSize", "rating", "contents", "reply_id", "img_arr", "request_id"] {
            let marker = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n".utf8)
            guard let start = body.range(of: marker) else { continue }
            guard let end = body.range(of: Data("\r\n--\(boundary)".utf8), in: start.upperBound..<body.endIndex),
                  let value = String(data: body[start.upperBound..<end.lowerBound], encoding: .utf8) else { return nil }
            fields[key] = value
        }
        let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: token, boundary: boundary)
        return canonical?.httpBody == body ? fields : nil
    }

    private static func acceptsList(_ fields: [String: String]) -> Bool {
        guard Set(fields.keys) == ["owner_type", "owner_id", "pageNum", "pageSize"], positive(fields["owner_id"]) != nil,
              positive(fields["pageNum"]) != nil else { return false }
        switch fields["owner_type"] {
        // The theme page reads 20 at a time, the whole list 50.
        case "1": return fields["pageSize"] == "20" || fields["pageSize"] == String(TopicReviewListClient.pageSize)
        case String(RoamPlaceCommentClient.ownerType): return fields["pageNum"] == "1" && fields["pageSize"] == "10"
        default: return false
        }
    }

    private static func review(_ fields: [String: String]) -> ReviewedCommentRoute? {
        guard let id = positive(fields["owner_id"]), let rating = positive(fields["rating"]), let contents = fields["contents"],
              let requestID = fields["request_id"], let pictures = fields["img_arr"] else { return nil }
        let target: ContextualReviewTarget
        switch fields["owner_type"] {
        case "1": target = .topic(id)
        case "2": target = .activity(id)
        default: return nil
        }
        var draft = ContextualReviewDraft(rating: rating, contents: contents, requestID: requestID)
        draft.imageURLs = pictures.isEmpty ? [] : pictures.components(separatedBy: ";")
        return (try? draft.fields(target: target)) == fields ? .review(target) : nil
    }

    private static func place(_ body: Data, type: String, baseURL: URL) -> ReviewedCommentRoute? {
        var fields: [String: String] = [:]
        guard let text = String(data: body, encoding: .utf8) else { return nil }
        for pair in text.components(separatedBy: "&") {
            let parts = pair.components(separatedBy: "=")
            guard parts.count == 2, fields[parts[0]] == nil, let value = parts[1].removingPercentEncoding else { return nil }
            fields[parts[0]] = value
        }
        guard fields["owner_type"] == String(RoamPlaceCommentClient.ownerType), let id = positive(fields["owner_id"]),
              let stars = positive(fields["rating"]), stars <= 5, let contents = fields["contents"], !contents.isEmpty,
              contents == contents.trimmingCharacters(in: .whitespacesAndNewlines), contents.utf16.count <= 200,
              let canonical = try? PlayerContentMPContract.commentAdd(baseURL: baseURL, ownerType: RoamPlaceCommentClient.ownerType,
                  ownerID: id, rating: stars, contents: contents, replyID: 0, images: ""),
              canonical.httpBody == body, canonical.value(forHTTPHeaderField: "Content-Type") == type else { return nil }
        return .place(id)
    }
}

/// Exact requests emitted by `NearbyTeamHTTPReadTransport` for the three read-only nearby-team descriptors. Neighbours
/// (`apply`, `withdraw`, `handle`, extra query or body keys, other origins) are not matched.
enum ReviewedNearbyTeamReadRoute {
    static let approvalPaths: Set<String> = ["api/team/nearby", "api/team/applications", "api/team/my-applications"]

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token), request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Accept") == "application/json",
              request.value(forHTTPHeaderField: "Content-Type") == "application/json",
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil else { return false }
        func exactPath(_ path: String) -> Bool { parts.path == baseURL.appendingPathComponent(path).path }
        switch request.httpMethod {
        case "GET":
            guard request.httpBody == nil, exactPath("api/team/nearby"),
                  let items = parts.queryItems, items.count == 3,
                  items[0].name == "lat", items[1].name == "lng", items[2].name == "radius",
                  let lat = items[0].value.flatMap(Double.init), let lng = items[1].value.flatMap(Double.init),
                  let radius = items[2].value.flatMap(Int.init), String(lat) == items[0].value,
                  String(lng) == items[1].value, String(radius) == items[2].value else { return false }
            return NearbyQueryContext(latitude: lat, longitude: lng, radius: radius).valid
        case "POST":
            guard parts.query == nil else { return false }
            if exactPath("api/team/my-applications") { return request.httpBody == nil }
            guard exactPath("api/team/applications"), let body = request.httpBody, body.count <= 64,
                  let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any], object.count == 1,
                  let id = object["teamId"] as? Int, id > 0,
                  (try? JSONSerialization.data(withJSONObject: ["teamId": id], options: .sortedKeys)) == body else { return false }
            return true
        default:
            return false
        }
    }
}

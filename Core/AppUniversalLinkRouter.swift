import Foundation

/// Where an incoming link goes. `deepLink` feeds the existing chein:// replay (`pendingDeepLink` → `replayDeepLink`);
/// `entry` feeds `receiveNativeIntent` (HomeLanding push). Parsing grants nothing: every destination keeps its own
/// sign-in, capability and confirmation gating (a club join still asks on the club page, a ticket still needs the owner).
public enum AppLinkDestination: Equatable {
    case deepLink(CheinDeepLink)
    case entry(NativeEntryIntent)
}

/// P1-1 (audit 11-28): the app-side half of "no share link or deep link can reach the app".
///
/// Accepted shapes (host = a verified origin, by default `https://www.chengyinhub.com`, the owner's Universal Link
/// domain from the 9-14 plan):
/// - `https://<host>/app/` → home
/// - `https://<host>/app/activity/<id>`, `/app/topic/<id>`, `/app/club/<id>`, `/app/template/<id>`, `/app/post/<id>`
/// - `https://<host>/app/club/<id>/join`, `/app/ticket/<id>`, `/app/roam/go`, `/app/referral/<t>`, `/app/gift/<t>`,
///   `/app/seat/<t>`, `/app/landing?k=…` → the same `CheinDeepLink` the chein:// scheme parses
/// - `https://<host>/app/mp/<mini-program page>?…` and `https://<host>/app/pages/…?…` → the mini-program page router
/// - `https://<host>/<any reviewed path>` (today's shares, `/pages/topic/index/index?id=N`) → `NativeEntryLinkPolicy`
/// - `https://<host>/app/wx<AppID>/…` is the WeChat SDK callback and is never routed here (nil, the SDK drivers own it).
/// The chein:// scheme accepts the same short content forms (`chein://activity/12`, `chein://topic/7`).
public struct AppUniversalLinkRouter {
    public static let defaultDomain = "www.chengyinhub.com"
    public static let pathPrefix = "/app"
    public let origins: Set<String>
    private let policy: NativeEntryLinkPolicy

    public init(verifiedHTTPSOrigins: Set<String>) {
        origins = Set(verifiedHTTPSOrigins.map { $0.lowercased() })
        policy = NativeEntryLinkPolicy(verifiedHTTPSOrigins: origins)
    }

    /// `https://<domain>` when `domain` is a plain lowercase host name, else nil (an empty or malformed build setting).
    public static func origin(domain raw: String?) -> String? {
        let domain = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !domain.isEmpty, domain.utf8.count <= 253, domain.contains("."), !domain.hasPrefix("."), !domain.hasSuffix("."),
              !domain.contains(".."),
              domain.utf8.allSatisfy({ (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 46 }) else { return nil }
        return "https://" + domain
    }

    public func route(_ url: URL) -> AppLinkDestination? {
        let link = Self.withoutShareTracking(url)
        guard link.absoluteString.utf8.count <= 8192,
              let c = URLComponents(url: link, resolvingAgainstBaseURL: false), c.scheme?.lowercased() == "https",
              let host = c.host?.lowercased(), !host.isEmpty, c.user == nil, c.password == nil, c.port == nil, c.fragment == nil,
              origins.contains("https://" + host) else { return nil }
        let path = c.percentEncodedPath
        guard path == Self.pathPrefix || path.hasPrefix(Self.pathPrefix + "/") else {
            return policy.parse(link).map(AppLinkDestination.entry)
        }
        let rest = String(path.dropFirst(Self.pathPrefix.count))
        return Self.destination(path: rest, percentEncodedQuery: c.percentEncodedQuery, items: c.queryItems ?? [])
    }

    /// mp-nav r3 (25): MP `app.js onPageNotFound` → `utils/app-update.js handlePageNotFound` relaunches a page that no
    /// longer exists: the retired `pages/topic/catalog/detail?id=N` share card opens topic N (F14c `retiredPageTarget`),
    /// anything else opens home. iOS hands the app only Universal Links on paths the AASA claims (`/app/*` …), so a
    /// link that `route` rejects would otherwise open the app and leave the player where they were. Foreign hosts stay
    /// nil, and so does the WeChat SDK callback (`/app/wx…`): the SDK drivers own it, and a stale one does nothing.
    public func fallback(_ url: URL) -> AppLinkDestination? {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false), c.scheme?.lowercased() == "https",
              let host = c.host?.lowercased(), !host.isEmpty, origins.contains("https://" + host) else { return nil }
        let path: String = c.percentEncodedPath
        if path.hasPrefix(Self.pathPrefix + "/wx") { return nil }
        if let id = Self.retiredCatalogTopicID(path: path, items: c.queryItems ?? []),
           let topic = NativeContentTarget(kind: .topic, id: id) {
            return .entry(.content(topic))
        }
        guard let home = MiniProgramPageLink(path: "pages/index/index", query: [:]) else { return nil }
        return .entry(.miniProgramPage(home))
    }

    /// The retired F14c collection detail, as today's share path and both `/app` forms.
    static let retiredCatalogDetailPaths: Set<String> = [
        "/pages/topic/catalog/detail", "/app/pages/topic/catalog/detail", "/app/mp/pages/topic/catalog/detail",
    ]

    /// MP `retiredPageTarget`: `id` must be 1–19 digits (`/^\d{1,19}$/`); anything else falls back to home.
    static func retiredCatalogTopicID(path: String, items: [URLQueryItem]) -> Int? {
        guard retiredCatalogDetailPaths.contains(path),
              let raw = items.first(where: { $0.name == "id" })?.value,
              !raw.isEmpty, raw.utf8.count <= 19, raw.utf8.allSatisfy({ (48...57).contains($0) }),
              let id = Int(raw), id > 0 else { return nil }
        return id
    }

    /// mp-nav r3 (22): a shared link that went through WeChat comes back with `from=singlemessage|groupmessage|timeline`
    /// and `isappinstalled=0`; campaign links carry `utm_*`. Every page rule rejects an unknown key, so such a link
    /// opened nothing. Only these share-tracking items are dropped; `from=fabu|citynode` (publish/temp) stays.
    public static func withoutShareTracking(_ url: URL) -> URL {
        guard var c = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = c.percentEncodedQueryItems, !items.isEmpty else { return url }
        let kept: [URLQueryItem] = items.filter { !isShareTracking($0) }
        guard kept.count != items.count else { return url }
        c.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return c.url ?? url
    }

    static func isShareTracking(_ item: URLQueryItem) -> Bool {
        let name = item.name.lowercased()
        if name == "isappinstalled" || name.hasPrefix("utm_") { return true }
        let value = (item.value ?? "").lowercased()
        return name == "from" && (value == "singlemessage" || value == "groupmessage" || value == "timeline")
    }

    /// The chein:// fallback for the short content forms `CheinDeepLink` does not own.
    public static func cheinContent(_ url: URL) -> AppLinkDestination? {
        guard url.absoluteString.utf8.count <= 512,
              let c = URLComponents(url: url, resolvingAgainstBaseURL: false), c.scheme?.lowercased() == CheinDeepLink.scheme,
              c.user == nil, c.password == nil, c.port == nil, c.fragment == nil, c.query == nil,
              let host = c.host?.lowercased(), !host.isEmpty else { return nil }
        let tail: [String] = c.percentEncodedPath.split(separator: "/", omittingEmptySubsequences: false).dropFirst().map { String($0) }
        return content(segments: [host] + tail)
    }

    /// `rest` is the path after `/app` (empty or starting with "/").
    static func destination(path rest: String, percentEncodedQuery: String?, items: [URLQueryItem]) -> AppLinkDestination? {
        if rest.isEmpty || rest == "/" {
            guard percentEncodedQuery == nil, let home = MiniProgramPageLink(path: "pages/index/index", query: [:]) else { return nil }
            return .entry(.miniProgramPage(home))
        }
        guard rest.hasPrefix("/"), !rest.contains("//"), !rest.lowercased().contains("%2e") else { return nil }
        let segments: [String] = rest.split(separator: "/", omittingEmptySubsequences: false).dropFirst().map { String($0) }
        guard let first = segments.first, !first.isEmpty, !segments.contains(where: { $0 == "." || $0 == ".." }) else { return nil }
        // WeChat SDK callback (`/app/wx<AppID>/oauth`, `/pay`): the SDK drivers handle it before routing.
        if first.hasPrefix("wx"), segments.count >= 2 { return nil }
        if first == "mp" {
            let page = "/" + segments.dropFirst().joined(separator: "/")
            return MiniProgramPageLink(path: page, items: items).map { AppLinkDestination.entry(.miniProgramPage($0)) }
        }
        if first == "pages" || first.hasPrefix("subpackage") || first == "team" || first == "badge" {
            return NativeNavigationContract.parse(path: rest, items: items).map(AppLinkDestination.entry)
        }
        if percentEncodedQuery == nil, let content = content(segments: segments) { return content }
        // `/app/club/12/join` → `chein://club/12/join`: the first segment becomes the chein host.
        let query: String = percentEncodedQuery.map { "?" + $0 } ?? ""
        let text: String = CheinDeepLink.scheme + "://" + String(rest.dropFirst()) + query
        guard let url = URL(string: text), let link = CheinDeepLink(url: url) else { return nil }
        return .deepLink(link)
    }

    /// `<kind>/<id>` for the public content kinds that have a detail page.
    static func content(segments: [String]) -> AppLinkDestination? {
        guard segments.count == 2 else { return nil }
        let kinds: [String: NativeContentTarget.Kind] = [
            "activity": .activity, "topic": .topic, "club": .club, "template": .template, "post": .post,
        ]
        guard let kind = kinds[segments[0].lowercased()], segments[1].utf8.count <= 18,
              segments[1].utf8.allSatisfy({ (48...57).contains($0) }),
              let id = Int(segments[1]), String(id) == segments[1],
              let target = NativeContentTarget(kind: kind, id: id) else { return nil }
        return .entry(.content(target))
    }
}

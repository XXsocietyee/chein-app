import Foundation

/// The store region a share link is built for. Each region has its own web host (owner-approved approach:
/// a global host for Universal Links, a mainland ICP host for WeChat fallbacks).
public enum CheinShareRegion: String, CaseIterable, Sendable {
    case cn, us

    var infoKey: String { self == .cn ? "QuestifyShareBaseURLCN" : "QuestifyShareBaseURLUS" }
}

/// One short public share link. The path carries only a random token, a public content id or a team code:
/// never a member id, phone number, name or position, and never a query.
public enum CheinShareTarget: Equatable, Hashable, Sendable {
    /// `/e/{token}`: a club event invite. The token is the server's 128-bit base64url share token.
    case event(token: String)
    /// `/t/{id}`: a game / topic.
    case topic(id: Int)
    /// `/r/{id}`: a run recap.
    case recap(id: Int)
    /// `/s/{id}`: a passport stamp.
    case stamp(id: Int)
    /// `/j/{code}`: a team invite code.
    case team(code: String)

    /// Analytics `link_type` and the path letter's long name.
    public var kind: String {
        switch self {
        case .event: "event"
        case .topic: "topic"
        case .recap: "recap"
        case .stamp: "stamp"
        case .team: "team"
        }
    }

    public var path: String {
        switch self {
        case .event(let token): "/e/" + token
        case .topic(let id): "/t/\(id)"
        case .recap(let id): "/r/\(id)"
        case .stamp(let id): "/s/\(id)"
        case .team(let code): "/j/" + code
        }
    }

    /// The `/api/config/features` keys that must all be `true` before this kind is built or opened.
    /// `shareLinks` is the lane switch; the kind's own feature flag is the backend that serves its page.
    public var requiredFlags: Set<String> {
        switch self {
        case .event: [CheinShareFlag.shareLinks, "clubRsvp"]
        case .topic, .team: [CheinShareFlag.shareLinks]
        case .recap: [CheinShareFlag.shareLinks, "recapStories"]
        case .stamp: [CheinShareFlag.shareLinks, "passportSets"]
        }
    }

    /// A share-link path (`/t/12`), exactly two segments, no trailing slash, no encoded characters.
    public static func parse(path: String) -> CheinShareTarget? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].isEmpty else { return nil }
        let value = String(parts[2])
        switch parts[1] {
        case "e": return validToken(value) ? .event(token: value) : nil
        case "t": return canonicalID(value).map { .topic(id: $0) }
        case "r": return canonicalID(value).map { .recap(id: $0) }
        case "s": return canonicalID(value).map { .stamp(id: $0) }
        case "j": return validCode(value) ? .team(code: value) : nil
        default: return nil
        }
    }

    /// base64url, 16–64 characters (the server issues 22).
    static func validToken(_ value: String) -> Bool {
        (16...64).contains(value.utf8.count) && value.utf8.allSatisfy { isAlnum($0) || $0 == 45 || $0 == 95 }
    }

    /// Letters and digits, 4–32 characters.
    static func validCode(_ value: String) -> Bool {
        (4...32).contains(value.utf8.count) && value.utf8.allSatisfy(isAlnum)
    }

    static func canonicalID(_ value: String) -> Int? {
        guard let id = Int(value), id > 0, String(id) == value else { return nil }
        return id
    }

    private static func isAlnum(_ c: UInt8) -> Bool { (48...57).contains(c) || (65...90).contains(c) || (97...122).contains(c) }
}

public enum CheinShareFlag {
    public static let shareLinks = "shareLinks"
    /// Every key a target can require; the host reads these from `/api/config/features`.
    public static let all: Set<String> = [shareLinks, "clubRsvp", "recapStories", "passportSets"]
}

/// Builds and recognises short share links. Hosts come from `QUESTIFY_SHARE_BASE_URL_CN` / `_US` (both empty by
/// default, so no link is built and every copy-link action stays hidden). Flags come from the host app.
public struct CheinShareLinkBuilder: Equatable, Sendable {
    public let hosts: [CheinShareRegion: URL]
    public let region: CheinShareRegion
    public let flags: Set<String>

    public init(hosts: [CheinShareRegion: URL], region: CheinShareRegion, flags: Set<String>) {
        self.hosts = hosts.filter { CheinShareLink.parse($0.value.absoluteString) != nil && $0.value.path.isEmpty }
        self.region = region
        self.flags = flags
    }

    /// Info.plist hosts with the region and server flags the host app last published.
    public static var current: CheinShareLinkBuilder {
        var hosts: [CheinShareRegion: URL] = [:]
        for region in CheinShareRegion.allCases {
            let raw = Bundle.main.infoDictionary?[region.infoKey] as? String
            if let url = CheinShareLink.parse(raw.map { $0.hasSuffix("/") ? String($0.dropLast()) : $0 }) { hosts[region] = url }
        }
        return CheinShareLinkBuilder(hosts: hosts, region: runtime.region, flags: runtime.flags)
    }

    /// Set by the host app on the main actor: the store region and the `/api/config/features` flags that are on.
    public static var runtime = (region: CheinShareRegion.cn, flags: Set<String>())

    public func isEnabled(_ target: CheinShareTarget) -> Bool { target.requiredFlags.isSubset(of: flags) }

    /// The link for `target` on this region's host; nil while the host is unset or a required flag is off.
    public func url(_ target: CheinShareTarget) -> URL? {
        guard isEnabled(target), let host = hosts[region] else { return nil }
        return URL(string: host.absoluteString + target.path)
    }

    /// A link on any configured host (a CN link opened by a US phone still opens). Nil for any other URL, any
    /// query or fragment, and any kind whose flags are off.
    public func target(of url: URL) -> CheinShareTarget? {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil, url.port == nil,
              url.query == nil, url.fragment == nil, let host = url.host?.lowercased(),
              hosts.values.contains(where: { $0.host?.lowercased() == host }),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.percentEncodedPath == components.path,
              let target = CheinShareTarget.parse(path: components.path), isEnabled(target) else { return nil }
        return target
    }
}

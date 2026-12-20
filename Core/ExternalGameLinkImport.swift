import Foundation

/// Owner decisions #16 and #50: import an external game by link or by package.
/// Kinds, sources and the default host allow-list follow chengyin draft PR 446
/// (`docs/contracts/owner-1219-games-ar-invites-roster.md`).
public enum ExternalGameKind: String, Codable, CaseIterable, Equatable, Sendable {
    case html5Link = "HTML5_LINK"
    case webglLink = "WEBGL_LINK"
    case htmlPackage = "HTML_PACKAGE"
    case storyGame = "STORY_GAME"
    case arScene = "AR_SCENE"

    public var acceptsLink: Bool {
        switch self {
        case .html5Link, .webglLink, .storyGame, .arScene: return true
        case .htmlPackage: return false
        }
    }

    public var acceptsPackage: Bool {
        switch self {
        case .htmlPackage, .storyGame: return true
        case .html5Link, .webglLink, .arScene: return false
        }
    }

    public var runtime: String {
        switch self {
        case .html5Link, .webglLink: return "WEBVIEW"
        case .htmlPackage, .storyGame: return "WEBVIEW_OFFLINE"
        case .arScene: return "AR"
        }
    }
}

public enum ExternalGameLinkIssue: String, Equatable, Sendable {
    case empty
    case scheme
    case host
    case hostNotAllowed
    case userInfo
    case port
    case path
    case tooLong
}

public enum ExternalGameLinkPolicy {
    public static let maximumLength = 2048

    /// Default allow-list from the backend contract. The live list is `GET /api/external-game/kinds`.
    public static let defaultAllowedHosts: [String] = [
        "itch.io", "*.itch.io", "*.itch.zone", "*.github.io", "*.gitee.io",
        "*.netlify.app", "*.vercel.app", "*.pages.dev", "*.glitch.me",
        "*.playcanvas.com", "playcanv.as", "*.newgrounds.com", "*.gamejolt.net",
        "html5.gamedistribution.com", "*.chengyinhub.com"
    ]

    public static func check(_ raw: String, allowedHosts: [String] = defaultAllowedHosts) -> ExternalGameLinkIssue? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        guard trimmed.count <= maximumLength else { return .tooLong }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else { return .scheme }
        guard scheme == "https" else { return .scheme }
        guard url.user == nil, url.password == nil else { return .userInfo }
        if let port = url.port, port != 443 { return .port }
        guard let host = url.host?.lowercased(), !host.isEmpty else { return .host }
        if host == "localhost" || host.hasSuffix(".localhost") || host == "127.0.0.1" { return .host }
        if isIPLiteral(host) { return .host }
        let path = url.path
        if path.split(separator: "/").contains("..") || trimmed.contains("/../") || trimmed.contains("/..") && trimmed.hasSuffix("/..") {
            return .path
        }
        guard hostAllowed(host, allowedHosts: allowedHosts) else { return .hostNotAllowed }
        return nil
    }

    public static func hostAllowed(_ host: String, allowedHosts: [String]) -> Bool {
        let needle = host.lowercased()
        for entry in allowedHosts {
            let rule = entry.lowercased()
            if rule.hasPrefix("*.") {
                let suffix = String(rule.dropFirst(1)) // ".itch.io"
                if needle.hasSuffix(suffix), needle != String(suffix.dropFirst()) { return true }
            } else if needle == rule {
                return true
            }
        }
        return false
    }

    /// Link games stay on the host that was submitted. `navigation: SAME_HOST_ONLY`.
    public static func allowsNavigation(to url: URL, submittedHost: String) -> Bool {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil else { return false }
        if let port = url.port, port != 443 { return false }
        guard let host = url.host?.lowercased() else { return false }
        return host == submittedHost.lowercased()
    }

    private static func isIPLiteral(_ host: String) -> Bool {
        if host.contains(":") { return true }
        let parts = host.split(separator: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { part in
            guard let value = Int(part), (0...255).contains(value) else { return false }
            return String(value) == part || part == "0"
        }
    }
}

public struct ExternalGameLinkDraft: Equatable, Sendable {
    public var url: String
    public var gameKind: ExternalGameKind
    public var name: String
    public var summary: String
    public var contentRating: String
    public var arModelID: String?

    public init(url: String, gameKind: ExternalGameKind, name: String = "", summary: String = "",
                contentRating: String = "4+", arModelID: String? = nil) {
        self.url = url
        self.gameKind = gameKind
        self.name = name
        self.summary = summary
        self.contentRating = contentRating
        self.arModelID = arModelID
    }
}

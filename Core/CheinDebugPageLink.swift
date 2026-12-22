import Foundation

#if DEBUG
/// QA-290 / QA-270 (R16): DEBUG-only entries that open any native page id (play-hub, theme-picker, play-session,
/// play-kit, …) for testers, without a reachable in-app path. Release builds compile none of this.
///
/// - Launch argument: `--open-page <pageId>[?state=<state>&<key>=<value>…]`
/// - Deep link: `chein://page/<pageId>[?state=<state>&<key>=<value>…]`
/// - Fixture tickets: `chein://ticket/<fixtureId>` (string ids such as `k1`) while the fixture world is on.
///
/// The result is only a page id and params for the native frame (`CheinOpenRequest`); it grants nothing, and every
/// destination keeps its own sign-in and data gating (under `--fixture-world` the gameplay pages skip their live-app
/// redirects and 票夹 shows the fixture tickets to a guest). Documented in `handoff/QA-DEBUG-ENTRIES.md`.
public struct CheinDebugPageLink: Equatable, Sendable {
    public let page: String
    /// Query items as given; `state` (when present) is the page state the frame applies before opening.
    public let params: [String: String]

    public var state: String? { params["state"] }

    public init(page: String, params: [String: String] = [:]) {
        self.page = page
        self.params = params
    }

    public static let launchArgument = "--open-page"

    /// `pageId[?query]`, the value of `--open-page` (and the path + query of `chein://page/…`).
    public init?(spec raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 512 else { return nil }
        let parts = text.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard let page = Self.pageID(parts[0]) else { return nil }
        var params: [String: String] = [:]
        if parts.count == 2, !parts[1].isEmpty {
            guard let items = URLComponents(string: "https://x/?" + parts[1])?.queryItems else { return nil }
            for item in items {
                guard Self.isToken(item.name), params[item.name] == nil else { return nil }
                let value = item.value ?? ""
                guard value.utf8.count <= 128, !value.contains(where: { $0.isNewline }) else { return nil }
                params[item.name] = value
            }
        }
        self.init(page: page, params: params)
    }

    /// `chein://page/<pageId>[?query]` (also `chengyin://`). Nil for every other URL.
    public init?(url: URL) {
        let url = CheinDeepLink.canonicalURL(url)
        guard url.scheme?.lowercased() == CheinDeepLink.scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.host?.lowercased() == "page",
              components.user == nil, components.password == nil, components.port == nil, components.fragment == nil else { return nil }
        let path = components.path
        guard path.hasPrefix("/") else { return nil }
        let page = String(path.dropFirst())
        guard !page.contains("/") else { return nil }
        let query = components.percentEncodedQuery.map { "?" + $0 } ?? ""
        self.init(spec: page + query)
    }

    /// `chein://ticket/<id>` with a fixture (string) id such as `k1` → 票夹 › ticket-detail. Numeric ids are left to
    /// `CheinDeepLink` (the real registration link); this only answers ids that start with a letter.
    public init?(fixtureTicketURL url: URL) {
        let url = CheinDeepLink.canonicalURL(url)
        guard url.scheme?.lowercased() == CheinDeepLink.scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.host?.lowercased() == "ticket", components.query == nil, components.fragment == nil else { return nil }
        let rest = components.path.split(separator: "/").map(String.init)
        guard rest.count == 1, let first = rest[0].unicodeScalars.first, CharacterSet.letters.contains(first),
              Self.isToken(rest[0]) else { return nil }
        self.init(page: "ticket-detail", params: ["id": rest[0]])
    }

    /// The value after `--open-page` in `arguments`, parsed; nil when absent or malformed.
    public static func fromLaunchArguments(_ arguments: [String]) -> CheinDebugPageLink? {
        guard let index = arguments.firstIndex(of: launchArgument), arguments.indices.contains(index + 1) else { return nil }
        return CheinDebugPageLink(spec: arguments[index + 1])
    }

    /// Page ids are lower-case kebab (`play-hub`, `p3-badge-wall`), at most 64 characters.
    static func pageID(_ raw: String) -> String? {
        let id = raw.lowercased()
        guard !id.isEmpty, id.count <= 64, id.first != "-", id.last != "-",
              id.unicodeScalars.allSatisfy({ ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "-" }) else { return nil }
        return id
    }

    static func isToken(_ raw: String) -> Bool {
        !raw.isEmpty && raw.count <= 32 && raw.unicodeScalars.allSatisfy {
            ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "-" || $0 == "_"
        }
    }
}
#endif

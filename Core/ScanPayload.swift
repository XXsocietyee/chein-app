import Foundation

/// A one-shot delivery gate for an untrusted, unmodified scanner payload.
///
/// Validation belongs to the receiving feature. In particular, accepting text here
/// does not authorize opening a URL, redeeming a code, or writing to a service.
struct ScanPayloadGate {
    private(set) var isFinished = false

    mutating func take(_ payload: String?) -> String? {
        guard !isFinished, let payload, !payload.isEmpty else { return nil }
        isFinished = true
        return payload
    }

    mutating func cancel() {
        isFinished = true
    }
}

/// FP-C7. One classification point for scanned text. It only decides which typed destination a payload
/// names; it never opens, redeems, verifies or writes anything. Ticket, coupon and door-verification codes
/// stay with their owning features, so text that is not a verified link or a known source path is
/// `.unrecognized` and is never guessed into a destination.
public enum ScanRoute: Equatable {
    case entry(NativeEntryIntent)
    case unrecognized
}
public struct ScanRouter {
    private let links: NativeEntryLinkPolicy
    /// The default policy has no verified origins, so a scanned https link routes nowhere until the host supplies them.
    public init(links: NativeEntryLinkPolicy = NativeEntryLinkPolicy()) { self.links = links }
    public func route(_ payload: String?) -> ScanRoute {
        guard let payload, !payload.isEmpty, payload.utf8.count <= 8192,
              !payload.unicodeScalars.contains(where: { $0.value < 32 || $0.value == 127 }) else { return .unrecognized }
        // Surrounding whitespace is a scanner artifact for routing only; the raw payload is untouched elsewhere.
        let text = payload.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("https://") {
            guard let url = URL(string: text) else { return .unrecognized }
            // scan-1226: a tapped Universal Link also takes the `/app/…` forms (`/app/activity/12`, `/app/mp/…`) and
            // falls back like MP onPageNotFound. A scan takes the same forms, on the same verified origin only.
            guard let intent = links.parse(url) ?? appLinkIntent(url) else { return .unrecognized }
            return .entry(PlayerLaunch.gate(intent)) // Lane G
        }
        let found: NativeEntryIntent?
        if let scheme = URL(string: text)?.scheme, CheinDeepLink.isPlayerScheme(scheme) {
            found = Self.player(text)
        } else {
            // Mini-program share codes carry a source path, with or without the leading slash.
            let path = text.hasPrefix("/") ? text : (text.hasPrefix("pages/") || text.hasPrefix("subpackage") ? "/" + text : nil)
            found = path.flatMap { NativeNavigationContract.parseInternal($0) }
        }
        guard let intent = found else { return .unrecognized }
        return .entry(PlayerLaunch.gate(intent)) // Lane G
    }

    private func appLinkIntent(_ url: URL) -> NativeEntryIntent? {
        guard let router = appLinkRouter(for: url),
              let destination = router.route(url) ?? router.fallback(url) else { return nil }
        return Self.intent(destination)
    }

    /// The `/app/…` router for the scanned host, only when `links` already trusts that host (its own content form
    /// parses there). The policy keeps its origins to itself, so the host is asked, not read.
    private func appLinkRouter(for url: URL) -> AppUniversalLinkRouter? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased(), !host.isEmpty,
              let probe = URL(string: "https://" + host + NativeContentTarget.Kind.activity.sourcePath + "?id=1"),
              links.parse(probe) != nil else { return nil }
        return AppUniversalLinkRouter(verifiedHTTPSOrigins: ["https://" + host])
    }

    /// scan-1226: a scanned `chein://` / `chengyin://` code takes the forms and the gates a tapped one takes
    /// (`DeepLinkSafetyIntake` → `receiveCheinURL` → `receiveMiniProgramPageURL`): a closed link (payment, password,
    /// sign-in) and a malformed one say so on the unsupported page, and nothing of the closed page opens.
    static func player(_ text: String) -> NativeEntryIntent? {
        guard let raw = URL(string: text) else { return nil }
        let url = CheinDeepLink.canonicalURL(raw)
        let closed = DeepLinkAndUniversalLinkSafetyAudit.isPaymentOrPasswordRoute(url)
            && !DeepLinkAndUniversalLinkSafetyAudit.isDisplayOnlyWithdrawalLink(url)
        if closed { return .routeError(.unsupported) }
        if url.host?.lowercased() == "mp" {
            if let query = homeQuery(url) {
                if let scene = NativeNavigationContract.homeScene(query) { return scene }
                if let door = NativeNavigationContract.homeReferral(query) { return .door(door) }
            }
            guard let link = MiniProgramPageLink(cheinURL: url) else { return .routeError(.unsupported) }
            return .miniProgramPage(link)
        }
        if let link = CheinDeepLink(url: url) {
            // `chein://ticket/<id>` and `chein://roam/go` have no scanned destination (the scan opens entry pages
            // only); they are not codes the app makes, so they stay unrecognized rather than guessed.
            return intent(.deepLink(link))
        }
        guard let content = AppUniversalLinkRouter.cheinContent(url) else { return .routeError(.unsupported) }
        return intent(content)
    }

    /// The scan's entry for a link destination: the same page the tapped link opens (`NativeSessionLinkPage`):
    /// a club join opens the club page (it still asks there), a referral, gift or seat link its journey landing.
    static func intent(_ destination: AppLinkDestination) -> NativeEntryIntent? {
        switch destination {
        case .entry(let intent):
            return intent
        case .deepLink(let link):
            if let intake = link.journeyIntake { return .miniProgramPage(MiniProgramPageLink(journey: intake)) }
            if case .clubJoin(let id) = link, let club = NativeContentTarget(kind: .club, id: id) { return .content(club) }
            return nil
        }
    }

    /// The query of `chein://mp/pages/index/index?…` with unique keys (as `AppSession.homeQuery`).
    private static func homeQuery(_ url: URL) -> [String: String]? {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false), c.path == "/pages/index/index" else { return nil }
        let items: [URLQueryItem] = c.queryItems ?? []
        guard Set(items.map(\.name)).count == items.count else { return nil }
        var query: [String: String] = [:]
        for item in items { query[item.name] = item.value ?? "" }
        return query
    }
}

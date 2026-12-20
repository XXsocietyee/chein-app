import SwiftUI
import UserNotifications

// P-A deep-link router. Universal links, chein:// links and notification taps that name a mini-program page with a
// native screen land on `MPParityRoute`. Kept out of AppSession.swift and AppCompositionRoot.swift (size ratchet).

extension MPParityRoute {
    /// The parsed link is already reviewed in Core; the route keeps the page's own query reading.
    init?(link: MiniProgramPageLink) {
        self.init(miniProgramPath: link.page, query: link.query)
    }

    /// Owner decision 2026-12-19 #8 (QA-217): video bounty is hidden in v1, so a link to it opens 无法打开此页面.
    var hiddenInV1: Bool {
        if case .videoBounty = self { return true }
        return false
    }
}

extension HomeLanding {
    /// Page links with a native player screen land on 首页; errors, invitations, door and merchant links keep the entry sheet.
    init?(intent: NativeEntryIntent) {
        switch intent {
        case .miniProgramPage(let link):
            if let tab = Self.tabRoots[link.page] { self.init(target: .tab(tab)); return }
            // Merchant pages (out of the player app) keep the entry sheet and its discard confirmation.
            guard !link.page.contains("merchant"), let route = MPParityRoute(link: link) else { return nil }
            self.init(target: .page(route))
        case .content(let content):
            if content.kind == .topic {
                self.init(target: .topic(content.id))
                return
            }
            guard let route = MPParityRoute(miniProgramPath: content.inboundPage, query: content.inboundQuery) else { return nil }
            self.init(target: .page(route))
        case .door(let door):
            // mp-nav r3: an invite card without a door scene opens 首页 (MP home onLoad); the inviter was queued on receive.
            guard door.scene == nil, door.inviter != nil else { return nil }
            self.init(target: .tab(.home))
        default:
            return nil
        }
    }

    /// MP `app.json` tabBar pages: a link to one switches tabs, as MP `switchTab` does.
    static let tabRoots: [String: RootTab] = [
        "pages/index/index": .home,
        "pages/roam/index": .roam,
        "pages/template/index": .publish,
        "pages/talent/list/index": .club,
        "pages/member/index/index": .mine
    ]
}

/// Presented by `NativeEntryLandingView` for links that do not land on 首页 (see `HomeLanding`). The root sheet sits outside the player root environment, so the parity
/// bindings are installed here again; every screen keeps its own sign-in, capability and money gating.
@MainActor struct MPParityPageEntry: View {
    let link: MiniProgramPageLink
    @ObservedObject var session: AppSession
    let goHome: () -> Void

    var body: some View {
        Group {
            if let route = MPParityRoute(link: link), !route.hiddenInV1 {
                MPParityDestination(route: route)
                    .environmentObject(session)
                    .modifier(MPParityPassEnvironment(session: session))
            } else {
                NativeRouteErrorView(failure: .unsupported, goHome: { session.dismissNativeEntry(); goHome() })
            }
        }
        .id(session.sessionRevision)
        .accessibilityIdentifier("mp.deepLink.page")
    }
}

extension AppSession {
    /// `chein://mp/<page>?<query>`. True when the URL was a chein mp link and was handled (valid or not).
    func receiveMiniProgramPageURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == CheinDeepLink.scheme, url.host?.lowercased() == "mp" else { return false }
        if let scene = Self.homeScene(url) { receiveNativeIntent(scene); return true }
        if let door = Self.homeReferral(url) { receiveNativeIntent(.door(door)); return true }
        if let link = MiniProgramPageLink(cheinURL: url) { receiveNativeIntent(.miniProgramPage(link)) }
        else { receiveNativeIntent(.routeError(.unsupported)) }
        return true
    }

    /// `chein://mp/pages/index/index?inviter=` / `?id=` / `?scene=`: the MP invite card form (see `NativeNavigationContract.homeReferral`).
    static func homeReferral(_ url: URL) -> DoorIntent? {
        guard let query = homeQuery(url) else { return nil }
        return NativeNavigationContract.homeReferral(query)
    }

    /// `chein://mp/pages/index/index?scene=tp.<id>` etc.: the MP home QR scenes (see `NativeNavigationContract.homeScene`).
    static func homeScene(_ url: URL) -> NativeEntryIntent? {
        guard let query = homeQuery(url) else { return nil }
        return NativeNavigationContract.homeScene(query)
    }

    private static func homeQuery(_ url: URL) -> [String: String]? {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false), c.path == "/pages/index/index" else { return nil }
        let items: [URLQueryItem] = c.queryItems ?? []
        guard Set(items.map(\.name)).count == items.count else { return nil }
        var query: [String: String] = [:]
        for item in items { query[item.name] = item.value ?? "" }
        return query
    }

    /// Universal links (P1-1). The WeChat SDK callbacks (`/app/wx<AppID>/oauth`, `/pay`) are claimed first, and only while
    /// an attempt is pending. Any other link on the verified origin (`appLinkRouter`, `QUESTIFY_APP_LINK_DOMAIN`) routes like
    /// a chein link. mp-nav r3 (25): a link it cannot route follows the MP `onPageNotFound` (retired collection detail →
    /// its topic, anything else → home) instead of opening the app on nothing; no error sheet is raised.
    func receiveUniversalLink(_ activity: NSUserActivity) {
        if receiveWeChatUserActivity(activity) { return }
        guard let url = activity.webpageURL else { return }
        if let destination = appLinkRouter.route(url) ?? appLinkRouter.fallback(url) { receiveAppLink(destination) }
    }

    /// A referral, gift or seat landing opens the journey landing page. Opening it claims, pays or starts nothing.
    func openJourneyLanding(_ intake: JourneyLinkIntake) {
        receiveNativeIntent(.miniProgramPage(MiniProgramPageLink(journey: intake)))
    }
}

/// Notification taps. Only a source page path in the payload routes (`PushTapRouter` rejects schemes and hosts).
/// Foreground presentation (native r2 M4): with `nativeR2.island` on, a notification that arrives while the app is open
/// shows as an island (invitation / message / status by its page path) instead of the system banner; tapping it routes
/// exactly like a banner tap. Flag off: the system banner (design P1 G-027; it used to be dropped).
@MainActor final class MPNotificationTapRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = MPNotificationTapRouter()
    /// The mini-program subscribe-message field that carries the page path.
    nonisolated static let routeKeys = ["page"]
    /// mp-nav r3: actions that do not bring the app forward (City 稍后, a custom dismiss) never move the player.
    /// Before, 稍后 queued the `page` route, so the next launch jumped to 漫游 without the player asking.
    nonisolated static let nonOpeningActions: Set<String> = [CityNotifications.laterAction, UNNotificationDismissActionIdentifier]
    /// Posted on the main actor when an IM / channel notification arrives in the foreground (G-021).
    nonisolated static let foregroundMessageArrived = Notification.Name("chein.im.foregroundMessageArrived")
    private weak var session: AppSession?
    private var pending: NativeEntryIntent?

    /// Called from `QuestifyApp.init` so a tap that launches the app is delivered here (Apple requires the delegate
    /// before launch finishes). The intent waits until the root installs the session.
    func attach() {
        let center = UNUserNotificationCenter.current()
        if center.delegate !== self { center.delegate = self }
    }

    func install(_ session: AppSession) {
        attach()
        self.session = session
        if let pending { self.pending = nil; session.receiveNativeIntent(pending) }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        guard !Self.nonOpeningActions.contains(response.actionIdentifier) else { completionHandler(); return }
        let userInfo = response.notification.request.content.userInfo
        var payload: [String: String] = [:]
        for key in Self.routeKeys { if let value = userInfo[key] as? String { payload[key] = value } }
        // mp-nav r3: a City protection notice names its place. A tap opens that place on the City board, and the
        // 开护盾 action opens its shield step; before, both only switched to 漫游 and the action shielded nothing.
        let territoryId = userInfo[CityNotifications.territoryKey] as? String
        let shield = response.actionIdentifier == CityNotifications.shieldAction
        completionHandler()
        Task { @MainActor in
            let placed = territoryId.map { !$0.isEmpty } ?? false
            if let territoryId, placed { CityDeepLinks.shared.openProperty(territoryId, shield: shield) }
            MPNotificationTapRouter.shared.route(payload, fallsBackHome: !placed)
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let content = notification.request.content
        var payload: [String: String] = [:]
        for key in Self.routeKeys { if let value = content.userInfo[key] as? String { payload[key] = value } }
        let title = content.title, body = content.body, routePayload = payload
        // mp-nav r3: a City protection notice shown as an island while the app is open opens its place too, like a tap.
        let territoryId = (content.userInfo[CityNotifications.territoryKey] as? String) ?? ""
        Task { @MainActor in
            // G-021: an IM / channel push while the app is open tells an open conversation to read its newer page
            // (the same guarded read as pull to refresh; nothing reads when no conversation is on screen).
            if IslandPushPresenter.kind(forPage: routePayload.values.first?.lowercased() ?? "") == .message {
                NotificationCenter.default.post(name: MPNotificationTapRouter.foregroundMessageArrived, object: nil)
            }
            // G-027 (design P1): flag off, the system banner shows instead of the push being dropped while open.
            guard IslandCenter.isEnabled else { completionHandler([.banner, .list, .sound, .badge]); return }
            IslandPushPresenter.present(title: title, body: body, payload: routePayload) {
                MPNotificationTapRouter.shared.openTapped(routePayload, territoryId: territoryId)
            }
            // Kept in Notification Center; the island replaces the banner and sound while the app is open.
            completionHandler([.list, .badge])
        }
    }

    /// mp-nav r3 (28): iOS Settings › Chein › Notifications shows "Chein Notification Settings" (the app asks with
    /// `.providesAppNotificationSettings`). That link opens 设置 (MP pages/shezhi/shezhi, which holds the notification
    /// rows) pushed on 首页, like any landed page; before, the app had no such link and the player had to find it.
    nonisolated static let notificationSettingsPage = "pages/shezhi/shezhi"

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, openSettingsFor notification: UNNotification?) {
        Task { @MainActor in MPNotificationTapRouter.shared.open(pagePath: MPNotificationTapRouter.notificationSettingsPage) }
    }

    /// An island tap: the named City place first (its property sheet, no shield step), then the page route.
    func openTapped(_ payload: [String: String], territoryId: String) {
        if !territoryId.isEmpty { CityDeepLinks.shared.openProperty(territoryId, shield: false) }
        route(payload, fallsBackHome: territoryId.isEmpty)
    }

    /// Opens a reviewed mini-program page path the same way a notification tap does (island actions use it).
    func open(pagePath: String) { route([Self.routeKeys[0]: pagePath]) }

    /// mp-nav r3 (26): a page no rule routes follows the MP `onPageNotFound` (retired collection detail → its topic,
    /// else home) instead of leaving the player on whatever screen was open. A City notice that named its place has
    /// already opened it, so it never falls back.
    private func route(_ payload: [String: String], fallsBackHome: Bool = false) {
        let page = payload[Self.routeKeys[0]] ?? ""
        let routed = PushTapRouter(routeKeys: Self.routeKeys).intent(userInfo: payload)
        guard let intent = routed ?? (fallsBackHome ? PushTapRouter.pageNotFoundIntent(page: page) : nil) else { return }
        if let session { session.receiveNativeIntent(intent) } else { pending = intent }
    }
}

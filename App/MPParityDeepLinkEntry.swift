import CheinRoute
import L02Discover
import L04Passport
import L10Teams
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

/// Notification taps: push taps, island taps, in-app message taps (`open(pagePath:)`) and iOS Settings ›
/// "Chein Notification Settings". UI-3 (12-22): every tap opens a page of the new screens through the one inbox the
/// shortcuts use (`QuestAppIntentInbox`, read by `QuestAppIntentIntake` on the shell). Where it lands is decided by
/// `NotificationTapPage`, a pure table. Before, the router only parked the target: nothing has installed a session on
/// it since the old screens were retired (12-16), so a tap opened nothing.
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

    /// Called from `QuestifyApp.init` so a tap that launches the app is delivered here (Apple requires the delegate
    /// before launch finishes). The page waits in the inbox until the shell takes it.
    func attach() {
        let center = UNUserNotificationCenter.current()
        if center.delegate !== self { center.delegate = self }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        guard !Self.nonOpeningActions.contains(response.actionIdentifier) else { completionHandler(); return }
        let userInfo = response.notification.request.content.userInfo
        // mp-nav r3: a City protection notice names its place. A tap opens that place on the City board, and the
        // 开护盾 action opens its shield step. The page is the 漫游 tab (the table's City row).
        // 1.0: the territory board is not served (CheinUnservedFeature.territoryGame); the tap opens the 漫游 tab only.
        let territoryId = UnservedFeatureEntries.territoryID((userInfo[CityNotifications.territoryKey] as? String) ?? "",
                                                             shown: CheinUnservedFeature.territoryGame.isShown)
        let shield = response.actionIdentifier == CityNotifications.shieldAction
        // The pressed button (导航过去 / 打开票) picks the page; a plain tap is the default action.
        let page = NotificationTapPage.asked(userInfo: userInfo, action: response.actionIdentifier)
        completionHandler()
        Task { @MainActor in
            MPNotificationTapRouter.shared.openTapped(page, territoryId: territoryId, shield: shield)
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let content = notification.request.content
        var payload: [String: String] = [:]
        for key in Self.routeKeys { if let value = content.userInfo[key] as? String { payload[key] = value } }
        let title = content.title, body = content.body, routePayload = payload
        // mp-nav r3: a City protection notice shown as an island while the app is open opens its place too, like a tap.
        let territoryId = UnservedFeatureEntries.territoryID((content.userInfo[CityNotifications.territoryKey] as? String) ?? "",
                                                             shown: CheinUnservedFeature.territoryGame.isShown)
        let page = NotificationTapPage.asked(userInfo: content.userInfo, action: nil)
        Task { @MainActor in
            // G-021: an IM / channel push while the app is open tells an open conversation to read its newer page
            // (the same guarded read as pull to refresh; nothing reads when no conversation is on screen).
            if IslandPushPresenter.kind(forPage: routePayload.values.first?.lowercased() ?? "") == .message {
                NotificationCenter.default.post(name: MPNotificationTapRouter.foregroundMessageArrived, object: nil)
            }
            // G-027 (design P1): flag off, the system banner shows instead of the push being dropped while open.
            // UI-3: `U3PushTap.showsBannerInForeground` (no banner on the chat that is open) is not applied: nothing
            // tells this router which conversation is on screen, and adding that is new shared state.
            guard IslandCenter.isEnabled else { completionHandler([.banner, .list, .sound, .badge]); return }
            IslandPushPresenter.present(title: title, body: body, payload: routePayload) {
                MPNotificationTapRouter.shared.openTapped(page, territoryId: territoryId, shield: false)
            }
            // Kept in Notification Center; the island replaces the banner and sound while the app is open.
            completionHandler([.list, .badge])
        }
    }

    /// mp-nav r3 (28): iOS Settings › Chein › Notifications shows "Chein Notification Settings" (the app asks with
    /// `.providesAppNotificationSettings`). UI-3: that link opens the new notification settings page (L02
    /// `notify-settings`, the three push switches); before, it was parked on the router and opened nothing.
    nonisolated static let notificationSettingsPage = NotificationTapPage.notificationSettings

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, openSettingsFor notification: UNNotification?) {
        // Its switches belong to the account: it waits for the saved sign-in like 设置.
        Task { @MainActor in
            MPNotificationTapRouter.shared.deliver(QuestOutsidePage(request: CheinOpenRequest(page: MPNotificationTapRouter.notificationSettingsPage),
                                                                    path: "pages/shezhi/shezhi"))
        }
    }

    /// A tap or an island tap: the named City place first (its property sheet, or its shield step for 开护盾), then the
    /// page. The place is kept as before; the page is the 漫游 tab for it.
    func openTapped(_ page: QuestOutsidePage, territoryId: String, shield: Bool) {
        if !territoryId.isEmpty { CityDeepLinks.shared.openProperty(territoryId, shield: shield) }
        deliver(page)
    }

    /// Opens a mini-program page path the same way a notification tap does (in-app message rows and islands use it).
    func open(pagePath: String) { deliver(NotificationTapPage.asked(pagePath: pagePath)) }

    /// The one way in: #780's inbox holds the page until the shell takes it (also when the tap launched the app).
    /// taps-1226: the switches of a closed page (`NotificationTapPage.gated`) are asked when the page opens, not here: on a
    /// cold start the account is not read yet, and a switch answers "closed" without one.
    private func deliver(_ page: QuestOutsidePage) {
        QuestAppIntentInbox.shared.post(page)
    }
}

/// UI-3 (12-22): where a tapped notification opens in the new screens — a `CheinRoute` page id and only the params
/// that page reads. Pure (no session, no view), so every row is tested (`MPParityDeepLinkRouteTests`).
/// - Push taps follow `U3PushTap.destination(for:action:)` (#720), with the pressed button.
/// - A mini-program page path goes through one table (`request(pagePath:)`).
/// - Anything else, an unknown path, a web address or another scheme opens 首页: a tap never does nothing and never
///   opens a web page. The old landing sheet is not used: `AppSession.receiveNativeIntent` alone shows nothing in the
///   new shell (only `NativeSessionLinkIntake` after a link and the scan page present that sheet).
/// The pages load by the signed-in account; a notification for another account finds nothing of that account.
enum NotificationTapPage {
    static let home = "home"
    static let notificationSettings = "notify-settings"
    /// mp-nav r3: a City notice lands on the 漫游 tab (`CityNotifications.tapPage`).
    static let roam = "roam"
    static let chatPage = "subpackageB/pages/im/chat/index"
    static let playPage = "pages/play/index"
    static let circlePage = "pages/play/circle/index"
    static let challengePage = "pages/play/poi-challenge/index"
    static let placePage = "subpackageRoam/poi-detail/index"
    static let xmasCityPage = "subpackageJourney/pages/xmas/city/index"

    /// A delivered notification (`userInfo`) and the pressed action (`UNNotificationResponse.actionIdentifier`).
    static func request(userInfo: [AnyHashable: Any], action: String?) -> CheinOpenRequest {
        if let place = userInfo[CityNotifications.territoryKey] as? String, !place.isEmpty { return CheinOpenRequest(page: roam) }
        if let payload = U3PushPayload.decode(userInfo: userInfo) { return request(payload: payload, action: action) }
        return request(pagePath: (userInfo[MPNotificationTapRouter.routeKeys[0]] as? String) ?? "")
    }

    /// taps-1226: the page a tap opens, with the mini-program page behind it, so that it waits for the account by the rule
    /// of a link (`NativeSessionLinkWait`).
    static func asked(userInfo: [AnyHashable: Any], action: String?) -> QuestOutsidePage {
        if let place = userInfo[CityNotifications.territoryKey] as? String, !place.isEmpty {
            return QuestOutsidePage(request: CheinOpenRequest(page: roam))
        }
        guard let payload = U3PushPayload.decode(userInfo: userInfo) else {
            return asked(pagePath: (userInfo[MPNotificationTapRouter.routeKeys[0]] as? String) ?? "")
        }
        let path: String
        switch U3PushTap.destination(for: payload, action: action) {
        case .chat: path = chatPage
        case .event, .directions: path = "pages/activity/detail/index"
        case .ticket: path = "subpackageMember/signup/index"
        case .page(let page): return asked(pagePath: page)
        case .none: return QuestOutsidePage(request: CheinOpenRequest(page: home))
        }
        return QuestOutsidePage(request: NotificationTapPage.request(payload: payload, action: action), path: path)
    }

    static func asked(pagePath raw: String) -> QuestOutsidePage {
        let opened = NotificationTapPage.request(pagePath: raw)
        // 首页 needs no account, also where nothing else takes the path.
        guard opened.page != home, let parsed = NotificationTapPage.parsed(raw) else { return QuestOutsidePage(request: opened) }
        return QuestOutsidePage(request: opened, path: parsed.path, query: parsed.query)
    }

    static func request(payload: U3PushPayload, action: String?) -> CheinOpenRequest {
        switch U3PushTap.destination(for: payload, action: action) {
        case .chat(let id):
            return chat(id)
        case .event(let id), .directions(let id):
            // 导航过去: the new event page has no directions view of its own and reads only `id`; its 时间与地点
            // section shows the meeting point.
            guard let id = digits(id) else { return CheinOpenRequest(page: home) }
            return CheinOpenRequest(page: "activity-detail", params: ["id": id])
        case .ticket(let id):
            guard let id = digits(id) else { return CheinOpenRequest(page: "ticket-wallet") }
            return CheinOpenRequest(page: "ticket-detail", params: ["id": id])
        case .page(let path):
            return request(pagePath: path)
        case .none:
            return CheinOpenRequest(page: home)
        }
    }

    /// One row per mini-program page that has a new page. Each value names the new page id and, for each param that
    /// page reads, the query key it comes from (ids are digits only, or the row falls back).
    /// links-native-1224: this is the one table for every way in. Links (`NativeSessionLinkPage.request(_:)`), share
    /// links, scanned codes, notification rows and taps, island and widget links all ask `page(path:query:)`.
    struct Row: Equatable {
        let page: String
        /// New param name → mini-program query key.
        var params: [String: String] = [:]
        /// Opened when a needed id is missing or not digits.
        var fallback: String? = nil
        /// Detail pages tried in order before `page`: the first whose key is in the query opens, with that id. A key
        /// that is there but not digits opens `page` (the list), never a detail that then says 找不到.
        var details: [Detail] = []
        /// Query keys whose presence keeps the reviewed screen for a link (a flow the new page does not take, a
        /// gift token, the other side's scope). A tap with one of them opens 首页.
        var reviewedOnly: Set<String> = []
        /// links-next-1224 (review's rule): this row's page is closed in 1.0 while its gate is shut. Every way in (link,
        /// share link, scan, tap) then opens the page's parent, never the page's own 暂未开放 or the old sheet.
        var closed: Closed? = nil
        /// Query keys with a closed set of words the page reads: key → the link's word → the page's word, handed over
        /// under the same key. Any other word is left out. With `details`, only a detail gets them.
        var words: [String: [String: String]] = [:]
    }

    /// Where a page closed in 1.0 sends a link instead, and the switch that keeps it closed.
    struct Closed: Equatable {
        let gate: Gate
        /// The nearest open page above it (漫游, a tab, or a row page that is not closed); 首页 when none is open.
        let parent: String
        /// The ids the parent reads: parent param name → the closed page's param (already digits by its row).
        var parentParams: [String: String] = [:]
        /// Opened instead of `parent` when one of those ids is missing.
        var fallback: String? = nil
    }

    enum Gate: Equatable, CaseIterable {
        /// Closed in every 1.0 build (an owner decision).
        case never
        /// `CheinCityStampGate.isOpen`: the city stamp may be written here.
        case cityStamp
        /// `L04CityCodeData.isOpen`: the app may issue the server's city-node code here.
        case cityCode
        /// `MPCommerceGate.passesSoldOnIOS` (QA-218: iOS 1.0 sells no passes).
        case passShop
    }

    /// A detail page a row opens when its query key holds an id.
    struct Detail: Equatable {
        /// The mini-program query key.
        let key: String
        let page: String
        /// The param name the page reads; nil when the page reads none and the key only picks the page.
        var param: String? = nil
        /// club-links-1224: more ids this detail needs (param name → query key), digits only. When one is missing or
        /// not digits, this detail is skipped and the next one is tried (a list or a parent with fewer ids).
        var also: [String: String] = [:]
        /// What the value must be before the page gets it.
        var check: Check = .digits

        enum Check: Equatable {
            /// A positive id.
            case digits
            /// A pass order number of the server (`PPO…`), by Core's own rule.
            case passOrder
            /// A finished walk's number, handed over as roam-record names a server walk (`server:<number>`).
            case walk
        }
    }

    static let rows: [String: Row] = [
        // im.message.reply: L06 im-chat reads `conversation` (a positive Int); a group chat's `type` is not needed.
        "subpackageB/pages/im/chat/index": Row(page: "im-chat", params: ["conversation": "conversationId"], fallback: "im-list"),
        "subpackageB/pages/im/list/index": Row(page: "im-list"),
        // Sign-up done, refund (L13 order-list reads no params). links-native-1224: `?detailId=` is the order
        // (MP order.js:24-28); L13 order-detail reads it as `id` (`L13RootParams`).
        CheinSessionPage.orders: Row(page: "order-list", details: [Detail(key: "detailId", page: "order-detail", param: "id")]),
        // Waiting list: the event (L11 activity-detail reads `id`).
        "pages/activity/baoming/baoming": Row(page: "activity-detail", params: ["id": "activityId"], fallback: "ticket-wallet"),
        // links-native-1224: `focusId` (MP registrationId from 参与记录 · 报名凭证) turns 票夹 to that ticket
        // (L13TicketWalletView reads `focusId`; `L13RootParams` lets it through).
        "subpackageMember/signup/index": Row(page: "ticket-wallet", details: [Detail(key: "focusId", page: "ticket-wallet", param: "focusId")]),
        "pages/shezhi/shezhi": Row(page: "settings"),
        // The island's and the inbox strip's team invitation: 消息, where the invitation row opens its sheet. No new
        // page reads the invitation id, so it is not passed on. (Keyed by `IslandRoutes`, the path the app itself sends.)
        IslandRoutes.coopInvitePage: Row(page: "im-list"),
        // Server paths (review of #791). 我的项目 (L17) and the club workbench (L09, hosted) read no params.
        "subpackageA/pages/myproject/index": Row(page: "my-projects"),
        "pages/club/workbench/index": Row(page: "club-workbench"),
        // An official event: L11 official-detail reads `id` like activity-detail.
        "pages/activity/official-detail/index": Row(page: "official-detail", params: ["id": "id"]),
        // allin5 officialhost: 官方活动邀约 and 我发布的 are live native pages that read no id.
        "pages/activity/official-inbox/index": Row(page: "official-inbox"),
        "pages/activity/official-mine/index": Row(page: "official-mine"),
        // allin7 organizer: 主办控制台 reads the server natively (`L11OrganizerData`); `id` is the event, digits only,
        // else 我发布的. The link gives no rights: the page shows controls only after publish-check says yes.
        "pages/activity/official-organizer/index": Row(page: "official-organizer", params: ["id": "id"], fallback: "official-mine"),

        // links-native-1224: the review's pages with a live new page that reads no id from a link. Query keys that
        // are free text, a closed set the page does not read, or not an id are not passed on.
        "pages/activity/list/index": Row(page: "activity-list"),
        "pages/address/address": Row(page: "address-list"),
        // The two documents of MP utils/agreement-docs.js: the notice about deleting an account by its two names, and the
        // service agreement for every other word (L15 legal reads `type`).
        "pages/agreement/index": Row(page: "legal", words: ["type": ["cancellation_notice": "deregister", "deregister": "deregister"]]),
        "pages/club/apply/index": Row(page: "club-apply"),
        "pages/club/create/index": Row(page: "club-create"),
        // The old management page: the club itself, whose role decides what it shows. A ban, appeal or report about one
        // member (`mode`, `targetId`, `targetType`) keeps the reviewed screen.
        "pages/club/governance/index": Row(page: "club-mine", details: [Detail(key: "clubId", page: "club-detail", param: "id")],
                                           reviewedOnly: ["mode", "targetId", "targetType"]),
        // A club's theme (L10 club-topic-detail reads `topicId`; the mini-program also takes it as `id`). Without a theme
        // the club it names, else 我的俱乐部.
        "pages/club/topic-detail/index": Row(page: "club-mine", details: [
            Detail(key: "topicId", page: "club-topic-detail", param: "topicId"),
            Detail(key: "id", page: "club-topic-detail", param: "topicId"),
            Detail(key: "clubId", page: "club-detail", param: "id")]),
        // L08 reads the club from `id` or `clubId` (`L08Screen`); without one the page loads the one owned club.
        "pages/club/enroll/index": Row(page: "club-enroll", details: [Detail(key: "clubId", page: "club-enroll", param: "clubId"),
                                                                     Detail(key: "id", page: "club-enroll", param: "clubId")]),
        // club-links-1224: the club office pages of the owner (L08 club-edit / club-badges read `clubId` or `id`,
        // `L08Screen`; the L09 pages read `clubId`, `memberId`, `registrationId`, `activityId`, `L09RouteParams`).
        // The old screens read the club from `clubId`, else `id` (`clubQueryID`), so `clubId` is tried first. Without
        // a club, 我的俱乐部. The link gives no rights: each page loads by the signed-in account and the server's role.
        "pages/club/edit/index": Row(page: "club-mine", details: [Detail(key: "clubId", page: "club-edit", param: "clubId"),
                                                                  Detail(key: "id", page: "club-edit", param: "clubId")]),
        "pages/club/badges/index": Row(page: "club-mine", details: [Detail(key: "clubId", page: "club-badges", param: "clubId"),
                                                                    Detail(key: "id", page: "club-badges", param: "clubId")]),
        "pages/club/customers/index": Row(page: "club-mine", details: [Detail(key: "clubId", page: "club-customers", param: "clubId"),
                                                                       Detail(key: "id", page: "club-customers", param: "clubId")]),
        // One customer by `memberId`; without it the club's 客户 list.
        "pages/club/customer-detail/index": Row(page: "club-mine", details: [
            Detail(key: "clubId", page: "club-customer-detail", param: "clubId", also: ["memberId": "memberId"]),
            Detail(key: "clubId", page: "club-customers", param: "clubId"),
            Detail(key: "id", page: "club-customer-detail", param: "clubId", also: ["memberId": "memberId"]),
            Detail(key: "id", page: "club-customers", param: "clubId")]),
        // One check-in by `registrationId`; without it the club (L08 club-detail reads `id`).
        "pages/club/checkin-detail/index": Row(page: "club-mine", details: [
            Detail(key: "clubId", page: "club-checkin", param: "clubId", also: ["registrationId": "registrationId"]),
            Detail(key: "clubId", page: "club-detail", param: "id"),
            Detail(key: "id", page: "club-checkin", param: "clubId", also: ["registrationId": "registrationId"]),
            Detail(key: "id", page: "club-detail", param: "id")]),
        // One session by `activityId`; without it the page's own list of sessions. `topicId` / `recurrence` are not read.
        "pages/club/event-ops/index": Row(page: "club-mine", details: [
            Detail(key: "clubId", page: "club-event-ops", param: "clubId", also: ["activityId": "activityId"]),
            Detail(key: "clubId", page: "club-event-ops", param: "clubId"),
            Detail(key: "id", page: "club-event-ops", param: "clubId", also: ["activityId": "activityId"]),
            Detail(key: "id", page: "club-event-ops", param: "clubId")]),
        // group-code-link-1224: 团核销码 (L08 club-group-code reads `topicId` and `activityId`, `L08Launch`). The theme
        // with its session, the theme alone (选择场次), or the session alone, which issues at once (MP group-code
        // index.js:44-62). The link carries no club; the server checks the role. `activityName` / `topicName` are free text.
        "pages/club/group-code/index": Row(page: "club-mine", details: [
            Detail(key: "topicId", page: "club-group-code", param: "topicId", also: ["activityId": "activityId"]),
            Detail(key: "topicId", page: "club-group-code", param: "topicId"),
            Detail(key: "activityId", page: "club-group-code", param: "activityId")]),
        "pages/deregister/index": Row(page: "deregister"),
        "pages/gerenziliao/gerenziliao": Row(page: "profile-edit"),
        "pages/mylike/mylike": Row(page: "my-likes"),
        "pages/privacy/index": Row(page: "privacy"),
        // `?id=` edits an activity of 我的项目: publish-activity reads no id (`L18RootParams`), so the list opens.
        // `scope` is the other side's publish form: the reviewed screen.
        "pages/publish/activity/index": Row(page: "publish-activity", details: [Detail(key: "id", page: "my-projects")],
                                            reviewedOnly: ["scope"]),
        "pages/publish/template-intro/index": Row(page: "publish-template", reviewedOnly: ["scope"]),
        "pages/publish/topicadd/topicadd": Row(page: "publish-topic"),
        // The mini-program's publish form; `?id=` edits one of the author's own, so 我的项目 opens (as for an activity).
        "pages/publish/fabu/index": Row(page: "publish-topic", details: [Detail(key: "id", page: "my-projects")],
                                        reviewedOnly: ["scope"]),
        // The mini-program's template editor: a new one; `?id=` is one of the author's own, so 我的项目 opens. `from` only
        // says where the author came from; `scope=my` is asked in `page(path:query:content:)`.
        "pages/publish/temp/index": Row(page: "template-editor", details: [Detail(key: "id", page: "my-projects")],
                                        reviewedOnly: ["scope"]),
        // The mini-program's quick theme publish: the same native page (the link takes no key).
        "pages/publish/simple/index": Row(page: "publish-topic"),
        // `keyword` is free text and never a param: the search page opens empty.
        "pages/search2/index": Row(page: "search"),
        "pages/searchmap/index": Row(page: "search-map"),
        "pages/shezhi/about/index": Row(page: "about"),
        "pages/shezhi/marketing/index": Row(page: "marketing"),
        // QA-392: the approved feed, not the old post page `square`. The link takes no key (Core's `openPages`), so
        // no post id: a post opens by `pages/square/detail/index?id=` (a content link → post-detail).
        "pages/square/list/index": Row(page: "post-feed"),
        // `entry=code` (the only accepted form): 加入码 opens as a sheet over 我的队伍 (L10 team-join).
        "pages/team/join/index": Row(page: "team-join"),
        "subpackageA/pages/assetcenter/analysis/index": Row(page: "earnings-analysis"),
        "subpackageA/pages/assetcenter/earnings/index": Row(page: "earnings"),
        "subpackageA/pages/assetcenter/income-detail/income-detail": Row(page: "income-detail"),
        "subpackageJourney/pages/promo/index": Row(page: "journey-promo"),
        "subpackageMember/appeal-mine/index": Row(page: "appeal"),
        "subpackageMember/complaint/index": Row(page: "complaint"),
        "subpackageMember/coupon-wallet/index": Row(page: "coupon-wallet"),
        "subpackageMember/invoice-titles/index": Row(page: "invoice-titles"),
        // `?id=` is one invoice (L14 invoice-detail reads `id`; `L14RootParams` lets it through); without it, the history.
        "subpackageMember/invoice/index": Row(page: "invoice-list", details: [Detail(key: "id", page: "invoice-detail", param: "id")]),
        // A gift `token` stays with the reviewed gift landing (a token never goes into a page's params).
        "subpackageMember/market/gift/index": Row(page: "market-gift", reviewedOnly: ["token"]),
        "subpackageMember/market/library/index": Row(page: "market-library"),
        "subpackageMember/market/membership/index": Row(page: "market-membership", closed: Closed(gate: .passShop, parent: "market")),
        // L12 market-pass-order reads `orderNo` (the server's numbers start with letters); anything Core does not accept
        // as an order number opens 通行证 (orders tab).
        "subpackageMember/market/pass-order/index": Row(page: "market", details: [Detail(key: "orderNo", page: "market-pass-order", param: "orderNo", check: .passOrder)]),
        "subpackageMember/market/passes/index": Row(page: "market"),
        "subpackageMember/mycanyu/mycanyu": Row(page: "participation-list"),
        "subpackageMember/myinvite/myinvite": Row(page: "invite"),
        "subpackageMember/points-history/index": Row(page: "points-history"),
        "subpackageMember/tixianjilu/tixianjilu": Row(page: "withdraw-history"),
        "subpackageP3/pages/badge-wall/index/index": Row(page: "p3-badge-wall"),
        "subpackageP3/pages/growthcenter/index/index": Row(page: "growth"),
        "subpackageP3/pages/growthcenter/leaderboard/index": Row(page: "leaderboard"),
        "subpackageP3/pages/object-cards/index/index": Row(page: "p3-object-cards"),
        "subpackageP3/pages/stamp-album/index/index": Row(page: "p3-stamp-album"),
        "subpackageP3/pages/stamp-camera/index/index": Row(page: "p3-stamp-camera",
                                                                  // links-1226: every button to it asks the same gate; its button is in 漫游.
                                                                  closed: Closed(gate: .cityStamp, parent: roam)),
        // The key page tells of a pass the player has just got. iOS 1.0 sells none (QA-218) and nothing else in the app
        // opens it live, so a link opens 通行证 instead.
        "subpackagePass/reveal/index": Row(page: "pass-reveal", closed: Closed(gate: .passShop, parent: "market")),
        // links-next-1224: closed while its gate is shut (the page would say so at once): 漫游.
        "subpackageRoam/citystamp/index": Row(page: "city-stamp", closed: Closed(gate: .cityStamp, parent: roam)),
        "subpackageRoam/history/index": Row(page: "roam-history"),
        // links-1226: one finished walk (L04 roam-record reads `ts`): the server's number (`sessionId`, else `id`, as the
        // mini-program reads them) or the start time of a walk kept on this phone. Without one, 漫游记录. A friend's
        // shared footprint (`shareToken`) has no native page.
        "subpackageRoam/session/index": Row(page: "roam-history", details: [
            Detail(key: "sessionId", page: "roam-record", param: "ts", check: .walk),
            Detail(key: "id", page: "roam-record", param: "ts", check: .walk),
            Detail(key: "ts", page: "roam-record", param: "ts")], reviewedOnly: ["shareToken"]),
        // `ownerId` / `tab` are not passed (L10RootParams lets only a team code through); 我的队伍 opens on its own tab.
        "subpackageRoam/my-teams/index": Row(page: "my-teams"),
        "subpackageRoam/nearby/index": Row(page: "roam-nearby"),
        "subpackageRoam/official-routes/index": Row(page: "official-routes"),
        "subpackageTools/anniversary/index": Row(page: "tools-anniversary"),
        "subpackageTools/exploration-export/index": Row(page: "tools-export"),
        "subpackageTools/exploration-goals/index": Row(page: "tools-goals"),
        "subpackageTools/monthly-recap/index": Row(page: "tools-monthly-recap"),

        // links-next-1224: reviewed pages that still opened an old screen for a live player although a native page
        // reads the same id. Another player's 主页: the app's `member-profile` (the native user-profile of the approved
        // HTML, merchant subjects still on their public home; QuestifyApp's session page). `scope` / `preview` are a
        // merchant previewing its own home: the reviewed screen. `tab=about` (a shop's share card and code) and
        // `tab=achievements` open that tab (`CheinSessionPage.memberTabs`); the other words are its first tab.
        "pages/userinfo/userinfo": Row(page: home, details: [Detail(key: "userId", page: "member-profile", param: "id"),
                                                             Detail(key: "id", page: "member-profile", param: "id")],
                                       reviewedOnly: ["scope", "preview"],
                                       words: ["tab": ["about": "about", "achievements": "achievements"]]),
        // An order by id (L13 order-detail reads `id`); a link by payment number (`outTradeNo`) is
        // looked up first (`OrderTradeNumberLink`), and so is a tap with one (`QuestOutsidePage.tradeNumber`).
        "subpackageMember/orderinfo/orderinfo": Row(page: "order-list", details: [Detail(key: "id", page: "order-detail", param: "id")]),
        // A participation by id (L12 participation-detail reads `id` live, `api/registration/info?id=`).
        "subpackageMember/mycanyuinfo/mycanyuinfo": Row(page: "participation-list",
                                                        details: [Detail(key: "id", page: "participation-detail", param: "id")]),
        // The old sign-up records are 票夹 (the same wallet host the old screen used; no key is accepted).
        "subpackageMember/signupInfo/signupInfo": Row(page: "ticket-wallet"),
        "subpackageMember/signupInfo2/signupInfo2": Row(page: "ticket-wallet"),

        // links-1226: reviewed pages whose link still opened the old screen although a native page shows the same.
        // An event, theme, post or template by `id`, also in its `chein://mp/…` form and with the sharer's `ref` (kept
        // when the link arrives, `IncomingShareCaptureStore`; no screen reads it). A club's ticket card
        // (`sourceClubId`) keeps the reviewed theme page, which sends the club along with the sign-up, and `scope` the
        // author's or the merchant's side.
        "pages/activity/detail/index": Row(page: home, details: [Detail(key: "id", page: "activity-detail", param: "id")]),
        "pages/topic/index/index": Row(page: home, details: [Detail(key: "id", page: "topic-detail", param: "id")],
                                       reviewedOnly: ["sourceClubId"]),
        "pages/topic/catalog/index": Row(page: home, details: [Detail(key: "id", page: "topic-detail", param: "id")]),
        "pages/square/detail/index": Row(page: home, details: [Detail(key: "id", page: "post-detail", param: "id")]),
        "pages/templatedetail/templatedetail": Row(page: home, details: [Detail(key: "id", page: "template-detail", param: "id")],
                                                   reviewedOnly: ["scope"]),
        // A theme template: its page reads a server `id`; the card deck (topic-preview) reads none from a link.
        "pages/templatedetail/topic-detail/index": Row(page: "template", details: [Detail(key: "id", page: "topic-template-detail", param: "id")],
                                                       reviewedOnly: ["scope"]),
        "pages/templatedetail/topic-preview/index": Row(page: "template", details: [Detail(key: "id", page: "topic-template-detail", param: "id")],
                                                        reviewedOnly: ["scope"]),
        "pages/templatedetail2/templatedetail2": Row(page: "template"),
        // `keyword` and the filters are free text: the search opens empty, as `pages/search2/index` does.
        "pages/search2/result/index": Row(page: "search"),
        "pages/talent/search/index": Row(page: "search"),
        // One team by `teamId` (the plan on the lock screen links it): L10 team-detail reads it since params-1226, and only
        // for a member of that team; without one, 我的队伍.
        "pages/team/detail/index": Row(page: "my-teams", details: [Detail(key: "teamId", page: "team-detail", param: "teamId")]),
        // 参与人信息 (L15 address-edit reads `id`); without one, a new participant.
        "pages/addressinfo/addressinfo": Row(page: "address-edit", details: [Detail(key: "id", page: "address-edit", param: "id")]),
        // The club office (L08 reads the club from `clubId`). Roles of one session (`activityId`) keep the reviewed
        // page: club-roles takes a session only from the page before it.
        "pages/club/roles/index": Row(page: "club-mine", details: [Detail(key: "clubId", page: "club-roles", param: "clubId"),
                                                                   Detail(key: "id", page: "club-roles", param: "clubId")],
                                      reviewedOnly: ["activityId"]),
        "pages/club/notify/index": Row(page: "club-mine", details: [
            Detail(key: "clubId", page: "club-notify", param: "clubId", also: ["activityId": "activityId"]),
            Detail(key: "clubId", page: "club-notify", param: "clubId"),
            Detail(key: "id", page: "club-notify", param: "clubId", also: ["activityId": "activityId"]),
            Detail(key: "id", page: "club-notify", param: "clubId")]),
        "pages/club/join-requests/index": Row(page: "club-mine", details: [Detail(key: "clubId", page: "club-join-requests", param: "clubId")]),
        // A coupon's code opens from its row in 优惠券; the root hands no coupon id over (`L13RootParams`).
        "subpackageMember/coupon-qr/index": Row(page: "coupon-wallet"),
        "subpackageMember/invoice-apply/index": Row(page: "invoice-apply"),
        // One invoice, as `invoice/index?id=`.
        "subpackageMember/invoice-detail/index": Row(page: "invoice-list", details: [Detail(key: "id", page: "invoice-detail", param: "id")]),
        "subpackageMember/invoice-title-edit/index": Row(page: "invoice-title-edit"),
        // One report (L16 report-detail reads its number as `param`).
        "subpackageMember/report-detail/index": Row(page: "report-list", details: [Detail(key: "reportId", page: "report-detail", param: "param")]),
        // links-1226b: the role card of one theme (L16 character reads its theme as `param`, digits only); without a theme
        // 我的参与, where the page itself would go.
        "subpackageMember/character/index": Row(page: "participation-list", details: [Detail(key: "topicId", page: "character", param: "param")]),
        // 提现, the same page as `pages/coop/withdraw/index` (`NativeSessionLinkIntake.withdrawalPage`).
        "subpackageMember/tixian/tixian": Row(page: "withdraw-apply"),
        // A link names no badge: 徽章墙.
        "subpackageP3/pages/badge-3d/index": Row(page: "p3-badge-wall"),
        // L03 official-route reads `id`.
        "subpackageRoam/official-route/index": Row(page: "official-routes", details: [Detail(key: "id", page: "official-route", param: "id")]),
        // The two placeholder galleries go to 首页; a cropping page without its picture, to the profile it belongs to.
        "pages/playkit/index/index": Row(page: home),
        "pages/publishkit/index/index": Row(page: home),
        "pages/crop/index": Row(page: "profile-edit"),

        // links-1226c: pages whose link has its own rule (`NativeSessionLinkPage`), so that a tap opens them too, not 首页.
        "subpackageA/pages/infomation/infomation": Row(page: "info-guide"),
        "subpackageA/pages/infomationdetail/infomationdetail": Row(page: "info-guide", details: [Detail(key: "id", page: "info-detail", param: "id")]),
        "subpackageMember/report-mine/index": Row(page: "report-list"),
        "subpackageJourney/pages/xmas/index": Row(page: "journey-xmas"),

        // links-next-1224: pages closed in 1.0. Their link opens the parent (`closed`), as the review asked.
        // Owner decision 2026-12-19 #8: video bounty is hidden; it has no open page above it, so 首页.
        "subpackageA/pages/video-bounty/index": Row(page: "video-bounty", closed: Closed(gate: .never, parent: home)),
        // The city-node code (L04 citynode-code reads `poiId`, `L04RootParams`), only where the app may issue the
        // server's code; closed, or without a node, 漫游. (Before, the link kept the reviewed page in both cases.)
        "subpackageRoam/citynode-code/index": Row(page: "citynode-code", params: ["poiId": "poiId"], fallback: roam,
                                                  closed: Closed(gate: .cityCode, parent: roam)),
        // QA-218: iOS 1.0 sells no passes; the pass detail could only say 通行证暂未开放. Its parent is 通行证 (the
        // orders, gifts and library stay open there).
        "subpackageMember/market/pass/index": Row(page: "market-pass", details: [Detail(key: "id", page: "market-pass", param: "id")],
                                                 closed: Closed(gate: .passShop, parent: "market")),
        // Circle themes were merged into free exploration (`PlayCircleLegacyLink`): with a topic the play opens
        // (`circle(_:)`, asked before this row); without one the circle page is only 探索链接不完整, so 漫游.
        "pages/play/circle/index": Row(page: "play-circle", closed: Closed(gate: .never, parent: roam)),
        // Club money pages are closed in 1.0 (review): a settlement or payout notice opens that club (L08 club-detail
        // reads `id`) by its `clubId` (or the older `id`), digits only; without a club (`mine=1`), 我的俱乐部.
        // Before, a tap opened 首页; these paths are no reviewed link (Core does not accept them).
        "pages/club/settlement/index": Row(page: "club-settlement", details: [Detail(key: "clubId", page: "club-settlement", param: "clubId"),
                                                                             Detail(key: "id", page: "club-settlement", param: "clubId")],
                                           closed: Closed(gate: .never, parent: "club-detail", parentParams: ["id": "clubId"], fallback: "club-mine")),
        "pages/club/payout-receiver/index": Row(page: "club-payout", details: [Detail(key: "clubId", page: "club-payout", param: "clubId"),
                                                                              Detail(key: "id", page: "club-payout", param: "clubId")],
                                                closed: Closed(gate: .never, parent: "club-detail", parentParams: ["id": "clubId"], fallback: "club-mine")),
    ]

    /// links-next-1224: the `closed` column of `rows`, by page id (read from the table, not a second table).
    static let closedInV1: [String: Closed] = {
        var pages: [String: Closed] = [:]
        for row in rows.values { if let closed = row.closed { pages[row.page] = closed } }
        return pages
    }()

    /// links-next-1224: a page closed in 1.0 (gate shut) opens its parent, with only the ids the parent reads (else
    /// the closed row's fallback); any other page as asked.
    /// Links and scans ask it in `NativeSessionLinkPage.request(_:)`, taps when they open (`NativeSessionLinkIntake.takeTap`).
    static func gated(_ request: CheinOpenRequest, gates: Gates) -> CheinOpenRequest {
        guard let closed = closedInV1[request.page], !gates.isOpen(closed.gate) else { return request }
        var params: [String: String] = [:]
        for (name, key) in closed.parentParams {
            guard let id = digits(request.params[key]) else { return CheinOpenRequest(page: closed.fallback ?? home) }
            params[name] = id
        }
        return CheinOpenRequest(page: closed.parent, params: params)
    }

    /// links-native-1224: the one lookup. Tab pages switch the tab, play links open the play, a row opens its page
    /// (a closed page then opens its parent in `gated(_:gates:)`). `content` asks the content pages by `id` first (taps;
    /// a link to those comes as a content link, or as a page link with more keys, which has its row). Nil: no new page
    /// takes this path (a link keeps the reviewed sheet, a tap opens 首页).
    static func page(path: String, query: [String: String], content: Bool) -> CheinOpenRequest? {
        // links-1226c: 发现 on 帖文 (`tab=feed`, the general card of a post, MP square-share.js) is the native 帖文 tab.
        if path == "pages/talent/list/index", query["tab"] == "feed" { return CheinOpenRequest(page: "post-feed") }
        // MP tabBar pages switch tabs.
        if let tab = HomeLanding.tabRoots[path] { return CheinOpenRequest(page: tabPage(tab)) }
        // waysin-1226: the club's 带票分享 theme card opens the native topic-detail; its club source is kept for the
        // sign-up's order body (MP utils/ticket-source.js), not carried as a page param.
        if path == TopicClubShareLink.page, let request = clubTicketTopic(query) { return request }
        // The author's own template: its number is a member template's and names another one in the library.
        if path == "pages/templatedetail/templatedetail", query["scope"] == "my" { return CheinOpenRequest(page: "my-projects") }
        // `scope=my` is the author's own side, which the native editor always is.
        if path == "pages/publish/temp/index", query["scope"] == "my" {
            return page(path: path, query: query.filter { $0.key != "scope" }, content: content)
        }
        // Activity, club, topic, post and template pages: the same pages and `id` as their chein:// links.
        if content, let kind = NativeContentTarget.Kind.allCases.first(where: { $0.inboundPathMatches(path) }),
           let id = digits(query["id"]).flatMap({ Int($0) }), let target = NativeContentTarget(kind: kind, id: id),
           let request = NativeSessionLinkPage.request(target) {
            return request
        }
        if path == ClubShareLink.page, let request = clubDetail(query) { return request }
        if path == playPage { return play(query) }
        if path == circlePage { return circle(query) }
        if path == challengePage { return challenge(query) }
        if path == placePage { return place(query) }
        if path == xmasCityPage { return xmasCity(query) }
        if let row = rows[path] { return request(row, query: query) }
        return nil
    }

    /// `pages/topic/index/index?id=&sourceClubId=[&clubCode=]` (MP club/detail 带票分享): the native topic-detail of
    /// `id`, with the source kept in `TopicTicketSourceHandoff`. Nil for any other key (`via`, `ref` keep the reviewed
    /// page), a broken id or club, or a code the server would refuse (MP: a code over 64 drops the whole source).
    static func clubTicketTopic(_ query: [String: String]) -> CheinOpenRequest? {
        guard query["sourceClubId"] != nil,
              Set(query.keys).isSubset(of: ["id", "sourceClubId", "clubCode"]),
              let topic = digits(query["id"]).flatMap({ Int($0) }),
              let club = digits(query["sourceClubId"]).flatMap({ Int($0) }) else { return nil }
        let raw: String = (query["clubCode"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var code: String? = nil
        if !raw.isEmpty {
            guard raw.unicodeScalars.count <= 64,
                  raw.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 }) else { return nil }
            code = raw
        }
        TopicTicketSourceHandoff.shared.keep(TopicClubShareLink(topicID: topic, sourceClubId: club, clubCode: code))
        guard let target = NativeContentTarget(kind: .topic, id: topic) else { return nil }
        return NativeSessionLinkPage.request(target)
    }

    /// The path and query of a mini-program page path; nil for anything else.
    private static func parsed(_ raw: String) -> (text: String, path: String, query: [String: String])? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = text.hasPrefix("/") ? String(text.dropFirst()) : text
        // Never a web address or another scheme (`U3PushTap` refuses `://` and `//`; no scheme, host or user here).
        guard U3PushTap.isMiniProgramPath(trimmed), let c = URLComponents(string: trimmed),
              c.scheme == nil, c.host == nil, c.user == nil, c.fragment == nil else { return nil }
        var query: [String: String] = [:]
        for item in c.queryItems ?? [] where query[item.name] == nil { query[item.name] = item.value ?? "" }
        return (text: trimmed, path: c.path, query: query)
    }

    static func request(pagePath raw: String) -> CheinOpenRequest {
        guard let parsed = NotificationTapPage.parsed(raw) else { return CheinOpenRequest(page: home) }
        if let request = page(path: parsed.path, query: parsed.query, content: true) { return request }
        // mp-nav r3 (26), MP onPageNotFound: a retired collection detail opens its topic; anything else opens 首页.
        if case .content(let topic)? = PushTapRouter.pageNotFoundIntent(page: parsed.text),
           let request = NativeSessionLinkPage.request(topic) {
            return request
        }
        return CheinOpenRequest(page: home)
    }

    static func tabPage(_ tab: RootTab) -> String {
        switch tab {
        case .home: return "home"
        case .roam: return "roam"
        case .publish: return "template"
        case .club: return "clubs"
        case .mine: return "me"
        }
    }

    /// Nil only for a `reviewedOnly` key; otherwise the detail page of the first key present, or the row's page.
    private static func request(_ row: Row, query: [String: String]) -> CheinOpenRequest? {
        guard !row.reviewedOnly.contains(where: { !(query[$0] ?? "").isEmpty }) else { return nil }
        for detail in row.details {
            guard let raw = query[detail.key], !raw.isEmpty else { continue }
            // A broken id opens the list, never a detail that then says 找不到.
            guard let id = checked(raw, detail.check) else { break }
            var params: [String: String] = detail.param.map { [$0: id] } ?? [:]
            var complete = true
            for (name, key) in detail.also {
                guard let more = digits(query[key]) else { complete = false; break }
                params[name] = more
            }
            guard complete else { continue }
            return CheinOpenRequest(page: detail.page, params: params.merging(words(row, query)) { id, _ in id })
        }
        var params: [String: String] = [:]
        for (name, key) in row.params {
            guard let id = digits(query[key]) else { return CheinOpenRequest(page: row.fallback ?? home) }
            params[name] = id
        }
        if row.details.isEmpty { params.merge(words(row, query)) { id, _ in id } }
        return CheinOpenRequest(page: row.page, params: params)
    }

    /// The row's known words of this query (`Row.words`).
    private static func words(_ row: Row, _ query: [String: String]) -> [String: String] {
        var found: [String: String] = [:]
        for (key, known) in row.words {
            if let asked = query[key], let word = known[asked] { found[key] = word }
        }
        return found
    }

    /// A play (MP pages/play/index): play-session opens only by its vetted `activityId` or `topicId` (`L19RootParams`).
    /// links-native-1224: shared play links and QR codes open it too, never the old play page.
    /// - Only a registration (`registrationId`, or the older `regId`): L12 participation-detail reads it live
    ///   (`api/registration/info?id=`); no other page opens a registration by its id.
    /// - `inviteCode` is the 同行 invitation the old play page consumed itself (play/index.js:742). It is not the
    ///   team code L10 team-join takes (`api/team/join`). It goes along with its topic (`topicPlay`), and play-session
    ///   joins with it once. A code alone, without a play, opens 首页.
    /// - `topicName` is free text and never a param.
    static func play(_ query: [String: String]) -> CheinOpenRequest {
        if let id = digits(query["activityId"]) { return CheinOpenRequest(page: "play-session", params: ["activityId": id]) }
        if let id = digits(query["topicId"]) { return topicPlay(id, query) }
        if let id = digits(query["registrationId"]) ?? digits(query["regId"]) {
            return CheinOpenRequest(page: "participation-detail", params: ["id": id])
        }
        return CheinOpenRequest(page: home)
    }

    /// club-links-1224: MP pages/club/detail/index. A club by `id` (digits) opens L08 club-detail, which reads only
    /// `id`; the server's role decides what it shows (管理 only for its owner), so `owner` / `tab=manage` grant
    /// nothing. Without an id an owner link (`owner`, `tab=manage`) opens 我的俱乐部, as the old screen's owned-club
    /// list did. Nil: nothing a native page takes (a link keeps the reviewed sheet, a tap opens 首页).
    static func clubDetail(_ query: [String: String]) -> CheinOpenRequest? {
        if let raw = query["id"], !raw.isEmpty {
            guard let id = digits(raw) else { return nil }
            return CheinOpenRequest(page: "club-detail", params: ["id": id])
        }
        if query["owner"] != nil || query["tab"] == "manage" { return CheinOpenRequest(page: "club-mine") }
        return nil
    }

    /// MP pages/play/circle/index forwards to the play of its `topicId` (`PlayCircleLegacyLink`): the same
    /// play-session. Without a topic it is play-circle, which is closed (its row): `gated` opens 漫游.
    /// The rule takes no id check (`ids: []`), so only a digits topic is passed on.
    static func circle(_ query: [String: String]) -> CheinOpenRequest {
        if let id = digits(query["topicId"]) { return topicPlay(id, query) }
        return CheinOpenRequest(page: "play-circle")
    }

    /// links-1226: MP pages/play/poi-challenge/index. L20 poi-challenge reads its place by `poiId`. A link with a photo
    /// that is uploaded already (`photo=`, the map camera) opens the place (L03 poi-detail), whose check-in takes its
    /// own photo: no native page takes one from a link. A link that names no place opens the nearby map, where the old
    /// challenge page's 返回地图 went.
    static func challenge(_ query: [String: String]) -> CheinOpenRequest {
        guard let id = digits(query["poiId"]) else { return CheinOpenRequest(page: "roam-nearby") }
        guard (query["photo"] ?? "").isEmpty else { return CheinOpenRequest(page: "poi-detail", params: ["id": id]) }
        return CheinOpenRequest(page: "poi-challenge", params: ["poiId": id])
    }

    /// links-1226c: a shared place (MP utils/place-share.js) names its node by `poiId`; `id` is the native spelling. The
    /// share of a shop without a node is a link only (`NativeSessionLinkPage.sharedPage`).
    static func place(_ query: [String: String]) -> CheinOpenRequest? {
        guard let id = digits(query["poiId"]) ?? digits(query["id"]) else { return nil }
        return CheinOpenRequest(page: "poi-detail", params: ["id": id])
    }

    /// links-1226c: 圣诞寻树 of one city (MP xmas/city/index.js `?city=`), only a city of the app's catalogue; any other word
    /// opens the city list, as there. Both pages go to 首页 themselves when the season is over.
    static func xmasCity(_ query: [String: String]) -> CheinOpenRequest {
        guard let city = query["city"], xmasCities.contains(city) else { return CheinOpenRequest(page: "journey-xmas") }
        return CheinOpenRequest(page: "journey-xmas-city", params: ["city": city])
    }

    static let xmasCities: Set<String> = {
        let cities: [XmasCity] = XmasHuntCatalogSource.bundled()?.cities ?? []
        return Set(cities.map(\.id))
    }()

    /// links-1226: the settle card a player shares (`pub=1`) is for everybody: the event, else the theme, it names.
    static func sharedSettle(_ query: [String: String]) -> CheinOpenRequest? {
        guard query["pub"] == "1" else { return nil }
        if let id = digits(query["activityId"]) { return CheinOpenRequest(page: "activity-detail", params: ["id": id]) }
        if let id = digits(query["topicId"]) { return CheinOpenRequest(page: "topic-detail", params: ["id": id]) }
        return nil
    }

    /// play-session reads `inviteCode` (`L19PlayEntry`, games-1226), so a play link hands it over. It changes only
    /// together with `inviteCode` in `L19RootParams`.
    static let playSessionReadsInvite = true

    /// The 同行 invitation of a play or circle link: only together with its topic, and only in the form Core's
    /// `PlayCircleLegacyLink` takes (1 to 64 letters, digits, `-`, `_`). Nil without a topic or in any other form.
    static func playInvite(_ query: [String: String]) -> String? {
        guard digits(query["topicId"]) != nil, case .play(_, let code, _) = PlayCircleLegacyLink.resolve(query) else { return nil }
        return code
    }

    /// The play of a topic, with its invitation.
    private static func topicPlay(_ id: String, _ query: [String: String]) -> CheinOpenRequest {
        var params: [String: String] = ["topicId": id]
        if playSessionReadsInvite, let code = playInvite(query) { params["inviteCode"] = code }
        return CheinOpenRequest(page: "play-session", params: params)
    }

    /// links-next-1224: a team code (`chein://team/join?code=`, the mini-program share `pages/team/join/index?code=`,
    /// a scanned team QR code; Core's `TeamInvitationRoute` accepted it) opens 我的队伍 with that code's invitation:
    /// L10 team-join reads `code`, looks the invitation up and shows it in its sheet, where the player joins or not.
    /// The link never joins. Only the form of Core's join-code rule (`TeamInviteQRView.normalizeJoinCode`, the check
    /// the page's live adapter makes) is handed over; a code of any other form opens the join sheet without it.
    /// Without L10's live data (a guest) nil keeps the reviewed invitation sheet, which asks to sign in first.
    static func teamJoin(code: String, gates: Gates) -> CheinOpenRequest? {
        guard gates.teams else { return nil }
        guard let code = TeamInviteQRView.normalizeJoinCode(code) else { return CheinOpenRequest(page: "team-join") }
        return CheinOpenRequest(page: "team-join", params: ["code": code])
    }

    /// links-next-1224: the switches some ways in depend on, as they stand; tests pass their own.
    struct Gates: Equatable {
        var cityStamp: Bool
        var cityCode: Bool
        var passShop: Bool
        /// L10's live data is registered (a signed-in session): team-join can look a code up.
        var teams: Bool

        func isOpen(_ gate: Gate) -> Bool {
            switch gate {
            case .never: return false
            case .cityStamp: return cityStamp
            case .cityCode: return cityCode
            case .passShop: return passShop
            }
        }

        /// Main actor only: the gates and `CheinData` are (the link intake, both scans and the tap router call it there).
        @MainActor static var current: Gates {
            Gates(cityStamp: CheinCityStampGate.isOpen,
                  cityCode: CheinData.resolve(L04CityCodeData.self)?.isOpen == true,
                  passShop: MPCommerceGate.passesSoldOnIOS,
                  teams: CheinData.resolve(L10TeamsData.self) != nil)
        }

        /// Every switch open (or shut): for tests.
        static func all(_ open: Bool) -> Gates { Gates(cityStamp: open, cityCode: open, passShop: open, teams: open) }
    }

    private static func chat(_ id: String) -> CheinOpenRequest {
        guard let id = digits(id) else { return CheinOpenRequest(page: "im-list") }
        return CheinOpenRequest(page: "im-chat", params: ["conversation": id])
    }

    /// The value of a detail key when it is what its page reads; nil otherwise, never free text.
    private static func checked(_ raw: String, _ check: Detail.Check) -> String? {
        switch check {
        case .digits: return digits(raw)
        case .passOrder: return PlatformPassSubscriptionOrder.orderNoAllowed(raw) ? raw : nil
        case .walk: return digits(raw).map { "server:" + $0 }
        }
    }

    /// A positive id written as plain digits ("55"), nil otherwise.
    static func digits(_ raw: String?) -> String? {
        guard let raw, let value = Int64(raw), value > 0, String(value) == raw else { return nil }
        return raw
    }
}

private extension NativeContentTarget.Kind {
    func inboundPathMatches(_ path: String) -> Bool { sourcePath == "/" + path }
}

/// waysin-1226, MP utils/ticket-source.js: the club source of a 带票分享 link, kept until the theme's sign-up builds its
/// order body (`sourceClubId`, `sourceChannelCode`). It is bound to the account that first signs up with it and never
/// used by another one; a second club for the same theme drops the source (MP rule 4: no arbitration, the platform).
/// The server checks the source when the order is paid, so a kept source never decides anything by itself.
final class TopicTicketSourceHandoff: @unchecked Sendable {
    static let shared = TopicTicketSourceHandoff()
    private let lock = NSLock()
    private var kept: [Int: TopicClubShareLink] = [:]
    private var owners: [Int: Int] = [:]
    private var disputed: Set<Int> = []

    func keep(_ link: TopicClubShareLink) {
        lock.lock(); defer { lock.unlock() }
        let topic: Int = link.topicID
        guard !disputed.contains(topic) else { return }
        if let earlier = kept[topic], earlier.sourceClubId != link.sourceClubId {
            kept[topic] = nil
            owners[topic] = nil
            disputed.insert(topic)
            return
        }
        kept[topic] = link
    }

    /// The source of this theme for this account: claimed by the first account that asks, nil for any other.
    func source(topicID: Int, accountID: Int?) -> TopicClubShareLink? {
        lock.lock(); defer { lock.unlock() }
        guard let accountID, accountID > 0, let link = kept[topicID] else { return nil }
        if let owner = owners[topicID] { return owner == accountID ? link : nil }
        owners[topicID] = accountID
        return link
    }
}

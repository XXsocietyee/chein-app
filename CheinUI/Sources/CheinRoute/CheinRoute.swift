import SwiftUI

/// Cross-lane page lookup. Lanes only know their own pages; when a lane is asked for a page it
/// does not own, it shows `CheinRoutedPage`, which asks the app (`CheinApp`) for the owning lane.
@MainActor
public enum CheinRoute {
    public typealias Resolver = @MainActor (_ id: String, _ state: String, _ params: [String: String]) -> AnyView?

    public static var resolver: Resolver?
    /// True when some lane owns `id` (set by the app together with `resolver`).
    nonisolated(unsafe) public static var owns: ((String) -> Bool)?

    /// Set by a frame while it has pushed pages: pops the outer page. A lane whose own stack is
    /// already at its root calls `exitRoute()` from its back action, so the back button on a page
    /// opened from another lane returns to that lane instead of doing nothing.
    ///
    /// QA-349: one exit per owner, newest last. A frame page shown inside a lane (登录 over a post) registers its own
    /// exit above the app frame's; when it is gone, the app frame's exit is in force again. Owners are held weakly,
    /// so an owner that is gone never counts. An owner that updates its exit keeps its place.
    private struct ExitEntry {
        weak var owner: AnyObject?
        let id: ObjectIdentifier
        let token: UInt64
        let action: () -> Void
    }
    nonisolated(unsafe) private static var exits: [ExitEntry] = []
    nonisolated(unsafe) private static var nextToken: UInt64 = 0
    nonisolated(unsafe) private static var revision: UInt64 = 0
    /// Token of the exit in force when `revision` was last bumped.
    nonisolated(unsafe) private static var inForce: UInt64?

    /// Registers (or replaces) `owner`'s exit. A new owner goes on top; an owner already listed keeps its place.
    nonisolated public static func setExit(_ exit: @escaping () -> Void, for owner: AnyObject) {
        nextToken &+= 1
        let entry = ExitEntry(owner: owner, id: ObjectIdentifier(owner), token: nextToken, action: exit)
        prune()
        if let index = exits.firstIndex(where: { $0.owner === owner }) {
            exits[index] = entry
        } else {
            exits.append(entry)
        }
        noteChange()
    }

    /// Drops `owner`'s exit.
    nonisolated public static func removeExit(for owner: AnyObject) {
        let id = ObjectIdentifier(owner)
        exits.removeAll { $0.id == id || $0.owner == nil }
        noteChange()
    }

    /// The exit in force: the newest whose owner still lives.
    nonisolated public static var exit: (() -> Void)? { current?.action }

    /// A delayed action must not pop a replacement frame: changes whenever the exit in force changes.
    nonisolated public static var exitRevision: UInt64 {
        prune()
        return revision
    }

    nonisolated public static var hasExit: Bool { current != nil }

    @discardableResult
    nonisolated public static func exitRoute() -> Bool {
        guard let entry = current else { return false }
        let revision = exitRevision
        DispatchQueue.main.async {
            guard revision == exitRevision, current?.token == entry.token else { return }
            entry.action()
        }
        return true
    }

    /// The exit of the frame below `owner`: the newest live exit that `owner` did not register (a frame page shown
    /// inside a lane leaves the page around it this way when nothing closer can pop it).
    @discardableResult
    nonisolated public static func exitRoute(skipping owner: AnyObject) -> Bool {
        guard let entry = newest(skipping: owner) else { return false }
        DispatchQueue.main.async {
            guard newest(skipping: owner)?.token == entry.token else { return }
            entry.action()
        }
        return true
    }

    nonisolated private static var current: ExitEntry? {
        prune()
        return exits.last
    }

    nonisolated private static func newest(skipping owner: AnyObject) -> ExitEntry? {
        prune()
        return exits.last { $0.owner !== owner }
    }

    /// Forgets exits whose owner is gone.
    nonisolated private static func prune() {
        guard exits.contains(where: { $0.owner == nil }) else { return }
        exits.removeAll { $0.owner == nil }
        noteChange()
    }

    nonisolated private static func noteChange() {
        let top = exits.last?.token
        guard top != inForce else { return }
        inForce = top
        revision &+= 1
    }

    /// `member-profile` is the app's own page (`CheinSessionPage.memberProfilePath`), open from every lane.
    nonisolated public static func canOpen(_ id: String) -> Bool { id == "member-profile" || (owns?(id) ?? false) }

    public static func view(_ id: String, state: String = "normal", params: [String: String] = [:]) -> AnyView? {
        resolver?(id, state, params)
    }
}

/// Only fixed player destinations cross into the session host. Demo IDs and query
/// strings must never select a real order, conversation, participant or project.
public enum CheinSessionPage {
    public static let orders = "subpackageMember/order/order"

    /// QA-175 / owner 12-19 #16 #50: the app's game import (link / QR / package file, 提交审核, 我的提交;
    /// `api/external-game/*`), opened from 导入游戏 in the publish menu and 我的模板.
    public static let externalGameImport = "external-game-import"

    /// QA-259 (owner 12-19 #1): the roam passport 官方活动 tile. The host reads `api/official/active-for-roam`: one open
    /// event opens its detail, otherwise the roam official-task list (MP pages/roam/index.js onPassportPlayTap).
    public static let roamOfficialEvent = "roam-official-event"

    /// QA-175: 导入游戏 is a live page whenever live providers are registered (the session host renders it).
    /// Owner 2026-12-22 (#823): hidden in the App Store build, kept in TestFlight: outside DEBUG it also needs
    /// `CheinCityGames.previewBuild` (the same switch as the city games). Debug builds keep the entry as before.
    public static var gameImportLive: Bool {
        #if DEBUG
        return CheinData.liveFlag
        #else
        return CheinData.liveFlag && CheinCityGames.previewBuild
        #endif
    }

    /// Every way into 发布活动 asks this. Activity tickets are priced in CNY and the server has no currency for them,
    /// so a US account has no way into publish-activity in 1.0.
    public static var activityPublishShown: Bool { CheinRoutePrice.market() != "US" }

    /// Every way into 导入游戏 asks this: the prototype in a sample build, or the live page where `gameImportLive` is on.
    public static var gameImportShown: Bool { CheinData.showsSample("game-import") || gameImportLive }

    /// A club's group chat (`POST api/club/chat`), opened from the club page's 进入频道.
    public static func clubChat(id: String) -> String { "club-chat/\(id)" }

    /// Another member's public profile (MP `pages/userinfo/userinfo?userId=`), opened from a live member row.
    /// `tab`: one of `memberTabs`; any other word is left out and the page opens on its first tab.
    public static func memberProfile(id: String, tab: String? = nil) -> String {
        guard let tab, memberTabs.contains(tab) else { return "member-profile/\(id)" }
        return "member-profile/\(id)/\(tab)"
    }

    /// The tabs of a member's page a link may name (the mini-program's words, MP `resolveInitialTab`), without the first.
    public static let memberTabs: Set<String> = ["achievements", "about"]

    /// The member and the tab of a `memberProfile(id:tab:)` path; nil for any other path.
    public static func member(path: String) -> (id: Int, tab: String?)? {
        let parts: [String] = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 || parts.count == 3, parts[0] == "member-profile",
              let id = Int(parts[1]), id > 0, String(id) == parts[1] else { return nil }
        guard parts.count == 3 else { return (id: id, tab: nil) }
        guard memberTabs.contains(parts[2]) else { return nil }
        return (id: id, tab: parts[2])
    }

    /// `member-profile` with a live member id (`params["id"]`, digits only) and maybe its `tab`, from any lane; nil otherwise.
    public static func memberProfilePath(id: String, params: [String: String]) -> String? {
        guard id == "member-profile", let raw = params["id"], let member = Int(raw), member > 0, String(member) == raw else { return nil }
        return memberProfile(id: raw, tab: params["tab"])
    }

    /// Page ids whose native page reads live data (12-17 data wave). While live providers are registered
    /// (signed in), these no longer open an old screen; guests, previews and CheinHost keep the old mapping.
    public static let nativeWhenLive: Set<String> = [
        "badges", "growth", "leaderboard", "report-list", "report-detail", "complaint", "appeal", "invite", "video-bounty",
        "invoice-list", "invoice-apply", "invoice-detail", "invoice-titles", "invoice-title-edit", "points-history",
        "withdraw-history", "settings", "about", "marketing", "privacy", "legal", "deregister", "market",
        "market-pass", "market-pass-order", "market-membership", "market-library", "market-gift", "pass-reveal",
        "participation-list", "participation-detail", "journey-promo", "journey-xmas", "p3-badge-wall",
        "p3-stamp-album", "p3-stamp-camera", "p3-object-cards", "info-guide", "earnings", "income-detail",
        "earnings-analysis", "template-shelf", "order-list", "order-detail", "refund", "ticket-wallet",
        "coupon-wallet", "coupon-detail", "ticket-detail", "play-circle", "poi-challenge", "home-feed", "topic-list", "activity-list", "official-inbox", "official-mine", "official-organizer",
        "search", "search-results", "search-map", "follow-list", "follow-list-followers", "user-profile-self",
        "address-list", "address-edit", "profile-edit", "crop", "publish-template", "club-workbench", "club-settlement",
        "clubs", "post-feed", "template", "impact-month", "roam", "club-apply", "club-create", "club-enroll",
        "my-teams", "team-join", "im-list", "post-compose", "post-detail", "my-likes", "notify-settings",
        "scan-entry", "square", "official-routes", "roam-nearby", "roam-passport", "roam-history",
        "tools-monthly-recap", "tools-goals", "tools-anniversary", "tools-export", "roam-start", "roam-map",
        "city-stamp", "my-projects", "publish-activity", "topic-pricing-partner", "notifications",
        "club-roles", "club-notify", "club-badges", "publish-topic", "topic-merchant-info", "topic-merchant-apply",
        "club-edit", "club-ai-plan", "club-group-code", "onb-stamp", "impact-memory",
        // The route's own edit detail (`topicId`, the same path as publish-topic); without an id, 我的项目.
        "project-edit",
        // A new template, or one of the author's own read into the form (`id` + `scope=my`).
        "template-editor"
    ]

    /// The page id's own old screen, or nil when its native page reads live data (only for a page opened as
    /// itself — lanes that borrow another id's old screen for a different page keep calling `path(for:)`).
    public static func pathUnlessNative(for id: String) -> String? {
        if CheinData.liveFlag, nativeWhenLive.contains(id) { return nil }
        return path(for: id)
    }

    /// Page id → old (mini-program parity) screen.
    public static func path(for id: String) -> String? {
        switch id {
        case "home-feed", "topic-list": "pages/index/index"
        case "roam", "roam-map": "pages/roam/index"
        case "roam-start": "roam-start"
        case "roam-passport": "roam-passport"
        case "clubs": "pages/talent/list/index"
        case "template", "template-shelf": "pages/template/index"
        case "notifications": "notifications"
        case "notify-settings": "notify-settings"
        case "scan-entry": "scan-entry"
        case "follow-list": "follow-list"
        case "follow-list-followers": "follow-list-followers"
        case "user-profile-self": "user-profile-self"
        case "my-posts": "my-posts"
        case "journey-xmas": "subpackageJourney/pages/xmas/index"
        case "play-circle": "pages/play/circle/index"
        case "poi-challenge": "pages/play/poi-challenge/index"
        case "market", "market-pass": "subpackageMember/market/passes/index"
        case "market-pass-order": "subpackageMember/market/pass-order/index"
        case "market-membership": "subpackageMember/market/membership/index"
        case "market-library": "subpackageMember/market/library/index"
        case "market-gift": "subpackageMember/market/gift/index"
        case "pass-reveal": "subpackagePass/reveal/index"
        case "journey-promo": "subpackageJourney/pages/promo/index"
        case "video-bounty": "subpackageA/pages/video-bounty/index"
        case "post-compose": "post-compose"
        case "activity-list": "pages/activity/list/index"
        case "square", "post-detail", "post-feed": "pages/square/list/index"
        case "my-likes": "pages/mylike/mylike"
        case "search", "search-results": "pages/search2/index"
        case "search-map": "pages/searchmap/index"
        case "official-routes": "subpackageRoam/official-routes/index"
        case "roam-nearby": "subpackageRoam/nearby/index"
        case "roam-history", "impact-memory": "subpackageRoam/history/index"
        case "tools-anniversary": "subpackageTools/anniversary/index"
        case "tools-export": "subpackageTools/exploration-export/index"
        case "tools-goals": "subpackageTools/exploration-goals/index"
        case "tools-monthly-recap", "impact-month": "subpackageTools/monthly-recap/index"
        case "p3-badge-wall", "badges": "subpackageP3/pages/badge-wall/index/index"
        case "p3-object-cards": "subpackageP3/pages/object-cards/index/index"
        case "p3-stamp-album": "subpackageP3/pages/stamp-album/index/index"
        case "p3-stamp-camera", "onb-stamp": "subpackageP3/pages/stamp-camera/index/index"
        case "club-apply": "pages/club/apply/index"
        case "club-create": "pages/club/create/index"
        case "club-workbench": "pages/club/workbench/index"
        case "club-settlement": "pages/club/settlement/index"
        case "team-join": "pages/team/join/index"
        case "my-teams": "subpackageRoam/my-teams/index"
        case "participation-list", "participation-detail": "subpackageMember/mycanyu/mycanyu"
        case "complaint": "subpackageMember/complaint/index"
        case "growth": "subpackageP3/pages/growthcenter/index/index"
        case "leaderboard": "subpackageP3/pages/growthcenter/leaderboard/index"
        case "report-list", "report-detail": "subpackageMember/report-mine/index"
        case "invite": "subpackageMember/myinvite/myinvite"
        case "info-guide": "subpackageA/pages/infomation/infomation"
        case "earnings": "subpackageA/pages/assetcenter/earnings/index"
        case "earnings-analysis": "subpackageA/pages/assetcenter/analysis/index"
        case "income-detail": "subpackageA/pages/assetcenter/income-detail/income-detail"
        case "appeal": "subpackageMember/appeal-mine/index"
        case "club-enroll": "pages/club/enroll/index"
        case "city-stamp": "subpackageRoam/citystamp/index"
        case "im-list": "subpackageB/pages/im/list/index"
        case "order-list", "order-detail", "refund": orders
        case "ticket-wallet", "ticket-detail": "subpackageMember/signup/index"
        case "coupon-wallet", "coupon-detail": "subpackageMember/coupon-wallet/index"
        case "invoice-list", "invoice-detail", "invoice-apply": "subpackageMember/invoice/index"
        case "invoice-titles", "invoice-title-edit": "subpackageMember/invoice-titles/index"
        case "points-history": "subpackageMember/points-history/index"
        case "withdraw-history": "subpackageMember/tixianjilu/tixianjilu"
        case "address-list", "address-edit": "pages/address/address"
        case "settings": "pages/shezhi/shezhi"
        case "profile-edit", "crop": "pages/gerenziliao/gerenziliao"
        case "marketing": "pages/shezhi/marketing/index"
        case "about": "pages/shezhi/about/index"
        case "privacy": "pages/privacy/index"
        case "legal": "pages/agreement/index"
        case "deregister": "pages/deregister/index"
        case "publish-activity": "pages/publish/activity/index"
        case "publish-topic": "pages/publish/topicadd/topicadd"
        case "publish-template": "pages/publish/template-intro/index"
        // QA-160: 切换到商家端 (merchant account, in-app merchant side enabled) opens the session's merchant workbench.
        case "merchant-home": "merchant-home"
        case "my-projects", "project-edit", "template-editor", "topic-pricing", "publish-map",
             "topic-pricing-partner", "topic-merchant-info", "topic-merchant-apply":
            "subpackageA/pages/myproject/index"
        default: nil
        }
    }
}

private enum SessionPageKey: EnvironmentKey {
    static let defaultValue: (@MainActor (String) -> AnyView)? = nil
}

public extension EnvironmentValues {
    var cheinSessionPage: (@MainActor (String) -> AnyView)? {
        get { self[SessionPageKey.self] }
        set { self[SessionPageKey.self] = newValue }
    }
}

/// Whether this build may read the live 活动导演台 at all (the CLUB view of a game session). The app registers it with the
/// director console's provider; nothing registered (previews, CheinHost, tests) reads false.
@MainActor
public protocol CheinDirectorAccess: AnyObject {
    var canReadDirector: Bool { get }
}

/// The one check every way into 活动导演台 and 队伍状态 follows: where it is false there is no entry in the live app.
/// When the request gate admits the CLUB read, it turns true and the entries appear without another change.
public enum CheinDirector {
    @MainActor public static var canRead: Bool { CheinData.resolve(CheinDirectorAccess.self)?.canReadDirector ?? false }
}

/// Drop-in for a lane's "unknown page" branch: renders the owning lane's screen, or `fallback`
/// when no lane owns `id` (previews and unit tests run without the app resolver).
public struct CheinRoutedPage<Fallback: View>: View {
    private let id: String
    private let state: String
    private let params: [String: String]
    private let fallback: Fallback
    @Environment(\.cheinSessionPage) private var sessionPage

    public init(id: String, state: String = "normal", params: [String: String] = [:], @ViewBuilder fallback: () -> Fallback) {
        self.id = id
        self.state = state
        self.params = params
        self.fallback = fallback()
    }

    public var body: some View {
        if let sessionPage, let member = CheinSessionPage.memberProfilePath(id: id, params: params) {
            sessionPage(member).id(member)
        } else if let sessionPage, let path = CheinSessionPage.pathUnlessNative(for: id == "follow-list" && params["tab"] == "1" ? "follow-list-followers" : id) {
            sessionPage(path).id(path)
        } else if let routed = CheinRoute.view(id, state: state, params: params) {
            routed
        } else {
            fallback
        }
    }
}

extension CheinRoutedPage where Fallback == EmptyView {
    public init(id: String, state: String = "normal", params: [String: String] = [:]) {
        self.init(id: id, state: state, params: params) { EmptyView() }
    }
}

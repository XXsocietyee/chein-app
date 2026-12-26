import CheinDesign
import CheinRoute
import L01Frame
import L02Discover
import L03RoamLive
import L04Passport
import L05Journey
import L06Messages
import L07Discord
import L08Clubs
import L09ClubOffice
import L10Teams
import L11Checkout
import L12Passes
import L13Orders
import L14Wallet
import L15Account
import L16Growth
import L17Topics
import L18Publish
import L19Games
import L20Play
import L21Collect
import SwiftUI

/// Which lane owns a page id. Built from every lane's `pages` catalogue (copied from `proto/pages`).
public enum CheinLane: String, CaseIterable, Sendable {
    case frame, discover, roamLive, passport, journey, messages, discord, clubs, clubOffice, teams
    case checkout, passes, orders, wallet, account, growth, topics, publish, games, play, collect

    public var pages: [CheinPageSpec] {
        switch self {
        case .frame: L01Frame.pages
        case .discover: L02Discover.pages
        case .roamLive: L03RoamLive.pages
        case .passport: L04Passport.pages
        case .journey: L05Journey.pages
        case .messages: L06Messages.pages
        case .discord: L07Discord.pages
        case .clubs: L08Clubs.pages
        case .clubOffice: L09ClubOffice.pages
        case .teams: L10Teams.pages
        case .checkout: L11Checkout.pages
        case .passes: L12Passes.pages
        case .orders: L13Orders.pages
        case .wallet: L14Wallet.pages
        case .account: L15Account.pages
        case .growth: L16Growth.pages
        case .topics: L17Topics.pages
        case .publish: L18Publish.pages
        case .games: L19Games.pages
        case .play: L20Play.pages
        case .collect: L21Collect.pages
        }
    }

    public static let owner: [String: CheinLane] = {
        var map: [String: CheinLane] = [:]
        for lane in CheinLane.allCases {
            for page in lane.pages where map[page.id] == nil { map[page.id] = lane }
        }
        return map
    }()

    @MainActor
    func screen(_ id: String, state: String, params: [String: String], lang: CheinLang) -> AnyView {
        switch self {
        case .frame: AnyView(L01FrameShell(page: id, state: state, hosted: true))
        case .discover: AnyView(L02DiscoverScreen(pageID: id, state: state, lang: lang))
        case .roamLive: AnyView(L03RoamLive.screen(id: id, state: state, params: L03RootParams.filter(id, params)))
        case .journey where id == "journey-report": AnyView(L05JourneyFlow(pageID: id, state: state, params: params))
        // batch 28: the live lobby reads its registration (digits only, `L05SeatsAsk`).
        case .journey where id == "journey-seats": AnyView(L05JourneyFlow(pageID: id, state: state, params: L05SeatsAsk.params(params)))
        // journey-settle reads its run's ids (digits only, `L05Frame.rootParams`).
        case .journey where id == "journey-settle": AnyView(L05JourneyFlow(pageID: id, state: state, params: params))
        // 徽章墙 after a check-in: the code of the new badge (`L05RootParams`).
        case .journey where id == "p3-badge-wall": AnyView(L05JourneyFlow(pageID: id, state: state, params: L05RootParams.filter(id, params)))
        case .passport:
            AnyView(L04PassportScreen(
                pageID: id,
                state: state,
                params: L04RootParams.filter(id, params)
            ))
        case .journey: AnyView(L05JourneyFlow(pageID: id, state: state, cityID: params["city"] ?? "sh"))
        case .messages: AnyView(L06MessagesScreen(pageID: id, state: state, params: params))
        case .discord: AnyView(L07DiscordRoot(pageID: id, state: state))
        case .clubs: AnyView(L08Screen(pageID: id, state: state, params: params))
        // Office pages read the ids of their link (club, session, member, check-in), digits only (`L09RootParams`).
        case .clubOffice where L09ClubOffice.readsRouteIDs:
            AnyView(L09ClubOffice.screen(id: id, state: state, params: L09RootParams.filter(id, params)))
        case .clubOffice:
            // 队伍状态 reads the session the director opened; other office pages keep their own link handling.
            AnyView(L09ClubOffice.screen(id: id, state: state, params: id == "club-live-board" ? params.filter { $0.key == "activityId" } : id == "station-codes" ? params.filter { ["sessionId", "activityId"].contains($0.key) } : [:]))
        case .teams: AnyView(L10TeamsRoot(pageID: id, state: state, params: L10RootParams.filter(id, params)))
        case .checkout: AnyView(L11CheckoutRoot(pageID: id, state: state, params: params))
        case .passes: AnyView(L12PassesRoot(pageID: id, state: state, params: params, lang: lang))
        case .orders:
            AnyView(L13OrdersRoot(
                pageID: id,
                state: state,
                params: L13RootParams.filter(id, params)
            ))
        case .wallet: AnyView(L14Screen(pageID: id, state: state, lang: lang, params: L14RootParams.filter(id, params)))
        case .account: AnyView(L15AccountScreen(pageID: id, state: state, params: params, lang: lang))
        case .growth:
            // QA-256: a live profile's 举报 carries the server member id; the report page submits against it.
            AnyView(L16Screen(pageID: id, state: state, param: id == "collection-book" ? params["deck"] ?? params["param"] : params["param"],
                              memberID: id == "report" ? params["memberID"].flatMap { Int($0) } : nil))
        case .topics:
            AnyView(L17TopicsScreen(
                pageID: id,
                state: state,
                params: params
            ))
        case .publish:
            AnyView(L18PublishScreen(
                pageID: id,
                state: state,
                params: L18RootParams.filter(id, params)
            ))
        case .games:
            AnyView(L19GamesRoot(
                pageID: id, state: state,
                cityID: id == "xmas-hunt" ? params["city"] : nil,
                params: L19RootParams.filter(id, params)
            ))
        case .play:
            AnyView(L20PlayHost(
                pageID: id, state: state,
                params: L20RootParams.filter(id, params)
            ))
        case .collect:
            // 收藏品: only the collectible id crosses lanes (sc-item / sc-find).
            AnyView(L21CollectScreen(pageID: id, state: state, params: params.filter { $0.key == "id" }))
        }
    }
}

/// Which push params reach an L03 page from the root router (std-roam-1223): only poi-detail's node id (`id`, or the
/// mini-program's `poiId`), which the live page reads from the server (`L03PlaceDetailData`); without it every place
/// opened from search, the passport or a topic ended on 找不到这个节点.
/// place-card: exactly the keys of `PlaceCardPlace.Key` (the hand-over other areas use, e.g. the search map and
/// meeting points). roam-start (preselects one of the live picks) and official-route (validated by the route reader)
/// keep their `id`.
enum L03RootParams {
    static let placeCardKeys: [String] = [
        PlaceCardPlace.Key.name, PlaceCardPlace.Key.subtitle, PlaceCardPlace.Key.latitude, PlaceCardPlace.Key.longitude,
        PlaceCardPlace.Key.address, PlaceCardPlace.Key.phone, PlaceCardPlace.Key.opening, PlaceCardPlace.Key.photo,
        PlaceCardPlace.Key.meeting, PlaceCardPlace.Key.zone, PlaceCardPlace.Key.poi, PlaceCardPlace.Key.favourited,
        PlaceCardPlace.Key.roam
    ]

    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        let keys: [String]
        switch id {
        // `merchantId`: a shop id from rows that know only the shop (search, `api/merchant/list`); `id` / `poiId` win.
        case "poi-detail": keys = ["id", "poiId", "merchantId"]
        case "place-card": keys = placeCardKeys
        case "roam-start", "official-route": keys = ["id"]
        default: return [:]
        }
        return params.filter { (entry: (key: String, value: String)) -> Bool in keys.contains(entry.key) }
    }
}

/// Which push params reach an L20 page from the root router: play-merchant's `id` (as before) and poi-challenge's
/// `poiId` (std-poi-detail-1223: the place page's challenge card opens the native challenge of that node; without the
/// id the page always said 没有找到这个地点), and free-explore's play scope and node (below). Every other L20 page gets
/// no params.
enum L20RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        let keys: [String]
        switch id {
        case "play-merchant": keys = ["id"]
        case "poi-challenge": keys = ["poiId"]
        // free-explore: the play's scope for 旅程手记 (`L20JourneyReportLink`: activity, topic, registration) and the
        // node for 入场码 (`L20CodeEntry`). Nothing else (lane-back-1224, ui-1).
        case "free-explore": keys = ["activityId", "topicId", "registrationId", "poiId"]
        default: return [:]
        }
        return params.filter { (entry: (key: String, value: String)) -> Bool in keys.contains(entry.key) }
    }
}

/// Which push params reach an L10 page from the root router (links-next-1224): team-join's and my-teams' `code` (a
/// team code: both pages look the invitation up and the player joins in its sheet; the app's link table hands a code
/// over only in the form Core's join-code rule gives, the same check the page's live adapter makes), the topic id
/// of the two 项目 console pages the club office opens (#935; the console also gets the club id club-detail gives it),
/// and params-1226: the team of team-detail and what team-create starts with. Every other L10 page gets no params.
enum L10RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        let keys: [String]
        switch id {
        case "team-join", "my-teams": keys = ["code"]
        case "club-topic-detail": keys = ["topicId", "clubId"]
        case "club-topic-story": keys = ["topicId"]
        // The team a row of another lane opens (附近队伍, an invitation, 群资料), and the size and visibility 创建队伍 starts
        // with; `L10TeamsRoot` reads both names.
        case "team-detail": keys = ["teamId"]
        case "team-create": keys = ["size", "inviteOnly"]
        default: return [:]
        }
        return params.filter { (entry: (key: String, value: String)) -> Bool in keys.contains(entry.key) }
    }
}

/// Which push params reach an L04 page from the root router: citynode-code's `poiId` (as before) and roam-record's
/// `ts` (std-roam-1223: 查看本次记录 at the end of a walk names the record; the live page reads it, `L04RecordData`),
/// and city-stamp's place and kind.
enum L04RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        let keys: [String]
        switch id {
        case "citynode-code": keys = ["poiId"]
        case "roam-record": keys = ["ts"]
        // params-1226: 写一张城市签 after a place challenge: the place's name stands on the stamp, `kind` names the page.
        case "city-stamp": keys = ["kind", "place"]
        default: return [:]
        }
        return params.filter { (entry: (key: String, value: String)) -> Bool in keys.contains(entry.key) }
    }
}

/// links-1226c: the badge 徽章墙 is opened for (`badgeCode`, from the place page's 查看徽章墙), only in the form of the
/// server's codes. The other journey pages with parameters read their own (`L05JourneyFlow.rootParams`).
enum L05RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        guard id == "p3-badge-wall", let code = params["badgeCode"], (1...64).contains(code.utf8.count),
              code.allSatisfy({ isCodeCharacter($0) }) else { return [:] }
        return ["badgeCode": code]
    }

    private static func isCodeCharacter(_ character: Character) -> Bool {
        guard character.isASCII else { return false }
        return character.isLetter || character.isNumber || character == "_" || character == "-"
    }
}

/// Which push params reach an L18 page from the root router: publish-topic's seed (name / color / club-ai-plan
/// desc), and the topic / node / partner ids the live merchant and pricing pages need (wave 3 L18-merchant).
/// play-session's scope from the pushing lane (票夹 开始游戏: the vetted `topicId` / `activityId`). Without it the
/// live play has nothing to read and shows 链接已失效. A `registrationId` (plain digits) comes along only with a scope:
/// the finish page hands it to journey-report for its 同行席位 row, and a shop stop shows its code; it never opens or
/// selects a play. An `inviteCode` (同行) comes along only with a topic; L19 checks its form and tries it once.
enum L19RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        // params-1226: play-nav (samples only) draws the way `tn` names: the shop, the station, the team or the place.
        if id == "play-nav" { return params.filter { (entry: (key: String, value: String)) -> Bool in entry.key == "tn" } }
        guard id == "play-session" else { return [:] }
        let scope = params.filter { (entry: (key: String, value: String)) -> Bool in ["activityId", "topicId"].contains(entry.key) }
        guard !scope.isEmpty else { return [:] }
        var kept = scope.merging(L05SeatsAsk.params(params)) { first, _ in first }
        if scope["topicId"] != nil, scope["activityId"] == nil, let code = params["inviteCode"] { kept["inviteCode"] = code }
        return kept
    }
}

/// The order / ticket id a pushing lane hands to L13 (主页 我的订单 card → order-detail). Without it the detail falls back
/// to the sample order and shows 订单暂不可查看 without a request.
/// links-native-1224: 票夹 opens on the ticket a link names (`focusId`, read by `L13TicketWalletView`; the app's link
/// table hands it over only as digits).
enum L13RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        if id == "ticket-wallet" {
            return params.filter { (entry: (key: String, value: String)) -> Bool in entry.key == "focusId" }
        }
        guard ["ticket-detail", "order-detail", "refund"].contains(id) else { return [:] }
        return params.filter { (entry: (key: String, value: String)) -> Bool in entry.key == "id" }
    }
}

/// params-1226: the ids of an office page (`L09ClubOffice.routeParams`, digits only), and for the roster of one session its
/// date line (`when`), which the club page hands over and club-event-ops shows. No link sends it.
enum L09RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        let ids: [String: String] = L09ClubOffice.routeParams(params)
        guard id == "club-event-ops", let when = params["when"], !when.isEmpty else { return ids }
        return ids.merging(["when": when]) { kept, _ in kept }
    }
}

/// params-1226: which push params reach an L14 page: the order 申请开票 starts with (order-detail › 去申请) and the invoice
/// invoice-detail shows. Without them the form opened with nothing ticked and the invoice with 缺少参数.
enum L14RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        let keys: [String]
        switch id {
        case "invoice-apply": keys = ["order"]
        case "invoice-detail": keys = ["id"]
        default: return [:]
        }
        return params.filter { (entry: (key: String, value: String)) -> Bool in keys.contains(entry.key) }
    }
}

enum L18RootParams {
    static func filter(_ id: String, _ params: [String: String]) -> [String: String] {
        let keys: Set<String>
        switch id {
        // `topicId`: the copy 用这个模板 made on the server opens for editing.
        case "publish-topic": keys = ["name", "color", "desc", "topicId"]
        // 编辑 of one own event; a club page's `id` / `clubId` stay out.
        case "publish-activity": keys = ["activityId"]
        // A live 编辑 / 继续编辑 names its route: `topicId`, or 我的项目's lane id (`live-topic-12`).
        case "project-edit": keys = ["id", "topicId"]
        // 我的模板 › 编辑 (`id` + `scope=my`); a copy (`from`, `copy`) or an imported game (`game`) keeps the app's flow.
        case "template-editor": keys = ["id", "scope", "from", "copy", "game"]
        case "topic-merchant-info", "topic-merchant-apply", "topic-pricing-partner":
            keys = ["topicId", "topic", "id", "nodeId", "node", "toId", "toType", "registrationId"]
        // params-1226: 定价 names its theme (`id` from 我的项目 and the club page, `topicId` from the mini-program link).
        case "topic-pricing": keys = ["id", "topicId"]
        default: keys = []
        }
        return params.filter { (entry: (key: String, value: String)) -> Bool in keys.contains(entry.key) }
    }
}

@MainActor
public enum CheinApp {
    /// True only under `CheinAppRoot(previewPage:)` (CheinHost and #Preview): no live session, fixture pages.
    static var previewHost = false

    private static var installedLang: CheinLang?

    /// Call once at launch (the root view does it for you).
    public static func install(lang: CheinLang = .zh) {
        CheinPerf.launchBegan()
        // PERF-1224: CheinAppRoot.init runs on every parent body pass (scene phase, avatar, open request); the routing
        // closures only depend on `lang`, so re-installing them for the same language is skipped.
        guard installedLang != lang else { return }
        let first = installedLang == nil
        installedLang = lang
        if first {
            // PERF-1224: register the 1.4 MB display-serif face off the main thread instead of on the first serif title.
            // `Font.cheinSerif` reads the face's one-time `static let` registration, so CheinDesign needs no new API.
            Task.detached(priority: .userInitiated) { _ = Font.cheinSerif(12, relativeTo: .body) }
        }
        CheinRoute.owns = { CheinLane.owner[$0] != nil || ["user-profile-self", "follow-list-followers"].contains($0) }
        CheinGameReportEntry.sheet = { pageID, lang in L19GameReport.sheet(pageID: pageID, lang: lang) } // G6
        #if DEBUG
        CheinPhoneLinkSample.form = L01PhoneLinkSampleHost.form
        #endif
        CheinGameReportEntry.canSend = { L19GameReport.sender != nil }
        U3GameChannelEntry.install()
        CheinRoute.resolver = { id, state, params in
            // The frame owns the root tabs; a link to a root tab from inside a lane opens the tab page
            // itself, never a second shell.
            // The own 主页 (我的 › name, QA-586): the account lane's `user-profile`, never a sample person.
            if id == "user-profile-self", let account = CheinLane.owner["user-profile"] {
                return AnyView(account.screen("user-profile", state: "self", params: ["self": "1"], lang: lang).cheinRoleBoundary().cheinPageMarker("user-profile"))
            }
            if id == "follow-list-followers", let account = CheinLane.owner["follow-list"] {
                return AnyView(account.screen("follow-list", state: state, params: ["tab": "1"], lang: lang).cheinRoleBoundary().cheinPageMarker("follow-list"))
            }
            guard let lane = CheinLane.owner[id] else { return nil }
            // studio2-test reads its draft by `draftID` and opens at `chapterID`; the play lane passes no other params.
            if id == "studio2-test" {
                return AnyView(L20PlayHost(pageID: id, state: state, params: params.filter { ["draftID", "chapterID"].contains($0.key) }).cheinRoleBoundary().cheinPageMarker(id))
            }
            // The review host / previews have no notification behind a bare ticket link: they open the entry code itself.
            if CheinApp.previewHost, id == "ticket-detail" {
                return AnyView(lane.screen(id, state: state, params: params, lang: lang).cheinRoleBoundary())
            }
            // Legacy notifications use k1 or omit the ID. Let the user select a ticket.
            if id == "ticket-detail", (params["id"] ?? "").isEmpty || params["id"] == "k1" {
                return AnyView(lane.screen("ticket-wallet", state: "normal", params: [:], lang: lang).cheinRoleBoundary().cheinPageMarker("ticket-wallet"))
            }
            // One badge wall (coordinator 12-25, QA-497): in the live app `badges` is `p3-badge-wall`. The review host keeps
            // both pages for their pictures.
            if id == "badges", CheinData.liveFlag, !CheinApp.previewHost, let wall = CheinLane.owner["p3-badge-wall"] {
                return AnyView(wall.screen("p3-badge-wall", state: "normal", params: params, lang: lang).cheinRoleBoundary().cheinPageMarker("p3-badge-wall"))
            }
            // U10d: every routed page is a role boundary; while it is on screen its role sets the presentation's scheme.
            return AnyView(lane.screen(id, state: state, params: params, lang: lang).cheinRoleBoundary().cheinPageMarker(id))
        }
    }
}

public typealias CheinCurrentAccount = L01CurrentAccount
public typealias CheinLoginForm = L01SignInForm
public typealias CheinAgeDeclinedPage = L01AgeDeclinedPage
public typealias CheinLoginPhoneRegion = L01PhoneRegion
public typealias CheinLoginPassword = L01PasswordOption

/// The whole app: the frame shell (dock, root tabs, first run) with every lane reachable.
public struct CheinAppRoot: View {
    private let page: String
    private let state: String
    private let lang: CheinLang
    private let login: L01LoginPresentation

    private let account: CheinCurrentAccount?
    private let destination: (@MainActor (String) -> AnyView)?
    private let open: CheinOpenRequest?

    public init(page: String = "home", state: String = "normal", lang: CheinLang = .zh,
                account: CheinCurrentAccount?, open: CheinOpenRequest? = nil,
                destination: @escaping @MainActor (String) -> AnyView,
                login: @escaping @MainActor () -> AnyView) {
        self.account = account
        self.open = open
        self.destination = destination
        self.login = .host(login)
        self.page = page
        self.state = state
        self.lang = lang
        CheinApp.install(lang: lang)
    }

    /// Only for the offline review host and previews.
    public init(previewPage: String, state: String = "normal", lang: CheinLang = .zh) {
        self.page = previewPage
        self.state = state
        self.lang = lang
        self.account = nil
        self.open = nil
        self.destination = nil
        self.login = .preview
        CheinApp.previewHost = true
        CheinApp.install(lang: lang)
    }

    public var body: some View {
        if let destination {
            shell
                .cheinCurrentAccount(account)
                .u3PushAskHost(account: account?.id)
                .environment(\.cheinOpenRequest, open)
                .environment(\.cheinSessionPage, { path in
                    AnyView(CheinSessionDestination(path: path, content: destination(path)))
                })
                .l11CheckoutOrders {
                    AnyView(CheinOrdersSheet(destination: destination))
                }
                // O1-1224: warm the 开始漫游 route list once signed in, so the roam start opens on the form; a new
                // account drops the previous account's list first.
                .task(id: account?.id) { L03RoamLive.resetStartPrefetch() }
        } else {
            shell.cheinMessagesPreview(true).l11CheckoutPreview(true)
        }
    }

    private var shell: some View {
        L01FrameShell(page: page, state: state)
            .onAppear {
                CheinPerf.launchInteractive()
                #if canImport(WebKit)
                // O6: WebKit's processes come up after launch settles, not on the first game's tap.
                L19GameWarmup.schedule()
                #endif
            }
            .environment(\.cheinLoginHost, login)
            .modifier(U3SendToChatAppHost())
            .environment(\.cheinLang, lang)
            // U10d (QA-193 / QA-182): the window's scheme follows the role of the page on screen (player dark, merchant
            // light, never the system appearance); sheets and covers apply theirs at `cheinOwnsNavigation()`.
            .cheinRolePresentation(default: .dark)
            .cheinAccentTint()
    }
}

/// QA-257: where an App session page's lane-root back goes. The App host wraps its page in `CheinNavigationRoot`, so
/// with no stack above the page brings its own system bar. FRAME-STACK-29: a page the frame opens (a member 主页 from
/// the feed) is a system push of the frame's stack now, so it has a stack above it and the system back is its one
/// back; this branch is left for a session page shown where no stack is around it. A hand-made back row above that bar stacked two bars, and the row stayed on screen over a chat the
/// profile pushed (发消息). These pages put the lane back in their own system bar instead: one bar, and a pushed
/// chat shows only the system back.
enum CheinSessionChrome {
    static func backInSystemBar(path: String, pushed: Bool, hosted: Bool) -> Bool {
        guard !pushed, !hosted else { return false }
        return path.hasPrefix(CheinSessionPage.memberProfile(id: "")) || path.hasPrefix(CheinSessionPage.clubChat(id: ""))
    }

    static var leading: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }
}

private struct CheinSessionDestination: View {
    let path: String
    let content: AnyView
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.cheinStackHost) private var host

    var body: some View {
        Group {
            if hasBack, CheinSessionChrome.backInSystemBar(path: path, pushed: pushed, hosted: host != nil) {
                // One stack, one bar: the App host's own `CheinNavigationRoot` joins this stack instead of nesting one.
                CheinNavigationRoot {
                    content
                        .environment(\.cheinLocalBack, nil)
                        .toolbar {
                            ToolbarItem(placement: CheinSessionChrome.leading) { CheinBackButton { goBack() } }
                        }
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    // A pushed App page keeps its system bar (title + back + swipe-back); popping it trims the lane path.
                    if !pushed, hasBack {
                        CheinBackButton { goBack() }
                    }
                    content.environment(\.cheinLocalBack, nil)
                }
            }
        }
        .cheinContentOwnsSystemBar(pushed)
        .cheinRoleBoundary()
    }

    private var hasBack: Bool { localBack != nil || CheinRoute.hasExit }

    @MainActor private func goBack() {
        if let localBack {
            localBack()
        } else {
            _ = CheinRoute.exitRoute()
        }
    }
}

/// 查看我的订单 from a closed checkout: a kit sheet (`CheinSheetRoot`), title 我的订单 in its bar and the system Close
/// leading. The order list below sets the same title in the same bar, so the sheet shows one bar and one title, and
/// no loose back chevron over the list.
private struct CheinOrdersSheet: View {
    let destination: @MainActor (String) -> AnyView
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinSheetRoot {
            destination(CheinSessionPage.orders)
                .cheinSheetBar(CheinCopy(zh: "我的订单", en: "My orders").text(lang)) { dismiss() }
        }
    }
}

#Preview("App") {
    CheinAppRoot(previewPage: "home")
}

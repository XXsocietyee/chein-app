import CheinRoute
import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

enum L08DetailSheet: Identifiable {
    case settings
    case welcomeNote
    case applyJoin
    case welcome
    case postMenu(String)
    case history
    case editPost(String)
    case sort
    case scan
    case openSession
    case publish
    case coop
    case poster
    case photo(save: Bool)
    case projectTools
    case sessionTools
    case eventMenu(String)
    case createTheme
    case repost(String)
    case holdPost(String)
    case holdEvent(String)
    case photoMore
    /// N2: sheet 选择场次 before `club-director`.
    case directorPick

    var id: String {
        switch self {
        case .settings: return "settings"
        case .welcomeNote: return "welcomeNote"
        case .applyJoin: return "applyJoin"
        case .welcome: return "welcome"
        case .postMenu(let id): return "post-\(id)"
        case .history: return "history"
        case .editPost(let id): return "edit-\(id)"
        case .sort: return "sort"
        case .scan: return "scan"
        case .openSession: return "openSession"
        case .publish: return "publish"
        case .coop: return "coop"
        case .poster: return "poster"
        case .photo(let save): return save ? "photo-save" : "photo-view"
        case .projectTools: return "projectTools"
        case .sessionTools: return "sessionTools"
        case .eventMenu(let id): return "event-\(id)"
        case .createTheme: return "createTheme"
        case .repost(let id): return "repost-\(id)"
        case .holdPost(let id): return "hold-post-\(id)"
        case .holdEvent(let id): return "hold-event-\(id)"
        case .photoMore: return "photoMore"
        case .directorPick: return "directorPick"
        }
    }

    /// Short info sheets and menus are C; the rest hold forms or long content and are D.
    var kind: CheinPresentationKind {
        if case .welcome = self { return .medium }
        return isMenu ? .medium : .tall
    }

    var isMenu: Bool {
        switch self {
        case .postMenu, .eventMenu, .repost, .projectTools, .sessionTools, .holdPost, .holdEvent, .photoMore, .directorPick:
            return true
        default:
            return false
        }
    }
}

private struct L08ScrollOffset: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct ClubDetailPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l08Root) private var isRoot

    let state: String
    @State private var roleState: String
    @State private var tab: Int
    @State private var posts: [L08Post]
    @State private var postsFailed: Bool
    @State private var eventsHidden: Bool
    @State private var sortIndex: Int
    @State private var welcomeOverride: String?
    @State private var welcomeDraft = ""
    @State private var sheetPile: [L08DetailSheet] = []
    @State private var reporting: L08Person?
    @State private var reportingTarget: L08ReportAsk?
    @State private var viewerPath = ""
    @State private var holdLock = false
    @State private var holdPulse = 0
    /// 分享出去的邀请页: the invite card (club-event) as a modal sheet (owner 12-19: invitations are never pages).
    @State private var inviteShown = false
    /// 进入频道 is asking for the club's conversation.
    @State private var channelOpening = false
    @State private var inviteNext: (page: String, state: String, params: [String: String])?
    /// QA-185: a page chosen in a sheet (俱乐部设置 · 查看客户 / 报名名册 …) opens only after the sheet is gone, so it
    /// never lands behind the sheet.
    @State private var afterSheet: (() -> Void)?

    private var sheet: L08DetailSheet? {
        get { sheetPile.last }
        nonmutating set {
            if let newValue {
                guard sheetPile.last?.id != newValue.id else { return }
                sheetPile.append(newValue)
            } else {
                sheetPile.removeAll()
            }
        }
    }

    /// QA-185: closes the sheet first, then pushes the page (system pattern: dismiss, then navigate).
    private func goAfterSheet(_ page: String, state: String = "normal", params: [String: String] = [:]) {
        guard !sheetPile.isEmpty else {
            go(page, state: state, params: params)
            return
        }
        afterSheet = { go(page, state: state, params: params) }
        sheet = nil
    }

    /// QA-390: a menu row that closes its sheet acts only after the sheet is gone. The system drops, without a word, a
    /// dialog or sheet that is presented while another one is still closing (举报, 退出俱乐部, 拉黑作者, 分享).
    private func afterClosing(_ items: [L08DtMenuItem]) -> [L08DtMenuItem] {
        items.map { (item: L08DtMenuItem) -> L08DtMenuItem in
            guard item.closes else { return item }
            return L08DtMenuItem(title: item.title, symbol: item.symbol, destructive: item.destructive, haptic: item.haptic) {
                afterSheet = item.run
            }
        }
    }

    private func popSheet() {
        if !sheetPile.isEmpty { sheetPile.removeLast() }
    }

    /// A live 活动 row is a club theme (`api/club/topics`), not an event: `activity/info` answers 活动不存在 for its id
    /// (QA-372). MP detail `goTopic` sends a manager to the project page instead, but `club-topic-detail` has no live
    /// read yet, so everyone gets the theme page.
    private func openTheme(_ id: String) {
        let route = L08ManageLive.themeRoute(id: id, clubID: club.id, live: live != nil)
        go(route.page, params: route.params)
    }

    /// A manager's 项目 row: the project console (`club-topic-detail`) with the club id; L10 draws the live console where
    /// its reader is available and the theme page otherwise. Samples keep the sample console.
    private func openProject(_ id: String) {
        // A live manager gets the theme console (L10 opens it where its reader is live, else this same theme page).
        let route = live != nil && role.manage ? L08ManageLive.consoleRoute(id: id, clubID: club.id)
            : L08ManageLive.projectRoute(id: id, clubID: club.id, live: live != nil)
        go(route.page, params: route.params)
    }

    /// Opens a page the way the prototype's `data-push` does: this lane's pages through the session (with their
    /// state), every other lane's page through `CheinRoutedPage` with the prototype's params.
    private func go(_ page: String, state: String = "normal", params: [String: String] = [:]) {
        let id = CheinLink.to(page)
        if L08DtLane.pages.contains(id) {
            if id == "club-notify" { L08OpLaunch.activity = params["activityId"] != nil }
            if id == "club-notify" || id == "club-roles" {
                // Only a real (numeric) session id scopes the live page; prototype ids like "a1" stay club-wide.
                L08OpLaunch.activityID = params["activityId"].flatMap { (raw: String) -> Int? in Int(raw) }
                    .flatMap { (value: Int) -> String? in value > 0 ? String(value) : nil }
            }
            if id == "club-group-code" && params["name"] == nil { L08OpLaunch.codeName = nil }
            if id == "club-badges" { L08OpLaunch.clubName = live == nil ? nil : club.name }
            if id == "club-group-code" {
                // Live: the theme (and session, when the opener has one) the code is for (L08ClubAdminData).
                L08AdminLaunch.topicID = params["topicId"]
                L08AdminLaunch.activityID = params["activityId"]
            }
            // Live pages need the club they belong to; previews ignore it.
            session.open(id, state: state, clubID: live == nil ? nil : (params["id"] ?? params["clubId"] ?? club.id))
        } else {
            pushToken += 1
            pushed = L08DtPush(page: id, state: state, params: params, token: pushToken)
        }
    }

    /// Live: the club's group chat (members only; `api/club/chat` may create the group, so a guest is not sent there).
    private func openChannel() {
        guard let live else {
            go("channel", params: ["sel": L08DtLane.channel(for: club.id), "from": "club"])
            return
        }
        guard role.joined else {
            session.say(CheinCopy(zh: "加入后可进入频道", en: "Join to open the channel"))
            return
        }
        // The club's conversation first, then the approved channel-chat (not the old club chat). No id: nothing opens.
        guard !channelOpening, let data = liveData else { return }
        channelOpening = true
        let clubID = live.clubID
        Task { @MainActor in
            let conversation: Int? = await data.clubConversationID(clubID: clubID)
            channelOpening = false
            guard let conversation, conversation > 0 else {
                session.say(CheinCopy(zh: "群聊暂时无法打开", en: "Can't open the group chat"))
                return
            }
            pushToken += 1
            pushed = L08DtPush(page: "channel-chat", state: "normal",
                               params: ["conversation": String(conversation), "kind": "group"], token: pushToken)
        }
    }

    /// A.busy: the pressed control shows a spinner for `ms`, then `then` runs.
    private func busy(_ key: String, ms: Int, then: @escaping @MainActor () -> Void) {
        guard busyKey == nil else { return }
        busyKey = key
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(ms))
            busyKey = nil
            then()
        }
    }

    private var clubParams: [String: String] { ["clubId": club.id] }

    /// Live: 俱乐部勋章 only while the app's badge gate is open for this club; samples always show it.
    private var badgesShown: Bool {
        guard let live else { return true }
        return CheinData.resolve(L08ClubsData.self)?.badgesOpen(clubID: live.clubID) ?? false
    }

    /// `cl.cover || A.img('club_cover_default.jpg')`, `cl.logo || A.img('d_logo.png')`.
    private var coverPath: String { club.cover.isEmpty ? "clubs-a/club_cover_default.jpg" : club.cover }
    private var logoPath: String { club.logo.isEmpty ? "clubs-a/d_logo.png" : club.logo }

    private func profile(_ name: CheinCopy) {
        // Live: friend-profile by name finds nobody (没有找到这位玩家); open the member's own page when the roster has them.
        if live != nil {
            if let person = rosterMember(name) {
                pushToken += 1
                pushed = L08DtPush(page: "member-profile", state: "normal", params: ["id": person.id], token: pushToken)
            }
            return
        }
        go("friend-profile", params: ["name": name.zh])
    }

    /// The roster row with this name and a real member id; the live roster is read for members only.
    private func rosterMember(_ name: CheinCopy) -> L08Person? {
        peopleRows.first(where: { (row: L08Person) -> Bool in row.name.zh == name.zh && Int(row.id).map({ $0 > 0 }) == true })
    }

    /// 主理人 opens the leader's own page. Live without a roster row there is no page to open: a plain fact.
    private var leaderTap: (() -> Void)? {
        if live != nil, rosterMember(club.leader) == nil { return nil }
        return { profile(club.leader) }
    }

    private func profile(of person: L08Person) {
        guard live != nil, Int(person.id).map({ $0 > 0 }) == true else { return profile(person.name) }
        pushToken += 1
        pushed = L08DtPush(page: "member-profile", state: "normal", params: ["id": person.id], token: pushToken)
    }

    /// QA-257: the post avatar and the author name open the same profile.
    private func profile(ofAuthor post: L08Post) {
        if let id = L08PostAuthor.memberID(of: post, live: live != nil) {
            profile(of: L08Person(id: id, name: post.author, role: "member", level: 0, joined: CheinCopy(zh: "", en: "")))
        } else {
            profile(post.author)
        }
    }

    private func holdingPost(_ id: String) -> Bool {
        sheetPile.contains { item in
            if case .holdPost(let held) = item { return held == id }
            return false
        }
    }

    private func holdingEvent(_ id: String) -> Bool {
        sheetPile.contains { item in
            if case .holdEvent(let held) = item { return held == id }
            return false
        }
    }
    @State private var applyText = ""
    @State private var applyTried = false
    @State private var editBuffer = ""
    @State private var commentDraft = ""
    @State private var openComments: Set<String> = []
    /// Live comments and the live club post composer (L08PostTalk.swift).
    @StateObject private var talk = L08PostTalkModel()
    @State private var composing = false
    private var talkClub: String { live?.clubID ?? club.id }
    @State private var folds: Set<String> = []
    @State private var merchantQuery = ""
    @State private var publicClub = true
    @State private var merchantOpen = true
    @State private var membersPost = true
    @State private var noticeHidden = false
    @State private var followed: Set<String> = []
    @State private var expanded: Set<String> = []
    @State private var joinHidden = false
    @State private var lastScroll: CGFloat = 0
    @State private var leadApplied = false
    @State private var leadBusy = false
    @State private var themeName = ""
    @State private var themeFont = 0
    @State private var themeColor = 0
    @State private var posterStyle = 0
    @State private var sealTaps = 0
    #if canImport(UIKit)
    @State private var posterImage: UIImage?
    #endif
    @State private var joinPhase = 0
    @State private var reposted: Set<String> = []
    /// Live like / repost / follow in flight and follows confirmed this visit (L08PostActions).
    @State private var postActs = L08PostActsState()
    /// Live edit / pin / delete: the one write waiting for the server (L08PostActions).
    @State private var postManage = L08PostManageState()
    /// The live post 编辑历史 is open for, and the text the live edit sheet started from.
    @State private var historyPostID: String?
    @State private var editBase = ""
    @State private var highlight: String?
    @State private var flashing: String?
    @State private var burst: String?
    @State private var joinSuccess = 0
    /// Live joins / leaves on this page; `club` is the read from when the page opened.
    @State private var memberShift = 0
    @State private var tabTaps = 0
    @State private var boardToken = 0
    /// QA-243: the live 本团贡献榜 (`api/club/leaderboard`); nil until the first read for this club and sort.
    @State private var liveBoard: CheinLoad<[L08LiveBoardRow]>?
    @State private var scrollTarget: String?
    @State private var posterSaving = false
    @State private var pushed: L08DtPush?
    @State private var channelAdmin = false
    @State private var channelAdminNext: (() -> Void)?
    @State private var pushToken = 0
    @State private var busyKey: String?
    @State private var postsRetrying = false
    /// 管理 tab state gap: `manage-error` retries into the loaded pane; `admin-removed` notice can be dismissed.
    @State private var manageRetrying = false
    @State private var manageRecovered = false
    @State private var removedAcked = false
    /// The game topic whose sessions sheet 选择场次 lists (N2).
    @State private var directorTopic = "a3"
    /// Live: the sessions of `directorTopic` (nil until read), the theme being read, and the club's game themes.
    @State private var directorSessions: CheinLoad<[L08DirectorSession]>?
    @State private var directorBusy: String?
    /// 选择场次 is open for 现场名册与核销 (else for 活动导演台), with the sessions of these themes.
    @State private var picksRoster = false
    @State private var rosterTopics: [String] = []
    /// 现场名册与核销: a theme could not be read while others have sessions (部分场次加载失败 with 重试).
    @State private var rosterPartlyFailed = false
    /// The theme of the project card whose 场次工具 is open.
    @State private var toolsTopic = ""
    @State private var gameTopics: Set<String>?
    /// Live 成员与活动概况 numbers: each pull to refresh reads them again (`L08ClubNumbers.swift`).
    @State private var numbersPull = 0

    private let club: L08Club
    /// Live mode (`L08ClubsData` registered): real members / events and writes through the provider. Nil = fixtures.
    private let live: L08DetailLive?
    /// Live `error`: reads the club again (加载失败 + 重试). Nil in the review host, which keeps its 返回.
    private var onRetry: (() -> Void)?
    /// Live: the open tab goes back to `L08LiveClubDetail`, which hands it in again when a pull rebuilds the page.
    private var onTab: ((Int) -> Void)?
    /// Live: pull to refresh on the page's own list (not on the page's frame, so no sheet inherits it).
    private var onRefresh: (() async -> Void)?
    private var liveData: L08ClubsData? { live == nil ? nil : CheinData.resolve(L08ClubsData.self) }
    @ObservedObject private var blocked = CheinBlocked.shared

    /// Live club: `state` is the viewer's role state from the server; posts are the club's real posts.
    init(state: String, club: L08Club, posts: [L08Post], postsFailed: Bool, live: L08DetailLive,
         initialTab: Int? = nil, onTab: ((Int) -> Void)? = nil, onRefresh: (() async -> Void)? = nil) {
        self.state = state
        self.club = club
        self.live = live
        self.onTab = onTab
        self.onRefresh = onRefresh
        let role = L08Role(state: state)
        _roleState = State(initialValue: state)
        _tab = State(initialValue: initialTab ?? role.defaultTab)
        _posts = State(initialValue: posts)
        _postsFailed = State(initialValue: postsFailed)
        _eventsHidden = State(initialValue: live.events.isEmpty)
        _sortIndex = State(initialValue: 0)
    }

    init(state: String, clubID: String? = nil, onRetry: (() -> Void)? = nil) {
        self.onRetry = onRetry
        let selected = L08Data.club(id: clubID, state: state)
        self.state = selected == nil ? "gone" : state
        club = selected ?? L08Data.bund  // The terminal "gone" screen never displays club data.
        live = nil
        let role = L08Role(state: state)
        _roleState = State(initialValue: state)
        _tab = State(initialValue: role.defaultTab)
        _posts = State(initialValue: L08Data.posts())
        _postsFailed = State(initialValue: state == "posts-error")
        _eventsHidden = State(initialValue: state == "events-empty" || state == "manage-empty" || state == "owner-publish")
        _sortIndex = State(initialValue: 0)
    }

    private var welcomeText: String { welcomeOverride ?? club.welcome.text(lang) }

    /// Live events / members replace the fixtures; previews keep the prototype rows.
    private var eventRows: [L08Event] { live?.events ?? L08Data.events }
    private var peopleRows: [L08Person] { live?.people ?? L08Data.people }
    /// Owner stats have no live reader in this lane yet: show an em dash rather than sample numbers.
    private func statText(_ sample: String) -> String { live == nil ? sample : "—" }
    private func statHint(_ sample: CheinCopy, _ unknown: CheinCopy) -> CheinCopy { live == nil ? sample : unknown }
    /// Settings-sheet sample values (客户数 / 角色数 / 分润) have no live reader either: live rows show no value.
    private func sampleValue(_ sample: String) -> String? { live == nil ? sample : nil }
    /// 入会申请 badge: the prototype's 3 in fixtures; live shows the server's pending count (none when 0 / unknown).
    private var joinRequestBadge: String? {
        if state == "manage-empty" { return nil }
        guard live != nil else { return "3" }
        return club.pending > 0 ? String(club.pending) : nil
    }

    private var role: L08Role { L08Role(state: roleState) }
    private var terminal: Bool {
        ["loading", "error", "signed-out", "gone", "dissolved"].contains(state)
    }

    var body: some View {
        Group {
            switch state {
            case "loading":
                loading
            case "error":
                if let onRetry {
                    L08DtStateBox(
                        symbol: "exclamationmark.triangle.fill",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        primary: L08Strings.retry,
                        onPrimary: onRetry
                    )
                } else {
                    L08DtStateBox(
                        symbol: "exclamationmark.triangle.fill",
                        title: CheinCopy(zh: "俱乐部没能打开", en: "Couldn't open the club"),
                        detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later."),
                        primary: L08Strings.back,
                        onPrimary: { session.back() }
                    )
                }
            case "signed-out":
                signInCard
            case "gone":
                // detail.js `gone`: 看看其他俱乐部 (data-tab="clubs"), not back.
                L08DtStateBox(
                    symbol: "exclamationmark.triangle.fill",
                    title: CheinCopy(zh: "分享链接已失效", en: "Share link has expired"),
                    detail: CheinCopy(zh: "俱乐部已解散或分享已过期", en: "Club disbanded or share link expired"),
                    primary: CheinCopy(zh: "看看其他俱乐部", en: "See other clubs"),
                    onPrimary: { go("clubs") }
                )
            case "dissolved":
                dissolved
            case "normal", "guest", "guest-review", "pending", "rejected", "owner", "admin", "posts-empty", "posts-error", "events-empty", "offline",
                 "manage-loading", "manage-empty", "manage-error", "manage-offline", "admin-removed":
                content
            default:
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
        .navigationDestination(item: $pushed) { push in
            L08DtPushedPage(push: push)
        }
        .sheet(isPresented: $channelAdmin, onDismiss: {
            let next = channelAdminNext
            channelAdminNext = nil
            next?()
        }) {
            L08ChannelAdminSheet(rows: channelAdminRows) { next in
                channelAdminNext = next
                channelAdmin = false
            }
        }
        .sheet(isPresented: $inviteShown, onDismiss: {
            guard let next = inviteNext else { return }
            inviteNext = nil
            go(next.page, state: next.state, params: next.params)
        }) {
            NavigationStack {
                ClubEventPage(
                    state: "normal",
                    clubID: live?.clubID,
                    // The club's event rows are topics: the next meetup goes by its topic id. With no next meetup the
                    // card opens with no id and says 活动不存在 (QA-423), never another event.
                    params: nextMeetup.map { (event: L08Event) -> [String: String] in ["topicId": event.id] } ?? [:],
                    onClose: { inviteShown = false },
                    onNavigate: { page, state, params in
                        // 打开俱乐部 lands on this club: just close the card.
                        if page != "club-detail" { inviteNext = (page, state, params) }
                        inviteShown = false
                    }
                )
            }
            .environmentObject(session)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CheinPaper.ground)
        }
        .cheinHaptic(.medium, trigger: holdPulse)
        .modifier(L08DetailSheetStack(pile: $sheetPile, depth: 0, onDismiss: {
            let next = afterSheet
            afterSheet = nil
            next?()
        }, isDirty: { holdsDraft($0) }) { AnyView(sheetBody($0)) })
        .l08ReportReason($reporting, lang: lang) { person, reason in reportMember(person, reason: reason) }
        .l08ReportReason($reportingTarget, title: \.title, lang: lang) { ask, reason in liveReport(ask.target, note: reason) }
        .l08PostComposer(isPresented: $composing, clubID: talkClub, session: session, reload: { retryPosts() })
    }

    private var signInCard: some View {
        ScrollView {
            L08DtStateBox(
                symbol: "person.fill",
                title: CheinCopy(zh: "登录后查看俱乐部", en: "Sign in to view clubs"),
                detail: L08Strings.signInDetail,
                primary: CheinCopy(zh: "登录", en: "Sign in"),
                onPrimary: { session.open(CheinLink.to("login")) }
            )
        }
        // Keep the prototype's navigation row even when a root preview has no back destination.
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 0) {
                if !isRoot || CheinRoute.hasExit {
                    L08Back { session.back() }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinRadius.xs)
            .frame(height: CheinHit.minimum)
        }
        .background { CheinPaper.ground }
    }

    /// `ui.skeleton('detail')` pulled up under the clear header: a 260 pt cover block, then a title bar (70 %),
    /// a meta bar (50 %) and two 120 pt cards, all breathing.
    private var loading: some View {
        L08DetailSkeleton()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(edges: .top)
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        .overlay(alignment: .topLeading) {
            if !isRoot || CheinRoute.hasExit { L08Back { session.back() } }
        }
    }

    private var dissolved: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                L08Photo(path: "club_apply_hero.jpg")
                .grayscale(1)
                .brightness(-0.4)
                .overlay { L08Pic.coverScrim }
                .frame(maxWidth: .infinity)
                .frame(height: L08Pic.coverHeight)
                .clipped()
                .accessibilityElement()
                .accessibilityLabel(Text(CheinCopy(zh: "俱乐部封面（已解散）", en: "Club cover (disbanded)").text(lang)))
                if !isRoot || CheinRoute.hasExit { L08Back { session.back() } }
            }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08StateBox(
                    symbol: "info.circle",
                    title: CheinCopy(zh: "外滩夜行俱乐部 已解散", en: "Bund Night Walk Club disbanded"),
                    detail: CheinCopy(
                        zh: "主理人在 12 月 8 日解散了这个俱乐部。历史帖文和活动记录仍可查看，频道已变为只读。",
                        en: "The host disbanded this club on Dec 8. Past posts and event history are still viewable, and channels are now read-only."
                    )
                )
                VStack(spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "查看只读频道", en: "View read-only channel").text(lang), kind: .secondary) {
                        go("channel-chat", params: ["id": "c1"])
                    }
                    CheinButton(CheinCopy(zh: "发现其他俱乐部", en: "Discover other clubs").text(lang), kind: .secondary) {
                        go("clubs")
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, -CheinSpace.sectionTop)
            .l08DtStagger(0, step: 0)
        }
    }

    private var content: some View {
        ZStack(alignment: .top) {
            contentList.ignoresSafeArea(.container, edges: .top)
            // The cover extends under the status bar. Keep navigation and the offline notice in the safe area.
            HStack(spacing: CheinRadius.xs) {
                if !isRoot || CheinRoute.hasExit {
                    L08Back { session.back() }
                        .background(.ultraThinMaterial, in: Circle())
                }
                if state == "offline", !typeSize.isAccessibilitySize {
                    offlineBanner
                } else {
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var contentList: some View {
        ScrollViewReader { proxy in
        List {
            Section { hero.listRowSeparator(.hidden) }
            Section { tabs.listRowSeparator(.hidden) }
            if role.manage {
                Section { managerBar.listRowSeparator(.hidden) }
            }
            Section { pane.listRowSeparator(.hidden) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .listRowSeparator(.hidden)
        .background(CheinPaper.ground)
        .l08Refreshable(L08ClubNumbersHook.refresh(onRefresh) { numbersPull &+= 1 })
        .onChange(of: tab) { _, next in onTab?(next) }
        .coordinateSpace(name: "club-detail")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ZStack {
                if tab == 2 && !role.joined && !joinHidden {
                    // The bar carries its own fade, so nothing stays behind when it slides away.
                    joinBar
                        .cheinBottomFade()
                        // The glass of a menu lets the white button through (QA-475); the page keeps its place.
                        .opacity(menuShown ? 0 : 1)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(CheinMotion.push, value: joinHidden)
            .animation(CheinMotion.push, value: menuShown)
            .animation(CheinMotion.push, value: tab)
        }
        .onPreferenceChange(L08ScrollOffset.self) { y in
            let scrollingDown = y < lastScroll - CheinRadius.xs / 2
            if tab == 2 && !role.joined {
                if scrollingDown && y < -(CheinSpace.rowHeight + CheinSpace.fieldHeight) {
                    joinHidden = true
                } else if y > lastScroll + CheinRadius.xs / 2 {
                    joinHidden = false
                }
            } else {
                joinHidden = false
            }
            lastScroll = y
        }
        .onChange(of: highlight) { _, id in
            guard let id, tab == 0 else { return }
            Task { @MainActor in
                withAnimation(CheinMotion.push) {
                    proxy.scrollTo(id, anchor: .center)
                }
                flashing = id
                try? await Task.sleep(for: .milliseconds(200))
                withAnimation(CheinMotion.sheet.speed(0.25)) {
                    flashing = nil
                }
                highlight = nil
            }
        }
        .onChange(of: scrollTarget) { _, id in
            guard let id else { return }
            Task { @MainActor in
                withAnimation(CheinMotion.push) {
                    proxy.scrollTo(id, anchor: .top)
                }
                scrollTarget = nil
            }
        }
        .cheinHaptic(.selection, trigger: tabTaps)
        .cheinHaptic(.success, trigger: joinSuccess)
        }
    }

    /// `ui.offline()`: `.banner.err` — wifi-off glyph and 13 pt copy on a red 14 % tint, 12 pt corners.
    private var offlineBanner: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead, weight: .semibold))
            L08Text(copy: L08Strings.offline, style: .footnote, color: CheinColor.destructive)
            Spacer(minLength: 0)
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, 14)
        .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                viewerPath = coverPath
                sheet = .photo(save: false)
            } label: {
                L08Photo(path: coverPath)
                    .overlay { L08Pic.coverScrim }
                    .frame(maxWidth: .infinity)
                    .frame(height: L08Pic.coverHeight)
                    .clipped()
            }
            .buttonStyle(L08PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "\(club.name.zh) 封面", en: "\(club.name.en) cover").text(lang)))
            .background(
                GeometryReader { geo in
                    CheinPaper.ground.preference(
                        key: L08ScrollOffset.self,
                        value: geo.frame(in: .named("club-detail")).minY
                    )
                }
            )
            VStack(alignment: .leading, spacing: CheinRadius.s / 2) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Button {
                    viewerPath = logoPath
                    sheet = .photo(save: false)
                } label: {
                    L08Thumb(path: logoPath, width: L08Pic.logoSide, height: L08Pic.logoSide, radius: CheinRadius.m)
                        .overlay {
                            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                                .stroke(CheinPaper.onPrimary, lineWidth: 2)
                        }
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(club.name.text(lang)))
                if typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                } else {
                    L08Text(copy: club.name, style: .title3, weight: .bold)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Accessibility sizes: the icon buttons stand in their own row under 进入频道 (see `headerIcons`).
                if !typeSize.isAccessibilitySize {
                    headerIcons(large: false)
                }
            }
            .padding(.top, -CheinRadius.sheet)
            .padding(.bottom, CheinRadius.s / 2)
            if typeSize.isAccessibilitySize {
                L08Text(copy: club.name, style: .title3, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if state == "offline" { offlineBanner }
            }
            HStack(spacing: CheinRadius.s / 2) {
                Image(systemName: "person.2")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                L08Text(
                    copy: CheinCopy(
                        zh: "\(club.type.zh) · \(memberCount) 名成员",
                        en: "\(club.type.en) · \(memberCount) \(memberCount == 1 ? "member" : "members")"
                    ),
                    style: .footnote,
                    color: CheinPaper.ink2
                )
            }
            if typeSize.isAccessibilitySize {
                // Point 6: at accessibility sizes 进入频道 takes its own full row and the icon buttons the row below,
                // each with its own circle; nothing shares a line with them.
                policyLine
                if live == nil || role.joined {
                    channelButton(fullWidth: true)
                }
                HStack(spacing: CheinRadius.s) {
                    headerIcons(large: true)
                }
            } else {
            HStack(spacing: CheinRadius.s / 2) {
                policyLine
                Spacer(minLength: CheinRadius.s)
                // QA-310: a live club offers 进入频道 only to a member (`openChannel` refuses a guest anyway).
                if live == nil || role.joined {
                    channelButton(fullWidth: false)
                }
            }
            }
            if state == "admin-removed" && !removedAcked {
                adminRemovedNotice
            }
            // The reason is the prototype's sample; a live rejection carries none here.
            if state == "rejected" && live == nil {
                L08Text(
                    copy: CheinCopy(
                        zh: "申请未通过：本月名额已满，下月初再来吧",
                        en: "Application not approved: this month’s spots are full, try again early next month"
                    ),
                    style: .footnote,
                    color: CheinColor.warning
                )
            }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 12)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
    }

    private var policyLine: some View {
        HStack(spacing: CheinRadius.s / 2) {
            Image(systemName: club.joinPolicy == 1 ? "lock" : "checkmark")
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
            L08Text(copy: club.policy, style: .footnote, color: CheinPaper.ink2)
        }
    }

    /// 进入频道. `fullWidth` (accessibility sizes): its own row, so the words never break inside a narrow pill.
    private func channelButton(fullWidth: Bool) -> some View {
        Button {
            openChannel()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if channelOpening {
                    ProgressView().controlSize(.mini)
                } else {
                    Image(systemName: "bubble.left")
                        .font(.chein(.footnote, weight: .semibold))
                }
                Text(CheinCopy(zh: "进入频道", en: "Open channel").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinPaper.ink)
            .padding(.leading, 12)
            .padding(.trailing, 14)
            .padding(.vertical, fullWidth ? CheinRadius.xs : 0)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 36)
            .background(CheinPaper.pill, in: Capsule())
            .overlay(Capsule().strokeBorder(CheinPaper.line, lineWidth: 0.5))
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .disabled(channelOpening)
        .accessibilityLabel(Text(CheinCopy(zh: "进入\(club.name.zh)频道", en: "Open the \(club.name.en) channel").text(lang)))
    }

    /// 分享 · ⚙ · ⋯. `large` (accessibility sizes): each glyph keeps a circle that grows with it (`L08HeaderIcon`).
    @ViewBuilder private func headerIcons(large: Bool) -> some View {
        // The bar's share: the invite card for a club with an event to come (review host: the live card has no
        // 邀请好友 until it reads the invitation token), otherwise the club's poster share as in zz-club3.
        headerIcon("square.and.arrow.up", CheinCopy(zh: "分享俱乐部", en: "Share club"), large: large) {
            if live == nil, nextMeetup != nil {
                inviteShown = true
            } else {
                posterStyle = 0
                sheet = .poster
            }
        }
        // ⚙ scrolls with the hero next to ⋯ so the two never stack.
        if role.manage && !terminal {
            headerIcon("gearshape", CheinCopy(zh: "打开设置", en: "Open Settings"), large: large) {
                sheet = .settings
            }
        }
        // zz-club3: ⋯ replaces 退出 for a joined non-owner; in the app a signed-in non-member has 举报 alone in it.
        if !terminal && role.showsMore(signedIn: live != nil && CheinSafety.data?.isSignedIn == true) {
            headerIcon("ellipsis", CheinCopy(zh: "更多", en: "More"), large: large) {
                sheet = .postMenu("club-more")
            }
        }
    }

    @ViewBuilder private func headerIcon(_ symbol: String, _ label: CheinCopy, large: Bool, action: @escaping () -> Void) -> some View {
        if large {
            L08HeaderIcon(symbol: symbol, label: label, action: action)
        } else {
            L08IconButton(symbol: symbol, label: label, action: action)
                .background(CheinPaper.glass, in: Circle())
        }
    }

    /// The next meetup: the first club theme that has not ended (live: the server's event rows, in its order).
    private var nextMeetup: L08Event? {
        eventsHidden ? nil : eventRows.first { !$0.tag.zh.contains("已结束") }
    }

    /// `.clubs-a-tabs` (margin 18 16 0) holding the `.cyt-fill` bar: 帖文 · 活动 · 概览 (+ 管理 for owner/admin).
    private var tabs: some View {
        let labels: [CheinCopy] = [L08Strings.posts, L08Strings.events, L08Strings.overview] + (role.manage ? [L08Strings.manage] : [])
        return CheinPaperSegmented(labels.map { $0.text(lang) }, selected: tab) { index in
            guard tab != index else { return }
            tabTaps += 1
            withAnimation(CheinMotion.push) {
                tab = index
                joinHidden = false
            }
        }
        // Reference: the bar sits 32 pt in from each edge (narrower than the hub card above it).
        .padding(.horizontal, 32)
        .padding(.top, 28)
        .padding(.bottom, 14)
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
        .listRowSeparator(.hidden)
    }

    private var managerBar: some View {
        HStack(spacing: CheinRadius.xs) {
            if role.owner || roleState == "admin" {
                managerLink(CheinCopy(zh: "入会申请", en: "Join request"), symbol: "person.badge.plus", badge: joinRequestBadge, page: CheinLink.to("club-join-requests"))
            }
            managerLink(CheinCopy(zh: "频道管理", en: "Channel management"), symbol: "number", badge: nil, page: CheinLink.to("channel"))
            if role.owner {
                // Live: the governance page does the real transfer; club-transfer is the review host's sample page only.
                managerLink(CheinCopy(zh: "转让", en: "Transfer"), symbol: "door.left.hand.open", badge: nil,
                            page: CheinLink.to(live == nil ? "club-transfer" : "club-governance"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s / 2)
        .padding(.bottom, 10)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "管理", en: "Manage").text(lang)))
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
    }

    private func managerLink(_ title: CheinCopy, symbol: String, badge: String?, page: String) -> some View {
        Button {
            if page == "channel" {
                channelAdmin = true
            } else {
                go(page, params: clubParams)
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                L08Text(copy: title, style: .caption, weight: .semibold)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(CheinPaper.ink)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text(badge)
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .padding(.top, CheinRadius.s / 2)
                        .padding(.trailing, CheinRadius.s)
                }
            }
        }
        .buttonStyle(L08PressStyle())
    }

    @ViewBuilder private var pane: some View {
        switch tab {
        case 1: eventsPane
        case 2: overviewPane
        case 3: managePane
        default: postsPane
        }
    }

    @ViewBuilder private var postsPane: some View {
        if postsRetrying {
            if composerShown { composerRow }
            postSkeleton
        } else if postsFailed {
            if composerShown { composerRow }
            L08DtStateBox(
                symbol: "exclamationmark.triangle.fill",
                title: CheinCopy(zh: "帖文加载失败", en: "Couldn't load post"),
                detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later."),
                primary: L08Strings.retry,
                onPrimary: { retryPosts() }
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinPaper.ground)
        } else if state == "posts-empty" || state == "manage-empty" || club.id == L08Data.taste.id || (live != nil && posts.isEmpty) {
            if composerShown { composerRow }
            L08DtStateBox(
                symbol: "bubble.left.fill",
                title: CheinCopy(zh: "暂无帖文", en: "No posts yet"),
                detail: role.joined ? nil : CheinCopy(zh: "入会后可发布", en: "Can publish after joining")
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinPaper.ground)
        } else {
            // A live notice row is a pinned 公告, as the server has it (pin / unpin moves it).
            if let notice = posts.first(where: { (post: L08Post) -> Bool in post.notice && (live == nil || post.pinned) }), !noticeHidden {
                noticeRow(notice)
            }
            if composerShown { composerRow }
            ForEach(Array(posts.filter { !blocked.contains($0.authorID) }.enumerated()), id: \.element.id) { index, post in
                postCard(post, index: index)
                    .id(post.id)
                    .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                    .swipeActions {
                        // Delete only drops the local row (no club-post write yet): sample clubs only.
                        if live == nil && (role.manage || post.mine) {
                            Button(role: .destructive) {
                                swipeDelete(post)
                            } label: {
                                Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                            }
                        }
                    }
            }
        }
    }

    /// `ui.skeleton('cards')`: three 180 pt placeholder cards that breathe while the posts reload.
    private var postSkeleton: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<3, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.m)
                    .fill(CheinPaper.card)
                    .frame(height: 180)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .phaseAnimator([1.0, 0.55]) { view, phase in
            view.opacity(phase)
        } animation: { _ in
            CheinMotion.sheet.speed(0.4)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
        .listRowSeparator(.hidden)
    }

    /// posts-error 重试: `data-busy` then back to the member's state with the feed loaded.
    private func retryPosts() {
        withAnimation(CheinMotion.glass) { postsRetrying = true }
        if let liveData, let live {
            Task { @MainActor in
                let result: CheinLoad<[L08LivePost]> = await liveData.clubPosts(clubID: live.clubID)
                withAnimation(CheinMotion.push) {
                    postsRetrying = false
                    switch result {
                    case .loaded(let rows):
                        posts = rows.map { (row: L08LivePost) -> L08Post in L08LiveMap.post(row) }
                        postsFailed = false
                    case .empty, .loading:
                        posts = []
                        postsFailed = false
                    case .failed:
                        postsFailed = true
                    }
                }
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(CheinMotion.push) {
                postsRetrying = false
                postsFailed = false
            }
        }
    }

    /// Live: the club post composer (L08PostTalk) only where club posts can be written on this build.
    private var composerShown: Bool {
        L08PostTalkRules.composerShown(canPost: role.canPost, live: live != nil, clubID: talkClub,
                                       data: CheinData.resolve(L08PostTalkData.self))
    }

    private var composerRow: some View {
        Button {
            if live != nil { composing = true } else { go("post-compose", params: clubParams) }
        } label: {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                // Live: this lane has no current-account read, so no sample name or memoji stands in for the viewer.
                L08Face(path: live == nil ? "avatar.jpg" : "member/avatar-default.webp", side: 40)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    if live == nil {
                        L08Text(copy: CheinCopy(zh: "探索者", en: "Explorer"), style: .subhead, weight: .semibold)
                    }
                    L08Text(copy: CheinCopy(zh: "有什么新鲜事？", en: "What's new?"), style: .footnote, color: CheinPaper.ink2)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, CheinRadius.s)
            .padding(.horizontal, CheinSpace.side)
            // Prototype composer row: flat, hairline under it (no card).
            .overlay(alignment: .bottom) {
                Rectangle().fill(CheinPaper.ink.opacity(0.1)).frame(height: 0.5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "发布帖文", en: "Publish a post").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "发布俱乐部动态", en: "Post a club update").text(lang)))
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
    }

    private func noticeRow(_ notice: L08Post) -> some View {
        Button {
            tab = 0
            highlight = notice.id
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                Image(systemName: "pin.fill")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.alert)
                // One line as in the HTML; at accessibility sizes up to three lines, so a short notice is never cut.
                Text(notice.body(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.alert)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, typeSize.isAccessibilitySize ? CheinRadius.xs : 0)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .background(CheinPaper.card, in: CheinRadius.continuous(14))
        }
        .buttonStyle(L08PressStyle())
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
        .padding(.horizontal, CheinSpace.side)
    }

    private func postCard(_ post: L08Post, index: Int) -> some View {
        let open: L08PostActionsOpen = postActsOpen
        let liveFollow: Bool = live != nil
            && L08PostActRules.followShown(post, open: open, viewerID: liveData?.viewerMemberID, followed: postActs.followed)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: 4) {
                Button {
                    guard !holdLock else { return }
                    profile(ofAuthor: post)
                } label: {
                    L08Face(path: post.avatar, side: 40)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(post.author.text(lang)))
                .overlay(alignment: .bottomTrailing) {
                    // Samples flip a local toggle; a live post follows through L08PostActions (server answer first).
                    if L08PostAuthor.showsFollowBadge(post, live: live != nil) {
                        Button {
                            guard !holdLock else { return }
                            withAnimation(CheinMotion.pop) {
                                if followed.contains(post.id) {
                                    followed.remove(post.id)
                                } else {
                                    followed.insert(post.id)
                                }
                            }
                            session.say(followed.contains(post.id)
                                ? CheinCopy(zh: "已关注", en: "Following")
                                : CheinCopy(zh: "已取消关注", en: "Unfollowed"))
                        } label: {
                            Image(systemName: followed.contains(post.id) ? "checkmark" : "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(followed.contains(post.id) ? CheinPaper.ink : CheinPaper.onPrimary)
                                .padding(CheinRadius.xs / 2)
                                .background(followed.contains(post.id) ? CheinColor.secondaryFill : CheinPaper.primary, in: Circle())
                                .contentTransition(.symbolEffect(.replace))
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .bottomTrailing)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L08PressStyle())
                        .offset(x: CheinRadius.xs, y: CheinRadius.xs)
                        .accessibilityLabel(Text(CheinCopy(zh: "关注 \(post.author.zh)", en: "Follow \(post.author.en)").text(lang)))
                        .accessibilityAddTraits(followed.contains(post.id) ? .isSelected : [])
                    } else if liveFollow, let member = post.acts?.followMemberID {
                        L08PostFollowBadge(author: post.author, following: post.acts?.followsAuthor == true,
                                           busy: postActs.busy(.follow(member), postID: post.id)) {
                            guard !holdLock else { return }
                            livePostAct(.follow(member), post)
                        }
                    }
                }
                // The badge sits on the avatar's edge and its 44 pt target reaches past the avatar by the same offset:
                // the post text starts beside it, not under it.
                .padding(.trailing, L08PostAuthor.showsFollowBadge(post, live: live != nil) || liveFollow ? CheinRadius.xs : 0)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(alignment: .center, spacing: CheinRadius.s) {
                        Button {
                            guard !holdLock else { return }
                            profile(ofAuthor: post)
                        } label: {
                            L08Text(copy: post.author, style: .subhead, weight: .semibold)
                        }
                        .buttonStyle(L08PressStyle())
                        if post.notice {
                            L08Text(copy: CheinCopy(zh: "公告", en: "Announcements"), style: .caption, weight: .semibold, color: CheinColor.warning)
                                .padding(.horizontal, CheinRadius.xs)
                                .background(CheinColor.secondaryFill, in: Capsule())
                        }
                        L08Text(
                            copy: CheinCopy(
                                zh: post.when.zh + (post.edited ? " · 已编辑" : ""),
                                en: post.when.en + (post.edited ? " · Edited" : "")
                            ),
                            style: .footnote,
                            color: CheinPaper.ink2
                        )
                        Spacer(minLength: CheinRadius.xs)
                        // A live post of your own has no moderation write yet: no ⋯ that opens an empty list.
                        if !postModerationItems(post.id).isEmpty {
                            L08IconButton(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                                guard !holdLock else { return }
                                sheet = .postMenu(post.id)
                            }
                            .padding(.vertical, -10)
                        }
                    }
                    Button {
                        guard !holdLock else { return }
                        withAnimation(CheinMotion.push) {
                            if expanded.contains(post.id) { expanded.remove(post.id) } else { expanded.insert(post.id) }
                        }
                    } label: {
                        Text(post.body(lang))
                            .font(.chein(.subhead))
                            .lineSpacing(4)
                            .foregroundStyle(CheinPaper.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(expanded.contains(post.id) ? nil : 4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(L08PressStyle())
                    .accessibilityHint(Text((expanded.contains(post.id) ? CheinCopy(zh: "收起", en: "Collapse") : CheinCopy(zh: "展开全文", en: "Show full text")).text(lang)))
                    if post.showsImage && !post.picture.isEmpty {
                        L08Photo(path: post.picture)
                            .frame(maxWidth: .infinity)
                            .aspectRatio(4 / 3, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                            .overlay {
                                if burst == post.id {
                                    Image(systemName: "heart.fill")
                                        .font(.chein(.largeTitle, weight: .bold))
                                        .scaleEffect(2)
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                                        .allowsHitTesting(false)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { burstLike(post) }
                            .onTapGesture(count: 1) {
                                guard !holdLock else { return }
                                viewerPath = post.picture
                                sheet = .photo(save: true)
                            }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
                            .accessibilityAction(named: Text(CheinCopy(zh: "赞", en: "Like").text(lang))) { burstLike(post) }
                    }
                    // Live: the theme the post links to opens its theme page.
                    if live != nil, let theme = post.acts?.themeID, let title = post.acts?.themeTitle {
                        L08PostThemeRow(title: title) {
                            guard !holdLock else { return }
                            openTheme(String(theme))
                        }
                    }
                    HStack(spacing: CheinSpace.side) {
                        // Like and repost: local toggles for samples, the server's answer with live data (L08PostActions).
                        if L08PostActRules.likeShown(live: live != nil, open: open) {
                        postAction(
                            symbol: post.liked ? "heart.fill" : "heart",
                            count: post.likes,
                            tint: post.liked ? CheinColor.textPrimary : CheinPaper.ink2,
                            label: CheinCopy(zh: "赞", en: "Like"),
                            busy: postActs.busy(.like(!post.liked), postID: post.id)
                        ) {
                            if live != nil { livePostAct(.like(!post.liked), post) } else { toggleLike(post) }
                        }
                        }
                        // Reply: sample clubs, and live clubs where comments can be read (L08PostTalk).
                        if L08PostTalkRules.replyShown(live: live != nil, data: CheinData.resolve(L08PostTalkData.self)) {
                        postAction(
                            symbol: "bubble.left",
                            count: live == nil ? post.comments.count : talk.count(post.id),
                            tint: openComments.contains(post.id) ? CheinPaper.ink : CheinPaper.ink2,
                            label: CheinCopy(zh: "回复", en: "Reply"),
                            counted: live == nil || talk.counted(post.id)
                        ) {
                            withAnimation(CheinMotion.push) {
                                if openComments.contains(post.id) { openComments.remove(post.id) } else { openComments.insert(post.id) }
                            }
                        }
                        }
                        if L08PostActRules.repostShown(live: live != nil, open: open) {
                        postAction(
                            symbol: "arrow.2.squarepath",
                            count: L08PostActRules.repostCount(post, sample: reposted),
                            tint: L08PostActRules.reposted(post, sample: reposted) ? CheinColor.textPrimary : CheinPaper.ink2,
                            label: CheinCopy(zh: "转发", en: "Repost"),
                            busy: postActs.busy(.repost(!L08PostActRules.reposted(post, sample: reposted)), postID: post.id)
                        ) {
                            if live != nil {
                                if L08PostActRules.reposted(post, sample: reposted) { livePostAct(.repost(false), post) } else { sheet = .repost(post.id) }
                            } else if reposted.contains(post.id) {
                                reposted.remove(post.id)
                                session.say(CheinCopy(zh: "已取消转发", en: "Repost canceled"))
                            } else {
                                reposted.insert(post.id)
                                sheet = .repost(post.id)
                            }
                        }
                        }
                        postAction(
                            symbol: "paperplane",
                            count: post.shares,
                            tint: CheinPaper.ink2,
                            label: L08Strings.share
                        ) {
                            session.showShare(shareLine)
                        }
                        Spacer(minLength: 0)
                    }
                    if openComments.contains(post.id) {
                        comments(for: post)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
            }
        }
        // Prototype (threads.js `.thread`): a flat row with a hairline under it, no card.
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.warning.opacity(flashing == post.id ? 0.14 : 0))
        .overlay(alignment: .bottom) {
            Rectangle().fill(CheinPaper.ink.opacity(0.1)).frame(height: 0.5)
        }
        .l08DtStagger(index, step: 0.07)
        .l08Hold(lifted: holdingPost(post.id), lock: $holdLock) {
            holdPulse += 1
            sheet = .holdPost(post.id)
        }
        .listRowInsets(EdgeInsets(top: CheinRadius.xs / 2, leading: 0, bottom: CheinRadius.xs / 2, trailing: 0))
        .listRowBackground(CheinPaper.ground)
        .listRowSeparator(.hidden)
    }

    private func postAction(symbol: String, count: Int, tint: Color, label: CheinCopy, busy: Bool = false, counted: Bool = true,
                            action: @escaping () -> Void) -> some View {
        Button {
            guard !holdLock, !busy else { return }
            action()
        } label: {
            HStack(spacing: CheinRadius.xs / 2) {
                Image(systemName: symbol)
                    .contentTransition(.symbolEffect(.replace))
                if count > 0 {
                    Text("\(count)")
                        .contentTransition(.numericText())
                        .monospacedDigit()
                }
            }
            .font(.chein(.subhead))
            .foregroundStyle(tint)
            .opacity(busy ? 0.5 : 1)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityValue(Text(counted ? "\(count)" : ""))
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }

    @ViewBuilder private func comments(for post: L08Post) -> some View {
        if live != nil {
            L08PostTalkComments(
                model: talk, clubID: talkClub, postID: post.id, joined: role.joined, manage: role.manage,
                say: { (copy: CheinCopy) in session.say(copy) },
                signIn: { session.open(CheinLink.to("login")) },
                askDelete: { (comment: L08TalkComment) in confirmDeleteLiveComment(postID: post.id, comment: comment) },
                report: { (comment: L08TalkComment) in askReport(title: CheinCopy(zh: "举报评论", en: "Report comment"),
                                                                  target: Int(comment.id).map { CheinReportTarget.clubPostComment(id: $0) }) }
            )
        } else {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if post.comments.isEmpty {
                L08Text(copy: CheinCopy(zh: "还没有评论，来抢沙发", en: "No comments yet. Be the first"), style: .footnote, color: CheinPaper.ink2)
            }
            ForEach(post.comments) { comment in
                HStack(alignment: .firstTextBaseline) {
                    (
                        Text(comment.author.text(lang) + "：")
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink2)
                        + Text(comment.text.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink)
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: CheinSpace.side)
                    if comment.mine || role.manage {
                        Button {
                            confirmDeleteComment(postID: post.id, comment: comment)
                        } label: {
                            Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08PressStyle())
                    }
                    if !comment.mine {
                        Button {
                            session.ask(L08Dialog(
                                title: CheinCopy(zh: "举报评论", en: "Report comment"),
                                message: CheinCopy(zh: "确认举报？平台将尽快处理。", en: "Confirm report? The platform will handle it soon."),
                                confirmTitle: CheinCopy(zh: "举报", en: "Report"),
                                cancelTitle: L08Strings.cancel,
                                destructive: false,
                                onConfirm: { liveReport(Int(comment.id).map { CheinReportTarget.clubPostComment(id: $0) }, note: "俱乐部页举报") }
                            ))
                        } label: {
                            Text(CheinCopy(zh: "举报", en: "Report").text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08PressStyle())
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
            }
            if role.joined {
                HStack {
                    CheinField(CheinCopy(zh: "写评论…", en: "Write a comment…").text(lang), text: $commentDraft)
                        .submitLabel(.send)
                        .onSubmit { sendComment(post) }
                    Button {
                        sendComment(post)
                    } label: {
                        Text(CheinCopy(zh: "发送", en: "Send").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.onPrimary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinPaper.primary, in: Capsule())
                    }
                    .buttonStyle(L08PressStyle())
                }
            } else {
                L08Text(copy: CheinCopy(zh: "加入俱乐部后可评论", en: "Join the club to comment"), style: .footnote, color: CheinPaper.ink3)
            }
        }
        }
    }

    private func confirmDeleteLiveComment(postID: String, comment: L08TalkComment) {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "删除这条评论？", en: "Delete this comment?"),
            message: CheinCopy(zh: "删除后无法恢复", en: "Can't be recovered after deletion"),
            confirmTitle: CheinCopy(zh: "删除", en: "Delete"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                talk.delete(clubID: talkClub, postID: postID, commentID: comment.id,
                            say: { (copy: CheinCopy) in session.say(copy) }, signIn: { session.open(CheinLink.to("login")) })
            }
        ))
    }

    @ViewBuilder private var eventsPane: some View {
        // `clubs-a-sechead`: 发布主题 (mode sheet) and 发布活动 (this club locked on the form) for publishers; 日历
        // (club-calendar of this club) for everyone, members and guests alike (owner 12-24: the hub card is gone).
        if !terminal {
            HStack(spacing: 0) {
                Spacer()
                if role.perms.publish {
                    eventsHeadButton(CheinCopy(zh: "发布主题", en: "Publish theme")) { sheet = .publish }
                    if CheinSessionPage.activityPublishShown {
                        eventsHeadButton(CheinCopy(zh: "发布活动", en: "Publish event")) { publishActivity() }
                    }
                }
                eventsHeadButton(CheinCopy(zh: "日历", en: "Calendar"), symbol: "calendar") {
                    go("club-calendar", params: clubParams)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinPaper.ground)
            .listRowSeparator(.hidden)
        }
        if let live, live.eventsFailed {
            L08DtStateBox(
                symbol: "exclamationmark.triangle.fill",
                title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                primary: L08Strings.retry,
                onPrimary: live.reload
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinPaper.ground)
        } else if eventsHidden || club.topics == 0 {
            L08DtStateBox(
                symbol: "calendar",
                title: CheinCopy(zh: "暂时俱乐部还没有活动", en: "This club has no events yet"),
                primary: role.perms.publish ? CheinCopy(zh: "发布主题", en: "Publish theme") : nil,
                onPrimary: role.perms.publish ? { sheet = .publish } : nil
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinPaper.ground)
        } else {
            ForEach(Array(eventRows.enumerated()), id: \.element.id) { index, event in
                eventCard(event)
                    .l08DtStagger(index, step: 0.08)
                    .l08Hold(lifted: holdingEvent(event.id), lock: $holdLock) {
                        holdPulse += 1
                        sheet = .holdEvent(event.id)
                    }
                    .listRowInsets(EdgeInsets(top: CheinRadius.xs / 2, leading: 0, bottom: CheinRadius.xs / 2, trailing: 0))
                    .listRowBackground(CheinPaper.ground)
                    .listRowSeparator(.hidden)
            }
        }
    }

    private func eventsHeadButton(_ title: CheinCopy, symbol: String = "plus", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs / 2) {
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                Image(systemName: symbol)
                    .font(.chein(.footnote, weight: .bold))
            }
            .foregroundStyle(CheinPaper.ink)
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
    }

    /// 发布活动 → `publish-activity` with this club (`clubParams(c)`: clubId + id). Its rows ask `activityPublishShown`.
    private func publishActivity() {
        sheet = nil
        go("publish-activity", params: ["clubId": club.id, "id": club.id])
    }

    /// Club 活动 card v2 (zz-ev2): title on the photo over a progressive fade, glass status pill, one meta row.
    private func eventCard(_ event: L08Event) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                // The picture fills the card without setting its height, so large text can make the card taller.
                Color.clear.overlay { L08Photo(path: event.picture) }
                LinearGradient(
                    stops: [
                        .init(color: CheinPaper.ground.opacity(0), location: 0.45),
                        .init(color: CheinPaper.ground.opacity(0.5), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: CheinPaper.ground.opacity(0), location: 0.55),
                                .init(color: CheinPaper.ground, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(event.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: CheinRadius.xs / 2) {
                        CheinPin(style: .caption)
                        Text(L08LiveText.joined([event.address, event.category]).text(lang))
                            .font(.chein(.footnote))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinPaper.ink2)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: CheinSpace.rowHeight * 3 + CheinSpace.titleToContent)
            .clipped()
            .overlay(alignment: .topLeading) {
                HStack(spacing: CheinRadius.xs - 2) {
                    Circle()
                        .fill(event.live ? CheinColor.success : CheinPaper.ink3)
                        .frame(width: CheinRadius.xs - 1, height: CheinRadius.xs - 1)
                        .background {
                            if event.live {
                                Circle()
                                    .stroke(CheinColor.success.opacity(0.25), lineWidth: 3)
                                    .frame(width: CheinRadius.xs + 5, height: CheinRadius.xs + 5)
                            }
                        }
                    Text(event.tag.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinSpace.titleToContent + 4)
                .background(.ultraThinMaterial, in: Capsule())
                .l08GlassIn()
                .padding(CheinRadius.s)
            }
            .overlay(alignment: .topTrailing) {
                if role.joined && !role.owner {
                    Button {
                        guard !holdLock else { return }
                        sheet = .eventMenu(event.id)
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .frame(width: CheinSpace.sectionTop + 2, height: CheinSpace.sectionTop + 2)
                            .background(.ultraThinMaterial, in: Circle())
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L08PressStyle())
                    .padding(CheinRadius.xs / 2)
                    .accessibilityLabel(Text(CheinCopy(zh: "\(event.name.zh) 更多操作", en: "More actions for \(event.name.en)").text(lang)))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                guard !holdLock else { return }
                openTheme(event.id)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(event.name.text(lang)))
            .accessibilityAddTraits(.isButton)
            HStack(alignment: .center, spacing: CheinSpace.side) {
                L08WrapLayout(spacing: CheinRadius.s) {
                    if !event.signup.isEmpty {
                        eventStat(event.signup, before: nil, after: CheinCopy(zh: "已报名", en: "Signed up"))
                    }
                    if !event.stations.isEmpty {
                        eventStat(event.stations, before: nil, after: CheinCopy(zh: "个节点", en: "nodes"))
                    }
                    if !event.km.isEmpty {
                        eventStat(event.km, before: CheinCopy(zh: "路线", en: "Route"), after: nil)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if role.perms.code {
                    miniCapsule(CheinCopy(zh: "出示团码", en: "Show group code")) {
                        L08OpLaunch.codeName = event.name
                        // A club event row is a theme (topic); its sessions are picked on the code page.
                        go("club-group-code", state: "ready", params: ["clubId": club.id, "topicId": event.id, "name": event.name.zh])
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .stroke(CheinColor.secondaryFill, lineWidth: 0.5)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var overviewPane: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: club.intro.zh.isEmpty ? CheinCopy(zh: "暂无简介", en: "No bio yet") : club.intro, style: .body, color: CheinPaper.ink2)
            HStack(spacing: CheinRadius.xs) {
                fact(club.leader, CheinCopy(zh: "主理人", en: "Host"), action: leaderTap)
                fact(club.type, CheinCopy(zh: "俱乐部类型", en: "Club type"))
                fact(club.city, CheinCopy(zh: "所在城市", en: "City"))
            }
            if role.joined && badgesShown {
                Button { go("club-badges", state: role.owner ? "normal" : "member", params: clubParams) } label: {
                    HStack {
                        Image(systemName: "star")
                        L08Text(copy: CheinCopy(zh: "俱乐部勋章", en: "Club badges"), style: .body, weight: .semibold)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(CheinPaper.ink3)
                    }
                    .foregroundStyle(CheinPaper.ink)
                    .frame(minHeight: CheinHit.minimum + 6)
                    .padding(.horizontal, 14)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(L08PressStyle())
            }
            HStack {
                L08Text(copy: CheinCopy(zh: "成员 · \(memberCount)", en: "Members · \(memberCount)"), style: .subhead, color: CheinPaper.ink2)
                Spacer(minLength: CheinSpace.side)
                if role.manage {
                    Button { session.showShare(shareLine, friend: friendRequest) } label: {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Text(CheinCopy(zh: "邀请成员", en: "Invite members").text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                            Image(systemName: "chevron.right")
                                .font(.chein(.caption, weight: .semibold))
                        }
                        .foregroundStyle(CheinPaper.ink)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L08PressStyle())
                }
            }
            if role.joined, let live, live.membersFailed {
                // Live: the members read failed; never an empty strip that looks like no members.
                L08DtStateBox(
                    symbol: "exclamationmark.triangle.fill",
                    title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                    primary: L08Strings.retry,
                    onPrimary: live.reload
                )
            } else if role.joined {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        ForEach(peopleRows.prefix(4)) { person in
                            Button { profile(of: person) } label: {
                                VStack(spacing: 4) {
                                    L08Face(path: person.avatar, side: CheinSpace.cta)
                                    L08Text(copy: person.name, style: .caption)
                                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                                    if person.role == "owner" || person.role == "admin" {
                                        L08Text(
                                            copy: person.role == "owner" ? L08Strings.host : L08Strings.admin,
                                            style: .caption,
                                            color: person.role == "owner" ? CheinPaper.ink : CheinColor.accent
                                        )
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(
                                            person.role == "owner" ? CheinColor.secondaryFill : CheinColor.accent.opacity(0.22),
                                            in: CheinRadius.continuous(CheinRadius.xs)
                                        )
                                    }
                                }
                                .frame(width: 60, alignment: .top)
                            }
                            .buttonStyle(L08PressStyle())
                            .foregroundStyle(CheinPaper.ink)
                            .accessibilityLabel(Text(person.name.text(lang)))
                            .accessibilityHint(Text(CheinCopy(zh: "打开成员主页", en: "Open member profile").text(lang)))
                        }
                        Button { go("club-members", state: role.manage ? "manage" : "normal", params: ["id": club.id]) } label: {
                            VStack(spacing: 4) {
                                Circle()
                                    .fill(CheinColor.secondaryFill)
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .overlay {
                                        if memberCount <= 4 {
                                            Image(systemName: "chevron.right")
                                                .font(.chein(.subhead, weight: .semibold))
                                                .foregroundStyle(CheinPaper.ink2)
                                        }
                                    }
                                Text(memberCount > 4 ? "+\(memberCount - 4)" : CheinCopy(zh: "全部", en: "All").text(lang))
                                    .font(.chein(.caption))
                                    .monospacedDigit()
                            }
                            .frame(width: 60, alignment: .top)
                        }
                        .buttonStyle(L08PressStyle())
                        .foregroundStyle(CheinPaper.ink)
                        .accessibilityLabel(Text(CheinCopy(zh: "查看全部成员", en: "View all members").text(lang)))
                    }
                }
                if role.manage {
                    VStack(spacing: 0) {
                        ForEach(Array(peopleRows.prefix(4))) { person in
                            overviewMember(person)
                        }
                    }
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                }
            } else {
                locked(club.joinPolicy == 1
                    ? CheinCopy(zh: "通过审核后可看成员名单", en: "The member list is visible after approval")
                    : CheinCopy(zh: "加入后可看成员名单", en: "Member list visible after joining"))
            }
            HStack {
                L08Text(copy: CheinCopy(zh: "本团贡献榜 · 本周", en: "Group leaderboard · This week"), style: .subhead, color: CheinPaper.ink2)
                Spacer()
                if role.joined && !sortedBoard.isEmpty {
                    Button { sheet = .sort } label: {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Text(L08Data.sortKeys[sortIndex].text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .contentTransition(.opacity)
                            Image(systemName: "chevron.down")
                                .font(.chein(.caption, weight: .semibold))
                        }
                        .foregroundStyle(CheinPaper.ink)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L08PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "切换榜单排序", en: "Change leaderboard sorting").text(lang)))
                }
            }
            .task(id: "\(live?.clubID ?? "")|\(sortIndex)|\(role.joined)|\(boardToken)") { await loadLiveBoard() }
            if role.joined && sortedBoard.isEmpty {
                boardStatus
            } else if role.joined {
                VStack(spacing: 0) {
                    ForEach(sortedBoard) { row in
                        if row.gap {
                            L08Text(copy: row.detail, style: .footnote, color: CheinPaper.ink3)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        } else {
                            Button {
                                if live != nil {
                                    profile(of: L08Person(id: row.id, name: row.name, role: "member", level: 0, joined: CheinCopy(zh: "", en: "")))
                                } else {
                                    profile(row.name.zh == "你" ? CheinCopy(zh: "探索者", en: "Explorer") : row.name)
                                }
                            } label: {
                                HStack {
                                    L08Text(copy: CheinCopy(zh: "\(row.rank)", en: "\(row.rank)"), style: .body, weight: .bold, color: row.rank <= 3 ? CheinColor.warning : CheinPaper.ink3)
                                        .frame(minWidth: CheinSpace.titleToContent)
                                    L08Face(path: row.avatar, side: 34)
                                    VStack(alignment: .leading) {
                                        HStack {
                                            L08Text(copy: row.name, style: .body, weight: .semibold)
                                            if row.me {
                                                L08Text(copy: CheinCopy(zh: "我", en: "Me"), style: .caption, weight: .semibold)
                                                    .padding(.horizontal, 6)
                                                    .background(CheinColor.secondaryFill, in: Capsule())
                                            }
                                        }
                                        L08Text(copy: row.detail, style: .footnote, color: CheinPaper.ink2)
                                    }
                                    Spacer()
                                    L08Text(copy: CheinCopy(zh: row.points, en: row.points), style: .title3, weight: .bold)
                                }
                                .frame(minHeight: CheinSpace.rowHeight)
                                .padding(.horizontal, 14)
                                .background(row.me ? CheinColor.accent.opacity(0.14) : CheinPaper.card.opacity(0))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L08PressStyle())
                            .overlay(alignment: .top) {
                                if row.rank > 1 {
                                    Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
                                }
                            }
                        }
                    }
                }
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .id("board-\(boardToken)")
                .l08DtStagger(0, step: 0)
            } else {
                locked(club.joinPolicy == 1
                    ? CheinCopy(zh: "通过审核后可看贡献榜", en: "Leaderboard is visible after approval")
                    : CheinCopy(zh: "加入后可看贡献榜", en: "Leaderboard is visible after joining"))
            }
            // detail.js: a member (joined, not managing) gets 治理与安全 with 举报俱乐部 only.
            if role.joined && !role.manage && !role.owner {
                L08SectionTitle(copy: CheinCopy(zh: "治理与安全", en: "Moderation and safety"))
                L08Group { reportClubRow }
            }
            if role.manage {
                L08SectionTitle(copy: CheinCopy(zh: "治理与安全", en: "Moderation and safety"))
                L08Group {
                    CheinRow(CheinCopy(zh: "封禁申诉", en: "Ban appeal").text(lang)) {
                        // Live: a club ban is appealed on the club's governance page; `appeal` is the player's own.
                        if live == nil { go("appeal", params: ["kind": "club"]) } else { go("club-governance", state: "appeal", params: clubParams) }
                    }
                    if !role.owner { reportClubRow }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
    }


    /// 治理与安全 · 举报俱乐部 (members and admins; never the owner).
    private var reportClubRow: some View {
        Button {
            // Live: the report page needs a target it can confirm; the club page sends its own report.
            if let live {
                askReport(title: CheinCopy(zh: "举报俱乐部", en: "Report club"), target: Int(live.clubID).map { CheinReportTarget.club(id: $0) })
            } else {
                go("report", params: ["kind": "club", "id": club.id])
            }
        } label: {
            HStack {
                L08Text(copy: CheinCopy(zh: "举报俱乐部", en: "Report club"), style: .body, color: CheinColor.destructive)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
    }

    /// The prototype's 榜单排序 only relabels the header and replays the board's rise (`.clubs-a-insert`);
    /// the rows keep their order. Live (QA-243): the server's board for the chosen sort, folded like the MP.
    private var sortedBoard: [L08BoardRow] {
        guard live != nil else { return L08Data.board }
        guard case .loaded(let rows)? = liveBoard else { return [] }
        return rows.map { row in
            let name = row.name.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: row.name, en: row.name)
            if let hidden = row.hidden {
                return L08BoardRow(id: row.id, rank: 0, name: CheinCopy(zh: "", en: ""),
                                   detail: CheinCopy(zh: "⋯ 中间 \(hidden) 人", en: hidden == 1 ? "⋯ 1 person in between" : "⋯ \(hidden) people in between"),
                                   points: "", me: false, gap: true, hidden: hidden)
            }
            // Live rows keep the member id, so a tap opens that member (`profile(of:)`).
            return L08BoardRow(id: String(row.memberID), rank: row.rank,
                               name: row.me ? CheinCopy(zh: "你", en: "You") : name,
                               detail: CheinCopy(zh: row.detailZH, en: row.detailEN),
                               points: lang == .en ? row.pointsEN : row.pointsZH,
                               me: row.me, gap: false, hidden: 0, avatar: row.avatarURL)
        }
    }

    /// QA-243: the board's own state instead of a dead 「贡献榜暂未开放」 (MP E-09: a failure is not 「还没有人」).
    @ViewBuilder private var boardStatus: some View {
        if live != nil, case .failed? = liveBoard {
            Button { liveBoard = nil; boardToken += 1 } label: {
                L08Text(copy: CheinCopy(zh: "榜单加载失败，轻点重试", en: "Couldn't load the leaderboard. Tap to retry"), style: .footnote, color: CheinPaper.ink3)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
                    .contentShape(Rectangle())
            }
            .buttonStyle(L08PressStyle())
        } else if live != nil, case .empty? = liveBoard {
            L08Text(copy: boardEmptyCopy, style: .footnote, color: CheinPaper.ink3)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        } else if live != nil {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载榜单", en: "Loading leaderboard").text(lang)))
        }
    }

    /// MP detail js `leaderboardEmptyTitle(sortBy)`.
    private var boardEmptyCopy: CheinCopy {
        switch sortIndex {
        case 1: return CheinCopy(zh: "本周还没有人跑出里程", en: "No one has logged distance this week")
        case 2: return CheinCopy(zh: "本周还没有人跑出用时", en: "No one has logged a time this week")
        default: return CheinCopy(zh: "本周还没有人产生贡献", en: "No contributions this week yet")
        }
    }

    /// QA-243: one read per club, sort and retry (`boardToken`), only for members (the board is behind membership).
    private func loadLiveBoard() async {
        guard let liveData, let live, role.joined else { return }
        let result: CheinLoad<[L08LiveBoardRow]> = await liveData.clubBoard(clubID: live.clubID, sort: sortIndex)
        if Task.isCancelled { return }
        liveBoard = result
    }

    /// One inline meta item: bold value with its label before or after it ("6/20 已报名", "路线 3.2km").
    private func eventStat(_ value: String, before: CheinCopy?, after: CheinCopy?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
            if let before {
                Text(before.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
            }
            Text(value)
                .font(.chein(.subhead, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
            if let after {
                Text(after.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func fact(_ title: CheinCopy, _ subtitle: CheinCopy, action: (() -> Void)? = nil) -> some View {
        if let action {
            Button(action: action) { factBody(title, subtitle) }
                .buttonStyle(L08PressStyle())
        } else {
            // Not tappable (俱乐部类型, 所在城市: nothing opens from them).
            factBody(title, subtitle)
                .accessibilityElement(children: .combine)
        }
    }

    private func factBody(_ title: CheinCopy, _ subtitle: CheinCopy) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            L08Text(copy: title, style: .subhead, weight: .semibold)
            L08Text(copy: subtitle, style: .caption, color: CheinPaper.ink3)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinRadius.xs)
        .padding(.vertical, CheinRadius.s)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func overviewMember(_ person: L08Person) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Button { profile(of: person) } label: {
                HStack(spacing: CheinSpace.side) {
                    L08Face(path: person.avatar, side: 40)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        HStack {
                            L08Text(copy: person.name, style: .body, weight: .semibold)
                            if person.role == "owner" {
                                L08Text(copy: L08Strings.host, style: .caption, color: CheinPaper.ink2)
                            } else if person.role == "admin" {
                                L08Text(copy: L08Strings.admin, style: .caption, color: CheinPaper.ink2)
                            }
                        }
                        L08Text(
                            copy: CheinCopy(
                                zh: (person.level > 0 ? "Lv.\(person.level) · " : "") + "公开资料 · \(person.joined.zh)",
                                en: (person.level > 0 ? "Lv.\(person.level) · " : "") + "Public profile · \(person.joined.en)"
                            ),
                            style: .footnote,
                            color: CheinPaper.ink2
                        )
                    }
                }
            }
            .buttonStyle(L08PressStyle())
            .foregroundStyle(CheinPaper.ink)
            Spacer(minLength: CheinSpace.side)
            if !isViewer(person) {
                Button {
                    reporting = person
                } label: {
                    Text(CheinCopy(zh: "举报", en: "Report").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.hit - CheinRadius.xs)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08PressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func isViewer(_ person: L08Person) -> Bool {
        guard live != nil else { return person.name.zh == "探索者" }
        if let me = liveData?.viewerMemberID { return person.id == me }
        return role.owner && person.role == "owner"
    }

    private func reportMember(_ person: L08Person, reason: String) {
        guard let liveData, let live else {
            return session.say(CheinData.samplesAllowed ? L08Strings.reported : CheinCopy(zh: "这里暂时还不能举报", en: "Reporting isn't available here yet"))
        }
        Task { @MainActor in
            let result: L08WriteResult = await liveData.reportMember(clubID: live.clubID, memberID: person.id, reason: reason)
            if result == .done { session.say(L08Strings.reported) } else { sayWrite(result) }
        }
    }

    private func locked(_ copy: CheinCopy) -> some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "lock")
                .font(.chein(.title3))
                .foregroundStyle(CheinPaper.ink3)
            L08Text(copy: copy, style: .subhead, color: CheinPaper.ink3)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .padding(.vertical, 22)
        .padding(.horizontal, 14)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
    }

    /// A brand-new club (`manage-empty`) has only its owner.
    private var memberCount: Int { state == "manage-empty" ? 1 : max(0, club.members + memberShift) }

    /// `admin-removed`: a former admin opens the club as a member; one forward action dismisses the notice.
    private var adminRemovedNotice: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Image(systemName: "info.circle")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ink2)
                .accessibilityHidden(true)
            L08Text(
                copy: CheinCopy(
                    zh: "你已不是这个俱乐部的管理员，管理入口已收起。成员功能照常可用。",
                    en: "You're no longer an admin of this club, so Manage is hidden. Member features still work."
                ),
                style: .footnote
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                withAnimation(CheinMotion.push) { removedAcked = true }
            } label: {
                Text(CheinCopy(zh: "知道了", en: "Got it").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L08PressStyle())
            .fixedSize()
        }
        .padding(.vertical, CheinRadius.xs)
        .padding(.horizontal, 14)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .contain)
    }

    /// 管理 tab conditions (state gap): loading, first use with nothing yet, failed with retry, offline cache.
    @ViewBuilder private var managePane: some View {
        if state == "manage-loading" || manageRetrying {
            manageSkeleton
        } else if state == "manage-error" && !manageRecovered {
            L08DtStateBox(
                symbol: "exclamationmark.triangle.fill",
                title: CheinCopy(zh: "管理数据没能加载", en: "Couldn't load club management"),
                detail: CheinCopy(zh: "项目、成员和活动数据暂时取不到，请重试", en: "Projects, members and events can't be loaded right now. Try again."),
                primary: CheinCopy(zh: "重新加载", en: "Reload"),
                onPrimary: { retryManage() }
            )
        } else if state == "manage-empty" {
            manageFirstUse
        } else {
            manageReady(offline: state == "manage-offline")
        }
    }

    private func retryManage() {
        guard !manageRetrying else { return }
        manageRetrying = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(CheinMotion.push) {
                manageRetrying = false
                manageRecovered = true
            }
        }
    }

    private var manageSkeleton: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ForEach(0..<4, id: \.self) { index in
                CheinRadius.continuous(CheinRadius.s)
                    .fill(CheinPaper.card)
                    .frame(height: index == 0 ? CheinSpace.rowHeight : CheinSpace.rowHeight + CheinSpace.side)
            }
        }
        .phaseAnimator([1.0, 0.55]) { view, phase in
            view.opacity(phase)
        } animation: { _ in
            CheinMotion.sheet.speed(0.35)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载管理数据", en: "Loading club management").text(lang)))
    }

    /// `manage-empty`: a new club with no projects, no other members and no events yet.
    private var manageFirstUse: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: 0) {
                quick("square.and.arrow.up", CheinCopy(zh: "分享", en: "Share")) { session.showShare(shareLine, friend: friendRequest) }
                quick("ellipsis", L08Strings.settings, access: CheinCopy(zh: "打开俱乐部设置", en: "Open club settings")) { sheet = .settings }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(spacing: 6) {
                    L08DtPulseDot()
                    L08Text(copy: CheinCopy(zh: "现在要做", en: "To do now"), style: .caption, color: CheinPaper.ink2)
                }
                L08Text(copy: CheinCopy(zh: "发布第一个主题", en: "Publish your first theme"), style: .title3, weight: .bold)
                L08Text(
                    copy: CheinCopy(zh: "有了主题，成员才能报名；游玩和完成数据会出现在这里", en: "Members can sign up once there's a theme; plays and completions will show here"),
                    style: .footnote,
                    color: CheinPaper.ink2
                )
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [CheinColor.accent.opacity(0.35), CheinColor.accent.opacity(0.18)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: CheinRadius.continuous(CheinRadius.m)
            )
            L08Text(copy: CheinCopy(zh: "项目", en: "Project"), style: .footnote, weight: .semibold, color: CheinPaper.ink2)
            L08StateBox(
                symbol: "calendar",
                title: CheinCopy(zh: "还没有项目", en: "No projects yet"),
                detail: CheinCopy(zh: "发布第一个主题后，成员就能报名", en: "Once you publish a theme, members can sign up"),
                primary: CheinCopy(zh: "发布主题", en: "Publish theme"),
                onPrimary: { sheet = .publish }
            )
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            L08Text(copy: CheinCopy(zh: "成员", en: "Members"), style: .footnote, weight: .semibold, color: CheinPaper.ink2)
            L08StateBox(
                symbol: "person.2",
                title: CheinCopy(zh: "还没有其他成员", en: "No other members yet"),
                detail: CheinCopy(zh: "把俱乐部分享给朋友，邀请他们加入", en: "Share the club with friends and invite them to join"),
                primary: CheinCopy(zh: "邀请成员", en: "Invite members"),
                onPrimary: { session.showShare(shareLine, friend: friendRequest) }
            )
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    private var manageOfflineBanner: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead, weight: .semibold))
            L08Text(
                copy: CheinCopy(
                    zh: "网络未连接",
                    en: "No connection"
                ),
                style: .footnote,
                color: CheinColor.destructive
            )
            Spacer(minLength: 0)
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, 14)
        .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }

    private func manageReady(offline: Bool) -> some View {
        let perms = role.perms
        let stage = L08ManageLive.stage(role, live: live != nil) ?? .admin
        let stats = L08ManageLive.overviewStats(live: live != nil)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if offline { manageOfflineBanner }
            // Quick row follows the role's gates: 扫码 (scan), 出示二维码 (code), 分享, 结算 (finance), 设置.
            HStack(alignment: .top, spacing: 0) {
                if L08ManageLive.scanShown(perms.scan, live: live != nil) {
                    quick("qrcode.viewfinder", CheinCopy(zh: "扫码", en: "Scan"), enabled: !offline) { askCamera() }
                }
                if perms.code {
                    quick("qrcode", CheinCopy(zh: "出示二维码", en: "Show QR code")) { go("club-group-code", params: clubParams) }
                }
                quick("square.and.arrow.up", CheinCopy(zh: "分享", en: "Share")) { session.showShare(shareLine, friend: friendRequest) }
                // Payouts are off in 1.0: no 结算 (club-settlement) in the live app; the review host keeps it.
                if perms.finance && live == nil {
                    quick("yensign.circle", CheinCopy(zh: "结算", en: "Settlement")) { go("club-settlement", params: clubParams) }
                }
                quick("ellipsis", L08Strings.settings, access: CheinCopy(zh: "打开俱乐部设置", en: "Open club settings")) { sheet = .settings }
            }
            L08StageCard(
                stage: stage,
                owner: role.owner,
                rosterButton: perms.events || perms.activities,
                offline: offline,
                onPrimary: { ownerPrimary(stage) },
                onSession: { go("club-event-ops", params: clubParams) },
                onRoster: { openRoster(eventRows.map(\.id)) }
            )
            .id("now-card")
            if role.owner && !hideProjects {
                L08Text(copy: CheinCopy(zh: "成员与活动概况", en: "Members & events overview"), style: .footnote, weight: .semibold, color: CheinPaper.ink2)
                HStack(spacing: CheinRadius.xs) {
                    if live != nil {
                        stat("\(eventRows.count)", CheinCopy(zh: "项目", en: "Project"), hint: CheinCopy(zh: "项目 \(eventRows.count) 个，打开俱乐部管理", en: cheinCount(eventRows.count, "project", "projects") + ", open club management")) { go("club-workbench", params: clubParams) }
                        if let numbers = L08ClubNumbersHook.source(owner: role.owner, clubID: live?.clubID) {
                            L08ClubNumbersCells(clubID: numbers.clubID, pull: numbersPull, data: numbers.data)
                        }
                    } else {
                        stat(statText("3"), CheinCopy(zh: "项目", en: "Project"), hint: statHint(CheinCopy(zh: "项目 3 个，打开俱乐部管理", en: "3 projects, open club management"), CheinCopy(zh: "项目暂无数据，打开俱乐部管理", en: "Projects unavailable, open club management"))) { go("club-workbench", params: clubParams) }
                    }
                    if stats.contains("plays") {
                        stat(statText("128"), CheinCopy(zh: "游玩人次", en: "Plays"), hint: statHint(CheinCopy(zh: "游玩人次 128，查看客户", en: "128 plays, view customers"), CheinCopy(zh: "游玩人次暂无数据，查看客户", en: "Plays unavailable, view customers"))) { go("club-customers", params: clubParams) }
                        stat(statText("97"), CheinCopy(zh: "完成人次", en: "Completions"), hint: statHint(CheinCopy(zh: "完成人次 97，查看客户", en: "97 completions, view customers"), CheinCopy(zh: "完成人次暂无数据，查看客户", en: "Completions unavailable, view customers"))) { go("club-customers", params: clubParams) }
                        stat(statText("75.8%"), CheinCopy(zh: "完成率", en: "Completion rate"), hint: statHint(CheinCopy(zh: "完成率 75.8%，查看结算", en: "75.8% completion rate, view settlement"), CheinCopy(zh: "完成率暂无数据，查看结算", en: "Completion rate unavailable, view settlement"))) { go("club-settlement", params: clubParams) }
                    }
                }
                VStack(spacing: 0) {
                    ForEach(eventRows) { event in
                        Button { openProject(event.id) } label: {
                            HStack {
                                L08Text(copy: event.name, style: .body, weight: .semibold)
                                Spacer(minLength: CheinSpace.side)
                                Text(event.completion)
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinPaper.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            // Point 5: the whole row takes the tap, not only the glyphs.
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L08PressStyle())
                    }
                }
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            }
            if !hideProjects {
            L08Text(copy: CheinCopy(zh: "项目", en: "Project"), style: .footnote, weight: .semibold, color: CheinPaper.ink2)
                // Again after every read of the club (its events) and each time 管理 shows, until one succeeds.
                .task(id: "\(live?.clubID ?? "")|\(eventRows.map(\.id).joined(separator: ","))") { await loadGameTopics() }
            VStack(spacing: 0) {
                ForEach(eventRows) { event in
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        Button { openProject(event.id) } label: {
                            HStack(alignment: .center, spacing: CheinSpace.side) {
                                projectPicture(event)
                                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                    L08Text(copy: event.name, style: .body, weight: .semibold)
                                    // QA-114: an unknown sign-up count drops its segment instead of reading "— 人报名".
                                    L08Text(
                                        copy: event.signupCount.isEmpty
                                            ? event.whenLabel
                                            : CheinCopy(
                                                zh: "\(event.whenLabel.zh) · \(event.signupCount) 人报名",
                                                en: "\(event.whenLabel.en) · \(event.signupCount) signed up"
                                            ),
                                        style: .footnote,
                                        color: CheinPaper.ink2
                                    )
                                }
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: "chevron.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinPaper.ink3)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            // Point 5: the label had no hit shape, so only the name, the line and the picture took a
                            // tap; the empty middle of the row (and a live row whose picture never drew) did nothing.
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L08PressStyle())
                        HStack(spacing: CheinSpace.side) {
                            // 活动导演台: a manager with 导演台 on a game theme; live only while this build reads the console.
                            if L08DirectorEntry.shows(director: perms.director, game: isGame(event), live: live != nil, canRead: CheinDirector.canRead) {
                                miniCapsule(CheinCopy(zh: "活动导演台", en: "Event director desk")) {
                                    openDirector(event)
                                }
                                .disabled(directorBusy != nil)
                                .overlay(alignment: .trailing) {
                                    if directorBusy == event.id { ProgressView().padding(.trailing, CheinRadius.xs) }
                                }
                            }
                            if perms.events || perms.activities || perms.director {
                                miniCapsule(CheinCopy(zh: "场次工具", en: "Session tools")) {
                                    toolsTopic = event.id
                                    sheet = .sessionTools
                                }
                            }
                        }
                    }
                    .padding(CheinSpace.side)
                }
                if perms.publish {
                    CheinRow(CheinCopy(zh: "发布主题", en: "Publish theme").text(lang)) { sheet = .publish }
                    if CheinSessionPage.activityPublishShown {
                        CheinRow(CheinCopy(zh: "发布活动", en: "Publish event").text(lang)) { publishActivity() }
                    }
                }
            }
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            }
            // Point 1 (12-22): all five folds are samples; a live owner sees none of them.
            if !L08ManageLive.ownerFolds(owner: role.owner, live: live != nil).isEmpty {
                fold("editions", CheinCopy(zh: "自由探索期次", en: "Free Explore sessions")) {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L08Text(copy: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), style: .body, weight: .bold)
                        L08Text(copy: CheinCopy(zh: "12月20日 · 执行俱乐部期次", en: "Dec 20 · run a club session"), style: .footnote, color: CheinPaper.ink2)
                        Button { session.showShare(shareLine) } label: {
                            Text(CheinCopy(zh: "带票分享", en: "Share with ticket").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinPaper.onPrimary)
                                .frame(minHeight: CheinHit.minimum)
                                .padding(.horizontal, CheinSpace.side)
                                .background(CheinPaper.primary, in: Capsule())
                        }
                        .buttonStyle(L08PressStyle())
                    }
                }
                fold("merchants", CheinCopy(zh: "可对接商家", en: "Merchants you can connect with")) {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        CheinRow(CheinCopy(zh: "我的合作", en: "My partnerships").text(lang)) { sheet = .coop }
                        CheinField(CheinCopy(zh: "搜商家名 / 承接能力 / 地区", en: "Search merchant name / capability / region").text(lang), text: $merchantQuery)
                            .accessibilityLabel(Text(CheinCopy(zh: "搜索商家", en: "Search merchants").text(lang)))
                        ForEach(merchants.filter { merchantMatches($0) }, id: \.0.zh) { merchant in
                            Button { go("merchant-intro", params: ["name": merchant.0.zh]) } label: {
                                HStack(alignment: .center, spacing: CheinRadius.s) {
                                    L08Thumb(path: "clubs-a/mer1.jpg", width: 44, height: 44, radius: CheinRadius.s)
                                    VStack(alignment: .leading, spacing: 2) {
                                        L08Text(copy: merchant.0, style: .body, weight: .semibold)
                                        L08Text(copy: merchant.1, style: .footnote, color: CheinPaper.ink2)
                                    }
                                    Spacer(minLength: CheinRadius.xs)
                                    Image(systemName: "chevron.right")
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinPaper.ink3)
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L08PressStyle())
                            .transition(.opacity)
                        }
                        if merchants.filter({ merchantMatches($0) }).isEmpty {
                            L08Text(copy: CheinCopy(zh: "没有匹配的商家，换个关键词试试", en: "No matching merchants. Try another keyword"), style: .footnote, color: CheinPaper.ink2)
                        }
                    }
                }
                fold("coop-pool", CheinCopy(zh: "可对接的活动", en: "Events you can connect with")) {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        coopPool
                        takenPool
                    }
                    .padding(.bottom, 14)
                }
                fold("received", CheinCopy(zh: "收到的合作邀约", en: "Received collaboration invites")) {
                    CheinRow(CheinCopy(zh: "待你回应", en: "Awaiting your response").text(lang), subtitle: CheinCopy(zh: "老码头咖啡", en: "Old Dock Coffee").text(lang), value: CheinCopy(zh: "12月9日", en: "Dec 9").text(lang)) {
                        sheet = .coop
                    }
                }
                fold("sent", CheinCopy(zh: "我发出的邀约", en: "Invites I sent")) {
                    CheinRow(CheinCopy(zh: "商家已接受", en: "Merchant accepted").text(lang), subtitle: CheinCopy(zh: "葱油拌面铺 · 外滩夜行档案", en: "Scallion oil noodle shop · Bund Night Walk files").text(lang), value: CheinCopy(zh: "12月6日", en: "Dec 6").text(lang)) {
                        sheet = .coop
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinPaper.ground)
    }

    /// A 项目 row's 56 pt picture. Live: the theme cover, or the shared stand-in when it has none. Samples: the
    /// prototype picture.
    @ViewBuilder private func projectPicture(_ event: L08Event) -> some View {
        if live != nil {
            CheinRemotePicture(url: L08ManageLive.remoteCover(event.picture), mode: .fill, symbol: "photo",
                               fill: CheinPaper.card, ink: CheinPaper.ink2)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                .accessibilityHidden(true)
        } else {
            L08Thumb(path: event.picture, width: 56, height: 56, radius: CheinRadius.s)
        }
    }

    /// `hideProjects`: the owner's publish stage with no theme yet shows only the 发布主题 card.
    private var hideProjects: Bool {
        role.owner && role.stage == .publish && (eventsHidden || club.topics == 0)
    }

    /// `owner-primary` in `detail.js`: each stage's primary button.
    private func ownerPrimary(_ stage: L08OwnerStage) {
        switch stage {
        case .loading, .review, .saleReview, .admin:
            return
        case .error:
            withAnimation(CheinMotion.push) { roleState = "owner" }
        case .publish:
            sheet = .publish
        case .invite, .recruit, .contract:
            // recruit / contract open merchantinfo in the mini-program; this lands on 可对接商家 (see N2 report).
            openFold("merchants")
            session.say(CheinCopy(zh: "选一家商家，进主页发起合作", en: "Pick a merchant, then open their page to propose a collaboration"))
        case .run, .execution:
            go("club-event-ops", params: clubParams)
        case .accepted:
            openProject(eventRows.first?.id ?? "a1")
        case .price:
            // topic-pricing has no server behind it (#933): samples only (live owners never reach .price, see
            // L08ManageLive.stage, and this guard keeps it so).
            guard live == nil else { return }
            go("topic-pricing", params: ["id": eventRows.first?.id ?? "a1"])
        case .pending:
            openFold("sent")
        case .coop:
            openFold("received")
        }
    }

    private func openFold(_ key: String) {
        withAnimation(CheinMotion.push) { folds = [key] }
        scrollTarget = "fold-\(key)"
    }

    /// 活动导演台 on a game project: the review host opens the sample 选择场次. Live: the theme's sessions are read
    /// (the row is busy meanwhile); one opens the page, several open 选择场次, none / a failed read show in the sheet.
    private func openDirector(_ event: L08Event) {
        directorTopic = event.id
        picksRoster = false
        guard live != nil else {
            sheet = .directorPick
            return
        }
        Task { @MainActor in await readDirectorSessions(topic: event.id, opensSheet: true) }
    }

    /// 现场名册与核销: the page lists the people of one session, so the session comes first. Live: 选择场次 with the
    /// sessions of these themes; a single one opens at once. The review host opens the page, as the prototype does.
    private func openRoster(_ topics: [String]) {
        guard live != nil else {
            sheet = nil
            go("club-event-ops", params: clubParams)
            return
        }
        guard directorBusy == nil else { return }
        picksRoster = true
        rosterTopics = L08DirectorEntry.uniqueTopics(topics)
        rosterPartlyFailed = false
        directorSessions = .loading
        sheet = .directorPick
        Task { @MainActor in await readRosterSessions() }
    }

    private func readRosterSessions() async {
        guard directorBusy == nil else { return }
        guard let data = CheinData.resolve(L08DirectorEntryData.self), !club.id.isEmpty else {
            directorSessions = .failed(message: "")
            return
        }
        directorBusy = "roster"
        let clubID: String = club.id
        // The themes at the same time (a few at once), the answers in the themes' order.
        let loads: [CheinLoad<[L08DirectorSession]>] = await L08DirectorEntry.readAll(rosterTopics) { (topic: String) in
            await data.l08DirectorSessions(clubID: clubID, topicID: topic)
        }
        directorBusy = nil
        // Closed meanwhile: nothing opens by itself.
        guard picksRoster, sheet?.id == L08DetailSheet.directorPick.id else { return }
        directorSessions = L08DirectorEntry.merged(loads)
        rosterPartlyFailed = L08DirectorEntry.partlyFailed(loads)
        if case .open(let activityID) = L08DirectorEntry.rosterNext(loads) { openRosterSession(activityID) }
    }

    /// `club-event-ops` with the session: 本场名册 and 本场管理.
    private func openRosterSession(_ activityID: Int) {
        var rows: [L08DirectorSession] = []
        if case .loaded(let loaded)? = directorSessions { rows = loaded }
        goAfterSheet("club-event-ops", params: L08DirectorEntry.rosterParams(clubID: club.id, activityID: activityID, rows: rows))
    }

    private func readDirectorSessions(topic: String, opensSheet: Bool) async {
        guard directorBusy == nil, let data = CheinData.resolve(L08DirectorEntryData.self), !club.id.isEmpty, !topic.isEmpty else { return }
        directorBusy = topic
        let load: CheinLoad<[L08DirectorSession]> = await data.l08DirectorSessions(clubID: club.id, topicID: topic)
        directorBusy = nil
        switch L08DirectorEntry.next(load) {
        case .open(let activityID):
            goAfterSheet("club-director", params: L08DirectorEntry.params(clubID: club.id, topicID: topic, activityID: activityID))
        case .pick(let rows):
            directorSessions = .loaded(rows)
            if opensSheet { sheet = .directorPick }
        case .none:
            directorSessions = .empty
            if opensSheet { sheet = .directorPick }
        case .failed:
            directorSessions = .failed(message: "")
            if opensSheet { sheet = .directorPick }
        }
    }

    /// The game module of a project: the sample's own flag; live, the server's `gameModuleEnabled` (`gameTopics`).
    private func isGame(_ event: L08Event) -> Bool {
        guard live != nil else { return event.game }
        return gameTopics?.contains(event.id) ?? false
    }

    /// Live: which themes have the game module on, read once per club for a manager holding 导演台.
    private func loadGameTopics() async {
        guard let live, role.perms.director, CheinDirector.canRead, gameTopics == nil,
              let data = CheinData.resolve(L08DirectorEntryData.self), !live.clubID.isEmpty else { return }
        gameTopics = await data.l08GameTopicIDs(clubID: live.clubID)
        #if DEBUG
        // `club-detail@live-director-pick`: the sheet with the scripted theme's sessions.
        if L08LiveSample.opensDirectorPick, let first = eventRows.first(where: { isGame($0) }) {
            L08LiveSample.opensDirectorPick = false
            openDirector(first)
        }
        // `club-detail@live-roster-partial`: 现场名册与核销 with one theme read and the others failed.
        if L08LiveSample.opensRosterPick, !eventRows.isEmpty {
            L08LiveSample.opensRosterPick = false
            openRoster(eventRows.map(\.id))
        }
        #endif
    }

    /// `.clubs-a-pool`: 圣诞颂歌 · 城市夜游 (开放承接) with 申请带队 → 提交中… → 查看申请.
    private var coopPool: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                L08Text(copy: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), style: .body, weight: .bold)
                Spacer(minLength: CheinRadius.xs)
                L08Text(copy: CheinCopy(zh: "开放承接", en: "Open for takers"), style: .caption, weight: .semibold, color: CheinColor.success)
                    .padding(.horizontal, CheinRadius.xs)
                    .padding(.vertical, 2)
                    .background(CheinColor.success.opacity(0.16), in: Capsule())
            }
            L08Text(copy: CheinCopy(zh: "城瘾官方 发布", en: "Chein Official posted"), style: .footnote, color: CheinPaper.ink2)
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                L08Text(copy: CheinCopy(zh: "12月18日截止", en: "Closes Dec 18"), style: .caption, color: CheinPaper.ink3)
                Spacer(minLength: CheinRadius.xs)
                Button {
                    if leadApplied {
                        sheet = .coop
                    } else if !leadBusy {
                        leadBusy = true
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(900))
                            leadBusy = false
                            leadApplied = true
                            session.say(CheinCopy(zh: "已申请带队，等待发布方确认", en: "Requested to lead; waiting for the publisher to confirm"))
                        }
                    }
                } label: {
                    Text((leadBusy ? CheinCopy(zh: "提交中…", en: "Submitting…") : leadApplied ? CheinCopy(zh: "查看申请", en: "View request") : CheinCopy(zh: "申请带队", en: "Apply to lead")).text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: 30)
                        .background(CheinPaper.primary, in: Capsule())
                        .opacity(leadBusy ? 0.6 : 1)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .contentTransition(.opacity)
                }
                .buttonStyle(L08PressStyle())
                .disabled(leadBusy)
            }
        }
        .padding(CheinRadius.s)
        .background(CheinColor.secondaryFill.opacity(0.5), in: CheinRadius.continuous(CheinRadius.s))
    }

    /// The second pool card is dimmed (opacity .55): 高温末日逃生, 已被承接, 已截止 — nothing to press.
    private var takenPool: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                L08Text(copy: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), style: .body, weight: .bold)
                Spacer(minLength: CheinRadius.xs)
                L08Text(copy: CheinCopy(zh: "已被承接", en: "Already taken"), style: .caption, weight: .semibold, color: CheinPaper.ink2)
                    .padding(.horizontal, CheinRadius.xs)
                    .padding(.vertical, 2)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            L08Text(copy: CheinCopy(zh: "已截止", en: "Closed"), style: .caption, color: CheinPaper.ink3)
        }
        .padding(CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.secondaryFill.opacity(0.5), in: CheinRadius.continuous(CheinRadius.s))
        .opacity(0.55)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(zh: "高温末日逃生，已被承接，已截止", en: "Heatwave Escape, already taken, closed").text(lang)))
    }

    private func merchantMatches(_ merchant: (CheinCopy, CheinCopy)) -> Bool {
        let query = merchantQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let blob = [merchant.0.zh, merchant.0.en, merchant.1.zh, merchant.1.en].joined(separator: " ")
        return blob.localizedCaseInsensitiveContains(query)
    }

    private func miniCapsule(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L08PressStyle())
    }

    private var merchants: [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "老码头咖啡", en: "Old Dock Coffee"), CheinCopy(zh: "外滩 · 可承接 30 人 · 营业中", en: "The Bund · Hosts up to 30 · Open")),
            (CheinCopy(zh: "葱油拌面铺", en: "Scallion oil noodle shop"), CheinCopy(zh: "北外滩 · 可承接 12 人 · 营业中", en: "North Bund · Hosts up to 12 · Open")),
            (CheinCopy(zh: "胶片冲印社", en: "Film developing lab"), CheinCopy(zh: "苏州河 · 可承接 8 人 · 休息中", en: "Suzhou Creek · hosts up to 8 · resting"))
        ]
    }

    private func quick(_ symbol: String, _ title: CheinCopy, access: CheinCopy? = nil, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                    .font(.chein(.title3))
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(.ultraThinMaterial, in: Circle())
                    .l08GlassIn()
                L08Text(copy: title, style: .caption)
                    .multilineTextAlignment(.center)
                    .lineLimit(typeSize.isAccessibilitySize ? 4 : 2)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(CheinPaper.ink)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(Text((access ?? title).text(lang)))
    }

    private func stat(_ value: String, _ title: CheinCopy, hint: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap) {
                Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinPaper.ink)
                L08Text(copy: title, style: .caption, color: CheinPaper.ink3)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, 4)
            .padding(.vertical, CheinRadius.s)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(hint.text(lang)))
    }

    private func fold<Inner: View>(_ key: String, _ title: CheinCopy, @ViewBuilder inner: () -> Inner) -> some View {
        let open = folds.contains(key)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            Button {
                withAnimation(CheinMotion.push) {
                    if folds.contains(key) { folds.remove(key) } else { folds = [key] }
                }
            } label: {
                HStack {
                    L08Text(copy: title, style: .body, weight: .semibold)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .rotationEffect(.degrees(open ? 90 : 0))
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L08PressStyle())
            .accessibilityValue(Text((open ? CheinCopy(zh: "已展开", en: "Expanded") : CheinCopy(zh: "已收起", en: "Collapsed")).text(lang)))
            if open {
                inner()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .id("fold-\(key)")
    }

    /// A glass menu is over the page: ⋯ of the club, a post or an event.
    private var menuShown: Bool {
        switch sheet {
        case .postMenu, .eventMenu, .holdPost, .holdEvent: return true
        default: return false
        }
    }

    private var joinBar: some View {
        let pending = role.kind == "pending"
        let title: CheinCopy = {
            if pending { return CheinCopy(zh: "等待主理人审核", en: "Awaiting host review") }
            if joinPhase == 2 { return CheinCopy(zh: "已加入", en: "Joined") }
            if club.joinPolicy == 1 {
                return roleState == "rejected"
                    ? CheinCopy(zh: "重新申请", en: "Reapply")
                    : CheinCopy(zh: "申请加入", en: "Request to join")
            }
            return CheinCopy(zh: "加入", en: "Join")
        }()
        return L08DtJoinPill(
            title: title.text(lang),
            pending: pending,
            busy: joinPhase == 1,
            done: joinPhase == 2,
            reason: pending
                ? CheinCopy(zh: "通过审核后才能查看成员名单和使用成员功能。", en: "You can view the member list and use member features after approval.").text(lang)
                : nil,
            access: CheinCopy(zh: "加入俱乐部", en: "Join club").text(lang)
        ) {
            guard !pending, joinPhase == 0 else { return }
            if club.joinPolicy == 1 {
                sheet = .applyJoin
            } else if let liveData, let live {
                withAnimation(CheinMotion.press) { joinPhase = 1 }
                Task { @MainActor in
                    var result: L08WriteResult = await liveData.clubAction(clubID: live.clubID, kind: .join, message: "")
                    // As 退出: a join without a readable answer is checked by a club read, so a landed join is not
                    // offered again as 加入 (a second tap would be answered as a refusal).
                    if case .unknown = result, case .loaded(let fresh) = await liveData.clubDetail(clubID: live.clubID),
                       L08WriteCheck.landed(.join, fresh: fresh) { result = .done }
                    guard result == .done else {
                        withAnimation(CheinMotion.push) { joinPhase = 0 }
                        sayWrite(result)
                        return
                    }
                    withAnimation(CheinMotion.pop) { joinPhase = 2 }
                    joinSuccess += 1
                    memberShift += 1
                    try? await Task.sleep(for: .milliseconds(900))
                    withAnimation(CheinMotion.push) {
                        roleState = "normal"
                        joinPhase = 0
                        tab = L08Role(state: "normal").defaultTab
                    }
                    sheet = .welcome
                }
            } else {
                withAnimation(CheinMotion.press) { joinPhase = 1 }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(800))
                    withAnimation(CheinMotion.pop) { joinPhase = 2 }
                    joinSuccess += 1
                    try? await Task.sleep(for: .milliseconds(900))
                    withAnimation(CheinMotion.push) {
                        roleState = "normal"
                        joinPhase = 0
                        tab = L08Role(state: "normal").defaultTab
                    }
                    sheet = .welcome
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent)
    }

    /// Sheets that had only the drag indicator get the kit's close at the leading edge (UI-STANDARD §4.2).
    private func closesWithKit(_ item: L08DetailSheet) -> Bool {
        switch item {
        case .settings, .poster, .publish, .projectTools, .sessionTools: return true
        default: return false
        }
    }

    @ViewBuilder private func sheetBody(_ item: L08DetailSheet) -> some View {
        let menu = VStack(alignment: .leading, spacing: CheinSpace.side) {
            if closesWithKit(item) {
                CheinGlassClose { sheet = nil }
                    .padding(.horizontal, CheinSpace.side)
            }
            switch item {
                case .settings: settingsSheet
                case .welcomeNote: welcomeNoteSheet
                case .applyJoin: applySheet
                case .welcome: welcomeSheet
                case .postMenu(let id):
                    if id == "club-more" { clubMoreSheet } else { postMenuSheet(id) }
                case .history: historySheet
                case .editPost: editSheet
                case .sort: sortSheet
                case .scan: scanSheet
                case .openSession: openSessionSheet
                case .publish: publishSheet
                case .coop: coopSheet
                case .poster: posterSheet
                case .photo(let save): photoSheet(save: save)
                case .projectTools: projectToolsSheet
                case .sessionTools: sessionToolsSheet
                case .eventMenu(let id): eventMenuSheet(id)
                case .createTheme: createThemeSheet
                case .repost(let id): repostSheet(id)
                case .holdPost(let id): L08DtMenuList(title: nil, items: afterClosing(postHoldItems(id)), close: { sheet = nil }, cancels: false)
                case .holdEvent(let id): L08DtMenuList(title: nil, items: afterClosing(eventHoldItems(id)), close: { sheet = nil }, cancels: false)
                case .photoMore: photoMoreMenu
                case .directorPick:
                    L08DirectorPick(
                        sessions: live == nil ? nil : (directorSessions ?? .loading),
                        onRetry: live == nil ? nil : {
                            Task { @MainActor in
                                if picksRoster { await readRosterSessions() } else { await readDirectorSessions(topic: directorTopic, opensSheet: false) }
                            }
                        },
                        busy: directorBusy != nil,
                        partlyFailed: picksRoster && rosterPartlyFailed,
                        onClose: { sheet = nil }
                    ) { activityID, next in
                        if picksRoster, let session = Int(activityID) {
                            openRosterSession(session)
                            return
                        }
                        sheet = nil
                        go("club-director", state: next, params: ["clubId": club.id, "topicId": directorTopic, "activityId": activityID])
                    }
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.vertical, CheinSpace.side)
        if item.isMenu {
            // As tall as its rows (QA-448).
            menu.cheinSheetBody()
        } else {
            ScrollView { menu }
                .scrollBounceBehavior(.basedOnSize)
                .background { if case .createTheme = item { sheetFill(item).ignoresSafeArea() } }
        }
    }

    /// What 发给朋友 sends: the live club with its server id; nil for a sample club.
    private var friendRequest: CheinSendToChatRequest? {
        guard let live else { return nil }
        return L08SendToChat.request(clubID: live.clubID, club: club, picture: coverPath, lang: lang)
    }

    private var shareLine: CheinCopy {
        CheinCopy(zh: "在城瘾搜索「\(club.name.zh)」加入俱乐部", en: "Search “\(club.name.en)” in Chein to join the club")
    }

    /// Long-press lift menu on a club post (zz-ix `.th-post`): 分享 / 收藏 / 复制链接 / 不感兴趣 / 举报.
    /// Live keeps only what reaches the server or the system: 分享 and 举报.
    private func postHoldItems(_ id: String) -> [L08DtMenuItem] {
        if live != nil {
            return [
                L08DtMenuItem(title: CheinCopy(zh: "分享", en: "Share"), symbol: "square.and.arrow.up") { session.showShare(shareLine) },
                L08DtMenuItem(title: CheinCopy(zh: "举报", en: "Report"), symbol: "exclamationmark.triangle", destructive: true) { askReport(postID: id) }
            ]
        }
        return [
            L08DtMenuItem(title: CheinCopy(zh: "分享", en: "Share"), symbol: "square.and.arrow.up") { session.showShare(shareLine) },
            L08DtMenuItem(title: CheinCopy(zh: "收藏", en: "Save"), symbol: "star", haptic: .light) {
                session.say(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Me → Saved"))
            },
            L08DtMenuItem(title: CheinCopy(zh: "复制链接", en: "Copy link"), symbol: "link") { session.say(L08Strings.copied) },
            L08DtMenuItem(title: CheinCopy(zh: "不感兴趣", en: "Not interested"), symbol: "xmark") {
                session.say(CheinCopy(zh: "将减少类似内容", en: "We'll show less like this"))
            },
            L08DtMenuItem(title: CheinCopy(zh: "举报", en: "Report"), symbol: "exclamationmark.triangle", destructive: true) {
                if live == nil { go("report", params: ["kind": "post", "id": id]) } else { askReport(postID: id) }
            }
        ].filter { CheinData.samplesAllowed || $0.title.zh != "复制链接" }  // nothing is copied: previews only
    }

    /// Long-press lift menu on a club event card (zz-ix default menu): 分享 / 收藏 / 复制链接 / 预览 / 不感兴趣.
    private func eventHoldItems(_ id: String) -> [L08DtMenuItem] {
        if live != nil {
            return [
                L08DtMenuItem(title: CheinCopy(zh: "分享", en: "Share"), symbol: "square.and.arrow.up") { session.showShare(shareLine) },
                L08DtMenuItem(title: CheinCopy(zh: "预览", en: "Preview"), symbol: "eye") { openTheme(id) }
            ]
        }
        return [
            L08DtMenuItem(title: CheinCopy(zh: "分享", en: "Share"), symbol: "square.and.arrow.up") { session.showShare(shareLine) },
            L08DtMenuItem(title: CheinCopy(zh: "收藏", en: "Save"), symbol: "star", haptic: .light) {
                session.say(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Me → Saved"))
            },
            L08DtMenuItem(title: CheinCopy(zh: "复制链接", en: "Copy link"), symbol: "link") { session.say(L08Strings.copied) },
            L08DtMenuItem(title: CheinCopy(zh: "预览", en: "Preview"), symbol: "eye") { go("activity-detail", params: ["id": id, "clubId": club.id]) },
            L08DtMenuItem(title: CheinCopy(zh: "不感兴趣", en: "Not interested"), symbol: "xmark") {
                session.say(CheinCopy(zh: "将减少类似内容", en: "We'll show less like this"))
            }
        ].filter { CheinData.samplesAllowed || $0.title.zh != "复制链接" }  // nothing is copied: previews only
    }

    private func sheetFill(_ item: L08DetailSheet) -> Color {
        if case .createTheme = item, themePalette.indices.contains(themeColor) {
            return themePalette[themeColor].fill
        }
        return CheinPaper.ground
    }

    /// `settingsSheet(c)`: rows follow the role's gates; `full` is the owner or the unscoped 管理员.
    private var fullManager: Bool { role.owner || roleState == "admin" }
    private var projectToolsVisible: Bool {
        let p = role.perms
        return p.publish || role.owner || fullManager || p.events || p.activities
    }

    private var settingsSheet: some View {
        let p = role.perms
        let full = fullManager
        let scan = L08ManageLive.scanShown(p.scan, live: live != nil)
        let showProject = p.customers || role.owner || p.activities || projectToolsVisible || (scan && !full) || (p.code && !full)
        let showMembers = full || p.members || p.roles || p.govern
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "俱乐部设置", en: "Club settings"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            if showProject {
                L08SectionTitle(copy: CheinCopy(zh: "客户与项目", en: "Customers & projects"))
                L08Group {
                    if p.customers {
                        CheinRow(CheinCopy(zh: "查看客户", en: "View customer").text(lang), value: sampleValue(CheinCopy(zh: "41 人", en: "41 people").text(lang))) { goAfterSheet("club-customers", params: clubParams) }
                        CheinRow(CheinCopy(zh: "报名名册", en: "Sign-up roster").text(lang), value: "\(club.topics)") { goAfterSheet("club-enroll", params: clubParams) }
                    }
                    if role.owner || p.activities {
                        CheinRow(CheinCopy(zh: "活动运营", en: "Event operations").text(lang)) { goAfterSheet("club-event-ops", params: clubParams) }
                    }
                    if projectToolsVisible {
                        CheinRow(CheinCopy(zh: "项目工具", en: "Project tools").text(lang)) { sheet = .projectTools }
                    }
                    if scan && !full {
                        CheinRow(CheinCopy(zh: "扫码核销", en: "Scan to redeem").text(lang)) {
                            sheet = nil
                            askCamera()
                        }
                    }
                    if p.code && !full {
                        CheinRow(CheinCopy(zh: "出示团码", en: "Show group code").text(lang)) {
                            goAfterSheet("club-group-code", state: "ready", params: clubParams)
                        }
                    }
                }
            }
            if showMembers {
                L08SectionTitle(copy: CheinCopy(zh: "成员与权限", en: "Members & permissions"))
                L08Group {
                    if full {
                        CheinRow(CheinCopy(zh: "入会申请", en: "Join request").text(lang), value: club.pending > 0 ? CheinCopy(zh: "\(club.pending) 条待处理", en: "\(club.pending) pending").text(lang) : nil) {
                            goAfterSheet("club-join-requests", state: club.pending > 0 ? "normal" : "empty", params: clubParams)
                        }
                    }
                    if full || p.members || p.roles {
                        CheinRow(CheinCopy(zh: "成员管理", en: "Member management").text(lang), value: CheinCopy(zh: "\(club.members) 人", en: "\(cheinCount(club.members, "person", "people"))").text(lang)) {
                            goAfterSheet("club-members", state: "manage", params: ["id": club.id])
                        }
                    }
                    if p.roles {
                        CheinRow(CheinCopy(zh: "角色与权限", en: "Roles and permissions").text(lang), value: sampleValue("2")) { goAfterSheet("club-roles", params: clubParams) }
                    }
                    if role.owner || p.govern {
                        CheinRow(CheinCopy(zh: "成员治理", en: "Member governance").text(lang)) { goAfterSheet("club-governance", params: clubParams) }
                    }
                    if full {
                        CheinRow(CheinCopy(zh: "通知成员", en: "Notify members").text(lang)) { goAfterSheet("club-notify", params: clubParams) }
                    }
                    if role.owner && badgesShown {
                        CheinRow(CheinCopy(zh: "俱乐部勋章", en: "Club badges").text(lang)) { goAfterSheet("club-badges", params: clubParams) }
                    }
                }
            }
            if role.owner {
                // These toggles and the welcome note only change local state (no club-settings write yet): sample clubs only.
                if live == nil {
                L08SectionTitle(copy: CheinCopy(zh: "开放设置", en: "Open settings"))
                L08Group {
                    Toggle(isOn: $publicClub) { L08Text(copy: CheinCopy(zh: "俱乐部公开可见", en: "Club is publicly visible")) }
                        .toggleStyle(.chein)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    Toggle(isOn: $merchantOpen) { L08Text(copy: CheinCopy(zh: "开放商家承接", en: "Open to merchants")) }
                        .toggleStyle(.chein)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    Toggle(isOn: $membersPost) { L08Text(copy: CheinCopy(zh: "允许成员发帖", en: "Allow members to post")) }
                        .toggleStyle(.chein)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    CheinRow(CheinCopy(zh: "入会欢迎语", en: "Welcome message for new members").text(lang), subtitle: welcomeText.isEmpty ? CheinCopy(zh: "未设置", en: "Not set").text(lang) : welcomeText) {
                        welcomeDraft = welcomeText
                        sheet = .welcomeNote
                    }
                }
                }
                // Payouts are off in 1.0: 经营 · 俱乐部分润 (club-settlement) only in the review host.
                if live == nil {
                    L08SectionTitle(copy: CheinCopy(zh: "经营", en: "Business"))
                    L08Group {
                        CheinRow(CheinCopy(zh: "俱乐部分润", en: "Club revenue share").text(lang), value: sampleValue("¥1,286.00")) { goAfterSheet("club-settlement", params: clubParams) }
                    }
                }
            }
            if full {
                L08SectionTitle(copy: CheinCopy(zh: "俱乐部资料", en: "Club profile"))
                L08Group {
                    CheinRow(CheinCopy(zh: "编辑资料", en: "Edit profile").text(lang)) { goAfterSheet("club-edit", params: ["id": club.id]) }
                }
            }
        }
    }

    /// The sheets with typed text that a swipe-down would lose.
    private func holdsDraft(_ item: L08DetailSheet) -> Bool {
        switch item {
        case .welcomeNote:
            return welcomeDraft != welcomeText
        case .applyJoin:
            return !applyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .editPost(let id):
            return editBuffer != (posts.first(where: { $0.id == id })?.body(lang) ?? "")
        default:
            return false
        }
    }

    private var welcomeNoteSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "入会欢迎语", en: "Welcome message for new members"), style: .title3, weight: .bold)
            ZStack(alignment: .topLeading) {
                TextEditor(text: $welcomeDraft)
                    .font(.chein(.body))
                    .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                    .padding(CheinSpace.side)
                    .scrollContentBackground(.hidden)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: welcomeDraft) { _, value in
                        if value.count > 120 { welcomeDraft = String(value.prefix(120)) }
                    }
                if welcomeDraft.isEmpty {
                    Text(CheinCopy(zh: "新成员加入后会先看到这句话", en: "New members see this message first when they join").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinPaper.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                        .allowsHitTesting(false)
                }
            }
            HStack {
                L08Text(copy: CheinCopy(zh: "只展示给新加入的成员", en: "Shown only to new members"), style: .footnote, color: CheinPaper.ink2)
                Spacer(minLength: CheinSpace.side)
                Text("\(welcomeDraft.count)/120")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
            }
            CheinFormConfirm(isComplete: true, missing: "") { saveWelcome() }
            L08DtBusyPill(title: CheinCopy(zh: "保存", en: "Save").text(lang), busy: busyKey == "welcome") { saveWelcome() }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var applySheet: some View {
        let trimmed = applyText.trimmingCharacters(in: .whitespacesAndNewlines)
        let missing = trimmed.isEmpty
            ? CheinCopy(zh: "请写一句申请说明", en: "Write a line for your request")
            : CheinCopy(zh: "最多 60 字", en: "Up to 60 characters")
        let complete = !trimmed.isEmpty && trimmed.count <= 60
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "申请加入", en: "Request to join"), style: .title3, weight: .bold)
            L08Text(
                copy: CheinCopy(
                    zh: "给主理人说一句吧，比如你是谁、想跟哪种局（必填，60 字内）。",
                    en: "Say a few words to the host, such as who you are and what kind of games you want to join (required, within 60 characters)."
                ),
                style: .subhead,
                color: CheinPaper.ink2
            )
            ZStack(alignment: .topLeading) {
                TextEditor(text: $applyText)
                    .font(.chein(.body))
                    .frame(minHeight: CheinSpace.fieldHeight + CheinSpace.rowHeight)
                    .padding(CheinSpace.side)
                    .scrollContentBackground(.hidden)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
                    .overlay {
                        CheinRadius.continuous(CheinRadius.m)
                            .stroke(CheinColor.destructive, lineWidth: 1)
                            .opacity(trimmed.count > 60 || (applyTried && trimmed.isEmpty) ? 1 : 0)
                    }
                if applyText.isEmpty {
                    Text(CheinCopy(zh: "朋友推荐来的，想跟一次夜行", en: "Recommended by a friend, wants to join a night walk").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinPaper.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                        .allowsHitTesting(false)
                }
            }
            HStack {
                if trimmed.count > 60 {
                    L08Text(copy: CheinCopy(zh: "最多 60 字", en: "Up to 60 characters"), style: .footnote, color: CheinColor.destructive)
                } else if trimmed.isEmpty && applyTried {
                    L08Text(copy: CheinCopy(zh: "请写一句申请说明", en: "Write a line for your request"), style: .footnote, color: CheinColor.destructive)
                }
                Spacer(minLength: CheinSpace.side)
                Text("\(trimmed.count)/60")
                    .font(.chein(.footnote))
                    .foregroundStyle(trimmed.count > 60 ? CheinColor.destructive : CheinPaper.ink3)
            }
            CheinFormConfirm(isComplete: complete, missing: missing.text(lang)) { submitApply() }
            HStack(spacing: 10) {
                CheinButton(L08Strings.cancel.text(lang), kind: .secondary) { sheet = nil }
                L08DtBusyPill(title: CheinCopy(zh: "提交申请", en: "Submit request").text(lang), busy: busyKey == "apply") { submitApply() }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var welcomeSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "欢迎加入「\(club.name.zh)」", en: "Welcome to “\(club.name.en)”"), style: .title3, weight: .bold)
            if !welcomeText.isEmpty {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L08Text(copy: CheinCopy(zh: "主理人说", en: "The host says"), style: .caption, color: CheinPaper.ink2)
                    L08Text(copy: CheinCopy(zh: welcomeText, en: welcomeText))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            }
            bullet(CheinCopy(zh: "发帖文和大家聊", en: "Post to chat with everyone"), symbol: "bubble.left", index: 0)
            bullet(CheinCopy(zh: "报名俱乐部的局", en: "Club events I signed up for"), live == nil ? CheinCopy(zh: "成员优先报名、成员价 ¥58.00", en: "Member priority sign-up, member price ¥58.00") : nil, symbol: "calendar", index: 1)
            bullet(CheinCopy(zh: "认识成员、攒贡献", en: "Meet members, earn contribution"), symbol: "person.2", index: 2)
            HStack(spacing: CheinRadius.s) {
                CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { sheet = nil }
                CheinButton(CheinCopy(zh: "去看活动", en: "See events").text(lang)) {
                    sheet = nil
                    withAnimation(CheinMotion.push) { tab = 1 }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// Owner pop-up standard: leaving is a critical confirm, so it is an alert, not a sheet over the ⋯ menu.
    /// 频道管理 (MP pages/club/detail 俱乐部设置 · 成员管理 / 角色与权限 / 成员治理): the same role gates as the settings sheet.
    private var channelAdminRows: [L08ChannelAdminRow] {
        let p = role.perms
        var rows: [L08ChannelAdminRow] = [
            // Live: the club's own group chat, as 进入频道 in the header does (not the sample channel).
            L08ChannelAdminRow(id: "chat", title: CheinCopy(zh: "进入频道", en: "Open channel"), symbol: "bubble.left.and.bubble.right") {
                openChannel()
            }
        ]
        if fullManager || p.members || p.roles {
            rows.append(L08ChannelAdminRow(id: "members", title: CheinCopy(zh: "成员管理", en: "Member management"),
                                           detail: CheinCopy(zh: "\(club.members) 人", en: "\(cheinCount(club.members, "person", "people"))"), symbol: "person.2") {
                go("club-members", state: "manage", params: ["id": club.id])
            })
        }
        if role.owner || p.roles {
            rows.append(L08ChannelAdminRow(id: "roles", title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), symbol: "person.badge.key") {
                go("club-roles", params: clubParams)
            })
        }
        if role.owner || p.govern {
            rows.append(L08ChannelAdminRow(id: "governance", title: CheinCopy(zh: "禁言与移出", en: "Mute and remove"), symbol: "hand.raised") {
                go("club-governance", params: clubParams)
            })
        }
        if !role.owner {
            rows.append(L08ChannelAdminRow(id: "leave", title: CheinCopy(zh: "退出俱乐部", en: "Leave club"), symbol: "rectangle.portrait.and.arrow.right", destructive: true) {
                askLeave()
            })
        }
        return rows
    }

    private func askLeave() {
        let rejoin = club.joinPolicy == 1
            ? CheinCopy(zh: "重新进来时，需要重新申请并等待主理人审核。", en: "When you come back in, you'll need to apply again and wait for the host to review.")
            : CheinCopy(zh: "重新进来时，点一下「加入」就能回来。", en: "When you come back in, tap Join and you're back.")
        session.ask(L08Dialog(
            title: CheinCopy(zh: "退出「\(club.name.zh)」？", en: "Leave “\(club.name.en)”?"),
            message: CheinCopy(
                zh: "会员专属活动的报名资格立即失效，已付款项不随退出自动退回。\(rejoin.zh)",
                en: "Sign-up eligibility for member-only events ends immediately; amounts already paid aren't refunded automatically. \(rejoin.en)"
            ),
            confirmTitle: CheinCopy(zh: "退出俱乐部", en: "Leave club"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: { confirmLeave() }
        ))
    }

    private func confirmLeave() {
        guard let liveData, let live else {
            leaveClub()
            return
        }
        guard busyKey == nil else { return }
        busyKey = "quit"
        Task { @MainActor in
            let result: L08WriteResult = await liveData.clubAction(clubID: live.clubID, kind: .leave, message: "")
            if case .unknown = result, case .loaded(let fresh) = await liveData.clubDetail(clubID: live.clubID) {
                // The quit can land without a readable receipt; the club read says whether the viewer is still in.
                busyKey = nil
                if fresh.joined { sayWrite(result) } else { memberShift -= 1; leaveClub() }
                return
            }
            busyKey = nil
            if result == .done { memberShift -= 1; leaveClub() } else { sayWrite(result) }
        }
    }

    private func leaveClub() {
        sheet = nil
        let review = club.joinPolicy == 1
        let next = review ? "guest-review" : "guest"
        withAnimation(CheinMotion.push) {
            roleState = next
            tab = L08Role(state: next).defaultTab
        }
        session.say(review
            ? CheinCopy(zh: "已退出俱乐部，重新申请即可回来", en: "Left the club. Apply again to come back")
            : CheinCopy(zh: "已退出俱乐部，点「加入」即可回来", en: "Left the club. Tap Join to come back"))
    }

    /// zz-club3 ⋯ next to share: 进入频道 / 生成俱乐部海报 / 举报 / 退出俱乐部 (destructive).
    private var clubMoreSheet: some View {
        // zz-club3 order: 进入频道, 生成俱乐部海报, 举报, 退出俱乐部 (destructive, last). A non-member has 举报 only.
        var items: [L08DtMenuItem] = []
        if role.joined {
            items.append(L08DtMenuItem(title: CheinCopy(zh: "进入频道", en: "Open channel")) { openChannel() })
            items.append(L08DtMenuItem(title: CheinCopy(zh: "生成俱乐部海报", en: "Create club poster"), closes: false) {
                posterStyle = 0
                sheet = .poster
            })
        }
        items.append(L08DtMenuItem(title: CheinCopy(zh: "举报", en: "Report")) {
            if let live {
                askReport(title: CheinCopy(zh: "举报俱乐部", en: "Report club"), target: Int(live.clubID).map { CheinReportTarget.club(id: $0) })
            } else {
                go("report", params: ["kind": "club", "id": club.id])
            }
        })
        if role.joined {
            items.append(L08DtMenuItem(title: CheinCopy(zh: "退出俱乐部", en: "Leave club"), destructive: true) { askLeave() })
        }
        return L08DtMenuList(title: club.name, items: afterClosing(items), close: { sheet = nil })
    }

    /// zz-fix: a club post's ⋯ holds its moderation actions (编辑 / 置顶 / 历史 / 删除 / 举报).
    private func postMenuSheet(_ id: String) -> some View {
        L08DtMenuList(title: CheinCopy(zh: "帖文", en: "Posts"), items: afterClosing(postModerationItems(id)), close: { sheet = nil })
    }

    private func postModerationItems(_ id: String) -> [L08DtMenuItem] {
        guard let post = posts.first(where: { $0.id == id }) else { return [] }
        var items: [L08DtMenuItem] = []
        // Samples change only the local list; a live club sends through L08PostManageData where its route is open.
        let open: L08PostManageOpen = manageOpen
        let viewer: String? = liveData?.viewerMemberID
        let canEdit: Bool = live == nil
            ? post.mine || (role.manage && post.notice)
            : L08PostManageRules.editShown(post, open: open, manage: role.manage, viewerID: viewer)
        if canEdit {
            items.append(L08DtMenuItem(title: CheinCopy(zh: "编辑", en: "Edit"), closes: false) {
                editBuffer = post.body(lang)
                editBase = post.body(lang)
                sheet = .editPost(id)
            })
        }
        if live == nil, role.manage && post.notice {
            let unpin = post.pinned && !noticeHidden
            items.append(L08DtMenuItem(title: unpin ? CheinCopy(zh: "取消置顶", en: "Unpin") : CheinCopy(zh: "置顶", en: "Pin")) {
                withAnimation(CheinMotion.push) { noticeHidden = unpin }
                session.say(unpin
                    ? CheinCopy(zh: "已取消置顶", en: "Unpinned")
                    : CheinCopy(zh: "已置顶为公告", en: "Pinned as announcement"))
            })
        } else if live != nil, L08PostManageRules.pinShown(post, open: open, manage: role.manage) {
            let unpin: Bool = post.pinned
            items.append(L08DtMenuItem(title: unpin ? CheinCopy(zh: "取消置顶", en: "Unpin") : CheinCopy(zh: "置顶", en: "Pin")) {
                livePostManage(.pin(!unpin), postID: id)
            })
        }
        let canHistory: Bool = live == nil
            ? L08ManageLive.historyShown(edited: post.edited, live: false)
            : L08PostManageRules.historyShown(post, open: open)
        if canHistory {
            items.append(L08DtMenuItem(title: CheinCopy(zh: "历史", en: "History"), closes: false) {
                historyPostID = id
                sheet = .history
            })
        }
        let canDelete: Bool = live == nil
            ? role.manage || post.mine
            : L08PostManageRules.deleteShown(post, open: open, manage: role.manage, viewerID: viewer)
        if canDelete {
            items.append(L08DtMenuItem(title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { confirmDeletePost(post) })
        }
        if !L08PostManageRules.mine(post, viewerID: viewer) {
            items.append(L08DtMenuItem(title: CheinCopy(zh: "举报", en: "Report"), destructive: true) {
                askReport(postID: id)
            })
            if live != nil, let author = post.authorID {
                items.append(L08DtMenuItem(title: CheinCopy(zh: "拉黑作者", en: "Block author"), destructive: true) {
                    askBlock(memberID: author, name: post.author)
                })
            }
        }
        return items
    }

    private func askReport(postID: String) {
        askReport(title: CheinCopy(zh: "举报动态", en: "Report post"), target: clubPostTarget(postID))
    }

    /// MP pages/club/governance promptAndSubmitCase: a club-page report carries a written reason (QA-048).
    /// A signed-out visitor signs in first.
    private func askReport(title: CheinCopy, target: CheinReportTarget?) {
        if live != nil, let safety = CheinSafety.data, !safety.isSignedIn {
            session.open(CheinLink.to("login"))
            return
        }
        reportingTarget = L08ReportAsk(title: title, target: target)
    }

    private func clubPostTarget(_ postID: String) -> CheinReportTarget? {
        guard let live, let clubID = Int(live.clubID), let post = Int(postID) else { return nil }
        return .clubPost(clubID: clubID, postID: post)
    }

    /// Sample clubs keep the prototype toast; a live club reports through the server or says why it can't.
    private func liveReport(_ target: CheinReportTarget?, note: String) {
        guard live != nil, let safety = CheinSafety.data else {
            // Only sample clubs (previews / CheinHost) keep the prototype receipt.
            return session.say(live == nil && CheinData.samplesAllowed ? L08Strings.reported : CheinCopy(zh: "这里暂时还不能举报", en: "Reporting isn't available here yet"))
        }
        guard let target else {
            return session.say(CheinCopy(zh: "这里暂时还不能举报", en: "Reporting isn't available here yet"))
        }
        Task { @MainActor in
            let result = await safety.report(target, reason: "其他", note: note)
            if result == .done { return session.say(L08Strings.reported) }
            let text = CheinSafety.failureText(result)
            session.say(CheinCopy(zh: text.zh, en: text.en))
        }
    }

    private func askBlock(memberID: Int, name: CheinCopy) {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "拉黑 \(name.zh)？", en: "Block \(name.en)?"),
            message: CheinCopy(zh: "拉黑后不再显示 TA 的动态，TA 也不能给你发消息。", en: "You won't see their posts, and they can't message you."),
            confirmTitle: CheinCopy(zh: "拉黑", en: "Block"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                guard let safety = CheinSafety.data else { return }
                Task { @MainActor in
                    let result = await safety.block(memberID: memberID, name: name.zh)
                    if result == .done { return session.say(CheinCopy(zh: "已拉黑，不再显示 TA 的动态", en: "Blocked. Their posts are hidden")) }
                    let text = CheinSafety.failureText(result)
                    session.say(CheinCopy(zh: text.zh, en: text.en))
                }
            }
        ))
    }

    @ViewBuilder private var historySheet: some View {
        if let live, let id = historyPostID {
            L08PostHistoryList(clubID: live.clubID, postID: id, viewer: liveData?.viewerMemberID)
        } else {
            sampleHistorySheet
        }
    }

    private var sampleHistorySheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "编辑历史", en: "Edit history"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(
                    CheinCopy(zh: "12月9日 21:40 · 第 2 版", en: "Dec 9, 21:40 · Version 2").text(lang),
                    subtitle: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。下周五换北外滩线…", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock. Next Friday we switch to the North Bund route…").text(lang)
                )
                CheinRow(
                    CheinCopy(zh: "12月9日 21:12 · 第 1 版", en: "Dec 9, 21:12 · Version 1").text(lang),
                    subtitle: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了。", en: "Last night's Bund Night Walk route was so much fun.").text(lang)
                )
            }
        }
    }

    private var editSheet: some View {
        let complete = !editBuffer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "编辑动态", en: "Edit update"), style: .title3, weight: .bold)
            TextEditor(text: $editBuffer)
                .font(.chein(.body))
                .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                .padding(CheinSpace.side)
                .scrollContentBackground(.hidden)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            L08Text(copy: CheinCopy(zh: "编辑记录将公开", en: "Edit history will be public"), style: .footnote, color: CheinPaper.ink2)
            CheinFormConfirm(isComplete: complete, missing: CheinCopy(zh: "内容不能为空", en: "Content can't be empty").text(lang)) {
                saveEdit()
            }
            HStack(spacing: 10) {
                CheinButton(CheinCopy(zh: "放弃", en: "Leave").text(lang), kind: .secondary) {
                    session.ask(L08Dialog(
                        title: CheinCopy(zh: "放弃本轮修改", en: "Discard this round's changes"),
                        message: nil,
                        confirmTitle: CheinCopy(zh: "确认放弃", en: "Confirm give up"),
                        cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                        destructive: true,
                        onConfirm: { sheet = nil }
                    ))
                }
                L08DtBusyPill(title: CheinCopy(zh: "保存修改", en: "Save changes").text(lang), busy: editBusy) { saveEdit() }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var sortSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "榜单排序", en: "Leaderboard order"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                ForEach(Array(L08Data.sortKeys.enumerated()), id: \.offset) { index, key in
                    Button {
                        withAnimation(CheinMotion.push) {
                            sortIndex = index
                            boardToken += 1
                        }
                        sheet = nil
                    } label: {
                        HStack {
                            L08Text(copy: key, style: .body)
                            Spacer(minLength: CheinSpace.side)
                            if index == sortIndex {
                                Image(systemName: "checkmark")
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinPaper.ink)
                            }
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L08PressStyle())
                    .accessibilityAddTraits(index == sortIndex ? .isSelected : [])
                }
            }
        }
    }

    private var scanSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "扫码核销", en: "Scan to redeem"), style: .title3, weight: .bold)
            L08DtScanWindow()
                .frame(maxWidth: .infinity)
            L08Text(copy: CheinCopy(zh: "对准玩家出示的核销码", en: "Scan the redemption code the player shows"), style: .footnote, color: CheinPaper.ink2)
            L08DtBusyPill(title: CheinCopy(zh: "模拟识别成功", en: "Simulated recognition succeeded").text(lang), busy: busyKey == "scan", haptic: .light) {
                busy("scan", ms: 800) {
                    sheet = nil
                    go("club-checkin", params: ["registrationId": "1"])
                }
            }
            CheinButton(L08Strings.cancel.text(lang), kind: .secondary) { sheet = nil }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var openSessionSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "开一场", en: "Host one"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "城市定向 · 顺序探索", en: "City Orienteering · Ordered exploration").text(lang)) {
                    sheet = nil
                    session.say(CheinCopy(zh: "已开场：城市定向 · 顺序探索", en: "Started: City Orienteering · Ordered exploration"))
                }
                CheinRow(CheinCopy(zh: "自由探索 · 全点开放", en: "Free Explore · all stops open").text(lang)) {
                    sheet = nil
                    session.say(CheinCopy(zh: "已开场：自由探索 · 全点开放", en: "Started: Free Explore · all stops open"))
                }
            }
        }
    }

    /// 发布主题 (`sheets.publish`): 城市定向 / 自由探索, then `publish-topic` with this club and the mode.
    private var publishSheet: some View {
        L08PublishModes(clubName: club.name) { mode in
            sheet = nil
            go("publish-topic", params: ["clubId": club.id, "id": club.id, "mode": mode])
        }
    }

    private var coopSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "我的合作", en: "My partnerships"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "待你回应", en: "Awaiting your response").text(lang), subtitle: CheinCopy(zh: "老码头咖啡 · 外滩夜行档案", en: "Old Dock Coffee · Bund Night Walk files").text(lang), value: CheinCopy(zh: "12月9日", en: "Dec 9").text(lang)) {
                    sheet = nil
                    go("channel-chat", params: ["name": "老码头咖啡"])
                }
                CheinRow(CheinCopy(zh: "商家已接受", en: "Merchant accepted").text(lang), subtitle: CheinCopy(zh: "葱油拌面铺 · 外滩夜行档案", en: "Scallion oil noodle shop · Bund Night Walk files").text(lang)) {
                    sheet = nil
                    go("channel-chat", params: ["name": "葱油拌面铺"])
                }
                CheinRow(CheinCopy(zh: "等待发布方确认", en: "Awaiting publisher confirmation").text(lang), subtitle: CheinCopy(zh: "城瘾官方 · 圣诞颂歌 · 城市夜游", en: "Chein Official · Christmas Carol · City night walk").text(lang)) {
                    sheet = nil
                    go("channel-chat", params: ["name": "城瘾官方"])
                }
            }
            L08Foot(copy: CheinCopy(zh: "接受 / 拒绝在与商家的会话里处理", en: "Accept or decline in your chat with the merchant"))
        }
    }

    private var posterSheet: some View {
        let styles = [
            CheinCopy(zh: "纸本", en: "On paper"),
            CheinCopy(zh: "夜色", en: "Dusk"),
            CheinCopy(zh: "印章", en: "Stamps")
        ]
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "分享海报", en: "Share poster"), style: .title3, weight: .bold)
            posterCard
                .id("poster-\(posterStyle)")
                .l08DtStagger(0, step: 0)
            // Point 7: at large text the style chips scroll sideways instead of breaking inside a word.
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(styles.enumerated()), id: \.offset) { index, style in
                        CheinChip(style.text(lang), isOn: posterStyle == index) {
                            posterStyle = index
                            if index == 2 { sealTaps += 1 }
                        }
                        .fixedSize()
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            HStack(alignment: .top, spacing: CheinRadius.s) {
                posterAction("arrow.down.to.line", CheinCopy(zh: "保存到相册", en: "Save to Photos"), busy: posterSaving) {
                    guard !posterSaving else { return }
                    posterSaving = true
                    Task { @MainActor in
                        #if canImport(UIKit)
                        let saved = await L08PhotoSave.save(renderPoster()?.jpegData(compressionQuality: 0.92))
                        #else
                        let saved = false
                        #endif
                        posterSaving = false
                        session.say(saved ? L08Strings.savedPhotos : L08Strings.notSavedPhotos)
                    }
                }
                #if canImport(UIKit)
                if let posterImage {
                    let shown = Image(uiImage: posterImage)
                    ShareLink(item: shown, preview: SharePreview(club.name.text(lang), image: shown)) {
                        posterActionLabel("square.and.arrow.up", CheinCopy(zh: "分享到…", en: "Share to…"), busy: false)
                    }
                    .buttonStyle(L08PressStyle())
                }
                #endif
                if live == nil {
                    posterAction("pencil", CheinCopy(zh: "发到帖文", en: "Post to Posts"), busy: false) {
                        sheet = nil
                        go("post-compose", params: ["poster": club.name.zh])
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        #if canImport(UIKit)
        .task(id: "\(posterStyle)|\(lang)|\(memberCount)") { posterImage = renderPoster() }
        #endif
    }

    private var posterStats: [(String, CheinCopy)] {
        guard live != nil else {
            return [
                ("26", CheinCopy(zh: "成员", en: "Members")),
                ("4", CheinCopy(zh: "近期活动", en: "Recent events")),
                ("3", CheinCopy(zh: "条路线", en: "routes"))
            ]
        }
        return [("\(memberCount)", CheinCopy(zh: "成员", en: "Members")), ("\(eventRows.count)", CheinCopy(zh: "近期活动", en: "Recent events"))]
    }

    private var posterCard: some View {
        let stats = posterStats
        let night = posterStyle == 1
        let ink = night ? CheinPaper.ink : CheinPaper.onPrimary
        let ground = night ? CheinPaper.ground : CheinPaper.primary
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L08Photo(path: coverPath)
                .frame(maxWidth: .infinity)
                .frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                .opacity(posterStyle == 1 ? 0.8 : 1)
            HStack {
                Text(CheinCopy(zh: "俱乐部", en: "Club").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(ground)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.cardGap)
                    .background(ink, in: Capsule())
                Spacer()
                Text(CheinCopy(zh: "城瘾 · CITY SEAL", en: "Chein · CITY SEAL").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            L08Text(copy: club.name, style: .title2, weight: .bold, color: ink)
            L08Text(
                copy: CheinCopy(zh: "\(club.type.zh) · \(memberCount) 名成员", en: "\(club.type.en) · \(cheinCount(memberCount, "member", "members"))"),
                style: .subhead,
                color: ink
            )
            HStack(spacing: CheinSpace.side) {
                ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                    VStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        Text(stat.0)
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(ink)
                        L08Text(copy: stat.1, style: .caption, color: ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            // Live has no club code, QR or invite offer: name the club to search instead (Release never shows the sample code).
            if live == nil && CheinData.samplesAllowed {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Image(systemName: "qrcode")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
                        .background(CheinPaper.primary, in: CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text("CY-BUND")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(ink)
                        L08Text(copy: CheinCopy(zh: "扫码加入俱乐部", en: "Scan to join the club"), style: .caption, color: ink)
                        L08Text(copy: CheinCopy(zh: "探索者 邀请你 · 新人首单立减 10 元", en: "Explorer invites you · ¥10 off a new user's first order"), style: .caption, color: ink)
                    }
                }
            } else {
                L08Text(copy: CheinCopy(zh: "在城瘾搜索「\(club.name.zh)」加入俱乐部", en: "Search “\(club.name.en)” in Chein to join the club"), style: .caption, color: ink)
            }
        }
        .foregroundStyle(ink)
        .padding(CheinSpace.side)
        .background(ground, in: CheinRadius.continuous(CheinRadius.card))
        .padding(posterStyle == 2 ? CheinRadius.xs : CheinSpace.side)
        .background(posterStyle == 2 ? CheinPaper.onPrimary : ground, in: CheinRadius.continuous(CheinRadius.card))
        // Point 7: the poster is a picture to export with a fixed layout; its own text does not follow the text size.
        .dynamicTypeSize(.large)
    }

    #if canImport(UIKit)
    private func renderPoster() -> UIImage? {
        let renderer = ImageRenderer(content: posterCard.frame(width: 360).environment(\.cheinLang, lang))
        renderer.scale = 3
        return renderer.uiImage
    }
    #endif

    private func posterAction(_ symbol: String, _ title: CheinCopy, busy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            posterActionLabel(symbol, title, busy: busy)
        }
        .buttonStyle(L08PressStyle())
        .disabled(busy)
    }

    private func posterActionLabel(_ symbol: String, _ title: CheinCopy, busy: Bool) -> some View {
        VStack(spacing: CheinRadius.xs) {
            ZStack {
                if busy {
                    ProgressView()
                        .tint(CheinPaper.ink)
                } else {
                    Image(systemName: symbol)
                        .font(.chein(.title3, weight: .semibold))
                }
            }
            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
            .background(CheinColor.secondaryFill, in: Circle())
            Text(title.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(CheinPaper.ink)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title.text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private var photoMoreMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            L08Text(copy: CheinCopy(zh: "更多", en: "More"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            Button {
                popSheet()
                saveViewerPhoto()
            } label: {
                L08Text(copy: CheinCopy(zh: "保存图片", en: "Save image"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L08PressStyle())
            // Live: nothing scans the picture, and the report page has no photo target: samples only (E).
            if live == nil {
                Button {
                    popSheet()
                    session.say(CheinCopy(zh: "未识别到二维码", en: "No QR code detected"))
                } label: {
                    L08Text(copy: CheinCopy(zh: "识别图中二维码", en: "Scan QR code in image"), style: .body, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L08PressStyle())
                Button {
                    sheet = nil
                    go("report", params: ["kind": "photo"])
                } label: {
                    L08Text(copy: CheinCopy(zh: "举报", en: "Report"), style: .body, weight: .semibold, color: CheinColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L08PressStyle())
            }
        }
    }

    /// Previews keep the prototype toast; a live (remote) photo is downloaded and written to Photos.
    private func saveViewerPhoto() {
        guard live != nil, let url = URL(string: viewerPath), url.scheme == "https" || url.scheme == "http" else {
            // Only sample clubs keep the prototype toast; a live photo without a remote URL was never saved.
            return session.say(live == nil && CheinData.samplesAllowed ? L08Strings.savedPhotos
                               : CheinCopy(zh: "暂时不能保存这张图片", en: "This photo can't be saved right now"))
        }
        Task { @MainActor in
            let data = try? await URLSession.shared.data(from: url).0
            let saved = await L08PhotoSave.save(data)
            session.say(saved ? L08Strings.savedPhotos : L08Strings.notSavedPhotos)
        }
    }

    private func photoSheet(save: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if save {
                HStack {
                    L08Text(copy: CheinCopy(zh: "查看大图", en: "View full-size image"), style: .title3, weight: .bold)
                    Spacer(minLength: CheinSpace.side)
                    Text("1 / 1")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                    L08IconButton(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                        sheet = .photoMore
                    }
                }
            }
            L08Photo(path: viewerPath, mode: .fit)
                .frame(maxWidth: .infinity)
                .frame(height: L08Pic.coverHeight + L08Pic.postImageHeight)
                .background(CheinPaper.onPrimary, in: CheinRadius.continuous(CheinRadius.card))
                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                .accessibilityElement()
                .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
            if save {
                CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary) {
                    saveViewerPhoto()
                }
                CheinButton(CheinCopy(zh: "转发", en: "Repost").text(lang), kind: .secondary) {
                    session.showShare(shareLine)
                }
            }
            CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary) { sheet = nil }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// 项目工具 (`toolItems`): 发布主题 / 发布活动 (publish), 开一场 (owner), AI 策划 (full), 现场名册与核销.
    private var projectToolsSheet: some View {
        let p = role.perms
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "项目工具", en: "Project tools"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                if p.publish {
                    CheinRow(CheinCopy(zh: "发布主题", en: "Publish theme").text(lang)) { sheet = .publish }
                    if CheinSessionPage.activityPublishShown {
                        CheinRow(CheinCopy(zh: "发布活动", en: "Publish event").text(lang)) { publishActivity() }
                    }
                }
                if role.owner {
                    CheinRow(CheinCopy(zh: "开一场", en: "Host one").text(lang)) {
                        sheet = nil
                        go("club-event-ops", params: clubParams)
                    }
                }
                if fullManager, L08Clubs.offersAIPlan {
                    CheinRow(CheinCopy(zh: "AI 策划", en: "AI planned").text(lang)) {
                        sheet = nil
                        go("club-ai-plan", params: clubParams)
                    }
                }
                if p.events || p.activities {
                    CheinRow(CheinCopy(zh: "现场名册与核销", en: "On-site roster and redemption").text(lang)) {
                        openRoster(eventRows.map(\.id))
                    }
                }
            }
        }
    }

    private var sessionToolsSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "场次工具", en: "Session tools"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "现场名册与核销", en: "On-site roster and redemption").text(lang)) {
                    openRoster([toolsTopic])
                }
                if L08ManageLive.sessionRolesShown(live: live != nil) {
                    CheinRow(CheinCopy(zh: "分配领队与核销员", en: "Assign leads and verifiers").text(lang)) {
                        sheet = nil
                        go("club-roles", state: "event-scope", params: clubParams)
                    }
                }
                if L08ManageLive.sessionNotifyShown(live: live != nil) {
                    CheinRow(CheinCopy(zh: "通知本场成员", en: "Notify members of this session").text(lang)) {
                        sheet = nil
                        go("club-notify", params: ["clubId": club.id, "activityId": "a1"])
                    }
                }
            }
        }
    }

    private func eventMenuSheet(_ id: String) -> some View {
        let event = eventRows.first { $0.id == id }
        return L08DtMenuList(
            title: event?.name ?? CheinCopy(zh: "活动", en: "Events"),
            items: afterClosing([
                L08DtMenuItem(title: CheinCopy(zh: "举报活动", en: "Report event")) {
                    if live == nil {
                        go("report", params: ["kind": "activity", "id": id])
                    } else {
                        // A live 活动 row is a club theme (QA-372): `api/topic/report`.
                        askReport(title: CheinCopy(zh: "举报活动", en: "Report event"), target: Int(id).map { CheinReportTarget.topic(id: $0) })
                    }
                }
            ]),
            close: { sheet = nil }
        )
    }

    private var createThemeSheet: some View {
        let trimmed = themeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let fonts = [
            CheinCopy(zh: "经典", en: "Classic"),
            CheinCopy(zh: "优雅", en: "Elegant"),
            CheinCopy(zh: "趣味", en: "Fun"),
            CheinCopy(zh: "打字机", en: "Typewriter"),
            CheinCopy(zh: "窄体", en: "Condensed")
        ]
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                Text(CheinCopy(zh: "新建主题", en: "New theme").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(themeInk)
                Spacer(minLength: CheinSpace.side)
                CheinFormConfirm(isComplete: !trimmed.isEmpty, missing: CheinCopy(zh: "先给主题起个名字", en: "Name your theme first").text(lang)) {
                    finishTheme(trimmed)
                }
            }
            Text((trimmed.isEmpty ? CheinCopy(zh: "主题名称", en: "Theme name") : CheinCopy(zh: trimmed, en: trimmed)).text(lang))
                .font(.chein(themeTextStyle, weight: .bold))
                .foregroundStyle(trimmed.isEmpty ? CheinPaper.ink3 : themeInk)
                .fixedSize(horizontal: false, vertical: true)
            CheinField(CheinCopy(zh: "主题名称", en: "Theme name").text(lang), text: $themeName)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(fonts.enumerated()), id: \.offset) { index, font in
                        CheinChip(font.text(lang), isOn: themeFont == index) { themeFont = index }
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(themePalette.enumerated()), id: \.offset) { index, swatch in
                        Button {
                            themeColor = index
                        } label: {
                            Circle()
                                .fill(swatch.fill)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .padding(CheinRadius.xs)
                                .background(themeColor == index ? themeInk : swatch.fill, in: Circle())
                        }
                        .buttonStyle(L08PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "颜色 \(index + 1)", en: "Color \(index + 1)").text(lang)))
                    }
                }
            }
            CheinButton(CheinCopy(zh: "创建", en: "Create").text(lang), enabled: !trimmed.isEmpty, disabledReason: CheinCopy(zh: "先给主题起个名字", en: "Name your theme first").text(lang)) {
                finishTheme(trimmed)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private struct L08ThemeSwatch {
        let fill: Color
        let ink: Color
    }

    private var themePalette: [L08ThemeSwatch] {
        [
            L08ThemeSwatch(fill: CheinColor.success, ink: CheinPaper.onPrimary),
            L08ThemeSwatch(fill: CheinColor.accent, ink: CheinPaper.onPrimary),
            L08ThemeSwatch(fill: CheinPaper.ink2, ink: CheinPaper.onPrimary),
            L08ThemeSwatch(fill: CheinPaper.primary, ink: CheinPaper.onPrimary),
            L08ThemeSwatch(fill: CheinColor.warning, ink: CheinPaper.onPrimary),
            L08ThemeSwatch(fill: CheinColor.secondaryFill, ink: CheinPaper.ink),
            L08ThemeSwatch(fill: CheinColor.strong, ink: CheinPaper.primary),
            L08ThemeSwatch(fill: CheinPaper.seal, ink: CheinPaper.primary),
            L08ThemeSwatch(fill: CheinPaper.card, ink: CheinPaper.ink),
            L08ThemeSwatch(fill: CheinPaper.ground, ink: CheinPaper.ink)
        ]
    }

    private var themeInk: Color {
        themePalette.indices.contains(themeColor) ? themePalette[themeColor].ink : CheinPaper.onPrimary
    }

    private var themeTextStyle: CheinTextStyle {
        switch themeFont {
        case 1: .title1
        case 2: .title2
        case 3: .title3
        case 4: .body
        default: .largeTitle
        }
    }

    private func finishTheme(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "先给主题起个名字", en: "Name your theme first"))
            return
        }
        sheet = nil
        go("publish-topic", params: ["name": trimmed])
        session.say(CheinCopy(zh: "已创建「\(trimmed)」", en: "Created “\(trimmed)”"))
    }

    /// P.thread repost: the count is marked at once; the menu offers 转发 or 引用.
    private func repostSheet(_ id: String) -> some View {
        var items: [L08DtMenuItem] = [
            L08DtMenuItem(title: CheinCopy(zh: "转发", en: "Repost"), symbol: "arrow.2.squarepath") {
                // Live: the server's answer decides (L08PostActions); samples keep the local toggle.
                if live != nil {
                    if let post = posts.first(where: { (row: L08Post) -> Bool in row.id == id }) { livePostAct(.repost(true), post) }
                    return
                }
                if !id.isEmpty { reposted.insert(id) }
                session.say(CheinCopy(zh: "已转发", en: "Reposted"))
            }
        ]
        if L08PostActRules.quoteShown(live: live != nil) {
            items.append(L08DtMenuItem(title: CheinCopy(zh: "引用", en: "Quote"), symbol: "quote.bubble") {
                go("post-compose", params: ["quote": id])
            })
        }
        return L08DtMenuList(
            title: nil,
            items: afterClosing(items),
            close: { sheet = nil }
        )
    }

    private func bullet(_ title: CheinCopy, _ detail: CheinCopy? = nil, symbol: String, index: Int) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L08Text(copy: title, style: .body, weight: .semibold)
                if let detail { L08Text(copy: detail, style: .footnote, color: CheinPaper.ink2) }
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .l08DtStagger(index, step: 0.06)
    }

    private func saveWelcome() {
        busy("welcome", ms: 700) {
            welcomeOverride = String(welcomeDraft.prefix(120))
            sheet = nil
            session.say(CheinCopy(zh: "欢迎语已保存", en: "Welcome message saved"))
        }
    }

    private func submitApply() {
        guard CheinAgeGate.enter(.clubJoin) else { return } // AgePolicy: no-op for adults
        let trimmed = applyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 60 else {
            applyTried = true
            return
        }
        if let liveData, let live {
            guard busyKey == nil else { return }
            busyKey = "apply"
            Task { @MainActor in
                var result: L08WriteResult = await liveData.clubAction(clubID: live.clubID, kind: .apply, message: trimmed)
                // As 退出: an application without a readable answer is checked by a club read (pending = it landed).
                if case .unknown = result, case .loaded(let fresh) = await liveData.clubDetail(clubID: live.clubID),
                   L08WriteCheck.landed(.apply, fresh: fresh) { result = .done }
                busyKey = nil
                if result == .done { finishApply() } else { sayWrite(result) }
            }
            return
        }
        busy("apply", ms: 800) { finishApply() }
    }

    /// A live club write that did not go through: the server message when it sent one, else the outcome.
    private func sayWrite(_ result: L08WriteResult) {
        switch result {
        case .done:
            return
        case .signedOut:
            session.open(CheinLink.to("login"))
        case .rejected(let message):
            session.say(message.map { (text: String) -> CheinCopy in L08LiveMap.copy(text) }
                ?? CheinCopy(zh: "操作未通过，请稍后重试", en: "Not accepted. Try again later"))
        case .notSent(let message):
            session.say(message.map { (text: String) -> CheinCopy in L08LiveMap.copy(text) }
                ?? CheinCopy(zh: "没有发送，请检查网络后重试", en: "Not sent. Check your connection and try again"))
        case .unknown:
            session.say(CheinCopy(zh: "结果未确认，请稍后刷新查看", en: "Result not confirmed. Refresh later to check"))
        }
    }

    private func finishApply() {
        sheet = nil
        applyText = ""
        applyTried = false
        withAnimation(CheinMotion.push) {
            roleState = "pending"
            tab = L08Role(state: "pending").defaultTab
        }
        session.ask(L08Dialog(
            title: CheinCopy(zh: "申请已提交", en: "Application submitted"),
            message: CheinCopy(zh: "等待审核。通过后才能查看成员名单和使用成员功能。", en: "Awaiting review. Once approved you can view the member list and use member features."),
            confirmTitle: CheinCopy(zh: "好的", en: "OK"),
            cancelTitle: nil,
            destructive: false,
            onConfirm: {}
        ))
    }

    /// The edit sheet's save waits: the sample timer, or the live write for this post.
    private var editBusy: Bool {
        if busyKey == "edit" { return true }
        guard case .editPost(let id) = sheet else { return false }
        return postManage.busy(id)
    }

    private func saveEdit() {
        let trimmed = editBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if live != nil {
            guard case .editPost(let id) = sheet else { return }
            if let problem: CheinCopy = L08PostManageRules.editProblem(trimmed) { return session.say(problem) }
            guard trimmed != L08PostTalkRules.trimmed(editBase) else {
                sheet = nil
                return
            }
            livePostManage(.edit(base: editBase, text: trimmed), postID: id) {
                if case .editPost(let open) = sheet, open == id { sheet = nil }
            }
            return
        }
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "内容不能为空", en: "Content can't be empty"))
            return
        }
        guard case .editPost(let id) = sheet else { return }
        busy("edit", ms: 700) {
            if let index = posts.firstIndex(where: { $0.id == id }) {
                posts[index].bodyOverride = trimmed
                posts[index].edited = true
            }
            sheet = nil
            session.say(CheinCopy(zh: "已保存", en: "Saved"))
        }
    }

    /// Live post actions (L08PostActions) for this club: hidden when the build or account may not send them.
    private var postActsOpen: L08PostActionsOpen {
        guard let liveData, let live else { return .closed }
        return liveData.postActions(clubID: live.clubID)
    }

    /// One live like / repost / follow: a guest is offered sign-in; a second tap waits; the rows change only after
    /// the server's answer; a lost answer reads the posts again; an answer for another account is dropped.
    private func livePostAct(_ act: L08PostAct, _ post: L08Post, burstAfter: Bool = false) {
        guard let liveData, let live else { return }
        guard liveData.isSignedIn else {
            session.ask(L08PostActCopy.signInDialog { session.open(CheinLink.to("login")) })
            return
        }
        guard postActs.begin(act, postID: post.id) else { return }
        let clubID: String = live.clubID
        let scope = L08PostActScope(clubID: clubID, viewer: liveData.viewerMemberID)
        Task { @MainActor in
            let result: L08WriteResult = await L08PostActRun.send(act, postID: post.id, clubID: clubID, data: liveData)
            postActs.end(act, postID: post.id, result: result)
            guard scope == L08PostActScope(clubID: clubID, viewer: liveData.viewerMemberID) else { return }
            withAnimation(CheinMotion.pop) {
                posts = L08PostActRules.applying(result, act, postID: post.id, to: posts)
                if burstAfter, case .done = result { burst = post.id }
            }
            switch L08PostActRules.notice(result, act) {
            case .none:
                break
            case .say(let copy):
                session.say(copy)
            case .signIn:
                session.ask(L08PostActCopy.signInDialog { session.open(CheinLink.to("login")) })
            case .unconfirmed(let copy):
                session.say(copy)
                let fresh: [L08Post]? = await L08PostActRun.reread(clubID: clubID, data: liveData)
                guard let fresh, scope == L08PostActScope(clubID: clubID, viewer: liveData.viewerMemberID) else { return }
                withAnimation(CheinMotion.push) { posts = fresh }
            }
            if burstAfter, case .done = result {
                try? await Task.sleep(for: .milliseconds(800))
                withAnimation(CheinMotion.glass) {
                    if burst == post.id { burst = nil }
                }
            }
        }
    }

    private func toggleLike(_ post: L08Post) {
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        withAnimation(CheinMotion.pop) {
            posts[index].liked.toggle()
            posts[index].likes += posts[index].liked ? 1 : -1
        }
    }

    /// Double-tap on a post photo only ever likes (never unlikes) and shows a heart burst, as P.thread does.
    private func burstLike(_ post: L08Post) {
        guard !holdLock else { return }
        if live != nil {
            // Live: like (never unlike) through the server; the heart bursts only after its answer.
            if !post.liked && postActsOpen.like { livePostAct(.like(true), post, burstAfter: true) }
            return
        }
        if let index = posts.firstIndex(where: { $0.id == post.id }), !posts[index].liked {
            withAnimation(CheinMotion.pop) {
                posts[index].liked = true
                posts[index].likes += 1
            }
        }
        withAnimation(CheinMotion.pop) { burst = post.id }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(CheinMotion.glass) {
                if burst == post.id { burst = nil }
            }
        }
    }

    private func sendComment(_ post: L08Post) {
        let trimmed = commentDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "先写点什么", en: "Write something first"))
            return
        }
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        withAnimation(CheinMotion.push) {
            posts[index].comments.append(L08Comment(id: UUID().uuidString, author: CheinCopy(zh: "探索者", en: "Explorer"), text: CheinCopy(zh: trimmed, en: trimmed), mine: true))
        }
        commentDraft = ""
    }

    private func swipeDelete(_ post: L08Post) {
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        let snapshot = withAnimation(CheinMotion.push) {
            posts.remove(at: index)
        }
        session.offerUndo(L08Strings.deleted) {
            withAnimation(CheinMotion.push) {
                posts.insert(snapshot, at: min(index, posts.count))
            }
        }
    }

    private func confirmDeletePost(_ post: L08Post) {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "删除这条动态？", en: "Delete this update?"),
            message: CheinCopy(zh: "删除后成员将看不到它，评论也会一并删除。", en: "Once deleted, members can no longer see it, and its comments are deleted too."),
            confirmTitle: CheinCopy(zh: "删除", en: "Delete"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                if live != nil { return livePostManage(.delete, postID: post.id) }
                withAnimation(CheinMotion.push) {
                    posts.removeAll { $0.id == post.id }
                }
                session.say(L08Strings.deleted)
            }
        ))
    }

    /// Live edit / pin / delete (L08PostActions), where this build may send them.
    private var manageData: L08PostManageData? { live == nil ? nil : CheinData.resolve(L08PostManageData.self) }

    private var manageOpen: L08PostManageOpen {
        guard let manageData, let live else { return .closed }
        return manageData.postManage(clubID: live.clubID)
    }

    /// One live management write: a guest is offered sign-in; a second tap waits; the rows change only after the
    /// server's answer; a lost or unclear answer reads the posts again; an answer for another account or club is dropped.
    private func livePostManage(_ act: L08PostManageAct, postID: String, confirmed: @escaping () -> Void = {}) {
        guard let manageData, let liveData, let live else { return }
        guard liveData.isSignedIn else {
            session.ask(L08PostActCopy.signInDialog { session.open(CheinLink.to("login")) })
            return
        }
        guard postManage.begin(postID) else { return }
        let clubID: String = live.clubID
        let scope = L08PostActScope(clubID: clubID, viewer: liveData.viewerMemberID)
        Task { @MainActor in
            let result: L08WriteResult
            switch act {
            case .edit(let base, let text):
                result = await manageData.editPost(clubID: clubID, postID: postID, base: base, text: text)
            case .pin(let on):
                result = await manageData.setPostPinned(clubID: clubID, postID: postID, pinned: on)
            case .delete:
                result = await manageData.deletePost(clubID: clubID, postID: postID)
            }
            postManage.end(postID)
            guard scope == L08PostActScope(clubID: clubID, viewer: liveData.viewerMemberID) else { return }
            withAnimation(CheinMotion.push) {
                posts = L08PostManageRules.applying(result, act, postID: postID, to: posts)
            }
            if case .done = result { confirmed() }
            switch L08PostManageRules.notice(result, act) {
            case .none:
                break
            case .say(let copy), .unconfirmed(let copy):
                session.say(copy)
            case .signIn:
                session.ask(L08PostActCopy.signInDialog { session.open(CheinLink.to("login")) })
            }
            guard L08PostManageRules.rereads(result, act) else { return }
            let fresh: [L08Post]? = await L08PostActRun.reread(clubID: clubID, data: liveData)
            guard let fresh, scope == L08PostActScope(clubID: clubID, viewer: liveData.viewerMemberID) else { return }
            withAnimation(CheinMotion.push) { posts = fresh }
        }
    }

    private func confirmDeleteComment(postID: String, comment: L08Comment) {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "删除这条评论？", en: "Delete this comment?"),
            message: CheinCopy(zh: "删除后无法恢复", en: "Can't be recovered after deletion"),
            confirmTitle: CheinCopy(zh: "删除", en: "Delete"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                guard let index = posts.firstIndex(where: { $0.id == postID }) else { return }
                withAnimation(CheinMotion.push) {
                    posts[index].comments.removeAll { $0.id == comment.id }
                }
                session.say(L08Strings.deleted)
            }
        ))
    }

    private func askCamera() {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "允许城瘾使用相机？", en: "Allow Chein to use the camera?"),
            message: CheinCopy(zh: "用于扫描玩家的核销码", en: "Used to scan players’ redemption codes"),
            confirmTitle: CheinCopy(zh: "允许", en: "Allow"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: { sheet = .scan }
        ))
    }
}

// MARK: - L08Dt helpers (club-detail only)

/// A club-header icon button at accessibility sizes: the glyph and its glass circle grow together (the circle is a
/// scaled 44 pt, never smaller than 44), so the circle always holds the glyph and neighbours never touch.
/// Growth stops at accessibility 1 to keep the three in one row on a phone.
fileprivate struct L08HeaderIcon: View {
    let symbol: String
    let label: CheinCopy
    let action: () -> Void

    var body: some View {
        L08HeaderIconBody(symbol: symbol, label: label, action: action)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

fileprivate struct L08HeaderIconBody: View {
    let symbol: String
    let label: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 44
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: max(side, CheinHit.minimum), height: max(side, CheinHit.minimum))
                .background(CheinPaper.glass, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// One row of a club-detail pop / long-press menu. `closes` = dismiss the menu stack before running.
fileprivate struct L08DtMenuItem {
    let title: CheinCopy
    var symbol: String?
    var destructive: Bool = false
    var haptic: CheinHaptic = .selection
    var closes: Bool = true
    let run: () -> Void

    init(
        title: CheinCopy,
        symbol: String? = nil,
        destructive: Bool = false,
        haptic: CheinHaptic = .selection,
        closes: Bool = true,
        run: @escaping () -> Void
    ) {
        self.title = title
        self.symbol = symbol
        self.destructive = destructive
        self.haptic = haptic
        self.closes = closes
        self.run = run
    }
}

/// Glass menu body: optional small title, then rows whose labels fade down in after the shape settles (zz-ix §6).
fileprivate struct L08DtMenuList: View {
    let title: CheinCopy?
    let items: [L08DtMenuItem]
    let close: () -> Void
    /// Rule B action sheets end in a grey 取消 row, every row centred (`.asheet`); long-press lift menus do neither.
    var cancels = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                L08Text(copy: title, style: .footnote, weight: .semibold, color: CheinPaper.ink2)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: cancels ? .center : .leading)
            }
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                L08DtMenuButton(item: item, index: index, centred: cancels, close: close)
            }
            if cancels {
                Divider().padding(.horizontal, CheinSpace.side)
                Button(action: close) {
                    L08Text(copy: L08Strings.cancel, style: .body, weight: .semibold, color: CheinPaper.ink2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08PressStyle())
                .accessibilityIdentifier("club.menu.cancel")
            }
        }
    }
}

fileprivate struct L08DtMenuButton: View {
    let item: L08DtMenuItem
    let index: Int
    let centred: Bool
    let close: () -> Void
    @State private var taps = 0
    @State private var shown = false

    var body: some View {
        let tint = item.destructive ? CheinColor.destructive : CheinPaper.ink
        return Button {
            taps += 1
            if item.closes { close() }
            item.run()
        } label: {
            HStack(spacing: CheinSpace.side) {
                L08Text(copy: item.title, style: .body, weight: .semibold, color: tint)
                if !centred { Spacer(minLength: CheinSpace.side) }
                if let symbol = item.symbol {
                    Image(systemName: symbol)
                        .font(.chein(.body))
                        .foregroundStyle(tint)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: centred ? .center : .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .cheinHaptic(item.haptic, trigger: taps)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : -CheinRadius.xs)
        .onAppear {
            withAnimation(CheinMotion.glass.delay(0.14 + Double(index) * 0.028)) { shown = true }
        }
    }
}

/// Staggered entrance: each card rises in `step` seconds after the previous one (posts 70 ms, events 80 ms).
fileprivate struct L08DtStagger: ViewModifier {
    let index: Int
    let step: Double
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinRadius.s)
            .onAppear {
                withAnimation(CheinMotion.push.delay(Double(index) * step)) { shown = true }
            }
    }
}

fileprivate extension View {
    func l08DtStagger(_ index: Int, step: Double) -> some View {
        modifier(L08DtStagger(index: index, step: step))
    }
}

/// Floating 加入 pill on 概览 (`.clubs-a-joinfloat` / `.clubs-a-joinbtn`): a 52 pt white pill at the trailing edge
/// with a drop shadow; busy turns it grey (#8E8E93) with a spinner, done turns it green with a popping check and
/// 已加入; pending is a dimmed grey pill that cannot be pressed, with the reason underneath.
fileprivate struct L08DtJoinPill: View {
    let title: String
    let pending: Bool
    let busy: Bool
    let done: Bool
    let reason: String?
    let access: String
    let action: () -> Void
    @State private var taps = 0
    @State private var risen = false

    var body: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs) {
            Button {
                taps += 1
                action()
            } label: {
                HStack(spacing: 6) {
                    if busy {
                        ProgressView()
                            .tint(CheinPaper.card)
                    }
                    if done {
                        Image(systemName: "checkmark")
                            .font(.chein(.body, weight: .bold))
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                    Text(title)
                        .font(.chein(.subhead, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                }
                .foregroundStyle(ink)
                .padding(.horizontal, 26)
                .frame(minHeight: CheinSpace.cta)
                .background(fill, in: Capsule())
                .shadow(color: CheinPaper.onPrimary.opacity(pending ? 0 : 0.5), radius: 15, y: 10)
                .contentShape(Capsule())
                .animation(CheinMotion.pop, value: done)
                .animation(CheinMotion.glass, value: busy)
            }
            .buttonStyle(L08DtJoinPress())
            .disabled(pending || busy || done)
            .cheinHaptic(.light, trigger: taps)
            .accessibilityLabel(Text(pending || done ? title : access))
            if pending, let reason {
                Text(reason)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .opacity(risen ? 1 : 0)
        .offset(y: risen ? 0 : 14)
        .onAppear {
            withAnimation(CheinMotion.pop.delay(0.2)) { risen = true }
        }
    }

    private var fill: Color {
        if pending { return CheinPaper.ink.opacity(0.14) }
        if done { return CheinColor.success }
        if busy { return CheinPaper.ink3 }
        return CheinPaper.primary
    }

    private var ink: Color {
        if pending { return CheinPaper.ink2 }
        if done { return CheinPaper.ink }
        if busy { return CheinPaper.card }
        return CheinPaper.onPrimary
    }
}

/// `.clubs-a-joinbtn:active{transform:scale(.96)}`.
fileprivate struct L08DtJoinPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

#Preview("club-detail") {
    L08Screen(pageID: "club-detail", state: "owner")
}

#Preview("club-detail · member (parity 1220)") {
    L08Screen(pageID: "club-detail", state: "normal")
}

#Preview("club-members (parity 1220)") {
    L08Screen(pageID: "club-members", state: "normal")
}

/// `clubs-a-scan`: 240×240 rounded window over fe-night with a glowing green line pulsing (clubs-a-pulse 1.2s).
private struct L08DtScanWindow: View {
    @State private var lit = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            L08Photo(path: "fe-night.jpg")
            Rectangle()
                .fill(CheinColor.success)
                .frame(height: 2)
                .shadow(color: CheinColor.success, radius: 6)
                .padding(.horizontal, 20)
                .opacity(lit ? 1 : 0.35)
        }
        .frame(width: 240, height: 240)
        .background(CheinPaper.onPrimary)
        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        .accessibilityHidden(true)
        .onAppear {
            // Reduce Motion: the scan line stays lit instead of breathing.
            guard !reduceMotion else { lit = true; return }
            withAnimation(CheinMotion.sheet.speed(0.3).repeatForever(autoreverses: true)) { lit = true }
        }
    }
}

/// The club page's pop-ups as the native sheet stack: each sheet in the pile presents the one opened from it.
private struct L08DetailSheetStack: ViewModifier {
    @Binding var pile: [L08DetailSheet]
    let depth: Int
    /// Runs when the bottom sheet of the pile has finished dismissing (QA-185).
    var onDismiss: (() -> Void)? = nil
    /// A sheet holding typed text: swipe-down asks 放弃修改 / 继续编辑 first (kit `cheinDirtyGuard`).
    var isDirty: (L08DetailSheet) -> Bool = { _ in false }
    let content: (L08DetailSheet) -> AnyView
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang

    func body(content view: Content) -> some View {
        view.sheet(item: Binding(
            get: { pile.indices.contains(depth) ? pile[depth] : nil },
            set: { if $0 == nil, pile.count > depth { pile.removeLast(pile.count - depth) } }
        ), onDismiss: onDismiss) { item in
            content(item)
                // A field in the sheet closes its keyboard when the sheet is scrolled.
                .scrollDismissesKeyboard(.interactively)
                .cheinDirtyGuard(Binding<Bool>(get: { isDirty(item) }, set: { _ in }))
                .cheinPresentation(item.kind)
                .modifier(L08DetailSheetStack(pile: $pile, depth: depth + 1, isDirty: isDirty, content: content))
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
    }
}

struct L08ChannelAdminRow: Identifiable {
    let id: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    let symbol: String
    var destructive = false
    let action: () -> Void
}

/// 频道管理 as a system sheet: rows close it, then their page opens on the club's stack.
struct L08ChannelAdminSheet: View {
    let rows: [L08ChannelAdminRow]
    let choose: (@escaping () -> Void) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinNavigationRoot {
            List(rows) { row in
                Button(role: row.destructive ? .destructive : nil) { choose(row.action) } label: {
                    HStack {
                        Label(row.title.text(lang), systemImage: row.symbol)
                        Spacer(minLength: CheinRadius.s)
                        if let detail = row.detail {
                            Text(detail.text(lang)).foregroundStyle(CheinPaper.ink2)
                        }
                    }
                }
                .accessibilityIdentifier("club.channelAdmin.\(row.id)")
                .foregroundStyle(row.destructive ? CheinColor.destructive : CheinPaper.ink)
                .listRowBackground(CheinPaper.card)
            }
            .cheinListSkin()
            .navigationTitle(CheinCopy(zh: "频道管理", en: "Channel management").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { close }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var close: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close) { dismiss() }
        } else {
            Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
        }
    }
}

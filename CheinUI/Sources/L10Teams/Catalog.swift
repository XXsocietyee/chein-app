import CheinRoute
import SwiftUI
import CheinDesign

public enum L10Teams {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "team-create",
            title: "发起组队",
            states: ["normal", "started", "submitting", "success", "error", "no-ticket", "signed-out",
                     "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
        ),
        CheinPageSpec(
            id: "team-detail",
            title: "队伍详情",
            states: ["normal", "member", "visitor", "full", "running", "ended", "refreshing", "applicants-error", "board-error", "loading", "error", "no-permission", "missing-param", "removed", "disbanded", "stale", "board-empty",
                     "running-member", "invite-send", "invite-send-2", "invite-profile", "invite-sent"]
        ),
        CheinPageSpec(
            id: "team-join",
            title: "加入队伍",
            states: ["normal", "code-entry", "code-error", "joining", "joined", "ticket-required", "join-error", "full", "ended", "loading", "error", "expired", "missing-param", "invite-expired", "legacy-link", "denied", "stale", "under-review", "not-public", "applied"]
        ),
        CheinPageSpec(
            id: "my-teams",
            title: "我的队伍",
            states: ["normal", "teams", "rows", "open", "nearby-rows", "invites", "invite-open", "invite-joined", "invite-expired", "invite-full", "invite-ticket", "join-code", "join-code-error", "nearby", "empty", "loading", "error", "signed-out", "nearby-loading", "nearby-error", "nearby-empty",
                     "rows-ok", "rows-wait", "rows-lead", "rows-bad", "session-empty",
                     "recruit", "recruit-loading", "recruit-error", "recruit-empty", "recruit-guest"]
        ),
        CheinPageSpec(
            id: "club-topic-detail",
            title: "活动详情",
            states: ["normal", "reviewing", "rejected", "confirmed", "preparing", "selfrun", "ended", "loading", "error", "missing-param"]
        ),
        CheinPageSpec(
            id: "club-topic-story",
            title: "剧情与玩法",
            states: ["normal", "play", "empty", "loading", "error", "missing-param"]
        ),
        // N2 (12-20): 找队友 from proto zz-bets-clubs/pickup.js (no mini-program screen: always native).
        CheinPageSpec(
            id: "pickup-teams",
            title: "找队友",
            states: ["normal", "unverified", "joined", "leader", "all-full", "ended", "no-ticket", "table", "asking", "refused", "start", "code", "wrong-code", "empty", "no-area", "loading", "error", "signed-out", "failed", "just-full"]
        )
    ]
}

extension L10Teams {
    /// zz-invite-1219d.js REDIRECT['team-join']: the old page's states on 我的队伍 (unknown states → the open invite).
    static func joinRedirect(_ state: String) -> String {
        switch state {
        case "joined": "invite-joined"
        case "expired", "invite-expired": "invite-expired"
        case "full": "invite-full"
        case "ticket-required": "invite-ticket"
        case "code-entry": "join-code"
        case "code-error": "join-code-error"
        default: "invite-open"
        }
    }
}

/// The lane receives prototype parameters, never verified team or registration IDs.
/// A hosted page must select a real record again, even for numeric-looking demo IDs.
extension L10Teams {
    /// The topic console pages: they take a `topicId` from another lane.
    static let topicPages: Set<String> = ["club-topic-detail", "club-topic-story"]
    /// The pages that read a team code (`code`) from a link: the invitation opens in its sheet over 我的队伍.
    static let codePages: Set<String> = ["team-join", "my-teams"]

    /// The params a root page keeps from another lane or a link. A team link's `teamId` opens that team; the live page
    /// reads the team itself and says so when it isn't the viewer's. Not a positive number: 我的队伍.
    static func rootParams(_ pageID: String, _ params: [String: String]) -> [String: String] {
        let key: String? = pageID == "team-detail" ? "teamId" : topicPages.contains(pageID) ? "topicId"
            : codePages.contains(pageID) ? "code" : nil
        // The 项目 console also keeps the club its theme belongs to (club-detail's manager row); the console reads
        // the viewer's role in that club again, so the id grants nothing by itself.
        // 创建队伍 keeps the size and visibility it starts with.
        let extra: Set<String> = pageID == "club-topic-detail" ? ["clubId"]
            : pageID == "team-create" ? ["size", "inviteOnly"] : []
        return params.filter { (entry: (key: String, value: String)) -> Bool in
            entry.key == key || extra.contains(entry.key)
        }
    }
}

enum L10Entry: Equatable {
    case preview, routed(String), missingTeam, missingTopic, missingStory
    /// Hosted with a registered `L10TeamsData`: the native page reads the account's own teams.
    case live(String)
    /// Hosted live 队伍详情 for a team id the native live list pushed (re-read with membership required).
    case liveTeam(Int)
    /// Hosted live page pushed another lane's page: `CheinRoutedPage` asks the owning lane.
    case external
    /// Hosted live 项目 console or 剧情与玩法 for a topic id another lane passed, without the console's reader: the live
    /// theme page opens instead (as L08 `projectRoute` does, QA-372), never 链接已失效 for a theme that exists. The
    /// club-topic-story route stays closed in 1.0: its live reader opens only from the console, for owner and leaders.
    case liveTopic(Int)
    /// Hosted live 项目 console of a club manager (`ClubThemeConsoleView`): only with the club and theme ids and where
    /// its reader is available; otherwise `.liveTopic`, the public theme page.
    case liveConsole(clubID: Int, topicID: Int)

    static func resolve(_ id: String, hosted: Bool, live: Bool = false, teamID: Int? = nil, topicID: Int? = nil,
                        clubID: Int? = nil, console: Bool = false,
                        registered: (String) -> Bool) -> Self {
        guard hosted else { return .preview }
        if live, console, id == "club-topic-detail", let clubID, clubID > 0, let topicID, topicID > 0 {
            return .liveConsole(clubID: clubID, topicID: topicID)
        }
        if live, L10Teams.topicPages.contains(id), let topicID, topicID > 0 { return .liveTopic(topicID) }
        // 找队友 has no old screen: the app always gets the native page (live, or its honest unavailable state).
        if id == "pickup-teams" { return .live("pickup-teams") }
        if live {
            switch id {
            case "team-detail":
                // Without an id from the live list it lands on the account's own list, like the bridge.
                if let teamID, teamID > 0 { return .liveTeam(teamID) }
                return .live("my-teams")
            case "my-teams": return .live("my-teams")
            case "team-join": return .live("team-join")
            case "team-create": return .live("team-create")
            default:
                if !id.contains("?"), !L10Teams.pages.contains(where: { $0.id == id }) { return .external }
            }
        }
        let destination: String
        switch id {
        case "team-create": destination = "order-list"
        case "team-detail", "my-teams": destination = "my-teams"
        case "team-join": destination = "team-join"
        case "club-topic-detail": return .missingTopic
        case "club-topic-story": return .missingStory
        default: return .missingTeam
        }
        // Without a registered host path CheinRoutedPage could re-enter this same lane.
        return registered(destination) ? .routed(destination) : .missingTeam
    }
}

public struct L10TeamsRoot: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    private let pageID: String
    private let state: String
    /// Only `topicId` of club-topic-detail / club-topic-story, `code` of team-join / my-teams and `teamId` of team-detail
    /// cross lanes
    /// (`L10RootParams`); every other root param is dropped.
    private let rootParams: [String: String]
    /// Pages pushed above the root. Each is a real `NavigationStack` page (`CheinLaneStack`): system push, system
    /// back and the interactive edge swipe, never a hand-driven offset.
    @State private var path: [L10StackEntry] = []
    @StateObject private var session = L10Session()

    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        self.state = state
        self.rootParams = L10Teams.rootParams(pageID, params)
    }

    public var body: some View {
        CheinLaneStack(path: $path) {
            L10PageHost(path: $path) { page(pageID, state: state, params: rootParams) }
        } destination: { entry in
            L10PageHost(path: $path) { page(entry.pageID, state: entry.state, params: entry.params) }
        } chrome: { content in
            content
                .environmentObject(session)
                .cheinHaptic(session.haptic, trigger: session.hapticTick)
                .overlay(alignment: .bottom) {
                    if let toast = session.toast {
                        L10ToastBar(text: toast, undo: session.undoLabel) {
                            session.performUndo()
                        }
                        .padding(CheinSpace.side)
                        .padding(.bottom, CheinSpace.side)
                    }
                }
        }
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !path.isEmpty) }
    }

    @ViewBuilder
    private func page(_ id: String, state: String, params: [String: String]) -> some View {
        let liveData: L10TeamsData? = CheinData.resolve(L10TeamsData.self)
        let console: (any L10ThemeConsoleData)? = L10ConsoleRules.data
        switch L10Entry.resolve(id, hosted: sessionPage != nil, live: liveData != nil,
                                teamID: params["teamId"].flatMap(Int.init),
                                topicID: params["topicId"].flatMap(Int.init),
                                clubID: params["clubId"].flatMap(Int.init), console: console != nil,
                                registered: { CheinSessionPage.path(for: $0) != nil }) {
        case .live(let destination):
            if destination == "pickup-teams" {
                PickupTeamsView(state: "loading", live: liveData, hosted: true)
            } else if destination == "team-join", let code = params["code"], !code.isEmpty {
                // Owner 12-19: a received invitation is a sheet over 我的队伍, never the old join page.
                MyTeamsView(state: "loading", live: liveData, inviteCode: code)
            } else if destination == "team-join" {
                // 加入码 is a sheet over 我的队伍 too (zz-invite-1219d.js), not a page of its own.
                MyTeamsView(state: "loading", live: liveData, joinCode: true)
            } else if destination == "team-create", let liveData {
                // 找队友 创建队伍 hands over the size and visibility the player chose.
                TeamCreateLiveView(live: liveData, size: params["size"].flatMap { Int($0) },
                                   inviteOnly: params["inviteOnly"].map { (value: String) -> Bool in value == "1" })
            } else {
                MyTeamsView(state: state.hasPrefix("nearby") ? "nearby-loading" : "loading", live: liveData, inviteCode: params["code"])
            }
        case .liveTeam(let teamID):
            if let liveData {
                TeamDetailLiveView(teamID: teamID, live: liveData)
            } else {
                TeamDetailView(state: "missing-param")
            }
        case .external:
            // Prototype params are demo values; a live page never forwards them as record selections.
            // Only 群聊 passes on the conversation id the server gave for the viewer's own team.
            L10ExternalPage(pageID: id, state: state, params: L10TeamChat.forwarded(pageID: id, params: params))
        case .routed(let destination):
            CheinRoutedPage(id: destination)
        case .liveTopic(let topicID):
            CheinRoutedPage(id: "topic-detail", params: ["id": String(topicID), "via": "session"])
        case .liveConsole(let clubID, let topicID):
            if let console {
                ClubThemeConsoleView(clubID: clubID, topicID: topicID, data: console)
            } else {
                CheinRoutedPage(id: "topic-detail", params: ["id": String(topicID), "via": "session"])
            }
        case .missingTeam:
            TeamDetailView(state: "missing-param")
        case .missingTopic, .missingStory:
            // Preserve the missing-link state without offering to share a sample event.
            L10MissingLink(story: id == "club-topic-story")
        case .preview:
            previewPage(id, state: state, params: params)
        }
    }

    @ViewBuilder
    private func previewPage(_ id: String, state: String, params: [String: String]) -> some View {
        #if DEBUG
        if L10TeamsLiveSample.has(id, state: state) {
            // `<page>@live`, `@live-guest`, `@live-guest-nearby`: the released app's live view with scripted answers
            // (CheinHost and previews only).
            L10TeamsLiveSample.page(id, state: state)
        } else {
            previewSample(id, state: state, params: params)
        }
        #else
        previewSample(id, state: state, params: params)
        #endif
    }

    @ViewBuilder
    private func previewSample(_ id: String, state: String, params: [String: String]) -> some View {
        switch id {
        case "team-create":
            TeamCreateView(state: state)
        case "team-detail":
            TeamDetailView(state: state)
        case "team-join":
            // The prototype retired team-join as a destination: its states land on 我的队伍 with the sheet up.
            MyTeamsView(state: L10Teams.joinRedirect(state))
        case "my-teams":
            // topic-detail「查看本场全部队伍」pushes tab=recruit: the second tab is 本场招募.
            MyTeamsView(state: state, lobby: params["tab"] == "recruit")
        case "club-topic-detail":
            TopicDetailView(state: state)
        case "club-topic-story":
            TopicStoryView(state: state)
        case "pickup-teams":
            PickupTeamsView(state: state)
        default:
            L10ExternalPage(pageID: id, state: state, params: params)
        }
    }
}

/// 链接已失效 for a topic console / story opened without its topic; 返回 is the page's own back.
private struct L10MissingLink: View {
    let story: Bool
    @Environment(\.l10Router) private var router

    var body: some View {
        let title = CheinCopy(zh: "剧情与玩法", en: "Story and gameplay")
        L10Scaffold(title: story ? title : nil, collapsesTitle: story) {
            if story {
                L10Text(copy: title, style: .largeTitle, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
            }
            L10Status(
                title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                detail: story
                    ? CheinCopy(zh: "缺少主题信息，请从俱乐部页面重新进入", en: "Theme info is missing. Re-enter from the club page")
                    : CheinCopy(zh: "请从俱乐部页面重新进入", en: "Re-enter from the club page"),
                systemImage: "exclamationmark.triangle.fill",
                primary: CheinCopy(zh: "返回", en: "Back"),
                primaryKind: .secondary,
                onPrimary: { router.back() }
            )
        }
    }
}

/// One page of the lane's stack: hands the page its `l10Router` (push = append to the system path; back = pop the
/// top page, or at the root leave through whatever presented the lane).
private struct L10PageHost<Content: View>: View {
    @Binding var path: [L10StackEntry]
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLocalBack) private var localBack

    var body: some View {
        content()
            .environment(\.l10Router, L10Router(
                openPage: { id, next in
                    path.append(L10StackEntry(id: UUID(), pageID: id, state: next, params: [:]))
                },
                back: { back() },
                openWithParams: { id, next, params in
                    path.append(L10StackEntry(id: UUID(), pageID: id, state: next, params: params))
                }
            ))
    }

    private func back() {
        if !path.isEmpty {
            path.removeLast()
        } else if let localBack {
            localBack()
        } else {
            CheinRoute.exitRoute()
        }
    }
}

private struct L10StackEntry: Identifiable, Hashable {
    let id: UUID
    let pageID: String
    let state: String
    let params: [String: String]
}

struct L10ExternalPage: View {
    let pageID: String
    var state: String = "normal"
    var params: [String: String] = [:]
    @Environment(\.l10Router) private var router

    var body: some View {
        CheinRoutedPage(id: pageID, state: state, params: params) { laneFallback }
    }

    /// No lane owns the link: one plain line and a way back, never the page id or how the app is built.
    @ViewBuilder private var laneFallback: some View {
        L10Scaffold(title: nil) {
            L10Status(
                title: CheinCopy(zh: "页面无法打开", en: "Page can’t be opened"),
                systemImage: "exclamationmark.triangle.fill",
                primary: CheinCopy(zh: "返回", en: "Back"),
                primaryKind: .secondary,
                onPrimary: { router.back() }
            )
        }
    }
}

struct L10StateBrowser: View {
    let pageID: String
    @State private var state = "normal"

    var body: some View {
        let states = L10Teams.pages.first { $0.id == pageID }?.states ?? ["normal"]
        VStack(spacing: 0) {
            Picker(pageID, selection: $state) {
                ForEach(states, id: \.self) { item in
                    Text(item).tag(item)
                }
            }
            .pickerStyle(.menu)
            L10TeamsRoot(pageID: pageID, state: state)
                .id(state)
        }
        .background(CheinPaper.ground)
    }
}

#Preview("team-create") { L10StateBrowser(pageID: "team-create") }
#Preview("team-detail") { L10StateBrowser(pageID: "team-detail") }
#Preview("team-join") { L10StateBrowser(pageID: "team-join") }
#Preview("my-teams") { L10StateBrowser(pageID: "my-teams") }
#if DEBUG
#Preview("club-topic-detail") {
    L10StateBrowser(pageID: "club-topic-detail")
        .environment(\.l10TopicConsole, TopicConsolePreview.data)
}
#endif
#Preview("club-topic-story") { L10StateBrowser(pageID: "club-topic-story") }
#Preview("team-detail en") {
    L10TeamsRoot(pageID: "team-detail", state: "normal")
        .environment(\.cheinLang, .en)
}
#Preview("story en") {
    L10TeamsRoot(pageID: "club-topic-story", state: "play")
        .environment(\.cheinLang, .en)
}

// Prototype states added 12-21 (forms kit, the SENT invitation flow, running member, 我的队伍 filters and lobby).
#Preview("team-create f-empty") { L10TeamsRoot(pageID: "team-create", state: "f-empty") }
#Preview("team-create f-focused") { L10TeamsRoot(pageID: "team-create", state: "f-focused") }
#Preview("team-create f-filled") { L10TeamsRoot(pageID: "team-create", state: "f-filled") }
#Preview("team-create f-error") { L10TeamsRoot(pageID: "team-create", state: "f-error") }
#Preview("team-create f-loading") { L10TeamsRoot(pageID: "team-create", state: "f-loading") }
#Preview("team-detail running-member") { L10TeamsRoot(pageID: "team-detail", state: "running-member") }
#Preview("team-detail invite-send") { L10TeamsRoot(pageID: "team-detail", state: "invite-send") }
#Preview("team-detail invite-send-2") { L10TeamsRoot(pageID: "team-detail", state: "invite-send-2") }
#Preview("team-detail invite-profile") { L10TeamsRoot(pageID: "team-detail", state: "invite-profile") }
#Preview("team-detail invite-sent") { L10TeamsRoot(pageID: "team-detail", state: "invite-sent") }
#Preview("my-teams rows-ok") { L10TeamsRoot(pageID: "my-teams", state: "rows-ok") }
#Preview("my-teams rows-wait") { L10TeamsRoot(pageID: "my-teams", state: "rows-wait") }
#Preview("my-teams rows-lead") { L10TeamsRoot(pageID: "my-teams", state: "rows-lead") }
#Preview("my-teams rows-bad") { L10TeamsRoot(pageID: "my-teams", state: "rows-bad") }
#Preview("my-teams session-empty") { L10TeamsRoot(pageID: "my-teams", state: "session-empty") }
#Preview("my-teams recruit") { L10TeamsRoot(pageID: "my-teams", state: "recruit") }
#Preview("my-teams recruit-loading") { L10TeamsRoot(pageID: "my-teams", state: "recruit-loading") }
#Preview("my-teams recruit-error") { L10TeamsRoot(pageID: "my-teams", state: "recruit-error") }
#Preview("my-teams recruit-empty") { L10TeamsRoot(pageID: "my-teams", state: "recruit-empty") }
#Preview("my-teams recruit-guest") { L10TeamsRoot(pageID: "my-teams", state: "recruit-guest") }

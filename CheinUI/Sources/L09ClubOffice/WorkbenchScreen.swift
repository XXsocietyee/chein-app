import CheinDesign
import CheinRoute
import SwiftUI

/// `club-workbench` is the mini-program's legacy redirect: the latest prototype merged the workbench into club
/// detail, so `normal` shows the club detail page (管理 tab) in place — no holding screen, no timer.
/// The error state offers a busy retry. With a registered `L09ClubOfficeData` it reads the account's owned clubs
/// (as the old route did): only a system spinner while the read runs, then exactly one shows that club's detail,
/// several show a picker, none shows the prototype's `no-permission` box (你还没有可管理的俱乐部),
/// a failed read shows the error state.
/// State-gap conditions (no-permission, pick-club, offline, gone, admin-removed) each show one forward action,
/// matching `proto/pages/clubs-b/club-ops.js`; live `signed-out` / `clubs` take precedence.
struct WorkbenchScreen: View {
    @State private var state: String
    @State private var retrying = false
    @State private var arrived = 0
    @State private var liveOwned: [L09OwnedClub] = []
    @State private var liveSingle: Int?
    @State private var liveRun = 0
    @State private var signingIn = false
    /// The club-creation check, read while the no-club box shows (nil until it answers).
    @State private var creation: L09ClubCreation?
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _state = State(initialValue: state)
    }

    @MainActor private var live: L09ClubOfficeData? { L09Live.data }

    /// The club whose detail page `normal` shows in place: the live owned club, or the fixture club.
    @MainActor private var detailClubID: String? {
        guard state == "normal" else { return nil }
        if let liveSingle { return String(liveSingle) }
        return live == nil ? "c1" : nil
    }

    var body: some View {
        // One container (not a `Group`), so the tasks and sheet below attach once, not to each branch.
        ZStack {
            if let detailClubID {
                // The prototype's redirect target, shown directly: club detail on its 管理 tab.
                OfficeLinkedPage(pageID: CheinLink.to("club-detail") + "?id=\(detailClubID)&tab=manage")
            } else {
                shell
            }
        }
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            signInSheet
        }
        .task(id: retrying) {
            guard retrying else { return }
            if live != nil {
                retrying = false
                liveRun += 1
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, retrying else { return }
            retrying = false
            arrived += 1
            if state == "offline" || state == "error" {
                // Retrying into management shows the club detail directly.
                state = "normal"
            } else {
                enterClub()
            }
        }
        .cheinHaptic(.success, trigger: arrived)
    }

    @MainActor private var shell: some View {
        OfficePage(
            title: CheinCopy(zh: "俱乐部管理", en: "Club management"),
            onRefresh: refreshAction
        ) {
            switch state {
            case "error":
                errorBody
            case "clubs":
                clubPicker
            case "no-club":
                noClubBody
            case "signed-out":
                if live != nil {
                    // Live: the prototype's signed-out copy, opening the app's deferred sign-in sheet.
                    OfficeStatus(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后管理俱乐部", en: "Sign in to manage your club"),
                        detail: CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Sign in to Chein to sync your tickets, clubs and city marks"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                        hugAction: true,
                        action: { signingIn = true }
                    )
                } else {
                    // Fixture: the prototype's signed-out box (no sign-in sheet without a provider).
                    WorkbenchGapBody(state: state, retrying: retrying, onRetry: {})
                }
            case _ where WorkbenchGap.states.contains(state):
                WorkbenchGapBody(state: state, retrying: retrying, onRetry: {
                    guard !retrying else { return }
                    retrying = true
                })
            default:
                // Live owned-clubs read in flight: a system spinner only, then the read routes on its own.
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.sectionTop)
            }
        }
    }

    @MainActor @ViewBuilder private var signInSheet: some View {
        if let live {
            live.l09SignInView()
        }
    }

    /// Pull to refresh for the whole life of a live page (never switched by a mode, which would rebuild the page).
    @MainActor private var refreshAction: (@MainActor () async -> Void)? {
        guard live != nil else { return nil }
        return { await refreshClubs() }
    }

    /// A pull on 选择俱乐部 reads the owned clubs again and keeps the list on screen until they answer. In every
    /// other state it reads nothing (the one-club state shows the club's own page, where this shell never shows).
    @MainActor private func refreshClubs() async {
        guard let live, state == "clubs" else { return }
        let result: CheinLoad<[L09OwnedClub]> = await live.l09OwnedClubs()
        guard !Task.isCancelled, state == "clubs" else { return }
        switch result {
        case .loading:
            return
        case .empty:
            liveOwned = []
            state = "no-permission"
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: !liveOwned.isEmpty) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            state = message == L09LoadMessage.noPermission ? "no-permission" : "error"
        case .loaded(let clubs):
            liveOwned = clubs
            if clubs.count == 1, let only = clubs.first {
                liveSingle = only.id
                state = "normal"
            } else if clubs.isEmpty {
                state = "no-permission"
            }
        }
    }

    @MainActor private func loadLive() async {
        guard let live else { return }
        // Already showing the owned club's detail (the task re-runs when a pushed page pops back).
        if liveSingle != nil, state == "normal" { return }
        guard live.l09SignedIn else {
            state = "signed-out"
            return
        }
        state = "loading"
        liveSingle = nil
        let result: CheinLoad<[L09OwnedClub]> = await live.l09OwnedClubs()
        guard !Task.isCancelled else { return }
        switch result {
        case .loading:
            return
        case .empty:
            liveOwned = []
            // No owned club: the prototype's `no-permission` box (成为主理人 → club-apply).
            state = "no-permission"
        case .failed(let message):
            // A transport failure is the approved 网络未连接 box (重试进入 reads again).
            state = message == L09LoadMessage.offline ? "offline" : "error"
        case .loaded(let clubs):
            liveOwned = clubs
            if clubs.count == 1, let only = clubs.first {
                liveSingle = only.id
                state = "normal"
            } else {
                state = clubs.isEmpty ? "no-permission" : "clubs"
            }
        }
    }

    /// Several owned clubs: pick the one to manage (the old route's owned-clubs list).
    private var clubPicker: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeText(copy: CheinCopy(zh: "选择俱乐部", en: "Choose a club"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side + CheinSpace.side)
                .padding(.bottom, CheinRadius.xs)
            L09SettlementCard {
                ForEach(Array(liveOwned.enumerated()), id: \.offset) { index, club in
                    L09SettlementRow(
                        title: L09Live.server(club.name),
                        subtitle: Self.ownerLine(club),
                        divided: index > 0,
                        lead: OfficeMark(name: club.name, diameter: 44, remote: club.logoURL)
                    ) {
                        open(club.id)
                    }
                }
            }
        }
    }

    /// HTML pick-club: 主理人 · n 名成员 · n 条入会申请 (the owned-clubs read is the host's own clubs). A part the
    /// read does not carry is left out; no waiting request is not written.
    static func ownerLine(_ club: L09OwnedClub) -> CheinCopy {
        var zh: [String] = ["主理人"]
        var en: [String] = ["Host"]
        if let count = club.memberCount {
            zh.append("\(count) 名成员")
            en.append(count == 1 ? "1 member" : "\(count) members")
        }
        if let waiting = club.pendingRequests, waiting > 0 {
            zh.append("\(waiting) 条入会申请")
            en.append(waiting == 1 ? "1 join request" : "\(waiting) join requests")
        }
        return CheinCopy(zh: zh.joined(separator: " · "), en: en.joined(separator: " · "))
    }

    /// No owned club: one forward action, 创建俱乐部, only where creating a club is open (`L09CreateEntry`).
    @MainActor private var noClubBody: some View {
        let creates: Bool = L09CreateEntry.shows(creation, live: live != nil)
        var create: (() -> Void)? = nil
        if creates { create = { office.open(CheinLink.to("club-create")) } }
        return OfficeStatus(
            symbol: "person.3",
            title: CheinCopy(zh: "还没有可管理的俱乐部", en: "No club to manage yet"),
            detail: CheinCopy(zh: "成为俱乐部主理人后，可在这里管理俱乐部", en: "Once you host a club, you can manage it here"),
            actionTitle: creates ? CheinCopy(zh: "创建俱乐部", en: "Create a club") : nil,
            hugAction: true,
            action: create
        )
        .task {
            guard let live, creation == nil else { return }
            creation = await live.l09ClubCreation()
        }
    }

    private var errorBody: some View {
        OfficeStatus(
            symbol: "exclamationmark.triangle",
            title: CheinCopy(zh: "没能进入俱乐部管理", en: "Couldn't open club management"),
            detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Network hiccup. Please try again later."),
            actionTitle: CheinCopy(zh: "重试进入", en: "Retry"),
            busy: retrying,
            hugAction: true,
            action: {
                guard !retrying else { return }
                retrying = true
            }
        )
    }

    private func enterClub() {
        if let id = liveSingle {
            open(id)
        } else if liveOwned.isEmpty, live == nil {
            state = "normal"
        } else if !liveOwned.isEmpty {
            state = "clubs"
        }
    }

    private func open(_ clubID: Int) {
        office.open(CheinLink.to("club-detail") + "?id=\(clubID)&tab=manage")
    }
}

enum WorkbenchGap {
    static let states: [String] = ["signed-out", "no-permission", "pick-club", "offline", "gone", "admin-removed"]
}

/// One managed club in the `pick-club` list.
struct WorkbenchClub: Identifiable {
    let id: String
    let name: CheinCopy
    let detail: CheinCopy
    let roleState: String

    static let samples: [WorkbenchClub] = [
        WorkbenchClub(
            id: "c1",
            name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
            detail: CheinCopy(zh: "主理人 · 26 名成员 · 3 条入会申请", en: "Host · 26 members · 3 join requests"),
            roleState: "owner"
        ),
        WorkbenchClub(
            id: "c2",
            name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"),
            detail: CheinCopy(zh: "管理员 · 58 名成员", en: "Admin · 58 members"),
            roleState: "admin"
        )
    ]
}

/// The workbench's state-gap boxes. Each has exactly one forward action.
struct WorkbenchGapBody: View {
    let state: String
    let retrying: Bool
    let onRetry: () -> Void
    @Environment(\.office) private var office
    @Environment(\.cheinRootTab) private var rootTab

    var body: some View {
        switch state {
        case "signed-out":
            OfficeStatus(
                symbol: "person",
                title: CheinCopy(zh: "登录后管理俱乐部", en: "Sign in to manage your club"),
                detail: CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Sign in to Chein to sync your tickets, clubs and city marks"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                hugAction: true,
                action: { office.open(CheinLink.to("login")) }
            )
        case "no-permission":
            OfficeStatus(
                symbol: "lock",
                title: CheinCopy(zh: "你还没有可管理的俱乐部", en: "You don't manage a club yet"),
                detail: CheinCopy(zh: "这个页面只对成员开放", en: "This page is open to members only"),
                actionTitle: CheinCopy(zh: "成为主理人", en: "Become a host"),
                hugAction: true,
                action: { office.open(CheinLink.to("club-apply")) }
            )
        case "admin-removed":
            OfficeStatus(
                symbol: "lock",
                title: CheinCopy(zh: "你已不是这个俱乐部的管理员", en: "You're no longer an admin of this club"),
                detail: CheinCopy(zh: "你仍是俱乐部成员", en: "You're still a member"),
                actionTitle: CheinCopy(zh: "回到俱乐部", en: "Back to the club"),
                hugAction: true,
                action: { office.open(CheinLink.to("club-detail") + "?id=c1&state=admin-removed") }
            )
        case "gone":
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "俱乐部已解散", en: "This club has been disbanded"),
                actionTitle: CheinCopy(zh: "去俱乐部", en: "Go to clubs"),
                hugAction: true,
                action: {
                    // HTML `data-tab="clubs"`: the 俱乐部 tab, else its page.
                    if let rootTab { rootTab("clubs", nil, nil) } else { office.open(CheinLink.to("clubs")) }
                }
            )
        case "offline":
            OfficeStatus(
                symbol: "wifi.slash",
                title: CheinCopy(zh: "网络未连接", en: "You're offline"),
                actionTitle: CheinCopy(zh: "重试进入", en: "Try again"),
                busy: retrying,
                hugAction: true,
                action: onRetry
            )
        default:
            pickClub
        }
    }

    /// club-ops.js `pick-club`: group title 选择俱乐部, then one card of club rows with their marks.
    private var pickClub: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeText(copy: CheinCopy(zh: "选择俱乐部", en: "Choose a club"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side + CheinSpace.side)
                .padding(.bottom, CheinRadius.xs)
            L09SettlementCard {
                ForEach(Array(WorkbenchClub.samples.enumerated()), id: \.offset) { index, club in
                    L09SettlementRow(
                        title: club.name,
                        subtitle: club.detail,
                        divided: index > 0,
                        lead: OfficeMark(name: club.name.zh, diameter: 44, avatar: index == 0 ? "fe-night.jpg" : "clubs-b/mer1.jpg")
                    ) {
                        office.open(CheinLink.to("club-detail") + "?id=\(club.id)&tab=manage&state=\(club.roleState)")
                    }
                }
            }
        }
    }

    @Environment(\.cheinLang) private var lang
}

#Preview("club-workbench") {
    OfficeStateGallery(states: ["normal", "error"] + WorkbenchGap.states) { WorkbenchScreen(state: $0) }
}

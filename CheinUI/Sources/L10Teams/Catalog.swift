import CheinRoute
import SwiftUI
import CheinDesign

public enum L10Teams {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "team-create",
            title: "发起组队",
            states: ["normal", "started", "submitting", "success", "error", "no-ticket", "signed-out"]
        ),
        CheinPageSpec(
            id: "team-detail",
            title: "队伍详情",
            states: ["normal", "member", "visitor", "full", "running", "ended", "refreshing", "applicants-error", "board-error", "loading", "error", "no-permission", "missing-param", "removed", "disbanded", "stale", "board-empty"]
                + (CheinFeature.v4Review1219 ? ["running-member"] : [])
        ),
        CheinPageSpec(
            id: "team-join",
            title: "加入队伍",
            states: ["normal", "code-entry", "code-error", "joining", "joined", "ticket-required", "join-error", "full", "ended", "loading", "error", "expired", "missing-param", "invite-expired", "legacy-link", "denied", "stale", "under-review", "not-public", "applied"]
        ),
        CheinPageSpec(
            id: "my-teams",
            title: "我的队伍",
            states: ["normal", "nearby", "empty", "loading", "error", "signed-out", "nearby-loading", "nearby-error", "nearby-empty"]
                + (CheinFeature.v4Review1219
                    ? ["rows-ok", "rows-wait", "rows-lead", "rows-bad", "recruit", "recruit-loading", "recruit-error", "recruit-empty", "recruit-guest"]
                    : [])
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
        )
    ]
}

/// The lane receives prototype parameters, never verified team or registration IDs.
/// A hosted page must select a real record again, even for numeric-looking demo IDs.
enum L10Entry: Equatable {
    case preview, routed(String), missingTeam, missingTopic, missingStory
    /// Hosted with a registered `L10TeamsData`: the native page reads the account's own teams.
    case live(String)
    /// Hosted live 队伍详情 for a team id the native live list pushed (re-read with membership required).
    case liveTeam(Int)
    /// Hosted live page pushed another lane's page: `CheinRoutedPage` asks the owning lane.
    case external

    static func resolve(_ id: String, hosted: Bool, live: Bool = false, teamID: Int? = nil,
                        registered: (String) -> Bool) -> Self {
        guard hosted else { return .preview }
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
    /// Push params for the root page (v4: my-teams {tab, ownerType, ownerId, scope} from topic-detail).
    private let params: [String: String]
    @State private var path: [L10StackEntry] = []
    @State private var rootID = UUID()
    @State private var drag: CGFloat = 0
    @State private var pageWidth: CGFloat = 1
    @State private var edgeArmed = false
    @State private var popping = false
    @State private var snapArmed = false
    @State private var snapTick = 0
    @State private var popTask: Task<Void, Never>?
    @StateObject private var session = L10Session()

    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        self.state = state
        self.params = params
    }

    public var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack {
                // Keep each stack item's SwiftUI identity and local state until it is popped.
                ForEach(entries) { entry in
                    let isTop = entry.id == entries.last?.id
                    let isUnder = entry.id == entries.dropLast().last?.id
                    page(entry.pageID, state: entry.state, params: entry.params)
                        .offset(x: isTop ? drag : -width * 0.3 * (1 - min(max(drag, 0), width) / width))
                        .opacity(isTop || isUnder ? 1 : 0)
                        .allowsHitTesting(isTop)
                        .accessibilityHidden(!isTop)
                        .simultaneousGesture(edgeSwipe(width: width))
                }
            }
            .onAppear { pageWidth = width }
            .onChange(of: width) { _, next in pageWidth = next }
        }
        .environment(\.l10Router, L10Router(
            openPage: { id, next in
                push(id, state: next, params: [:])
            },
            back: { pop() },
            openWithParams: { id, next, params in
                push(id, state: next, params: params)
            }
        ))
        .environmentObject(session)
        .preference(key: CheinInnerNavigation.self, value: !path.isEmpty || pageID == "club-topic-detail" || pageID == "club-topic-story")
        .cheinHaptic(session.haptic, trigger: session.hapticTick)
        .cheinHaptic(.selection, trigger: snapTick)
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

    private var entries: [L10StackEntry] {
        [L10StackEntry(id: rootID, pageID: pageID, state: state, params: params)] + path
    }

    private func push(_ id: String, state next: String, params: [String: String]) {
        let entry = L10StackEntry(id: UUID(), pageID: id, state: next, params: params)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            path.append(entry)
            drag = pageWidth
        }
        Task { @MainActor in
            withAnimation(CheinMotion.push) { drag = 0 }
        }
    }

    private func pop(velocity: CGFloat = 0) {
        if path.isEmpty { CheinRoute.exitRoute(); return }
        popTask?.cancel()
        popping = true
        withAnimation(L10Feel.release(CheinMotion.swipeBackFinish, response: 0.32, dampingFraction: 1, velocity: velocity)) {
            drag = pageWidth
        }
        popTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            guard Task.isCancelled == false else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                if path.isEmpty == false { path.removeLast() }
                drag = 0
                popping = false
            }
        }
    }

    private func edgeSwipe(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard path.isEmpty == false else { return }
                let edge = CheinSpace.side + CheinRadius.xs
                if edgeArmed == false {
                    guard value.startLocation.x < edge else { return }
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    edgeArmed = true
                    popTask?.cancel()
                    popping = false
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L10Feel.resist(value.translation.width, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = value.translation.width > width * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    snapTick += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                let wasArmed = edgeArmed
                edgeArmed = false
                guard wasArmed else { return }
                let projected = value.predictedEndTranslation.width
                if projected > width * 0.5 {
                    if snapArmed == false { snapTick += 1 }
                    snapArmed = false
                    pop(velocity: value.velocity.width)
                } else {
                    snapArmed = false
                    withAnimation(L10Feel.release(CheinMotion.swipeBackCancel, response: 0.36, dampingFraction: 0.84, velocity: value.velocity.width)) {
                        drag = 0
                    }
                }
            }
    }

    @ViewBuilder
    private func page(_ id: String, state: String, params: [String: String]) -> some View {
        let liveData: L10TeamsData? = CheinData.resolve(L10TeamsData.self)
        switch L10Entry.resolve(id, hosted: sessionPage != nil, live: liveData != nil,
                                teamID: params["teamId"].flatMap(Int.init),
                                registered: { CheinSessionPage.path(for: $0) != nil }) {
        case .live(let destination):
            if destination == "team-join" {
                TeamJoinView(state: "code-entry", live: liveData)
            } else if destination == "team-create", let liveData {
                TeamCreateLiveView(live: liveData)
            } else {
                let lobby = CheinFeature.v4Review1219 && params["tab"] == "recruit" && params["ownerId"] != nil
                MyTeamsView(
                    state: lobby ? "recruit-loading" : state.hasPrefix("nearby") ? "nearby-loading" : "loading",
                    live: liveData,
                    params: CheinFeature.v4Review1219 ? params : [:],
                    lobbyLive: CheinFeature.v4Review1219 ? CheinData.resolve(L10TeamProgressData.self) : nil
                )
            }
        case .liveTeam(let teamID):
            if let liveData {
                TeamDetailLiveView(teamID: teamID, live: liveData)
            } else {
                TeamDetailView(state: "missing-param")
            }
        case .external:
            // Prototype params are demo values; a live page never forwards them as record selections.
            L10ExternalPage(pageID: id, state: state, params: [:])
        case .routed(let destination):
            CheinRoutedPage(id: destination)
        case .missingTeam:
            TeamDetailView(state: "missing-param")
        case .missingTopic, .missingStory:
            // Preserve the missing-link state without offering to share a sample event.
            let story = id == "club-topic-story"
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
                    systemImage: "exclamationmark.triangle",
                    primary: CheinCopy(zh: "返回", en: "Back"),
                    primaryKind: .secondary,
                    onPrimary: { pop() }
                )
            }
            .topicSwipeBack(enabled: true) { pop() }
        case .preview:
            previewPage(id, state: state, params: params)
        }
    }

    @ViewBuilder
    private func previewPage(_ id: String, state: String, params: [String: String]) -> some View {
        switch id {
        case "team-create":
            TeamCreateView(state: state)
        case "team-detail":
            TeamDetailView(state: state)
        case "team-join":
            TeamJoinView(state: state)
        case "my-teams":
            MyTeamsView(state: state, params: CheinFeature.v4Review1219 ? params : [:])
        case "club-topic-detail":
            TopicDetailView(state: state)
        case "club-topic-story":
            TopicStoryView(state: state)
        default:
            L10ExternalPage(pageID: id, state: state, params: params)
        }
    }
}

private struct L10StackEntry: Identifiable {
    let id: UUID
    let pageID: String
    let state: String
    let params: [String: String]
}

struct L10ExternalPage: View {
    let pageID: String
    var state: String = "normal"
    var params: [String: String] = [:]

    var body: some View {
        CheinRoutedPage(id: pageID, state: state, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        L10Scaffold(title: CheinCopy(zh: pageID, en: pageID)) {
            L10Status(
                title: CheinCopy(zh: "已打开 \(pageID)", en: "Opened \(pageID)"),
                detail: CheinCopy(zh: "这一页在别的车道里", en: "This page lives in another lane"),
                systemImage: "arrow.right.circle"
            )
        }
        .accessibilityLabel(Text(CheinLink.to(pageID)))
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
        .background(CheinColor.ground)
    }
}

#Preview("team-create") { L10StateBrowser(pageID: "team-create") }
#Preview("team-detail") { L10StateBrowser(pageID: "team-detail") }
#Preview("team-join") { L10StateBrowser(pageID: "team-join") }
#Preview("my-teams") { L10StateBrowser(pageID: "my-teams") }
#Preview("club-topic-detail") { L10StateBrowser(pageID: "club-topic-detail") }
#Preview("club-topic-story") { L10StateBrowser(pageID: "club-topic-story") }
#Preview("team-detail en") {
    L10TeamsRoot(pageID: "team-detail", state: "normal")
        .environment(\.cheinLang, .en)
}
#Preview("story en") {
    L10TeamsRoot(pageID: "club-topic-story", state: "play")
        .environment(\.cheinLang, .en)
}

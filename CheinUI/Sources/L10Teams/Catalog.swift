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
            states: ["normal", "member", "visitor", "full", "running", "ended", "refreshing", "applicants-error", "board-error", "loading", "error", "no-permission", "missing-param"]
        ),
        CheinPageSpec(
            id: "team-join",
            title: "加入队伍",
            states: ["normal", "code-entry", "code-error", "joining", "joined", "ticket-required", "join-error", "full", "ended", "loading", "error", "expired", "missing-param"]
        ),
        CheinPageSpec(
            id: "my-teams",
            title: "我的队伍",
            states: ["normal", "nearby", "empty", "loading", "error", "signed-out", "nearby-loading", "nearby-error", "nearby-empty"]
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

public struct L10TeamsRoot: View {
    private let pageID: String
    private let state: String
    @State private var path: [String] = []
    @State private var landing: [String: String] = [:]
    @StateObject private var session = L10Session()

    public init(pageID: String, state: String = "normal") {
        self.pageID = pageID
        self.state = state
    }

    public var body: some View {
        NavigationStack(path: $path) {
            page(pageID, state: state)
                .navigationDestination(for: String.self) { id in
                    page(id, state: landing[id] ?? "normal")
                }
        }
        .environment(\.l10Router, L10Router(
            openPage: { id, next in
                landing[id] = next
                path.append(id)
            },
            back: {
                if path.isEmpty == false { path.removeLast() }
            }
        ))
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

    @ViewBuilder
    private func page(_ id: String, state: String) -> some View {
        switch id {
        case "team-create":
            TeamCreateView(state: state)
        case "team-detail":
            TeamDetailView(state: state)
        case "team-join":
            TeamJoinView(state: state)
        case "my-teams":
            MyTeamsView(state: state)
        case "club-topic-detail":
            TopicDetailView(state: state)
        case "club-topic-story":
            TopicStoryView(state: state)
        default:
            L10ExternalPage(pageID: id)
        }
    }
}

struct L10ExternalPage: View {
    let pageID: String

    var body: some View {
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

import SwiftUI
import CheinDesign

public enum L06Messages {
    /// Page order matches the L06 contract. Titles and states are the prototype registrations.
    /// im-list renders one combined list: owner decision 20 and the current messages panel put inbox and outbox together.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "im-list", title: "消息", states: ["normal", "loading", "empty", "error", "signed-out", "refresh-error", "offline", "outbox"]),
        CheinPageSpec(id: "im-chat", title: "聊天", states: ["normal", "loading", "empty", "error", "missing", "ended", "no-permission", "blocked", "failed", "offline", "keyboard", "voice", "load-more", "system"]),
        CheinPageSpec(id: "im-new", title: "新消息", states: ["normal", "empty"]),
        CheinPageSpec(id: "friend-profile", title: "主页", states: ["normal", "empty", "loading", "following", "blocked", "missing", "signed-out"]),
        CheinPageSpec(id: "blocked-users", title: "黑名单", states: ["normal", "empty"]),
        CheinPageSpec(id: "social-privacy", title: "私信与帖文隐私", states: ["normal"]),
        CheinPageSpec(id: "channel-create", title: "新建群聊", states: ["normal", "empty", "submitting", "success", "failed", "signed-out"]),
        CheinPageSpec(id: "channel-chat", title: "频道", states: ["normal", "loading", "empty", "error", "muted", "readonly", "banned", "not-member", "ended", "failed", "offline", "keyboard", "voice", "signed-out"]),
        CheinPageSpec(id: "channel-info", title: "频道信息", states: ["normal", "owner", "loading", "error", "no-permission"]),
        CheinPageSpec(id: "post-detail", title: "帖文", states: ["normal", "no-media", "long-value", "loading", "error", "gone", "missing", "closed", "empty", "comments-empty", "comments-error", "signed-out"]),
        CheinPageSpec(id: "post-compose", title: "新建帖文", states: ["normal", "draft", "edit", "submitting", "success", "review", "failed", "signed-out"])
    ]
}

@MainActor
public struct L06MessagesScreen: View {
    @StateObject private var session: L06Session
    @Environment(\.cheinLang) private var lang

    public init(pageID: String, state: String = "normal") {
        _session = StateObject(wrappedValue: L06Session(pageID: pageID, state: state))
    }

    public var body: some View {
        ZStack {
            if let route = session.stack.last {
                screen(route).id(route.id)
            }
            L06Chrome()
        }
        .environmentObject(session)
        .cheinHaptic(session.haptic, trigger: session.hapticTick)
        .onAppear { session.lang = lang }
        .onChange(of: lang) { _, new in session.lang = new }
    }

    @ViewBuilder
    private func screen(_ route: L06Route) -> some View {
        switch route.pageID {
        case "im-list": IMListView(state: route.state)
        case "im-chat": L06ChatView(kind: .direct, state: route.state)
        case "im-new": IMNewView(state: route.state)
        case "friend-profile": FriendProfileView(state: route.state)
        case "blocked-users": BlockedUsersView(state: route.state)
        case "social-privacy": SocialPrivacyView()
        case "channel-create": ChannelCreateView(state: route.state)
        case "channel-chat": L06ChatView(kind: .room, state: route.state)
        case "channel-info": ChannelInfoView(state: route.state)
        case "post-detail": PostDetailView(state: route.state)
        case "post-compose": PostComposeView(state: route.state)
        default: IMListView(state: "normal")
        }
    }
}

#Preview("消息") { L06MessagesScreen(pageID: "im-list", state: "normal") }
#Preview("聊天") { L06MessagesScreen(pageID: "im-chat", state: "normal") }
#Preview("频道") { L06MessagesScreen(pageID: "channel-chat", state: "normal") }
#Preview("帖文") { L06MessagesScreen(pageID: "post-detail", state: "normal") }

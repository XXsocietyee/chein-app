import CheinRoute
import SwiftUI
import CheinDesign

public enum L06Messages {
    /// Page order matches the L06 contract. Titles and states are the prototype registrations.
    /// im-list is the single consolidated 消息 list (proto/pages/channel/zz-messages.js, owner 12-12).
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

    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        _session = StateObject(wrappedValue: L06Session(pageID: pageID, state: state, params: params))
    }

    public var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack {
                ForEach(Array(session.stack.enumerated()), id: \.element.id) { index, route in
                    let top = index == session.stack.count - 1
                    screen(route)
                        .id(route.id)
                        .scaleEffect(pageScale(index))
                        .offset(x: pageX(index, width: width))
                        .allowsHitTesting(top && session.edge == 0)
                        .transition(session.zoom ? AnyTransition.scale.combined(with: .opacity) : .move(edge: .trailing))
                }
                L06Chrome()
            }
            .animation(session.draggingEdge ? nil : CheinMotion.push, value: session.stack.count)
            .animation(session.draggingEdge ? nil : CheinMotion.push, value: session.zoom)
            .animation(session.draggingEdge ? nil : (session.edge == 0 ? CheinMotion.swipeBackCancel : CheinMotion.swipeBackFinish), value: session.edge)
            .simultaneousGesture(edgeSwipe(width))
        }
        .environmentObject(session)
        .cheinHaptic(session.haptic, trigger: session.hapticTick)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: session.stack.count > 1) }
        .onAppear { session.lang = lang }
        .onChange(of: lang) { _, new in session.lang = new }
    }

    private func pageScale(_ index: Int) -> CGFloat {
        let depth = session.stack.count - 1 - index
        if depth == 1, session.zoom { return 0.94 }
        return 1
    }

    private func pageX(_ index: Int, width: CGFloat) -> CGFloat {
        let depth = session.stack.count - 1 - index
        if depth == 0 { return session.edge }
        if depth == 1, !session.zoom {
            let progress = min(1, session.edge / max(width, 1))
            return -width * 0.3 * (1 - progress)
        }
        return 0
    }

    private func edgeSwipe(_ width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard session.stack.count > 1 else { return }
                guard value.startLocation.x < CheinSpace.side else { return }
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                session.followEdge(value.translation.width)
            }
            .onEnded { value in
                guard session.draggingEdge else { return }
                session.endEdge(pastHalf: value.translation.width > width * 0.5, width: width)
            }
    }

    @ViewBuilder
    private func screen(_ route: L06Route) -> some View {
        switch route.pageID {
        case "im-list": IMListView(state: route.state)
        case "im-chat": L06ChatView(kind: .direct, route: route)
        case "im-new": L06NewMessages(state: route.state)
        case "friend-profile": FriendProfileView(state: route.state)
        case "blocked-users": BlockedUsersView(state: route.state)
        case "social-privacy": SocialPrivacyView()
        case "channel-create": ChannelCreateView(state: route.state)
        case "channel-chat": L06ChatView(kind: .room, route: route)
        case "channel-info": ChannelInfoView(state: route.state)
        case "post-detail": PostDetailView(state: route.state, context: route.params)
        case "post-compose": PostComposeView(route: route)
        default: CheinRoutedPage(id: route.pageID, state: route.state, params: route.routedParams) { IMListView(state: "normal") }
        }
    }
}

#Preview("消息") { L06MessagesScreen(pageID: "im-list", state: "normal") }
#Preview("聊天") { L06MessagesScreen(pageID: "im-chat", state: "normal") }
#Preview("频道") { L06MessagesScreen(pageID: "channel-chat", state: "normal") }
#Preview("帖文") { L06MessagesScreen(pageID: "post-detail", state: "normal") }

import CheinRoute
import SwiftUI
import CheinDesign

public enum L06Messages {
    /// Page order matches the L06 contract. Titles and states are the prototype registrations.
    /// im-list is the single consolidated 消息 list (proto/pages/channel/zz-messages.js, owner 12-12).
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "im-list", title: "消息", states: ["normal", "loading", "empty", "error", "signed-out", "refresh-error", "offline", "outbox", "merchant", "invite-error", "alert-on", "alert-off", "alert-unsupported"]),
        CheinPageSpec(id: "im-chat", title: "聊天", states: ["normal", "loading", "empty", "error", "missing", "ended", "no-permission", "blocked", "failed", "offline", "keyboard", "voice", "load-more", "system", "signed-out", "review", "review-loading", "review-error", "routes-loading", "routes-error"]),
        CheinPageSpec(id: "im-new", title: "新消息", states: ["normal", "empty"]),
        CheinPageSpec(id: "friend-profile", title: "主页", states: ["normal", "empty", "loading", "following", "blocked", "missing", "signed-out", "error"]),
        CheinPageSpec(id: "blocked-users", title: "黑名单", states: ["normal", "empty"]),
        CheinPageSpec(id: "social-privacy", title: "私信与帖文隐私", states: ["normal"]),
        CheinPageSpec(id: "channel-create", title: "新建群聊", states: ["normal", "empty", "submitting", "success", "failed", "signed-out"]),
        CheinPageSpec(id: "channel-chat", title: "频道", states: ["normal", "loading", "empty", "error", "muted", "readonly", "banned", "not-member", "ended", "failed", "offline", "keyboard", "voice", "signed-out"]),
        CheinPageSpec(id: "channel-info", title: "频道信息", states: ["normal", "owner", "loading", "error", "no-permission", "signed-out"]),
        CheinPageSpec(id: "post-detail", title: "帖文", states: ["normal", "no-media", "long-value", "loading", "error", "gone", "missing", "closed", "empty", "comments-empty", "comments-error", "signed-out"]),
        CheinPageSpec(id: "post-compose", title: "新建帖文", states: ["normal", "draft", "edit", "submitting", "success", "review", "failed", "signed-out"])
    ]
}

enum L06Presentation: EnvironmentKey, Hashable {
    case standard, preview
    static let defaultValue = L06Presentation.standard

    /// These screens use scripted conversations or local-only settings. Route IDs and parameters never grant a live session.
    func unavailableTitle(for pageID: String) -> CheinCopy? {
        guard self == .standard else { return nil }
        switch pageID {
        case "im-list": return CheinCopy(zh: "消息", en: "Messages")
        case "im-chat": return CheinCopy(zh: "聊天", en: "Chat")
        case "im-new": return CheinCopy(zh: "新消息", en: "New message")
        case "friend-profile": return CheinCopy(zh: "个人主页", en: "Profile")
        case "blocked-users": return CheinCopy(zh: "黑名单", en: "Blocked")
        case "social-privacy": return CheinCopy(zh: "私信与帖文隐私", en: "DM and post privacy")
        case "channel-create": return CheinCopy(zh: "新建群聊", en: "New group chat")
        case "channel-chat": return CheinCopy(zh: "频道", en: "Channel")
        case "channel-info": return CheinCopy(zh: "频道信息", en: "Channel info")
        default: return nil
        }
    }
}

extension L06Session {
    func friendProfileBack(local: (@MainActor @Sendable () -> Void)?) -> (() -> Void)? {
        if stack.count == 1, let local { return { local() } }
        guard canGoBack else { return nil }
        return { self.back() }
    }
}

extension EnvironmentValues {
    var l06Presentation: L06Presentation {
        get { self[L06Presentation.self] }
        set { self[L06Presentation.self] = newValue }
    }
}

extension View {
    /// Only standalone previews may opt into simulated messages and receipts.
    public func cheinMessagesPreview(_ enabled: Bool) -> some View {
        environment(\.l06Presentation, enabled ? .preview : .standard)
    }
}

@MainActor
public struct L06MessagesScreen: View {
    @Environment(\.l06Presentation) private var presentation
    private let root: L06Route

    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        root = L06Route(pageID: pageID, state: state, params: params)
    }

    public var body: some View {
        // Discard the preview's navigation, action closures and pending toasts when leaving it.
        L06RouteStack(root: root, presentation: presentation).id(presentation)
    }
}

@MainActor
private struct L06RouteStack: View {
    @StateObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinLocalBack) private var localBack
    /// The top page pops its own pushes (the live chat's message detail): edge-back is its, not this stack's.
    @State private var topHandlesBack = false
    let presentation: L06Presentation

    init(root: L06Route, presentation: L06Presentation) {
        self.presentation = presentation
        _session = StateObject(wrappedValue: L06Session(pageID: root.pageID, state: root.state, params: root.params))
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack {
                ForEach(Array(session.stack.enumerated()), id: \.element.id) { index, route in
                    let top = index == session.stack.count - 1
                    screen(route)
                        .id(route.id)
                        .onPreferenceChange(CheinInnerNavigation.self) { active in
                            if top { topHandlesBack = active }
                        }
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
            .onChange(of: session.stack.count) { _, _ in topHandlesBack = false }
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
                guard session.stack.count > 1, !topHandlesBack else { return }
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
        if Self.liveWired(route) {
            destination(route)
        } else if let title = presentation.unavailableTitle(for: route.pageID) {
            if route.pageID == "friend-profile" {
                missingProfile(title)
            } else {
                unavailable(title, pageID: route.pageID)
            }
        } else {
            destination(route)
        }
    }

    /// Pages that read the app's live data (L06MessagesData) instead of scripted samples:
    /// the 消息 list, and a chat opened from it by a real conversation id.
    private static func liveWired(_ route: L06Route) -> Bool {
        if route.pageID == "blocked-users" { return CheinSafety.data != nil }
        guard L06Live.data != nil else { return false }
        switch route.pageID {
        case "im-list":
            return route.state == "normal"
        case "im-chat":
            guard let raw = route.params["conversation"], let id = Int(raw) else { return false }
            return id > 0
        default:
            return false
        }
    }

    private func chatBack() {
        session.friendProfileBack(local: localBack)?()
    }

    // Render the prototype's missing state directly. FriendProfileView initializes a demo user before onAppear.
    private func missingProfile(_ title: CheinCopy) -> some View {
        let back = session.friendProfileBack(local: localBack)
        return VStack(alignment: .leading, spacing: 0) {
            if let back { CheinBackButton(action: back) }
            ScrollView {
                L06Label(title, style: .largeTitle, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                L06PeopleEmpty(
                    icon: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接参数不完整", en: "Link parameters are incomplete"),
                    detail: CheinCopy(zh: "没有找到这位玩家", en: "Couldn't find this player"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    action: back
                )
                .accessibilityIdentifier("friend-profile.missing")
            }
        }
        .cheinGround(.content)
    }

    private func unavailable(_ title: CheinCopy, pageID: String) -> some View {
        L06Page(title: title, root: true) {
            ScrollView {
                switch pageID {
                case "blocked-users":
                    L06Status(title: CheinCopy(zh: "暂时无法查看或修改黑名单", en: "You can’t view or edit your blocked list right now."))
                        .accessibilityIdentifier("blocked-users.unavailable")
                case "social-privacy":
                    L06Status(title: CheinCopy(zh: "暂时无法查看或修改隐私设置", en: "You can’t view or change your privacy settings right now."))
                        .accessibilityIdentifier("social-privacy.unavailable")
                default:
                    L06Status(title: CheinCopy(zh: "消息功能暂不可用", en: "Messaging is currently unavailable"),
                              detail: CheinCopy(zh: "当前无法连接到会话，不能查看或发送消息。", en: "You can’t view or send messages here right now."))
                        .accessibilityIdentifier("messages.unavailable")
                }
            }
        }
    }

    @ViewBuilder
    private func destination(_ route: L06Route) -> some View {
        switch route.pageID {
        case "im-list": IMListView(state: route.state)
        case "im-chat":
            // A live conversation from im-list opens the session's own chat for that conversation id;
            // never the prototype chat seeded with sample messages.
            if let raw = route.params["conversation"], let conversationID = Int(raw), conversationID > 0,
               let data = L06Live.data {
                if let chat = data.chatDestination(conversationID: conversationID) {
                    // This stack has no navigation bar: the hosted chat draws its own back + safety controls.
                    // Its message-detail links still need a NavigationStack, or they render disabled (QA-040).
                    CheinNavigationRoot {
                        chat.toolbar(.hidden, for: .navigationBar)
                    }
                    .environment(\.cheinLocalBack, { chatBack() })
                } else {
                    unavailable(CheinCopy(zh: "消息", en: "Messages"), pageID: route.pageID)
                }
            } else {
                L06ChatView(kind: .direct, route: route)
            }
        case "im-new": L06NewMessages(state: route.state)
        case "friend-profile": FriendProfileView(state: route.state)
        case "blocked-users": BlockedUsersView(state: route.state)
        case "social-privacy": SocialPrivacyView()
        case "channel-create": ChannelCreateView(state: route.state)
        case "channel-chat": L06ChatView(kind: .room, route: route)
        case "channel-info": ChannelInfoView(state: route.state)
        case "post-detail": PostDetailView(state: route.state, context: route.params)
        case "post-compose": PostComposeView(route: route)
        default:
            CheinRoutedPage(id: route.pageID, state: route.state, params: route.routedParams) {
                if presentation == .preview {
                    IMListView(state: "normal")
                } else {
                    unavailable(CheinCopy(zh: "消息", en: "Messages"), pageID: route.pageID)
                }
            }
        }
    }
}

#Preview("消息") { L06MessagesScreen(pageID: "im-list", state: "normal").cheinMessagesPreview(true) }
#Preview("聊天") { L06MessagesScreen(pageID: "im-chat", state: "normal").cheinMessagesPreview(true) }
#Preview("频道") { L06MessagesScreen(pageID: "channel-chat", state: "normal").cheinMessagesPreview(true) }
#Preview("帖文") { L06MessagesScreen(pageID: "post-detail", state: "normal").cheinMessagesPreview(true) }

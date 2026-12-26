import CheinRoute
import SwiftUI
import CheinDesign

public enum L06Messages {
    /// Page order matches the L06 contract. Titles and states are the prototype registrations.
    /// im-list is the single consolidated 消息 list (proto/pages/channel/zz-messages.js, owner 12-12).
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "im-list", title: "消息", states: ["normal", "loading", "empty", "error", "signed-out", "refresh-error", "offline", "outbox", "merchant", "invite-error", "alert-on", "alert-off", "alert-unsupported"]),
        CheinPageSpec(id: "im-chat", title: "聊天", states: ["normal", "loading", "empty", "error", "missing", "ended", "no-permission", "blocked", "failed", "offline", "keyboard", "voice", "load-more", "system", "signed-out", "review", "review-loading", "review-error", "routes-loading", "routes-error", "invite", "invite-open", "live", "live-refused"]),
        CheinPageSpec(id: "im-new", title: "新消息", states: ["normal", "empty"]),
        CheinPageSpec(id: "im-requests", title: "私信请求", states: ["normal", "one", "many", "list", "empty", "loading", "error", "offline", "waiting", "declined-silent"]),
        CheinPageSpec(id: "friend-profile", title: "主页", states: ["normal", "empty", "loading", "following", "blocked", "missing", "signed-out", "error"]),
        CheinPageSpec(id: "blocked-users", title: "黑名单", states: ["normal", "empty"]),
        CheinPageSpec(id: "social-privacy", title: "私信与帖文隐私", states: ["normal"]),
        CheinPageSpec(id: "channel-create", title: "新建群聊", states: ["normal", "empty", "submitting", "success", "failed", "signed-out"]),
        CheinPageSpec(id: "channel-chat", title: "频道", states: ["normal", "loading", "empty", "error", "muted", "readonly", "banned", "not-member", "ended", "failed", "offline", "keyboard", "voice", "signed-out", "live", "poll", "poll-voted", "poll-own", "poll-closed", "poll-new", "poll-filled"]),
        CheinPageSpec(id: "channel-info", title: "频道信息", states: ["normal", "owner", "loading", "error", "no-permission", "signed-out"]),
        CheinPageSpec(id: "chat-photos", title: "照片", states: ["normal", "one", "viewer", "saving", "saved", "save-denied", "empty", "loading", "error", "offline", "local"]),
        CheinPageSpec(id: "post-detail", title: "帖文", states: ["normal", "no-media", "long-value", "loading", "error", "gone", "missing", "closed", "empty", "comments-empty", "comments-error", "signed-out"]),
        CheinPageSpec(id: "post-compose", title: "新建帖文", states: ["normal", "draft", "edit", "submitting", "success", "review", "failed", "signed-out", "f-empty", "f-focused", "f-filled", "f-error", "f-loading", "drafts", "drafts-empty"])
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
        case "im-requests": return CheinCopy(zh: "私信请求", en: "Message requests")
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
        #if DEBUG
        // `@live` picture states draw the live view with scripted answers; every other screen reads the real source.
        if let sample = L06LiveSample.make(pageID: pageID, state: state) {
            L06Live.sample = sample
            root = L06Route(pageID: pageID, state: "normal", params: params.merging(L06LiveSample.params(pageID: pageID)) { $1 })
            return
        }
        L06Live.sample = nil
        #endif
        root = L06Route(pageID: pageID, state: state, params: params)
    }

    public var body: some View {
        // Discard the preview's navigation, action closures and pending toasts when leaving it.
        L06RouteStack(root: root, presentation: presentation).id(presentation)
    }
}

/// Hands the pop of a hosted first page to the session, for a page that leaves by itself (隐藏会话, 返回).
private struct L06LeavesHostedPage: ViewModifier {
    @Environment(\.cheinLanePop) private var pop
    let session: L06Session

    func body(content: Content) -> some View {
        content.onAppear { if let pop { session.leave = pop } }
    }
}

@MainActor
private struct L06RouteStack: View {
    @StateObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinLocalBack) private var localBack
    let presentation: L06Presentation

    init(root: L06Route, presentation: L06Presentation) {
        self.presentation = presentation
        _session = StateObject(wrappedValue: L06Session(pageID: root.pageID, state: root.state, params: root.params))
    }

    var body: some View {
        // Each page above the first is a real navigation push: the system back and edge swipe pop exactly one.
        CheinLaneStack(path: pushes) {
            if let root = session.stack.first { screen(root) }
        } destination: { push in
            L06PushedRoute(push: push, session: session) { screen($0) }
        } chrome: { page in
            page
                .overlay { L06Chrome() }
                .modifier(L06LeavesHostedPage(session: session))
                .environmentObject(session)
        }
        .environmentObject(session)
        .cheinHaptic(session.haptic, trigger: session.hapticTick)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: session.stack.count > 1) }
        .onAppear { session.lang = lang }
        .onChange(of: lang) { _, new in session.lang = new }
    }

    /// The pages above the first as the lane path; a system pop drops them from the session.
    private var pushes: Binding<[L06Push]> {
        let session = session
        return Binding(
            get: { session.stack.dropFirst().map { L06Push(id: $0.id) } },
            set: { next in
                let kept = Set(next.map(\.id))
                session.stack = Array(session.stack.prefix(1)) + session.stack.dropFirst().filter { kept.contains($0.id) }
            }
        )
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
        #if DEBUG
        if U3ChatLiveSample.shows(route) { return true }
        #endif
        guard L06Live.data != nil else { return false }
        switch route.pageID {
        case "im-list":
            return route.state == "normal"
        case "im-new":
            // QA-169: recent direct chats from the live conversation list (People.swift L06NewMessages).
            return route.state == "normal"
        case "im-chat", "channel-chat":
            return U3ChatLiveStore.conversationID(route) > 0
        default:
            return false
        }
    }

    // Render the prototype's missing state directly. FriendProfileView initializes a demo user before onAppear.
    private func missingProfile(_ title: CheinCopy) -> some View {
        let back = session.friendProfileBack(local: localBack)
        return VStack(alignment: .leading, spacing: 0) {
            if let back { L06Back(action: back) }
            ScrollView {
                L06PeopleEmpty(
                    icon: "exclamationmark.triangle",
                    title: CheinCopy(zh: "没有找到这位玩家", en: "Can't find this player")
                )
                .accessibilityIdentifier("friend-profile.missing")
            }
        }
        .cheinGround(.content)
        .navigationTitle(title.text(lang))
        .l06TitleMode(large: true)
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
                    L06Status(title: CheinCopy(zh: "消息功能暂不可用", en: "Messaging is currently unavailable"))
                        .accessibilityIdentifier("messages.unavailable")
                }
            }
        }
    }

    @ViewBuilder
    private func destination(_ route: L06Route) -> some View {
        #if DEBUG
        if U3ChatLiveSample.shows(route) {
            U3ChatLiveSample.page(route)
        } else {
            page(route)
        }
        #else
        page(route)
        #endif
    }

    @ViewBuilder
    private func page(_ route: L06Route) -> some View {
        let conversationID = U3ChatLiveStore.conversationID(route)
        switch route.pageID {
        case "im-list": IMListView(state: route.state, params: route.params)
        case "im-chat":
            // A real conversation never falls back to the prototype chat seeded with sample messages.
            if conversationID > 0 {
                if let chat = U3ChatLive.entry(conversationID: conversationID, route: route) {
                    chat
                } else if U3ChatLive.data?.isSignedIn == false {
                    L06ChatSignedOut(conversationID: conversationID, route: route, title: CheinCopy(zh: "消息", en: "Messages"))
                } else {
                    unavailable(CheinCopy(zh: "消息", en: "Messages"), pageID: route.pageID)
                }
            } else {
                L06ChatView(kind: .direct, route: route)
            }
        case "im-new": L06NewMessages(state: route.state)
        case "im-requests": U3ImRequestsPage(state: route.state, params: route.params)
        case "friend-profile": FriendProfileView(state: route.state)
        case "blocked-users": BlockedUsersView(state: route.state)
        case "social-privacy": SocialPrivacyView()
        case "channel-create": ChannelCreateView(state: route.state)
        case "channel-info": ChannelInfoView(state: route.state)
        case "chat-photos": U3ChatPhotosView(route: route)
        case "channel-chat":
            if conversationID > 0 {
                if let chat = U3ChatLive.entry(conversationID: conversationID, route: route) {
                    chat
                } else if U3ChatLive.data?.isSignedIn == false {
                    L06ChatSignedOut(conversationID: conversationID, route: route, title: CheinCopy(zh: "频道", en: "Channel"))
                } else {
                    unavailable(CheinCopy(zh: "频道", en: "Channel"), pageID: route.pageID)
                }
            } else {
                L06ChatView(kind: .room, route: route)
            }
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

/// A chat link opened signed out (a shared or tapped `conversation=` link): the im-list signed-out state, 登录后查看消息 +
/// 登录. Back from sign-in the chat opens, read again when the page shows.
private struct L06ChatSignedOut: View {
    let conversationID: Int
    let route: L06Route
    let title: CheinCopy
    @EnvironmentObject private var session: L06Session
    @State private var signedIn = false

    var body: some View {
        Group {
            if signedIn, let chat = U3ChatLive.entry(conversationID: conversationID, route: route) {
                chat
            } else {
                L06Page(title: title, root: true) {
                    ScrollView {
                        L06StateBox(icon: "lock", title: CheinCopy(zh: "登录后查看消息", en: "Sign in to view messages"),
                                    actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                            session.go(CheinLink.to("login"))
                        }
                        .accessibilityIdentifier("messages.chat.signed-out")
                    }
                }
            }
        }
        .onAppear { signedIn = U3ChatLive.data?.isSignedIn == true }
    }
}

#Preview("消息") { L06MessagesScreen(pageID: "im-list", state: "normal").cheinMessagesPreview(true) }
#Preview("聊天") { L06MessagesScreen(pageID: "im-chat", state: "normal").cheinMessagesPreview(true) }
#Preview("频道") { L06MessagesScreen(pageID: "channel-chat", state: "normal").cheinMessagesPreview(true) }
#Preview("帖文") { L06MessagesScreen(pageID: "post-detail", state: "normal").cheinMessagesPreview(true) }
#Preview("新建帖文") { L06MessagesScreen(pageID: "post-compose", state: "normal").cheinMessagesPreview(true) }
#Preview("聊天 · 组队邀请") { L06MessagesScreen(pageID: "im-chat", state: "invite").cheinMessagesPreview(true) }
#Preview("聊天 · 组队邀请 · 已打开") { L06MessagesScreen(pageID: "im-chat", state: "invite-open").cheinMessagesPreview(true) }
#Preview("新建帖文 · f-empty") { L06MessagesScreen(pageID: "post-compose", state: "f-empty").cheinMessagesPreview(true) }
#Preview("新建帖文 · f-focused") { L06MessagesScreen(pageID: "post-compose", state: "f-focused").cheinMessagesPreview(true) }
#Preview("新建帖文 · f-filled") { L06MessagesScreen(pageID: "post-compose", state: "f-filled").cheinMessagesPreview(true) }
#Preview("新建帖文 · f-error") { L06MessagesScreen(pageID: "post-compose", state: "f-error").cheinMessagesPreview(true) }
#Preview("新建帖文 · f-loading") { L06MessagesScreen(pageID: "post-compose", state: "f-loading").cheinMessagesPreview(true) }
#Preview("新建帖文 · failed") { L06MessagesScreen(pageID: "post-compose", state: "failed").cheinMessagesPreview(true) }
#Preview("新建帖文 · edit") { L06MessagesScreen(pageID: "post-compose", state: "edit").cheinMessagesPreview(true) }
#Preview("新建帖文 · 草稿箱") { L06MessagesScreen(pageID: "post-compose", state: "drafts").cheinMessagesPreview(true) }
#Preview("新建帖文 · 草稿箱 · 空") { L06MessagesScreen(pageID: "post-compose", state: "drafts-empty").cheinMessagesPreview(true) }

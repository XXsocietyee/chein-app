import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

/// u3 · 12-22 群聊 (channel-chat, `kind: .room`, handoff/u3/channel-chat.html) and one-person chat (im-chat,
/// `kind: .direct`, back to the mini-program layout: handoff/u3b/im-list.html phone 3). Both draw one list,
/// `U3ChannelChatItem`, over the lane's chat model `L06ChatBox` (messages, draft, reply, send, resend, scripted
/// samples) and do not keep a second model. The old `L06ChatView` stays in place; the catalog switch is requested in
/// the PR body.
@MainActor
struct U3ChannelChatView: View {
    static let bottomID = "u3-chat-bottom"

    @EnvironmentObject var session: L06Session
    @Environment(\.cheinLang) var lang
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.openURL) var openURL
    let kind: L06ChatView.Kind
    let route: L06Route
    /// Hosted by a screen with its own bar (the game's left page, `U3TeamChat`): no bar items, no title.
    let embedded: Bool
    /// Drawn above the input; the host's own controls.
    let above: AnyView?

    @StateObject var model: L06ChatBox
    @State var polls: [U3ChannelChatPoll] = []
    @State var queued: [(String, CheinCopy)] = []
    @State var pinnedID: String?
    @State var pinnedTitle: CheinCopy?
    @State var pinnedBy: CheinCopy?
    @State var edited: Set<String> = []
    @State var editingID: String?
    @State var sheet: U3ChannelChatSheet?
    @State var nextSheet: U3ChannelChatSheet?
    @State var failedID: String?
    @State var slowLeft = 0
    @State var jumpID: String?
    @State var voteTick = 0
    @State var loaded = false
    @State var serial = 0
    /// event / club cards (and types this build does not know).
    @State var cards: [U3ChannelChatShareCard] = []
    /// Picture states by message id (nil = shown normally).
    @State var photos: [String: U3ChannelChatPhotoState] = [:]
    /// hh:mm a local message was written (one-person chat shows a time above every message).
    @State var stamps: [String: String] = [:]
    @State var closingPollID: String?
    @State var blockAsk = false
    @State var viewerStart: Int?
    @FocusState var fieldFocused: Bool

    init(kind: L06ChatView.Kind, route: L06Route, embedded: Bool = false, above: AnyView? = nil) {
        self.kind = kind
        self.route = route
        self.embedded = embedded
        self.above = above
        _model = StateObject(wrappedValue: L06ChatBox(kind: kind, state: route.state))
    }

    var isGroup: Bool { kind == .room }
    /// A team's own chat. Leaving the chat is not leaving the team, so its info page links to team-detail.
    var isTeam: Bool { isGroup && (route.state == "team" || route.params["team"] != nil) }
    var phase: String { model.phase }
    var items: [U3ChannelChatItem] { U3ChannelChatItem.merge(model.messages, polls: polls, cards: cards, photos: photos, queued: queued) }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinColor.ground.ignoresSafeArea())
            .modifier(U3ChannelChatInlineTitle(on: !embedded))
            .toolbar {
                if isGroup, !embedded {
                    ToolbarItem(placement: .principal) { titlePill }
                    ToolbarItem(placement: .topBarTrailing) { picture }
                } else if !isGroup, !embedded, !["missing", "no-permission", "signed-out"].contains(phase) {
                    ToolbarItem(placement: .topBarTrailing) { moreMenu }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if isGroup {
                    VStack(spacing: 0) {
                        teamRow
                        pinnedBar
                    }
                } else if !["missing", "no-permission", "signed-out"].contains(phase) {
                    nameLine
                        .overlay(alignment: .trailing) {
                            // No bar item when embedded: mute, report and block stay in reach beside the name.
                            if embedded {
                                moreMenu
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                    .padding(.trailing, CheinSpace.side)
                            }
                        }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if let above { above }
                    bottomBar
                }
            }
            .overlay { viewerOverlay }
            .sheet(item: $sheet, onDismiss: openNextSheet) { which in
                U3ChannelChatSheetBody(which: which, isGroup: isGroup, members: model.members, admin: isAdmin, searchable: searchRows, close: { sheet = nil }, choose: choose)
                    .environmentObject(session)
            }
            .alert(
                session.text(CheinCopy(zh: "结束投票？", en: "End this poll?")),
                isPresented: Binding(get: { closingPollID != nil }, set: { if !$0 { closingPollID = nil } })
            ) {
                Button(session.text(CheinCopy(zh: "结束投票", en: "End poll"))) { if let closingPollID { closePoll(closingPollID) } }
                Button(session.text(CheinCopy(zh: "取消", en: "Cancel")), role: .cancel) {}
            } message: {
                Text(session.text(CheinCopy(zh: "结束以后大家就不能再投了。", en: "No one can vote after it ends.")))
            }
            .confirmationDialog(
                session.text(CheinCopy(zh: "拉黑\(titleText.zh)？", en: "Block \(titleText.en)?")),
                isPresented: $blockAsk,
                titleVisibility: .visible
            ) {
                Button(session.text(CheinCopy(zh: "拉黑", en: "Block")), role: .destructive) {
                    model.phase = "blocked"
                    session.toast("已拉黑", "Blocked", haptic: .success)
                }
            } message: {
                Text(session.text(CheinCopy(zh: "拉黑后对方不能再给你发消息。", en: "They won't be able to message you.")))
            }
            .confirmationDialog(
                session.text(CheinCopy(zh: "这条消息没有发出", en: "This message wasn't sent")),
                isPresented: Binding(get: { failedID != nil }, set: { if !$0 { failedID = nil } }),
                titleVisibility: .visible
            ) {
                Button(session.text(CheinCopy(zh: "重新发送", en: "Send again"))) {
                    if let failedID { model.resend(failedID, session: session) }
                }
                Button(session.text(CheinCopy(zh: "删除", en: "Delete")), role: .destructive) {
                    if let failedID { model.messages.removeAll { $0.id == failedID } }
                }
            }
            .sensoryFeedback(.success, trigger: voteTick)
            .onAppear(perform: bootstrap)
            .onChange(of: model.phase) { old, new in
                if old == "offline", new != "offline" { flushQueue() }
            }
            .onChange(of: model.messages.count) { _, _ in stampNew() }
            .task(id: slowLeft > 0) {
                while slowLeft > 0 {
                    try? await Task.sleep(for: .seconds(1))
                    slowLeft = max(0, slowLeft - 1)
                }
            }
    }

    // MARK: - Setup

    func bootstrap() {
        guard !loaded else { return }
        loaded = true
        model.bootstrap(session: session, catalogState: route.state, params: route.params)
        seedStates()
        // Opened from a search result: scroll to that message and flash it once.
        if let target = route.params["msg"] ?? (route.state == "jump" ? (model.messages.first { $0.kind == .route } ?? model.messages.first)?.id : nil) {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                jumpID = target
            }
        }
        guard isGroup else { return }
        if polls.isEmpty, !["photo-states", "cards", "team"].contains(route.state) {
            polls = U3ChannelChatPoll.samples(room: model.serverID, voted: route.state == "poll-voted")
        }
        if let meet = model.messages.first(where: { $0.kind == .text && $0.text.zh.contains("19:30") }) {
            pinnedID = meet.id
            pinnedTitle = meet.text
            pinnedBy = U3ChannelChatNames.display(meet.author)
        } else if let notice = model.notice {
            pinnedTitle = notice
            pinnedBy = U3ChannelChatNames.display(model.members.first ?? "host")
        }
        if route.state == "slow", U3ChannelChatCapability.slowMode { slowLeft = 24 }
    }

    /// Sample rows for the 12-22 states (previews and CheinHost only; release builds get these from the server).
    func seedStates() {
        #if DEBUG
        let other = isGroup ? (model.serverID == "c1" ? "host" : (model.members.first { $0 != "me" } ?? "host")) : model.peer
        switch route.state {
        case "team" where isGroup:
            model.createdName = CheinCopy(zh: "外滩夜行 2 队", en: "Bund Night Walk, team 2")
            model.createdPicks = ["host", "lin"]
            model.messages = [
                L06Bubble(id: "u3-tm-1", author: "host", kind: .text, text: CheinCopy(zh: "我们三个都到了，可以开始", en: "All three of us are here. Ready to start"), time: CheinCopy(zh: "今天 19:24", en: "Today 19:24")),
                L06Bubble(id: "u3-tm-2", author: "me", kind: .text, text: CheinCopy(zh: "好，我来看路", en: "OK, I'll navigate"), read: false),
                L06Bubble(id: "u3-tm-3", author: "lin", kind: .text, text: CheinCopy(zh: "走慢一点，我想多拍几张", en: "Let's go slowly, I want more photos"))
            ]
            stamps = ["u3-tm-1": "19:24", "u3-tm-2": "19:25", "u3-tm-3": "19:31"]
            model.noMore = true
        case "photo-states":
            model.messages = [
                L06Bubble(id: "u3-ph-1", author: "me", kind: .image, text: CheinCopy(zh: "图片", en: "Photo"), time: CheinCopy(zh: "今天 20:14", en: "Today 20:14"), src: "gameplay/cover-9914401.jpg"),
                L06Bubble(id: "u3-ph-2", author: "me", kind: .image, text: CheinCopy(zh: "图片", en: "Photo"), src: "gameplay/xm-sh.jpg"),
                L06Bubble(id: "u3-ph-3", author: "me", kind: .image, text: CheinCopy(zh: "图片", en: "Photo"), src: "midlife-day.jpg"),
                L06Bubble(id: "u3-ph-4", author: other, kind: .image, text: CheinCopy(zh: "图片", en: "Photo"), src: "fe-night.jpg"),
                L06Bubble(id: "u3-ph-5", author: other, kind: .image, text: CheinCopy(zh: "图片", en: "Photo")),
                L06Bubble(id: "u3-ph-6", author: other, kind: .text, text: CheinCopy(zh: "这张光真好", en: "Great light in this one"))
            ]
            photos = ["u3-ph-1": .sending, "u3-ph-2": .review, "u3-ph-3": .rejected, "u3-ph-4": .review, "u3-ph-5": .removed]
            stamps = ["u3-ph-1": "20:14", "u3-ph-2": "20:14", "u3-ph-3": "20:15", "u3-ph-4": "20:16", "u3-ph-5": "20:18", "u3-ph-6": "20:20"]
            model.noMore = true
        case "cards":
            model.messages = [
                L06Bubble(id: "u3-cd-1", author: "me", kind: .route, text: CheinCopy(zh: "老建筑年份线索", en: "Old Building Year Clues"), detail: CheinCopy(zh: "3.2 km · 6 个点", en: "3.2 km · 6 points"), time: CheinCopy(zh: "今天 19:02", en: "Today 19:02"), topicID: "t5", read: true),
                L06Bubble(id: "u3-cd-2", author: "me", kind: .text, text: CheinCopy(zh: "周六走这条？", en: "Walk this one on Saturday?"), read: true)
            ]
            cards = U3ChannelChatShareCard.samples(author: other, after: "u3-cd-2")
            stamps = ["u3-cd-1": "19:02", "u3-cd-2": "19:02", "u3-card-event": "19:04", "u3-card-club": "19:04", "u3-card-new": "19:05"]
            model.noMore = true
        case "pending" where !isGroup && U3ChannelChatCapability.requests:
            model.peer = "xu"
            model.requestName = "许言"
            model.gateSent = true
            model.noMore = true
            model.messages = [L06Bubble(id: "u3-request", author: "me", kind: .text, text: CheinCopy(zh: "你好，我也常去苏州河拍照，周六一起走吗？", en: "Hi, I shoot along Suzhou Creek too. Walk together on Saturday?"), read: false)]
            stamps = ["u3-request": "15:20"]
        case "poll-closed" where isGroup:
            if var poll = U3ChannelChatPoll.closedSample() {
                poll.after = model.messages.last?.id
                polls = [poll]
                model.messages.append(L06Bubble(id: "u3-poll-end", author: "lin", kind: .system, text: CheinCopy(zh: "林野结束了投票", en: "林野 ended the poll")))
                model.messages.append(L06Bubble(id: "u3-poll-after", author: "host", kind: .text, text: CheinCopy(zh: "那就生煎，走完直接去", en: "Pan-fried buns it is, straight after")))
            }
        default:
            break
        }
        #endif
    }

    /// The captain manages the team on team-detail, not in its chat.
    var isAdmin: Bool { isGroup && !isTeam && (["owner", "admin"].contains(model.role("me")) || model.serverID == "c1") }

    // MARK: - Top bar (system back stays; the pill and picture are toolbar items)

    var titleText: CheinCopy {
        if model.peer == "sys" { return L06People.name("sys") }
        return isGroup ? (model.serverID == "c1" && model.createdName == nil ? CheinCopy(zh: "外滩夜行", en: "Bund Night Walk") : model.roomName) : (model.requestName.map { CheinCopy(zh: $0, en: $0) } ?? U3ChannelChatNames.display(model.peer))
    }

    var subtitle: CheinCopy? {
        if phase == "offline" { return CheinCopy(zh: "等待网络…", en: "Waiting for network…") }
        if isGroup { return CheinCopy(zh: "\(model.members.count) 人", en: "\(model.members.count) people") }
        if phase == "blocked" { return CheinCopy(zh: "已拉黑", en: "Blocked") }
        return nil
    }

    var titlePill: some View {
        Button(action: openInfo) {
            VStack(spacing: 0) {
                Text(session.text(titleText))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                if let subtitle {
                    HStack(spacing: 3) {
                        if isGroup, model.muted || phase == "muted" {
                            Image(systemName: "bell.slash").accessibilityLabel(session.text(CheinCopy(zh: "已静音", en: "Muted")))
                        }
                        Text(session.text(subtitle))
                    }
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.opacity)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
            .frame(minHeight: CheinHit.minimum)
            .background(.ultraThinMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(model.peer == "sys")
        .accessibilityHint(session.text(isGroup ? CheinCopy(zh: "查看群信息", en: "Group info") : CheinCopy(zh: "查看主页", en: "Profile")))
    }

    @ViewBuilder
    var picture: some View {
        if model.peer != "sys" {
            Button(action: openInfo) {
                if isGroup {
                    CheinPicture("club_apply_hero.jpg")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .clipShape(Circle())
                } else {
                    U3ChannelChatFace(id: model.peer, size: CheinHit.minimum)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(session.text(isGroup ? CheinCopy(zh: "群信息", en: "Group info") : CheinCopy(zh: "主页", en: "Profile")))
        }
    }

    func openInfo() {
        if isGroup {
            session.go("channel-info", state: isTeam ? "team" : "normal", context: ["channel": model.serverID])
        } else if model.peer != "sys" {
            session.go("friend-profile", context: ["person": model.peer])
        }
    }

    // MARK: - Team

    /// 进入本场: the way from a team's chat into its game. The game opens where the player left it.
    @ViewBuilder
    var teamRow: some View {
        if isTeam, !embedded, U3ChannelChatCapability.teamRun, !["loading", "error", "not-member", "signed-out", "ended"].contains(phase) {
            Button { session.go("orient-world") } label: {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "flag").accessibilityHidden(true)
                    Text(session.text(CheinCopy(zh: "进入本场", en: "Go to the game")))
                        .font(.chein(.subhead, weight: .semibold))
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("channel-chat.team-run")
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
    }

    // MARK: - Pinned message

    @ViewBuilder
    var pinnedBar: some View {
        if isGroup, let pinnedTitle, !["loading", "error", "not-member", "empty", "signed-out"].contains(phase) {
            U3ChannelChatPinnedBar(
                title: session.text(pinnedTitle),
                by: session.text(CheinCopy(zh: (pinnedBy?.zh ?? "") + "置顶", en: "Pinned by " + (pinnedBy?.en ?? ""))),
                action: pinnedAction.map { session.text($0.0) },
                onOpen: { if let pinnedID { jumpID = pinnedID } },
                onAction: { pinnedAction?.1() }
            )
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
    }

    var pinnedAction: (CheinCopy, () -> Void)? {
        let bubble = model.messages.first { $0.id == pinnedID }
        if bubble?.kind == .location { return (CheinCopy(zh: "位置", en: "Map"), { session.go("roam-map") }) }
        if let route = model.messages.first(where: { $0.kind == .route }) {
            return (CheinCopy(zh: "路线", en: "Route"), { session.go("topic-detail", context: ["topic": route.topicID ?? "t1"], zoom: true) })
        }
        return nil
    }

    // MARK: - Content and states

    @ViewBuilder
    var content: some View {
        switch phase {
        case "signed-out":
            ContentUnavailableView {
                Label(session.text(CheinCopy(zh: "登录后查看", en: "Sign in to view")), systemImage: "person")
            } description: {
                Text(session.text(isGroup ? CheinCopy(zh: "登录后查看俱乐部群聊和消息", en: "Sign in to see club chats and messages") : CheinCopy(zh: "登录后查看消息", en: "Sign in to see messages")))
            } actions: {
                Button(session.text(CheinCopy(zh: "登录", en: "Sign in"))) { session.go("login") }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case "loading":
            if isGroup { U3ChannelChatSkeleton() } else { U3ChannelChatDirectSkeleton() }
        case "error":
            ContentUnavailableView {
                Label(session.text(CheinCopy(zh: "消息加载失败", en: "Messages didn't load")), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(session.text(CheinCopy(zh: "重试", en: "Try again"))) {
                    loaded = false
                    model.phase = "normal"
                    bootstrapAgain()
                }
                .buttonStyle(CheinButtonStyle(.primary))
            }
        case "missing" where !isGroup:
            ContentUnavailableView(session.text(CheinCopy(zh: "找不到这个会话", en: "Can't find this chat")), systemImage: "questionmark.bubble", description: Text(session.text(CheinCopy(zh: "链接可能已经失效", en: "The link may have expired"))))
        case "ended" where !isGroup && items.isEmpty:
            ContentUnavailableView(session.text(CheinCopy(zh: "这个组局已结束", en: "This meetup has ended")), systemImage: "flag")
        case "no-permission" where !isGroup:
            ContentUnavailableView(session.text(CheinCopy(zh: "这个会话无法打开", en: "This chat can't be opened")), systemImage: "lock", description: Text(session.text(CheinCopy(zh: "对方已注销或会话已失效", en: "The account was closed or the chat expired"))))
        case "not-member" where isGroup:
            ContentUnavailableView {
                Label(session.text(CheinCopy(zh: "加入俱乐部后可查看群聊", en: "Join the club to see this chat")), systemImage: "lock")
            } actions: {
                Button(session.text(CheinCopy(zh: "去加入俱乐部", en: "Join the club"))) { session.go("club-detail", context: ["id": model.club ?? "c1"]) }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        default:
            if items.isEmpty {
                ContentUnavailableView {
                    Label(session.text(CheinCopy(zh: "还没有消息", en: "No messages yet")), systemImage: "bubble.left.and.bubble.right")
                } description: {
                    Text(session.text(isGroup ? CheinCopy(zh: "发第一条消息吧", en: "Send the first message") : CheinCopy(zh: "打个招呼吧", en: "Say hello")))
                } actions: {
                    Button(session.text(CheinCopy(zh: "打个招呼", en: "Say hi"))) {
                        model.send(text: isGroup ? CheinCopy(zh: "大家好", en: "Hi everyone") : CheinCopy(zh: "你好", en: "Hi"), session: session)
                    }
                    .buttonStyle(CheinButtonStyle(.primary))
                }
            } else {
                messageList
            }
        }
    }

    func bootstrapAgain() {
        model.bootstrap(session: session, catalogState: "normal", params: route.params)
        loaded = true
    }

    var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: isGroup ? 3 : 12) {
                    olderControl
                    if model.peer == "sys" {
                        Button { session.go("report-list") } label: {
                            HStack {
                                Text(session.text(CheinCopy(zh: "我的举报", en: "My reports")))
                                Spacer()
                                Text(verbatim: "1").font(.chein(.caption, weight: .semibold)).monospacedDigit()
                            }
                            .font(.chein(.body))
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum + 6)
                            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(session.text(CheinCopy(zh: "我的举报，1 条新进度", en: "My reports, 1 update")))
                        .padding(.bottom, 8)
                    }
                    let list = items
                    let clocks = isGroup ? [:] : U3ChannelChatItem.clocks(list, stamps: stamps)
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, item in
                        Group {
                            if isGroup { row(item, index: index, in: list) } else { directRow(item, clock: clocks[item.id] ?? "") }
                        }
                        .id(item.id)
                        .transition(reduceMotion ? .opacity : .offset(y: 12).combined(with: .opacity))
                    }
                    Color.clear.frame(height: 1).id(Self.bottomID)
                }
                .padding(.horizontal, isGroup ? 12 : CheinSpace.side)
                .padding(.top, 8)
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 0.8), value: items.count)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.messages.count) { _, _ in
                if model.keepTop == nil { withAnimation { proxy.scrollTo(Self.bottomID, anchor: .bottom) } }
            }
            .onChange(of: polls.count) { _, _ in withAnimation { proxy.scrollTo(Self.bottomID, anchor: .bottom) } }
            .onChange(of: jumpID) { _, id in
                guard let id else { return }
                withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(id, anchor: .center) }
                jumpID = nil
                // Flash once: 0.6 s; with Reduce Motion a 1 s outline instead.
                Task { @MainActor in
                    if !reduceMotion { try? await Task.sleep(for: .milliseconds(300)) }
                    model.flashID = id
                    try? await Task.sleep(for: .milliseconds(reduceMotion ? 1000 : 600))
                    if model.flashID == id { model.flashID = nil }
                }
            }
        }
    }

    @ViewBuilder
    var olderControl: some View {
        if model.loadFailed {
            Button(action: loadOlder) {
                Text(session.text(CheinCopy(zh: "更早消息没有加载 · 重试", en: "Earlier messages didn't load · Try again")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
        } else if !model.noMore {
            Button(action: loadOlder) {
                HStack(spacing: 6) {
                    if model.loadingEarlier { ProgressView().controlSize(.small) }
                    Text(session.text(CheinCopy(zh: "加载更早消息", en: "Load earlier messages")))
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .disabled(model.loadingEarlier)
        }
    }

    /// Older history: the first visible message stays where it was (`keepTop`).
    func loadOlder() {
        guard !model.loadingEarlier else { return }
        let failOnce = phase == "load-more" && !model.loadFailed
        model.loadFailed = false
        model.loadingEarlier = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            model.loadingEarlier = false
            if failOnce {
                model.loadFailed = true
                model.phase = "normal"
                return
            }
            let author = isGroup ? (model.members.first { $0 != "me" } ?? "host") : model.peer
            model.keepTop = model.messages.first?.id
            model.messages.insert(contentsOf: L06ChatBox.earlier(author: author), at: 0)
            model.noMore = true
            jumpID = model.keepTop
            model.keepTop = nil
        }
    }

    // MARK: - Rows

    @ViewBuilder
    func row(_ item: U3ChannelChatItem, index: Int, in list: [U3ChannelChatItem]) -> some View {
        let previous = index > 0 ? list[index - 1] : nil
        let next = index + 1 < list.count ? list[index + 1] : nil
        let first = previous == nil || previous?.author != item.author || previous?.isLine == true || item.startsDay
        let last = next == nil || next?.author != item.author || next?.isLine == true || next?.startsDay == true
        let mine = item.author == "me"
        VStack(spacing: 0) {
            if case .bubble(let bubble) = item, let time = bubble.time {
                Text(session.text(time))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
            }
            U3ChannelChatRow(
                item: item,
                mine: mine,
                group: isGroup,
                name: isGroup && !mine && first && item.author != "sys" ? session.text(U3ChannelChatNames.display(item.author)) : nil,
                face: isGroup && !mine && item.author != "sys" ? (last ? .picture : .space) : .none,
                tail: last,
                edited: edited.contains(item.id),
                flashing: model.flashID == item.id,
                queued: { if case .queued = item { return true }; return false }(),
                quote: quote(for: item),
                actions: rowActions(item),
                photo: photos[item.id]
            )
        }
    }

    /// One-person chat row: picture + name · time above theirs, time above mine; a day line only for another day.
    @ViewBuilder
    func directRow(_ item: U3ChannelChatItem, clock: String) -> some View {
        let mine = item.author == "me"
        VStack(spacing: 12) {
            if let day = item.dayLine {
                Text(session.text(day))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.top, 4)
            }
            U3ChannelChatDirectRow(
                item: item,
                mine: mine,
                meta: mine ? clock : session.text(U3ChannelChatNames.display(item.author)) + (clock.isEmpty ? "" : " · " + clock),
                edited: edited.contains(item.id),
                flashing: model.flashID == item.id,
                queued: { if case .queued = item { return true }; return false }(),
                quote: quote(for: item),
                actions: rowActions(item),
                photo: photos[item.id]
            )
        }
    }

    func quote(for item: U3ChannelChatItem) -> (String, String, String)? {
        guard case .bubble(let bubble) = item, let reply = bubble.replyTo, let source = model.messages.first(where: { $0.id == reply }) else { return nil }
        return (reply, session.text(U3ChannelChatNames.display(source.author)), session.text(source.text))
    }

    func rowActions(_ item: U3ChannelChatItem) -> U3ChannelChatRowActions {
        U3ChannelChatRowActions(
            canPin: isGroup && isAdmin && U3ChannelChatCapability.pin,
            pinned: pinnedID == item.id,
            canEdit: U3ChannelChatCapability.edit,
            canRecall: U3ChannelChatCapability.recall,
            reply: { if case .bubble(let bubble) = item { editingID = nil; model.replyID = bubble.id; fieldFocused = true } },
            copy: {
                if case .bubble(let bubble) = item {
                    L06Paste.copy(session.text(bubble.text) + (bubble.kind == .location ? " " + session.text(bubble.detail ?? CheinCopy(zh: "", en: "")) : ""))
                    session.toast("已复制", "Copied", haptic: .light)
                }
            },
            pin: { togglePin(item) },
            edit: {
                if case .bubble(let bubble) = item {
                    model.replyID = nil
                    editingID = bubble.id
                    model.draft = session.text(bubble.text)
                    fieldFocused = true
                }
            },
            recall: {
                if let index = model.messages.firstIndex(where: { $0.id == item.id }) {
                    withAnimation(.smooth) { model.messages[index].kind = .recalled }
                }
            },
            report: { session.report(CheinCopy(zh: "消息", en: "message")) },
            openFailed: { failedID = item.id },
            vote: { index in vote(pollID: item.id, index: index) },
            openProfile: { session.go("friend-profile", context: ["person": item.author]) },
            open: { open(item) },
            jump: { id in jumpID = id },
            reEdit: {
                if case .bubble(let bubble) = item { model.draft = session.text(bubble.text); fieldFocused = true }
            },
            closePoll: { closingPollID = item.id },
            openPhoto: { openPhoto(item.id) },
            navigate: { navigate(item) }
        )
    }

    func togglePin(_ item: U3ChannelChatItem) {
        if pinnedID == item.id {
            pinnedID = nil
            pinnedTitle = nil
            session.toast("已取消置顶", "Unpinned", haptic: .light)
            return
        }
        pinnedID = item.id
        if case .bubble(let bubble) = item { pinnedTitle = bubble.text }
        if case .poll(let poll) = item { pinnedTitle = poll.question }
        pinnedBy = L06People.name("me")
        session.toast("已置顶", "Pinned", haptic: .light)
    }

    func vote(pollID: String, index: Int) {
        guard let at = polls.firstIndex(where: { $0.id == pollID }) else { return }
        let first = polls[at].mine == nil
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.7)) { polls[at].vote(index) }
        if first { voteTick += 1 } else { session.bump(.selection) }
    }

    func open(_ item: U3ChannelChatItem) {
        if case .card(let card) = item, let page = card.page {
            session.go(page, context: card.context)
            return
        }
        guard case .bubble(let bubble) = item else { return }
        switch bubble.kind {
        case .location: session.go("roam-map")
        case .route: session.go("topic-detail", context: ["topic": bubble.topicID ?? "t1"], zoom: true)
        case .card: session.go(bubble.topicID ?? "notifications")
        default: break
        }
    }

    // MARK: - Composer / read-only line

    var readOnlyLine: CheinCopy? {
        if model.peer == "sys" { return CheinCopy(zh: "城瘾小助手不接收回复", en: "Chein Assistant doesn't take replies") }
        if phase == "ended" {
            if isGroup { return CheinCopy(zh: "队伍已结束，聊天只读", en: "The team has finished. Chat is read-only") }
            // With no history the page itself says 这个组局已结束; the line would repeat it.
            return items.isEmpty ? nil : CheinCopy(zh: "这个组局已结束", en: "This meetup has ended")
        }
        if !isGroup, U3ChannelChatCapability.requests, phase == "pending" || model.gateSent == true {
            return CheinCopy(zh: "对方接受后才能继续聊", en: "You can keep chatting once they accept")
        }
        if isGroup, model.roomReadonly { return CheinCopy(zh: "只有管理员能发言", en: "Only admins can post") }
        return nil
    }

    @ViewBuilder
    var bottomBar: some View {
        if let line = readOnlyLine {
            U3ChannelChatLine(text: session.text(line))
        } else if phase == "banned" {
            U3ChannelChatLine(text: session.text(CheinCopy(zh: "你已被禁言到今天 23:59", en: "You can't post until 23:59 today")), action: session.text(CheinCopy(zh: "申诉", en: "Appeal"))) { session.go("appeal") }
        } else if phase == "blocked" {
            U3ChannelChatLine(text: session.text(isGroup ? CheinCopy(zh: "你已拉黑对方", en: "You blocked this person") : CheinCopy(zh: "不可回复", en: "You can't reply")), action: session.text(CheinCopy(zh: "解除拉黑", en: "Unblock"))) {
                session.ask(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), confirm: CheinCopy(zh: "解除拉黑", en: "Unblock")) { model.phase = "normal" }
            }
        } else if !isGroup, !["loading", "error", "missing", "no-permission", "signed-out", "ended"].contains(phase) {
            U3ChannelChatDirectComposer(
                draft: $model.draft,
                focused: $fieldFocused,
                barTitle: barTitle,
                onPlus: { sheet = .send },
                onSend: send,
                onCancelBar: {
                    if editingID != nil { model.draft = "" }
                    editingID = nil
                    model.replyID = nil
                }
            )
        } else if !["loading", "error", "missing", "no-permission", "not-member", "signed-out"].contains(phase) {
            U3ChannelChatComposer(
                draft: $model.draft,
                focused: $fieldFocused,
                barTitle: barTitle,
                isGroup: isGroup,
                slowLeft: slowLeft,
                onPlus: { sheet = .send },
                onSend: send,
                onCancelBar: {
                    if editingID != nil { model.draft = "" }
                    editingID = nil
                    model.replyID = nil
                },
                onMention: { if isGroup { sheet = .mention } }
            )
        }
    }

    var barTitle: (String, String)? {
        if let editingID, let bubble = model.messages.first(where: { $0.id == editingID }) {
            return (session.text(CheinCopy(zh: "编辑", en: "Edit")), session.text(bubble.text))
        }
        if let reply = model.replyID, let bubble = model.messages.first(where: { $0.id == reply }) {
            return (session.text(CheinCopy(zh: "回复 ", en: "Reply to ")) + session.text(U3ChannelChatNames.display(bubble.author)), session.text(bubble.text))
        }
        return nil
    }

    func send() {
        let value = model.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { fieldFocused = true; return }
        if slowLeft > 0 {
            session.toast(CheinCopy(zh: "还要等 \(slowLeft) 秒", en: "Wait \(slowLeft) s"), haptic: .warning)
            return
        }
        if let editingID, let index = model.messages.firstIndex(where: { $0.id == editingID }) {
            model.messages[index].text = CheinCopy(zh: value, en: value)
            edited.insert(editingID)
            self.editingID = nil
            model.draft = ""
            session.bump(.light)
            return
        }
        if phase == "offline" {
            // Kept on the device and sent when the network is back.
            serial += 1
            queued.append(("u3-queued-\(serial)", CheinCopy(zh: value, en: value)))
            model.draft = ""
            session.bump(.light)
            return
        }
        model.sendDraft(session)
        if route.state == "slow", U3ChannelChatCapability.slowMode { slowLeft = 30 }
    }

    func flushQueue() {
        let pending = queued
        queued = []
        for (_, text) in pending { model.send(text: text, session: session) }
    }

    // MARK: - Sheets

    func choose(_ choice: U3ChannelChatSheetBody.Choice) {
        switch choice {
        case .open(let next):
            nextSheet = next
            sheet = nil
        case .photo(let path):
            sheet = nil
            model.append(kind: .image, text: CheinCopy(zh: "图片", en: "Photo"), session: session, src: path)
            if let id = model.messages.last?.id { reviewPhoto(id) }
        case .place(let place):
            sheet = nil
            model.append(kind: .location, text: place.title, detail: place.detail, session: session)
        case .route(let topic):
            sheet = nil
            model.append(kind: .route, text: topic.title, detail: topic.detail, topicID: topic.id, session: session)
        case .poll(let question, let options, let deadline):
            sheet = nil
            serial += 1
            let id = "u3-poll-me-\(serial)"
            polls.append(U3ChannelChatPoll(id: id, author: "me", question: question, options: options.enumerated().map { .init(id: $0.offset, title: $0.element, votes: 0) }, mine: nil, after: model.messages.last?.id, deadline: deadline))
            stamps[id] = Self.clockNow()
            session.bump(.light)
        case .jump(let id):
            sheet = nil
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                jumpID = id
            }
        case .mention(let name):
            sheet = nil
            if model.draft.hasSuffix("@") { model.draft.removeLast() }
            model.draft += "@" + name + " "
            fieldFocused = true
        }
    }

    func openNextSheet() {
        guard let nextSheet else { return }
        self.nextSheet = nil
        sheet = nextSheet
    }

    // MARK: - One-person chat: name line, 更多, pictures, places, polls

    var nameLine: some View {
        U3ChannelChatNameLine(
            name: session.text(titleText),
            official: model.official,
            subtitle: subtitle.map { session.text($0) },
            onOpen: model.peer == "sys" ? nil : openInfo
        )
    }

    /// 更多: 免打扰, 查找聊天记录 (switch), 举报, 拉黑 — a system menu.
    var moreMenu: some View {
        Menu {
            Button {
                model.muted.toggle()
                session.toast(model.muted ? CheinCopy(zh: "已开启免打扰", en: "Muted") : CheinCopy(zh: "已关闭免打扰", en: "Unmuted"), haptic: .light)
            } label: {
                Label(session.text(model.muted ? CheinCopy(zh: "恢复提醒", en: "Unmute") : CheinCopy(zh: "免打扰", en: "Mute")), systemImage: model.muted ? "bell" : "bell.slash")
            }
            if U3ChannelChatCapability.search, !searchRows.isEmpty {
                Button { sheet = .search } label: {
                    Label(session.text(CheinCopy(zh: "查找聊天记录", en: "Search chat")), systemImage: "magnifyingglass")
                }
            }
            if model.peer != "sys" {
                Button { session.report(CheinCopy(zh: "用户", en: "user")) } label: {
                    Label(session.text(CheinCopy(zh: "举报", en: "Report")), systemImage: "flag")
                }
                if phase == "blocked" {
                    Button { model.phase = "normal" } label: {
                        Label(session.text(CheinCopy(zh: "解除拉黑", en: "Unblock")), systemImage: "hand.raised.slash")
                    }
                } else {
                    Button(role: .destructive) { blockAsk = true } label: {
                        Label(session.text(CheinCopy(zh: "拉黑", en: "Block")), systemImage: "hand.raised")
                    }
                }
            }
        } label: {
            Text(session.text(CheinCopy(zh: "更多", en: "More")))
                .font(.chein(.footnote, weight: .bold))
        }
        .accessibilityLabel(session.text(CheinCopy(zh: "更多", en: "More")))
    }

    /// Text messages for 查找聊天记录.
    var searchRows: [U3ChannelChatSearchRow] {
        model.messages.filter { $0.kind == .text }.map { bubble in
            U3ChannelChatSearchRow(id: bubble.id, who: session.text(bubble.author == "me" ? CheinCopy(zh: "我", en: "Me") : U3ChannelChatNames.display(bubble.author)), text: session.text(bubble.text))
        }
    }

    static func clockNow() -> String { Date.now.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)) }

    /// Local messages keep the time they were written (shown above every message in the one-person chat).
    func stampNew() {
        for bubble in model.messages where bubble.id.hasPrefix("local-") || bubble.id.hasPrefix("reply-") {
            if stamps[bubble.id] == nil { stamps[bubble.id] = Self.clockNow() }
        }
    }

    /// A picture I send: ring while it uploads, then 审核中 until the check passes.
    func reviewPhoto(_ id: String) {
        photos[id] = .sending
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard let bubble = model.messages.first(where: { $0.id == id }), !bubble.failed else { photos[id] = nil; return }
            withAnimation(reduceMotion ? nil : .smooth) { photos[id] = .review }
            try? await Task.sleep(for: .milliseconds(2600))
            withAnimation(reduceMotion ? nil : .smooth) { photos[id] = nil }
        }
    }

    /// A tap on a picture opens `chat-photos` (another lane) once it exists; until then the lane's own viewer.
    func openPhoto(_ id: String) {
        if CheinRoute.canOpen("chat-photos") || L06Messages.pages.contains(where: { $0.id == "chat-photos" }) {
            session.go("chat-photos", context: ["id": isGroup ? model.serverID : model.peer, "msg": id])
            return
        }
        let images = model.messages.filter { $0.kind == .image && photos[$0.id] == nil }
        viewerStart = images.firstIndex { $0.id == id } ?? 0
    }

    @ViewBuilder
    var viewerOverlay: some View {
        if let start = viewerStart {
            let images = model.messages.filter { $0.kind == .image && photos[$0.id] == nil }
            L06ChatViewer(
                paths: images.map { L06ChatPhoto.path(for: $0) },
                start: min(start, max(0, images.count - 1)),
                onClose: { viewerStart = nil },
                onSave: { session.toast("已保存到相册", "Saved to Photos") },
                onForward: { session.openShare() },
                onMore: { session.report(CheinCopy(zh: "图片", en: "photo")) }
            )
        }
    }

    /// 导航过去: hands the place to Maps.
    func navigate(_ item: U3ChannelChatItem) {
        guard case .bubble(let bubble) = item, bubble.kind == .location else { return }
        let query = session.text(bubble.text) + " " + session.text(bubble.detail ?? CheinCopy(zh: "", en: ""))
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "q", value: query)]
        if let url = parts?.url { openURL(url) }
    }

    func closePoll(_ id: String) {
        guard let at = polls.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(reduceMotion ? nil : .smooth) { polls[at].closed = true }
        serial += 1
        model.messages.append(L06Bubble(id: "u3-poll-closed-\(serial)", author: "me", kind: .system, text: CheinCopy(zh: "你结束了投票", en: "You ended the poll")))
        session.bump(.success)
    }
}

/// The inline title of a pushed chat; an embedded chat leaves the host's bar alone.
private struct U3ChannelChatInlineTitle: ViewModifier {
    let on: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if on { content.navigationBarTitleDisplayMode(.inline) } else { content }
    }
}

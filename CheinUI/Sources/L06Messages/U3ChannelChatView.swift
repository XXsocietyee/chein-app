import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

/// u3 · 12-22 群聊 (channel-chat, `kind: .room`) and one-person chat (im-chat, `kind: .direct`) from
/// handoff/u3/channel-chat.html. It reuses the lane's chat model `L06ChatBox` (messages, draft, reply, send, resend,
/// scripted samples) and does not keep a second one. The old `L06ChatView` stays in place; the catalog switch is
/// requested in the PR body.
@MainActor
struct U3ChannelChatView: View {
    static let bottomID = "u3-chat-bottom"

    @EnvironmentObject var session: L06Session
    @Environment(\.cheinLang) var lang
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    let kind: L06ChatView.Kind
    let route: L06Route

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
    @FocusState var fieldFocused: Bool

    init(kind: L06ChatView.Kind, route: L06Route) {
        self.kind = kind
        self.route = route
        _model = StateObject(wrappedValue: L06ChatBox(kind: kind, state: route.state))
    }

    var isGroup: Bool { kind == .room }
    var phase: String { model.phase }
    var items: [U3ChannelChatItem] { U3ChannelChatItem.merge(model.messages, polls: polls, queued: queued) }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinColor.ground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { titlePill }
                ToolbarItem(placement: .topBarTrailing) { picture }
            }
            .safeAreaInset(edge: .top, spacing: 0) { pinnedBar }
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
            .sheet(item: $sheet, onDismiss: openNextSheet) { which in
                U3ChannelChatSheetBody(which: which, isGroup: isGroup, members: model.members, admin: isAdmin, close: { sheet = nil }, choose: choose)
                    .environmentObject(session)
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
        guard isGroup else { return }
        polls = U3ChannelChatPoll.samples(room: model.serverID, voted: route.state == "poll-voted")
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

    var isAdmin: Bool { isGroup && ["owner", "admin"].contains(model.role("me")) || (isGroup && model.serverID == "c1") }

    // MARK: - Top bar (system back stays; the pill and picture are toolbar items)

    var titleText: CheinCopy {
        if model.peer == "sys" { return L06People.name("sys") }
        return isGroup ? (model.serverID == "c1" && model.createdName == nil ? CheinCopy(zh: "外滩夜行", en: "Bund Night Walk") : model.roomName) : (model.requestName.map { CheinCopy(zh: $0, en: $0) } ?? U3ChannelChatNames.display(model.peer))
    }

    var subtitle: CheinCopy? {
        if model.typing {
            let who = isGroup ? U3ChannelChatNames.display(model.typingAuthor) : CheinCopy(zh: "", en: "")
            return CheinCopy(zh: who.zh + "正在输入…", en: (who.en.isEmpty ? "" : who.en + " is ") + "typing…")
        }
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
            session.go("channel-info", context: ["channel": model.serverID])
        } else if model.peer != "sys" {
            session.go("friend-profile", context: ["person": model.peer])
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
            U3ChannelChatSkeleton()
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
            ContentUnavailableView(session.text(CheinCopy(zh: "找不到这个会话", en: "Can't find this chat")), systemImage: "questionmark.bubble")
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
                LazyVStack(spacing: 3) {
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
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, item in
                        row(item, index: index, in: list)
                            .id(item.id)
                            .transition(reduceMotion ? .opacity : .offset(y: 12).combined(with: .opacity))
                    }
                    Color.clear.frame(height: 1).id(Self.bottomID)
                }
                .padding(.horizontal, 12)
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
                model.flashID = id
                jumpID = nil
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1))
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
                actions: rowActions(item)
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
            }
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
        if phase == "ended" { return CheinCopy(zh: "队伍已结束，聊天只读", en: "The team has finished. Chat is read-only") }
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
            U3ChannelChatLine(text: session.text(CheinCopy(zh: "你已拉黑对方", en: "You blocked this person")), action: session.text(CheinCopy(zh: "解除拉黑", en: "Unblock"))) {
                session.ask(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), confirm: CheinCopy(zh: "解除拉黑", en: "Unblock")) { model.phase = "normal" }
            }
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
        case .place(let place):
            sheet = nil
            model.append(kind: .location, text: place.title, detail: place.detail, session: session)
        case .route(let topic):
            sheet = nil
            model.append(kind: .route, text: topic.title, detail: topic.detail, topicID: topic.id, session: session)
        case .poll(let question, let options):
            sheet = nil
            serial += 1
            polls.append(U3ChannelChatPoll(id: "u3-poll-me-\(serial)", author: "me", question: question, options: options.enumerated().map { .init(id: $0.offset, title: $0.element, votes: 0) }, mine: nil, after: model.messages.last?.id))
            session.bump(.light)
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
}

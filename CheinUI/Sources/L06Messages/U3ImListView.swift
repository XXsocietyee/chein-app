import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// u3 · 消息 with 通知 beside it (handoff/u3/im-list.md, 12-22; prototype proto/pages/zzzzzz-u3/im-list.js).
/// People first, then the list: two large titles side by side (消息 · 通知) with their unread counts; tap a title or
/// swipe sideways (a paging TabView follows the finger). 消息: up to three pinned chats as 82 pt circles, the 私信请求 row,
/// then one flat list by time with system swipe actions and context menus. 通知: 今天 / 这周 / 更早.
/// Search sits in the bottom toolbar (`.searchable`), the 写消息 button beside it.
struct U3ImListView: View {
    let state: String
    let params: [String: String]

    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tab: U3ImListTab
    @State private var phase: String
    @State private var noticePhase: String
    @State private var convs: [U3ImListConv] = []
    @State private var notes: [U3ImListNote] = []
    @State private var requests: U3ImListRequests?
    @State private var query = ""
    @State private var joined: Set<String> = []
    @State private var followed: Set<String> = []
    @State private var pinAsk: String?
    @State private var inviteOpen = false
    @State private var swipeTick = 0
    @AppStorage(U3ImListPins.key) private var pinStore = ""

    /// States of the old im-list (outbox dropped with 收件箱 / 发件箱) plus the new ones; `notifications` maps onto 通知.
    static let states = ["normal", "loading", "empty", "error", "signed-out", "refresh-error", "offline", "merchant", "invite-error",
                         "alert-on", "alert-off", "alert-unsupported", "no-requests", "incoming", "pins-full",
                         "notices-loading", "notices-empty", "notices-error"]
    private static let merchantStates: Set<String> = ["merchant", "invite-error", "alert-on", "alert-off", "alert-unsupported"]

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        let notices = params["tab"] == "notifications" || state.hasPrefix("notices-") || Self.merchantStates.contains(state)
        _tab = State(initialValue: notices ? .notices : .messages)
        let live = state == "normal" && L06Live.data != nil
        _phase = State(initialValue: live ? "loading" : (state.hasPrefix("notices-") || Self.merchantStates.contains(state) ? "normal" : state))
        switch state {
        case "notices-loading": _noticePhase = State(initialValue: "loading")
        case "notices-empty": _noticePhase = State(initialValue: "empty")
        case "notices-error": _noticePhase = State(initialValue: "error")
        case "offline", "signed-out": _noticePhase = State(initialValue: state)
        default: _noticePhase = State(initialValue: "normal")
        }
    }

    // MARK: data gates

    private var samples: Bool { CheinData.samplesAllowed }
    private var liveActions: U3ImListActions? { L06Live.data as? U3ImListActions }
    private var noticeSource: U3ImListNotices? { L06Live.data as? U3ImListNotices }
    /// 通知 shows when samples are allowed or a provider serves notifications; otherwise the release build hides it.
    private var showsNotices: Bool { samples || noticeSource != nil }
    /// Read / mute / delete: always in samples, in live only once the provider adopts `U3ImListActions`.
    private var canAct: Bool { samples || liveActions != nil }

    private var pins: [String] {
        let ids = U3ImListPins.decode(pinStore)
        return ids.isEmpty && samples && pinStore.isEmpty ? U3ImListSeed.pins : ids
    }
    private var pinned: [U3ImListConv] { pins.compactMap { id in convs.first { $0.id == id } } }
    private var listed: [U3ImListConv] {
        convs.filter { c in !pins.contains(c.id) && c.matches(query) }.sorted { $0.at > $1.at }
    }
    private var messageCount: Int {
        guard !["loading", "error", "empty", "signed-out"].contains(phase) else { return 0 }
        return convs.filter { !$0.muted }.reduce(0) { $0 + $1.unread }
    }
    private var noticeCount: Int {
        guard noticePhase == "normal" || noticePhase == "offline" else { return 0 }
        return notes.filter(\.unread).count
    }

    // MARK: body

    var body: some View {
        VStack(spacing: 0) {
            U3ImListTitles(tab: $tab, messages: messageCount, notices: noticeCount, showsNotices: showsNotices && phase != "signed-out")
            if phase == "signed-out" {
                L06StateBox(icon: "lock", title: CheinCopy(zh: "登录后查看消息", en: "Sign in to see messages"),
                            actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { session.go("login") }
                    .frame(maxHeight: .infinity)
            } else if showsNotices {
                TabView(selection: $tab) {
                    messagesPane.tag(U3ImListTab.messages)
                    noticesPane.tag(U3ImListTab.notices)
                }
                .u3ImListPagedTabs()
            } else {
                messagesPane
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
        .navigationTitle((tab == .messages ? CheinCopy(zh: "消息", en: "Messages") : CheinCopy(zh: "通知", en: "Notifications")).text(lang))
        .l06TitleMode(large: false)
        .toolbar {
            // The two large titles live in the content (drawn as a pair); the bar keeps only back and ⋯.
            ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
            ToolbarItem(placement: .l06Trail) { moreMenu }
        }
        .u3ImListSearchAndCompose(enabled: U3ImListCapability.search && phase != "signed-out", query: $query,
                            prompt: CheinCopy(zh: "搜索", en: "Search").text(lang),
                            composeLabel: CheinCopy(zh: "写消息", en: "New message").text(lang)) { session.go("im-new") }
        .cheinHaptic(.selection, trigger: tab)
        .cheinHaptic(.light, trigger: swipeTick)
        .confirmationDialog(CheinCopy(zh: "最多置顶 3 个，替换哪一个？", en: "Up to 3 pins. Replace which one?").text(lang),
                            isPresented: Binding(get: { pinAsk != nil }, set: { if !$0 { pinAsk = nil } }), titleVisibility: .visible) {
            ForEach(pinned) { old in
                Button(old.name.text(lang)) { replacePin(old.id, with: pinAsk) }
            }
        }
        .sheet(isPresented: $inviteOpen) { U3ImListInviteSheet(open: $inviteOpen).environmentObject(session) }
        .task { await load() }
    }

    // MARK: 消息

    @ViewBuilder
    private var messagesPane: some View {
        switch phase {
        case "loading":
            L06ListSkeleton(rows: 6, lead: 50).frame(maxHeight: .infinity, alignment: .top)
        case "error":
            L06StateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")) { Task { await reload() } }
                .frame(maxHeight: .infinity)
        case "empty":
            L06StateBox(icon: "bubble.left", title: CheinCopy(zh: "还没有消息", en: "No messages yet"),
                        actionTitle: CheinCopy(zh: "去发现找人", en: "Find people")) { session.go("clubs") }
                .frame(maxHeight: .infinity)
        case "unavailable":
            L06StateBox(icon: "bubble.left", title: CheinCopy(zh: "消息暂不可用", en: "Messages unavailable"))
                .frame(maxHeight: .infinity)
        default:
            List {
                if phase == "offline" {
                    L06OfflineBanner(text: CheinCopy(zh: "没有网络", en: "Offline")).u3ImListRow()
                } else if phase == "refresh-error" {
                    L06Banner(text: CheinCopy(zh: "没刷新成功", en: "Couldn’t refresh"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                        Task { await reload() }
                    }
                    .u3ImListRow()
                }
                if query.isEmpty && !pinned.isEmpty {
                    U3ImListPinRow(convs: pinned, open: open, menu: { c in AnyView(contextItems(c)) })
                        .u3ImListRow()
                }
                if query.isEmpty, U3ImListCapability.requests, let requests, phase != "no-requests" {
                    U3ImListRequestRow(requests: requests) { session.go("im-requests") }
                        .u3ImListRow(separator: true)
                }
                ForEach(listed) { c in
                    U3ImListRow(conv: c) { open(c) }
                        .u3ImListRow(separator: true)
                        .swipeActions(edge: .trailing, allowsFullSwipe: canAct) {
                            if canAct {
                                Button(role: .destructive) { askDelete(c) } label: {
                                    Label(CheinCopy(zh: "删除", en: "Delete").text(lang), systemImage: "trash")
                                }
                                .tint(CheinColor.destructive)
                                Button { toggleMute(c) } label: {
                                    Label((c.muted ? CheinCopy(zh: "取消静音", en: "Unmute") : CheinCopy(zh: "静音", en: "Mute")).text(lang),
                                          systemImage: c.muted ? "bell" : "bell.slash")
                                }
                                .tint(CheinColor.strong)
                                Button { markRead(c) } label: {
                                    Label(CheinCopy(zh: "标已读", en: "Read").text(lang), systemImage: "checkmark")
                                }
                                .tint(CheinColor.raised)
                            }
                        }
                        .contextMenu { contextItems(c) }
                }
                if !query.isEmpty && listed.isEmpty {
                    L06StateBox(icon: nil, title: CheinCopy(zh: "没有找到", en: "No results"), compact: true).u3ImListRow()
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await reload() }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push, value: convs.map(\.id))
        }
    }

    @ViewBuilder
    private func contextItems(_ c: U3ImListConv) -> some View {
        let isPinned = pins.contains(c.id)
        Button { togglePin(c.id) } label: {
            Label((isPinned ? CheinCopy(zh: "取消置顶", en: "Unpin") : CheinCopy(zh: "置顶", en: "Pin")).text(lang),
                  systemImage: isPinned ? "pin.slash" : "pin")
        }
        if canAct {
            Button { toggleMute(c) } label: {
                Label((c.muted ? CheinCopy(zh: "取消静音", en: "Unmute") : CheinCopy(zh: "静音", en: "Mute")).text(lang),
                      systemImage: c.muted ? "bell" : "bell.slash")
            }
            Button(role: .destructive) { askDelete(c) } label: {
                Label(CheinCopy(zh: "删除", en: "Delete").text(lang), systemImage: "trash")
            }
        }
    }

    // MARK: 通知

    @ViewBuilder
    private var noticesPane: some View {
        switch noticePhase {
        case "loading":
            L06ListSkeleton(rows: 7, lead: 44).frame(maxHeight: .infinity, alignment: .top)
        case "error":
            L06StateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")) { Task { await loadNotices() } }
                .frame(maxHeight: .infinity)
        case "empty":
            L06StateBox(icon: "bell", title: CheinCopy(zh: "还没有通知", en: "No notifications yet"),
                        actionTitle: CheinCopy(zh: "去逛逛", en: "Explore")) { session.go("home") }
                .frame(maxHeight: .infinity)
        default:
            List {
                if noticePhase == "offline" { L06OfflineBanner(text: CheinCopy(zh: "没有网络", en: "Offline")).u3ImListRow() }
                if state == "invite-error" {
                    L06Banner(text: CheinCopy(zh: "邀请没读到", en: "Couldn’t load invites"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                        session.go("im-list", state: "merchant")
                    }
                    .u3ImListRow()
                }
                if Self.merchantStates.contains(state) { alertRow.u3ImListRow() }
                ForEach(0..<3, id: \.self) { g in
                    let rows = notes.filter { $0.group == g && $0.matches(query) }
                    if !rows.isEmpty {
                        Section {
                            ForEach(rows) { n in
                                U3ImListNoteRow(note: n, joined: joined.contains(n.id), followed: followed.contains(n.id),
                                                open: { openNote(n) }, act: { noteAction(n) })
                                    .u3ImListRow()
                                    .contextMenu {
                                        Button { markNoteRead(n.id) } label: {
                                            Label(CheinCopy(zh: "标为已读", en: "Mark as read").text(lang), systemImage: "checkmark")
                                        }
                                        Button(role: .destructive) { removeNote(n.id) } label: {
                                            Label(CheinCopy(zh: "删除", en: "Delete").text(lang), systemImage: "trash")
                                        }
                                    }
                            }
                        } header: {
                            Text(U3ImListNoteRow.groups[g].text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textSecondary)
                                .textCase(nil)
                        }
                    }
                }
                if !query.isEmpty && !notes.contains(where: { $0.matches(query) }) {
                    L06StateBox(icon: nil, title: CheinCopy(zh: "没有找到", en: "No results"), compact: true).u3ImListRow()
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await loadNotices() }
        }
    }

    /// 邀约提醒 (merchant states): the old WeChat subscription toggle is now the system notification setting.
    @ViewBuilder
    private var alertRow: some View {
        if state == "alert-unsupported" {
            LabeledContent {
                Button(CheinCopy(zh: "去设置", en: "Settings").text(lang)) { session.go("notify-settings") }
                    .buttonStyle(.plain)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(CheinCopy(zh: "邀约提醒", en: "Invite alerts").text(lang)).font(.chein(.body))
                    Text(CheinCopy(zh: "系统通知已关闭", en: "Notifications are off in Settings").text(lang))
                        .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
            }
        } else {
            Toggle(CheinCopy(zh: "邀约提醒", en: "Invite alerts").text(lang), isOn: Binding(
                get: { state == "alert-on" },
                set: { on in
                    session.toast(on ? CheinCopy(zh: "已开启邀约提醒", en: "Invite alerts on") : CheinCopy(zh: "已关闭邀约提醒", en: "Invite alerts off"),
                                  haptic: .selection)
                }
            ))
            .tint(CheinColor.primaryFill)
            .font(.chein(.body))
        }
    }

    // MARK: toolbar ⋯

    private var moreMenu: some View {
        Menu {
            if samples || liveActions != nil {
                Button(CheinCopy(zh: "全部标为已读", en: "Mark all as read").text(lang)) { readAll() }
            }
            Button(CheinCopy(zh: "消息通知设置", en: "Notification settings").text(lang)) { session.go("notify-settings") }
            Button(CheinCopy(zh: "私信与帖文隐私", en: "Message privacy").text(lang)) { session.go("social-privacy") }
            Button(CheinCopy(zh: "黑名单", en: "Blocked").text(lang)) { session.go("blocked-users") }
            Button(CheinCopy(zh: "我的举报", en: "My reports").text(lang)) { session.go("report-list") }
        } label: {
            Image(systemName: "ellipsis")
                .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
        }
    }

    // MARK: loading

    private func load() async {
        if samples && !(state == "normal" && L06Live.data != nil) {
            convs = U3ImListSeed.conversations()
            notes = U3ImListSeed.notes()
            requests = U3ImListSeed.requests
            if state == "incoming" {
                try? await Task.sleep(for: .milliseconds(1400))
                if let i = convs.firstIndex(where: { $0.id == "you" }) {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.pop) {
                        convs[i].last = CheinCopy(zh: "到老码头了吗", en: "At the Old Wharf yet?")
                        convs[i].unread = 1
                        convs[i].at = L06IMListClock.now()
                    }
                }
            }
            if state == "pins-full" {
                try? await Task.sleep(for: .milliseconds(600))
                togglePin("lin")
            }
            return
        }
        await reload()
        await loadNotices()
    }

    private func reload() async {
        guard let data = L06Live.data else {
            if samples { withAnimation(CheinMotion.push) { phase = convs.isEmpty ? "empty" : "normal" } } else { phase = "unavailable" }
            return
        }
        guard data.isSignedIn else { phase = "signed-out"; return }
        switch await data.conversations() {
        case .loading:
            break
        case .empty:
            withAnimation(CheinMotion.push) { convs = []; phase = "empty" }
        case .loaded(let list):
            let mapped = list.filter { !$0.isRequest }.map(Self.liveConv)
            let asked = list.filter(\.isRequest)
            withAnimation(CheinMotion.push) {
                convs = mapped
                requests = asked.isEmpty ? nil : U3ImListRequests(
                    names: CheinCopy(zh: asked.prefix(2).map(\.title).joined(separator: "、"), en: asked.prefix(2).map(\.title).joined(separator: ", ")),
                    count: asked.count)
                phase = mapped.isEmpty ? "empty" : "normal"
            }
        case .failed:
            withAnimation(CheinMotion.push) { phase = convs.isEmpty ? "error" : "refresh-error" }
        }
    }

    private func loadNotices() async {
        if samples && noticeSource == nil {
            if notes.isEmpty { notes = U3ImListSeed.notes() }
            return
        }
        guard let source = noticeSource else { return }
        noticePhase = "loading"
        switch await source.notices() {
        case .loading: break
        case .empty: notes = []; noticePhase = "empty"
        case .loaded(let list): notes = list; noticePhase = list.isEmpty ? "empty" : "normal"
        case .failed: noticePhase = "error"
        }
    }

    @MainActor private static func liveConv(_ c: L06LiveConversation) -> U3ImListConv {
        let name = c.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback: CheinCopy = switch c.kind {
        case .system: CheinCopy(zh: "城瘾小助手", en: "Chein Helper")
        case .merchant: CheinCopy(zh: "商家", en: "Merchant")
        case .group: CheinCopy(zh: "队伍", en: "Team")
        case .direct, .other: CheinCopy(zh: "城瘾玩家", en: "Chein player")
        }
        let title = name.isEmpty ? fallback : CheinCopy(zh: name, en: name)
        var context = ["conversation": String(c.id)]
        if let peer = c.peerID { context["peer"] = String(peer) }
        let at = c.lastAt ?? .distantPast
        // The conversations endpoint sends no last-message text yet: the second line stays empty, never a sample.
        return U3ImListConv(id: "live-\(c.id)", liveID: c.id, name: title, picture: nil, initials: String(title.zh.prefix(1)),
                            last: CheinCopy(zh: "", en: ""), time: c.lastAt.map { L06IMListClock.label($0) } ?? CheinCopy(zh: "", en: ""),
                            at: at, unread: c.unread, muted: c.muted, route: L06IMListRoute(page: "im-chat", context: context))
    }

    // MARK: actions

    private func open(_ c: U3ImListConv) {
        if let i = convs.firstIndex(where: { $0.id == c.id }), convs[i].unread > 0, canAct { convs[i].unread = 0 }
        session.go(c.route.page, state: c.route.state, context: c.route.context)
    }

    private func markRead(_ c: U3ImListConv) {
        guard let i = convs.firstIndex(where: { $0.id == c.id }) else { return }
        withAnimation(CheinMotion.push) { convs[i].unread = 0 }
        if let id = c.liveID, let api = liveActions { Task { _ = await api.markRead(conversationID: id) } }
    }

    private func toggleMute(_ c: U3ImListConv) {
        guard let i = convs.firstIndex(where: { $0.id == c.id }) else { return }
        let now = !convs[i].muted
        withAnimation(CheinMotion.push) { convs[i].muted = now }
        session.toast(now ? CheinCopy(zh: "已静音", en: "Muted") : CheinCopy(zh: "已取消静音", en: "Unmuted"), haptic: .selection)
        if let id = c.liveID, let api = liveActions { Task { _ = await api.setMuted(conversationID: id, muted: now) } }
    }

    private func askDelete(_ c: U3ImListConv) {
        swipeTick += 1
        session.ask(CheinCopy(zh: "删除这个聊天？", en: "Delete this chat?"),
                    message: CheinCopy(zh: "聊天记录会从这台设备上删除。", en: "The history is removed from this device."),
                    confirm: CheinCopy(zh: "删除", en: "Delete")) {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push) {
                convs.removeAll { $0.id == c.id }
                pinStore = U3ImListPins.encode(pins.filter { $0 != c.id })
            }
            if let id = c.liveID, let api = liveActions { Task { _ = await api.delete(conversationID: id) } }
        }
    }

    private func togglePin(_ id: String) {
        var ids = pins
        if let i = ids.firstIndex(of: id) {
            ids.remove(at: i)
        } else if ids.count < U3ImListPins.limit {
            ids.append(id)
        } else {
            pinAsk = id
            return
        }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.pop) { pinStore = U3ImListPins.encode(ids) }
    }

    private func replacePin(_ old: String, with new: String?) {
        guard let new else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.pop) {
            pinStore = U3ImListPins.encode(pins.map { $0 == old ? new : $0 })
        }
        pinAsk = nil
    }

    private func readAll() {
        withAnimation(CheinMotion.push) {
            for i in convs.indices { convs[i].unread = 0 }
            for i in notes.indices { notes[i].unread = false }
        }
        session.toast(CheinCopy(zh: "已全部标为已读", en: "All marked as read"))
    }

    private func openNote(_ n: U3ImListNote) {
        markNoteRead(n.id)
        if n.invite { inviteOpen = true; return }
        if let r = n.route { session.go(r.page, state: r.state, context: r.context) }
    }

    private func noteAction(_ n: U3ImListNote) {
        markNoteRead(n.id)
        switch n.trail {
        case .join:
            if joined.contains(n.id) { session.go("team-detail"); return }
            withAnimation(CheinMotion.pop) { _ = joined.insert(n.id) }
            session.toast(CheinCopy(zh: "已加入周末小队", en: "Joined Weekend Crew"))
            if let api = noticeSource { Task { _ = await api.joinTeam(inviteID: n.id) } }
        case .route:
            session.go("roam-map")
        case .followBack:
            if followed.contains(n.id) { if let r = n.route { session.go(r.page, context: r.context) }; return }
            withAnimation(CheinMotion.pop) { _ = followed.insert(n.id) }
            if let api = noticeSource { Task { _ = await api.followBack(personID: n.id) } }
        case .none, .thumb:
            openNote(n)
        }
    }

    private func markNoteRead(_ id: String) {
        if let i = notes.firstIndex(where: { $0.id == id }) { notes[i].unread = false }
    }

    private func removeNote(_ id: String) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push) { notes.removeAll { $0.id == id } }
        session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
    }
}

// MARK: - modifiers

extension View {
    /// A list row drawn edge to edge on the page ground, no system inset background.
    func u3ImListRow(separator: Bool = false) -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(separator ? .visible : .hidden)
            .listRowSeparatorTint(CheinColor.separator)
    }

    @ViewBuilder
    func u3ImListPagedTabs() -> some View {
        #if os(iOS)
        self.tabViewStyle(.page(indexDisplayMode: .never))
        #else
        self
        #endif
    }

    /// Bottom toolbar: the system search field (iOS 26: in the bottom bar) and the round 写消息 button.
    @ViewBuilder
    func u3ImListSearchAndCompose(enabled: Bool, query: Binding<String>, prompt: String, composeLabel: String, compose: @escaping () -> Void) -> some View {
        #if os(iOS)
        let pen = Button(action: compose) {
            Image(systemName: "square.and.pencil").accessibilityLabel(Text(composeLabel))
        }
        if enabled {
            if #available(iOS 26.0, *) {
                self.searchable(text: query, prompt: Text(prompt))
                    .toolbar {
                        DefaultToolbarItem(kind: .search, placement: .bottomBar)
                        ToolbarSpacer(.fixed, placement: .bottomBar)
                        ToolbarItem(placement: .bottomBar) { pen }
                    }
            } else {
                self.searchable(text: query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
                    .toolbar { ToolbarItem(placement: .bottomBar) { pen } }
            }
        } else {
            self.toolbar { ToolbarItem(placement: .bottomBar) { pen } }
        }
        #else
        self
        #endif
    }
}

// MARK: - previews (sample data: DEBUG only)

#Preview("消息") { U3ImListPreviewHost(state: "normal") }
#Preview("消息 · loading") { U3ImListPreviewHost(state: "loading") }
#Preview("消息 · empty") { U3ImListPreviewHost(state: "empty") }
#Preview("消息 · error") { U3ImListPreviewHost(state: "error") }
#Preview("消息 · signed-out") { U3ImListPreviewHost(state: "signed-out") }
#Preview("消息 · refresh-error") { U3ImListPreviewHost(state: "refresh-error") }
#Preview("消息 · offline") { U3ImListPreviewHost(state: "offline") }
#Preview("消息 · no-requests") { U3ImListPreviewHost(state: "no-requests") }
#Preview("消息 · incoming") { U3ImListPreviewHost(state: "incoming") }
#Preview("消息 · pins-full") { U3ImListPreviewHost(state: "pins-full") }
#Preview("通知") { U3ImListPreviewHost(state: "normal", params: ["tab": "notifications"]) }
#Preview("通知 · loading") { U3ImListPreviewHost(state: "notices-loading") }
#Preview("通知 · empty") { U3ImListPreviewHost(state: "notices-empty") }
#Preview("通知 · error") { U3ImListPreviewHost(state: "notices-error") }
#Preview("通知 · merchant") { U3ImListPreviewHost(state: "merchant") }
#Preview("通知 · invite-error") { U3ImListPreviewHost(state: "invite-error") }
#Preview("通知 · alert-on") { U3ImListPreviewHost(state: "alert-on") }
#Preview("通知 · alert-off") { U3ImListPreviewHost(state: "alert-off") }
#Preview("通知 · alert-unsupported") { U3ImListPreviewHost(state: "alert-unsupported") }

/// Preview host: the view inside the lane's session and stack, the same way Catalog presents it.
private struct U3ImListPreviewHost: View {
    let state: String
    var params: [String: String] = [:]
    @StateObject private var session = L06Session(pageID: "im-list", state: "normal")

    var body: some View {
        CheinNavigationRoot {
            U3ImListView(state: state, params: params)
        }
        .environmentObject(session)
        .preferredColorScheme(.dark)
    }
}

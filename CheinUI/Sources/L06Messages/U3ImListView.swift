import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// u3b · 消息 back to the mini-program layout (handoff/u3b/im-list.md, 12-22; prototype proto/pages/zzzzzz-u3/im-list.js).
/// System back · inline title 消息 · write button (im-new). Under it the system segmented control 收件箱 / 发件箱 / 通知
/// (unread number after 通知). 收件箱: 私信请求 row (only with requests) → received co-operation invitations →
/// conversations by last message, swipe left 标已读 · 免打扰 / 恢复提醒 · 移除 (asks first; the group and the other person keep the chat). 发件箱: invitations I sent.
/// 通知: what the old notifications page showed, 今天 / 这周 / 更早. Tab content fades 8 pt up; Reduce Motion fades only.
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
    @State private var received: [U3ImListInvite] = []
    @State private var sent: [U3ImListInvite] = []
    @State private var notes: [U3ImListNote] = []
    @State private var requests: U3ImListRequests?
    @State private var followed: Set<String> = []
    @State private var openInvite: U3ImListInvite?

    /// The old im-list's states (outbox included) plus the new ones; the old `notifications` page opens on 通知
    /// (`params["tab"] == "notifications"`). `swiped` exists only in the prototype: a system swipe cannot be opened from code.
    static let states = ["normal", "outbox", "notices", "loading", "empty", "empty-outbox", "empty-notices", "error", "signed-out",
                         "refresh-error", "offline", "no-requests", "incoming", "merchant", "invite-error", "alert-on", "alert-off",
                         "alert-unsupported"]
    private static let merchantStates: Set<String> = ["merchant", "invite-error", "alert-on", "alert-off", "alert-unsupported"]

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        let start: U3ImListTab = switch state {
        case "outbox", "empty-outbox": .sent
        case "notices", "empty-notices": .notices
        default: params["tab"] == "notifications" ? .notices : .inbox
        }
        _tab = State(initialValue: start)
        let live = state == "normal" && L06Live.data != nil
        _phase = State(initialValue: live ? "loading" : state)
        let notices: String = switch state {
        case "loading", "error", "signed-out", "offline", "refresh-error": state
        case "empty-notices": "empty"
        default: "normal"
        }
        _noticePhase = State(initialValue: notices)
    }

    // MARK: data gates

    private var samples: Bool { CheinData.samplesAllowed }
    private var liveActions: U3ImListActions? { L06Live.data as? U3ImListActions }
    private var inviteSource: U3ImListInvites? {
        if let direct = L06Live.data as? U3ImListInvites { return direct }
        return (L06Live.data as? U3ImListLiveInvites).map { U3ImListInvitesBridge($0) }
    }
    private var noticeSource: U3ImListNotices? {
        if let direct = L06Live.data as? U3ImListNotices { return direct }
        return (L06Live.data as? U3ImListLiveNotices).map { U3ImListNoticesBridge($0) }
    }
    /// 发件箱 holds only invitations: shown when samples are allowed or a provider serves them; otherwise hidden.
    private var showsSent: Bool { samples || inviteSource != nil }
    /// 通知 shows when samples are allowed or a provider serves notifications; otherwise the release build hides it.
    private var showsNotices: Bool { samples || noticeSource != nil }
    /// Swipe actions: always with samples, in live only once the provider adopts `U3ImListActions`.
    private var canAct: Bool { samples || liveActions != nil }

    private var tabs: [U3ImListTab] {
        [.inbox] + (showsSent ? [.sent] : []) + (showsNotices ? [.notices] : [])
    }
    private var listed: [U3ImListConv] { convs.sorted { $0.at > $1.at } }
    private var noticeCount: Int {
        guard noticePhase == "normal" || noticePhase == "offline" || noticePhase == "refresh-error" else { return 0 }
        return notes.filter(\.unread).count
    }
    private func title(_ t: U3ImListTab) -> String {
        switch t {
        case .inbox: CheinCopy(zh: "收件箱", en: "Inbox").text(lang)
        case .sent: CheinCopy(zh: "发件箱", en: "Sent").text(lang)
        case .notices: CheinCopy(zh: "通知", en: "Notifications").text(lang) + (noticeCount > 0 ? " \(noticeCount)" : "")
        }
    }
    private var tabMotion: Animation { reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push }
    private var paneTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity)
    }

    // MARK: body

    var body: some View {
        VStack(spacing: 0) {
            if phase == "signed-out" {
                L06StateBox(icon: "lock", title: CheinCopy(zh: "登录后查看消息", en: "Sign in to see your messages"),
                            actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { session.go("login") }
                    .frame(maxHeight: .infinity)
            } else {
                if tabs.count > 1 {
                    CheinSegmentedChoice(CheinCopy(zh: "消息", en: "Messages").text(lang), selection: $tab,
                                         options: tabs.map { ($0, title($0)) })
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                        .padding(.bottom, 6)
                }
                ZStack(alignment: .top) {
                    pane(tab)
                        .id(tab)
                        .transition(paneTransition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .animation(tabMotion, value: tab)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
        .navigationTitle(CheinCopy(zh: "消息", en: "Messages").text(lang))
        .l06TitleMode(large: false)
        .toolbar {
            if phase != "signed-out" {
                ToolbarItem(placement: .l06Trail) {
                    Button { session.go("im-new") } label: {
                        Image(systemName: "square.and.pencil")
                            .accessibilityLabel(Text(CheinCopy(zh: "写消息", en: "New message").text(lang)))
                    }
                }
            }
        }
        .sheet(item: $openInvite) { invite in
            U3ImListInviteSheet(invite: invite, canAnswer: inviteSource?.canAnswer ?? true, answer: { ok in answer(invite, ok) }, openTopic: {
                openInvite = nil
                session.go("topic-detail", context: ["topic": invite.topicID], zoom: true)
            })
        }
        .task { await load() }
    }

    @ViewBuilder
    private func pane(_ t: U3ImListTab) -> some View {
        switch phase {
        case "loading":
            L06ListSkeleton(rows: 6, lead: t == .notices ? 44 : 56).frame(maxHeight: .infinity, alignment: .top)
        case "error":
            L06StateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")) { Task { await reload() } }
                .frame(maxHeight: .infinity)
        case "unavailable":
            L06StateBox(icon: "bubble.left", title: CheinCopy(zh: "消息暂不可用", en: "Messages unavailable"))
                .frame(maxHeight: .infinity)
        default:
            switch t {
            case .inbox: inboxPane
            case .sent: sentPane
            case .notices: noticesPane
            }
        }
    }

    // MARK: 收件箱

    @ViewBuilder
    private var inboxPane: some View {
        if phase == "empty" {
            VStack(spacing: 0) {
                // Someone whose only messages are requests still reaches them.
                if U3ImListCapability.requests, let requests {
                    U3ImListRequestRow(requests: requests) { session.go("im-requests") }
                }
                L06StateBox(icon: "bubble.left", title: CheinCopy(zh: "还没有消息", en: "No messages yet"),
                            actionTitle: CheinCopy(zh: "去发现找人", en: "Find people")) { session.go("clubs") }
                    .frame(maxHeight: .infinity)
            }
        } else {
            List {
                if hasBanner { banner.u3ImListPlainRow() }
                if Self.merchantStates.contains(state) {
                    Section { merchantRows } .listRowBackground(CheinColor.surface)
                }
                if U3ImListCapability.requests, let requests, phase != "no-requests" {
                    U3ImListRequestRow(requests: requests) { session.go("im-requests") }
                        .u3ImListPlainRow()
                }
                if state != "invite-error" {
                    ForEach(received) { v in
                        U3ImListInviteRow(invite: v) { openInvite = v }
                            .u3ImListPlainRow()
                    }
                }
                ForEach(listed) { c in
                    U3ImListRow(conv: c) { open(c) }
                        .u3ImListPlainRow()
                        .swipeActions(edge: .trailing, allowsFullSwipe: canAct && c.canRemove) {
                            if canAct {
                                // Trailing edge, outermost first: 移除 · 免打扰 · 标已读 read right to left.
                                if c.canRemove {
                                    Button { askRemove(c) } label: {
                                        Label(CheinCopy(zh: "移除", en: "Remove").text(lang), systemImage: "trash")
                                    }
                                    .tint(CheinColor.destructive)
                                }
                                Button { toggleMute(c) } label: {
                                    Label((c.muted ? CheinCopy(zh: "恢复提醒", en: "Unmute") : CheinCopy(zh: "免打扰", en: "Mute")).text(lang),
                                          systemImage: c.muted ? "bell" : "bell.slash")
                                }
                                .tint(CheinColor.strong)
                                Button { markRead(c) } label: {
                                    Label(CheinCopy(zh: "标已读", en: "Read").text(lang), systemImage: "checkmark")
                                }
                                .tint(CheinColor.raised)
                            }
                        }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await reload() }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push, value: convs.map(\.id))
        }
    }

    /// A failed refresh sets `phase`; invite-error is a review state of the route.
    private var bannerKind: String? {
        if phase == "offline" || phase == "refresh-error" { return phase }
        return state == "invite-error" ? state : nil
    }
    private var hasBanner: Bool { bannerKind != nil }

    @ViewBuilder
    private var banner: some View {
        switch bannerKind ?? "" {
        case "offline":
            U3ImListBanner(text: CheinCopy(zh: "没有网络", en: "You’re offline"))
        case "refresh-error":
            U3ImListBanner(text: CheinCopy(zh: "没刷新成功", en: "Couldn’t refresh")) { Task { await reload() } }
        case "invite-error":
            U3ImListBanner(text: CheinCopy(zh: "邀请没读到", en: "Couldn’t load invitations")) { session.go("im-list", state: "merchant") }
        default:
            EmptyView()
        }
    }

    /// 邀约提醒 and 预测待答 (merchant states, where the old page had them): the old WeChat subscription toggle is now the
    /// system notification setting.
    @ViewBuilder
    private var merchantRows: some View {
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
            Toggle(isOn: Binding(
                get: { state == "alert-on" },
                set: { on in
                    session.go("im-list", state: on ? "alert-on" : "alert-off")
                    session.toast(on ? CheinCopy(zh: "已开启邀约提醒", en: "Invite alerts on") : CheinCopy(zh: "已关闭邀约提醒", en: "Invite alerts off"),
                                  haptic: .selection)
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(CheinCopy(zh: "邀约提醒", en: "Invite alerts").text(lang)).font(.chein(.body))
                    if state != "merchant" {
                        Text((state == "alert-on" ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "未开启", en: "Off")).text(lang))
                            .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                }
            }
            .toggleStyle(.chein)
        }
        Button {
            session.toast(CheinCopy(zh: "预测待答在主办工具里", en: "Predictions live in the host tools"), haptic: .light)
        } label: {
            LabeledContent {
                Image(systemName: "chevron.forward").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(CheinCopy(zh: "预测待答", en: "Predictions to answer").text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                    Text(CheinCopy(zh: "待公布答案", en: "Answers not out yet").text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 发件箱

    @ViewBuilder
    private var sentPane: some View {
        if state == "empty-outbox" || (phase != "loading" && sent.isEmpty) {
            L06StateBox(icon: "tray", title: CheinCopy(zh: "还没有发出的邀请", en: "No invitations sent yet"))
                .frame(maxHeight: .infinity)
        } else {
            List {
                if hasBanner { banner.u3ImListPlainRow() }
                ForEach(sent) { v in
                    U3ImListInviteRow(invite: v) { openInvite = v }
                        .u3ImListPlainRow()
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await loadInvites() }
        }
    }

    // MARK: 通知

    @ViewBuilder
    private var noticesPane: some View {
        switch noticePhase {
        case "loading":
            L06ListSkeleton(rows: 6, lead: 44).frame(maxHeight: .infinity, alignment: .top)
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
                if hasBanner { banner.u3ImListPlainRow() }
                ForEach(0..<3, id: \.self) { g in
                    let rows = notes.filter { $0.group == g }
                    if !rows.isEmpty {
                        Section {
                            ForEach(rows) { n in
                                U3ImListNoteRow(note: n, followed: followed.contains(n.id), open: { openNote(n) }, follow: { followBack(n) })
                                    .u3ImListPlainRow()
                                    .contextMenu {
                                        // No read / delete endpoint for notifications yet: offered with samples only.
                                        if samples {
                                            Button { markNoteRead(n.id) } label: {
                                                Label(CheinCopy(zh: "标为已读", en: "Mark as read").text(lang), systemImage: "checkmark")
                                            }
                                            Button(role: .destructive) { removeNote(n.id) } label: {
                                                Label(CheinCopy(zh: "删除", en: "Delete").text(lang), systemImage: "trash")
                                            }
                                        }
                                    }
                            }
                        } header: {
                            Text(U3ImListNoteRow.groups[g].text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textSecondary)
                                .textCase(nil)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await loadNotices() }
        }
    }

    // MARK: loading

    private func load() async {
        if samples && !(state == "normal" && L06Live.data != nil) {
            convs = U3ImListSeed.conversations()
            received = U3ImListSeed.received()
            sent = state == "empty-outbox" ? [] : U3ImListSeed.sent()
            notes = U3ImListSeed.notes()
            requests = U3ImListSeed.requests
            if state == "incoming" {
                try? await Task.sleep(for: .milliseconds(1400))
                if let i = convs.firstIndex(where: { $0.id == "lin" }) {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.pop) {
                        convs[i].last = CheinCopy(zh: "到老码头了吗", en: "At the Old Wharf yet?")
                        convs[i].time = CheinCopy(zh: "21:12", en: "21:12")
                        convs[i].unread += 1
                        convs[i].at = L06IMListClock.now()
                    }
                }
            }
            return
        }
        await reload()
        await loadInvites()
        await loadNotices()
    }

    private func reload() async {
        guard let data = L06Live.data else {
            if samples { withAnimation(CheinMotion.push) { phase = convs.isEmpty ? "empty" : "normal" } } else { phase = "unavailable" }
            return
        }
        guard data.isSignedIn else { phase = "signed-out"; return }
        // Live rows: times are relative to the real clock, never the fixture day.
        L06IMListClock.live = true
        switch await data.conversations() {
        case .loading:
            break
        case .empty:
            withAnimation(CheinMotion.push) { convs = []; requests = nil; phase = "empty" }
        case .loaded(let list):
            let mapped = list.filter { !$0.isRequest }.map(Self.liveConv)
            let asked = list.filter(\.isRequest)
            withAnimation(CheinMotion.push) {
                convs = mapped
                requests = asked.isEmpty ? nil : U3ImListRequests(
                    names: CheinCopy(zh: asked.prefix(2).map(\.title).joined(separator: "、"), en: asked.prefix(2).map(\.title).joined(separator: ", ")),
                    count: asked.count)
                phase = mapped.isEmpty && received.isEmpty ? "empty" : "normal"
            }
        case .failed:
            withAnimation(CheinMotion.push) { phase = convs.isEmpty ? "error" : "refresh-error" }
        }
    }

    private func loadInvites() async {
        guard let source = inviteSource else { return }
        if case .loaded(let list) = await source.invitations(sent: false) { received = list }
        switch await source.invitations(sent: true) {
        case .loaded(let list): sent = list
        case .empty: sent = []
        case .loading, .failed: break
        }
    }

    private func loadNotices() async {
        if samples && noticeSource == nil {
            if notes.isEmpty { notes = U3ImListSeed.notes() }
            if noticePhase == "error" { noticePhase = "normal" }
            return
        }
        guard let source = noticeSource else { return }
        // Only an empty list shows the skeleton; a refresh keeps the rows on screen while it reads.
        if notes.isEmpty { noticePhase = "loading" }
        switch await source.notices() {
        case .loading: break
        case .empty: notes = []; noticePhase = "empty"
        case .loaded(let list): notes = list; noticePhase = list.isEmpty ? "empty" : "normal"
        case .failed:
            if notes.isEmpty { noticePhase = "error" } else { session.toast(CheinCopy(zh: "没刷新成功", en: "Couldn’t refresh"), haptic: .warning) }
        }
    }

    @MainActor static func liveConv(_ c: L06LiveConversation) -> U3ImListConv {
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
        // The conversations endpoint sends no last-message text yet: the second line stays empty, never a sample.
        return U3ImListConv(id: "live-\(c.id)", liveID: c.id, name: title, picture: nil, avatar: c.kind == .system ? nil : c.avatar,
                            initials: String(title.zh.prefix(1)),
                            official: c.kind == .system, last: CheinCopy(zh: "", en: ""),
                            time: c.lastAt.map { L06IMListClock.label($0) } ?? CheinCopy(zh: "", en: ""),
                            at: c.lastAt ?? .distantPast, unread: c.unread, muted: c.muted,
                            route: L06IMListRoute(page: "im-chat", context: context), canRemove: c.canRemove)
    }

    // MARK: actions

    private func open(_ c: U3ImListConv) {
        if let i = convs.firstIndex(where: { $0.id == c.id }), convs[i].unread > 0, canAct { convs[i].unread = 0 }
        session.go(c.route.page, state: c.route.state, context: c.route.context)
    }

    /// The change is on screen already. The message waits for the server; if the server does not take the change, it is put back.
    private func finish(_ done: CheinCopy, haptic: CheinHaptic = .light, server: (@MainActor () async -> Bool)?, undo: @escaping @MainActor () -> Void) {
        guard let server else {
            session.toast(done, haptic: haptic)
            return
        }
        Task { @MainActor in
            if await server() {
                session.toast(done, haptic: haptic)
            } else {
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push) { undo() }
                session.toast(CheinCopy(zh: "没有成功，请再试一次", en: "That didn’t work. Try again"), haptic: .warning)
            }
        }
    }

    /// The live call for a conversation; nil for sample rows, which change on screen only.
    private func call(_ c: U3ImListConv, _ work: @escaping @MainActor (U3ImListActions, Int) async -> Bool) -> (@MainActor () async -> Bool)? {
        guard let id = c.liveID, let api = liveActions else { return nil }
        return { await work(api, id) }
    }

    private func markRead(_ c: U3ImListConv) {
        guard let i = convs.firstIndex(where: { $0.id == c.id }) else { return }
        let before = convs[i].unread
        withAnimation(CheinMotion.push) { convs[i].unread = 0 }
        finish(CheinCopy(zh: "已标为已读", en: "Marked as read"),
               server: call(c) { await $0.markRead(conversationID: $1) }) {
            if let i = convs.firstIndex(where: { $0.id == c.id }) { convs[i].unread = before }
        }
    }

    private func toggleMute(_ c: U3ImListConv) {
        guard let i = convs.firstIndex(where: { $0.id == c.id }) else { return }
        let now = !convs[i].muted
        withAnimation(CheinMotion.push) { convs[i].muted = now }
        finish(now ? CheinCopy(zh: "已开启免打扰", en: "Muted") : CheinCopy(zh: "已恢复提醒", en: "Unmuted"),
               server: call(c) { await $0.setMuted(conversationID: $1, muted: now) }) {
            if let i = convs.firstIndex(where: { $0.id == c.id }) { convs[i].muted = !now }
        }
    }

    /// Hides the chat from my own list. It is not leaving the group, and the server brings it back with the next message.
    private func askRemove(_ c: U3ImListConv) {
        session.ask(CheinCopy(zh: "从列表里移除？", en: "Remove from your list?"),
                    message: CheinCopy(zh: "只从你的列表里移除，有新消息时会再出现。", en: "It leaves your list only and comes back with the next message."),
                    confirm: CheinCopy(zh: "移除", en: "Remove")) {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push) { convs.removeAll { $0.id == c.id } }
            finish(CheinCopy(zh: "已移除", en: "Removed"), haptic: .success,
                   server: call(c) { await $0.delete(conversationID: $1) }) {
                if !convs.contains(where: { $0.id == c.id }) { convs.append(c) }
            }
        }
    }

    private func answer(_ invite: U3ImListInvite, _ ok: Bool) {
        if let i = received.firstIndex(where: { $0.id == invite.id }) {
            withAnimation(CheinMotion.push) { received[i].status = ok ? .accepted : .declined }
        }
        var server: (@MainActor () async -> Bool)?
        if let api = inviteSource { server = { await api.answer(inviteID: invite.id, accept: ok) } }
        finish(ok ? CheinCopy(zh: "已接受合作", en: "Accepted") : CheinCopy(zh: "已拒绝邀请", en: "Declined"), haptic: ok ? .success : .light, server: server) {
            if let i = received.firstIndex(where: { $0.id == invite.id }) { received[i].status = invite.status }
        }
    }

    private func openNote(_ n: U3ImListNote) {
        markNoteRead(n.id)
        if let r = n.route { session.go(r.page, state: r.state, context: r.context) }
    }

    private func followBack(_ n: U3ImListNote) {
        guard let person = n.personID else { return }
        markNoteRead(n.id)
        if followed.contains(n.id) {
            if let r = n.route { session.go(r.page, context: r.context) }
            return
        }
        withAnimation(CheinMotion.pop) { _ = followed.insert(n.id) }
        var server: (@MainActor () async -> Bool)?
        if let api = noticeSource { server = { await api.followBack(personID: person) } }
        finish(CheinCopy(zh: "已回关", en: "Following"), server: server) {
            followed.remove(n.id)
        }
    }

    /// Phone-only: there is no read endpoint for notifications yet, so live rows keep the server's value.
    private func markNoteRead(_ id: String) {
        guard samples, let i = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[i].unread = false
    }

    private func removeNote(_ id: String) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push) { notes.removeAll { $0.id == id } }
        session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
    }
}

// MARK: - modifiers

extension View {
    /// A list row drawn edge to edge on the page ground: no system inset, background or separator (the drawing has none).
    func u3ImListPlainRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(.hidden)
    }
}

// MARK: - previews (sample data: DEBUG only)

#Preview("收件箱") { U3ImListPreviewHost(state: "normal") }
#Preview("发件箱") { U3ImListPreviewHost(state: "outbox") }
#Preview("通知") { U3ImListPreviewHost(state: "notices") }
#Preview("通知 · from notifications") { U3ImListPreviewHost(state: "normal", params: ["tab": "notifications"]) }
#Preview("loading") { U3ImListPreviewHost(state: "loading") }
#Preview("empty") { U3ImListPreviewHost(state: "empty") }
#Preview("empty-outbox") { U3ImListPreviewHost(state: "empty-outbox") }
#Preview("empty-notices") { U3ImListPreviewHost(state: "empty-notices") }
#Preview("error") { U3ImListPreviewHost(state: "error") }
#Preview("signed-out") { U3ImListPreviewHost(state: "signed-out") }
#Preview("refresh-error") { U3ImListPreviewHost(state: "refresh-error") }
#Preview("offline") { U3ImListPreviewHost(state: "offline") }
#Preview("no-requests") { U3ImListPreviewHost(state: "no-requests") }
#Preview("incoming") { U3ImListPreviewHost(state: "incoming") }
#Preview("merchant") { U3ImListPreviewHost(state: "merchant") }
#Preview("invite-error") { U3ImListPreviewHost(state: "invite-error") }
#Preview("alert-on") { U3ImListPreviewHost(state: "alert-on") }
#Preview("alert-off") { U3ImListPreviewHost(state: "alert-off") }
#Preview("alert-unsupported") { U3ImListPreviewHost(state: "alert-unsupported") }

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

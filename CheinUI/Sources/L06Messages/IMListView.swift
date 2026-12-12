import SwiftUI
import CheinDesign

private struct L06InviteCard: Identifiable {
    let id: String
    let from: CheinCopy
    let topic: CheinCopy
    let topicID: String
    let message: CheinCopy?
    let date: CheinCopy
    var status: CheinCopy
    let incoming: Bool
    var pending: Bool
}

private enum L06SentMode: Equatable {
    case read
    case pending
    case failed
    case recalled
    case delivered
}

private enum L06InboxOpen: Equatable {
    case direct(String)
    case note(page: String, person: String?)
    case invite
    case sent(peer: String, mode: L06SentMode)
}

private struct L06InboxRow: Identifiable {
    let id: String
    var title: CheinCopy
    var subtitle: CheinCopy
    var time: CheinCopy
    var tag: CheinCopy?
    var trailing: CheinCopy?
    var count: Int
    var dot: Bool
    var fresh: Bool
    var muted: Bool
    var person: String
    var mark: String?
    var symbol: String?
    var badge: String?
    var tint: Color
    var open: L06InboxOpen
    var gone = false
}

@MainActor
struct IMListView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var query = ""
    @State private var rows: [L06InboxRow]
    @State private var invites: [L06InviteCard]
    @State private var sheetInvite: String?
    @State private var refreshing = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        let made = Self.seed()
        _rows = State(initialValue: state == "empty" ? [] : made.rows)
        _invites = State(initialValue: made.invites)
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "消息", en: "Messages"), settings: false, trailing: {
            HStack(spacing: CheinRadius.xs) {
                L06IconButton(systemName: "square.and.pencil", label: CheinCopy(zh: "新消息", en: "New messages")) {
                    session.go("im-new")
                }
                L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                    more()
                }
            }
        }) {
            Group {
                if phase == "signed-out" {
                    L06Status(title: CheinCopy(zh: "登录后查看消息", en: "Log in to view messages"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) {
                        session.go("login")
                    }
                } else if phase == "loading" {
                    L06Skeleton()
                } else if phase == "error" {
                    L06Status(title: CheinCopy(zh: "加载失败", en: "Couldn't load"), detail: CheinCopy(zh: "消息加载失败，请重试", en: "Couldn’t load messages. Please try again."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                        phase = "normal"
                        session.toast("已是最新", "Up to date")
                    }
                } else {
                    list
                }
            }
        }
        .sheet(item: Binding(get: { sheetInvite.map { InviteID(id: $0) } }, set: { sheetInvite = $0?.id })) { item in
            inviteSheet(item.id)
        }
    }

    private var list: some View {
        let visible = filtered
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if phase == "refresh-error" {
                    L06Banner(text: CheinCopy(zh: "没刷新成功，显示的是之前的消息", en: "Refresh failed. Showing earlier messages"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), action: refresh)
                }
                if phase == "offline" {
                    L06Banner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection; showing cached content"))
                }
                if refreshing {
                    L06Banner(text: CheinCopy(zh: "正在刷新消息", en: "Refreshing messages"))
                }
                L06Search(prompt: CheinCopy(zh: "搜索消息、通知和联系人", en: "Search messages, notifications and people"), text: $query)
                if visible.isEmpty {
                    L06Status(
                        title: query.isEmpty ? CheinCopy(zh: "还没有消息", en: "No messages yet") : CheinCopy(zh: "没有找到相关消息", en: "No matching messages found"),
                        detail: query.isEmpty
                            ? CheinCopy(zh: "私信、通知、互动和你发出的邀请都会出现在这里", en: "Direct messages, notifications, activity and invites you send all show up here")
                            : CheinCopy(zh: "换个关键词试试", en: "Try another keyword"),
                        actionTitle: query.isEmpty ? CheinCopy(zh: "去发现找人", en: "Find people in Discover") : nil
                    ) {
                        session.go("clubs")
                    }
                } else {
                    ForEach(visible) { row in
                        rowView(row)
                    }
                    L06Label(CheinCopy(zh: "左滑一行可标已读、免打扰或删除，长按查看更多操作", en: "Swipe a row left to mark read, mute or delete. Long-press for more."), style: .footnote, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var filtered: [L06InboxRow] {
        rows.filter { row in
            guard !row.gone else { return false }
            let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !q.isEmpty else { return true }
            let blob = [row.title, row.subtitle, row.tag, row.trailing].compactMap { $0?.text(lang) }.joined(separator: " ")
            return blob.localizedCaseInsensitiveContains(q)
        }
    }

    private func rowView(_ row: L06InboxRow) -> some View {
        let actions = swipeActions(row)
        return L06SwipeRow(buttons: actions, onFullSwipe: { hide(row.id, undo: true) }) {
            Button {
                open(row)
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    avatar(row)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                            L06Label(row.title, weight: .semibold)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if let tag = row.tag {
                                L06Label(tag, style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                            }
                            if row.muted {
                                Image(systemName: "bell.slash")
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .accessibilityLabel(Text(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on").text(lang)))
                            }
                            L06Label(row.time, style: .caption, color: CheinColor.textTertiary)
                        }
                        HStack(alignment: .center, spacing: CheinRadius.xs) {
                            L06Label(row.subtitle, style: .footnote, color: row.fresh ? CheinColor.textSecondary : CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if row.count > 0 {
                                Text(row.count > 99 ? "99+" : "\(row.count)")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .padding(.horizontal, CheinRadius.xs)
                                    .frame(minWidth: CheinRadius.m, minHeight: CheinRadius.m)
                                    .background(row.muted ? CheinColor.secondaryFill : CheinColor.accent, in: Capsule())
                                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
                            } else if row.dot {
                                Circle().fill(CheinColor.accent)
                                    .frame(width: CheinRadius.s, height: CheinRadius.s)
                                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
                            } else if let trailing = row.trailing {
                                L06Label(trailing, style: .caption, weight: .semibold, color: trailingColor(trailing))
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .onLongPressGesture { menu(for: row) }
        .padding(.horizontal, CheinRadius.xs)
    }

    @ViewBuilder
    private func avatar(_ row: L06InboxRow) -> some View {
        ZStack(alignment: .bottomTrailing) {
            if let mark = row.mark {
                ZStack {
                    Circle().fill(row.tint)
                    Text(mark)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            } else if let symbol = row.symbol, row.badge == nil {
                ZStack {
                    Circle().fill(row.tint)
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            } else {
                L06Avatar(id: row.person, systemImage: row.symbol)
            }
            if let badge = row.badge {
                Image(systemName: badge)
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum / 2, height: CheinHit.minimum / 2)
                    .background(row.tint, in: Circle())
                    .overlay(Circle().stroke(CheinColor.surface, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }

    private func trailingColor(_ trailing: CheinCopy) -> Color {
        switch trailing.zh {
        case "待确认": CheinColor.warning
        case "已接受": CheinColor.success
        case "已拒绝", "发送失败": CheinColor.destructive
        default: CheinColor.textSecondary
        }
    }

    private func swipeActions(_ row: L06InboxRow) -> [L06SwipeButton] {
        switch row.open {
        case .invite:
            if invite(row.id)?.pending == true {
                return [
                    L06SwipeButton(title: CheinCopy(zh: "拒绝", en: "Decline"), tint: CheinColor.secondaryFill, systemImage: "xmark") { answer(row.id, ok: false) },
                    L06SwipeButton(title: CheinCopy(zh: "接受", en: "Accept"), tint: CheinColor.accent, systemImage: "checkmark") { answer(row.id, ok: true) }
                ]
            }
            return [deleteButton(row)]
        case .sent(_, let mode):
            switch mode {
            case .pending:
                return [
                    L06SwipeButton(title: CheinCopy(zh: "撤回", en: "Withdraw"), tint: CheinColor.accent, systemImage: "arrow.uturn.backward") { recall(row.id) },
                    deleteButton(row)
                ]
            case .failed:
                return [
                    L06SwipeButton(title: CheinCopy(zh: "重发", en: "Resend"), tint: CheinColor.accent, systemImage: "arrow.clockwise") { resend(row.id) },
                    deleteButton(row)
                ]
            case .read, .recalled, .delivered:
                return [deleteButton(row)]
            }
        case .note:
            return [
                L06SwipeButton(title: CheinCopy(zh: "标已读", en: "Mark read"), tint: CheinColor.accent, systemImage: "checkmark") { markRead(row.id) },
                deleteButton(row)
            ]
        case .direct:
            return [
                L06SwipeButton(title: CheinCopy(zh: "标已读", en: "Mark read"), tint: CheinColor.accent, systemImage: "checkmark") { markRead(row.id) },
                L06SwipeButton(title: CheinCopy(zh: row.muted ? "恢复提醒" : "免打扰", en: row.muted ? "Restore reminders" : "Do not disturb"), tint: CheinColor.secondaryFill, systemImage: row.muted ? "bell" : "bell.slash") { toggleMute(row.id) },
                deleteButton(row)
            ]
        }
    }

    private func deleteButton(_ row: L06InboxRow) -> L06SwipeButton {
        L06SwipeButton(title: CheinCopy(zh: "删除", en: "Delete"), tint: CheinColor.destructive, systemImage: "trash") {
            hide(row.id, undo: true)
        }
    }

    private func open(_ row: L06InboxRow) {
        switch row.open {
        case .direct(let id):
            markRead(row.id, silent: true)
            session.go("im-chat", context: ["peer": id])
        case .note(let page, _):
            markRead(row.id, silent: true)
            if page == "post-detail" {
                session.go("post-detail", context: ["post": "p1"])
            } else if page == "channel-chat" {
                session.go("channel-chat", context: ["channel": "c1"])
            } else if page == "friend-profile" {
                session.go("friend-profile", context: ["person": "bei"])
            } else {
                session.go(page)
            }
        case .invite:
            sheetInvite = row.id
            session.bump(.light)
        case .sent(let peer, let mode):
            switch mode {
            case .pending:
                session.showMenu(CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"), items: [
                    L06MenuItem("再提醒一次", "Remind again") { session.toast("已再次提醒", "Reminder sent again") },
                    L06MenuItem("撤回邀请", "Withdraw invite", destructive: true) { recall(row.id) }
                ])
            case .failed:
                failedSheet(row.id, peer: peer)
            case .read, .delivered, .recalled:
                session.go("im-chat", context: ["peer": peer])
            }
        }
    }

    private func failedSheet(_ id: String, peer: String) {
        session.showMenu(CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"), items: [
            L06MenuItem("重新发送", "Resend") { resend(id) },
            L06MenuItem("打开会话", "Open conversation") { session.go("im-chat", context: ["peer": peer]) },
            L06MenuItem("删除", "Delete", destructive: true) { confirmDelete(id) }
        ])
    }

    private func menu(for row: L06InboxRow) {
        var items: [L06MenuItem] = []
        switch row.open {
        case .direct:
            items = [
                L06MenuItem("打开会话", "Open conversation") { open(row) },
                L06MenuItem("标为已读", "Mark as read") { markRead(row.id) },
                L06MenuItem(row.muted ? "恢复提醒" : "免打扰", row.muted ? "Restore reminders" : "Do not disturb") { toggleMute(row.id) },
                L06MenuItem("删除会话", "Delete conversation", destructive: true) { confirmDelete(row.id) }
            ]
        case .note(_, let person):
            items = [
                L06MenuItem("查看", "View") { open(row) },
                L06MenuItem("标为已读", "Mark as read") { markRead(row.id) }
            ]
            if let person {
                items.append(L06MenuItem("查看主页", "View profile") { session.go("friend-profile", context: ["person": person]) })
            }
            items.append(L06MenuItem("删除", "Delete", destructive: true) { confirmDelete(row.id) })
        case .invite:
            items = [L06MenuItem("查看邀请", "View invite") { sheetInvite = row.id }]
            if invite(row.id)?.pending == true {
                items += [
                    L06MenuItem("接受合作", "Accept collaboration") { answer(row.id, ok: true) },
                    L06MenuItem("拒绝", "Decline", destructive: true) { answer(row.id, ok: false) }
                ]
            } else {
                items.append(L06MenuItem("删除", "Delete", destructive: true) { confirmDelete(row.id) })
            }
        case .sent(let peer, let mode):
            if mode == .failed {
                failedSheet(row.id, peer: peer)
                return
            }
            items = [L06MenuItem("查看", "View") { open(row) }]
            if mode == .pending {
                items.append(L06MenuItem("撤回邀请", "Withdraw invite") { recall(row.id) })
            }
            items.append(L06MenuItem("删除记录", "Delete record", destructive: true) { confirmDelete(row.id) })
        }
        session.showMenu(row.title, items: items)
    }

    private func more() {
        session.showMenu(nil, items: [
            L06MenuItem("全部标为已读", "Mark all as read") {
                for index in rows.indices {
                    rows[index].count = 0
                    rows[index].dot = false
                    rows[index].fresh = false
                }
                session.toast("已全部标为已读", "All marked as read")
            },
            L06MenuItem("刷新", "Refresh") { refresh() },
            L06MenuItem("消息通知设置", "Message notification settings") { session.go("notify-settings") },
            L06MenuItem("私信与帖文隐私", "DM and post privacy") { session.go("social-privacy") },
            L06MenuItem("黑名单", "Blocked") { session.go("blocked-users") },
            L06MenuItem("我的举报", "My reports") { session.go("report-list") }
        ])
    }

    private func refresh() {
        refreshing = true
        if phase == "refresh-error" { phase = "normal" }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            refreshing = false
            session.toast("已是最新", "Up to date")
        }
    }

    private func markRead(_ id: String, silent: Bool = false) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[index].count = 0
        rows[index].dot = false
        rows[index].fresh = false
        if !silent { session.toast("已标为已读", "Marked as read", haptic: .selection) }
    }

    private func toggleMute(_ id: String) {
        guard let index = rows.firstIndex(where: { $0.id == id }), case .direct = rows[index].open else { return }
        rows[index].muted.toggle()
        session.toast(rows[index].muted ? "已开启免打扰" : "已关闭免打扰", rows[index].muted ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
    }

    private func hide(_ id: String, undo: Bool) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[index].gone = true
        if undo {
            session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
                if let index = rows.firstIndex(where: { $0.id == id }) { rows[index].gone = false }
            }
        } else {
            session.toast("已删除", "Deleted", haptic: .medium)
        }
    }

    private func confirmDelete(_ id: String) {
        let direct = rows.first { $0.id == id }?.open
        if case .direct = direct {
            session.ask(
                CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?"),
                message: CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。", en: "Chat history will be removed from your device and can't be recovered."),
                confirm: CheinCopy(zh: "删除", en: "Delete")
            ) { hide(id, undo: false) }
        } else {
            session.ask(
                CheinCopy(zh: "删除这条消息？", en: "Delete this message?"),
                message: CheinCopy(zh: "只会从你的设备上删除，对方仍能看到。", en: "This only deletes it from your device. The other person can still see it."),
                confirm: CheinCopy(zh: "删除", en: "Delete")
            ) { hide(id, undo: false) }
        }
    }

    private func answer(_ id: String, ok: Bool) {
        guard let index = invites.firstIndex(where: { $0.id == id }) else { return }
        invites[index].pending = false
        invites[index].status = ok ? CheinCopy(zh: "已接受", en: "Accepted") : CheinCopy(zh: "已拒绝", en: "Declined")
        if let row = rows.firstIndex(where: { $0.id == id }) {
            rows[row].trailing = invites[index].status
            rows[row].fresh = false
            rows[row].dot = false
        }
        session.toast(ok ? "已接受合作，主办方会收到通知" : "已拒绝邀请", ok ? "Partnership accepted; the host will be notified" : "Invite declined")
        sheetInvite = nil
    }

    private func recall(_ id: String) {
        if let row = rows.firstIndex(where: { $0.id == id }) {
            rows[row].trailing = CheinCopy(zh: "已撤回", en: "Withdrawn")
            if case .sent(let peer, _) = rows[row].open {
                rows[row].open = .sent(peer: peer, mode: .recalled)
            }
        }
        session.toast("已撤回邀请", "Invite withdrawn")
    }

    private func resend(_ id: String) {
        if let row = rows.firstIndex(where: { $0.id == id }) {
            rows[row].trailing = CheinCopy(zh: "已送达", en: "Delivered")
            rows[row].open = .sent(peer: "bei", mode: .delivered)
        }
        session.toast("已发送", "Sent")
    }

    private func invite(_ id: String) -> L06InviteCard? { invites.first { $0.id == id } }

    @ViewBuilder
    private func inviteSheet(_ id: String) -> some View {
        if let card = invite(id) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    CheinGlassClose { sheetInvite = nil }
                    Spacer()
                    L06Label(CheinCopy(zh: "合作邀请", en: "Collaboration invite"), style: .title3, weight: .bold)
                    Spacer()
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                HStack(spacing: CheinRadius.xs) {
                    L06Label(card.status, style: .caption, weight: .semibold, color: trailingColor(card.status))
                    L06Label(CheinCopy(zh: card.incoming ? "来自 \(card.from.zh)" : "发给 \(card.from.zh)", en: card.incoming ? "From \(card.from.en)" : "Send to \(card.from.en)"), style: .footnote, color: CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button {
                    sheetInvite = nil
                    session.go("topic-detail", context: ["topic": card.topicID])
                } label: {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L06Label(card.date, style: .footnote, color: CheinColor.textSecondary)
                        L06Label(card.topic, style: .title3, weight: .bold)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                if let message = card.message {
                    L06Label(message, style: .body, color: CheinColor.textSecondary)
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                } else {
                    L06Label(CheinCopy(zh: "分成 7:3 · 承接第 3 站 · 有效期 48 小时", en: "Split 7:3 · Continues from stop 3 · Valid for 48 hours"), style: .footnote, color: CheinColor.textTertiary)
                }
                if card.incoming && card.pending {
                    CheinButton(CheinCopy(zh: "接受合作", en: "Accept collaboration").text(lang), haptic: .success) { answer(id, ok: true) }
                    CheinButton(CheinCopy(zh: "拒绝", en: "Decline").text(lang), kind: .secondary, haptic: .warning) { answer(id, ok: false) }
                } else {
                    CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary) { sheetInvite = nil }
                }
                Spacer(minLength: 0)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinColor.ground)
            .presentationDetents([.large])
        }
    }

    private static func row(
        _ id: String,
        title: CheinCopy,
        subtitle: CheinCopy,
        time: CheinCopy,
        tag: CheinCopy? = nil,
        trailing: CheinCopy? = nil,
        count: Int = 0,
        dot: Bool = false,
        fresh: Bool = false,
        muted: Bool = false,
        person: String,
        mark: String? = nil,
        symbol: String? = nil,
        badge: String? = nil,
        tint: Color = CheinColor.accent,
        open: L06InboxOpen
    ) -> L06InboxRow {
        L06InboxRow(id: id, title: title, subtitle: subtitle, time: time, tag: tag, trailing: trailing, count: count, dot: dot, fresh: fresh, muted: muted, person: person, mark: mark, symbol: symbol, badge: badge, tint: tint, open: open)
    }

    private static func seed() -> (rows: [L06InboxRow], invites: [L06InviteCard]) {
        let invites = [
            L06InviteCard(id: "iv1", from: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), topic: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), topicID: "t1", message: CheinCopy(zh: "想邀请你作为第 3 站的 NPC，一起把这条线跑起来。", en: "I'd like you to be the NPC for stop 3 so we can get this route running together."), date: CheinCopy(zh: "12月20日 起", en: "From Dec 20"), status: CheinCopy(zh: "待确认", en: "Pending"), incoming: true, pending: true),
            L06InviteCard(id: "iv2", from: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), topic: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), topicID: "t2", message: CheinCopy(zh: "一起办一场胶片夜拍吧。", en: "Let's hold a film-photo night shoot together."), date: CheinCopy(zh: "12月27日 起", en: "From Dec 27"), status: CheinCopy(zh: "已接受", en: "Accepted"), incoming: false, pending: false),
            L06InviteCard(id: "iv3", from: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), topic: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), topicID: "t1", message: nil, date: CheinCopy(zh: "12月2日 起", en: "From Dec 2"), status: CheinCopy(zh: "已拒绝", en: "Declined"), incoming: false, pending: false)
        ]
        let sent = CheinCopy(zh: "已发送", en: "Sent")
        let system = CheinCopy(zh: "系统", en: "System")
        let inviteTag = CheinCopy(zh: "邀请", en: "Invite")
        let rows: [L06InboxRow] = [
            row("n1", title: CheinCopy(zh: "阿柚 赞了你的帖文", en: "Ayou liked your post"), subtitle: CheinCopy(zh: "外滩夜行：第三个线索在老码头", en: "Bund Night Walk: the third clue is at Old Dock"), time: CheinCopy(zh: "2 分钟前", en: "2 min ago"), dot: true, fresh: true, person: "you", badge: "heart.fill", tint: CheinColor.sealInk, open: .note(page: "post-detail", person: "you")),
            row("n2", title: CheinCopy(zh: "林野 评论了你的帖文", en: "Lin Ye commented on your post"), subtitle: CheinCopy(zh: "「第三个线索我也找到了！老码头那家咖啡店门口。」", en: "\"I found the third clue too! In front of the coffee shop at Old Dock.\""), time: CheinCopy(zh: "18 分钟前", en: "18 min ago"), dot: true, fresh: true, person: "lin", badge: "bubble.left.fill", tint: CheinColor.accent, open: .note(page: "post-detail", person: "lin")),
            row("you", title: L06People.name("you"), subtitle: CheinCopy(zh: "[位置] 四行仓库", en: "[Location] Four Banks Warehouse"), time: CheinCopy(zh: "21:04", en: "21:04"), count: 2, fresh: true, person: "you", open: .direct("you")),
            row("n9", title: CheinCopy(zh: "群主 在 #闲聊 提到了你", en: "The owner mentioned you in #chat"), subtitle: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight @Explorer remember to bring last time's clear card"), time: CheinCopy(zh: "21:03", en: "21:03"), dot: true, fresh: true, person: "host", badge: "at", tint: CheinColor.accent, open: .note(page: "channel-chat", person: "host")),
            row("s1", title: L06People.name("you"), subtitle: CheinCopy(zh: "组队邀请 · 苏州河胶片计划 · 周六 14:00", en: "Team invite · Suzhou Creek Film Project · Sat 14:00"), time: CheinCopy(zh: "20:48", en: "20:48"), tag: sent, trailing: CheinCopy(zh: "已读", en: "Read"), person: "you", badge: "paperplane.fill", tint: CheinColor.secondaryFill, open: .sent(peer: "you", mode: .read)),
            row("n3", title: CheinCopy(zh: "外滩夜行 明晚 19:30 开始", en: "Bund Night Walk starts tomorrow at 19:30"), subtitle: CheinCopy(zh: "请提前 15 分钟到老码头集合，电子票已在票夹里。", en: "Meet at Old Dock 15 minutes early. Your e-ticket is in your wallet."), time: CheinCopy(zh: "20:28", en: "20:28"), tag: system, dot: true, fresh: true, person: "sys", symbol: "ticket.fill", tint: CheinColor.success, open: .note(page: "ticket-detail", person: nil)),
            row("s2", title: L06People.name("lin"), subtitle: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部 · 48 小时内有效", en: "Server invite · Bund Night Walk Club · valid for 48 hours"), time: CheinCopy(zh: "15:10", en: "15:10"), tag: sent, trailing: CheinCopy(zh: "待接受", en: "Awaiting reply"), person: "lin", badge: "paperplane.fill", tint: CheinColor.secondaryFill, open: .sent(peer: "lin", mode: .pending)),
            row("iv1", title: invites[0].from, subtitle: CheinCopy(zh: "邀请你合作 · 外滩夜行", en: "invited you to collaborate · Bund Night Walk"), time: CheinCopy(zh: "14:30", en: "14:30"), tag: inviteTag, trailing: invites[0].status, fresh: true, person: "c1", mark: "外", badge: "person.2.fill", tint: CheinColor.warning, open: .invite),
            row("sys", title: L06People.name("sys"), subtitle: CheinCopy(zh: "[系统卡片] 报名成功", en: "[System card] You're in"), time: CheinCopy(zh: "10:02", en: "10:02"), count: 2, fresh: true, person: "sys", symbol: "bell.fill", tint: CheinColor.surface, open: .direct("sys")),
            row("lin", title: L06People.name("lin"), subtitle: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "昨天", en: "Yesterday"), person: "lin", open: .direct("lin")),
            row("n10", title: CheinCopy(zh: "退款已到账 ¥68", en: "Refund of ¥68 received"), subtitle: CheinCopy(zh: "苏州河胶片计划 · 已原路退回微信支付", en: "Suzhou Creek Film Project · Refunded to WeChat Pay"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: system, person: "sys", symbol: "bag.fill", tint: CheinColor.warning, open: .note(page: "order-list", person: nil)),
            row("n4", title: CheinCopy(zh: "小北 关注了你", en: "Xiao Bei followed you"), subtitle: CheinCopy(zh: "来自 苏州河摄影社", en: "From Suzhou Creek Photo Club"), time: CheinCopy(zh: "昨天", en: "Yesterday"), person: "bei", badge: "person.fill.badge.plus", tint: CheinColor.accent, open: .note(page: "friend-profile", person: "bei")),
            row("n5", title: CheinCopy(zh: "外滩夜行俱乐部 通过了你的加入申请", en: "Bund Night Walk Club approved your join request"), subtitle: CheinCopy(zh: "现在可以在频道里和成员聊天、报名近期团了。", en: "You can now chat with members and sign up for upcoming groups in the channel."), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: system, person: "sys", symbol: "person.2.fill", tint: CheinColor.success, open: .note(page: "club-detail", person: nil)),
            row("s3", title: L06People.name("bei"), subtitle: CheinCopy(zh: "杭州的路线我整理好了，发你看看", en: "I've put together the Hangzhou route, sending it over"), time: CheinCopy(zh: "周三", en: "Wed"), tag: sent, trailing: CheinCopy(zh: "发送失败", en: "Not sent"), person: "bei", badge: "paperplane.fill", tint: CheinColor.secondaryFill, open: .sent(peer: "bei", mode: .failed)),
            row("n7", title: CheinCopy(zh: "商家入驻申请 审核中", en: "Merchant application Under review"), subtitle: CheinCopy(zh: "河畔咖啡 · 资料初审预计 1–3 个工作日。", en: "Riverside Cafe · Initial review takes 1-3 business days."), time: CheinCopy(zh: "周二", en: "Tue"), tag: system, person: "sys", symbol: "storefront.fill", tint: CheinColor.secondaryFill, open: .note(page: "merchant-intro", person: nil)),
            row("bei", title: L06People.name("bei"), subtitle: CheinCopy(zh: "[语音]", en: "[Voice]"), time: CheinCopy(zh: "周二", en: "Tue"), count: 4, fresh: true, muted: true, person: "bei", open: .direct("bei")),
            row("n6", title: CheinCopy(zh: "圣诞颂歌 · 城市夜游 即将开放报名", en: "Christmas Carol · City night walk opens for sign-up soon"), subtitle: CheinCopy(zh: "12月15日 10:00 开放报名，先收藏不错过。", en: "Signup opens Dec 15 at 10:00. Save it so you don't miss it."), time: CheinCopy(zh: "周一", en: "Mon"), tag: system, person: "sys", symbol: "calendar", tint: CheinColor.sealInk, open: .note(page: "activity-list", person: nil)),
            row("hub", title: CheinCopy(zh: "城瘾官方", en: "Chein Official"), subtitle: CheinCopy(zh: "[路线] 高温末日逃生", en: "[Route] Heatwave Escape"), time: CheinCopy(zh: "周一", en: "Mon"), tag: CheinCopy(zh: "官方", en: "Official"), count: 1, fresh: true, person: "hub", open: .direct("hub")),
            row("iv2", title: invites[1].from, subtitle: CheinCopy(zh: "合作邀请 · 苏州河胶片计划", en: "Collaboration invite · Suzhou Creek Film Project"), time: CheinCopy(zh: "周日", en: "Sun"), tag: sent, trailing: invites[1].status, person: "c2", mark: "苏", badge: "paperplane.fill", tint: CheinColor.secondaryFill, open: .invite),
            row("iv3", title: invites[2].from, subtitle: CheinCopy(zh: "合作邀请 · 街头寻味猎人", en: "Collaboration invite · Street Food Hunter"), time: CheinCopy(zh: "11月30日", en: "Nov 30"), tag: sent, trailing: invites[2].status, person: "c3", mark: "寻", badge: "paperplane.fill", tint: CheinColor.secondaryFill, open: .invite)
        ]
        return (rows, invites)
    }
}

private struct InviteID: Identifiable {
    let id: String
}

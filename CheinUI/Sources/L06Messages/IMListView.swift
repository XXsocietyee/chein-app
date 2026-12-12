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

private enum L06InboxOpen {
    case direct(String)
    case room(String)
    case profile(String)
    case page(String)
    case invite(String)
    case sentPending(String)
    case sentFailed(String)
}

private struct L06InboxRow: Identifiable {
    let id: String
    var title: CheinCopy
    var subtitle: CheinCopy
    var time: CheinCopy
    var tag: CheinCopy?
    var trailing: CheinCopy?
    var unread: Bool
    var muted: Bool
    var person: String
    var symbol: String?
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
                    L06Banner(text: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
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
        return L06SwipeRow(buttons: actions, onFullSwipe: { actions.last?.run() }) {
            Button {
                open(row)
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    ZStack(alignment: .bottomTrailing) {
                        L06Avatar(id: row.person, systemImage: row.symbol)
                        if row.symbol != nil, row.person != "sys" {
                            Circle().fill(CheinColor.warning)
                                .frame(width: CheinRadius.s, height: CheinRadius.s)
                        }
                    }
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                            L06Label(row.title, weight: .semibold)
                            if let tag = row.tag {
                                L06Label(tag, style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                            }
                            if row.muted {
                                Image(systemName: "bell.slash")
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .accessibilityLabel(Text(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on").text(lang)))
                            }
                            Spacer(minLength: CheinRadius.xs)
                            L06Label(row.time, style: .caption, color: CheinColor.textTertiary)
                        }
                        HStack(alignment: .center, spacing: CheinRadius.xs) {
                            L06Label(row.subtitle, style: .footnote, color: row.unread ? CheinColor.textSecondary : CheinColor.textTertiary)
                            Spacer(minLength: CheinRadius.xs)
                            if row.unread {
                                Circle().fill(row.muted ? CheinColor.secondaryFill : CheinColor.accent)
                                    .frame(width: CheinRadius.s, height: CheinRadius.s)
                                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
                            } else if let trailing = row.trailing {
                                L06Label(trailing, style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs)
                .frame(minHeight: CheinSpace.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .onLongPressGesture { menu(for: row) }
        .padding(.horizontal, CheinRadius.xs)
    }

    private func swipeActions(_ row: L06InboxRow) -> [L06SwipeButton] {
        switch row.open {
        case .invite:
            if invite(row.id)?.pending == true {
                return [
                    L06SwipeButton(title: CheinCopy(zh: "拒绝", en: "Decline"), tint: CheinColor.secondaryFill) { answer(row.id, ok: false) },
                    L06SwipeButton(title: CheinCopy(zh: "接受", en: "Accept"), tint: CheinColor.success) { answer(row.id, ok: true) }
                ]
            }
            return [deleteButton(row)]
        case .sentPending:
            return [
                L06SwipeButton(title: CheinCopy(zh: "撤回", en: "Withdraw"), tint: CheinColor.warning) { recall(row.id) },
                deleteButton(row)
            ]
        case .sentFailed:
            return [
                L06SwipeButton(title: CheinCopy(zh: "重发", en: "Resend"), tint: CheinColor.success) { resend(row.id) },
                deleteButton(row)
            ]
        default:
            return [
                L06SwipeButton(title: CheinCopy(zh: "标已读", en: "Mark read"), tint: CheinColor.success) { markRead(row.id) },
                L06SwipeButton(title: CheinCopy(zh: row.muted ? "恢复提醒" : "免打扰", en: row.muted ? "Restore reminders" : "Do not disturb"), tint: CheinColor.secondaryFill) { toggleMute(row.id) },
                deleteButton(row)
            ]
        }
    }

    private func deleteButton(_ row: L06InboxRow) -> L06SwipeButton {
        L06SwipeButton(title: CheinCopy(zh: "删除", en: "Delete"), tint: CheinColor.destructive) {
            hide(row.id, undo: true)
        }
    }

    private func open(_ row: L06InboxRow) {
        switch row.open {
        case .direct(let id):
            markRead(row.id, silent: true)
            session.go("im-chat", context: ["peer": id])
        case .room(let id):
            markRead(row.id, silent: true)
            session.go("channel-chat", context: ["channel": id])
        case .profile(let id):
            markRead(row.id, silent: true)
            session.go("friend-profile", context: ["person": id])
        case .page(let id):
            markRead(row.id, silent: true)
            if id == "post-detail" {
                session.go("post-detail", context: ["post": "p1"])
            } else {
                session.go(id)
            }
        case .invite:
            sheetInvite = row.id
            session.bump(.light)
        case .sentPending:
            session.showMenu(CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"), items: [
                L06MenuItem("再提醒一次", "Remind again") { session.toast("已再次提醒", "Reminder sent again") },
                L06MenuItem("撤回邀请", "Withdraw invite", destructive: true) { recall(row.id) }
            ])
        case .sentFailed:
            session.showMenu(CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"), items: [
                L06MenuItem("重新发送", "Resend") { resend(row.id) },
                L06MenuItem("打开会话", "Open conversation") { session.go("im-chat", context: ["peer": "bei"]) },
                L06MenuItem("删除", "Delete", destructive: true) { confirmDelete(row.id) }
            ])
        }
    }

    private func menu(for row: L06InboxRow) {
        var items: [L06MenuItem] = []
        switch row.open {
        case .direct:
            items = [
                L06MenuItem("打开会话", "Open conversation") { open(row) },
                L06MenuItem("标为已读", "Mark read") { markRead(row.id) },
                L06MenuItem(row.muted ? "恢复提醒" : "免打扰", row.muted ? "Restore reminders" : "Do not disturb") { toggleMute(row.id) },
                L06MenuItem("删除会话", "Delete conversation", destructive: true) { confirmDelete(row.id) }
            ]
        case .profile, .page, .room:
            items = [
                L06MenuItem("查看", "View") { open(row) },
                L06MenuItem("标为已读", "Mark read") { markRead(row.id) },
                L06MenuItem("删除", "Delete", destructive: true) { confirmDelete(row.id) }
            ]
            if case .profile(let id) = row.open {
                items.insert(L06MenuItem("查看主页", "View profile") { session.go("friend-profile", context: ["person": id]) }, at: 1)
            }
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
        case .sentPending:
            items = [
                L06MenuItem("查看", "View") { open(row) },
                L06MenuItem("撤回邀请", "Withdraw invite") { recall(row.id) },
                L06MenuItem("删除记录", "Delete record", destructive: true) { confirmDelete(row.id) }
            ]
        case .sentFailed:
            open(row)
            return
        }
        session.showMenu(row.title, items: items)
    }

    private func more() {
        session.showMenu(nil, items: [
            L06MenuItem("全部标为已读", "Mark all as read") {
                for index in rows.indices { rows[index].unread = false }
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
        rows[index].unread = false
        if !silent { session.toast("已标为已读", "Marked as read", haptic: .selection) }
    }

    private func toggleMute(_ id: String) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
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
        let title = CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?")
        let message = CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。", en: "Chat history will be removed from your device and can't be recovered.")
        if case .direct = direct {
            session.ask(title, message: message, confirm: CheinCopy(zh: "删除", en: "Delete")) { hide(id, undo: false) }
        } else {
            session.ask(CheinCopy(zh: "删除这条内容？", en: "Delete this?"), message: CheinCopy(zh: "删除后其他人将看不到它。", en: "After it's deleted, other people won't see it."), confirm: CheinCopy(zh: "删除", en: "Delete")) { hide(id, undo: false) }
        }
    }

    private func answer(_ id: String, ok: Bool) {
        guard let index = invites.firstIndex(where: { $0.id == id }) else { return }
        invites[index].pending = false
        invites[index].status = ok ? CheinCopy(zh: "已接受", en: "Accepted") : CheinCopy(zh: "已拒绝", en: "Declined")
        if let row = rows.firstIndex(where: { $0.id == id }) {
            rows[row].tag = invites[index].status
            rows[row].unread = false
        }
        session.toast(ok ? "已接受合作，主办方会收到通知" : "已拒绝邀请", ok ? "Partnership accepted; the host will be notified" : "Invite declined")
        sheetInvite = nil
    }

    private func recall(_ id: String) {
        if let row = rows.firstIndex(where: { $0.id == id }) {
            rows[row].trailing = CheinCopy(zh: "已撤回", en: "Withdrawn")
            rows[row].open = .sentPending(id)
        }
        session.toast("已撤回邀请", "Invite withdrawn")
    }

    private func resend(_ id: String) {
        if let row = rows.firstIndex(where: { $0.id == id }) {
            rows[row].trailing = CheinCopy(zh: "已送达", en: "Delivered")
            rows[row].open = .direct("bei")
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
                    L06Label(card.status, style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                    L06Label(CheinCopy(zh: card.incoming ? "来自 \(card.from.zh)" : "发给 \(card.from.zh)", en: card.incoming ? "From \(card.from.en)" : "To \(card.from.en)"), style: .footnote, color: CheinColor.textSecondary)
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

    private static func seed() -> (rows: [L06InboxRow], invites: [L06InviteCard]) {
        let invites = [
            L06InviteCard(id: "iv1", from: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), topic: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), topicID: "t1", message: CheinCopy(zh: "想邀请你作为第 3 站的 NPC，一起把这条线跑起来。", en: "I'd like you to be the NPC for stop 3 so we can get this route running together."), date: CheinCopy(zh: "12月20日 起", en: "From Dec 20"), status: CheinCopy(zh: "待确认", en: "Pending"), incoming: true, pending: true),
            L06InviteCard(id: "iv2", from: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), topic: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), topicID: "t2", message: CheinCopy(zh: "一起办一场胶片夜拍吧。", en: "Let's hold a film-photo night shoot together."), date: CheinCopy(zh: "12月27日 起", en: "From Dec 27"), status: CheinCopy(zh: "已接受", en: "Accepted"), incoming: false, pending: false),
            L06InviteCard(id: "iv3", from: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), topic: CheinCopy(zh: "街头寻味猎人", en: "Street Flavor Hunter"), topicID: "t1", message: nil, date: CheinCopy(zh: "12月2日 起", en: "From Dec 2"), status: CheinCopy(zh: "已拒绝", en: "Declined"), incoming: false, pending: false)
        ]
        let rows: [L06InboxRow] = [
            L06InboxRow(id: "you", title: L06People.name("you"), subtitle: CheinCopy(zh: "这是路线，四个镜头点都标好了", en: "Here's the route. All four shot spots are marked."), time: CheinCopy(zh: "21:04", en: "21:04"), tag: nil, trailing: nil, unread: true, muted: false, person: "you", symbol: nil, open: .direct("you")),
            L06InboxRow(id: "n1", title: CheinCopy(zh: "阿柚 赞了你的帖文", en: "Ayou liked your post"), subtitle: CheinCopy(zh: "外滩夜行：第三个线索在老码头", en: "Bund Night Walk: the third clue is at the Old Dock"), time: CheinCopy(zh: "2 分钟前", en: "2 min ago"), tag: nil, trailing: nil, unread: true, muted: false, person: "you", symbol: "heart.fill", open: .page("post-detail")),
            L06InboxRow(id: "n2", title: CheinCopy(zh: "林野 评论了你的帖文", en: "Lin Ye commented on your post"), subtitle: CheinCopy(zh: "「第三个线索我也找到了！老码头那家咖啡店门口。」", en: "“I found the third clue too — outside the café at the Old Dock.”"), time: CheinCopy(zh: "18 分钟前", en: "18 min ago"), tag: nil, trailing: nil, unread: true, muted: false, person: "lin", symbol: "bubble.left", open: .page("post-detail")),
            L06InboxRow(id: "n3", title: CheinCopy(zh: "外滩夜行 明晚 19:30 开始", en: "Bund Night Walk starts tomorrow at 19:30"), subtitle: CheinCopy(zh: "请提前 15 分钟到老码头集合，电子票已在票夹里。", en: "Arrive at the Old Dock 15 minutes early. Your ticket is in the wallet."), time: CheinCopy(zh: "1 小时前", en: "1 hour ago"), tag: CheinCopy(zh: "系统", en: "System"), trailing: nil, unread: true, muted: false, person: "sys", symbol: "ticket", open: .page("ticket-detail")),
            L06InboxRow(id: "n9", title: CheinCopy(zh: "群主 在 #闲聊 提到了你", en: "The owner mentioned you in #chat"), subtitle: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at the Old Dock tonight at 19:30. @Explorer bring last time's pass."), time: CheinCopy(zh: "21:03", en: "21:03"), tag: nil, trailing: nil, unread: true, muted: false, person: "host", symbol: "at", open: .room("c1")),
            L06InboxRow(id: "iv1", title: invites[0].from, subtitle: CheinCopy(zh: "邀请你合作 · 外滩夜行", en: "invited you to collaborate · Bund Night Walk"), time: CheinCopy(zh: "今天", en: "Today"), tag: invites[0].status, trailing: nil, unread: true, muted: false, person: "c1", symbol: "person.2", open: .invite("iv1")),
            L06InboxRow(id: "s1", title: L06People.name("you"), subtitle: CheinCopy(zh: "组队邀请 · 苏州河胶片计划 · 周六 14:00", en: "Team invite · Suzhou Creek Film Project · Sat 14:00"), time: CheinCopy(zh: "20:48", en: "20:48"), tag: CheinCopy(zh: "已发送", en: "Sent"), trailing: CheinCopy(zh: "已读", en: "Read"), unread: false, muted: false, person: "you", symbol: "paperplane", open: .direct("you")),
            L06InboxRow(id: "s2", title: L06People.name("lin"), subtitle: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部 · 48 小时内有效", en: "Server invite · Bund Night Walk Club · valid for 48 hours"), time: CheinCopy(zh: "15:10", en: "15:10"), tag: CheinCopy(zh: "已发送", en: "Sent"), trailing: CheinCopy(zh: "待接受", en: "Awaiting reply"), unread: false, muted: false, person: "lin", symbol: "paperplane", open: .sentPending("s2")),
            L06InboxRow(id: "lin", title: L06People.name("lin"), subtitle: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: nil, trailing: CheinCopy(zh: "已读", en: "Read"), unread: false, muted: false, person: "lin", symbol: nil, open: .direct("lin")),
            L06InboxRow(id: "n10", title: CheinCopy(zh: "退款已到账 ¥68", en: "Refund received ¥68"), subtitle: CheinCopy(zh: "苏州河胶片计划 · 已原路退回微信支付", en: "Suzhou Creek Film Project · returned to WeChat Pay"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: CheinCopy(zh: "系统", en: "System"), trailing: nil, unread: false, muted: false, person: "sys", symbol: "bag", open: .page("order-list")),
            L06InboxRow(id: "n4", title: CheinCopy(zh: "小北 关注了你", en: "Xiao Bei followed you"), subtitle: CheinCopy(zh: "来自 苏州河摄影社", en: "From Suzhou Creek Photo Club"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: nil, trailing: nil, unread: false, muted: false, person: "bei", symbol: "person.badge.plus", open: .profile("bei")),
            L06InboxRow(id: "n5", title: CheinCopy(zh: "外滩夜行俱乐部 通过了你的加入申请", en: "Bund Night Walk Club approved your request"), subtitle: CheinCopy(zh: "现在可以在频道里和成员聊天、报名近期团了。", en: "You can chat in the channel and join upcoming groups."), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: CheinCopy(zh: "系统", en: "System"), trailing: nil, unread: false, muted: false, person: "c1", symbol: "person.2", open: .page("club-detail")),
            L06InboxRow(id: "hub", title: CheinCopy(zh: "城瘾官方", en: "Chein Official"), subtitle: CheinCopy(zh: "[路线] 高温末日逃生", en: "[Route] Heatwave Escape"), time: CheinCopy(zh: "周一", en: "Monday"), tag: CheinCopy(zh: "官方", en: "Official"), trailing: nil, unread: true, muted: false, person: "hub", symbol: nil, open: .direct("hub")),
            L06InboxRow(id: "bei", title: L06People.name("bei"), subtitle: CheinCopy(zh: "[语音]", en: "[Voice]"), time: CheinCopy(zh: "12月8日", en: "Dec 8"), tag: nil, trailing: nil, unread: true, muted: true, person: "bei", symbol: nil, open: .direct("bei")),
            L06InboxRow(id: "s3", title: L06People.name("bei"), subtitle: CheinCopy(zh: "杭州的路线我整理好了，发你看看", en: "I put the Hangzhou route together — sending it over"), time: CheinCopy(zh: "12月9日", en: "Dec 9"), tag: CheinCopy(zh: "已发送", en: "Sent"), trailing: CheinCopy(zh: "发送失败", en: "Not sent"), unread: false, muted: false, person: "bei", symbol: "paperplane", open: .sentFailed("s3")),
            L06InboxRow(id: "iv2", title: invites[1].from, subtitle: CheinCopy(zh: "合作邀请 · 苏州河胶片计划", en: "Collaboration invite · Suzhou Creek Film Project"), time: CheinCopy(zh: "12月6日", en: "Dec 6"), tag: invites[1].status, trailing: nil, unread: false, muted: false, person: "c2", symbol: "paperplane", open: .invite("iv2")),
            L06InboxRow(id: "sys", title: L06People.name("sys"), subtitle: CheinCopy(zh: "报名成功 · 外滩夜行", en: "You're in · Bund Night Walk"), time: CheinCopy(zh: "10:02", en: "10:02"), tag: nil, trailing: nil, unread: true, muted: false, person: "sys", symbol: "bell", open: .direct("sys")),
            L06InboxRow(id: "iv3", title: invites[2].from, subtitle: CheinCopy(zh: "合作邀请 · 街头寻味猎人", en: "Collaboration invite · Street Flavor Hunter"), time: CheinCopy(zh: "11月30日", en: "Nov 30"), tag: invites[2].status, trailing: nil, unread: false, muted: false, person: "c3", symbol: "paperplane", open: .invite("iv3")),
            L06InboxRow(id: "n7", title: CheinCopy(zh: "商家入驻申请 审核中", en: "Merchant application in review"), subtitle: CheinCopy(zh: "河畔咖啡 · 资料初审预计 1–3 个工作日。", en: "Riverside Coffee · first review takes 1–3 business days."), time: CheinCopy(zh: "12月8日", en: "Dec 8"), tag: CheinCopy(zh: "系统", en: "System"), trailing: nil, unread: false, muted: false, person: "sys", symbol: "storefront", open: .page("merchant-intro")),
            L06InboxRow(id: "n6", title: CheinCopy(zh: "圣诞颂歌 · 城市夜游 即将开放报名", en: "Christmas Carol night walk opens for signup soon"), subtitle: CheinCopy(zh: "12月15日 10:00 开放报名，先收藏不错过。", en: "Signup opens Dec 15 at 10:00. Save it so you don't miss it."), time: CheinCopy(zh: "12月7日", en: "Dec 7"), tag: CheinCopy(zh: "系统", en: "System"), trailing: nil, unread: false, muted: false, person: "sys", symbol: "calendar", open: .page("activity-list"))
        ]
        return (rows, invites)
    }
}

private struct InviteID: Identifiable {
    let id: String
}

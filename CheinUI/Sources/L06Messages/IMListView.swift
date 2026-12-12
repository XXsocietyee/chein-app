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
    let time: CheinCopy
}

private struct L06ConvRow: Identifiable {
    let id: String
    let title: CheinCopy
    let preview: CheinCopy
    let time: CheinCopy
    var unread: Int
    var muted: Bool
    let official: Bool
    let person: String
    let symbol: String?
    var gone = false
}

@MainActor
struct IMListView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var tab: Int
    @State private var convs: [L06ConvRow]
    @State private var invites: [L06InviteCard]
    @State private var sheetInvite: String?
    @State private var refreshing = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _tab = State(initialValue: state == "outbox" ? 1 : 0)
        let made = Self.seed()
        _convs = State(initialValue: made.convs)
        _invites = State(initialValue: made.invites)
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "消息", en: "Messages"), settings: false, trailing: {
            HStack(spacing: CheinRadius.xs) {
                L06IconButton(systemName: "square.and.pencil", label: CheinCopy(zh: "新消息", en: "New messages")) {
                    session.go(CheinLink.to("im-new"))
                }
                L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                    more()
                }
            }
        }) {
            if phase == "signed-out" {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Image(systemName: "lock")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    L06Status(title: CheinCopy(zh: "登录后查看消息", en: "Log in to view messages"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) {
                        session.go(CheinLink.to("login"))
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    tabs
                    if phase == "loading" {
                        L06Skeleton()
                    } else if phase == "error" {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.chein(.title2))
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            L06Status(title: CheinCopy(zh: "加载失败", en: "Couldn't load"), detail: CheinCopy(zh: "消息加载失败，请重试", en: "Couldn’t load messages. Please try again."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                                phase = "normal"
                            }
                        }
                    } else if tab == 0 {
                        inbox
                    } else {
                        outbox
                    }
                }
            }
        }
        .sheet(item: Binding(get: { sheetInvite.map { InviteID(id: $0) } }, set: { sheetInvite = $0?.id })) { item in
            inviteSheet(item.id)
        }
        .accessibilityHint(Text(CheinCopy(zh: "频道与消息", en: "Channels and messages").text(lang)))
    }

    private var inboxCount: Int {
        convs.filter { !$0.gone && !$0.muted }.reduce(0) { $0 + $1.unread }
    }

    private var tabs: some View {
        HStack(spacing: CheinRadius.xs) {
            CheinChip(CheinCopy(zh: inboxCount > 0 ? "收件箱 \(inboxCount)" : "收件箱", en: inboxCount > 0 ? "Inbox \(inboxCount)" : "Inbox").text(lang), isOn: tab == 0) {
                tab = 0
                session.bump(.selection)
            }
            CheinChip(CheinCopy(zh: "发件箱", en: "Outbox").text(lang), isOn: tab == 1) {
                tab = 1
                session.bump(.selection)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var inbox: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if phase == "empty" {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Image(systemName: "bubble.left")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L06Status(title: CheinCopy(zh: "还没有消息", en: "No messages yet"), actionTitle: CheinCopy(zh: "去发现找人", en: "Find people in Discover")) {
                            session.go(CheinLink.to("clubs"))
                        }
                    }
                } else {
                    if phase == "refresh-error" {
                        L06Banner(text: CheinCopy(zh: "没刷新成功，显示的是之前的消息", en: "Refresh failed. Showing earlier messages"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), action: refresh)
                    }
                    if phase == "offline" {
                        L06Banner(text: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    }
                    if refreshing {
                        L06Banner(text: CheinCopy(zh: "正在刷新消息", en: "Refreshing messages"))
                    }
                    ForEach(invites.filter(\.incoming)) { card in
                        inviteRow(card)
                    }
                    ForEach(convs.filter { !$0.gone }) { row in
                        convRow(row)
                    }
                    L06Label(CheinCopy(zh: "左滑会话可标已读、免打扰或删除", en: "Swipe a chat left to mark read, mute, or delete"), style: .footnote, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var outbox: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if phase == "empty" {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Image(systemName: "tray")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L06Status(title: CheinCopy(zh: "还没有发出的邀请", en: "No invites sent yet"))
                    }
                } else {
                    ForEach(invites.filter { !$0.incoming }) { card in
                        inviteRow(card)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func inviteRow(_ card: L06InviteCard) -> some View {
        Button {
            sheetInvite = card.id
            session.bump(.light)
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                ZStack {
                    Circle().fill(CheinColor.secondaryFill)
                    Image(systemName: "person.2")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                        L06Label(card.from, weight: .semibold)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L06Label(card.status, style: .caption, weight: .semibold, color: statusColor(card.status))
                        L06Label(card.time, style: .caption, color: CheinColor.textTertiary)
                    }
                    L06Label(CheinCopy(zh: card.incoming ? "邀请你合作 · \(card.topic.zh)" : "你发出的邀请 · \(card.topic.zh)", en: card.incoming ? "invited you to collaborate · \(card.topic.en)" : "Invitations you sent · \(card.topic.en)"), style: .footnote, color: CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(CheinCopy(zh: "合作邀请：\(card.from.zh)，\(card.status.zh)", en: "Collaboration invite: \(card.from.en), \(card.status.en)").text(lang)))
    }

    private func convRow(_ row: L06ConvRow) -> some View {
        L06SwipeRow(buttons: swipe(row), onFullSwipe: { hide(row.id) }) {
            Button {
                session.go(CheinLink.to("im-chat"), context: ["peer": row.person])
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    if let symbol = row.symbol {
                        ZStack {
                            Circle().fill(CheinColor.surface)
                            Image(systemName: symbol)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    } else {
                        L06Avatar(id: row.person)
                    }
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                            L06Label(row.title, weight: .semibold)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if row.official {
                                L06Label(CheinCopy(zh: "官方", en: "Official"), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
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
                            L06Label(row.preview, style: .footnote, color: CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if row.unread > 0 {
                                Text("\(row.unread)")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .padding(.horizontal, CheinRadius.xs)
                                    .frame(minWidth: CheinRadius.m, minHeight: CheinRadius.m)
                                    .background(row.muted ? CheinColor.secondaryFill : CheinColor.accent, in: Capsule())
                                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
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
            .accessibilityLabel(Text(CheinCopy(zh: "打开\(row.title.zh)的会话", en: "Open \(row.title.en)’s chat").text(lang)))
        }
        .onLongPressGesture { confirmHide(row) }
        .padding(.horizontal, CheinRadius.xs)
    }

    private func swipe(_ row: L06ConvRow) -> [L06SwipeButton] {
        [
            L06SwipeButton(title: CheinCopy(zh: "标已读", en: "Mark read"), tint: CheinColor.accent, systemImage: "checkmark", label: CheinCopy(zh: "标记会话为已读", en: "Mark conversation as read")) { markRead(row.id) },
            L06SwipeButton(title: CheinCopy(zh: row.muted ? "恢复提醒" : "免打扰", en: row.muted ? "Restore reminders" : "Do not disturb"), tint: CheinColor.secondaryFill, systemImage: row.muted ? "bell" : "bell.slash", label: CheinCopy(zh: row.muted ? "恢复会话提醒" : "开启会话免打扰", en: row.muted ? "Restore chat alerts" : "Mute this chat")) { toggleMute(row.id) },
            L06SwipeButton(title: CheinCopy(zh: "删除", en: "Delete"), tint: CheinColor.destructive, systemImage: "trash", label: CheinCopy(zh: "删除会话", en: "Delete conversation")) { hide(row.id) }
        ]
    }

    private func statusColor(_ status: CheinCopy) -> Color {
        switch status.zh {
        case "待确认": CheinColor.warning
        case "已接受": CheinColor.success
        case "已拒绝": CheinColor.destructive
        default: CheinColor.textSecondary
        }
    }

    private func more() {
        session.showMenu(nil, items: [
            L06MenuItem("全部标为已读", "Mark all as read") {
                for index in convs.indices { convs[index].unread = 0 }
                session.toast("已全部标为已读", "All marked as read")
            },
            L06MenuItem("刷新", "Refresh") { refresh() },
            L06MenuItem("消息通知设置", "Message notification settings") { session.go(CheinLink.to("settings")) },
            L06MenuItem("我的举报", "My reports") { session.go(CheinLink.to("report-list")) }
        ])
    }

    private func refresh() {
        if phase == "signed-out" || phase == "loading" || phase == "error" || phase == "empty" {
            phase = "normal"
            return
        }
        if phase == "refresh-error" || phase == "offline" { phase = "normal" }
        refreshing = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            refreshing = false
            session.toast("已是最新", "Up to date")
        }
    }

    private func markRead(_ id: String) {
        guard let index = convs.firstIndex(where: { $0.id == id }) else { return }
        convs[index].unread = 0
        session.toast("已标为已读", "Marked as read", haptic: .selection)
    }

    private func toggleMute(_ id: String) {
        guard let index = convs.firstIndex(where: { $0.id == id }) else { return }
        convs[index].muted.toggle()
        session.toast(convs[index].muted ? "已开启免打扰" : "已关闭免打扰", convs[index].muted ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
    }

    private func confirmHide(_ row: L06ConvRow) {
        session.ask(
            CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?"),
            message: CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。", en: "Chat history will be removed from your device and can't be recovered."),
            confirm: CheinCopy(zh: "删除", en: "Delete")
        ) {
            guard let index = convs.firstIndex(where: { $0.id == row.id }) else { return }
            convs[index].gone = true
            session.toast("已删除", "Deleted", haptic: .medium)
        }
    }

    private func hide(_ id: String) {
        guard let index = convs.firstIndex(where: { $0.id == id }) else { return }
        convs[index].gone = true
        session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
            if let index = convs.firstIndex(where: { $0.id == id }) { convs[index].gone = false }
        }
    }

    private func answer(_ id: String, ok: Bool) {
        guard let index = invites.firstIndex(where: { $0.id == id }), invites[index].incoming else { return }
        invites[index].pending = false
        invites[index].status = ok ? CheinCopy(zh: "已接受", en: "Accepted") : CheinCopy(zh: "已拒绝", en: "Declined")
        session.toast(ok ? "已接受合作，主办方会收到通知" : "已拒绝邀请", ok ? "Partnership accepted; the host will be notified" : "Invite declined")
        sheetInvite = nil
    }

    @ViewBuilder
    private func inviteSheet(_ id: String) -> some View {
        if let card = invites.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    CheinGlassClose { sheetInvite = nil }
                    Spacer()
                    L06Label(CheinCopy(zh: "合作邀请", en: "Collaboration invite"), style: .title3, weight: .bold)
                    Spacer()
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                HStack(spacing: CheinRadius.xs) {
                    L06Label(card.status, style: .caption, weight: .semibold, color: statusColor(card.status))
                    L06Label(CheinCopy(zh: card.incoming ? "来自 \(card.from.zh)" : "发给 \(card.from.zh)", en: card.incoming ? "From \(card.from.en)" : "Send to \(card.from.en)"), style: .footnote, color: CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button {
                    sheetInvite = nil
                    session.go(CheinLink.to("topic-detail"), context: ["topic": card.topicID])
                } label: {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L06Label(CheinCopy(zh: "\(card.date.zh) 起", en: "From \(card.date.en)"), style: .footnote, color: CheinColor.textSecondary)
                        L06Label(card.topic, style: .title3, weight: .bold)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "查看主题 \(card.topic.zh)", en: "View theme \(card.topic.en)").text(lang)))
                if let message = card.message {
                    L06Label(message, style: .body, color: CheinColor.textSecondary)
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                } else {
                    L06Label(CheinCopy(zh: "分成 7:3 · 承接第 3 站 · 有效期 48 小时", en: "Split 7:3 · Continues from stop 3 · Valid for 48 hours"), style: .footnote, color: CheinColor.textTertiary)
                }
                if card.incoming && card.pending {
                    HStack(spacing: CheinRadius.s) {
                        CheinButton(CheinCopy(zh: "拒绝", en: "Decline").text(lang), kind: .secondary, haptic: .warning) { answer(id, ok: false) }
                        CheinButton(CheinCopy(zh: "接受合作", en: "Accept collaboration").text(lang), haptic: .success) { answer(id, ok: true) }
                    }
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

    private static func seed() -> (convs: [L06ConvRow], invites: [L06InviteCard]) {
        let invites = [
            L06InviteCard(id: "iv1", from: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), topic: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), topicID: "t1", message: CheinCopy(zh: "想邀请你作为第 3 站的 NPC，一起把这条线跑起来。", en: "I'd like you to be the NPC for stop 3 so we can get this route running together."), date: CheinCopy(zh: "12月20日", en: "Dec 20"), status: CheinCopy(zh: "待确认", en: "Pending"), incoming: true, pending: true, time: CheinCopy(zh: "今天", en: "Today")),
            L06InviteCard(id: "iv2", from: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), topic: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), topicID: "t2", message: CheinCopy(zh: "一起办一场胶片夜拍吧。", en: "Let's hold a film-photo night shoot together."), date: CheinCopy(zh: "12月27日", en: "Dec 27"), status: CheinCopy(zh: "已接受", en: "Accepted"), incoming: false, pending: false, time: CheinCopy(zh: "12月6日", en: "Dec 6")),
            L06InviteCard(id: "iv3", from: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), topic: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), topicID: "t1", message: nil, date: CheinCopy(zh: "12月2日", en: "Dec 2"), status: CheinCopy(zh: "已拒绝", en: "Declined"), incoming: false, pending: false, time: CheinCopy(zh: "11月30日", en: "Nov 30"))
        ]
        let convs = [
            L06ConvRow(id: "sys", title: CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), preview: CheinCopy(zh: "[系统卡片] 报名成功", en: "[System card] You're in"), time: CheinCopy(zh: "10:02", en: "10:02"), unread: 2, muted: false, official: false, person: "sys", symbol: "bell"),
            L06ConvRow(id: "you", title: L06People.name("you"), preview: CheinCopy(zh: "[位置] 四行仓库", en: "[Location] Four Banks Warehouse"), time: CheinCopy(zh: "21:04", en: "21:04"), unread: 2, muted: false, official: false, person: "you", symbol: nil),
            L06ConvRow(id: "lin", title: L06People.name("lin"), preview: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "昨天", en: "Yesterday"), unread: 0, muted: false, official: false, person: "lin", symbol: nil),
            L06ConvRow(id: "hubdm", title: CheinCopy(zh: "城瘾官方", en: "Chein Official"), preview: CheinCopy(zh: "[路线] 高温末日逃生", en: "[Route] Heatwave Escape"), time: CheinCopy(zh: "周一", en: "Monday"), unread: 1, muted: false, official: true, person: "hub", symbol: nil),
            L06ConvRow(id: "bei", title: L06People.name("bei"), preview: CheinCopy(zh: "[语音]", en: "[Voice]"), time: CheinCopy(zh: "12月8日", en: "Dec 8"), unread: 4, muted: true, official: false, person: "bei", symbol: nil)
        ]
        return (convs, invites)
    }
}

private struct InviteID: Identifiable {
    let id: String
}

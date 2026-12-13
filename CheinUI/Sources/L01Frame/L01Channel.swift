import CheinDesign
import Combine
import SwiftUI

struct ChannelRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if state == "signed-out" {
                L01SignedOut(detail: CheinCopy(zh: "登录后查看俱乐部服务器、频道和消息", en: "Sign in to see your club servers, channels and messages"))
                    .padding(.top, CheinSpace.rowHeight)
            } else if state == "loading" {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    L01Skeleton(rows: 5).frame(width: CheinSpace.rowHeight)
                    L01Skeleton(rows: 6)
                }
                .padding(.top, CheinSpace.side)
            } else {
                VStack(spacing: 0) {
                    if session.channelFromClub {
                        Button { session.open("clubs") } label: {
                            HStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: "chevron.left")
                                L01Text(CheinCopy(zh: "俱乐部", en: "Club"))
                                    .font(.chein(.body, weight: .semibold))
                            }
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang)))
                    }
                    HStack(alignment: .top, spacing: 0) {
                        rail
                        panel
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var rail: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                railButton(mark: "", system: "bubble.left.and.bubble.right", label: dmA11y, selected: session.channelServer == "dm", badge: dmUnread) {
                    session.channelServer = "dm"
                }
                Capsule().fill(CheinColor.secondaryFill).frame(width: CheinSpace.cta, height: 2)
                if state != "empty" {
                    ForEach(session.visibleServers) { server in
                        let muted = session.mutedServers.contains(server.id)
                        railButton(mark: server.mark, system: nil, label: serverA11y(server, muted: muted), selected: session.channelServer == server.id, badge: muted ? server.mention : max(server.mention, 0), unread: !muted && server.unread > 0 && server.mention == 0) {
                            session.channelServer = server.id
                        }
                    }
                }
                railButton(mark: "", system: "plus", label: CheinCopy(zh: "创建或加入服务器", en: "Create or join a server"), selected: false, badge: 0) {
                    session.open("dc-server-create")
                }
                railButton(mark: "", system: "safari", label: CheinCopy(zh: "发现俱乐部", en: "Discover clubs"), selected: false, badge: 0) {
                    session.open("clubs")
                }
            }
            .padding(.vertical, CheinSpace.side)
        }
        .frame(width: CheinSpace.rowHeight + CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "服务器", en: "Server").text(lang)))
    }

    private var dmA11y: CheinCopy {
        CheinCopy(zh: "消息，10 条未读", en: "Messages, 10 unread")
    }

    private func serverA11y(_ server: L01Fixtures.Server, muted: Bool) -> CheinCopy {
        if server.id == "c1" {
            return CheinCopy(zh: "外滩夜行俱乐部，2 条提及", en: "Bund Night Walk Club, 2 mentions")
        }
        if server.id == "c3" {
            return CheinCopy(zh: "圣诞颂歌 · 城市夜游，有未读", en: "Christmas Carol · City night walk, Unread")
        }
        if server.mention > 0 {
            return CheinCopy(zh: "\(server.name.zh)，\(server.mention) 条提及", en: "\(server.name.en), \(server.mention) mentions")
        }
        if !muted, server.unread > 0 {
            return CheinCopy(zh: "\(server.name.zh)，有未读", en: "\(server.name.en), Unread")
        }
        return server.name
    }

    private var dmUnread: Int {
        max(0, 10 - session.readInbox.count - session.hiddenInbox.count)
    }

    private func railButton(mark: String, system: String?, label: CheinCopy, selected: Bool, badge: Int, unread: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let system {
                        Image(systemName: system).font(.chein(.body, weight: .semibold))
                    } else {
                        Text(mark).font(.chein(.body, weight: .bold))
                    }
                }
                .foregroundStyle(selected && system != nil ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(selected && system != nil ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(selected ? CheinRadius.s : CheinRadius.m))
                if badge > 0 {
                    Text("\(badge)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinRadius.l, minHeight: CheinRadius.l)
                        .background(CheinColor.destructive, in: Capsule())
                } else if unread {
                    Circle().fill(CheinColor.textPrimary).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    @ViewBuilder
    private var panel: some View {
        if state == "empty" && session.channelServer != "dm" {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01Empty(
                    title: CheinCopy(zh: "还没有加入任何服务器", en: "You haven't joined any server yet"),
                    detail: CheinCopy(zh: "每个俱乐部都是一个服务器，加入后频道会出现在左侧", en: "Every club is a server. After joining, its channels appear on the left"),
                    actionTitle: CheinCopy(zh: "去发现俱乐部", en: "Discover clubs")
                ) { session.open("clubs") }
                L01Button(title: CheinCopy(zh: "创建频道", en: "Create channel"), kind: .secondary) { session.open("channel-create") }
                    .padding(.horizontal, CheinSpace.side)
            }
        } else if session.channelServer == "dm" {
            dmPanel
        } else if let server = session.server(id: session.channelServer) {
            serverPanel(server)
        }
    }

    private var dmPanel: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if state == "offline" {
                    L01Banner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection. Showing cached content"), symbol: "wifi.slash")
                        .padding(.horizontal, CheinSpace.side)
                }
                HStack {
                    L01Text(CheinCopy(zh: "消息", en: "Messages"))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "square.and.pencil", label: CheinCopy(zh: "新消息", en: "New messages")) { session.open("im-new") }
                    L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                        session.menu = L01Menu(items: [
                            L01MenuItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all read")) {
                                session.readInbox = Set(L01Fixtures.inbox.map(\.id))
                                session.toast(CheinCopy(zh: "已全部标为已读", en: "Marked all as read"))
                            },
                            L01MenuItem(title: CheinCopy(zh: "消息通知设置", en: "Message notification settings")) { session.open("notify-settings") },
                            L01MenuItem(title: CheinCopy(zh: "私信与帖文隐私", en: "DM and post privacy")) { session.open("social-privacy") },
                            L01MenuItem(title: CheinCopy(zh: "黑名单", en: "Blocked list")) { session.open("blocked-users") },
                            L01MenuItem(title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open("report-list") }
                        ])
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                CheinField(CheinCopy(zh: "搜索消息、通知和联系人", en: "Search messages, notifications and people").text(lang), text: $session.channelQuery)
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索消息", en: "Search messages").text(lang)))
                    .padding(.horizontal, CheinSpace.side)
                let rows = filteredInbox
                if rows.isEmpty && !session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    L01Empty(title: CheinCopy(zh: "没有找到相关消息", en: "No matching messages found"), detail: CheinCopy(zh: "换个关键词试试", en: "Try a different keyword"))
                } else if rows.isEmpty {
                    L01Empty(
                        title: CheinCopy(zh: "还没有消息", en: "No messages yet"),
                        detail: CheinCopy(zh: "私信、通知、互动和你发出的邀请都会出现在这里", en: "DMs, notifications, interactions, and invites you sent show up here")
                    )
                }
                ForEach(rows) { row in
                    inboxRow(row)
                }
                if !rows.isEmpty {
                    L01Text(CheinCopy(zh: "左滑一行可标已读、免打扰或删除，长按查看更多操作", en: "Swipe a row left to mark read, mute or delete. Long-press for more."))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "消息", en: "Messages").text(lang)))
    }

    private var filteredInbox: [L01Fixtures.InboxItem] {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return L01Fixtures.inbox.filter { row in
            guard !session.hiddenInbox.contains(row.id) else { return false }
            guard !query.isEmpty else { return true }
            return [row.title.zh, row.title.en, row.body.zh, row.body.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
    }

    private func inboxRow(_ row: L01Fixtures.InboxItem) -> some View {
        L01Hold(make: { inboxHoldMenu(row) }) {
            L01RowSwipe(
                actions: row.actions,
                onAction: { inboxAct(row, $0) },
                onDelete: { swipeDelete(row) }
            ) {
                Button { session.consumeTap { openInbox(row) } } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        Text(String(row.title.zh.prefix(1)))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: CheinSpace.cardGap) {
                                L01Text(row.title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                                if let tag = row.tag {
                                    L01Text(tag).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                L01Text(row.time).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            }
                            HStack(spacing: CheinSpace.cardGap) {
                                L01Text(row.body).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                if let topic = inviteTopic(row.id) {
                                    L01Text(topic).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                if let status = row.status {
                                    L01Text(status).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L01PressStyle())
                .accessibilityLabel(Text(row.title.text(lang)))
            }
        }
    }

    private func openInbox(_ row: L01Fixtures.InboxItem) {
        session.readInbox.insert(row.id)
        if row.kind == "invite" || row.kind == "outvite" {
            session.presentSheet(.collab)
            return
        }
        if row.id == "s3" {
            session.menu = L01Menu(
                title: CheinCopy(zh: "这条消息没有发送成功", en: "This message didn't send"),
                items: [
                    L01MenuItem(title: CheinCopy(zh: "重新发送", en: "Send again")) { session.toast(CheinCopy(zh: "已重新发送", en: "Sent again")) },
                    L01MenuItem(title: CheinCopy(zh: "打开会话", en: "Open chat")) { session.open("im-chat") },
                    L01MenuItem(title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { hideInbox(row.id) }
                ]
            )
            return
        }
        if row.id == "s2" {
            session.menu = L01Menu(
                title: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"),
                message: CheinCopy(zh: "林野还没有接受，邀请 48 小时内有效。", en: "Lin Ye hasn't accepted yet. The invite is valid for 48 hours."),
                items: [
                    L01MenuItem(title: CheinCopy(zh: "再提醒一次", en: "Remind again")) { session.toast(CheinCopy(zh: "已再次提醒", en: "Reminded again")) },
                    L01MenuItem(title: CheinCopy(zh: "撤回邀请", en: "Withdraw invite"), destructive: true) { hideInbox(row.id) }
                ]
            )
            return
        }
        session.open(row.page)
    }

    private func swipeDelete(_ row: L01Fixtures.InboxItem) {
        session.hiddenInbox.insert(row.id)
        session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
            session.hiddenInbox.remove(row.id)
        }
    }

    private func inboxHoldMenu(_ row: L01Fixtures.InboxItem) -> L01Menu {
        var items: [L01MenuItem] = []
        func add(_ title: CheinCopy, destructive: Bool = false, _ run: @escaping () -> Void) {
            items.append(L01MenuItem(title: title, destructive: destructive, action: run))
        }
        switch row.kind {
        case "conv":
            let muted = row.tag?.zh == "已开启免打扰"
            add(CheinCopy(zh: "打开会话", en: "Open conversation")) { openInbox(row) }
            add(CheinCopy(zh: "标为已读", en: "Mark as read")) { inboxAct(row, CheinCopy(zh: "标已读", en: "Mark read")) }
            add(muted ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Mute")) {
                inboxAct(row, muted ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Mute"))
            }
            add(CheinCopy(zh: "删除会话", en: "Delete conversation"), destructive: true) {
                inboxAct(row, CheinCopy(zh: "删除会话", en: "Delete conversation"))
            }
        case "note":
            add(CheinCopy(zh: "查看", en: "View")) { openInbox(row) }
            add(CheinCopy(zh: "标为已读", en: "Mark as read")) { inboxAct(row, CheinCopy(zh: "标已读", en: "Mark read")) }
            if row.tag?.zh != "系统" {
                add(CheinCopy(zh: "查看主页", en: "View profile")) { session.open("friend-profile") }
            }
            add(CheinCopy(zh: "删除", en: "Delete"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除", en: "Delete")) }
        case "invite":
            add(CheinCopy(zh: "查看邀请", en: "View invite")) { openInbox(row) }
            if row.status?.zh == "待确认" {
                add(CheinCopy(zh: "接受合作", en: "Accept collaboration")) { inboxAct(row, CheinCopy(zh: "接受合作", en: "Accept collaboration")) }
                add(CheinCopy(zh: "拒绝", en: "Decline"), destructive: true) { inboxAct(row, CheinCopy(zh: "拒绝", en: "Decline")) }
            } else {
                add(CheinCopy(zh: "删除", en: "Delete"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除", en: "Delete")) }
            }
        case "outvite":
            add(CheinCopy(zh: "查看邀请", en: "View invite")) { openInbox(row) }
            add(CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除记录", en: "Delete record")) }
        default:
            add(CheinCopy(zh: "查看", en: "View")) { openInbox(row) }
            if row.status?.zh == "待接受" {
                add(CheinCopy(zh: "撤回邀请", en: "Withdraw invite"), destructive: true) { inboxAct(row, CheinCopy(zh: "撤回邀请", en: "Withdraw invite")) }
            }
            if row.status?.zh == "发送失败" {
                add(CheinCopy(zh: "重新发送", en: "Resend")) { inboxAct(row, CheinCopy(zh: "重新发送", en: "Resend")) }
            }
            add(CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除记录", en: "Delete record")) }
        }
        return L01Menu(title: row.title, items: items)
    }

    private func inboxAct(_ row: L01Fixtures.InboxItem, _ title: CheinCopy) {
        switch title.zh {
        case "标已读", "标为已读":
            session.readInbox.insert(row.id)
            session.toast(CheinCopy(zh: "已标为已读", en: "Marked as read"))
        case "免打扰":
            session.toast(CheinCopy(zh: "已开启免打扰", en: "Muted"))
        case "恢复提醒":
            session.toast(CheinCopy(zh: "已关闭免打扰", en: "Unmuted"))
        case "删除", "删除会话", "删除记录":
            if row.kind == "conv" || title.zh == "删除会话" {
                session.askConfirm(L01Ask(
                    title: CheinCopy(zh: "删除这个会话？", en: "Delete this chat?"),
                    message: CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。", en: "Chat history will be removed from this device and can't be restored."),
                    confirm: CheinCopy(zh: "删除", en: "Delete"),
                    destructive: true,
                    action: {
                        session.hiddenInbox.insert(row.id)
                        session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
                    }
                ))
            } else {
                session.hiddenInbox.insert(row.id)
                session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
            }
        case "撤回", "撤回邀请":
            session.toast(CheinCopy(zh: "已撤回邀请", en: "Invite withdrawn"))
            session.hiddenInbox.insert(row.id)
        case "重发", "重新发送":
            session.toast(CheinCopy(zh: "已重新发送", en: "Sent again"))
        case "拒绝":
            session.toast(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
            session.hiddenInbox.insert(row.id)
        case "接受", "接受合作":
            session.toast(CheinCopy(zh: "已接受合作，主办方会收到通知", en: "Collaboration accepted. The host will be notified"))
            session.hiddenInbox.insert(row.id)
        case "打开会话", "查看", "查看邀请":
            openInbox(row)
        default:
            session.toast(title)
        }
    }

    private func inviteTopic(_ id: String) -> CheinCopy? {
        switch id {
        case "iv1": CheinCopy(zh: "外滩夜行", en: "Bund Night Walk")
        case "iv2": CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project")
        case "iv3": CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter")
        default: nil
        }
    }

    private func hideInbox(_ id: String) {
        session.hiddenInbox.insert(id)
        session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
    }

    private var filteredDirects: [L01Fixtures.Direct] {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return session.orderedDirects().filter { row in
            guard !query.isEmpty else { return true }
            return [row.name.zh, row.name.en, row.preview.zh, row.preview.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
    }

    private func serverPanel(_ server: L01Fixtures.Server) -> some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack(alignment: .top) {
                        Button { session.presentSheet(.server) } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(spacing: CheinSpace.cardGap) {
                                    L01Text(server.name).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    if session.mutedServers.contains(server.id) {
                                        Image(systemName: "bell.slash").foregroundStyle(CheinColor.textSecondary)
                                    }
                                    Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                                }
                                L01Text(server.id == "c1"
                    ? CheinCopy(zh: "4 在线 · 6 位成员", en: "4 online · 6 members")
                    : CheinCopy(zh: "\(server.online) 在线 · \(server.members) 位成员", en: "\(server.online) online · \(server.members) members"))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "服务器信息", en: "Server info").text(lang)))
                        L01IconButton(system: "ellipsis", label: CheinCopy(zh: "服务器菜单", en: "Server menu")) {
                            openServerMenu(server)
                        }
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .bottomLeading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    quick(CheinCopy(zh: "搜索", en: "Search"), "magnifyingglass") { session.open("dc-search") }
                    quick(CheinCopy(zh: "邀请", en: "Invite"), "person.badge.plus") { session.presentSheet(.invite) }
                    quick(CheinCopy(zh: "活动", en: "Events"), "calendar") { session.open("dc-events") }
                    if server.hasClub {
                        quick(CheinCopy(zh: "俱乐部", en: "Club"), "person.2") { session.open("club-detail") }
                    } else {
                        quick(CheinCopy(zh: "通知", en: "Notifications"), "bell") { session.open("dc-notify") }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if let boost = server.boost {
                    Button { session.open("dc-events") } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            HStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: "rocket")
                                    .font(.chein(.footnote, weight: .semibold))
                                L01Text(boost)
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(CheinColor.secondaryFill)
                                    Capsule().fill(CheinColor.accent).frame(width: geo.size.width * 68 / 100)
                                }
                            }
                            .frame(height: CheinRadius.xs)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinSpace.cardGap)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(L01PressStyle())
                    .padding(.horizontal, CheinSpace.side)
                }
                if state == "offline" {
                    L01Banner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection; showing cached content"), symbol: "wifi.slash")
                }
                HStack(spacing: CheinSpace.cardGap) {
                    CheinField(CheinCopy(zh: "搜索频道", en: "Search channels").text(lang), text: $session.channelQuery)
                    L01IconButton(system: "plus", label: CheinCopy(zh: "创建频道", en: "Create channel")) {
                        session.open("dc-channel-create")
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                let groups = visibleGroups(server)
                if groups.isEmpty && !session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(CheinCopy(zh: "没有找到频道", en: "No channels found"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
                }
                ForEach(groups) { group in
                    if !group.rooms.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 0) {
                                Button {
                                    if session.closedRooms.contains(group.id) { session.closedRooms.remove(group.id) }
                                    else { session.closedRooms.insert(group.id) }
                                    session.closedRooms = session.closedRooms
                                } label: {
                                    HStack(spacing: CheinSpace.cardGap) {
                                        Image(systemName: "chevron.down")
                                            .rotationEffect(.degrees(session.closedRooms.contains(group.id) ? -90 : 0))
                                        L01Text(group.title).font(.chein(.caption, weight: .bold)).foregroundStyle(CheinColor.textTertiary)
                                        Spacer()
                                    }
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .frame(minHeight: CheinHit.minimum)
                                }
                                .buttonStyle(L01PressStyle())
                                L01IconButton(system: "plus", label: createLabel(group)) {
                                    session.open("dc-channel-create")
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            ForEach(group.rooms) { room in
                                if !session.closedRooms.contains(group.id) || room.unread > 0 || room.mention > 0 {
                                    roomRow(room)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func visibleGroups(_ server: L01Fixtures.Server) -> [L01Fixtures.RoomGroup] {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return server.groups }
        return server.groups.compactMap { group in
            let namedHit = group.rooms.contains { $0.kind != "voice" && roomMatches($0, query) }
            guard namedHit else { return nil }
            let rooms = group.rooms.filter { $0.kind == "voice" || roomMatches($0, query) }
            return L01Fixtures.RoomGroup(id: group.id, title: group.title, rooms: rooms)
        }
    }

    private func createLabel(_ group: L01Fixtures.RoomGroup) -> CheinCopy {
        switch group.title.zh {
        case "信息": CheinCopy(zh: "在信息中创建频道", en: "在 Info Create channel in")
        case "聊天": CheinCopy(zh: "在聊天中创建频道", en: "在 Chat Create channel in")
        case "语音": CheinCopy(zh: "在语音中创建频道", en: "在 Voice Create channel in")
        default: CheinCopy(zh: "在\(group.title.zh)中创建频道", en: "Create a channel in \(group.title.en)")
        }
    }

    private func roomMatches(_ room: L01Fixtures.Room, _ query: String) -> Bool {
        [room.name.zh, room.name.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
    }

    private func roomRow(_ room: L01Fixtures.Room) -> some View {
        let read = session.readRooms.contains(room.id)
        return L01Hold(make: { session.channelHoldMenu() }) {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    session.consumeTap {
                    if room.kind == "voice" {
                        let message = room.id == "c1~voice"
                            ? CheinCopy(zh: "群主·老陈、林野 正在语音中", en: "Lao Chen, Lin Ye In voice chat")
                            : (room.speaking.isEmpty
                                ? CheinCopy(zh: "现在没有人，开个头吧", en: "No one’s here yet. Start it off")
                                : CheinCopy(zh: "\(room.speaking.map(\.zh).joined(separator: "、")) 正在语音中", en: "\(room.speaking.map(\.en).joined(separator: ", ")) In voice chat"))
                        let title = room.id == "c1~voice"
                            ? CheinCopy(zh: "加入「夜行语音」？", en: "Join “ Night Walk voice”?")
                            : CheinCopy(zh: "加入「\(room.name.zh)」？", en: "Join “\(room.name.en)”?")
                        session.askConfirm(L01Ask(
                            title: title,
                            message: message,
                            confirm: CheinCopy(zh: "加入语音", en: "Join voice"),
                            action: { session.toast(CheinCopy(zh: "已加入语音频道 · 麦克风已静音", en: "Joined voice channel · Mic muted")) }
                        ))
                    } else {
                        session.readRooms.insert(room.id)
                        session.readRooms = session.readRooms
                        session.open("channel-chat")
                    }
                    }
                } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: room.kind == "voice" ? "speaker.wave.2" : room.kind == "announce" ? "megaphone" : "number")
                        L01Text(room.name)
                            .font(.chein(.body, weight: !read && (room.unread > 0 || room.mention > 0) ? .semibold : .regular))
                            .foregroundStyle(!read && (room.unread > 0 || room.mention > 0) ? CheinColor.textPrimary : CheinColor.textSecondary)
                        Spacer(minLength: CheinSpace.side)
                        if room.kind == "announce" {
                            Image(systemName: "lock").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        }
                        if room.kind == "voice", !room.speaking.isEmpty {
                            Text((room.speaking.count == 2 ? CheinCopy(zh: "2 人", en: "2 people") : CheinCopy(zh: "\(room.speaking.count) 人", en: "\(room.speaking.count) people")).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        if !read, room.mention > 0 {
                            Text("\(room.mention)")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(minWidth: CheinRadius.l, minHeight: CheinRadius.l)
                                .background(CheinColor.destructive, in: Capsule())
                                .accessibilityLabel(Text((room.mention == 1 ? CheinCopy(zh: "1 条提及", en: "1 mentions") : CheinCopy(zh: "\(room.mention) 条提及", en: "\(room.mention) mentions")).text(lang)))
                        }
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01PressStyle())
                if room.kind == "voice" {
                    ForEach(room.speaking.indices, id: \.self) { i in
                        HStack {
                            L01Text(room.speaking[i]).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                            Spacer()
                            if i == 0 {
                                L01Text(CheinCopy(zh: "● 说话中", en: "● Speaking")).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.success)
                            }
                        }
                        .padding(.leading, CheinSpace.rowHeight)
                        .padding(.trailing, CheinSpace.side)
                        .padding(.vertical, CheinSpace.cardGap)
                    }
                }
            }
        }
    }

    private func quick(_ title: CheinCopy, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Image(systemName: symbol)
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
    }

    private func openServerMenu(_ server: L01Fixtures.Server) {
        var items: [L01MenuItem] = []
        if server.hasClub {
            items.append(L01MenuItem(title: CheinCopy(zh: "查看俱乐部主页", en: "View club page")) { session.open("club-detail") })
        }
        items.append(L01MenuItem(title: CheinCopy(zh: "创建频道", en: "Create channel")) { session.open("dc-channel-create") })
        items.append(L01MenuItem(title: CheinCopy(zh: "创建分类", en: "Create category")) { session.open("dc-category-create") })
        items.append(L01MenuItem(title: CheinCopy(zh: "活动与日历", en: "Events and calendar")) { session.open("dc-events") })
        items.append(L01MenuItem(title: CheinCopy(zh: "邀请好友", en: "Invite friends")) { session.presentSheet(.invite) })
        let muted = session.mutedServers.contains(server.id)
        items.append(L01MenuItem(title: muted ? CheinCopy(zh: "恢复通知", en: "Restore notifications") : CheinCopy(zh: "服务器免打扰", en: "Server Do Not Disturb")) {
            session.toggleServerMute(server.id)
        })
        items.append(L01MenuItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all as read")) { session.markServerRead(server.id) })
        items.append(L01MenuItem(title: CheinCopy(zh: "服务器设置", en: "Server settings")) { session.open("channel-info") })
        items.append(L01MenuItem(title: CheinCopy(zh: "通知中心", en: "Notification center")) { session.open("dc-notify") })
        items.append(L01MenuItem(title: CheinCopy(zh: "退出服务器", en: "Leave server"), destructive: true) {
            session.askConfirm(L01Ask(
                title: CheinCopy(zh: "退出「\(server.name.zh)」？", en: "Leave “\(server.name.en)”?"),
                message: CheinCopy(zh: "退出后不会再收到这个服务器的消息，可以随时重新加入。", en: "After leaving, you won't get messages from this server. You can rejoin anytime."),
                confirm: CheinCopy(zh: "退出", en: "Leave"),
                destructive: true,
                action: { session.leaveServer(server.id) }
            ))
        })
        session.menu = L01Menu(items: items)
    }
}


struct ChannelPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var preferDM = false
    @StateObject private var box = ChannelInbox()
    @StateObject private var deck = L01Deck()

    private var showDM: Bool {
        state == "dm" || session.channelServer == "dm" || (state == "empty" && preferDM)
    }

    var body: some View {
        Group {
            if state == "signed-out" {
                L01SignedOut(detail: CheinCopy(zh: "登录后查看俱乐部服务器、频道和消息", en: "Sign in to see your club servers, channels and messages"))
            } else if state == "loading" {
                loading
            } else {
                HStack(alignment: .top, spacing: 0) {
                    rail
                    panel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(CheinColor.surface)
                }
            }
        }
        .overlay { L01DeckHost(deck: deck) }
    }

    private var loading: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: CheinSpace.cardGap) {
                ForEach(0..<5, id: \.self) { _ in
                    Circle().fill(CheinColor.secondaryFill).frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                }
            }
            .frame(width: CheinSpace.rowHeight + CheinSpace.side)
            L01Skeleton()
        }
    }

    private var rail: some View {
        let servers = state == "empty" ? [] : session.visibleServers
        let dmUnread = inbox.filter { $0.unread && !box.read.contains($0.id) && !box.hidden.contains($0.id) }.count
        return ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                railButton(system: "bubble.left", label: CheinCopy(zh: dmUnread > 0 ? "消息，\(dmUnread) 条未读" : "消息", en: dmUnread > 0 ? "Messages, \(dmUnread) unread" : "Messages"), selected: showDM, badge: dmUnread) {
                    preferDM = true
                    session.channelServer = "dm"
                }
                Capsule().fill(CheinColor.textTertiary).frame(width: CheinSpace.side * 2, height: 2)
                ForEach(servers) { server in
                    let badge = railBadge(server)
                    railMark(server, selected: !showDM && session.channelServer == server.id, badge: badge) {
                        guard state != "empty" else { return }
                        preferDM = false
                        session.channelServer = server.id
                    }
                }
                railButton(system: "plus", label: CheinCopy(zh: "创建或加入服务器", en: "Create or join a server"), selected: false, badge: 0) {
                    session.open(CheinLink.to("dc-server-create"))
                }
                railButton(system: "location.north.line", label: CheinCopy(zh: "发现俱乐部", en: "Discover clubs"), selected: false, badge: 0) {
                    session.open(CheinLink.to("clubs"))
                }
            }
            .padding(.vertical, CheinSpace.cardGap)
        }
        .frame(width: CheinSpace.rowHeight + CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "服务器", en: "Server").text(lang)))
    }

    private func railBadge(_ server: L01Fixtures.Server) -> Int {
        if session.mutedServers.contains(server.id) { return server.mention }
        let unread = server.groups.flatMap(\.rooms).reduce(0) { sum, room in
            session.readRooms.contains(room.id) ? sum : sum + room.unread
        }
        return server.mention > 0 ? server.mention : unread
    }

    private func railButton(system: String, label: CheinCopy, selected: Bool, badge: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: system)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(selected ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(selected ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                if badge > 0 {
                    Text(badge > 99 ? "99+" : "\(badge)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(minWidth: CheinSpace.titleToContent, minHeight: CheinSpace.titleToContent)
                        .background(CheinColor.destructive, in: Capsule())
                }
            }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01RootMinePressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func railMark(_ server: L01Fixtures.Server, selected: Bool, badge: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                Text(server.mark)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(selected ? CheinRadius.s : CheinRadius.card))
                    .opacity(session.mutedServers.contains(server.id) ? 0.55 : 1)
                if badge > 0 {
                    Text(badge > 99 ? "99+" : "\(badge)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(minWidth: CheinSpace.titleToContent, minHeight: CheinSpace.titleToContent)
                        .background(CheinColor.destructive, in: Capsule())
                }
            }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01RootMinePressStyle())
        .accessibilityLabel(Text(server.name.text(lang)))
    }

    @ViewBuilder
    private var panel: some View {
        if state == "empty", !showDM {
            emptyServers
        } else if showDM {
            messages
        } else if state == "normal" || state == "muted" || state == "offline", let server = session.server(id: session.channelServer) ?? session.visibleServers.first {
            serverPanel(server)
        } else {
            emptyServers
        }
    }

    private var emptyServers: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Empty(
                title: CheinCopy(zh: "还没有加入任何服务器", en: "You haven't joined any server yet"),
                detail: CheinCopy(zh: "每个俱乐部都是一个服务器，加入后频道会出现在左侧", en: "Every club is a server. After joining, its channels appear on the left"),
                actionTitle: CheinCopy(zh: "去发现俱乐部", en: "Discover clubs")
            ) { session.open(CheinLink.to("clubs")) }
            L01Button(title: CheinCopy(zh: "创建频道", en: "Create channel"), kind: .secondary) {
                session.open(CheinLink.to("channel-create"))
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func serverPanel(_ server: L01Fixtures.Server) -> some View {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let groups = visibleGroups(server, query: query)
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .bottom) {
                    Button { deck.present(ServerInfoSheet()) } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: CheinSpace.cardGap) {
                                L01Text(server.name).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                if state == "muted" || session.mutedServers.contains(server.id) {
                                    Image(systemName: "bell.slash").font(.chein(.footnote))
                                }
                                Image(systemName: "chevron.right").font(.chein(.caption))
                            }
                            L01Text(CheinCopy(zh: "\(server.online) 在线 · \(server.members) 位成员", en: "\(server.online) online · \(server.members) members"))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    .buttonStyle(L01RootMinePressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "服务器信息", en: "Server info").text(lang)))
                    L01IconButton(system: "ellipsis", label: CheinCopy(zh: "服务器菜单", en: "Server menu")) {
                        deck.menu = serverMenu(server)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    shortcut("magnifyingglass", CheinCopy(zh: "搜索", en: "Search")) { session.open(CheinLink.to("dc-search")) }
                    shortcut("person.badge.plus", CheinCopy(zh: "邀请", en: "Invite")) { deck.present(InviteSheet()) }
                    shortcut("calendar", CheinCopy(zh: "活动", en: "Events")) { session.open(CheinLink.to("dc-events")) }
                    if server.hasClub {
                        shortcut("person.2", CheinCopy(zh: "俱乐部", en: "Club")) { session.open(CheinLink.to("club-detail")) }
                    } else {
                        shortcut("bell", CheinCopy(zh: "通知", en: "Notifications")) { session.open(CheinLink.to("dc-notify")) }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if server.hasClub, let boost = server.boost {
                    Button { session.open(CheinLink.to("dc-events")) } label: {
                        L01Text(boost)
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L01RootMinePressStyle())
                    .padding(.horizontal, CheinSpace.side)
                }
                if state == "offline" { offlineBanner }
                HStack(spacing: CheinSpace.cardGap) {
                    CheinField(CheinCopy(zh: "搜索频道", en: "Search channels").text(lang), text: $session.channelQuery)
                    L01IconButton(system: "plus", label: CheinCopy(zh: "创建频道", en: "Create channel")) {
                        session.open(CheinLink.to("dc-channel-create"))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                ForEach(groups) { group in
                    category(group)
                }
                if !query.isEmpty, groups.isEmpty {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(CheinCopy(zh: "没有找到频道", en: "No channels found"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(CheinSpace.side)
                }
            }
            .padding(.vertical, CheinSpace.side)
        }
    }

    private func visibleGroups(_ server: L01Fixtures.Server, query: String) -> [L01Fixtures.RoomGroup] {
        guard !query.isEmpty else { return server.groups }
        return server.groups.compactMap { group in
            let rooms = group.rooms.filter { room in
                room.kind != "voice" && [room.name.zh, room.name.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
            }
            guard !rooms.isEmpty else { return nil }
            return L01Fixtures.RoomGroup(id: group.id, title: group.title, rooms: rooms)
        }
    }

    private func category(_ group: L01Fixtures.RoomGroup) -> some View {
        let closed = session.closedRooms.contains(group.id)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinSpace.cardGap) {
                Button {
                    var next = session.closedRooms
                    if next.contains(group.id) { next.remove(group.id) } else { next.insert(group.id) }
                    session.closedRooms = next
                } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(closed ? -90 : 0))
                        L01Text(group.title).font(.chein(.caption, weight: .bold))
                    }
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L01RootMinePressStyle())
                Button { session.open(CheinLink.to("dc-channel-create")) } label: {
                    Image(systemName: "plus")
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01RootMinePressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "在\(group.title.zh)中创建频道", en: "Create a channel in \(group.title.en)").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            if !closed {
                ForEach(group.rooms) { room in
                    roomRow(room)
                }
            }
        }
    }

    @ViewBuilder
    private func roomRow(_ room: L01Fixtures.Room) -> some View {
        if room.kind == "voice" {
            Button { joinVoice(room) } label: { roomLabel(room, symbol: "speaker.wave.2") }
                .buttonStyle(L01RootMinePressStyle())
            if !room.speaking.isEmpty {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    ForEach(room.speaking.indices, id: \.self) { index in
                        HStack(spacing: CheinSpace.cardGap) {
                            Text(String(room.speaking[index].zh.prefix(1)))
                                .font(.chein(.caption, weight: .bold))
                                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                .background(CheinColor.secondaryFill, in: Circle())
                            L01Text(room.speaking[index]).font(.chein(.footnote))
                            if index == 0 {
                                Spacer(minLength: CheinSpace.side)
                                L01Text(CheinCopy(zh: "说话中", en: "Speaking"))
                                    .font(.chein(.caption, weight: .semibold))
                                    .foregroundStyle(CheinColor.success)
                            }
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .padding(.leading, CheinSpace.rowHeight)
                .padding(.horizontal, CheinSpace.side)
            }
        } else {
            Button { session.open(CheinLink.to("channel-chat")) } label: {
                roomLabel(room, symbol: room.kind == "announce" ? "megaphone" : "number")
            }
            .buttonStyle(L01RootMinePressStyle())
        }
    }

    private func roomLabel(_ room: L01Fixtures.Room, symbol: String) -> some View {
        let unread = session.readRooms.contains(room.id) ? 0 : room.unread
        return HStack(spacing: CheinSpace.cardGap) {
            Image(systemName: symbol).frame(width: CheinSpace.titleToContent)
            L01Text(room.name)
                .font(.chein(.body, weight: unread > 0 || room.mention > 0 ? .semibold : .regular))
            if room.kind == "announce" { Image(systemName: "lock").font(.chein(.caption)) }
            if room.kind == "voice", !room.speaking.isEmpty {
                L01Text(CheinCopy(zh: "\(room.speaking.count) 人", en: "\(room.speaking.count) people"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            Spacer(minLength: CheinSpace.side)
            if room.mention > 0 {
                Text("\(room.mention)")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(minWidth: CheinSpace.titleToContent, minHeight: CheinSpace.titleToContent)
                    .background(CheinColor.destructive, in: Capsule())
                    .accessibilityLabel(Text(CheinCopy(zh: "\(room.mention) 条提及", en: "\(room.mention) mentions").text(lang)))
            }
        }
        .foregroundStyle(unread > 0 || room.mention > 0 ? CheinColor.textPrimary : CheinColor.textSecondary)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
    }

    private func joinVoice(_ room: L01Fixtures.Room) {
        let namesZh = room.speaking.map(\.zh).joined(separator: "、")
        let namesEn = room.speaking.map(\.en).joined(separator: ", ")
        deck.ask = L01Ask(
            title: CheinCopy(zh: "加入「\(room.name.zh)」？", en: "Join “\(room.name.en)”?"),
            message: room.speaking.isEmpty
                ? CheinCopy(zh: "现在没有人，开个头吧", en: "No one’s here yet. Start it off")
                : CheinCopy(zh: "\(namesZh) 正在语音中", en: "\(namesEn) in voice"),
            confirm: CheinCopy(zh: "加入语音", en: "Join voice")
        ) {
            session.toast(CheinCopy(zh: "已加入语音频道 · 麦克风已静音", en: "Joined voice channel · Mic muted"))
        }
    }

    private func serverMenu(_ server: L01Fixtures.Server) -> L01Menu {
        var items: [L01MenuItem] = []
        if server.hasClub {
            items.append(L01MenuItem(title: CheinCopy(zh: "查看俱乐部主页", en: "View club page")) { session.open(CheinLink.to("club-detail")) })
        }
        items.append(contentsOf: [
            L01MenuItem(title: CheinCopy(zh: "创建频道", en: "Create channel")) { session.open(CheinLink.to("dc-channel-create")) },
            L01MenuItem(title: CheinCopy(zh: "创建分类", en: "Create category")) { session.open(CheinLink.to("dc-category-create")) },
            L01MenuItem(title: CheinCopy(zh: "活动与日历", en: "Events and calendar")) { session.open(CheinLink.to("dc-events")) },
            L01MenuItem(title: CheinCopy(zh: "邀请好友", en: "Invite friends")) { deck.present(InviteSheet()) },
            L01MenuItem(title: session.mutedServers.contains(server.id) ? CheinCopy(zh: "恢复通知", en: "Restore notifications") : CheinCopy(zh: "服务器免打扰", en: "Server Do Not Disturb")) {
                session.toggleServerMute(server.id)
            },
            L01MenuItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all as read")) { session.markServerRead(server.id) },
            L01MenuItem(title: CheinCopy(zh: "服务器设置", en: "Server settings")) { session.open(CheinLink.to("channel-info")) },
            L01MenuItem(title: CheinCopy(zh: "通知中心", en: "Notification center")) { session.open(CheinLink.to("dc-notify")) },
            L01MenuItem(title: CheinCopy(zh: "退出服务器", en: "Leave server"), destructive: true) {
                deck.ask = L01Ask(
                    title: CheinCopy(zh: "退出「\(server.name.zh)」？", en: "Leave “\(server.name.en)”?"),
                    message: CheinCopy(zh: "退出后不会再收到这个服务器的消息，可以随时重新加入。", en: "After leaving, you won't get messages from this server. You can rejoin anytime."),
                    confirm: CheinCopy(zh: "退出", en: "Leave"),
                    destructive: true
                ) { session.leaveServer(server.id) }
            }
        ])
        return L01Menu(title: server.name, items: items)
    }

    private func shortcut(_ symbol: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: symbol)
                L01Text(title).font(.chein(.caption, weight: .semibold))
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private var offlineBanner: some View {
        HStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "wifi.slash")
            L01Text(CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection; showing cached content"))
                .font(.chein(.footnote))
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
    }

    private var messages: some View {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let rows = inbox.filter { item in
            guard !box.hidden.contains(item.id) else { return false }
            guard !query.isEmpty else { return true }
            return [item.title.zh, item.title.en, item.body.zh, item.body.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "消息", en: "Messages"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "square.and.pencil", label: CheinCopy(zh: "新消息", en: "New messages")) {
                        session.open(CheinLink.to("im-new"))
                    }
                    L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { deck.menu = inboxMore }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "offline" { offlineBanner }
                CheinField(CheinCopy(zh: "搜索消息、通知和联系人", en: "Search messages, notifications and people").text(lang), text: $session.channelQuery)
                    .padding(.horizontal, CheinSpace.side)
                if rows.isEmpty, query.isEmpty {
                    L01Empty(
                        title: CheinCopy(zh: "还没有消息", en: "No messages yet"),
                        detail: CheinCopy(zh: "私信、通知、互动和你发出的邀请都会出现在这里", en: "Direct messages, notifications, activity and invites you send all show up here")
                    )
                } else if rows.isEmpty {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(CheinCopy(zh: "没有找到相关消息", en: "No matching messages found"))
                            .font(.chein(.body, weight: .bold))
                        L01Text(CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(CheinSpace.side)
                } else {
                    ForEach(rows) { item in
                        inboxRow(item)
                    }
                    L01Text(CheinCopy(zh: "左滑一行可标已读、免打扰或删除，长按查看更多操作", en: "Swipe a row left to mark read, mute or delete. Long-press for more."))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.vertical, CheinSpace.side)
        }
    }

    private func inboxRow(_ item: InboxItem) -> some View {
        let unread = item.unread && !box.read.contains(item.id)
        let muted = itemMuted(item)
        return InboxSwipe(actions: swipeActions(item), onTap: { openItem(item) }, onHold: { deck.menu = inboxHold(item) }) {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Text(String(item.title.zh.prefix(1)))
                        .font(.chein(.body, weight: .bold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            L01Text(item.title).font(.chein(.body, weight: unread ? .semibold : .regular))
                            if let tag = item.tag {
                                L01Text(tag).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            }
                            if item.kind == "sent" {
                                L01Text(CheinCopy(zh: "已读", en: "Read")).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            }
                            if box.sent[item.id] == "sending" {
                                L01Text(CheinCopy(zh: "发送中", en: "Sending")).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            } else if box.sent[item.id] == "delivered" {
                                L01Text(CheinCopy(zh: "已送达", en: "Delivered")).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            }
                            if muted {
                                Image(systemName: "bell.slash")
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .accessibilityLabel(Text(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on").text(lang)))
                            }
                            Spacer(minLength: CheinSpace.side)
                            L01Text(item.time).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        }
                        L01Text(item.body).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
        }
    }

    private func openItem(_ item: InboxItem) {
        switch item.kind {
        case "pending":
            deck.menu = L01Menu(
                title: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"),
                message: CheinCopy(zh: "林野还没有接受，邀请 48 小时内有效。", en: "Lin Ye hasn't accepted yet. The invite is valid for 48 hours."),
                items: [
                    L01MenuItem(title: CheinCopy(zh: "再提醒一次", en: "Remind again")) {
                        session.toast(CheinCopy(zh: "已再次提醒", en: "Reminder sent again"))
                    },
                    L01MenuItem(title: CheinCopy(zh: "撤回邀请", en: "Withdraw invite"), destructive: true) {
                        session.toast(CheinCopy(zh: "已撤回邀请", en: "Invite withdrawn"))
                    }
                ]
            )
        case "failed":
            deck.menu = L01Menu(
                title: CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"),
                items: [
                    L01MenuItem(title: CheinCopy(zh: "重新发送", en: "Resend")) { markDelivered(item) },
                    L01MenuItem(title: CheinCopy(zh: "打开会话", en: "Open conversation")) { openInbox(item.page) },
                    L01MenuItem(title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { confirmDelete(item) }
                ]
            )
        case "invite", "outvite":
            deck.menu = L01Menu(
                title: CheinCopy(zh: "合作邀请", en: "Collaboration invite"),
                message: inviteMessage(item),
                items: inviteMenu(item)
            )
        default:
            markRead(item)
            openInbox(item.page)
        }
    }

    private func inviteMessage(_ item: InboxItem) -> CheinCopy {
        switch item.id {
        case "iv1":
            return CheinCopy(zh: "12月20日 起。想邀请你作为第 3 站的 NPC，一起把这条线跑起来。", en: "From Dec 20. I'd like you to be the NPC for stop 3 so we can get this route running together.")
        case "iv2":
            return CheinCopy(zh: "12月27日 起。一起办一场胶片夜拍吧。", en: "From Dec 27. Let's hold a film-photo night shoot together.")
        case "iv3":
            return CheinCopy(zh: "12月2日 起。分成 7:3 · 承接第 3 站 · 有效期 48 小时", en: "From Dec 2. Split 7:3 · Continues from stop 3 · Valid for 48 hours")
        default:
            return CheinCopy(zh: "分成 7:3 · 承接第 3 站 · 有效期 48 小时", en: "Split 7:3 · Continues from stop 3 · Valid for 48 hours")
        }
    }

    private func inviteMenu(_ item: InboxItem) -> [L01MenuItem] {
        var items = [
            L01MenuItem(title: CheinCopy(zh: "查看主题", en: "View theme")) { session.open(CheinLink.to("topic-detail")) }
        ]
        if item.kind == "invite" {
            items.append(L01MenuItem(title: CheinCopy(zh: "拒绝", en: "Decline"), destructive: true) {
                session.toast(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
            })
            items.append(L01MenuItem(title: CheinCopy(zh: "接受合作", en: "Accept collaboration")) {
                session.toast(CheinCopy(zh: "已接受合作，主办方会收到通知", en: "Partnership accepted; the host will be notified"))
            })
        }
        return items
    }

    private func swipeActions(_ item: InboxItem) -> [InboxSwipeAction] {
        switch item.kind {
        case "conv":
            return [
                InboxSwipeAction(title: CheinCopy(zh: "标已读", en: "Mark read")) { markRead(item) },
                InboxSwipeAction(title: itemMuted(item) ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Do not disturb")) { toggleMute(item) },
                InboxSwipeAction(title: CheinCopy(zh: "删除", en: "Delete"), deletes: true) { hideInbox(item.id) }
            ]
        case "note", "noteAct":
            return [
                InboxSwipeAction(title: CheinCopy(zh: "标已读", en: "Mark read")) { markRead(item) },
                InboxSwipeAction(title: CheinCopy(zh: "删除", en: "Delete"), deletes: true) { hideInbox(item.id) }
            ]
        case "invite":
            return [
                InboxSwipeAction(title: CheinCopy(zh: "拒绝", en: "Decline")) {
                    session.toast(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
                },
                InboxSwipeAction(title: CheinCopy(zh: "接受", en: "Accept")) {
                    session.toast(CheinCopy(zh: "已接受合作，主办方会收到通知", en: "Partnership accepted; the host will be notified"))
                }
            ]
        case "pending":
            return [
                InboxSwipeAction(title: CheinCopy(zh: "撤回", en: "Withdraw")) {
                    session.toast(CheinCopy(zh: "已撤回邀请", en: "Invite withdrawn"))
                },
                InboxSwipeAction(title: CheinCopy(zh: "删除", en: "Delete"), deletes: true) { hideInbox(item.id) }
            ]
        case "failed":
            return [
                InboxSwipeAction(title: CheinCopy(zh: "重发", en: "Resend")) { markDelivered(item) },
                InboxSwipeAction(title: CheinCopy(zh: "删除", en: "Delete"), deletes: true) { hideInbox(item.id) }
            ]
        default:
            return [InboxSwipeAction(title: CheinCopy(zh: "删除", en: "Delete"), deletes: true) { hideInbox(item.id) }]
        }
    }

    private func openInbox(_ page: String) {
        switch page {
        case "im-chat": session.open(CheinLink.to("im-chat"))
        case "square": session.open(CheinLink.to("square"))
        case "ticket-detail": session.open(CheinLink.to("ticket-detail"))
        case "channel-chat": session.open(CheinLink.to("channel-chat"))
        case "order-list": session.open(CheinLink.to("order-list"))
        case "friend-profile": session.open(CheinLink.to("friend-profile"))
        case "club-detail": session.open(CheinLink.to("club-detail"))
        case "merchant-intro": session.open(CheinLink.to("merchant-intro"))
        case "activity-list": session.open(CheinLink.to("activity-list"))
        case "topic-detail": session.open(CheinLink.to("topic-detail"))
        default: session.open(CheinLink.to(page))
        }
    }

    private func markDelivered(_ item: InboxItem) {
        var next = box.sent
        next[item.id] = "delivered"
        box.sent = next
        session.toast(CheinCopy(zh: "已发送", en: "Sent"))
    }

    private func markRead(_ item: InboxItem) {
        var next = box.read
        next.insert(item.id)
        box.read = next
        session.toast(CheinCopy(zh: "已标为已读", en: "Marked as read"))
    }

    private func itemMuted(_ item: InboxItem) -> Bool {
        guard item.kind == "conv", let direct = L01Fixtures.directs.first(where: { $0.id == item.id }) else { return false }
        return session.directMuted(direct)
    }

    private func toggleMute(_ item: InboxItem) {
        guard item.kind == "conv", let direct = L01Fixtures.directs.first(where: { $0.id == item.id }) else { return }
        if session.directMuted(direct) {
            var on = session.unmutedDirects
            on.insert(direct.id)
            session.unmutedDirects = on
            var off = session.mutedDirects
            off.remove(direct.id)
            session.mutedDirects = off
            session.toast(CheinCopy(zh: "已关闭免打扰", en: "Do Not Disturb turned off"))
        } else {
            var on = session.unmutedDirects
            on.remove(direct.id)
            session.unmutedDirects = on
            var off = session.mutedDirects
            off.insert(direct.id)
            session.mutedDirects = off
            session.toast(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on"))
        }
    }

    private func hideInbox(_ id: String) {
        var next = box.hidden
        next.insert(id)
        box.hidden = next
        let box = box
        session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
            var back = box.hidden
            back.remove(id)
            box.hidden = back
        }
    }

    private func confirmDelete(_ item: InboxItem) {
        deck.ask = L01Ask(
            title: CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?"),
            message: CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。", en: "Chat history will be removed from your device and can't be recovered."),
            confirm: CheinCopy(zh: "删除", en: "Delete"),
            destructive: true
        ) { hideInbox(item.id) }
    }

    private var inboxMore: L01Menu {
        L01Menu(items: [
            L01MenuItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all as read")) {
                box.read = Set(inbox.map(\.id))
                session.toast(CheinCopy(zh: "已全部标为已读", en: "All marked as read"))
            },
            L01MenuItem(title: CheinCopy(zh: "消息通知设置", en: "Message notification settings")) { session.open(CheinLink.to("notify-settings")) },
            L01MenuItem(title: CheinCopy(zh: "私信与帖文隐私", en: "DM and post privacy")) { session.open(CheinLink.to("social-privacy")) },
            L01MenuItem(title: CheinCopy(zh: "黑名单", en: "Blocked")) { session.open(CheinLink.to("blocked-users")) },
            L01MenuItem(title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open(CheinLink.to("report-list")) }
        ])
    }

    private func inboxHold(_ item: InboxItem) -> L01Menu {
        switch item.kind {
        case "conv":
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "打开会话", en: "Open conversation")) { openInbox(item.page) },
                L01MenuItem(title: CheinCopy(zh: "标为已读", en: "Mark as read")) { markRead(item) },
                L01MenuItem(title: itemMuted(item) ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Do not disturb")) { toggleMute(item) },
                L01MenuItem(title: CheinCopy(zh: "删除会话", en: "Delete conversation"), destructive: true) { confirmDelete(item) }
            ])
        case "noteAct":
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "查看", en: "View")) { markRead(item); openInbox(item.page) },
                L01MenuItem(title: CheinCopy(zh: "标为已读", en: "Mark as read")) { markRead(item) },
                L01MenuItem(title: CheinCopy(zh: "查看主页", en: "View profile")) { session.open(CheinLink.to("friend-profile")) },
                L01MenuItem(title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { confirmDelete(item) }
            ])
        case "note":
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "查看", en: "View")) { markRead(item); openInbox(item.page) },
                L01MenuItem(title: CheinCopy(zh: "标为已读", en: "Mark as read")) { markRead(item) },
                L01MenuItem(title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { confirmDelete(item) }
            ])
        case "invite":
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "查看邀请", en: "View invite")) { openItem(item) },
                L01MenuItem(title: CheinCopy(zh: "接受合作", en: "Accept collaboration")) {
                    session.toast(CheinCopy(zh: "已接受合作，主办方会收到通知", en: "Partnership accepted; the host will be notified"))
                },
                L01MenuItem(title: CheinCopy(zh: "拒绝", en: "Decline"), destructive: true) {
                    session.toast(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
                }
            ])
        case "outvite":
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "查看邀请", en: "View invite")) { openItem(item) },
                L01MenuItem(title: CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { confirmDelete(item) }
            ])
        case "pending":
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "查看", en: "View")) { openItem(item) },
                L01MenuItem(title: CheinCopy(zh: "撤回邀请", en: "Withdraw invite")) {
                    session.toast(CheinCopy(zh: "已撤回邀请", en: "Invite withdrawn"))
                },
                L01MenuItem(title: CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { confirmDelete(item) }
            ])
        case "failed":
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "查看", en: "View")) { openItem(item) },
                L01MenuItem(title: CheinCopy(zh: "重新发送", en: "Resend")) { markDelivered(item) },
                L01MenuItem(title: CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { confirmDelete(item) }
            ])
        default:
            return L01Menu(title: item.title, items: [
                L01MenuItem(title: CheinCopy(zh: "查看", en: "View")) { openInbox(item.page) },
                L01MenuItem(title: CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { confirmDelete(item) }
            ])
        }
    }

    private var inbox: [InboxItem] {
        let directs = Dictionary(uniqueKeysWithValues: L01Fixtures.directs.map { ($0.id, $0) })
        func dm(_ id: String) -> InboxItem? {
            guard let direct = directs[id], !session.hiddenDirects.contains(id) else { return nil }
            return InboxItem(
                id: id,
                title: direct.name,
                body: direct.preview,
                time: direct.time,
                page: "im-chat",
                tag: id == "hubdm" ? CheinCopy(zh: "官方", en: "Official") : nil,
                unread: direct.unread > 0 && !session.readDirects.contains(id),
                kind: "conv"
            )
        }
        let notes: [InboxItem] = [
            InboxItem(id: "n1", title: CheinCopy(zh: "阿柚 赞了你的帖文", en: "Ayou liked your post"), body: CheinCopy(zh: "外滩夜行：第三个线索在老码头", en: "Bund Night Walk: the third clue is at Old Dock"), time: CheinCopy(zh: "2 分钟前", en: "2 min ago"), page: "square", tag: nil, unread: true, kind: "noteAct"),
            InboxItem(id: "n2", title: CheinCopy(zh: "林野 评论了你的帖文", en: "Lin Ye commented on your post"), body: CheinCopy(zh: "「第三个线索我也找到了！老码头那家咖啡店门口。」", en: "\"I found the third clue too! In front of the coffee shop at Old Dock.\""), time: CheinCopy(zh: "18 分钟前", en: "18 min ago"), page: "square", tag: nil, unread: true, kind: "noteAct"),
            InboxItem(id: "n9", title: CheinCopy(zh: "群主 在 #闲聊 提到了你", en: "The owner mentioned you in #chat"), body: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight @Explorer remember to bring last time's clear card"), time: CheinCopy(zh: "27 分钟前", en: "27 min ago"), page: "channel-chat", tag: nil, unread: true, kind: "noteAct"),
            InboxItem(id: "s1", title: CheinCopy(zh: "阿柚", en: "Ayou"), body: CheinCopy(zh: "组队邀请 · 苏州河胶片计划 · 周六 14:00", en: "Team invite · Suzhou Creek Film Project · Sat 14:00"), time: CheinCopy(zh: "42 分钟前", en: "42 min ago"), page: "im-chat", tag: CheinCopy(zh: "已发送", en: "Sent"), unread: false, kind: "sent"),
            InboxItem(id: "n3", title: CheinCopy(zh: "外滩夜行 明晚 19:30 开始", en: "Bund Night Walk starts tomorrow at 19:30"), body: CheinCopy(zh: "请提前 15 分钟到老码头集合，电子票已在票夹里。", en: "Meet at Old Dock 15 minutes early. Your e-ticket is in your wallet."), time: CheinCopy(zh: "20:28", en: "20:28"), page: "ticket-detail", tag: CheinCopy(zh: "系统", en: "System"), unread: true, kind: "note"),
            InboxItem(id: "s2", title: CheinCopy(zh: "林野", en: "Lin Ye"), body: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部 · 48 小时内有效", en: "Server invite · Bund Night Walk Club · valid for 48 hours"), time: CheinCopy(zh: "15:10", en: "15:10"), page: "im-chat", tag: CheinCopy(zh: "待接受", en: "Awaiting reply"), unread: false, kind: "pending"),
            InboxItem(id: "iv1", title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), body: CheinCopy(zh: "邀请你合作 · 外滩夜行", en: "invited you to collaborate · Bund Night Walk"), time: CheinCopy(zh: "14:30", en: "14:30"), page: "topic-detail", tag: CheinCopy(zh: "待确认", en: "Pending"), unread: true, kind: "invite"),
            InboxItem(id: "n10", title: CheinCopy(zh: "退款已到账 ¥68", en: "Refund of ¥68 received"), body: CheinCopy(zh: "苏州河胶片计划 · 已原路退回微信支付", en: "Suzhou Creek Film Project · Refunded to WeChat Pay"), time: CheinCopy(zh: "昨天", en: "Yesterday"), page: "order-list", tag: CheinCopy(zh: "系统", en: "System"), unread: false, kind: "note"),
            InboxItem(id: "n4", title: CheinCopy(zh: "小北 关注了你", en: "Xiao Bei followed you"), body: CheinCopy(zh: "来自 苏州河摄影社", en: "From Suzhou Creek Photo Club"), time: CheinCopy(zh: "昨天", en: "Yesterday"), page: "friend-profile", tag: nil, unread: false, kind: "noteAct"),
            InboxItem(id: "n5", title: CheinCopy(zh: "外滩夜行俱乐部 通过了你的加入申请", en: "Bund Night Walk Club approved your join request"), body: CheinCopy(zh: "现在可以在频道里和成员聊天、报名近期团了。", en: "You can now chat with members and sign up for upcoming groups in the channel."), time: CheinCopy(zh: "昨天", en: "Yesterday"), page: "club-detail", tag: CheinCopy(zh: "系统", en: "System"), unread: false, kind: "note"),
            InboxItem(id: "s3", title: CheinCopy(zh: "小北", en: "Xiao Bei"), body: CheinCopy(zh: "杭州的路线我整理好了，发你看看", en: "I've put together the Hangzhou route, sending it over"), time: CheinCopy(zh: "周三", en: "Wed"), page: "im-chat", tag: CheinCopy(zh: "发送失败", en: "Not sent"), unread: false, kind: "failed"),
            InboxItem(id: "n7", title: CheinCopy(zh: "商家入驻申请 审核中", en: "Merchant application Under review"), body: CheinCopy(zh: "河畔咖啡 · 资料初审预计 1–3 个工作日。", en: "Riverside Cafe · Initial review takes 1-3 business days."), time: CheinCopy(zh: "周二", en: "Tue"), page: "merchant-intro", tag: CheinCopy(zh: "系统", en: "System"), unread: false, kind: "note"),
            InboxItem(id: "n6", title: CheinCopy(zh: "圣诞颂歌 · 城市夜游 即将开放报名", en: "Christmas Carol · City night walk opens for sign-up soon"), body: CheinCopy(zh: "12月15日 10:00 开放报名，先收藏不错过。", en: "Signup opens Dec 15 at 10:00. Save it so you don't miss it."), time: CheinCopy(zh: "周一", en: "Monday"), page: "activity-list", tag: CheinCopy(zh: "系统", en: "System"), unread: false, kind: "note"),
            InboxItem(id: "iv2", title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), body: CheinCopy(zh: "合作邀请 · 苏州河胶片计划", en: "Collaboration invite · Suzhou Creek Film Project"), time: CheinCopy(zh: "周日", en: "Sunday"), page: "topic-detail", tag: CheinCopy(zh: "已接受", en: "Accepted"), unread: false, kind: "outvite"),
            InboxItem(id: "iv3", title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), body: CheinCopy(zh: "合作邀请 · 街头寻味猎人", en: "Collaboration invite · Street Food Hunter"), time: CheinCopy(zh: "11月30日", en: "Nov 30"), page: "topic-detail", tag: CheinCopy(zh: "已拒绝", en: "Declined"), unread: false, kind: "outvite")
        ]
        let order = ["n1", "n2", "you", "n9", "s1", "n3", "s2", "iv1", "sys", "lin", "n10", "n4", "n5", "s3", "bei", "n7", "hubdm", "n6", "iv2", "iv3"]
        let byID = Dictionary(uniqueKeysWithValues: notes.map { ($0.id, $0) })
        return order.compactMap { id in
            if let direct = dm(id) { return direct }
            return byID[id]
        }
    }
}

private final class ChannelInbox: ObservableObject {
    @Published var hidden: Set<String> = []
    @Published var read: Set<String> = []
    @Published var sent: [String: String] = [:]
}

private struct InboxItem: Identifiable {
    let id: String
    let title: CheinCopy
    let body: CheinCopy
    let time: CheinCopy
    let page: String
    let tag: CheinCopy?
    let unread: Bool
    let kind: String
}

private struct InboxSwipeAction: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var deletes = false
    let run: () -> Void
}

private struct InboxSwipe<Content: View>: View {
    let actions: [InboxSwipeAction]
    let onTap: () -> Void
    let onHold: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var offset: CGFloat = 0
    @State private var dragging = false
    @State private var held = false
    @State private var down = false
    @State private var wait: Task<Void, Never>?

    private var revealed: CGFloat { CheinHit.minimum * CGFloat(max(actions.count, 1)) }

    var body: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 0) {
                ForEach(actions) { action in
                    Button {
                        action.run()
                        withAnimation(reduce ? nil : CheinMotion.swipeBackCancel) { offset = 0 }
                    } label: {
                        Text(action.title.text(lang))
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.horizontal, CheinRadius.xs)
                    }
                    .buttonStyle(L01RootMinePressStyle())
                    .frame(width: CheinHit.minimum)
                    .background(action.deletes ? CheinColor.destructive : CheinColor.secondaryFill)
                }
            }
            content()
                .scaleEffect(reduce || !down ? 1 : 0.94)
                .animation(reduce ? nil : CheinMotion.press, value: down)
                .offset(x: offset)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let dx = value.translation.width
                            let dy = value.translation.height
                            if wait == nil && !dragging {
                                down = true
                                held = false
                                wait = Task {
                                    try? await Task.sleep(nanoseconds: UInt64(L01Time.pressHold * 1_000_000_000))
                                    guard !Task.isCancelled, !dragging else { return }
                                    held = true
                                    down = false
                                    onHold()
                                }
                            }
                            if abs(dx) > CheinSpace.side && abs(dx) > abs(dy) {
                                dragging = true
                                wait?.cancel()
                                down = false
                                offset = min(0, dx)
                            }
                        }
                        .onEnded { value in
                            let wasHold = held
                            let wasDrag = dragging
                            wait?.cancel()
                            wait = nil
                            down = false
                            held = false
                            dragging = false
                            if wasHold { return }
                            if wasDrag {
                                if value.translation.width < -revealed, let deleting = actions.last(where: \.deletes) {
                                    deleting.run()
                                    offset = 0
                                } else if value.translation.width < -CheinSpace.hit {
                                    withAnimation(reduce ? nil : CheinMotion.swipeBackFinish) { offset = -revealed }
                                } else {
                                    withAnimation(reduce ? nil : CheinMotion.swipeBackCancel) { offset = 0 }
                                }
                            } else if abs(value.translation.width) < CheinSpace.side {
                                onTap()
                            }
                        }
                )
        }
        .clipped()
    }
}



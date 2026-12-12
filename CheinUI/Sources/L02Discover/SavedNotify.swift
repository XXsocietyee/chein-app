import SwiftUI
import CheinDesign

struct L02MyLikes: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0
    @State private var phase = ""
    @State private var share: String?
    @State private var menu: String?
    @State private var recommend = false
    @State private var pending: String?

    private var live: String { phase.isEmpty ? state : phase }
    private let tabs: [CheinCopy] = [
        .init(zh: "帖文", en: "Posts"),
        .init(zh: "主题", en: "Themes"),
        .init(zh: "据点", en: "Spots")
    ]

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer()
                        L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { recommend = true }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L02LargeTitle(title: CheinCopy(zh: "我的收藏", en: "Saved").text(lang))
                    if live == "signed-out" {
                        L02StateBox(
                            title: CheinCopy(zh: "登录后查看收藏", en: "Log in to see saved items").text(lang),
                            detail: CheinCopy(zh: "帖文、主题和据点会留在这台设备上。", en: "Posts, themes, and spots stay on this device.").text(lang),
                            action: { session.open("login") },
                            actionTitle: L02Copy.login.text(lang)
                        )
                    } else if live == "loading" || live == "refreshing" {
                        L02Skeleton().padding(.horizontal, CheinSpace.side)
                        L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                        if live == "refreshing" {
                            Text(CheinCopy(zh: "正在刷新", en: "Refreshing").text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .padding(.horizontal, CheinSpace.side)
                        }
                    } else if live == "error" {
                        L02StateBox(title: CheinCopy(zh: "收藏加载失败", en: "Couldn't load saved items").text(lang), detail: L02Copy.net.text(lang), action: { phase = "normal" }, actionTitle: L02Copy.retry.text(lang))
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinSpace.cardGap) {
                                ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                                    L02ChipButton(title: item.text(lang), isOn: tab == index) { tab = index }
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                        if live == "partial" {
                            L02Banner(text: CheinCopy(zh: "刷新没有成功，先显示上次的收藏", en: "Refresh didn’t succeed. Showing the last saved list.").text(lang), actionTitle: L02Copy.retry.text(lang)) {
                                phase = "normal"
                            }
                        }
                        list
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            if recommend {
                L02ConfirmCard(
                    title: CheinCopy(zh: "收藏与推荐", en: "Saved and recommendations").text(lang),
                    message: CheinCopy(zh: "收藏只保存在这台设备。打开推荐后，首页会参考你收藏过的主题。", en: "Saved items stay on this device. With recommendations on, Home can use themes you saved.").text(lang),
                    confirm: L02Copy.gotIt.text(lang),
                    cancel: nil,
                    onConfirm: { recommend = false },
                    onCancel: { recommend = false }
                )
            }
            if share != nil {
                L02SharePanel(onClose: { share = nil }) { outcome in
                    share = nil
                    session.say(outcome, lang)
                }
            }
            if let id = pending {
                L02ConfirmCard(
                    title: CheinCopy(zh: "取消收藏？", en: "Remove from saved?").text(lang),
                    message: CheinCopy(zh: "可以从列表里再收藏回来。", en: "You can save it again from the list.").text(lang),
                    confirm: CheinCopy(zh: "取消收藏", en: "Unsave").text(lang),
                    cancel: L02Copy.cancel.text(lang),
                    onConfirm: {
                        pending = nil
                        unsave(id)
                    },
                    onCancel: { pending = nil }
                )
            }
            if let id = menu {
                L02Menu(
                    title: CheinCopy(zh: "收藏操作", en: "Saved actions").text(lang),
                    rows: [
                        (L02Copy.share.text(lang), false, { menu = nil; share = id }),
                        (CheinCopy(zh: "取消收藏", en: "Unsave").text(lang), true, { menu = nil; pending = id })
                    ],
                    onClose: { menu = nil }
                )
            }
        }
        .l02Screen()
        .task(id: live) {
            guard live == "refreshing" else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            if live == "refreshing" { phase = "normal" }
        }
    }

    @ViewBuilder
    private var list: some View {
        if live == "empty" || currentIDs.isEmpty {
            L02StateBox(
                title: emptyTitle.text(lang),
                detail: emptyDetail.text(lang),
                action: { session.open(tab == 0 ? "clubs" : "topic-list") },
                actionTitle: tab == 0 ? CheinCopy(zh: "去逛逛", en: "Have a look").text(lang) : CheinCopy(zh: "去看主题", en: "Browse themes").text(lang),
                primary: false
            )
        } else if tab == 0 {
            ForEach(L02Favs.posts.filter { !session.hiddenFavs.contains($0.id) }) { post in
                L02SwipeRow { unsave(post.id) } content: {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        CheinThreadPost(name: post.who.text(lang), body: post.text.text(lang), meta: post.when.text(lang))
                        HStack {
                            Text(CheinCopy(zh: "赞 \(post.likes) · 评论 \(post.comments)", en: "Likes \(post.likes) · Comments \(post.comments)").text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                            Spacer()
                            L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { menu = post.id }
                            L02IconButton(system: "square.and.arrow.up", label: L02Copy.share) { share = post.id }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        } else {
            let rows = tab == 1 ? L02Favs.topics : L02Favs.nodes
            ForEach(rows.filter { !session.hiddenFavs.contains($0.id) }) { item in
                L02SwipeRow { unsave(item.id) } content: {
                    HStack(spacing: 0) {
                        CheinRow(item.name.text(lang), subtitle: item.type.text(lang)) { session.open(item.page) }
                        L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { menu = item.id }
                    }
                }
            }
        }
    }

    private var currentIDs: [String] {
        let source: [String]
        if tab == 0 { source = L02Favs.posts.map(\.id) }
        else if tab == 1 { source = L02Favs.topics.map(\.id) }
        else { source = L02Favs.nodes.map(\.id) }
        return source.filter { !session.hiddenFavs.contains($0) }
    }

    private var emptyTitle: CheinCopy {
        switch tab {
        case 1: return CheinCopy(zh: "还没有收藏主题", en: "No saved themes yet")
        case 2: return CheinCopy(zh: "还没有收藏据点", en: "No saved spots yet")
        default: return CheinCopy(zh: "还没有收藏帖文", en: "No saved posts yet")
        }
    }

    private var emptyDetail: CheinCopy {
        switch tab {
        case 1: return CheinCopy(zh: "看到想走的路线时，点收藏就会出现在这里。", en: "When a route looks good, save it and it shows up here.")
        case 2: return CheinCopy(zh: "店和据点收藏后会出现在这里。", en: "Shops and spots you save show up here.")
        default: return CheinCopy(zh: "看到想留住的帖文，点收藏就会出现在这里。", en: "Save a post you want to keep and it shows up here.")
        }
    }

    private func unsave(_ id: String) {
        session.hiddenFavs.insert(id)
        session.beginUndo(L02Copy.favRemoved) {
            session.hiddenFavs.remove(id)
        }
    }
}

struct L02Notifications: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0
    @State private var phase = ""
    @State private var menu = false
    @State private var pending: String?
    @State private var askPush = false

    private var live: String { phase.isEmpty ? state : phase }
    private let tabs: [CheinCopy] = [
        .init(zh: "全部", en: "All"),
        .init(zh: "互动", en: "Activity"),
        .init(zh: "活动", en: "Events"),
        .init(zh: "系统", en: "System")
    ]

    private var rows: [L02Notice] {
        session.notices.filter { tab == 0 || $0.kind == tab }
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer()
                        L02IconButton(system: "gearshape", label: CheinCopy(zh: "通知设置", en: "Notification settings")) {
                            session.open("notify-settings")
                        }
                        L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { menu = true }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L02LargeTitle(
                        title: CheinCopy(zh: "通知", en: "Notifications").text(lang),
                        subtitle: session.unread > 0 ? CheinCopy(zh: "\(session.unread) 条未读", en: "\(session.unread) unread").text(lang) : nil
                    )
                    if live == "offline" {
                        L02Banner(text: L02Copy.offline.text(lang), actionTitle: L02Copy.retry.text(lang)) { phase = "normal" }
                    }
                    if live == "signed-out" {
                        L02StateBox(
                            title: CheinCopy(zh: "登录后查看通知", en: "Log in to see notifications").text(lang),
                            detail: CheinCopy(zh: "互动、活动和系统消息会集中在这里。", en: "Likes, events, and system messages collect here.").text(lang),
                            action: { session.open("login") },
                            actionTitle: L02Copy.login.text(lang)
                        )
                    } else if live == "loading" {
                        L02Skeleton().padding(.horizontal, CheinSpace.side)
                        L02Skeleton().padding(.horizontal, CheinSpace.side)
                    } else if live == "error" {
                        L02StateBox(title: CheinCopy(zh: "通知加载失败", en: "Couldn't load notifications").text(lang), detail: L02Copy.net.text(lang), action: { phase = "normal" }, actionTitle: L02Copy.retry.text(lang))
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinSpace.cardGap) {
                                ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                                    L02ChipButton(title: item.text(lang), isOn: tab == index) { tab = index }
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                        if live == "normal", !session.pushOn {
                            HStack(spacing: CheinSpace.side) {
                                Text(CheinCopy(zh: "打开推送，活动开始前会提醒你。", en: "Turn on push so we can remind you before an event starts.").text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .l02Wrap()
                                L02Pill(title: CheinCopy(zh: "打开", en: "Turn on").text(lang)) { askPush = true }
                            }
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                            .padding(.horizontal, CheinSpace.side)
                        }
                        if live == "empty" || rows.isEmpty {
                            L02StateBox(
                                title: CheinCopy(zh: "还没有通知", en: "No notifications yet").text(lang),
                                detail: CheinCopy(zh: "互动和活动消息会出现在这里。", en: "Likes, comments, and event updates show up here.").text(lang),
                                action: { session.open("home") },
                                actionTitle: CheinCopy(zh: "去逛逛", en: "Have a look").text(lang),
                                primary: false
                            )
                        } else {
                            ForEach(rows) { item in
                                L02SwipeRow { session.removeNotice(item.id) } content: {
                                    noticeRow(item)
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            if menu {
                L02Menu(
                    title: CheinCopy(zh: "通知操作", en: "Notification actions").text(lang),
                    rows: [
                        (CheinCopy(zh: "全部标为已读", en: "Mark all as read").text(lang), false, {
                            menu = false
                            session.markAllRead()
                            session.say(CheinCopy(zh: "已全部标为已读", en: "All marked as read"), lang)
                        })
                    ],
                    onClose: { menu = false }
                )
            }
            if let id = pending {
                L02ConfirmCard(
                    title: CheinCopy(zh: "删除这条通知？", en: "Delete this notification?").text(lang),
                    message: CheinCopy(zh: "删除后可以在 4 秒内撤销。", en: "You can undo this for 4 seconds.").text(lang),
                    confirm: L02Copy.delete.text(lang),
                    cancel: L02Copy.cancel.text(lang),
                    onConfirm: {
                        pending = nil
                        session.removeNotice(id)
                    },
                    onCancel: { pending = nil }
                )
            }
            if askPush {
                L02ConfirmCard(
                    title: CheinCopy(zh: "打开推送通知？", en: "Turn on push notifications?").text(lang),
                    message: CheinCopy(zh: "活动开始、报名和互动会发到系统通知。", en: "Event start, sign-up, and social updates go to system notifications.").text(lang),
                    confirm: CheinCopy(zh: "打开", en: "Turn on").text(lang),
                    cancel: L02Copy.notNow.text(lang),
                    onConfirm: {
                        askPush = false
                        session.pushOn = true
                        session.say(CheinCopy(zh: "已打开推送通知", en: "Push notifications on"), lang)
                    },
                    onCancel: { askPush = false }
                )
            }
        }
        .l02Screen()
    }

    private func noticeRow(_ item: L02Notice) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: item.symbol)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    Text(item.title.text(lang))
                        .font(.chein(.body, weight: item.unread ? .bold : .regular))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Spacer(minLength: CheinSpace.side)
                    if item.unread {
                        Circle().fill(CheinColor.sealInk).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    }
                }
                Text(item.body.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                Text(item.when.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                HStack {
                    L02TextButton(title: CheinCopy(zh: "标为已读", en: "Mark as read").text(lang)) {
                        session.markRead(item.id)
                        session.say(CheinCopy(zh: "已标为已读", en: "Marked as read"), lang)
                    }
                    .disabled(!item.unread)
                    .opacity(item.unread ? 1 : 0.35)
                    L02TextButton(title: L02Copy.delete.text(lang)) { pending = item.id }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
        .onTapGesture {
            session.markRead(item.id)
            if item.page == "merchant-intro" {
                session.open(item.page, state: item.param.isEmpty ? "applied" : item.param)
            } else {
                session.open(item.page)
            }
        }
    }
}

struct L02NotifySettings: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var flags: [String: Bool] = [:]
    @State private var quiet = false

    private var denied: Bool { state == "denied" }
    private var reason: String { CheinCopy(zh: "已在系统设置中关闭", en: "Turned off in system settings").text(lang) }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer()
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L02LargeTitle(title: CheinCopy(zh: "通知设置", en: "Notification settings").text(lang))
                    if denied {
                        L02Banner(text: reason)
                    }
                    toggleRow(CheinCopy(zh: "允许推送通知", en: "Allow push notifications"), key: "push", bound: session.pushOn) { next in
                        session.pushOn = next
                        session.say(next ? CheinCopy(zh: "已打开推送通知", en: "Push notifications on") : CheinCopy(zh: "已关闭推送通知", en: "Push notifications off"), lang)
                    }
                    Button {
                        quiet = true
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                Text(CheinCopy(zh: "勿扰时段", en: "Quiet hours").text(lang))
                                    .font(.chein(.body))
                                    .foregroundStyle(CheinColor.textPrimary)
                                Text((session.quietLabel ?? L02Copy.off).text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .buttonStyle(.plain)
                    .disabled(denied)
                    if denied {
                        Text(reason)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    ForEach(Array(L02NotifyGroups.rows.enumerated()), id: \.offset) { _, group in
                        Text(group.0.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinSpace.side)
                        ForEach(Array(group.1.enumerated()), id: \.offset) { _, row in
                            toggleRow(row.0, subtitle: row.1.zh.isEmpty ? nil : row.1, key: row.0.zh, bound: row.2) { next in
                                session.say(CheinCopy(zh: "\(next ? "已打开" : "已关闭")\(row.0.zh)", en: "\(next ? "On" : "Off"): \(row.0.en)"), lang)
                            }
                        }
                    }
                    Text(CheinCopy(zh: "小程序订阅消息和灵动岛提醒跟随系统，不在这里开关。", en: "Mini-program subscription messages and Live Activity follow the system and are not switched here.").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                        .padding(CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            if quiet {
                L02Cover(title: CheinCopy(zh: "勿扰时段", en: "Quiet hours").text(lang), onClose: { quiet = false }) {
                    ForEach([L02Copy.off, L02Copy.quietNight, L02Copy.quietLate], id: \.zh) { item in
                        CheinRow(item.text(lang), value: (session.quietLabel?.zh ?? L02Copy.off.zh) == item.zh ? "✓" : nil) {
                            session.quietLabel = item.zh == L02Copy.off.zh ? nil : item
                            quiet = false
                            session.say(CheinCopy(zh: "已设为\(item.zh)", en: "Set to \(item.en)"), lang)
                        }
                    }
                }
            }
        }
        .l02Screen(.settings)
        .onAppear {
            if flags.isEmpty {
                for group in L02NotifyGroups.rows {
                    for row in group.1 { flags[row.0.zh] = row.2 }
                }
            }
            if state == "quiet", session.quietLabel == nil {
                session.quietLabel = L02Copy.quietNight
            }
        }
    }

    private func toggleRow(_ title: CheinCopy, subtitle: CheinCopy? = nil, key: String, bound: Bool, change: @escaping (Bool) -> Void) -> some View {
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Toggle(isOn: Binding(
                get: { denied ? false : (flags[key] ?? bound) },
                set: { value in
                    guard !denied else { return }
                    flags[key] = value
                    change(value)
                }
            )) {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(title.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    if let subtitle {
                        Text(subtitle.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l02Wrap()
                    }
                }
            }
            .tint(CheinColor.primaryFill)
            .disabled(denied)
            .frame(minHeight: CheinSpace.rowHeight)
            if denied {
                Text(reason)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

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
    @State private var liked: Set<String> = []

    private var live: String { phase.isEmpty ? state : phase }
    private let tabs: [CheinCopy] = [
        .init(zh: "帖文", en: "Posts"),
        .init(zh: "主题", en: "Themes"),
        .init(zh: "据点", en: "Stronghold")
    ]

    private var showNote: Bool { live == "normal" || live == "refreshing" || live == "partial" }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer(minLength: CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L02LargeTitle(title: CheinCopy(zh: "我的收藏", en: "Saved").l02(lang))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                                L02ChipButton(title: item.l02(lang), isOn: tab == index) { tab = index }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    if showNote {
                        Button { recommend = true } label: {
                            HStack(spacing: CheinSpace.cardGap) {
                                Text(CheinCopy(zh: "推荐说明", en: "About recommendations").l02(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .l02Wrap()
                                Image(systemName: "info.circle")
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L02SearchPressStyle())
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityLabel(Text(CheinCopy(zh: "查看推荐说明", en: "View recommendation info").l02(lang)))
                    }
                    pane
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            if recommend {
                L02ConfirmCard(
                    title: CheinCopy(zh: "收藏与推荐", en: "Saved and recommendations").l02(lang),
                    message: CheinCopy(zh: "推荐会参考你的浏览、点赞等行为。取消收藏只会把内容从这里移除，不会撤回已经记录的推荐兴趣。目前还不能设置推荐偏好，也不能把某个内容排除出推荐。", en: "Recommendations draw on your browsing, likes, and similar activity. Unsaving only removes the item from here; it doesn't undo recorded interest. You can't yet set recommendation preferences or exclude specific items.").l02(lang),
                    confirm: L02Copy.gotIt.l02(lang),
                    cancel: nil,
                    onConfirm: { recommend = false },
                    onCancel: { recommend = false }
                )
                .l02Pop(onDismiss: { recommend = false })
                .transition(.scale.combined(with: .opacity))
            }
            if share != nil {
                L02SharePanel(onClose: { share = nil }) { outcome in
                    share = nil
                    session.say(outcome, lang)
                }
                .l02Sheet(onDismiss: { share = nil })
                .transition(.move(edge: .bottom))
            }
            if let id = menu {
                L02Menu(
                    title: CheinCopy(zh: "帖文操作", en: "Post actions").l02(lang),
                    rows: [
                        (CheinCopy(zh: "取消收藏", en: "Remove from favorites").l02(lang), true, {
                            menu = nil
                            unsave(id)
                        })
                    ],
                    onClose: { menu = nil }
                )
                .l02Pop(onDismiss: { menu = nil })
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: recommend)
        .animation(CheinMotion.sheet, value: share)
        .animation(CheinMotion.pop, value: menu)
        .l02Screen()
        .l02EdgeBack { session.pop() }
        .task(id: live) {
            guard live == "refreshing" else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            if live == "refreshing" { phase = "normal" }
        }
    }

    @ViewBuilder
    private var pane: some View {
        if live == "signed-out" {
            L02StateBox(
                title: CheinCopy(zh: "登录后查看收藏", en: "Log in to view saved items").l02(lang),
                detail: CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Log in to Chein to sync your Tickets wallet, clubs, and city stamps").l02(lang),
                action: { session.open(CheinLink.to("login")) },
                actionTitle: L02Copy.login.l02(lang)
            )
        } else if live == "loading" {
            L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
            L02Skeleton(tall: tab != 0).padding(.horizontal, CheinSpace.side)
        } else if live == "error" {
            L02StateBox(title: CheinCopy(zh: "收藏加载失败", en: "Couldn't load saved items").l02(lang), detail: L02Copy.net.l02(lang), action: { phase = "normal" }, actionTitle: L02Copy.retry.l02(lang))
        } else if live == "empty" || currentIDs.isEmpty {
            L02StateBox(
                title: emptyTitle.l02(lang),
                detail: "",
                action: { session.open(tab == 0 ? CheinLink.to("clubs") : CheinLink.to("topic-list")) },
                actionTitle: tab == 0 ? CheinCopy(zh: "去俱乐部看看", en: "Check out clubs").l02(lang) : CheinCopy(zh: "去发现主题", en: "Discover themes").l02(lang),
                primary: false
            )
        } else {
            if live == "refreshing" {
                HStack(spacing: CheinSpace.cardGap) {
                    ProgressView()
                    Text(CheinCopy(zh: "正在更新收藏…", en: "Updating saved items…").l02(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinSpace.cardGap)
                .frame(maxWidth: .infinity)
                .background(CheinColor.surface, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
            }
            if live == "partial" {
                L02Banner(text: CheinCopy(zh: "刷新没有成功，显示的是上次的收藏", en: "Refresh failed. Showing your last saved items.").l02(lang), actionTitle: L02Copy.retry.l02(lang)) {
                    phase = "normal"
                }
            }
            list
            Text(loadedLine.l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var list: some View {
        if tab == 0 {
            ForEach(L02Favs.posts.filter { !session.hiddenFavs.contains($0.id) }) { post in
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack(spacing: CheinSpace.side) {
                        Circle().fill(CheinColor.secondaryFill).frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                        Text(post.who.l02(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        Spacer(minLength: CheinSpace.side)
                        L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { menu = post.id }
                    }
                    Text(post.text.l02(lang))
                        .accessibilityLabel(Text(CheinCopy(zh: "查看收藏的动态", en: "View saved updates").l02(lang)))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    ZStack {
                        CheinColor.secondaryFill
                        Image(systemName: "photo")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                    HStack(spacing: CheinSpace.sectionTop) {
                        Button {
                            if liked.contains(post.id) {
                                liked.remove(post.id)
                            } else {
                                liked.insert(post.id)
                            }
                        } label: {
                            HStack(spacing: CheinSpace.cardGap / 2) {
                                Image(systemName: liked.contains(post.id) ? "heart.fill" : "heart")
                                    .foregroundStyle(liked.contains(post.id) ? CheinColor.sealInk : CheinColor.textSecondary)
                                Text("\(post.likes + (liked.contains(post.id) ? 1 : 0))")
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L02SearchPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "点赞", en: "Like").l02(lang)))
                        Button { session.open(CheinLink.to("square")) } label: {
                            HStack(spacing: CheinSpace.cardGap / 2) {
                                Image(systemName: "bubble.right")
                                Text("\(post.comments)")
                                    .font(.chein(.footnote))
                            }
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L02SearchPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "评论", en: "Comments").l02(lang)))
                        Spacer(minLength: CheinSpace.side)
                        L02IconButton(system: "square.and.arrow.up", label: L02Copy.share) { share = post.id }
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
                .onTapGesture { session.open(CheinLink.to("square")) }
            }
        } else {
            let rows = tab == 1 ? L02Favs.topics : L02Favs.nodes
            ForEach(rows.filter { !session.hiddenFavs.contains($0.id) }) { item in
                ZStack(alignment: .bottomLeading) {
                    CheinColor.secondaryFill
                    LinearGradient(colors: [.clear, CheinColor.ground.opacity(0.85)], startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text(item.name.l02(lang))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        Text(item.type.l02(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l02Wrap()
                    }
                    .padding(CheinSpace.side)
                    .padding(.trailing, CheinSpace.rowHeight * 2)
                    HStack(spacing: CheinSpace.cardGap) {
                        L02IconButton(system: "square.and.arrow.up", label: CheinCopy(zh: "分享\(tab == 1 ? "主题" : "据点")", en: "Share \(tab == 1 ? "theme" : "stronghold")")) {
                            share = item.id
                        }
                        Button { unsave(item.id) } label: {
                            Image(systemName: "heart.fill")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.sealInk)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(L02SearchPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "取消收藏", en: "Remove from favorites").l02(lang)))
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
                .onTapGesture { openFav(item) }
                .accessibilityLabel(Text(CheinCopy(zh: "打开\(item.name.zh)", en: "Open \(item.name.en)").l02(lang)))
            }
        }
    }

    private var noun: CheinCopy {
        switch tab {
        case 1: return CheinCopy(zh: "主题", en: "themes")
        case 2: return CheinCopy(zh: "据点", en: "strongholds")
        default: return CheinCopy(zh: "帖文", en: "posts")
        }
    }

    private var loadedLine: CheinCopy {
        let enNoun: String
        switch tab {
        case 1: enNoun = "Themes"
        case 2: enNoun = "Stronghold"
        default: enNoun = "Posts"
        }
        return CheinCopy(zh: "已加载全部\(noun.zh)", en: "All loaded \(enNoun)")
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
        case 1: return CheinCopy(zh: "暂无收藏的主题", en: "No saved themes")
        case 2: return CheinCopy(zh: "暂无收藏的据点", en: "No saved strongholds")
        default: return CheinCopy(zh: "暂无收藏的帖文", en: "No saved posts")
        }
    }

    private func openFav(_ item: L02Fav) {
        switch item.kind {
        case "node": session.open(CheinLink.to("poi-detail"))
        default: session.open(CheinLink.to("topic-detail"))
        }
    }

    private func unsave(_ id: String) {
        session.hiddenFavs.insert(id)
        session.beginUndo(CheinCopy(zh: "已取消收藏", en: "Removed from saved")) {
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
    @State private var rowMenu: L02Notice?
    @State private var askPush = false
    @State private var pushDismissed = false
    @State private var confirmDelete: String?

    private var live: String { phase.isEmpty ? state : phase }
    private let tabs: [CheinCopy] = [
        .init(zh: "全部", en: "All"),
        .init(zh: "互动", en: "Social"),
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
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinBackButton { session.pop() }
                        Spacer(minLength: CheinSpace.side)
                        Text(CheinCopy(zh: "通知", en: "Notifications").l02(lang))
                            .font(.chein(.title3, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        Spacer(minLength: CheinSpace.side)
                        L02IconButton(system: "gearshape", label: CheinCopy(zh: "通知设置", en: "Notification settings")) {
                            session.open(CheinLink.to("notify-settings"))
                        }
                        L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { menu = true }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if live == "offline" {
                        L02Banner(text: L02Copy.offline.l02(lang), actionTitle: L02Copy.retry.l02(lang)) { phase = "normal" }
                    }
                    if live == "signed-out" {
                        L02StateBox(
                            title: CheinCopy(zh: "登录后查看", en: "Log in to view").l02(lang),
                            detail: CheinCopy(zh: "登录后查看点赞、评论和活动提醒", en: "Log in to view likes, comments, and event reminders").l02(lang),
                            action: { session.open(CheinLink.to("login")) },
                            actionTitle: L02Copy.login.l02(lang)
                        )
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinSpace.cardGap) {
                                ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                                    L02ChipButton(title: item.l02(lang), isOn: tab == index) { tab = index }
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                        if live == "normal", !session.pushOn, !pushDismissed {
                            pushCard
                        }
                        if live == "loading" {
                            L02Skeleton().padding(.horizontal, CheinSpace.side)
                            L02Skeleton().padding(.horizontal, CheinSpace.side)
                            L02Skeleton().padding(.horizontal, CheinSpace.side)
                        } else if live == "error" {
                            L02StateBox(title: CheinCopy(zh: "通知加载失败", en: "Couldn't load notifications").l02(lang), detail: L02Copy.net.l02(lang), action: { phase = "normal" }, actionTitle: L02Copy.retry.l02(lang))
                        } else if live == "empty" {
                            L02StateBox(
                                title: CheinCopy(zh: "还没有通知", en: "No notifications yet").l02(lang),
                                detail: CheinCopy(zh: "有人点赞、评论，或者你报名的活动快开始时，会在这里告诉你", en: "You'll be told here when someone likes or comments, or an event you signed up for is about to start").l02(lang),
                                action: {
                                    let home = CheinLink.to("home")
                                    session.open(home == "home" ? CheinLink.to("home-feed") : home)
                                },
                                actionTitle: CheinCopy(zh: "去逛逛", en: "Browse").l02(lang),
                                primary: false
                            )
                        } else if rows.isEmpty {
                            L02StateBox(title: CheinCopy(zh: "这里还没有通知", en: "No notifications here yet").l02(lang), detail: nil, action: nil, actionTitle: nil)
                        } else {
                            HStack(spacing: CheinSpace.side) {
                                Text(session.unread > 0 ? CheinCopy(zh: "\(session.unread) 条未读", en: "\(session.unread) unread").l02(lang) : CheinCopy(zh: "全部已读", en: "All read").l02(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .l02Wrap()
                                Spacer(minLength: CheinSpace.side)
                                L02Pill(title: CheinCopy(zh: "全部标为已读", en: "Mark all as read").l02(lang), filled: false) {
                                    session.markAllRead()
                                    session.say(CheinCopy(zh: "已全部标为已读", en: "All marked as read"), lang)
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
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
                    title: CheinCopy(zh: "更多", en: "More").l02(lang),
                    rows: [
                        (CheinCopy(zh: "全部标为已读", en: "Mark all as read").l02(lang), false, {
                            menu = false
                            session.markAllRead()
                            session.say(CheinCopy(zh: "已全部标为已读", en: "All marked as read"), lang)
                        }),
                        (CheinCopy(zh: "通知设置", en: "Notification settings").l02(lang), false, {
                            menu = false
                            session.open(CheinLink.to("notify-settings"))
                        })
                    ],
                    onClose: { menu = false }
                )
                .l02Pop(onDismiss: { menu = false })
                .transition(.scale.combined(with: .opacity))
            }
            if let item = rowMenu {
                L02Menu(
                    title: item.title.l02(lang),
                    rows: [
                        (CheinCopy(zh: "标为已读", en: "Mark as read").l02(lang), false, {
                            rowMenu = nil
                            session.markRead(item.id)
                            session.say(CheinCopy(zh: "已标为已读", en: "Marked as read"), lang)
                        }),
                        (CheinCopy(zh: "删除这条通知", en: "Delete this notification").l02(lang), true, {
                            let id = item.id
                            rowMenu = nil
                            confirmDelete = id
                        })
                    ],
                    onClose: { rowMenu = nil }
                )
                .l02Pop(onDismiss: { rowMenu = nil })
                .transition(.scale.combined(with: .opacity))
            }
            if let id = confirmDelete {
                L02ConfirmCard(
                    title: CheinCopy(zh: "删除这条通知？", en: "Delete this notification?").l02(lang),
                    message: CheinCopy(zh: "删除后可以撤销。", en: "You can undo this for a few seconds.").l02(lang),
                    confirm: L02Copy.delete.l02(lang),
                    cancel: L02Copy.cancel.l02(lang),
                    onConfirm: {
                        confirmDelete = nil
                        session.removeNotice(id)
                    },
                    onCancel: { confirmDelete = nil }
                )
                .l02Pop(onDismiss: { confirmDelete = nil })
                .transition(.scale.combined(with: .opacity))
            }
            if askPush {
                L02ConfirmCard(
                    title: CheinCopy(zh: "“城瘾”想给你发送通知", en: "“Chein” would like to send you notifications").l02(lang),
                    message: CheinCopy(zh: "通知可能包括提醒、声音和图标标记。可以在“设置”中更改。", en: "Notifications may include alerts, sounds, and icon badges. You can change this in Settings.").l02(lang),
                    confirm: L02Copy.allow.l02(lang),
                    cancel: L02Copy.dontAllow.l02(lang),
                    onConfirm: {
                        askPush = false
                        session.pushOn = true
                        session.say(CheinCopy(zh: "已打开推送通知", en: "Push notifications turned on"), lang)
                    },
                    onCancel: { askPush = false }
                )
                .l02Pop(onDismiss: { askPush = false })
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: menu)
        .animation(CheinMotion.pop, value: rowMenu?.id)
        .animation(CheinMotion.pop, value: confirmDelete)
        .animation(CheinMotion.pop, value: askPush)
        .l02EdgeBack { session.pop() }
        .l02Screen()
    }

    private var pushCard: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: "bell.fill")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.accent, in: CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(CheinCopy(zh: "打开推送，不错过集合时间", en: "Turn on notifications so you never miss a meetup").l02(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "报名成功、活动开始和退款进度会第一时间告诉你", en: "We'll tell you right away about sign-up confirmation, event starts, and refund progress").l02(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L02Pill(title: CheinCopy(zh: "打开", en: "Open").l02(lang), filled: true) {
                pushDismissed = true
                askPush = true
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.accent.opacity(0.16), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private func noticeRow(_ item: L02Notice) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: item.symbol)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(tint(item).opacity(0.9), in: Circle())
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Text(item.title.l02(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Spacer(minLength: CheinSpace.side)
                    Text(item.when.l02(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                }
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Text(item.body.l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { rowMenu = item }
                }
                if item.unread {
                    Circle().fill(CheinColor.accent).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").l02(lang)))
                }
            }
            if item.id == "n1" || item.id == "n2" || item.id == "n6" {
                ZStack {
                    CheinColor.secondaryFill
                    Image(systemName: "photo")
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                .clipShape(CheinRadius.continuous(CheinRadius.xs))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.cardGap)
        .contentShape(Rectangle())
        .onTapGesture {
            session.markRead(item.id)
            openNotice(item)
        }
    }

    private func openNotice(_ item: L02Notice) {
        let id: String
        switch item.page {
        case "square": id = CheinLink.to("square")
        case "ticket-detail": id = CheinLink.to("ticket-detail")
        case "friend-profile": id = CheinLink.to("friend-profile")
        case "club-detail": id = CheinLink.to("club-detail")
        case "activity-list": id = CheinLink.to("activity-list")
        case "merchant-intro": id = CheinLink.to("merchant-intro")
        case "topic-detail": id = CheinLink.to("topic-detail")
        default: id = CheinLink.to(item.page)
        }
        if item.page == "merchant-intro" {
            session.open(id, state: item.param.isEmpty ? "applied" : item.param)
        } else {
            session.open(id)
        }
    }

    private func tint(_ item: L02Notice) -> Color {
        switch item.symbol {
        case "heart": return CheinColor.sealInk
        case "bubble.left": return CheinColor.accent
        case "ticket": return CheinColor.success
        case "calendar": return CheinColor.sealInk
        case "person.3": return CheinColor.warning
        default: return CheinColor.textSecondary
        }
    }
}

struct L02NotifySettings: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var flags: [String: Bool] = [:]
    @State private var quiet = false
    @State private var phase = ""
    @State private var askSystem = false

    private var live: String { phase.isEmpty ? state : phase }
    private var denied: Bool { live == "denied" }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer(minLength: CheinSpace.side)
                        Text(CheinCopy(zh: "通知设置", en: "Notification settings").l02(lang))
                            .font(.chein(.title3, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        Spacer(minLength: CheinSpace.side)
                        Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if denied {
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            Image(systemName: "bell.slash")
                                .foregroundStyle(CheinColor.destructive)
                            Text(CheinCopy(zh: "系统通知已关闭，下面的提醒都收不到", en: "System notifications are off, so you won't get any reminders below").l02(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l02Wrap()
                            L02TextButton(title: CheinCopy(zh: "去打开", en: "Turn on").l02(lang)) { askSystem = true }
                        }
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                    }
                    VStack(spacing: 0) {
                        toggleRow(
                            CheinCopy(zh: "允许推送通知", en: "Allow push notifications"),
                            subtitle: denied ? CheinCopy(zh: "已在系统设置中关闭", en: "Turned off in system Settings") : CheinCopy(zh: "锁屏、横幅和灵动岛", en: "Lock Screen, banners, and Dynamic Island"),
                            symbol: "bell",
                            key: "push",
                            bound: session.pushOn
                        ) { next in
                            session.pushOn = next
                        }
                        Button { quiet = true } label: {
                            HStack(spacing: CheinSpace.side) {
                                Image(systemName: "clock")
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .foregroundStyle(CheinColor.textPrimary)
                                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                    Text(CheinCopy(zh: "勿扰时段", en: "Do Not Disturb hours").l02(lang))
                                        .font(.chein(.body))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .l02Wrap()
                                    Text((session.quietLabel ?? L02Copy.off).l02(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .l02Wrap()
                                }
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                        }
                        .buttonStyle(L02SearchPressStyle())
                        .disabled(denied)
                        .opacity(denied ? 0.45 : 1)
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    if denied {
                        Text(CheinCopy(zh: "已在系统设置中关闭", en: "Turned off in system Settings").l02(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l02Wrap()
                            .padding(.horizontal, CheinSpace.side)
                    }
                    ForEach(Array(L02NotifyGroups.rows.enumerated()), id: \.offset) { _, group in
                        Text(group.0.l02(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .l02Wrap()
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinSpace.side)
                        VStack(spacing: 0) {
                            ForEach(Array(group.1.enumerated()), id: \.offset) { _, row in
                                toggleRow(row.0, subtitle: row.1.zh.isEmpty ? nil : row.1, symbol: nil, key: row.0.zh, bound: row.2) { _ in }
                            }
                        }
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                    }
                    Text(CheinCopy(zh: "提醒和小程序的订阅消息一致；在 App 里通过推送送达，进行中的漫游会显示在灵动岛。", en: "Reminders match the mini program's subscription messages. In the app they arrive as push, and an ongoing roam shows in the Dynamic Island.").l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                        .padding(CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            if quiet {
                L02Cover(title: CheinCopy(zh: "勿扰时段", en: "Do Not Disturb hours").l02(lang), onClose: { quiet = false }) {
                    quietRow(L02Copy.off) {
                        session.quietLabel = nil
                        quiet = false
                        phase = "normal"
                    }
                    quietRow(L02Copy.quietNight) {
                        session.quietLabel = L02Copy.quietNight
                        quiet = false
                        phase = "quiet"
                    }
                    quietRow(L02Copy.quietLate) {
                        quiet = false
                        session.say(CheinCopy(zh: "已设为 23:00–09:00", en: "Set to 23:00–09:00"), lang)
                    }
                }
                .l02Pop(onDismiss: { quiet = false })
                .transition(.scale.combined(with: .opacity))
            }
            if askSystem {
                L02ConfirmCard(
                    title: CheinCopy(zh: "在“设置”中打开通知", en: "Turn on notifications in Settings").l02(lang),
                    message: CheinCopy(zh: "设置 › 城瘾 › 通知 › 允许通知", en: "Settings › Chein › Notifications › Allow Notifications").l02(lang),
                    confirm: L02Copy.settings.l02(lang),
                    cancel: L02Copy.cancel.l02(lang),
                    onConfirm: {
                        askSystem = false
                        phase = "normal"
                    },
                    onCancel: { askSystem = false }
                )
                .l02Pop(onDismiss: { askSystem = false })
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: quiet)
        .animation(CheinMotion.pop, value: askSystem)
        .l02Screen(.settings)
        .l02EdgeBack { session.pop() }
        .onAppear {
            if flags.isEmpty {
                flags["push"] = session.pushOn
                for group in L02NotifyGroups.rows {
                    for row in group.1 { flags[row.0.zh] = row.2 }
                }
            }
            if state == "quiet", session.quietLabel == nil {
                session.quietLabel = L02Copy.quietNight
            }
        }
    }

    private func quietRow(_ item: CheinCopy, action: @escaping () -> Void) -> some View {
        let selected = (session.quietLabel?.zh ?? L02Copy.off.zh) == item.zh
        return CheinRow(item.l02(lang), value: selected ? "✓" : nil, action: action)
    }

    private func toggleRow(_ title: CheinCopy, subtitle: CheinCopy?, symbol: String?, key: String, bound: Bool, change: @escaping (Bool) -> Void) -> some View {
        HStack(spacing: CheinSpace.side) {
            if let symbol {
                Image(systemName: symbol)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .foregroundStyle(CheinColor.textPrimary)
            }
            Toggle(isOn: Binding(
                get: { denied ? false : (flags[key] ?? bound) },
                set: { value in
                    guard !denied else { return }
                    flags[key] = value
                    change(value)
                }
            )) {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(title.l02(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    if let subtitle, !subtitle.zh.isEmpty || !subtitle.en.isEmpty {
                        Text(subtitle.l02(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l02Wrap()
                    }
                }
            }
            .tint(CheinColor.success)
            .disabled(denied)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .opacity(denied ? 0.45 : 1)
    }
}

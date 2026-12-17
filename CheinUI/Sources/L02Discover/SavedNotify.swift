import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// MARK: - 我的收藏 (my-likes) — proto/pages/home-search/social.js

struct L02MyLikes: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @State private var tab = 0
    @State private var phase = ""
    @State private var busy = false
    @State private var share = false
    @State private var postMenu: String?
    @State private var recommend = false
    @State private var liked: Set<String> = []
    @State private var scrolled = false
    @State private var offset: CGFloat = 0
    @State private var likeTaps = 0
    @State private var successTaps = 0
    /// Live 我的收藏 (nil = prototype sample data).
    @State private var livePosts: [L02PostCard]?
    @State private var liveTopics: [L02Fav]?

    private let space = "l02sn.likes"
    private var live: String { phase.isEmpty ? state : phase }
    private var showNote: Bool { live == "normal" || live == "refreshing" || live == "partial" }
    private var tabs: [String] {
        [L02Copy.posts.text(lang), L02Copy.themes.text(lang), CheinCopy(zh: "据点", en: "Stronghold").text(lang)]
    }

    var body: some View {
        ZStack(alignment: .top) {
            CheinAmbientGround()
            scroll
            L02SNNav(title: L02SNCopy.saved.text(lang), titleShown: L02SNLargeTitle.navShown(offset), scrolled: scrolled, onBack: { session.pop() }) {
                EmptyView()
            }
            .padding(.top, -CheinRadius.xs)
            overlays
        }
        .l02Screen()
        .onAppear(perform: openTab)
        .cheinHaptic(.light, trigger: likeTaps)
        .cheinHaptic(.success, trigger: successTaps)
        .task { await loadLive(first: true) }
        .task(id: live) {
            guard live == "refreshing", L02SocialLive.data == nil else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast / 2)
            if live == "refreshing" {
                withAnimation(CheinMotion.push) { phase = "normal" }
            }
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L02SNScrollProbe(space: space, scrolled: $scrolled)
                L02SNOffsetProbe(space: space, offset: $offset)
                L02SNLargeTitle(title: L02SNCopy.saved.text(lang), space: space, offset: offset)
                L02SNTabs(titles: tabs, selection: $tab, inactiveInk: CheinColor.textPrimary.opacity(0.72))
                    .padding(.top, CheinSpace.titleToContent)
                    .padding(.bottom, showNote ? 0 : CheinRadius.xs)
                if showNote { noteButton }
                pane
                    .id(tab)
                    .animation(CheinMotion.push, value: session.hiddenFavs)
            }
            .padding(.top, CheinHit.minimum)
            .padding(.bottom, CheinSpace.sectionTop * 2)
        }
        .coordinateSpace(.named(space))
        .refreshable { await pullRefresh() }
    }

    private var noteButton: some View {
        Button { recommend = true } label: {
            HStack(spacing: CheinRadius.xs / 2) {
                Text(CheinCopy(zh: "推荐说明", en: "About recommendations").text(lang))
                    .font(.chein(.footnote))
                Image(systemName: "info.circle")
                    .font(.chein(.caption))
            }
            .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "查看推荐说明", en: "View recommendation info").text(lang)))
    }

    @ViewBuilder
    private var overlays: some View {
        if recommend {
            L02SNDialog(
                title: CheinCopy(zh: "收藏与推荐", en: "Saved and recommendations"),
                message: CheinCopy(zh: "推荐会参考你的浏览、点赞等行为。取消收藏只会把内容从这里移除，不会撤回已经记录的推荐兴趣。目前还不能设置推荐偏好，也不能把某个内容排除出推荐。", en: "Recommendations draw on your browsing, likes, and similar activity. Unsaving only removes the item from here; it doesn't undo recorded interest. You can't yet set recommendation preferences or exclude specific items."),
                ok: L02Copy.gotIt,
                cancel: nil,
                onOK: {},
                onClose: { recommend = false }
            )
            .zIndex(3)
        }
        if let id = postMenu {
            L02SNActionSheet(
                title: L02SNCopy.postActions,
                rows: [L02SNSheetRow(title: L02SNCopy.unsave, destructive: true) { unsave(id) }],
                onClose: { postMenu = nil }
            )
            .zIndex(3)
        }
        if share {
            L02SharePanel(onClose: { share = false }) { outcome in
                share = false
                session.say(outcome, lang)
            }
            .zIndex(4)
            .transition(.opacity)
        }
    }

    // MARK: panes

    @ViewBuilder
    private var pane: some View {
        if live == "signed-out" {
            L02SNStateBox(
                symbol: "lock",
                title: CheinCopy(zh: "登录后查看收藏", en: "Log in to view saved items").text(lang),
                actionTitle: L02SNCopy.login.text(lang),
                action: { session.open(CheinLink.to("login")) }
            )
        } else if live == "error" {
            L02SNStateBox(
                symbol: "tray",
                title: CheinCopy(zh: "收藏加载失败", en: "Couldn't load saved items").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: busy,
                action: retry
            )
        } else if live == "loading" {
            skeletons
        } else if live == "empty" {
            L02SNStateBox(
                symbol: emptySymbol,
                title: emptyTitle.text(lang),
                actionTitle: tab == 0 ? CheinCopy(zh: "去俱乐部看看", en: "Check out clubs").text(lang) : CheinCopy(zh: "去发现主题", en: "Discover themes").text(lang),
                action: {
                    if tab == 0, let rootTab { rootTab("clubs", nil, nil) }
                    else { session.open(CheinLink.to(tab == 0 ? "clubs" : "topic-list")) }
                }
            )
        } else {
            content
        }
    }

    private var skeletons: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<(tab == 0 ? 2 : 3), id: \.self) { _ in
                L02SNShimmer(height: tab == 0 ? CheinSpace.rowHeight * 4 : favHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var content: some View {
        if live == "refreshing" {
            L02RefreshPill(text: CheinCopy(zh: "正在更新收藏…", en: "Updating saved items…").text(lang))
                .padding(.bottom, CheinRadius.xs)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
        if live == "partial" {
            L02SNBanner(
                symbol: "exclamationmark.triangle.fill",
                text: CheinCopy(zh: "刷新没有成功，显示的是上次的收藏", en: "Refresh failed. Showing your last saved items.").text(lang),
                actionTitle: L02Copy.retry.text(lang),
                action: retry,
                busy: busy
            )
            .padding(.bottom, CheinRadius.s)
        }
        if currentIDs.isEmpty {
            L02SNStateBox(symbol: "tray", title: emptyTitle.text(lang))
        } else {
            VStack(spacing: tab == 0 ? CheinRadius.s : CheinRadius.s + CheinRadius.xs / 4) {
                if tab == 0 {
                    ForEach(Array(visiblePosts.enumerated()), id: \.element.id) { index, post in
                        postCard(post)
                            .l02SNRise(index)
                            .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                    }
                } else {
                    ForEach(Array(visibleFavs.enumerated()), id: \.element.id) { index, item in
                        favCard(item)
                            .l02SNRise(index)
                            .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                    }
                }
            }
            Text(loadedLine.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinSpace.cardGap)
        }
    }

    // MARK: cards

    private func postCard(_ post: L02PostCard) -> some View {
        let on = liked.contains(post.id)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.s - CheinRadius.xs / 4) {
                CheinPicture(L02Pic.avatar)
                    .frame(width: CheinSpace.sectionTop + CheinRadius.xs / 2, height: CheinSpace.sectionTop + CheinRadius.xs / 2)
                    .clipShape(Circle())
                Text(post.who.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                L02SNGlassButton(system: "ellipsis", label: L02SNCopy.more) { postMenu = post.id }
            }
            Text(post.text.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineSpacing(CheinRadius.xs / 2)
                .l02Wrap()
                .padding(.vertical, CheinRadius.xs)
            L02LivePicture(url: post.imageURL, fallback: L02Pic.post(post.id))
                .frame(maxWidth: .infinity, minHeight: picHeight, maxHeight: picHeight)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
            HStack(spacing: CheinSpace.titleToContent - CheinRadius.xs / 4) {
                Button {
                    likeTaps += 1
                    withAnimation(CheinMotion.pop) {
                        if on { _ = liked.remove(post.id) } else { _ = liked.insert(post.id) }
                    }
                } label: {
                    lineLabel(on ? "heart.fill" : "heart", "\(post.likes + (on ? 1 : 0))", on ? CheinColor.sealInk : CheinColor.textSecondary)
                        .scaleEffect(on ? 1.06 : 1)
                }
                .buttonStyle(L02PressStyle(scale: 0.9))
                .accessibilityLabel(Text(CheinCopy(zh: "点赞", en: "Like").text(lang)))
                .accessibilityAddTraits(on ? .isSelected : [])
                Button { session.open(CheinLink.to("square"), item: post.id) } label: {
                    lineLabel("bubble.right", "\(post.comments)", CheinColor.textSecondary)
                }
                .buttonStyle(L02PressStyle(scale: 0.9))
                .accessibilityLabel(Text(CheinCopy(zh: "评论", en: "Comments").text(lang)))
                Spacer(minLength: CheinSpace.side)
                Button { share = true } label: {
                    lineLabel("square.and.arrow.up", nil, CheinColor.textSecondary)
                }
                .buttonStyle(L02PressStyle(scale: 0.9))
                .accessibilityLabel(Text(L02Copy.share.text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side - 2)
        .padding(.vertical, 4)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
        .onTapGesture { session.open(CheinLink.to("square"), item: post.id) }
        .contextMenu {
            Button { share = true } label: { Label(L02Copy.share.text(lang), systemImage: "square.and.arrow.up") }
            Button(role: .destructive) { unsave(post.id) } label: { Label(L02SNCopy.unsave.text(lang), systemImage: "heart.slash") }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "查看收藏的动态", en: "View saved updates").text(lang)))
    }

    private func lineLabel(_ symbol: String, _ count: String?, _ ink: Color) -> some View {
        HStack(spacing: CheinRadius.xs / 2 + 1) {
            Image(systemName: symbol)
                .font(.chein(.subhead))
            if let count {
                Text(count)
                    .font(.chein(.footnote))
                    .monospacedDigit()
            }
        }
        .foregroundStyle(ink)
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private func favCard(_ item: L02Fav) -> some View {
        let noun = item.kind == "node" ? CheinCopy(zh: "据点", en: "stronghold") : CheinCopy(zh: "主题", en: "theme")
        return ZStack(alignment: .bottomLeading) {
            L02LivePicture(url: item.imageURL, fallback: item.kind == "node" ? L02Pic.node(item.id) : L02Pic.topic(item.id))
                .onTapGesture { openFav(item) }
                .accessibilityLabel(Text(CheinCopy(zh: "打开\(item.name.zh)", en: "Open \(item.name.en)").text(lang)))
                .accessibilityAddTraits(.isButton)
            LinearGradient(colors: [.clear, CheinColor.ground.opacity(0.78)], startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(item.name.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(item.type.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .padding(.leading, CheinSpace.side)
            .padding(.bottom, CheinSpace.side - CheinRadius.xs / 4)
            .padding(.trailing, CheinSpace.rowHeight * 2 - CheinRadius.s)
            .allowsHitTesting(false)
            HStack(spacing: CheinRadius.xs) {
                L02SNGlassButton(system: "square.and.arrow.up", label: CheinCopy(zh: "分享\(noun.zh)", en: "Share \(noun.en)"), size: L02SNMetric.favAction) { share = true }
                L02SNGlassButton(system: "heart.fill", label: L02SNCopy.unsave, tint: CheinColor.sealInk, haptic: .light, size: L02SNMetric.favAction) { unsave(item.id) }
            }
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .bottomTrailing)
        }
        .frame(maxWidth: .infinity, minHeight: favHeight, maxHeight: favHeight)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .contextMenu {
            Button { openFav(item) } label: { Label(L02Copy.view.text(lang), systemImage: "arrow.up.right") }
            Button { share = true } label: { Label(L02Copy.share.text(lang), systemImage: "square.and.arrow.up") }
            Button(role: .destructive) { unsave(item.id) } label: { Label(L02SNCopy.unsave.text(lang), systemImage: "heart.slash") }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: data

    private var favHeight: CGFloat { CheinSpace.rowHeight * 3 + CheinRadius.xs + 2 }
    private var picHeight: CGFloat { CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + 2 }

    private var visiblePosts: [L02PostCard] { (livePosts ?? L02Favs.posts).filter { !session.hiddenFavs.contains($0.id) } }
    private var visibleFavs: [L02Fav] {
        // Live: saved strongholds have no reader in the app yet, so the tab is empty instead of showing samples.
        let nodes: [L02Fav] = livePosts == nil ? L02Favs.nodes : []
        return (tab == 1 ? (liveTopics ?? L02Favs.topics) : nodes).filter { !session.hiddenFavs.contains($0.id) }
    }
    private var currentIDs: [String] { tab == 0 ? visiblePosts.map(\.id) : visibleFavs.map(\.id) }

    private var emptySymbol: String {
        switch tab {
        case 1: return "point.topleft.down.to.point.bottomright.curvepath"
        case 2: return "mappin"
        default: return "bubble.left"
        }
    }

    private var emptyTitle: CheinCopy {
        switch tab {
        case 1: return CheinCopy(zh: "暂无收藏的主题", en: "No saved themes")
        case 2: return CheinCopy(zh: "暂无收藏的据点", en: "No saved strongholds")
        default: return CheinCopy(zh: "暂无收藏的帖文", en: "No saved posts")
        }
    }

    private var loadedLine: CheinCopy {
        switch tab {
        case 1: return CheinCopy(zh: "已加载全部主题", en: "All themes loaded")
        case 2: return CheinCopy(zh: "已加载全部据点", en: "All strongholds loaded")
        default: return CheinCopy(zh: "已加载全部帖文", en: "All posts loaded")
        }
    }

    // MARK: actions

    /// settings.js / me push `my-likes` with `params: { tab }` (0 帖文 · 1 主题 · 2 据点).
    private func openTab() {
        guard let raw = session.stack.last(where: { $0.id == "my-likes" })?.params["tab"], let index = Int(raw) else { return }
        tab = min(max(index, 0), 2)
    }

    private func openFav(_ item: L02Fav) {
        session.open(CheinLink.to(item.kind == "node" ? "poi-detail" : "topic-detail"), item: item.id)
    }

    private func unsave(_ id: String) {
        likeTaps += 1
        withAnimation(CheinMotion.push) { _ = session.hiddenFavs.insert(id) }
        session.beginUndo(L02SNCopy.unsaved) { [session] in
            withAnimation(CheinMotion.push) { _ = session.hiddenFavs.remove(id) }
        }
        guard let data = L02SocialLive.data else { return }
        let kind: String = (livePosts ?? []).contains(where: { $0.id == id }) ? "post" : "topic"
        // The write goes out once the undo window has passed and the item is still removed.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            guard session.hiddenFavs.contains(id) else { return }
            let result: L02LiveWrite = await data.unsave(kind: kind, id: id)
            switch result {
            case .done:
                livePosts = livePosts?.filter { $0.id != id }
                liveTopics = liveTopics?.filter { $0.id != id }
                _ = session.hiddenFavs.remove(id)
            case .unknown:
                session.say(CheinCopy(zh: "取消收藏的结果还不确定，稍后刷新看看", en: "Not sure the item was unsaved yet. Refresh in a moment."), lang)
            case .signInRequired, .failed:
                withAnimation(CheinMotion.push) { _ = session.hiddenFavs.remove(id) }
                session.say(CheinCopy(zh: "取消收藏没有成功", en: "Couldn't unsave"), lang)
            }
        }
    }

    /// Reads 我的收藏 from the app. Without a live provider the prototype states stay as they are.
    private func loadLive(first: Bool) async {
        guard let data = L02SocialLive.data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        let hadData = livePosts != nil
        if first { phase = "loading" }
        let result: CheinLoad<L02LiveSaved> = await data.saved()
        switch result {
        case .loaded(let value):
            livePosts = value.posts.map { item in
                L02PostCard(id: item.id, who: CheinCopy(zh: item.author, en: item.author), when: CheinCopy(zh: item.when, en: item.when),
                            text: CheinCopy(zh: item.text, en: item.text), likes: item.likes, comments: item.comments, imageURL: item.imageURL)
            }
            liveTopics = value.topics.map { item in
                L02Fav(id: item.id, name: CheinCopy(zh: item.name, en: item.name), type: CheinCopy(zh: item.detail, en: item.detail),
                       page: "topic-detail", kind: "topic", imageURL: item.imageURL)
            }
            withAnimation(CheinMotion.push) { phase = "normal" }
        case .empty:
            livePosts = []
            liveTopics = []
            withAnimation(CheinMotion.push) { phase = "empty" }
        case .failed:
            withAnimation(CheinMotion.push) { phase = hadData ? "partial" : "error" }
        case .loading:
            break
        }
    }

    private func retry() {
        guard !busy else { return }
        busy = true
        if L02SocialLive.data != nil {
            Task { @MainActor in
                await loadLive(first: false)
                busy = false
                if live == "normal" { successTaps += 1 }
            }
            return
        }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
            busy = false
            successTaps += 1
            withAnimation(CheinMotion.push) { phase = "normal" }
        }
    }

    private func pullRefresh() async {
        if L02SocialLive.data != nil {
            // my-likes `refreshing`: the 正在更新收藏… pill over the saved rows while they are read again.
            if live == "normal" || live == "partial" {
                withAnimation(CheinMotion.push) { phase = "refreshing" }
            }
            await loadLive(first: false)
            if live == "refreshing" { withAnimation(CheinMotion.push) { phase = "normal" } }
            if live == "normal" {
                successTaps += 1
                session.say(L02SNCopy.refreshed, lang)
            }
            return
        }
        try? await Task.sleep(nanoseconds: L02Timing.beat + L02Timing.beat / 2)
        successTaps += 1
        if live == "partial" || live == "error" { phase = "normal" }
        session.say(L02SNCopy.refreshed, lang)
    }
}

fileprivate enum L02SNMetric {
    /// `.home-search-fav .ac .glass-btn{width:40px;height:40px}`
    static let favAction: CGFloat = CheinHit.minimum - CheinRadius.xs / 2
}

// MARK: - 通知 (notifications) — social.js + zz-discover.js push card + zz-ix swipe rows

struct L02Notifications: View {
    let state: String
    @Environment(\.l02MerchantAccess) private var merchantAccess
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @State private var tab = 0
    @State private var phase = ""
    @State private var busy = false
    @State private var menu = false
    @State private var rowMenu: String?
    @State private var askPush = false
    @State private var scrolled = false
    @State private var offset: CGFloat = 0
    @State private var successTaps = 0
    @State private var selectTaps = 0

    private let space = "l02sn.notifications"
    private var live: String { phase.isEmpty ? state : phase }
    private var tabs: [String] {
        [L02Copy.all.text(lang), CheinCopy(zh: "互动", en: "Social").text(lang), L02Copy.events.text(lang), CheinCopy(zh: "系统", en: "System").text(lang)]
    }
    private var rows: [L02Notice] {
        session.notices.filter { merchantAccess.showsNotice(page: $0.page) && (tab == 0 || $0.kind == tab) }
    }
    /// zz-discover.js: the card shows on `normal` until 打开 is tapped once (`pushOn = true` whatever the answer).
    private var showPushCard: Bool { live == "normal" && !session.pushOn }

    var body: some View {
        ZStack(alignment: .top) {
            scroll
            L02SNNav(title: L02SNCopy.notifications.text(lang), titleShown: L02SNLargeTitle.navShown(offset), scrolled: scrolled, onBack: { session.pop() }) {
                L02SNGlassButton(system: "gearshape", label: L02SNCopy.settings) {
                    session.open(CheinLink.to("notify-settings"))
                }
                L02SNGlassButton(system: "ellipsis", label: L02SNCopy.more) { menu = true }
            }
            overlays
        }
        .l02Screen()
        .cheinHaptic(.success, trigger: successTaps)
        .cheinHaptic(.selection, trigger: selectTaps)
        .task { await loadLive(first: true) }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L02SNScrollProbe(space: space, scrolled: $scrolled)
                L02SNOffsetProbe(space: space, offset: $offset)
                L02SNLargeTitle(title: L02SNCopy.notifications.text(lang), space: space, offset: offset)
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinSpace.titleToContent)
                if live == "signed-out" {
                    L02SNStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后查看", en: "Log in to view").text(lang),
                        detail: CheinCopy(zh: "登录后查看点赞、评论和活动提醒", en: "Log in to view likes, comments, and event reminders").text(lang),
                        actionTitle: L02SNCopy.login.text(lang),
                        action: { session.open(CheinLink.to("login")) }
                    )
                } else {
                    if showPushCard {
                        pushCard
                            .transition(.asymmetric(insertion: .opacity, removal: .scale(scale: 0.94).combined(with: .opacity)))
                    }
                    if live == "offline" {
                        L02SNBanner(symbol: "wifi.slash", text: L02Copy.offline.text(lang))
                            .padding(.bottom, CheinRadius.s)
                    }
                    L02SNTabs(titles: tabs, selection: $tab)
                    stateBody
                }
            }
            .padding(.top, CheinHit.minimum + CheinSpace.cardGap)
            .padding(.bottom, CheinSpace.sectionTop * 2)
            .animation(CheinMotion.push, value: showPushCard)
        }
        .coordinateSpace(.named(space))
        .refreshable { await pullRefresh() }
    }

    @ViewBuilder
    private var stateBody: some View {
        if live == "loading" {
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<6, id: \.self) { _ in skeletonRow }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
        } else if live == "error" {
            L02SNStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "通知加载失败", en: "Couldn't load notifications").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: busy,
                action: retry
            )
        } else if live == "empty" {
            L02SNStateBox(
                symbol: "bell",
                title: CheinCopy(zh: "还没有通知", en: "No notifications yet").text(lang),
                detail: CheinCopy(zh: "有人点赞、评论，或者你报名的活动快开始时，会在这里告诉你", en: "You'll be told here when someone likes or comments, or an event you signed up for is about to start").text(lang),
                actionTitle: CheinCopy(zh: "去逛逛", en: "Browse").text(lang),
                action: {
                    if let rootTab { rootTab("home", nil, nil) }
                    else { session.open(CheinLink.to("home-feed")) }
                }
            )
        } else {
            unreadLine
            if rows.isEmpty {
                L02SNStateBox(symbol: "bell", title: CheinCopy(zh: "这里还没有通知", en: "No notifications here yet").text(lang))
            } else {
                VStack(spacing: 0) {
                    ForEach(rows) { item in
                        L02SNSwipe(
                            onRead: { markRead(item.id, toast: true) },
                            onPin: { pin(item.id) },
                            onMute: { mute(item.id) },
                            onDelete: { delete(item.id) }
                        ) {
                            L02SNNoticeRow(
                                item: item,
                                thumb: ["n1", "n2", "n6"].contains(item.id),
                                onOpen: { open(item) },
                                onMore: { rowMenu = item.id }
                            )
                        }
                        .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                    }
                }
                .animation(CheinMotion.push, value: session.notices.map(\.id))
                .id(tab)
            }
        }
    }

    private var unreadLine: some View {
        let count = session.unread
        return HStack(spacing: CheinSpace.side) {
            Text(count > 0 ? CheinCopy(zh: "\(count) 条未读", en: "\(count) unread").text(lang) : CheinCopy(zh: "全部已读", en: "All read").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: count)
                .l02Wrap()
            Spacer(minLength: CheinSpace.side)
            L02SNPill(title: L02SNCopy.markAll.text(lang), kind: .grey, compact: true, haptic: .light) { markAll() }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinRadius.xs / 2)
    }

    private var skeletonRow: some View {
        HStack(spacing: CheinRadius.s) {
            L02SNShimmer(height: CheinHit.minimum - 2, circle: true)
                .frame(width: CheinHit.minimum - 2)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L02SNShimmer(height: CheinRadius.s + 3, radius: CheinRadius.xs / 2)
                    .padding(.trailing, CheinSpace.rowHeight * 2)
                L02SNShimmer(height: CheinRadius.s, radius: CheinRadius.xs / 2)
                    .padding(.trailing, CheinSpace.titleToContent)
            }
        }
    }

    private var pushCard: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Image(systemName: "bell.fill")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum - CheinRadius.xs / 2, height: CheinHit.minimum - CheinRadius.xs / 2)
                .background(CheinColor.accent, in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(CheinCopy(zh: "打开推送，不错过集合时间", en: "Turn on notifications so you never miss a meetup").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "报名成功、活动开始和退款进度会第一时间告诉你", en: "We'll tell you right away about sign-up confirmation, event starts, and refund progress").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L02SNPill(title: CheinCopy(zh: "打开", en: "Open").text(lang), kind: .primary, compact: true) {
                withAnimation(CheinMotion.push) { session.pushOn = true }
                if let data = L02SocialLive.data {
                    // Live: the real iOS prompt (or the app's notification settings) instead of the prototype dialog.
                    Task { @MainActor in
                        let status: L02LivePushStatus = await data.requestPush()
                        if status == .allowed {
                            successTaps += 1
                            session.say(CheinCopy(zh: "已打开推送通知", en: "Push notifications turned on"), lang)
                        }
                    }
                } else {
                    askPush = true
                }
            }
            .fixedSize()
        }
        .padding(CheinSpace.side - CheinRadius.xs / 4)
        .background(CheinColor.accent.opacity(0.14), in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.accent.opacity(0.3), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .padding(.bottom, CheinRadius.s)
    }

    @ViewBuilder
    private var overlays: some View {
        if menu {
            L02SNActionSheet(
                rows: [
                    L02SNSheetRow(title: L02SNCopy.markAll) { markAll() },
                    L02SNSheetRow(title: L02SNCopy.settings) { session.open(CheinLink.to("notify-settings")) }
                ],
                onClose: { menu = false }
            )
            .zIndex(3)
        }
        if let id = rowMenu {
            L02SNActionSheet(
                rows: [
                    L02SNSheetRow(title: L02SNCopy.markRead) { markRead(id, toast: true) },
                    L02SNSheetRow(title: L02SNCopy.deleteNotice, destructive: true) { delete(id) }
                ],
                onClose: { rowMenu = nil }
            )
            .zIndex(3)
        }
        if askPush {
            L02SNDialog(
                title: CheinCopy(zh: "“城瘾”想给你发送通知", en: "“Chein” would like to send you notifications"),
                message: CheinCopy(zh: "通知可能包括提醒、声音和图标标记。可以在“设置”中更改。", en: "Notifications may include alerts, sounds, and icon badges. You can change this in Settings."),
                ok: L02Copy.allow,
                cancel: L02Copy.dontAllow,
                onOK: {
                    successTaps += 1
                    session.say(CheinCopy(zh: "已打开推送通知", en: "Push notifications turned on"), lang)
                },
                onClose: { askPush = false }
            )
            .zIndex(4)
        }
    }

    // MARK: actions

    private func open(_ item: L02Notice) {
        // Opening a live conversation reads it in the chat itself; only the row's dot clears here.
        withAnimation(CheinMotion.glass) { session.markRead(item.id) }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat / 4)
            if item.page == "friend-profile" {
                session.open(CheinLink.to(item.page), params: ["name": item.param])
            } else if item.page == "im-chat" {
                // Live inbox row: L06 opens the session's own chat for this conversation id.
                session.open(CheinLink.to(item.page), params: ["conversation": item.param])
            } else {
                let merchant: Bool = item.page == "merchant-intro"
                var params: [String: String] = [:]
                if !merchant, !item.param.isEmpty { params["id"] = item.param }
                session.open(CheinLink.to(item.page), state: merchant ? "applied" : "normal", params: params)
            }
        }
    }

    private func markRead(_ id: String, toast: Bool) {
        if let data = L02SocialLive.data, let item = session.notices.first(where: { $0.id == id }) {
            // Live: the dot clears now; it comes back if the server does not take the read.
            let wasUnread: Bool = item.unread
            withAnimation(CheinMotion.glass) { session.markRead(id) }
            guard wasUnread else {
                if toast { session.say(L02SNCopy.markedRead, lang) }
                return
            }
            Task { @MainActor in
                let result: L02LiveWrite = await data.noticeRead(param: item.param)
                if result == .done {
                    if toast {
                        selectTaps += 1
                        session.say(L02SNCopy.markedRead, lang)
                    }
                } else {
                    restoreUnread(id)
                    session.say(writeFailure(result), lang)
                }
            }
            return
        }
        withAnimation(CheinMotion.glass) { session.markRead(id) }
        if toast {
            selectTaps += 1
            session.say(L02SNCopy.markedRead, lang)
        }
    }

    private func restoreUnread(_ id: String) {
        guard let index = session.notices.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(CheinMotion.glass) { session.notices[index].unread = true }
    }

    private func writeFailure(_ result: L02LiveWrite) -> CheinCopy {
        switch result {
        case .unknown:
            return CheinCopy(zh: "结果还不确定，下拉刷新看看", en: "Not confirmed yet. Pull down to refresh.")
        case .signInRequired:
            return CheinCopy(zh: "请先登录", en: "Please log in first")
        case .done, .failed:
            return CheinCopy(zh: "没有成功，请稍后再试", en: "That didn't go through. Try again later.")
        }
    }

    /// 免打扰: live rows mute the conversation through the app; the prototype only shows the toast.
    private func mute(_ id: String) {
        guard let data = L02SocialLive.data, let item = session.notices.first(where: { $0.id == id }) else {
            session.say(L02SNCopy.muted, lang)
            return
        }
        Task { @MainActor in
            let result: L02LiveWrite = await data.noticeMute(param: item.param)
            if result == .done {
                session.say(CheinCopy(zh: "已设为免打扰", en: "Conversation muted"), lang)
            } else {
                session.say(writeFailure(result), lang)
            }
        }
    }

    /// zz-ix `pin`: the row moves to the top of the list.
    private func pin(_ id: String) {
        guard let index = session.notices.firstIndex(where: { $0.id == id }), index > 0 else {
            session.say(L02SNCopy.pinned, lang)
            return
        }
        withAnimation(CheinMotion.push) {
            let item = session.notices.remove(at: index)
            session.notices.insert(item, at: 0)
        }
        session.say(L02SNCopy.pinned, lang)
    }

    private func markAll() {
        if let data = L02SocialLive.data {
            // Live: one read per unread conversation, in order, like the old inbox's row action.
            let pending: [L02Notice] = session.notices.filter(\.unread)
            withAnimation(CheinMotion.glass) { session.markAllRead() }
            guard !pending.isEmpty else {
                session.say(L02SNCopy.markedAll, lang)
                return
            }
            Task { @MainActor in
                var failed: L02LiveWrite?
                for item in pending {
                    let result: L02LiveWrite = await data.noticeRead(param: item.param)
                    if result != .done {
                        restoreUnread(item.id)
                        if failed == nil { failed = result }
                    }
                }
                if let failed {
                    session.say(writeFailure(failed), lang)
                } else {
                    successTaps += 1
                    session.say(L02SNCopy.markedAll, lang)
                }
            }
            return
        }
        withAnimation(CheinMotion.glass) { session.markAllRead() }
        session.say(L02SNCopy.markedAll, lang)
    }

    private func delete(_ id: String) {
        guard let index = session.notices.firstIndex(where: { $0.id == id }) else { return }
        let item = session.notices[index]
        withAnimation(CheinMotion.push) { _ = session.notices.remove(at: index) }
        session.beginUndo(L02Copy.deleted) { [session] in
            withAnimation(CheinMotion.push) {
                session.notices.insert(item, at: min(index, session.notices.count))
            }
        }
        guard let data = L02SocialLive.data else { return }
        // Live: the conversation is hidden once the undo window has passed and the row is still gone.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            guard !session.notices.contains(where: { $0.id == id }) else { return }
            let result: L02LiveWrite = await data.noticeHide(param: item.param)
            guard result != .done else { return }
            if result != .unknown, !session.notices.contains(where: { $0.id == id }) {
                withAnimation(CheinMotion.push) {
                    session.notices.insert(item, at: min(index, session.notices.count))
                }
            }
            session.say(writeFailure(result), lang)
        }
    }

    /// Reads the inbox from the app. Without a live provider the prototype states stay as they are.
    private func loadLive(first: Bool) async {
        guard let data = L02SocialLive.data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        let hadData = phase == "normal" || phase == "offline"
        if first { phase = "loading" }
        let push: L02LivePushStatus = await data.pushStatus()
        session.pushOn = push != .notDetermined
        let result: CheinLoad<[L02LiveNotice]> = await data.notices()
        switch result {
        case .loaded(let rows):
            session.notices = rows.map { row in
                L02Notice(id: row.id, kind: row.kind, unread: row.unread, symbol: row.symbol,
                          title: CheinCopy(zh: row.title, en: row.title), body: CheinCopy(zh: row.body, en: row.body),
                          when: CheinCopy(zh: row.when, en: row.when), page: row.page, param: row.param)
            }
            withAnimation(CheinMotion.push) { phase = "normal" }
        case .empty:
            session.notices = []
            withAnimation(CheinMotion.push) { phase = "empty" }
        case .failed:
            // Keep the last rows under the offline banner; with nothing loaded yet show the error box.
            withAnimation(CheinMotion.push) { phase = hadData ? "offline" : "error" }
        case .loading:
            break
        }
    }

    private func retry() {
        guard !busy else { return }
        busy = true
        if L02SocialLive.data != nil {
            Task { @MainActor in
                await loadLive(first: false)
                busy = false
                if live == "normal" { successTaps += 1 }
            }
            return
        }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
            busy = false
            successTaps += 1
            withAnimation(CheinMotion.push) { phase = "normal" }
        }
    }

    private func pullRefresh() async {
        if L02SocialLive.data != nil {
            await loadLive(first: false)
            if live == "normal" {
                successTaps += 1
                session.say(L02SNCopy.refreshed, lang)
            }
            return
        }
        try? await Task.sleep(nanoseconds: L02Timing.beat + L02Timing.beat / 2)
        successTaps += 1
        if live == "offline" || live == "error" { phase = "normal" }
        session.say(L02SNCopy.refreshed, lang)
    }
}

/// One `.home-search-nrow`: tinted icon, unread dot before the title, time, body + ⋯, optional thumb.
private struct L02SNNoticeRow: View {
    let item: L02Notice
    let thumb: Bool
    let onOpen: () -> Void
    let onMore: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var pressed = false

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: glyph)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum - 2, height: CheinHit.minimum - 2)
                .background { iconFill.clipShape(Circle()) }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    titleLine
                    bodyLine
                }
                .padding(.bottom, CheinRadius.s)
                L02SNSeparator(inset: 0)
            }
            if thumb {
                CheinPicture(item.id == "n6" ? "home-search/fog.jpg" : "fe-night.jpg")
                    .frame(width: CheinSpace.fieldHeight - CheinRadius.xs / 2, height: CheinSpace.fieldHeight - CheinRadius.xs / 2)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .background(CheinColor.textPrimary.opacity(pressed ? 0.05 : 0))
        .animation(CheinMotion.press, value: pressed)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onLongPressGesture(minimumDuration: TimeInterval(L02Timing.beat) / 1_000_000_000, maximumDistance: CheinRadius.xs, perform: onMore) { down in
            pressed = down
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(item.unread ? CheinCopy(zh: "未读，", en: "Unread, ").text(lang) : "")\(item.title.text(lang))，\(item.body.text(lang))，\(item.when.text(lang))"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text(L02SNCopy.more.text(lang)), onMore)
    }

    private var titleLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            HStack(alignment: .center, spacing: CheinRadius.xs - 2) {
                if item.unread {
                    Circle()
                        .fill(CheinColor.accent)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        .transition(.scale.combined(with: .opacity))
                }
                Text(item.title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.when.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .lineLimit(1)
                .fixedSize()
        }
    }

    private var bodyLine: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            Text(item.body.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .lineSpacing(CheinRadius.xs / 4)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onMore) {
                Image(systemName: "ellipsis")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum / 2 + CheinRadius.xs)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L02PressStyle(scale: 0.9))
            .accessibilityLabel(Text(L02SNCopy.more.text(lang)))
        }
    }

    private var glyph: String {
        switch item.symbol {
        case "heart": return "heart.fill"
        case "bubble.left": return "bubble.left.fill"
        case "ticket": return "ticket.fill"
        case "person": return "person.fill"
        case "person.3": return "person.3.fill"
        case "storefront": return "storefront.fill"
        case "megaphone": return "megaphone.fill"
        default: return item.symbol
        }
    }

    private var tint: Color {
        switch item.symbol {
        case "heart": return CheinColor.sealInk
        case "bubble.left": return CheinColor.accent
        case "ticket": return CheinColor.success
        case "person.3": return CheinColor.warning
        default: return CheinColor.secondaryFill
        }
    }

    /// social.js `tint`: #FF375F · #0A84FF · #30D158 · #7B5BD6 · #FF9F0A · #B3141D · #636366.
    @ViewBuilder
    private var iconFill: some View {
        switch item.symbol {
        case "person": L02SNFill(kind: .purple)
        case "calendar": L02SNFill(kind: .darkRed)
        case "storefront", "megaphone": L02SNFill(kind: .grey)
        default: tint
        }
    }
}

// MARK: - 通知设置 (notify-settings) — zz-discover.js

struct L02NotifySettings: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var flags: [String: Bool] = [:]
    @State private var phase = ""
    @State private var quietSheet = false
    @State private var askSystem = false
    @State private var scrolled = false
    @State private var offset: CGFloat = 0
    @State private var warnTaps = 0
    @State private var successTaps = 0
    @State private var busy = false

    private let space = "l02sn.notify-settings"
    private var live: String { phase.isEmpty ? state : phase }
    private var denied: Bool { live == "denied" }
    private var quietValue: CheinCopy { session.quietLabel ?? L02Copy.off }

    var body: some View {
        ZStack(alignment: .top) {
            CheinAmbientGround()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L02SNScrollProbe(space: space, scrolled: $scrolled)
                    L02SNOffsetProbe(space: space, offset: $offset)
                    L02SNLargeTitle(title: L02SNCopy.settings.text(lang), space: space, offset: offset)
                        .padding(.bottom, CheinSpace.titleToContent)
                    if live == "signed-out" || live == "loading" || live == "error" {
                        gapState
                    } else {
                    if denied {
                        deniedBanner
                            .padding(.bottom, CheinRadius.s)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    topGroup
                    ForEach(Array(L02NotifyGroups.rows.enumerated()), id: \.offset) { _, group in
                        L02SNGroupTitle(title: group.0.text(lang))
                        groupCard(group.1)
                    }
                    Text(CheinCopy(zh: "提醒和小程序的订阅消息一致；在 App 里通过推送送达，进行中的漫游会显示在灵动岛。", en: "Reminders match the mini program's subscription messages. In the app they arrive as push, and an ongoing roam shows in the Dynamic Island.").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                        .padding(.horizontal, CheinSpace.side * 2)
                    }
                }
                .padding(.top, CheinHit.minimum)
                .padding(.bottom, CheinSpace.sectionTop * 2)
                .animation(CheinMotion.push, value: denied)
            }
            .coordinateSpace(.named(space))
            L02SNNav(title: L02SNCopy.settings.text(lang), titleShown: L02SNLargeTitle.navShown(offset), scrolled: scrolled, onBack: { session.pop() }) {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.top, -CheinRadius.xs)
            overlays
        }
        .l02Screen(.settings)
        .cheinHaptic(.warning, trigger: warnTaps)
        .cheinHaptic(.success, trigger: successTaps)
        .onAppear(perform: seed)
        .task { await readLivePush() }
    }

    /// State gap (create area): the toggles are saved to the account, so guests sign in first and the read can
    /// wait or fail (proto zz-discover.js notify-settings).
    @ViewBuilder
    private var gapState: some View {
        if live == "signed-out" {
            L02SNStateBox(
                symbol: "lock",
                title: CheinCopy(zh: "登录后查看", en: "Log in to view").text(lang),
                detail: CheinCopy(zh: "登录后设置要接收哪些提醒", en: "Log in to choose which reminders you get").text(lang),
                actionTitle: L02SNCopy.login.text(lang),
                action: { session.open(CheinLink.to("login")) }
            )
        } else if live == "error" {
            L02SNStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "通知设置没有加载出来", en: "Couldn't load notification settings").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: busy,
                action: retry
            )
        } else {
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<6, id: \.self) { _ in
                    L02SNShimmer(height: CheinHit.minimum, radius: CheinRadius.s)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .accessibilityElement()
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        }
    }

    private func retry() {
        guard !busy else { return }
        busy = true
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
            busy = false
            successTaps += 1
            withAnimation(CheinMotion.push) { phase = "normal" }
        }
    }

    private var deniedBanner: some View {
        L02SNBanner(
            symbol: "bell.slash.fill",
            text: L02SNCopy.deniedLine.text(lang),
            actionTitle: CheinCopy(zh: "去打开", en: "Turn on").text(lang),
            action: { askSystem = true }
        )
        .accessibilityAddTraits(.isHeader)
    }

    private var topGroup: some View {
        L02SNGroup {
            L02SNToggleCell(
                title: CheinCopy(zh: "允许推送通知", en: "Allow push notifications").text(lang),
                sub: (denied ? CheinCopy(zh: "已在系统设置中关闭", en: "Turned off in system Settings") : CheinCopy(zh: "锁屏、横幅和灵动岛", en: "Lock Screen, banners, and Dynamic Island")).text(lang),
                symbol: "bell",
                isOn: binding("push"),
                locked: denied,
                onLocked: lockedReason
            )
            .padding(.vertical, 3)
            L02SNValueCell(
                title: CheinCopy(zh: "勿扰时段", en: "Do Not Disturb hours").text(lang),
                symbol: "clock",
                value: quietValue.text(lang),
                action: { quietSheet = true }
            )
        }
    }

    private func groupCard(_ rows: [(CheinCopy, CheinCopy, Bool)]) -> some View {
        L02SNGroup {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                L02SNToggleCell(
                    title: row.0.text(lang),
                    sub: row.1.zh.isEmpty ? nil : row.1.text(lang),
                    isOn: binding(row.0.zh),
                    locked: denied,
                    onLocked: lockedReason
                )
                .padding(.vertical, row.1.zh.isEmpty ? 0 : 5)
            }
        }
    }

    @ViewBuilder
    private var overlays: some View {
        if quietSheet {
            L02SNActionSheet(
                title: CheinCopy(zh: "勿扰时段", en: "Do Not Disturb hours"),
                rows: [
                    L02SNSheetRow(title: L02Copy.off) {
                        session.quietLabel = nil
                        if live == "quiet" { phase = "normal" }
                    },
                    L02SNSheetRow(title: L02Copy.quietNight) {
                        session.quietLabel = L02Copy.quietNight
                        if !denied { phase = "quiet" }
                    },
                    L02SNSheetRow(title: L02Copy.quietLate) {
                        session.quietLabel = L02Copy.quietLate
                        session.say(CheinCopy(zh: "已设为 23:00–09:00", en: "Set to 23:00–09:00"), lang)
                    }
                ],
                onClose: { quietSheet = false }
            )
            .zIndex(3)
        }
        if askSystem {
            L02SNDialog(
                title: CheinCopy(zh: "在“设置”中打开通知", en: "Turn on notifications in Settings"),
                message: CheinCopy(zh: "设置 › 城瘾 › 通知 › 允许通知", en: "Settings › Chein › Notifications › Allow Notifications"),
                ok: L02Copy.settings,
                onOK: {
                    if let data = L02SocialLive.data {
                        // Live: open the app's page in iOS Settings; the switch follows the real permission on return.
                        Task { @MainActor in
                            _ = await data.requestPush()
                            await readLivePush()
                        }
                        return
                    }
                    successTaps += 1
                    withAnimation(CheinMotion.push) { phase = "normal" }
                },
                onClose: { askSystem = false }
            )
            .zIndex(4)
        }
    }

    private func binding(_ key: String) -> Binding<Bool> {
        Binding(
            get: { denied ? false : (flags[key] ?? fallback(key)) },
            set: { value in
                guard !denied else { return }
                flags[key] = value
                if key == "push" { session.pushOn = value }
                if key == "push", let data = L02SocialLive.data {
                    // iOS owns this switch: ask (first time) or open Settings, then show what iOS says.
                    Task { @MainActor in
                        _ = await data.requestPush()
                        await readLivePush()
                    }
                }
            }
        )
    }

    private func lockedReason() {
        warnTaps += 1
        session.say(L02SNCopy.deniedLine, lang)
    }

    /// Prototype defaults: push on (unless denied), then each reminder's own default.
    private func fallback(_ key: String) -> Bool {
        if key == "push" { return true }
        for group in L02NotifyGroups.rows {
            if let row = group.1.first(where: { $0.0.zh == key }) { return row.2 }
        }
        return false
    }

    private func seed() {
        if state == "quiet", session.quietLabel == nil {
            session.quietLabel = L02Copy.quietNight
        }
    }

    /// The real iOS notification permission drives 允许推送通知 and the denied banner.
    private func readLivePush() async {
        guard let data = L02SocialLive.data else { return }
        let status: L02LivePushStatus = await data.pushStatus()
        withAnimation(CheinMotion.push) {
            switch status {
            case .denied:
                phase = "denied"
            case .allowed:
                flags["push"] = true
                session.pushOn = true
                if denied { phase = "normal" }
            case .notDetermined:
                flags["push"] = false
                if denied { phase = "normal" }
            }
        }
    }
}

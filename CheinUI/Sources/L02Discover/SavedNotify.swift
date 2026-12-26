import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

// MARK: - 我的收藏 (my-likes) — proto/pages/home-search/social.js

struct L02MyLikes: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tab = 0
    @State private var phase = ""
    @State private var busy = false
    @State private var share = false
    /// Live: the saved item the share sheet is open for (the same `CheinShareSheet` as a post in the feed).
    @State private var sharing: L02SavedShare?
    @State private var postMenu: String?
    @State private var recommend = false
    @State private var liked: Set<String> = []
    @State private var likeTaps = 0
    @State private var successTaps = 0
    /// Live 我的收藏 (nil = prototype sample data).
    @State private var livePosts: [L02PostCard]?
    /// Unsaves the server did not answer; the next read of the list decides whether they come back.
    @State private var unconfirmed: Set<String> = []
    @State private var liveTopics: [L02Fav]?
    /// Live saved post id → the author's picture / whether it is a legacy creativesquare post.
    @State private var liveFaces: [String: String] = [:]
    @State private var liveLegacy: Set<String> = []
    /// Live saved post id → the author's member id, so a blocked person's saved posts do not show.
    @State private var liveAuthors: [String: Int] = [:]
    @ObservedObject private var blocked = CheinBlocked.shared
    /// Live paging of each list (`L02SavedPaging`): which page comes next, one read at a time, 加载失败 · 重试.
    @State private var postPaging: L02SavedPaging?
    @State private var topicPaging: L02SavedPaging?
    /// u3-allin5-1226: live saved 据点 (one full read, MP `pages/mylike`); nil until the first answer.
    @State private var liveNodes: [L02Fav]?
    /// The last read of the saved 据点 did not answer.
    @State private var nodesFailed = false

    private var live: String { phase.isEmpty ? state : phase }
    private var showNote: Bool { live == "normal" || live == "refreshing" || live == "partial" }
    /// Live data registered: every control writes through it or is not there, and no sample shows.
    private var isLive: Bool { L02SocialLive.data != nil }
    /// Live: the 据点 segment only where this account can read and remove saved 据点.
    private var nodesOffered: Bool { L02SocialLive.data?.savedNodesOffered ?? false }
    /// The live 据点 tab is on screen.
    private var liveNodesTab: Bool { isLive && tab == 2 }
    private var tabs: [String] {
        if isLive && !nodesOffered { return [L02Copy.posts.text(lang), L02Copy.themes.text(lang)] }
        return [L02Copy.posts.text(lang), L02Copy.themes.text(lang), CheinCopy(zh: "据点", en: "Spots").text(lang)]
    }

    var body: some View {
        ZStack(alignment: .top) {
            scroll
            overlays
        }
        .l02PaperScreen()
        .l02SNBar(L02SNCopy.saved.text(lang), onBack: { session.pop() })
        .onAppear(perform: openTab)
        .cheinHaptic(.light, trigger: likeTaps)
        .cheinHaptic(.success, trigger: successTaps)
        .task { await loadLive(first: true) }
        .cheinShareSheet(item: $sharing) { item in
            CheinShareSheet(name: item.name, text: item.text, link: item.link, onCopied: {
                sharing = nil
                session.say(CheinShareTargets.copied, lang)
            }, close: { sharing = nil })
        }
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
            // Lazy from the scroll view down to the cards: a card's `.onAppear` (加载更多) fires when it scrolls into
            // view, not on the first layout of the whole list.
            LazyVStack(alignment: .leading, spacing: 0) {
                CheinPaperSegmented(tabs, selection: $tab)
                    .padding(.horizontal, L02A1.side)
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, showNote ? 0 : CheinRadius.s)
                if showNote { noteButton }
                pane
                    .id(tab)
                    .animation(CheinMotion.push, value: session.hiddenFavs)
            }
            .padding(.bottom, CheinSpace.sectionTop * 2)
        }
        .refreshable { await pullRefresh() }
        // On the scroll view, which is always drawn: the last row on screen went while the list has more.
        .onChange(of: currentIDs.isEmpty) { _, empty in
            if empty { readWhenNothingShows() }
        }
        .onChange(of: tab) { _, _ in
            // Another tab: the count of reads in a row starts over (加载更多 goes; the cards ask again on appear).
            postPaging?.tapMore()
            topicPaging?.tapMore()
            if currentIDs.isEmpty { readWhenNothingShows() }
        }
    }

    private var noteButton: some View {
        Button { recommend = true } label: {
            HStack(spacing: CheinRadius.xs / 2) {
                Text(CheinCopy(zh: "推荐说明", en: "About recommendations").text(lang))
                    .font(.chein(.footnote))
                Image(systemName: "info.circle")
                    .font(.chein(.caption))
            }
            .foregroundStyle(CheinPaper.ink3)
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
                title: CheinCopy(zh: "登录后查看收藏", en: "Sign in to view saved items").text(lang),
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
        } else if liveNodesTab && liveNodes == nil {
            if nodesFailed {
                L02SNStateBox(
                    symbol: "tray",
                    title: CheinCopy(zh: "收藏加载失败", en: "Couldn't load saved items").text(lang),
                    detail: L02Copy.net.text(lang),
                    actionTitle: L02Copy.retry.text(lang),
                    busy: busy,
                    action: retry
                )
            } else {
                skeletons
            }
        } else if live == "empty" && !liveNodesTab {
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
        if currentIDs.isEmpty, let paging = currentPaging, !paging.showsEmpty {
            // The last row on screen went, but the server has more: read on, never 暂无收藏 before the list ended.
            if paging.failed { moreFailedRow } else if paging.waitsForTap { loadMoreRow } else { loadingRow }
        } else if currentIDs.isEmpty {
            L02SNStateBox(symbol: "tray", title: emptyTitle.text(lang))
        } else {
            LazyVStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                if tab == 0 {
                    let posts = visiblePosts
                    ForEach(Array(posts.enumerated()), id: \.element.id) { index, post in
                        postCard(post)
                            .l02SNRise(index)
                            .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                            // The card is always drawn; near the end of the list the next page is read.
                            .onAppear { if index >= posts.count - Self.nearEnd { loadMore("post") } }
                    }
                } else {
                    let favs = visibleFavs
                    ForEach(Array(favs.enumerated()), id: \.element.id) { index, item in
                        favCard(item)
                            .l02SNRise(index)
                            .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                            .onAppear { if tab == 1, index >= favs.count - Self.nearEnd { loadMore("topic") } }
                    }
                }
            }
            if let paging = currentPaging, paging.failed {
                moreFailedRow
            } else if let paging = currentPaging, paging.waitsForTap {
                loadMoreRow
            } else if let paging = currentPaging, paging.reading != nil {
                loadingRow
            }
            if showsLoadedLine {
                Text(loadedLine.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinSpace.cardGap)
            }
        }
    }

    /// The row while a next page is read.
    private var loadingRow: some View {
        ProgressView()
            .controlSize(.small)
            .tint(CheinPaper.ink3)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .padding(.top, CheinRadius.xs)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    /// One row under the list when the next page failed: 加载失败 and 重试; the rows above stay.
    private var moreFailedRow: some View {
        HStack(spacing: CheinRadius.s) {
            Text(CheinCopy(zh: "加载失败", en: "Couldn't load").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .l02Wrap()
            Button { retryMore() } label: {
                Text(L02Copy.retry.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L02PressStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinRadius.xs)
    }

    /// Five reads in a row showed no row (`L02SavedPaging.Follow.offerMore`): 加载更多 in the look of the failed-page row;
    /// a tap starts the next round.
    private var loadMoreRow: some View {
        Button { tapMore() } label: {
            Text(L02MCCopy.loadMore.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .frame(maxWidth: .infinity)
        .padding(.top, CheinRadius.xs)
    }

    // MARK: cards

    private func postCard(_ post: L02PostCard) -> some View {
        let on = liked.contains(post.id)
        let item = shareItem(post)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                if isLive {
                    // A real author: their own picture, else the first letter of the name (never the sample face).
                    L02SNFace(name: post.who.text(lang), url: liveFaces[post.id], size: 34)
                } else {
                    CheinPicture(L02Pic.avatar)
                        .frame(width: 34, height: 34)
                        .clipShape(Circle())
                }
                Text(post.who.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                // `.home-search-fav .glass-btn`: 36 pt disc in the card head (hit area stays 44 pt).
                L02SNGlassButton(system: "ellipsis", label: L02SNCopy.more, size: 36) { postMenu = Self.favKey("post", post.id) }
                    .cheinMenuSource()
            }
            Text(post.text.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink)
                .lineSpacing(CheinRadius.xs / 2)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
            // A text-only live post has no picture box (the sample cards always carry their picture).
            if !isLive || post.imageURL != nil {
                L02LivePicture(url: post.imageURL, fallback: L02Pic.post(post.id))
                    .frame(maxWidth: .infinity, minHeight: picHeight, maxHeight: picHeight)
                    .background(CheinPaper.well)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            HStack(spacing: CheinSpace.titleToContent - CheinRadius.xs / 4) {
                if isLive {
                    // Live: liking from here has no write in the app, so the count shows without a button.
                    lineLabel("heart", L02Format.social(post.likes, lang: lang), CheinPaper.ink2)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(CheinCopy(zh: "\(post.likes) 个赞", en: L02Format.en(post.likes, "like")).text(lang)))
                } else {
                    Button {
                        toggleLike(post)
                    } label: {
                        lineLabel(on ? "heart.fill" : "heart", L02Format.social(post.likes + (on ? 1 : 0), lang: lang), on ? CheinPaper.hot : CheinPaper.ink2)
                            .scaleEffect(on ? 1.06 : 1)
                    }
                    .buttonStyle(L02PressStyle(scale: 0.9))
                    .accessibilityLabel(Text(CheinCopy(zh: "点赞", en: "Like").text(lang)))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
                Button { openPost(post) } label: {
                    lineLabel("bubble.right", L02Format.social(post.comments, lang: lang), CheinPaper.ink2)
                }
                .buttonStyle(L02PressStyle(scale: 0.9))
                .accessibilityLabel(Text(CheinCopy(zh: "评论", en: "Comments").text(lang)))
                Spacer(minLength: CheinSpace.side)
                // Nothing to share (no text, no link): no 分享.
                if canShare(item) {
                    shareButton(item) {
                        lineLabel("square.and.arrow.up", nil, CheinPaper.ink2)
                    }
                    .buttonStyle(L02PressStyle(scale: 0.9))
                    .accessibilityLabel(Text(L02Copy.share.text(lang)))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
        .onTapGesture { openPost(post) }
        .contextMenu {
            if canShare(item) {
                Button { startShare(item) } label: { Label(L02Copy.share.text(lang), systemImage: "square.and.arrow.up") }
            }
            Button(role: .destructive) { unsave(Self.favKey("post", post.id)) } label: { Label(L02SNCopy.unsave.text(lang), systemImage: "heart.slash") }
        }
        .padding(.horizontal, CheinSpace.side)
        // VoiceOver: the card is one button that opens the post; 分享 and 取消收藏 (and the sample 点赞) are its actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(postSummary(post, liked: on)))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text(CheinCopy(zh: "打开帖文", en: "Opens the post").text(lang)))
        .accessibilityAction { openPost(post) }
        .accessibilityActions {
            if canShare(item) {
                Button(L02Copy.share.text(lang)) { startShare(item) }
            }
            Button(L02SNCopy.unsave.text(lang)) { unsave(Self.favKey("post", post.id)) }
            if !isLive {
                Button(CheinCopy(zh: "点赞", en: "Like").text(lang)) { toggleLike(post) }
            }
        }
    }

    /// The card read as one: author, text, likes and comments.
    private func postSummary(_ post: L02PostCard, liked on: Bool) -> String {
        let likes = post.likes + (on ? 1 : 0)
        return CheinCopy(
            zh: "\(post.who.zh)，\(post.text.zh)，\(likes) 个赞，\(post.comments) 条评论",
            en: "\(post.who.en), \(post.text.en), " + L02Format.en(likes, "like") + ", " + L02Format.en(post.comments, "comment")
        ).text(lang)
    }

    /// Samples only: live has no like write from here.
    private func toggleLike(_ post: L02PostCard) {
        likeTaps += 1
        withAnimation(CheinMotion.pop) {
            if liked.contains(post.id) { _ = liked.remove(post.id) } else { _ = liked.insert(post.id) }
        }
    }

    private func lineLabel(_ symbol: String, _ count: String?, _ ink: Color) -> some View {
        HStack(spacing: CheinRadius.xs / 2 + 1) {
            Image(systemName: symbol)
                .font(.chein(.footnote))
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
        let noun = item.kind == "node" ? CheinCopy(zh: "据点", en: "spot") : CheinCopy(zh: "主题", en: "theme")
        let shared = shareItem(item)
        return ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(item.name.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .l02Wrap()
                Text(item.type.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .l02Wrap()
            }
            .padding(.leading, CheinSpace.side)
            .padding(.bottom, CheinSpace.side - CheinRadius.xs / 4)
            .padding(.trailing, CheinSpace.rowHeight * 2 - CheinRadius.s)
            .allowsHitTesting(false)
            HStack(spacing: CheinRadius.xs) {
                if canShare(shared) {
                    L02SNGlassButton(system: "square.and.arrow.up", label: CheinCopy(zh: "分享\(noun.zh)", en: "Share \(noun.en)"), size: L02SNMetric.favAction, share: isLive ? shared : nil) { startShare(shared) }
                }
                L02SNGlassButton(system: "heart.fill", label: L02SNCopy.unsave, tint: CheinPaper.hot, haptic: .light, size: L02SNMetric.favAction) { unsave(Self.favKey(item.kind, item.id)) }
            }
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .bottomTrailing)
        }
        // The approved height; only at accessibility sizes the card grows with its name instead of cutting it. The
        // picture and its scrim are the clipped layer behind.
        .frame(maxWidth: .infinity, minHeight: favHeight, maxHeight: typeSize.isAccessibilitySize ? nil : favHeight, alignment: .bottomLeading)
        .background {
            ZStack {
                L02LivePicture(url: item.imageURL, fallback: item.kind == "node" ? L02Pic.node(item.id) : L02Pic.topic(item.id))
                    .onTapGesture { openFav(item) }
                    // VoiceOver reads the whole card as its button (below).
                    .accessibilityHidden(true)
                LinearGradient(colors: [.clear, CheinPaper.ground.opacity(0.78)], startPoint: .center, endPoint: .bottom)
                    .allowsHitTesting(false)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        // VoiceOver: the card is one button that opens the theme; 分享 and 取消收藏 are its actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "\(item.name.zh)，\(item.type.zh)", en: "\(item.name.en), \(item.type.en)").text(lang)))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { openFav(item) }
        .accessibilityActions {
            if canShare(shared) {
                Button(CheinCopy(zh: "分享\(noun.zh)", en: "Share \(noun.en)").text(lang)) { startShare(shared) }
            }
            Button(L02SNCopy.unsave.text(lang)) { unsave(Self.favKey(item.kind, item.id)) }
        }
        .contextMenu {
            Button { openFav(item) } label: { Label(L02Copy.view.text(lang), systemImage: "arrow.up.right") }
            if canShare(shared) {
                Button { startShare(shared) } label: { Label(L02Copy.share.text(lang), systemImage: "square.and.arrow.up") }
            }
            Button(role: .destructive) { unsave(Self.favKey(item.kind, item.id)) } label: { Label(L02SNCopy.unsave.text(lang), systemImage: "heart.slash") }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: share

    /// Live: what the post shares, as the feed builds it; samples keep the prototype panel.
    private func shareItem(_ post: L02PostCard) -> L02SavedShare? {
        guard isLive else { return nil }
        return L02SavedShare.post(id: post.id, text: post.text.text(lang), author: post.who.text(lang))
    }

    private func shareItem(_ item: L02Fav) -> L02SavedShare? {
        guard isLive else { return nil }
        if item.kind == "node" { return L02SavedShare.node(id: item.id, name: item.name.text(lang)) }
        guard item.kind == "topic" else { return nil }
        return L02SavedShare.topic(id: item.id, name: item.name.text(lang))
    }

    /// Samples always draw 分享 (the prototype panel); live draws it only when there is something to share.
    private func canShare(_ item: L02SavedShare?) -> Bool { !isLive || item != nil }

    /// 分享 on a card. Live: the system share sheet at once (`CheinShareNow`), with the name, text and link the share sheet
    /// held (it had only 分享到… and 复制链接). Samples: the prototype panel. A hold on the card opens its context menu,
    /// which takes the touch, so the hold never reaches 分享.
    @ViewBuilder
    private func shareButton<Face: View>(_ item: L02SavedShare?, @ViewBuilder face: () -> Face) -> some View {
        if isLive, let item {
            CheinShareNow(title: item.name, text: item.text, link: item.link, label: face)
        } else {
            Button(action: { startShare(item) }, label: face)
        }
    }

    private func startShare(_ item: L02SavedShare?) {
        if isLive {
            sharing = item
        } else {
            share = true
        }
    }

    // MARK: data

    private var favHeight: CGFloat { CheinSpace.rowHeight * 3 + CheinRadius.xs + 2 }
    /// `.home-search-post .pic`: 150 pt.
    private var picHeight: CGFloat { 150 }

    /// `hiddenFavs` key: kind and id, so post 12 and theme 12 are never the same row.
    static func favKey(_ kind: String, _ id: String) -> String { "\(kind):\(id)" }

    private var visiblePosts: [L02PostCard] {
        (livePosts ?? L02Favs.posts).filter { showsPost($0.id) }
    }
    private var visibleFavs: [L02Fav] {
        // Live: only what the server listed, never samples.
        let nodes: [L02Fav] = isLive ? (liveNodes ?? []) : L02Favs.nodes
        return (tab == 1 ? (liveTopics ?? L02Favs.topics) : nodes).filter { !session.hiddenFavs.contains(Self.favKey($0.kind, $0.id)) }
    }
    /// Every filter of the saved posts: not just removed from 收藏 (`hiddenFavs`), not by a blocked person.
    private func showsPost(_ id: String) -> Bool {
        !session.hiddenFavs.contains(Self.favKey("post", id)) && !blocked.contains(liveAuthors[id])
    }
    /// How many of a next page's new rows show (the same filters as `visiblePosts` / `visibleFavs`).
    private func visibleCount(_ fresh: [String], kind: String) -> Int {
        if kind == "post" { return fresh.filter { showsPost($0) }.count }
        return fresh.filter { !session.hiddenFavs.contains(Self.favKey("topic", $0)) }.count
    }
    /// 已加载全部… only when it is true: in live, only once the list has ended (`L02SavedPaging`).
    private var showsLoadedLine: Bool {
        guard isLive else { return true }
        return currentPaging?.ended ?? true
    }
    /// The live paging of the tab on screen (nil: samples, or nothing read yet).
    private var currentPaging: L02SavedPaging? { tab == 0 ? postPaging : (tab == 1 ? topicPaging : nil) }
    /// The next page is read once one of the last rows shows.
    private static let nearEnd = 3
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
        case 2: return CheinCopy(zh: "暂无收藏的据点", en: "No saved spots")
        default: return CheinCopy(zh: "暂无收藏的帖文", en: "No saved posts")
        }
    }

    private var loadedLine: CheinCopy {
        switch tab {
        case 1: return CheinCopy(zh: "已加载全部主题", en: "All themes loaded")
        case 2: return CheinCopy(zh: "已加载全部据点", en: "All spots loaded")
        default: return CheinCopy(zh: "已加载全部帖文", en: "All posts loaded")
        }
    }

    // MARK: actions

    /// settings.js / me push `my-likes` with `params: { tab }` (0 帖文 · 1 主题 · 2 据点).
    private func openTab() {
        guard let raw = session.stack.last(where: { $0.id == "my-likes" })?.params["tab"], let index = Int(raw) else { return }
        tab = min(max(index, 0), tabs.count - 1)
    }

    /// Live: the approved post page (L06 `post-detail`, which reads and writes the real post) by its server id;
    /// a legacy creativesquare post says so. Samples keep the prototype `square` page.
    private func openPost(_ post: L02PostCard) {
        guard isLive else {
            session.open(CheinLink.to("square"), item: post.id)
            return
        }
        var params: [String: String] = ["id": post.id]
        if liveLegacy.contains(post.id) { params["generation"] = "legacy" }
        session.open(CheinLink.to("post-detail"), params: params)
    }

    private func openFav(_ item: L02Fav) {
        session.open(CheinLink.to(item.kind == "node" ? "poi-detail" : "topic-detail"), item: item.id)
    }

    /// `key` is `favKey(kind, id)`: kind "post", "topic" or "node".
    private func unsave(_ key: String) {
        likeTaps += 1
        withAnimation(CheinMotion.push) { _ = session.hiddenFavs.insert(key) }
        session.beginUndo(L02SNCopy.unsaved) { [session] in
            withAnimation(CheinMotion.push) { _ = session.hiddenFavs.remove(key) }
        }
        guard let data = L02SocialLive.data else { return }
        let parts = key.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, parts[0] == "post" || parts[0] == "topic" || parts[0] == "node" else { return }
        let kind: String = parts[0]
        let id: String = parts[1]
        // The write goes out once the undo window has passed and the item is still removed.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            guard session.hiddenFavs.contains(key) else { return }
            let result: L02LiveWrite
            if kind == "node" {
                result = await data.unsaveNode(id: id)
            } else {
                result = await data.unsave(kind: kind, id: id)
            }
            switch result {
            case .done:
                // The server's list closed up: the next read starts on the page that holds the next unread row.
                let dropped: Bool
                if kind == "post" {
                    livePosts = livePosts?.filter { $0.id != id }
                    dropped = postPaging?.removed(id) ?? false
                } else if kind == "node" {
                    liveNodes = liveNodes?.filter { $0.id != id }
                    dropped = false
                } else {
                    liveTopics = liveTopics?.filter { $0.id != id }
                    dropped = topicPaging?.removed(id) ?? false
                }
                _ = session.hiddenFavs.remove(key)
                if dropped { loadMore(kind) }
            case .unknown:
                // u3-allin-1226: no answer is not a removal. The row stays out until the next read of the list, which
                // is the server's word: refreshing shows it again if it is still saved (`loadLive` clears these).
                unconfirmed.insert(key)
                session.say(CheinCopy(zh: "取消收藏待确认，请稍后刷新", en: "Unsave not confirmed. Refresh later."), lang)
                // MP mylike.js: a 据点 toggle without a clear answer reads the list again (never a second toggle).
                if kind == "node" { await loadNodes() }
            case .signInRequired:
                withAnimation(CheinMotion.push) { _ = session.hiddenFavs.remove(key) }
                session.say(CheinCopy(zh: "请先登录", en: "Sign in first"), lang)
            case .failed(let message):
                withAnimation(CheinMotion.push) { _ = session.hiddenFavs.remove(key) }
                session.say(L02Reason.copy(message, else: CheinCopy(zh: "取消收藏失败", en: "Couldn't unsave")), lang)
            }
        }
    }

    /// Reads the next page of `kind` ("post" / "topic") when its paging allows it. Each list has its own read (one at
    /// a time per list), so opening 主题 while posts are read still loads the themes.
    private func loadMore(_ kind: String) {
        guard let data = L02SocialLive.data else { return }
        var paging = kind == "post" ? postPaging : topicPaging
        guard let read = paging?.begin() else { return }
        store(paging, kind)
        Task { @MainActor in
            let result: CheinLoad<L02LiveSavedPage> = await data.savedPage(kind: kind, page: read.page, size: L02LiveSaved.pageSize)
            // A first page (refresh, another account) may have replaced the paging meanwhile: its ticket then differs.
            guard var current = kind == "post" ? postPaging : topicPaging else { return }
            switch result {
            case .loaded(let value):
                let rows: [String] = kind == "post" ? value.posts.map(\.id) : value.topics.map(\.id)
                let answer: L02SavedPaging.Answer = current.receive(ticket: read.ticket, scope: value.scope, rows: rows,
                                                                    total: value.total, more: value.more)
                switch answer {
                case .added(let fresh):
                    append(value, only: Set(fresh), kind: kind)
                    // No visible row but more on the server: no card appears to ask again, so read on by itself.
                    let next: L02SavedPaging.Follow = current.note(answer, visible: visibleCount(fresh, kind: kind))
                    store(current, kind)
                    if next == .readOn { loadMore(kind) }
                case .stale:
                    break
                case .accountChanged:
                    dropAll()
                    await loadLive(first: true)
                }
            case .empty:
                // No rows on that page: the list ends there.
                let answer: L02SavedPaging.Answer = current.receive(ticket: read.ticket, scope: current.scope, rows: [])
                if case .added = answer {
                    _ = current.note(answer, visible: 0)
                    store(current, kind)
                }
            case .failed, .loading:
                current.fail(ticket: read.ticket)
                store(current, kind)
            }
        }
    }

    /// No row of the tab on screen, but its list has not ended: clear a failure and read the next page.
    private func readWhenNothingShows() {
        guard isLive, tab == 0 || tab == 1 else { return }
        let kind = tab == 0 ? "post" : "topic"
        var paging = currentPaging
        guard paging?.showsEmpty == false else { return }
        paging?.resumeWhenNothingShows()
        store(paging, kind)
        loadMore(kind)
    }

    /// 加载更多 after five reads in a row showed nothing: the next round.
    private func tapMore() {
        let kind = tab == 0 ? "post" : "topic"
        var paging = currentPaging
        paging?.tapMore()
        store(paging, kind)
        loadMore(kind)
    }

    private func retryMore() {
        let kind = tab == 0 ? "post" : "topic"
        var paging = currentPaging
        paging?.retry()
        store(paging, kind)
        loadMore(kind)
    }

    private func store(_ paging: L02SavedPaging?, _ kind: String) {
        if kind == "post" { postPaging = paging } else { topicPaging = paging }
    }

    /// The rows of a next page that are new (by id), after the ones shown.
    private func append(_ value: L02LiveSavedPage, only fresh: Set<String>, kind: String) {
        if kind == "post" {
            let posts = value.posts.filter { fresh.contains($0.id) }
            livePosts = (livePosts ?? []) + posts.map { item in
                L02PostCard(id: item.id, who: CheinCopy(zh: item.author, en: item.author), when: CheinCopy(zh: item.when, en: item.when),
                            text: CheinCopy(zh: item.text, en: item.text), likes: item.likes, comments: item.comments, imageURL: item.imageURL)
            }
            for item in posts {
                if let face = item.authorAvatar { liveFaces[item.id] = face }
                if let author = item.authorID { liveAuthors[item.id] = author }
                if item.legacy { liveLegacy.insert(item.id) }
            }
        } else {
            let topics = value.topics.filter { fresh.contains($0.id) }
            liveTopics = (liveTopics ?? []) + topics.map { item in
                L02Fav(id: item.id, name: CheinCopy(zh: item.name, en: item.name), type: CheinCopy(zh: item.detail, en: item.detail),
                       page: "topic-detail", kind: "topic", imageURL: item.imageURL)
            }
        }
    }

    /// Another account answered: nothing of the last one stays on the page.
    private func dropAll() {
        livePosts = nil
        liveTopics = nil
        liveFaces = [:]
        liveLegacy = []
        liveAuthors = [:]
        postPaging = nil
        topicPaging = nil
        liveNodes = nil
        nodesFailed = false
        session.hiddenFavs.removeAll()
    }

    /// u3-allin5-1226: reads the saved 据点 (when offered). A failed read keeps the rows shown.
    private func loadNodes() async {
        guard let data = L02SocialLive.data, data.savedNodesOffered else { return }
        let result: CheinLoad<[L02LiveSavedNode]> = await data.savedNodes()
        switch result {
        case .loaded(let rows):
            settleNodeUnsaves()
            liveNodes = rows.map { row in
                L02Fav(id: row.id, name: CheinCopy(zh: row.name, en: row.name), type: CheinCopy(zh: row.address, en: row.address),
                       page: "poi-detail", kind: "node", imageURL: row.cover)
            }
            nodesFailed = false
        case .empty:
            settleNodeUnsaves()
            liveNodes = []
            nodesFailed = false
        case .failed, .loading:
            nodesFailed = true
        }
    }

    /// The server's list decides an unconfirmed 据点 removal: still listed shows again, gone stays gone.
    private func settleNodeUnsaves() {
        let keys: [String] = Array(unconfirmed.filter { $0.hasPrefix("node:") })
        for key in keys {
            unconfirmed.remove(key)
            session.hiddenFavs.remove(key)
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
        case .loaded, .empty:
            // The list as the server has it now: an unconfirmed unsave shows again if the row is still saved.
            for key in unconfirmed { session.hiddenFavs.remove(key) }
            unconfirmed.removeAll()
        case .failed, .loading:
            break
        }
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
            liveFaces = Dictionary(value.posts.compactMap { item in item.authorAvatar.map { (item.id, $0) } },
                                   uniquingKeysWith: { first, _ in first })
            liveLegacy = Set(value.posts.filter(\.legacy).map(\.id))
            liveAuthors = Dictionary(value.posts.compactMap { item in item.authorID.map { (item.id, $0) } },
                                     uniquingKeysWith: { first, _ in first })
            // A first page starts both lists over (pull to refresh, 重试, another account).
            postPaging = L02SavedPaging(size: L02LiveSaved.pageSize, scope: value.scope, first: value.posts.map(\.id),
                                        total: value.postsTotal, more: value.postsHaveMore)
            topicPaging = L02SavedPaging(size: L02LiveSaved.pageSize, scope: value.scope, first: value.topics.map(\.id),
                                         total: value.topicsTotal, more: value.topicsHaveMore)
            withAnimation(CheinMotion.push) { phase = "normal" }
            // A first page with no visible row (all by blocked people) while the server has more: read on.
            if currentIDs.isEmpty { readWhenNothingShows() }
        case .empty:
            livePosts = []
            liveTopics = []
            postPaging = nil
            topicPaging = nil
            withAnimation(CheinMotion.push) { phase = "empty" }
        case .failed:
            withAnimation(CheinMotion.push) { phase = hadData ? "partial" : "error" }
        case .loading:
            break
        }
        await loadNodes()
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
            if liveNodesTab && nodesFailed {
                // The 据点 on screen were not read again: never 已刷新 over them.
                session.say(CheinCopy(zh: "刷新没有成功，显示的是上次的收藏", en: "Refresh failed. Showing your last saved items."), lang)
            } else if live == "normal" {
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

/// Direction A 朱印 page metrics (prototype `.a1-*` side margin is 20 pt).
enum L02A1 {
    static let side = CheinPaperMetric.side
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
    @State private var successTaps = 0
    @State private var selectTaps = 0
    /// zz-invite-1219d.js: the received team invitation, a centred card over the list (`invite` opens it on arrival).
    @State private var inviteOpen = false
    @State private var inviteSeeded = false

    private var live: String { phase.isEmpty ? state : phase }
    /// Live data registered: rows come from the app's inbox and only real writes are offered.
    private var isLive: Bool { L02SocialLive.data != nil }
    /// The notice kind each segment shows (0 = all). Live: the inbox read has no 活动 rows (the community
    /// notifications read is not wired into this page), so the 活动 segment is not offered.
    private var tabKinds: [Int] { isLive ? [0, 1, 3] : [0, 1, 2, 3] }
    private var tabs: [String] {
        tabKinds.map { kind in
            switch kind {
            case 1: return CheinCopy(zh: "互动", en: "Social").text(lang)
            case 2: return L02Copy.events.text(lang)
            case 3: return CheinCopy(zh: "系统", en: "System").text(lang)
            default: return L02Copy.all.text(lang)
            }
        }
    }
    private var rows: [L02Notice] {
        let kind: Int = tab < tabKinds.count ? tabKinds[tab] : 0
        return session.notices.filter { merchantAccess.showsNotice(page: $0.page) && (kind == 0 || $0.kind == kind) }
    }
    /// zz-discover.js: the card shows on `normal` until 打开 is tapped once (`pushOn = true` whatever the answer).
    /// `invite` renders the `normal` list underneath the invitation card.
    private var showPushCard: Bool { (live == "normal" || live == "invite") && !session.pushOn }

    var body: some View {
        ZStack(alignment: .top) {
            scroll
            overlays
        }
        .l02PaperScreen()
        .l02SNBar(L02SNCopy.notifications.text(lang), ownGlass: true, onBack: { session.pop() }) {
            // A1: 全部标为已读 and 通知设置 live only in the toolbar ⋯.
            L02SNGlassButton(system: "ellipsis", label: L02SNCopy.more) { menu = true }
                .cheinMenuSource()
        }
        .overlay {
            L02InviteCardLayer(
                invite: .sample,
                isPresented: $inviteOpen,
                onDecline: { session.say(CheinCopy(zh: "已婉拒", en: "Declined"), lang) },
                onViewTeam: { session.open(CheinLink.to("team-detail"), state: "member", params: ["teamId": "31"]) },
                onProfile: { session.open(CheinLink.to("user-profile"), params: ["name": L02TeamInvite.sample.inviterName.zh]) },
                onMute: { session.say(CheinCopy(zh: "已静音", en: "Muted"), lang) },
                onReport: { session.open(CheinLink.to("report")) }
            )
        }
        .cheinHaptic(.success, trigger: successTaps)
        .cheinHaptic(.selection, trigger: selectTaps)
        .task { await loadLive(first: true) }
        .task {
            // Prototype `later(root, openReceived)`: the list settles, then the card arrives over it (fixture state only).
            guard state == "invite", !inviteSeeded, L02SocialLive.data == nil else { return }
            inviteSeeded = true
            try? await Task.sleep(nanoseconds: L02Timing.beat / 2)
            inviteOpen = true
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if live == "signed-out" {
                    L02SNStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view").text(lang),
                        detail: CheinCopy(zh: "登录后查看点赞、评论和活动提醒", en: "Sign in to view likes, comments, and event reminders").text(lang),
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
                    CheinPaperSegmented(tabs, selection: $tab)
                        .padding(.horizontal, L02A1.side)
                    stateBody
                }
            }
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.sectionTop * 2)
            .animation(CheinMotion.push, value: showPushCard)
        }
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
                // zzz-a1-1219f.js drops the explanatory line under the empty title.
                title: CheinCopy(zh: "还没有通知", en: "No notifications yet").text(lang),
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
                            // 置顶 is stored nowhere for a live conversation, so live rows offer no pin.
                            onPin: isLive ? nil : { pin(item.id) },
                            onMute: { mute(item.id) },
                            onDelete: { delete(item.id) }
                        ) {
                            L02SNNoticeRow(
                                item: item,
                                thumb: ["n0", "n1", "n2"].contains(item.id),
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
        // `.a1-gt`: one grey count line under the segmented control (mark-all is in ⋯).
        return Text(count > 0 ? CheinCopy(zh: "\(count) 条未读", en: "\(count) unread").text(lang) : CheinCopy(zh: "全部已读", en: "All read").text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink2)
            .contentTransition(.numericText())
            .animation(CheinMotion.push, value: count)
            .l02Wrap()
            // social.js:174 `margin:12px 16px 4px`: the count starts on the title's line, as the card and the segments do.
            .padding(.horizontal, L02A1.side)
            .padding(.top, CheinSpace.side)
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

    /// `.np-card`: seal tile, 打开推送 / one line, cream 打开 capsule on the paper card.
    private var pushCard: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "bell")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.onSeal)
                .frame(width: 40, height: 40)
                .background(CheinPaper.seal, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(CheinCopy(zh: "打开推送", en: "Turn on notifications").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .l02Wrap()
                Text(CheinCopy(zh: "集合、开场和退款提醒", en: "Meetup, start and refund reminders").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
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
            } label: {
                Text(CheinCopy(zh: "打开", en: "Turn on").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.onPrimary)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 36)
                    .background(CheinPaper.primary, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Capsule())
            }
            .buttonStyle(L02PressStyle())
            .fixedSize()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 14)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, L02A1.side)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, L02A1.side)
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
        if L02SocialLive.data == nil, L02TeamInvite.carries(item) {
            // The sample 林夏 row: the invitation card opens over the list (the list stays behind it).
            inviteOpen = true
            return
        }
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
            return CheinCopy(zh: "结果待确认，请下拉刷新", en: "Not confirmed yet. Pull down to refresh.")
        case .signInRequired:
            return CheinCopy(zh: "请先登录", en: "Sign in first")
        case .failed(let message):
            // u3-allin-1226: the server's reason (hide is refused with one) on the Chinese page when it is a short sentence.
            return L02Reason.copy(message, else: CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later."))
        case .done:
            return CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later.")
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
                session.say(CheinCopy(zh: "已设为免打扰", en: "Muted"), lang)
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
            withAnimation(CheinMotion.push) { session.restoreNotice(item, at: index) }
        }
        guard let data = L02SocialLive.data else { return }
        // LATE L02-1: the id stays pending, so a pull or a reload in the undo window keeps the row out and
        // the hide is still sent once the window has passed (unless 撤销 took the id back).
        session.pendingNoticeHides.insert(id)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            guard session.pendingNoticeHides.contains(id) else { return }
            let result: L02LiveWrite = await data.noticeHide(param: item.param)
            if result == .done {
                // The server leaves the row out from now on; a new message may bring the conversation back.
                session.pendingNoticeHides.remove(id)
                return
            }
            if result == .unknown {
                // Not confirmed: the next read shows what the server kept.
                session.pendingNoticeHides.remove(id)
            } else {
                withAnimation(CheinMotion.push) { session.restoreNotice(item, at: index) }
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
            let fresh: [L02Notice] = rows.map { row in
                L02Notice(id: row.id, kind: row.kind, unread: row.unread, symbol: row.symbol,
                          title: CheinCopy(zh: row.title, en: row.titleEN ?? row.title), body: CheinCopy(zh: row.body, en: row.bodyEN ?? row.body),
                          when: CheinCopy(zh: row.when, en: row.whenEN ?? row.when), page: row.page, param: row.param)
            }
            session.notices = session.liveNotices(fresh)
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var pressed = false

    var body: some View {
        // zzz-a1-1219f.js `.nrow{padding:14px 20px;gap:14px;min-height:76px}`.
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: glyph)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.onSeal)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background { iconFill.clipShape(Circle()) }
                // u3-allin-1226: the icon of a fixed 44 pt circle caps at .xxxLarge.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    titleLine
                    bodyLine
                }
                .padding(.bottom, 14)
                Rectangle().fill(CheinPaper.line).frame(height: 0.5).accessibilityHidden(true)
            }
            if thumb {
                CheinPicture(item.id == "n6" ? "home-search/fog.jpg" : "fe-night.jpg")
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(.horizontal, L02A1.side)
        .padding(.top, 14)
        .background(pressed ? CheinPaper.press : .clear)
        .animation(CheinMotion.press, value: pressed)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onLongPressGesture(minimumDuration: TimeInterval(L02Timing.beat) / 1_000_000_000, maximumDistance: CheinRadius.xs, perform: onMore) { down in
            pressed = down
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: (item.unread ? CheinCopy(zh: "未读，", en: "Unread, ").text(lang) : "") + [item.title.text(lang), item.body.text(lang), item.when.text(lang)].filter { !$0.isEmpty }.joined(separator: "，")))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text(L02SNCopy.more.text(lang)), onMore)
    }

    /// u3-allin-1226: at accessibility sizes the time goes under the title instead of squeezing it into a narrow column.
    private var titleLayout: AnyLayout {
        if typeSize.isAccessibilitySize {
            return AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
        }
        return AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.xs))
    }

    private var titleLine: some View {
        titleLayout {
            HStack(alignment: .center, spacing: CheinRadius.xs - 2) {
                if item.unread {
                    Circle()
                        .fill(CheinPaper.hot)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        .transition(.scale.combined(with: .opacity))
                }
                Text(item.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.when.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink3)
                .fixedSize()
        }
    }

    private var bodyLine: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            // An empty body (a chat row without a line) draws no Text; the ⋯ button keeps its place.
            if item.body.text(lang).isEmpty {
                Spacer(minLength: 0)
            } else {
                Text(item.body.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineSpacing(CheinRadius.xs / 2)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(action: onMore) {
                Image(systemName: "ellipsis")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum / 2 + CheinRadius.xs)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L02PressStyle(scale: 0.9))
            .accessibilityLabel(Text(L02SNCopy.more.text(lang)))
            .cheinMenuSource()
        }
    }

    private var glyph: String {
        switch item.symbol {
        case "heart": return "heart.fill"
        case "bubble.left": return "bubble.left.fill"
        case "ticket": return "ticket.fill"
        case "person": return "person.fill"
        case "person.3": return "person.3.fill"
        case "person.2": return "person.2.fill"
        case "storefront": return "storefront.fill"
        case "megaphone": return "megaphone.fill"
        default: return item.symbol
        }
    }

    private var tint: Color {
        switch item.symbol {
        case "heart": return CheinPaper.discPink
        case "bubble.left": return CheinPaper.discBlue
        case "ticket", "person.2": return CheinPaper.discGreen
        default: return CheinColor.strong
        }
    }

    /// social.js `tint`: #FF375F · #0A84FF · #30D158 · #7B5BD6 · #FF9F0A · #B3141D · #636366.
    @ViewBuilder
    private var iconFill: some View {
        switch item.symbol {
        case "person": CheinPaper.discPurple
        default: tint
        }
    }
}

// MARK: - 通知设置 (notify-settings) — zz-discover.js

struct L02NotifySettings: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    /// u3-allin-1226: coming back from iOS Settings re-reads the permission, so 去设置 → allow → back clears the banner.
    @Environment(\.scenePhase) private var scenePhase
    @State private var flags: [String: Bool] = [:]
    @State private var phase = ""
    @State private var quietSheet = false
    @State private var askSystem = false
    @State private var warnTaps = 0
    @State private var successTaps = 0
    @State private var busy = false

    private var live: String { phase.isEmpty ? state : phase }
    /// Live data registered. Only the iOS permission (and its Settings link) is real: the reminder switches and
    /// 勿扰时段 have no saved preference in the app yet, so they are not shown.
    private var isLive: Bool { L02SocialLive.data != nil }
    private var denied: Bool { live == "denied" }
    private var quietValue: CheinCopy { session.quietLabel ?? L02Copy.off }

    var body: some View {
        ZStack(alignment: .top) {
            CheinAmbientGround()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if live == "signed-out" || live == "loading" || live == "error" {
                        gapState
                    } else {
                    if denied {
                        deniedBanner
                            .padding(.bottom, CheinRadius.s)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    topGroup
                    #if canImport(ActivityKit) && os(iOS)
                    if !ActivityAuthorizationInfo().areActivitiesEnabled {
                        L02SNGroup {
                            L02SNValueCell(
                                title: CheinCopy(zh: "实时活动", en: "Live Activities").text(lang),
                                symbol: "iphone",
                                value: CheinCopy(zh: "已关闭", en: "Off").text(lang),
                                action: { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
                            )
                        }
                    }
                    #endif
                    if !isLive {
                        ForEach(Array(L02NotifyGroups.rows.enumerated()), id: \.offset) { _, group in
                            L02SNGroupTitle(title: group.0.text(lang))
                            groupCard(group.1)
                        }
                    }
                    // zzz-a1-1219f.js drops the `.group-foot` line under the last group.
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop * 2)
                .animation(CheinMotion.push, value: denied)
            }
            overlays
        }
        .l02Screen(.settings)
        .l02SNBar(L02SNCopy.settings.text(lang), onBack: { session.pop() })
        .cheinHaptic(.warning, trigger: warnTaps)
        .cheinHaptic(.success, trigger: successTaps)
        .onAppear(perform: seed)
        .task { await readLivePush() }
        .onChange(of: scenePhase) { _, next in
            guard next == .active else { return }
            Task { @MainActor in await readLivePush() }
        }
    }

    /// State gap (create area): the toggles are saved to the account, so guests sign in first and the read can
    /// wait or fail (proto zz-discover.js notify-settings).
    @ViewBuilder
    private var gapState: some View {
        if live == "signed-out" {
            L02SNStateBox(
                symbol: "person",
                title: CheinCopy(zh: "登录后查看", en: "Sign in to view").text(lang),
                detail: CheinCopy(zh: "登录后设置要接收哪些提醒", en: "Sign in to choose which reminders you get").text(lang),
                actionTitle: L02SNCopy.login.text(lang),
                action: { session.open(CheinLink.to("login")) }
            )
        } else if live == "error" {
            L02SNStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "提醒设置加载失败", en: "Couldn't load reminder settings").text(lang),
                detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again").text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: busy,
                action: retry
            )
        } else {
            // Reference notify-settings@loading: proto.js `ui.skeleton('list')`, a 112×70 block and two lines per row.
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<5, id: \.self) { _ in
                    HStack(alignment: .top, spacing: CheinRadius.s) {
                        L02SNShimmer(height: CheinSpace.rowHeight + 8, radius: CheinRadius.s)
                            .frame(width: CheinSpace.rowHeight * 1.8)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L02SNShimmer(height: CheinSpace.side, radius: CheinRadius.s)
                                .padding(.trailing, CheinSpace.side * 3)
                            L02SNShimmer(height: CheinRadius.s, radius: CheinRadius.s)
                                .padding(.trailing, CheinSpace.rowHeight * 1.6)
                        }
                        .padding(.top, CheinRadius.s + 2)
                    }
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
            if !isLive {
                L02SNValueCell(
                    title: CheinCopy(zh: "勿扰时段", en: "Do Not Disturb hours").text(lang),
                    symbol: "clock",
                    value: quietValue.text(lang),
                    action: { quietSheet = true }
                )
                .cheinMenuSource()
            }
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

/// What a saved item shares (我的收藏 › 分享): its own text and, only while a share base is set, its own link, as the
/// 帖文 feed builds them. nil when there is neither text nor a link: then no 分享 is drawn.
struct L02SavedShare: Identifiable, Equatable {
    let id: String
    let name: String
    let text: String
    let link: String?

    static func post(id: String, text: String, author: String, link: (String) -> String? = { CheinShareLink.link($0) }) -> L02SavedShare? {
        let key = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = link("pages/square/detail/index?id=\(key)")
        guard !body.isEmpty || address != nil else { return nil }
        let who = author.trimmingCharacters(in: .whitespacesAndNewlines)
        return L02SavedShare(id: "post:\(key)", name: body.isEmpty ? who : String(body.prefix(30)), text: String(body.prefix(80)), link: address)
    }

    static func topic(id: String, name: String, link: (String) -> String? = { CheinShareLink.link($0) }) -> L02SavedShare? {
        let key = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = link("pages/topic/index/index?id=\(key)")
        guard !title.isEmpty || address != nil else { return nil }
        return L02SavedShare(id: "topic:\(key)", name: title, text: title, link: address)
    }

    /// A saved 据点 (mini-program mylike.js `onShareAppMessage`, `dataset.type === 'node'`): its own page
    /// `subpackageRoam/poi-detail/index?poiId=`, the form of Core's `PublicContentShareLink.poi(id:)`. Only with that
    /// link: a place has no text worth sharing alone, so without a share base no 分享 is drawn.
    static func node(id: String, name: String, link: (String) -> String? = { CheinShareLink.link($0) }) -> L02SavedShare? {
        let key = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let poiID = Int(key), poiID > 0, let address = link("subpackageRoam/poi-detail/index?poiId=\(poiID)") else { return nil }
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return L02SavedShare(id: "node:\(poiID)", name: title, text: title, link: address)
    }
}

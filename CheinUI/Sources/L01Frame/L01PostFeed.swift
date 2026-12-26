import CheinAssets
import CheinDesign
import CheinRoute
import Combine
import SwiftUI
#if canImport(UIKit)
import CoreImage
import UIKit
#endif

/// Sizes of the Threads renderer (`proto/pages/channel/threads.js`, `.th2-*`) that CheinSpace does not tokenise.
enum L01FeedSize {
    static let avatar: CGFloat = 36
    static let badge: CGFloat = 18
    static let badgeRing: CGFloat = 23
    static let tileWidth: CGFloat = 177
    static let tileHeight: CGFloat = 236
    static let tileGap: CGFloat = 6
    static let singleMax: CGFloat = 340
    static let linkCover: CGFloat = 220
    static let playThumb: CGFloat = 56
    static let recWidth: CGFloat = 148
    static let recAvatar: CGFloat = 72
    static let burst: CGFloat = 86
    static let actPill: CGFloat = 32
    static let refreshDot: CGFloat = 26
    /// `.state-box`: 28 pt margin and 28 pt padding over the tile, 30 of it in `L01ClubsStateBox`.
    static let stateTop: CGFloat = 26
    // v36 .state-box increases the gap between title and compose row by 126 pt in both languages.
    static let refreshHeight: CGFloat = 126
}

/// Motion values of the Threads renderer (threads.js keyframes th2-heart / th2-spin / th2-burst).
enum L01FeedTime {
    static let heartDip: TimeInterval = 0.15
    static let heartPop: TimeInterval = 0.175
    static let heartSettle: TimeInterval = 0.175
    static let spin: TimeInterval = 0.55
    static let burstIn: TimeInterval = 0.19
    static let burstHold: TimeInterval = 0.22
    static let burstOut: TimeInterval = 0.34
}

/// threads.js `fmt`: 1,234 · 1.2万 (English: 12.3K).
private func l01FeedCount(_ n: Int, _ lang: CheinLang) -> String {
    if n < 0 { return "" }
    if n >= 10000 {
        let tenths = (Double(n) / 1000).rounded() / 10
        let whole = tenths.rounded() == tenths
        if lang == .en {
            let k = (Double(n) / 100).rounded() / 10
            return (k.rounded() == k ? String(Int(k)) : String(k)) + "K"
        }
        return (whole ? String(Int(tenths)) : String(tenths)) + "万"
    }
    if n >= 1000 {
        let s = String(n)
        let split = s.index(s.endIndex, offsetBy: -3)
        return String(s[..<split]) + "," + String(s[split...])
    }
    return String(n)
}

/// threads.js `hashify`: #tags in the accent colour.
private func l01FeedRich(_ text: String) -> AttributedString {
    var out = AttributedString()
    var run = ""
    var tag = false
    func flush() {
        guard !run.isEmpty else { return }
        var piece = AttributedString(run)
        if tag && run.count > 1 { piece.foregroundColor = CheinColor.accent }
        out.append(piece)
        run = ""
    }
    for ch in text {
        if ch == "#" {
            flush()
            tag = true
            run.append(ch)
            continue
        }
        if tag && (ch.isWhitespace || "，。！？".contains(ch)) {
            flush()
            tag = false
        }
        run.append(ch)
    }
    flush()
    return out
}

// MARK: - 帖文 root

extension L01Session {
    var publishedCards: [L01Fixtures.FeedCard] {
        posts.items.filter { !$0.review }.map { post in
            let text = [post.topic, post.text].filter { !$0.isEmpty }.joined(separator: " ")
            let place = post.place.isEmpty ? CheinCopy(zh: "城瘾广场", en: "Square") : CheinCopy(zh: post.place, en: post.place)
            return L01Fixtures.FeedCard(
                id: post.id, name: L01Fixtures.meName, follow: nil, topic: place,
                when: CheinCopy(zh: "刚刚", en: "Just now"), body: CheinCopy(zh: text, en: text),
                likes: 0, comments: 0, reposts: 0, shares: 0, verified: false,
                photos: post.photos.count, play: nil, mine: true
            )
        }
    }
}

/// 帖文 root. `proto/pages/core/roots.js` id 'post-feed' as overridden by `proto/pages/channel/threads.js`
/// (compose row, Threads cards, 为你推荐 after the second post, refreshing state), zz-ix.js (long-press lift menu,
/// ＋ fan), zz-flow.js (pull-to-refresh), proto.js (large title, dock hides on scroll and the ＋ takes over).
struct PostFeedPage: View {
    @Environment(\.l01Account) private var source
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    /// zz-bg.js: 帖文 shares the player's 主页 background (`own() || profile-hero.jpg`).
    @AppStorage(L01Pictures.bUserBgKey) private var ownBackdrop: String = ""
    /// Live feed (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<[L01LivePost]>? = L01Live.provider == nil ? nil : .loading
    @State private var reloads = 0
    @State private var reloading = false
    /// The pages after the first one (`live`), where the next one starts (nil: the feed ends) and whether it failed.
    /// The rows carry what a card needs beyond the post (lane, theme, follow and repost state).
    @State private var firstRows: [L01FeedRow] = []
    @State private var older: [L01FeedRow] = []
    @State private var next: L01PostsCursor?
    @State private var olderFailed = false
    /// Whose feed is shown (nil: a guest's).
    @State private var shownFor: Int?
    /// Authors followed from a card (MP `onFollowPost` changes every card of the author) and those being followed now.
    @State private var followedAuthors: Set<Int> = []
    @State private var followingAuthors: Set<Int> = []
    /// Club posts reposted or undone from the feed (every row of the post shows it), and those being sent now.
    @State private var repostStates: [Int: L01FeedRepost] = [:]
    @State private var repostPending: Set<Int> = []
    @ObservedObject private var blocked = CheinBlocked.shared

    /// The prototype state, or the one the live read answers.
    private var shown: String {
        guard let live else { return state }
        if reloading { return "refreshing" }
        switch live {
        case .loading: return "loading"
        case .empty: return "empty"
        case .failed: return "error"
        case .loaded: return cards.isEmpty && next == nil ? "empty" : "normal"
        }
    }

    /// Every live row read so far.
    private var rows: [L01FeedRow] {
        guard case .loaded? = live else { return [] }
        return firstRows + older
    }

    /// Guests read the feed; the sign-in message is only for a server that refuses them (MP pages/talent/list).
    private var signedOut: Bool {
        if let live { return Self.isRefused(live) }
        return source.profileState(state) == "signed-out"
    }

    static func isRefused(_ live: CheinLoad<[L01LivePost]>) -> Bool {
        if case .failed(let message) = live { return message == L01LiveFail.signedOut }
        return false
    }

    static func card(_ post: L01LivePost) -> L01Fixtures.FeedCard {
        card(L01FeedRow(post: post))
    }

    /// A community row keeps `live-<post id>`; a club row is `live-club-<id>`, so the two never share a card.
    static func card(_ row: L01FeedRow) -> L01Fixtures.FeedCard {
        let post: L01LivePost = row.post
        let name: CheinCopy = post.author.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: post.author, en: post.author)
        // MP cy-post-card: 「+」 only when the server says the viewer does not follow the author yet.
        let follows: Bool = row.followsAuthor == false && !post.mine && (post.authorID ?? 0) > 0
        var card = L01Fixtures.FeedCard(
            id: "live-" + row.id,
            name: name,
            follow: follows ? CheinCopy(zh: "关注 \(name.zh)", en: "Follow \(name.en)") : nil,
            topic: post.topic.map { CheinCopy(zh: $0, en: $0) },
            when: CheinPostTime.label(post.createTime),
            body: CheinCopy(zh: post.body, en: post.body),
            likes: post.likes ?? -1,
            comments: post.comments ?? -1,
            reposts: post.reposts ?? -1,
            shares: -1,
            verified: post.verified,
            photos: post.photoURLs.count,
            play: Self.topicPlay(row),
            mine: post.mine
        )
        card.photoURLs = post.photoURLs
        card.avatarURL = post.avatarURL
        card.liveID = Int(post.id).flatMap { $0 > 0 ? $0 : nil }
        card.authorID = post.authorID.flatMap { $0 > 0 ? $0 : nil }
        card.liveLiked = post.liked
        return card
    }

    /// MP cy-post-card reference card: the theme a post refers to (`sportTopicId`, `sportName`). Nil without an id or a
    /// name (the theme was taken down): the card stays a plain post.
    static func topicPlay(_ row: L01FeedRow) -> L01Fixtures.FeedPlay? {
        guard row.topicID != nil, let title = row.topicTitle, !title.isEmpty else { return nil }
        return L01Fixtures.FeedPlay(
            kind: CheinCopy(zh: "主题", en: "Theme"),
            title: CheinCopy(zh: title, en: title),
            sub: CheinCopy(zh: "", en: ""),
            aria: CheinCopy(zh: "主题 \(title)", en: "Theme \(title)"),
            actions: [],
            host: nil,
            hostTitle: nil
        )
    }

    /// Reads the first page. A read that fails keeps the feed that is on screen (a pull says 动态加载失败); a refused read
    /// (signed out) always replaces it. `restart`: a pull, the feed begins again. Else (back from a page, the composer
    /// closed) the pages below stay, so the player finds the place again (`L01FeedPages`).
    @discardableResult
    private func load(restart: Bool = false) async -> Bool {
        guard let provider = L01Live.provider else {
            live = nil
            return true
        }
        let person = source.account?.id
        if person != shownFor {
            // Likes and own posts of the one before never stand on the new person's feed.
            shownFor = person
            live = .loading
            firstRows = []
            older = []
            next = nil
            olderFailed = false
            followedAuthors = []
            repostStates = [:]
        }
        switch live {
        case .loaded, .empty: reloading = true
        case nil, .loading, .failed: live = .loading
        }
        let page = await provider.l01PostsPage(after: nil)
        // Cancelled (page left): nothing to say. An answer for the person before is dropped.
        guard !Task.isCancelled, person == shownFor else { return true }
        reloading = false
        let result = L01FeedPages.first(page)
        if let live, Self.keepsShown(live, after: result) { return false }
        let shownRows = restart ? [] : rows
        live = result
        guard case .loaded(let fresh) = page else {
            firstRows = []
            older = []
            next = nil
            if case .empty = page { return true }
            return false
        }
        firstRows = fresh.feedRows
        // A pull reads every row anew with the server's follow and repost state; back from a page the kept rows below
        // still carry the old one, so what was confirmed here stays.
        if restart {
            followedAuthors = []
            repostStates = [:]
        }
        let below = L01FeedPages.below(fresh, shownRows: shownRows, next: next)
        older = below.older
        if next != below.next { olderFailed = false }
        next = below.next
        return true
    }

    /// The next page, when the end of the feed comes on screen. A page that fails keeps the rows and offers 重试; a
    /// read cancelled because the end row scrolled away says nothing and starts again when the row is back.
    private func loadOlder(from cursor: L01PostsCursor) async {
        guard let provider = L01Live.provider else { return }
        let result = await provider.l01PostsPage(after: cursor)
        guard let step = L01FeedPages.older(result, from: cursor, current: next, shown: rows, cancelled: Task.isCancelled) else { return }
        older += step.added
        next = step.next
        if step.failed { olderFailed = true } else { olderFailed = false }
    }

    /// A club row's repost state: the one confirmed from this feed, else the server's.
    private func repostState(_ row: L01FeedRow?) -> L01FeedRepost? {
        guard let row, row.clubID != nil, let id = Int(row.post.id), id > 0 else { return nil }
        return repostStates[id] ?? L01FeedRepost(reposted: row.reposted, count: row.post.reposts ?? 0)
    }

    private func repostAction(_ row: L01FeedRow?) -> (() -> Void)? {
        guard let row, row.clubID != nil, let id = Int(row.post.id), id > 0 else { return nil }
        return { repost(id, from: row) }
    }

    /// 转发 on a club post: one request per post at a time; the icon and count change only with the server's answer.
    private func repost(_ id: Int, from row: L01FeedRow) {
        guard !repostPending.contains(id), let before = repostState(row) else { return }
        guard let paging = L01Live.provider as? L01PostFeedData else { return }
        repostPending.insert(id)
        Task { @MainActor in
            let answer: L01RepostAnswer = await paging.l01ClubRepost(postID: id, reposted: before.reposted, count: before.count)
            repostPending.remove(id)
            switch answer {
            case .done(let state):
                repostStates[id] = state
            case .busy:
                break
            case .failed(let result):
                let text = CheinSafety.failureText(result)
                session.toast(CheinCopy(zh: text.zh, en: text.en))
            }
        }
    }

    private func followAction(_ member: Int?) -> (() -> Void)? {
        guard let member else { return nil }
        return { follow(member) }
    }

    /// 「+」 on a card: one request per author at a time; the badge turns only after the server confirmed it.
    private func follow(_ member: Int) {
        guard !followingAuthors.contains(member), !followedAuthors.contains(member) else { return }
        if L01Live.isGuest {
            session.open("login")
            return
        }
        guard let paging = L01Live.provider as? L01PostFeedData else { return }
        followingAuthors.insert(member)
        Task { @MainActor in
            let result: CheinSafetyResult = await paging.l01FollowAuthor(memberID: member)
            followingAuthors.remove(member)
            if result == .done {
                followedAuthors.insert(member)
                return
            }
            let text = CheinSafety.failureText(result)
            session.toast(CheinCopy(zh: text.zh, en: text.en))
        }
    }

    /// Native behaviour 7: a failed refresh keeps the feed that is shown; a refusal (signed out) does not.
    static func keepsShown(_ shown: CheinLoad<[L01LivePost]>, after result: CheinLoad<[L01LivePost]>) -> Bool {
        guard case .failed = result, !isRefused(result) else { return false }
        switch shown {
        case .loaded, .empty: return true
        case .loading, .failed: return false
        }
    }

    /// Pull to refresh: reads again and answers whether the read came back (no live feed: the sample page, true).
    private func refresh() async -> Bool {
        guard live != nil else { return true }
        return await load(restart: true)
    }

    var body: some View {
        L01ClubsPullScroll(onRefresh: { await refresh() }, failure: Self.failedTitle) {
            VStack(alignment: .leading, spacing: 0) {
                L01RootChrome(title: CheinCopy(zh: "帖文", en: "Posts")) {
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay { Circle().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 1).allowsHitTesting(false) }
                }
                .padding(.top, -CheinRadius.xs)
                if signedOut {
                    L01ClubsSignedOut(
                        title: CheinCopy(zh: "登录后查看帖文", en: "Sign in to view posts"),
                        detail: CheinCopy(zh: "登录后查看和发布帖文", en: "Sign in to view and publish posts"),
                        halo: true
                    )
                    .padding(.top, L01FeedSize.stateTop - 3)
                } else {
                    // threads.js: the feed opens straight on the compose row (no store card above it).
                    if shown == "refreshing" { refreshBanner }
                    // `.lt` ends at 96.4 and `.th2-compose` starts at 116.4; the first post follows it without a gap.
                    L01FeedComposeRow()
                        .padding(.top, CheinRadius.xs * 2)
                    if shown == "loading" {
                        L01ClubsSkeleton(kind: .list)
                    } else if shown == "error" {
                        failed
                    } else if shown == "empty" && (session.publishedCards.isEmpty || live != nil) {
                        L01ClubsStateBox(
                            symbol: "bubble.left",
                            title: CheinCopy(zh: "还没有帖文", en: "No posts yet"),
                            actionTitle: CheinCopy(zh: "发帖", en: "Post"),
                            halo: true
                        ) { session.open("post-compose") }
                        .padding(.top, L01FeedSize.stateTop)
                    } else {
                        feed
                    }
                }
            }
        }
        .background(alignment: .top) { L01BAmbient(picture: L01Pictures.bBackdrop(source == .preview ? ownBackdrop : ""), postFeed: true) }
        // Another person (in, out or changed) reads again: likes and own posts belong to the person.
        .task(id: "\(reloads) \(source.account?.id ?? 0)") { await load() }
        // 新建帖文 is a sheet, so this page never leaves the screen for it: a post just published or edited is read here.
        .onChange(of: session.composePresented) { _, open in if !open && live != nil { reloads += 1 } }
        .task(id: state) {
            guard live == nil, state == "refreshing" else { return }
            try? await Task.sleep(nanoseconds: UInt64(L01ClubsTime.refreshSettle * 1_000_000_000))
            guard !Task.isCancelled else { return }
            session.setState("post-feed", "normal")
        }
    }

    static let failedTitle = CheinCopy(zh: "动态加载失败", en: "Couldn't load posts")

    /// `ui.error` of threads.js: title, one line and 重试. A live read shows the server's own words when it sent some.
    private var failed: some View {
        L01ClubsStateBox(
            symbol: "exclamationmark.triangle",
            title: Self.failedTitle,
            detail: Self.failedDetail(live),
            actionTitle: CheinCopy(zh: "重试", en: "Retry"),
            halo: true
        ) {
            if live == nil { session.setState("post-feed", "normal") } else { reloads += 1 }
        }
        .padding(.top, L01FeedSize.stateTop)
    }

    static func failedDetail(_ live: CheinLoad<[L01LivePost]>?) -> CheinCopy {
        if case .failed(let message)? = live {
            let words = message.trimmingCharacters(in: .whitespacesAndNewlines)
            if !words.isEmpty {
                // A Chinese server sentence stays off the English page.
                return CheinCopy(zh: words, en: CheinSafety.serverSentence(words) == nil ? words : failedOwn.en)
            }
        }
        return failedOwn
    }

    private static let failedOwn = CheinCopy(zh: "动态加载失败，请重试", en: "Posts didn't load. Try again.")

    /// The cards of the feed. Local drafts and sample posts have no verified account ownership.
    private var cards: [L01Fixtures.FeedCard] {
        if case .loaded? = live {
            return rows.map { PostFeedPage.card($0) }.filter { !session.posts.removed.contains($0.id) && !blocked.contains($0.authorID) }
        } else if source == .preview {
            return session.publishedCards + L01Fixtures.feed.filter { !session.posts.removed.contains($0.id) }
        } else if CheinData.samplesAllowed {
            return L01Fixtures.feed.filter { !$0.mine && !session.posts.removed.contains($0.id) }
        }
        // Release: an empty live feed that is reloading, or one with only local posts, never shows sample posts.
        return []
    }

    private var feed: some View {
        let cards = self.cards
        let rowsByCard: [String: L01FeedRow] = Dictionary(rows.map { ("live-" + $0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // 为你推荐 are sample people: live feeds leave them out.
        let showsRecs = live == nil
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                L01ThreadCard(
                    card: card,
                    row: rowsByCard[card.id],
                    followsLive: card.authorID.map { followedAuthors.contains($0) } ?? false,
                    onFollow: followAction(card.authorID),
                    repostLive: repostState(rowsByCard[card.id]),
                    onRepost: repostAction(rowsByCard[card.id])
                )
                    // PERF-1224: fetch the next rows' remote photos while this one scrolls in.
                    .onAppear { Self.prefetch(after: index, in: cards) }
                if index < cards.count - 1 { L01ClubsHairline() }
                if index == 1 && showsRecs { L01FeedRecs() }
            }
            feedEnd
            Color.clear.frame(height: CheinSpace.titleToContent)
        }
    }

    /// Under the last card while the server has more: the next page is read when this comes on screen, or 重试.
    @ViewBuilder
    private var feedEnd: some View {
        if live != nil, let cursor = next {
            if olderFailed {
                Button { olderFailed = false } label: {
                    L01Text(CheinCopy(zh: "加载失败，轻点重试", en: "Couldn't load. Tap to retry"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
                .accessibilityIdentifier("posts.olderRetry")
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载更多帖文", en: "Loading more posts").text(lang)))
                    .task(id: cursor) { await loadOlder(from: cursor) }
            }
        }
    }

    private static func prefetch(after index: Int, in cards: [L01Fixtures.FeedCard]) {
        let next = cards.dropFirst(index + 1).prefix(3)
        CheinImagePipeline.shared.prefetch(urls: next.flatMap { $0.photoURLs + [$0.avatarURL].compactMap { $0 } })
    }

    /// threads.js refreshing: `<div class="banner" style="margin:12px 16px">正在更新帖文</div>` above compose until the
    /// state settles.
    private var refreshBanner: some View {
        L01HomeNotice(
            text: CheinCopy(zh: "正在更新帖文", en: "Updating posts"),
            symbol: nil,
            tone: CheinColor.textSecondary
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .transition(.opacity)
    }
}

/// The pages of the live feed. Pure, so it is tested without a view.
enum L01FeedPages {
    /// The first page as the page's own state.
    static func first(_ page: CheinLoad<L01LivePostsPage>) -> CheinLoad<[L01LivePost]> {
        switch page {
        case .loading: return .loading
        case .empty: return .empty
        case .failed(let message): return .failed(message: message)
        case .loaded(let value): return .loaded(value.rows)
        }
    }

    /// What stays under a first page that was read again: the rows after the last one it still shows, and where they
    /// go on. When it shares no row with them (many new posts) the feed begins again, so no post in between is lost.
    static func below(_ fresh: L01LivePostsPage, shown: [L01LivePost], next: L01PostsCursor?) -> (older: [L01LivePost], next: L01PostsCursor?) {
        let ids = Set(fresh.rows.map(\.id))
        guard let last = shown.lastIndex(where: { ids.contains($0.id) }) else { return ([], fresh.next) }
        let older = Array(shown[(last + 1)...])
        if older.isEmpty { return ([], fresh.next) }
        return (older, next)
    }

    /// The same for the rows of both lanes (a club row and a community post with one number are two rows).
    static func below(_ fresh: L01LivePostsPage, shownRows: [L01FeedRow], next: L01PostsCursor?) -> (older: [L01FeedRow], next: L01PostsCursor?) {
        let ids = Set(fresh.feedRows.map(\.id))
        guard let last = shownRows.lastIndex(where: { ids.contains($0.id) }) else { return ([], fresh.next) }
        let older = Array(shownRows[(last + 1)...])
        if older.isEmpty { return ([], fresh.next) }
        return (older, next)
    }

    /// What a next page that came back changes: the rows not on screen yet, where the feed goes on and whether 重试 shows.
    /// Nil: nothing changes, because the read was cancelled (the end row scrolled away; it reads again when it is back)
    /// or a newer first page moved the feed meanwhile. A page without new rows still moves the cursor, so the end row
    /// reads the next one at once; a cursor that does not move ends the feed instead of spinning.
    static func older(_ result: CheinLoad<L01LivePostsPage>, from cursor: L01PostsCursor, current: L01PostsCursor?,
                      shown: [L01FeedRow], cancelled: Bool) -> (added: [L01FeedRow], next: L01PostsCursor?, failed: Bool)? {
        guard !cancelled, cursor == current else { return nil }
        switch result {
        case .loaded(let page):
            var known: Set<String> = Set(shown.map(\.id))
            var added: [L01FeedRow] = []
            for row in page.feedRows where known.insert(row.id).inserted {
                added.append(row)
            }
            let next: L01PostsCursor? = page.next == cursor ? nil : page.next
            return (added, next, false)
        case .empty:
            return ([], nil, false)
        case .failed, .loading:
            return ([], current, true)
        }
    }
}

/// `.th2-compose`: avatar, name and 有什么新鲜事？, the whole row opens compose.
private struct L01FeedComposeRow: View {
    @Environment(\.l01Account) private var source
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    /// Signed-in nickname, else the mini-program default. The sample 探索者 stays in previews only.
    private var composeName: CheinCopy {
        if let account = source.account { return account.displayName }
        if source == .preview { return L01Fixtures.meName }
        return CheinCopy(zh: "城瘾玩家", en: "Chein player")
    }

    var body: some View {
        Button { session.open("post-compose") } label: {
            HStack(alignment: .center, spacing: CheinRadius.s - 2) {
                L01CurrentAvatar(size: L01FeedSize.avatar)
                    .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5))
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L01Text(composeName)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "有什么新鲜事？", en: "What's new?"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.64))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs - 2)
            .padding(.bottom, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01FeedRowPress())
        .overlay(alignment: .bottom) { L01ClubsHairline() }
        .accessibilityLabel(Text(CheinCopy(zh: "发布帖文", en: "Publish a post").text(lang)))
        .accessibilityIdentifier("posts.compose")
    }
}

/// `.th2-compose:active { background: rgba(255,255,255,.03) }`.
private struct L01FeedRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.04 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.th2-acts button:active { background: rgba(255,255,255,.08) }` on a 32 pt pill inside a 44 pt hit box.
private struct L01FeedActPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.08 : 0))
                    .frame(height: L01FeedSize.actPill)
            }
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.th2-av img` / `.th2-card img`: the account's own round photo (memoji, logo or your avatar).
private struct L01FeedAvatar: View {
    let picture: String
    /// QA-404: `.live` for a server post, so its author never gets a sample face.
    var cover: L01Cover = .sample
    var size: CGFloat = L01FeedSize.avatar

    var body: some View {
        L01LivePicture(cover, sample: picture, symbol: "person.fill")
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}

// MARK: - P.thread.post

private struct L01FeedPopFrame {
    var scale: CGFloat = 1
    var turn: Double = 0
}

private struct L01FeedBurstFrame {
    var scale: CGFloat = 0.2
    var opacity: Double = 0
    var rise: CGFloat = 0
}

/// The one Threads post renderer (`P.thread.post`) shared by 帖文, 我的 → 帖文 and detail-style lists.
/// What ⋯ / long-press offers on a live post: the author edits or deletes it, anyone else blocks or reports the author.
/// 复制链接 only while a share base URL is set.
enum L01LivePostAction: Equatable {
    case copyLink, edit, delete, block, report

    /// `canBlock`: the post names its author's member id; without one 屏蔽 could only end in a refusal.
    static func offered(mine: Bool, canCopyLink: Bool, canBlock: Bool = true) -> [L01LivePostAction] {
        let link: [L01LivePostAction] = canCopyLink ? [.copyLink] : []
        if mine { return link + [.edit, .delete] }
        return link + (canBlock ? [.block, .report] : [.report])
    }
}

/// One button of a play card's action row (`T.playCard` `.th2-play-acts`): the page it opens, and whether it is the bold one.
struct L01PlayAct: Equatable {
    let title: CheinCopy
    let page: String
    let params: [String: String]
    let primary: Bool
    /// 改编 of a live template post: the template copied first (`L01PostTemplateRemix`), not a page opened.
    var remixTopic: Int? = nil
}

/// The answer to the feed card's 改编 (`L01PostTemplateRemix.remixTemplate`), as the app's 用这个模板 client gives it.
public enum L01TemplateRemixResult: Sendable, Equatable {
    /// The server made the draft (or this is the draft an earlier tap made): the editor opens on it.
    case copied(topicID: Int)
    /// Signed out: nothing was sent.
    case signIn
    /// The server refused; nothing was made. Its own sentence when it sent one.
    case refused(message: String?)
    /// Sent without a known answer: a draft may exist; the next tap asks with the same request id.
    case unconfirmed
    /// The same copy is still on its way: nothing more was sent.
    case busy
}

/// 帖文 feed 改编 on a template post (MP post-card `remix` → `topic-template-remix.js`): the copy through the app's one
/// 用这个模板 client (`POST api/template/topic-template/use`), offered by the community host.
@MainActor
public protocol L01PostTemplateRemix: AnyObject {
    /// The app can send the copy; false: 改编 is not drawn.
    var remixesTemplates: Bool { get }
    func remixTemplate(topicID: Int) async -> L01TemplateRemixResult
}

/// What the card does with the answer to 改编: the editor on the draft, sign-in, or one line.
enum L01TemplateRemixStep: Equatable {
    case open([String: String])
    case signIn
    case say(CheinCopy)
    case wait

    static let refused = CheinCopy(zh: "没能使用这个模板，请稍后再试", en: "Couldn't use this template. Try again later")
    static let unconfirmed = CheinCopy(zh: "结果未确认，再点一次查询", en: "Not confirmed. Tap again to check")

    /// A refusal keeps the server's sentence on the Chinese page only (`CheinSafety.serverSentence`); English has our line.
    static func of(_ result: L01TemplateRemixResult) -> L01TemplateRemixStep {
        switch result {
        case .copied(let topicID): return .open(["topicId": String(topicID)])
        case .signIn: return .signIn
        case .busy: return .wait
        case .unconfirmed: return .say(unconfirmed)
        case .refused(let message):
            let sentence: String = CheinSafety.serverSentence(message) ?? refused.zh
            return .say(CheinCopy(zh: sentence, en: refused.en))
        }
    }
}

struct L01ThreadCard: View {
    let card: L01Fixtures.FeedCard
    /// The live 帖文 row behind the card (nil for 我的 → 帖文 and sample cards).
    var row: L01FeedRow? = nil
    /// A live card: the author was followed from the feed, and what 「+」 does.
    var followsLive: Bool = false
    var onFollow: (() -> Void)? = nil
    /// A club post: its repost state and what 转发 does (MP `onRepostPost`).
    var repostLive: L01FeedRepost? = nil
    var onRepost: (() -> Void)? = nil
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var likeTicks = 0
    @State private var repostTicks = 0
    @State private var lightTicks = 0
    @State private var tileBursts: [Int: Int] = [:]
    @State private var burstPoints: [Int: CGPoint] = [:]
    @State private var selection: L01FeedSelection?
    /// A live like the server confirmed: the new state and count.
    @State private var liveLike: (liked: Bool, likes: Int)?
    @State private var liking = false
    /// 改编 is on its way (one copy per tap).
    @State private var remixing = false

    private var liked: Bool {
        if card.liveID != nil { return liveLike?.liked ?? card.liveLiked }
        return session.liked.contains(card.id)
    }
    private var likeCount: String {
        if card.liveID != nil {
            let likes = liveLike?.likes ?? card.likes
            return likes < 0 ? "" : l01FeedCount(likes, lang)
        }
        return card.likes < 0 ? "" : l01FeedCount(card.likes + (liked ? 1 : 0), lang)
    }
    /// A live post opens post-detail by its server id; sample posts keep their catalog id.
    private var reposted: Bool { session.reposted.contains(card.id) }
    private var pictures: [String] {
        if !card.photoURLs.isEmpty { return card.photoURLs }
        return session.posts.post(id: card.bBaseID)?.photos ?? card.bPictures
    }

    var body: some View {
        L01Hold(make: { card.liveID != nil ? liveMenu() : session.postHoldMenu() }) {
            VStack(alignment: .leading, spacing: 0) {
                repostLine
                HStack(alignment: .top, spacing: CheinRadius.xs / 4) {
                    avatarColumn
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        postText
                        media
                        attachment
                        actions
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.leading, CheinSpace.side)
            .padding(.trailing, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs / 2)
            .contentShape(Rectangle())
            .onTapGesture { session.consumeTap { openPost() } }
        }
        .accessibilityElement(children: .contain)
        .cheinHaptic(.light, trigger: lightTicks)
        .modifier(L01FeedViewerCover(selection: $selection, pictures: pictures, share: shareTarget, onReport: viewerReport))
    }

    /// MP cy-post-card `repostBy`: who brought the post into the feed, in one line over the avatar.
    @ViewBuilder
    private var repostLine: some View {
        if let line = Self.repostCopy(row) {
            L01Text(line)
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.leading)
                .padding(.bottom, CheinRadius.xs / 2)
        }
    }

    static func repostCopy(_ row: L01FeedRow?) -> CheinCopy? {
        guard let row, row.repostID != nil else { return nil }
        let name = (row.reposter ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return CheinCopy(zh: (name.isEmpty ? "城瘾玩家" : name) + " 转发了", en: (name.isEmpty ? "Chein player" : name) + " reposted")
    }

    /// `.th2-tx`: 2 pt under the header; its 1.45 line height leaves 2 more over the first and under the last line.
    /// A post with only pictures has no empty line.
    @ViewBuilder
    private var postText: some View {
        let text = session.posts.edits[card.bBaseID] ?? card.body.text(lang)
        if !text.isEmpty {
            Text(l01FeedRich(text))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .lineSpacing(CheinRadius.xs / 2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinRadius.xs / 4)
        }
    }

    // MARK: avatar + follow badge

    /// threads.js `prof`: push friend-profile with the author's name (your own posts go to 主页).
    /// A live author opens their public profile by member id.
    /// Decision 3 (12-24): a live author without a member id is no button (avatar and name are plain).
    private var opensProfile: Bool { card.mine || card.liveID == nil || card.authorID != nil }

    private func openProfile() {
        session.consumeTap {
            if card.mine {
                session.open("me")
            } else if card.liveID != nil {
                if let author = card.authorID {
                    session.open("member-profile", params: ["id": String(author)])
                }
            } else {
                session.open("friend-profile", params: ["name": card.name.zh])
            }
        }
    }

    private var avatarColumn: some View {
        let on = card.liveID != nil ? followsLive : session.followed.contains(card.id)
        return ZStack(alignment: .topLeading) {
            if opensProfile {
                Button(action: openProfile) {
                    L01FeedAvatar(picture: card.bFace, cover: card.avatarCover)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topLeading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle(scale: 0.92))
                .accessibilityLabel(Text(card.name.text(lang)))
            } else {
                L01FeedAvatar(picture: card.bFace, cover: card.avatarCover)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topLeading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(card.name.text(lang)))
            }
            if !card.mine, card.follow != nil, card.liveID == nil || onFollow != nil {
                Button {
                    session.consumeTap {
                        if card.liveID == nil {
                            session.toggleFollow(card.id)
                        } else if !on {
                            onFollow?()
                        }
                    }
                } label: {
                    Image(systemName: on ? "checkmark" : "plus")
                        .font(.chein(.caption, weight: .heavy))
                        .imageScale(.small)
                        // A fixed 18 pt circle: its sign stops growing at .xxxLarge (now on every live card with 「+」).
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.primaryText)
                        .frame(width: L01FeedSize.badge, height: L01FeedSize.badge)
                        .background(on ? CheinColor.strong : CheinColor.primaryFill, in: Circle())
                        .background(Circle().fill(CheinColor.ground).frame(width: L01FeedSize.badgeRing, height: L01FeedSize.badgeRing))
                        .rotationEffect(.degrees(on ? 360 : 0))
                        .animation(reduceMotion ? nil : CheinMotion.pop, value: on)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Circle())
                }
                .buttonStyle(L01PressStyle(scale: 0.85))
                .position(
                    x: L01FeedSize.avatar + CheinRadius.xs / 2 - L01FeedSize.badge / 2,
                    y: L01FeedSize.avatar + CheinRadius.xs / 2 - L01FeedSize.badge / 2
                )
                .accessibilityLabel(Text((card.follow ?? card.name).text(lang)))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topLeading)
    }

    // MARK: header

    /// Name, club, time and the button share 208 pt on a 320 pt screen. From xxLarge on "yesterday" alone takes 76 of
    /// them and broke inside the word, so the parts stand under each other there.
    private var stacksHeader: Bool { typeSize >= .xxLarge }

    @ViewBuilder
    private var header: some View {
        if stacksHeader {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) { headerAuthor }
                if card.topic != nil {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) { headerTopic }
                }
                HStack(spacing: CheinRadius.xs) { headerActions }
            }
        } else {
            HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
                headerAuthor
                headerTopic
                headerActions
            }
            .frame(minHeight: CheinSpace.side + CheinRadius.xs / 2)
        }
    }

    @ViewBuilder
    private var headerAuthor: some View {
        L01Text(card.name)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.leading)
            .contentShape(Rectangle())
            .onTapGesture { if opensProfile { openProfile() } else { session.consumeTap { openPost() } } }
            // The adjacent 44pt avatar announces this name and activates the same profile.
            .accessibilityHidden(true)
        if card.verified {
            Image(systemName: "checkmark.seal.fill")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.accent)
                .accessibilityLabel(Text(CheinCopy(zh: "已认证", en: "Verified").text(lang)))
        }
    }

    @ViewBuilder
    private var headerTopic: some View {
        if let topic = card.topic {
            Image(systemName: "chevron.right")
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            L01Text(topic)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
        }
    }

    @ViewBuilder
    private var headerActions: some View {
        L01Text(card.when)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.leading, stacksHeader ? 0 : CheinRadius.xs / 2)
        Spacer(minLength: 0)
        // threads.js `.th2-hd .mk`: outside a club the more-button shows the 帖文 mark (`sv('mark', 17)`), not dots.
        Button {
            session.consumeTap { session.menu = card.liveID != nil ? liveMenu() : session.postMoreMenu() }
        } label: {
            L01AThreadsMark(size: 17)
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.9))
        .cheinMenuSource()
        .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
        .padding(.vertical, stacksHeader ? 0 : -CheinRadius.s)
        .padding(.trailing, stacksHeader ? 0 : -CheinRadius.s + CheinRadius.xs / 4)
    }

    // MARK: media

    @ViewBuilder
    private var media: some View {
        if pictures.count == 1 {
            Color.clear
                .aspectRatio(4 / 3, contentMode: .fit)
                .overlay { tile(0) }
                .frame(maxWidth: .infinity, maxHeight: L01FeedSize.singleMax)
                .padding(.trailing, CheinSpace.side)
                .padding(.top, CheinRadius.xs + 1)
        } else if pictures.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L01FeedSize.tileGap) {
                    ForEach(pictures.indices, id: \.self) { i in
                        tile(i)
                            .frame(width: L01FeedSize.tileWidth, height: L01FeedSize.tileHeight)
                    }
                }
                .scrollTargetLayout()
                .padding(.trailing, CheinSpace.side)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.trailing, -CheinSpace.side)
            .padding(.top, CheinRadius.xs + 1)
        }
    }

    /// One photo: tap opens the viewer, double-tap bursts a heart where you tapped and likes the post.
    private func tile(_ i: Int) -> some View {
        return ZStack(alignment: .topLeading) {
            L01LivePicture(path: pictures[i])
                .clipShape(CheinRadius.continuous(CheinRadius.xs))
            CheinRadius.continuous(CheinRadius.xs)
                .strokeBorder(CheinColor.secondaryFill.opacity(0.5), lineWidth: 1)
            if !reduceMotion {
                L01FeedBurst(trigger: tileBursts[i] ?? 0)
                    .position(burstPoints[i] ?? .zero)
            }
        }
        .contentShape(CheinRadius.continuous(CheinRadius.xs))
        .onTapGesture(count: 2, coordinateSpace: .local) { point in
            let wasLiked = liked
            burstPoints[i] = point
            tileBursts[i, default: 0] += 1
            lightTicks += 1
            if card.liveID != nil {
                if !wasLiked { toggleLiveLike() }
                return
            }
            session.forceLike(card.id)
            if !wasLiked { likeTicks += 1 }
        }
        .onTapGesture { openPhoto(i) }
        .accessibilityElement()
        .accessibilityLabel(Text(CheinCopy(zh: "图片 \(i + 1)", en: "Image \(i + 1)").text(lang)))
        .accessibilityAddTraits([.isImage, .isButton])
        .accessibilityAction { openPhoto(i) }
        .accessibilityAction(named: Text(CheinCopy(zh: "赞", en: "Like").text(lang))) {
            if card.liveID != nil { if !liked { toggleLiveLike() } } else { session.forceLike(card.id) }
        }
    }

    private func openPhoto(_ index: Int) {
        session.consumeTap { selection = L01FeedSelection(id: index) }
    }

    // MARK: link card / play card

    @ViewBuilder
    private var attachment: some View {
        if let play = card.play {
            if let host = play.host {
                linkCard(host: host, title: play.hostTitle ?? play.title)
            } else {
                playCard(play)
            }
        }
    }

    /// `.th2-link`: big cover and a small footer; tapping reports what opened.
    private func linkCard(host: CheinCopy, title: CheinCopy) -> some View {
        let cover = card.bPlayPicture ?? L01Pictures.cover("topic-treasure-hunter")
        return Button {
            session.consumeTap { session.toast(CheinCopy(zh: "打开应用：城瘾通行证", en: "Open app: Chein Pass")) }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                CheinPicture(cover)
                    .frame(maxWidth: .infinity)
                    .frame(height: L01FeedSize.linkCover)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L01Text(host)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                    L01Text(title)
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs + 1)
            }
            .background(CheinColor.surface.opacity(0.6))
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.secondaryFill.opacity(0.6), lineWidth: 1)
            }
            .contentShape(CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L01PressStyle(scale: 0.98))
        .padding(.top, CheinRadius.xs + 1)
        .accessibilityAddTraits(.isLink)
    }

    /// `T.playCard`: theme/template header, then 试玩 · 看看模板 · 改编. A live post's theme (MP `onPostReference`) has
    /// the theme's own cover and opens that theme. Its 试玩 (MP post-card `play`) opens the same theme page: the app
    /// starts a play only there, where that theme's sign-in, ticket and start rules are read. 看看模板 has no live
    /// target for a theme id: not drawn.
    /// A live theme's action row: 试玩 opens the theme page, where the play is started; 改编 (bold) only on a template
    /// post while the app can send the copy.
    static func livePlayActs(topicID: Int, remix: Bool) -> [L01PlayAct] {
        let params: [String: String] = ["id": String(topicID)]
        var acts: [L01PlayAct] = [L01PlayAct(title: CheinCopy(zh: "试玩", en: "Try it"), page: "topic-detail", params: params, primary: false)]
        if remix {
            acts.append(L01PlayAct(title: CheinCopy(zh: "改编", en: "Remix"), page: "publish-topic", params: [:], primary: true, remixTopic: topicID))
        }
        return acts
    }

    private var remixer: (any L01PostTemplateRemix)? {
        guard card.liveID != nil else { return nil }
        return CheinCommunity.data as? any L01PostTemplateRemix
    }

    /// 改编 only on a template post, and only while the app can send the copy.
    private var offersRemix: Bool {
        guard row?.isTopicTemplate == true, let writer = remixer else { return false }
        return writer.remixesTemplates
    }

    /// 改编: one copy per tap while none is on its way; the editor opens on the server's draft only.
    private func remixLive(_ topicID: Int) {
        guard !remixing, !asksSignIn(), let writer = remixer else { return }
        remixing = true
        Task { @MainActor in
            let result: L01TemplateRemixResult = await writer.remixTemplate(topicID: topicID)
            remixing = false
            switch L01TemplateRemixStep.of(result) {
            case .open(let params): session.open("publish-topic", params: params)
            case .signIn: session.open("login")
            case .say(let line): session.toast(line)
            case .wait: break
            }
        }
    }

    private func playCard(_ play: L01Fixtures.FeedPlay) -> some View {
        let isTopic = play.kind.zh == "主题"
        let detail = isTopic ? "topic-detail" : "template-detail"
        let thumb = card.bPlayPicture ?? L01Pictures.cover("topic-anomaly-coordinate")
        let liveTopic: Int? = card.liveID == nil ? nil : row?.topicID
        var acts: [L01PlayAct] = []
        if liveTopic == nil {
            acts = [
                L01PlayAct(title: CheinCopy(zh: "试玩", en: "Try it"), page: detail, params: [:], primary: false),
                L01PlayAct(title: CheinCopy(zh: "看看模板", en: "Browse templates"), page: "template-detail", params: [:], primary: false),
                L01PlayAct(title: CheinCopy(zh: "改编", en: "Remix"), page: "publish-topic", params: [:], primary: true)
            ]
        } else if let topic = liveTopic {
            acts = Self.livePlayActs(topicID: topic, remix: offersRemix)
        }
        return VStack(spacing: 0) {
            Button {
                session.consumeTap {
                    if let liveTopic {
                        session.open("topic-detail", params: ["id": String(liveTopic)])
                    } else {
                        session.open(detail)
                    }
                }
            } label: {
                HStack(alignment: .top, spacing: CheinRadius.s - 2) {
                    Group {
                        if card.liveID != nil {
                            L01LivePicture(.live(url: row?.topicCover), sample: "", symbol: "map")
                        } else {
                            CheinPicture(thumb)
                        }
                    }
                        .frame(width: L01FeedSize.playThumb, height: L01FeedSize.playThumb)
                        .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 8) {
                        L01Text(isTopic ? CheinCopy(zh: "主题", en: "Theme") : CheinCopy(zh: "玩法模板", en: "Game template"))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.accent)
                        L01Text(play.title)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                        if !play.sub.zh.isEmpty {
                            L01Text(play.sub)
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(CheinRadius.s - 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01FeedRowPress())
            .accessibilityAddTraits(liveTopic == nil ? [] : .isLink)
            if !acts.isEmpty {
                L01ClubsHairline()
                HStack(spacing: 0) {
                    ForEach(acts.indices, id: \.self) { i in
                        if i > 0 {
                            Rectangle()
                                .fill(CheinColor.secondaryFill.opacity(0.45))
                                .frame(width: 1)
                                .accessibilityHidden(true)
                        }
                        Button {
                            session.consumeTap {
                                if let template = acts[i].remixTopic {
                                    remixLive(template)
                                } else {
                                    session.open(acts[i].page, params: acts[i].params)
                                }
                            }
                        } label: {
                            Text(acts[i].title.text(lang))
                                .font(.chein(.footnote, weight: acts[i].primary ? .bold : .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, CheinRadius.xs / 2)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L01FeedRowPress())
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .background(CheinColor.textPrimary.opacity(0.05))
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .overlay {
            CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.secondaryFill.opacity(0.6), lineWidth: 1)
        }
        .padding(.top, CheinRadius.s - 2)
        .padding(.bottom, CheinRadius.xs / 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(play.aria.text(lang)))
    }

    // MARK: actions

    /// One line; at larger text sizes more lines when one is too narrow, so no icon covers a count.
    private var actions: some View {
        Group {
            if typeSize >= .xLarge {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CheinRadius.xs / 4) { likeAct; replyAct; repostAct; shareAct }
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: CheinRadius.xs / 4) { likeAct; replyAct }
                        HStack(spacing: CheinRadius.xs / 4) { repostAct; shareAct }
                    }
                    VStack(alignment: .leading, spacing: 0) { likeAct; replyAct; repostAct; shareAct }
                }
            } else {
                HStack(spacing: CheinRadius.xs / 4) { likeAct; replyAct; repostAct; shareAct }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, -CheinRadius.xs)
        .padding(.top, CheinRadius.xs / 8)
    }

    private var likeAct: some View {
        actButton(
            symbol: liked ? "heart.fill" : "heart",
            count: likeCount,
            label: CheinCopy(zh: "赞", en: "Like"),
            tint: liked ? CheinColor.textPrimary : CheinColor.textSecondary,
            pop: likeTicks,
            spin: false
        ) {
            if card.liveID != nil {
                toggleLiveLike()
                return
            }
            let was = liked
            session.toggleLike(card.id)
            lightTicks += 1
            if !was { likeTicks += 1 }
        }
    }

    private var replyAct: some View {
        actButton(
            symbol: "bubble.right",
            count: l01FeedCount(card.comments, lang),
            label: CheinCopy(zh: "回复", en: "Reply"),
            tint: CheinColor.textSecondary,
            pop: 0,
            spin: false
        ) {
            openPost()
        }
    }

    /// F10: there is no repost endpoint for live posts, so a live post offers no 转发 (it would always end in 暂时不能转发).
    @ViewBuilder private var repostAct: some View {
        if clubID != nil, let state = repostLive, let onRepost {
            clubRepostAct(state, onRepost)
        } else if card.liveID == nil || (CheinData.samplesAllowed && clubID == nil) {
            sampleRepostAct
        }
    }

    /// A club post reposts or undoes at once (MP club-post-repost.js); the icon turns with the server's answer only.
    private func clubRepostAct(_ state: L01FeedRepost, _ onRepost: @escaping () -> Void) -> some View {
        actButton(
            symbol: "arrow.2.squarepath",
            count: l01FeedCount(state.count, lang),
            label: state.reposted ? CheinCopy(zh: "撤销转发", en: "Undo repost") : CheinCopy(zh: "转发", en: "Repost"),
            tint: state.reposted ? CheinColor.success : CheinColor.textSecondary,
            pop: repostTicks,
            spin: true,
            action: onRepost
        )
        .accessibilityAddTraits(state.reposted ? .isSelected : [])
        .onChange(of: state.reposted) { _, now in
            if now { repostTicks += 1 }
        }
    }

    private var sampleRepostAct: some View {
        actButton(
            symbol: "arrow.2.squarepath",
            count: card.reposts < 0 ? "" : l01FeedCount(card.reposts + (reposted ? 1 : 0), lang),
            label: CheinCopy(zh: "转发", en: "Repost"),
            tint: reposted ? CheinColor.success : CheinColor.textSecondary,
            pop: repostTicks,
            spin: true
        ) {
            if reposted {
                session.toggleRepost(card.id)
            } else {
                session.reposted.insert(card.id)
                repostTicks += 1
                session.menu = session.threadRepostMenu()
            }
        }
        .cheinMenuSource()
    }

    @ViewBuilder private var shareAct: some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            if CheinData.samplesAllowed {
                sheetShareAct
            } else {
                liveShareAct
            }
        } else {
            sheetShareAct
        }
        #else
        sheetShareAct
        #endif
    }

    /// 分享 through the frame's share sheet; like every other action of the card it goes through `consumeTap`.
    private var sheetShareAct: some View {
        actButton(symbol: "paperplane", count: l01FeedCount(card.shares, lang), label: CheinCopy(zh: "分享", en: "Share"),
                  tint: CheinColor.textSecondary, pop: 0, spin: false) {
            session.presentShare(shareTarget)
        }
    }

    #if os(iOS)
    /// Live (iOS 18, where the card's hold is `L01CardPress`): the frame's share sheet would hold only 分享到… and
    /// 复制链接 (Shell `shareSheet`), so 分享 opens the system share sheet at once with the same name, text and link.
    /// A `ShareLink` cannot ask `suppressTap`, so 分享 is outside the card's hold (`l01OutsideHold`): a press there
    /// never opens the card's menu. iOS 17's hold is a SwiftUI long press that cannot leave a control out, so it keeps
    /// the sheet.
    @available(iOS 18.0, *)
    private var liveShareAct: some View {
        let count = l01FeedCount(card.shares, lang)
        let target = shareTarget
        let name = target?.name ?? CheinCopy(zh: "城瘾", en: "Chein").text(lang)
        return CheinShareNow(title: name, text: target?.text ?? name, link: target.map { $0.link } ?? CheinShareLink.link()) {
            actLabel(symbol: "paperplane", count: count, tint: CheinColor.textSecondary, pop: 0, spin: false)
        }
        .buttonStyle(L01FeedActPress())
        .accessibilityLabel(Text(CheinCopy(zh: "分享", en: "Share").text(lang)))
        .accessibilityValue(Text(count))
        .l01OutsideHold()
    }
    #endif

    /// A live post shares its own link (as 复制链接 builds it), its text and author; sample posts share the app.
    private var shareTarget: L01ShareTarget? {
        guard let id = card.liveID else { return nil }
        let body = (session.posts.edits[card.bBaseID] ?? card.body.text(lang)).trimmingCharacters(in: .whitespacesAndNewlines)
        let author = card.name.text(lang)
        let name = body.isEmpty ? author : String(body.prefix(30))
        return L01ShareTarget(name: name, text: String(body.prefix(80)), link: CheinShareLink.link(linkPath(id)))
    }

    // MARK: live post writes (MP 广场: like, delete, report, block)

    /// A guest reads; what needs an account opens sign-in, as on the signed-out post page.
    private func asksSignIn() -> Bool {
        guard card.liveID != nil, L01Live.isGuest else { return false }
        session.open("login")
        return true
    }

    /// A club post of the 帖文 feed (MP `source: 'club'`): its club; nil for a community post.
    private var clubID: Int? { row?.clubID }

    /// MP talent/list `onPostTap`: a community post opens post-detail, a club post its club (`pages/club/detail?id=`).
    private func openPost() {
        if let clubID {
            session.open("club-detail", params: ["id": String(clubID)])
        } else {
            session.open("post-detail", params: card.detailParams)
        }
    }

    /// The link a live post shares and copies: the community post, or the club post on its club page.
    private func linkPath(_ id: Int) -> String {
        if let clubID { return "pages/club/detail/index?id=\(clubID)&postId=\(id)" }
        return "pages/square/detail/index?id=\(id)"
    }

    /// The heart and count change only after the server confirms the like. A club post likes through
    /// `api/club/post/like` (MP utils/post-feed-actions.js), a community post through the community data.
    private func toggleLiveLike() {
        guard let id = card.liveID, !liking, !asksSignIn() else { return }
        let clubFeed: (any L01PostFeedData)? = clubID == nil ? nil : L01Live.provider as? L01PostFeedData
        let community: (any CheinCommunityData)? = CheinCommunity.data
        guard clubFeed != nil || (clubID == nil && community != nil) else {
            session.toast(CheinCopy(zh: "暂时无法点赞", en: "Liking isn't available right now"))
            return
        }
        let was = liked
        let before = liveLike?.likes ?? card.likes
        liking = true
        lightTicks += 1
        Task { @MainActor in
            let result: CheinSafetyResult
            if let clubFeed {
                result = await clubFeed.l01ClubLike(postID: id, liked: !was)
            } else if let community {
                result = await community.setLike(postID: id, liked: !was)
            } else {
                result = .failed(message: nil)
            }
            liking = false
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                session.toast(CheinCopy(zh: text.zh, en: text.en))
                return
            }
            liveLike = (!was, before < 0 ? before : max(0, before + (was ? -1 : 1)))
            if !was { likeTicks += 1 }
        }
    }

    /// ⋯ and long-press on a live post.
    private func liveMenu() -> L01Menu {
        guard let id = card.liveID else { return L01Menu(items: []) }
        let link = CheinShareLink.link(linkPath(id))
        let club: Bool = clubID != nil
        // A club post is edited, deleted and reported on its club page; here it offers its link and 屏蔽.
        let offered: [L01LivePostAction] = L01LivePostAction.offered(mine: card.mine, canCopyLink: link != nil, canBlock: card.authorID != nil)
            .filter { !club || $0 == .copyLink || $0 == .block }
        let items: [L01MenuItem] = offered.map { action in
            switch action {
            case .copyLink:
                return L01MenuItem(symbol: "link", title: CheinCopy(zh: "复制链接", en: "Copy link")) { [session] in
                    #if canImport(UIKit)
                    UIPasteboard.general.string = link
                    #endif
                    if !club { CheinUsage.data?.postLinkCopied(id: id) }
                    session.toast(CheinCopy(zh: "已复制链接", en: "Link copied"))
                }
            case .edit:
                return L01MenuItem(symbol: "pencil", title: CheinCopy(zh: "编辑", en: "Edit")) { [session] in
                    session.open("post-compose", params: ["edit": String(id)])
                }
            case .delete:
                return L01MenuItem(symbol: "trash", title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { askDelete(id) }
            case .block:
                return L01MenuItem(symbol: "hand.raised", title: CheinCopy(zh: "屏蔽", en: "Block")) { askBlock() }
            case .report:
                return L01MenuItem(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报", en: "Report"), destructive: true) {
                    startReport(id)
                }
            }
        }
        return L01Menu(items: items)
    }

    /// 举报 for this post (by its id): the reason menu, from ⋯ or from the photo viewer.
    private func startReport(_ id: Int) {
        guard !asksSignIn() else { return }
        let reasons = reportMenu(id)
        // The system menu (or the viewer) has to finish closing before the next one can present.
        Task { @MainActor [session] in
            try? await Task.sleep(for: .milliseconds(400))
            session.menu = reasons
        }
    }

    /// The viewer's 举报: a live post reports itself by id; a sample card keeps the sample report page. A club post has
    /// none here (its report belongs to the club page).
    private var viewerReport: (() -> Void)? {
        if clubID != nil { return nil }
        if let id = card.liveID { return { startReport(id) } }
        return { [session] in session.open("report") }
    }

    private func askDelete(_ id: Int) {
        session.askConfirm(L01Ask(
            title: CheinCopy(zh: "删除这条帖文？", en: "Delete this post?"),
            message: CheinCopy(zh: "删除后无法恢复，评论和点赞也会一起清除。", en: "This can't be undone. Comments and likes will be cleared too."),
            confirm: CheinCopy(zh: "删除", en: "Delete"),
            destructive: true
        ) { [session, card] in
            // QA-166: never drop a delete silently; no provider is an honest failure.
            guard let community = CheinCommunity.data else {
                let text = CheinSafety.failureText(.failed(message: nil))
                session.toast(CheinCopy(zh: text.zh, en: text.en))
                return
            }
            Task { @MainActor in
                let result = await community.delete(postID: id)
                guard result == .done else {
                    let text = CheinSafety.failureText(result)
                    session.toast(CheinCopy(zh: text.zh, en: text.en))
                    return
                }
                session.posts.remove(id: card.id)
                session.toast(CheinCopy(zh: "帖文已删除", en: "Post deleted"))
            }
        })
    }

    private func askBlock() {
        guard !asksSignIn() else { return }
        guard let member = card.authorID, let safety = CheinSafety.data else {
            session.toast(CheinCopy(zh: "这里暂时还不能屏蔽", en: "Blocking isn't available here yet"))
            return
        }
        let name = card.name
        session.askConfirm(L01Ask(
            title: CheinCopy(zh: "屏蔽 \(name.zh)？", en: "Block \(name.en)?"),
            message: CheinCopy(zh: "屏蔽后不再显示 TA 的帖文和评论，TA 也不能给你发消息。", en: "You won't see their posts or comments, and they can't message you."),
            confirm: CheinCopy(zh: "屏蔽", en: "Block"),
            destructive: true
        ) { [session] in
            Task { @MainActor in
                let result = await safety.block(memberID: member, name: name.zh)
                let text = result == .done ? (zh: "已屏蔽，不再显示 TA 的内容", en: "Blocked. Their posts are hidden.") : CheinSafety.failureText(result)
                session.toast(CheinCopy(zh: text.zh, en: text.en))
            }
        })
    }

    private func reportMenu(_ id: Int) -> L01Menu {
        let reasons: [CheinCopy] = [
            CheinCopy(zh: "垃圾广告", en: "Spam"), CheinCopy(zh: "色情低俗", en: "Sexual content"),
            CheinCopy(zh: "辱骂攻击", en: "Harassment"), CheinCopy(zh: "违法违规", en: "Illegal content"),
            CheinCopy(zh: "虚假信息", en: "False information"), CheinCopy(zh: "侵犯隐私", en: "Privacy"),
            CheinCopy(zh: "其他", en: "Other")
        ]
        return L01Menu(title: CheinCopy(zh: "选择举报原因", en: "Choose a report reason"), items: reasons.map { reason in
            L01MenuItem(title: reason) { [session] in
                // QA-166: never drop a report silently; no provider is an honest failure.
                guard let safety = CheinSafety.data else {
                    let text = CheinSafety.failureText(.failed(message: nil))
                    session.toast(CheinCopy(zh: text.zh, en: text.en))
                    return
                }
                Task { @MainActor in
                    let result = await safety.report(.post(id: id), reason: reason.zh, note: "")
                    let text = result == .done ? (zh: "已提交举报，我们会尽快处理", en: "Report sent. We'll review it soon.") : CheinSafety.failureText(result)
                    session.toast(CheinCopy(zh: text.zh, en: text.en))
                }
            }
        })
    }

    private func actButton(symbol: String, count: String, label: CheinCopy, tint: Color, pop: Int, spin: Bool, action: @escaping () -> Void) -> some View {
        Button {
            session.consumeTap(action)
        } label: {
            actLabel(symbol: symbol, count: count, tint: tint, pop: pop, spin: spin)
        }
        .buttonStyle(L01FeedActPress())
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityValue(Text(count))
    }

    private func actLabel(symbol: String, count: String, tint: Color, pop: Int, spin: Bool) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            if reduceMotion {
                Image(systemName: symbol)
                    .font(.chein(.body))
            } else if spin {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .modifier(L01FeedSpinPop(trigger: pop))
            } else {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .modifier(L01FeedHeartPop(trigger: pop))
            }
            if !count.isEmpty {
                Text(count)
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .fixedSize()
            }
        }
        .foregroundStyle(tint)
        .padding(.horizontal, CheinRadius.xs)
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .animation(reduceMotion ? nil : CheinMotion.pop, value: count)
    }
}

/// th2-heart: 1 → .72 → 1.28 → 1 over 0.5 s when a post is liked.
private struct L01FeedHeartPop: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: L01FeedPopFrame(), trigger: trigger) { view, frame in
            view.scaleEffect(frame.scale)
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                CubicKeyframe(0.72, duration: L01FeedTime.heartDip)
                CubicKeyframe(1.28, duration: L01FeedTime.heartPop)
                CubicKeyframe(1, duration: L01FeedTime.heartSettle)
            }
        }
    }
}

/// th2-spin: rotate from -180° and scale from .7 with a small overshoot when a post is reposted.
private struct L01FeedSpinPop: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: L01FeedPopFrame(), trigger: trigger) { view, frame in
            view
                .scaleEffect(frame.scale)
                .rotationEffect(.degrees(frame.turn))
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                MoveKeyframe(0.7)
                CubicKeyframe(1.06, duration: L01FeedTime.spin * 0.7)
                CubicKeyframe(1, duration: L01FeedTime.spin * 0.3)
            }
            KeyframeTrack(\.turn) {
                MoveKeyframe(-180)
                CubicKeyframe(12, duration: L01FeedTime.spin * 0.7)
                CubicKeyframe(0, duration: L01FeedTime.spin * 0.3)
            }
        }
    }
}

/// `.th2-burst`: white heart that pops in, wobbles, then floats up and fades (0.75 s).
private struct L01FeedBurst: View {
    let trigger: Int

    var body: some View {
        Image(systemName: "heart.fill")
            .resizable()
            .scaledToFit()
            .frame(width: L01FeedSize.burst, height: L01FeedSize.burst)
            .foregroundStyle(CheinColor.textPrimary)
            .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinRadius.xs - 1, y: CheinRadius.xs / 2)
            .keyframeAnimator(initialValue: L01FeedBurstFrame(), trigger: trigger) { content, frame in
                content
                    .scaleEffect(frame.scale)
                    .opacity(frame.opacity)
                    .offset(y: frame.rise)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    MoveKeyframe(0.2)
                    CubicKeyframe(1.15, duration: L01FeedTime.burstIn)
                    CubicKeyframe(0.94, duration: L01FeedTime.burstHold)
                    CubicKeyframe(1.35, duration: L01FeedTime.burstOut)
                }
                KeyframeTrack(\.opacity) {
                    MoveKeyframe(0)
                    LinearKeyframe(1, duration: L01FeedTime.burstIn)
                    LinearKeyframe(1, duration: L01FeedTime.burstHold)
                    LinearKeyframe(0, duration: L01FeedTime.burstOut)
                }
                KeyframeTrack(\.rise) {
                    MoveKeyframe(0)
                    LinearKeyframe(0, duration: L01FeedTime.burstIn + L01FeedTime.burstHold)
                    CubicKeyframe(-CheinRadius.l + CheinRadius.xs / 4 * 3, duration: L01FeedTime.burstOut)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - 为你推荐

/// `T.recsHtml`: horizontal snap row of people cards. ✕ shrinks a card away; 关注 flips to 已关注.
private struct L01FeedRecs: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var gone: Set<String> = []
    @State private var dismissTicks = 0

    private var visible: [L01Fixtures.FeedRec] { L01Fixtures.feedRecs.filter { !gone.contains($0.id) } }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s - 2) {
            L01Text(CheinCopy(zh: "为你推荐", en: "For you"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    ForEach(visible) { rec in
                        card(rec)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, CheinSpace.side)
            }
            .scrollTargetBehavior(.viewAligned)
        }
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinRadius.s + 2)
        .overlay(alignment: .bottom) { L01ClubsHairline() }
        .animation(CheinMotion.pop, value: gone)
        .cheinHaptic(.light, trigger: dismissTicks)
    }

    private func card(_ rec: L01Fixtures.FeedRec) -> some View {
        let key = "rec-" + rec.id
        let on = session.followed.contains(key)
        return VStack(spacing: 0) {
            L01FeedAvatar(picture: rec.picture, size: L01FeedSize.recAvatar)
                .padding(.bottom, CheinRadius.xs)
            L01Text(rec.name)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
            L01Text(rec.bio)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.sectionTop, alignment: .top)
                .padding(.top, CheinRadius.xs / 4)
                .padding(.bottom, CheinRadius.s - 2)
            Button {
                session.toggleFollow(key)
            } label: {
                Text((on ? CheinCopy(zh: "已关注", en: "Following") : CheinCopy(zh: "关注", en: "Follow")).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(on ? CheinColor.textSecondary : CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(on ? Color.clear : CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    .overlay {
                        CheinRadius.continuous(CheinRadius.xs)
                            .strokeBorder(CheinColor.textTertiary, lineWidth: on ? 1 : 0)
                    }
                    .contentShape(CheinRadius.continuous(CheinRadius.xs))
            }
            .buttonStyle(L01PressStyle())
            .animation(CheinMotion.glass, value: on)
        }
        .padding(.top, CheinSpace.side)
        .padding(.horizontal, CheinRadius.s - 2)
        .padding(.bottom, CheinRadius.s - 2)
        .frame(width: L01FeedSize.recWidth)
        .background(CheinColor.surface.opacity(0.55), in: CheinRadius.continuous(CheinRadius.s))
        .overlay {
            CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.secondaryFill.opacity(0.6), lineWidth: 1)
        }
        .contentShape(CheinRadius.continuous(CheinRadius.s))
        .onTapGesture { session.open("friend-profile", params: ["name": rec.name.zh]) }
        .overlay(alignment: .topTrailing) {
            Button {
                gone.insert(rec.id)
                dismissTicks += 1
                session.toast(CheinCopy(zh: "将减少此类内容", en: "You'll see less of this"))
            } label: {
                Image(systemName: "xmark")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L01PressStyle(scale: 0.85))
            .accessibilityLabel(Text(CheinCopy(zh: "不感兴趣", en: "Not interested").text(lang)))
        }
        .accessibilityElement(children: .contain)
    }
}

// MARK: - photo viewer

private struct L01FeedSelection: Identifiable {
    let id: Int
}

private struct L01FeedViewerCover: ViewModifier {
    @Binding var selection: L01FeedSelection?
    @State private var reportAfterClose = false
    let pictures: [String]
    /// The post's own share target (转发); nil: no 转发 in the viewer.
    let share: L01ShareTarget?
    /// 举报 this post after the viewer closed; nil: no 举报.
    let onReport: (() -> Void)?

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(item: $selection, onDismiss: dismissed) { item in
            viewer(item).presentationBackground(.clear)
        }
        #else
        content.sheet(item: $selection, onDismiss: dismissed) { item in
            viewer(item)
        }
        #endif
    }

    private func dismissed() {
        guard reportAfterClose else { return }
        reportAfterClose = false
        onReport?()
    }

    private func viewer(_ item: L01FeedSelection) -> some View {
        L01FeedViewer(pictures: pictures, start: item.id, share: share, close: { selection = nil },
                      report: onReport == nil ? nil : {
                          reportAfterClose = true
                          selection = nil
                      })
    }
}

/// Media viewer (channel `CH.viewer`): paged photos, 1 / n counter, glass ✕, drag down to dismiss.
/// Decision 3 (12-24): the photo is loaded first; 保存图片 (the kit's real save, its text only after Photos answered) and
/// 转发 (`CheinShareSheet` with the post's link) appear only when they can work; 识别图中二维码 only when a code was found
/// in the loaded photo; 举报 reports the post. Nothing in the menu has an empty action.
private struct L01FeedViewer: View {
    let pictures: [String]
    let share: L01ShareTarget?
    let close: () -> Void
    let report: (() -> Void)?
    @Environment(\.cheinLang) private var lang
    @State private var toasts: [CheinToast] = []
    @State private var page: Int
    /// Decoded photos by page, and the QR text found in each (only pages where a code was found).
    @State private var loaded: [Int: CGImage] = [:]
    @State private var codes: [Int: String] = [:]
    @State private var saving = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @GestureState private var drag: CGFloat = 0

    init(pictures: [String], start: Int, share: L01ShareTarget?, close: @escaping () -> Void, report: (() -> Void)?) {
        self.pictures = pictures
        self.share = share
        self.close = close
        self.report = report
        _page = State(initialValue: pictures.indices.contains(start) ? start : 0)
    }

    var body: some View {
        let count = max(pictures.count, 1)
        let fade = 1 - min(0.7, Double(drag) / 400)
        let picture = loaded[page]
        let code = codes[page]
        VStack(spacing: 0) {
            HStack {
                CheinGlassClose(action: close)
                Spacer()
                Text("\(page + 1) / \(count)")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(reduce ? nil : CheinMotion.pop, value: page)
                Spacer()
                if picture != nil || share != nil || code != nil || report != nil {
                    Menu {
                        if let picture {
                            Button(saveTitle, systemImage: "square.and.arrow.down") { save(picture) }
                                .disabled(saving)
                        }
                        if let share {
                            // The post's share sheet would hold only 分享到… and 复制链接: the system sheet at once.
                            CheinShareNow(title: share.name, text: share.text, link: share.link) {
                                Label(repostTitle, systemImage: "square.and.arrow.up")
                            }
                        }
                        if let code {
                            Button(scanTitle, systemImage: "qrcode.viewfinder") {
                                toasts.append(CheinToast(title: scanTitle, message: code))
                            }
                        }
                        if let report {
                            Button(CheinCopy(zh: "举报", en: "Report").text(lang), systemImage: "exclamationmark.triangle", role: .destructive, action: report)
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(.ultraThinMaterial, in: Circle())
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .opacity(fade)
            TabView(selection: $page) {
                ForEach(pictures.indices, id: \.self) { i in
                    // `.stage img`: from edge to edge.
                    L01LivePicture(path: pictures[i], mode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: close)
                        .accessibilityLabel(Text("\(i + 1) / \(count)"))
                        .tag(i)
                }
            }
            #if os(iOS)
            .tabViewStyle(.page(indexDisplayMode: .never))
            #endif
            .offset(y: drag)
            .scaleEffect(reduce ? 1 : 1 - min(0.15, drag / 1600))
            .animation(drag == 0 && !reduce ? CheinMotion.swipeBackCancel : nil, value: drag)
            footLayout {
                if let picture {
                    pill(saveTitle, icon: "square.and.arrow.down") { save(picture) }
                        .disabled(saving)
                }
                if let share {
                    CheinShareNow(title: share.name, text: share.text, link: share.link) {
                        pillLabel(repostTitle, icon: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(repostTitle))
                }
            }
            .frame(minHeight: CheinHit.minimum)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.titleToContent)
            .opacity(fade)
        }
        .background(CheinColor.settingsGround.opacity(fade).ignoresSafeArea())
        .accessibilityAction(.escape, close)
        .task(id: page) { await load(page) }
        .overlay(alignment: .top) { CheinToastStack(toasts: $toasts) }
        .simultaneousGesture(
            DragGesture(minimumDistance: CheinSpace.side)
                .updating($drag) { value, offset, _ in
                    offset = value.translation.height > abs(value.translation.width) ? value.translation.height : 0
                }
                .onEnded { value in
                    guard value.translation.height > abs(value.translation.width) else { return }
                    if value.translation.height > CheinSpace.rowHeight * 2 || value.predictedEndTranslation.height > CheinSpace.rowHeight * 4 {
                        close()
                    }
                }
        )
    }

    /// 保存图片 and 转发 side by side; under each other at the accessibility sizes, where the row is wider than the screen.
    private var footLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: CheinRadius.s))
    }

    private var saveTitle: String { CheinCopy(zh: "保存图片", en: "Save image").text(lang) }
    private var repostTitle: String { CheinCopy(zh: "转发", en: "Repost").text(lang) }
    private var scanTitle: String { CheinCopy(zh: "识别图中二维码", en: "Scan QR code in image").text(lang) }

    private func pill(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            pillLabel(title, icon: icon)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }

    /// `.foot .btn.secondary.small`: 13 pt in a 36 pt capsule, on a 44 pt target.
    private func pillLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: 36)
            .background(CheinColor.secondaryFill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
    }

    /// Loads the page's photo (bundled sample or https address) through the kit's pipeline, then looks for a QR code.
    private func load(_ index: Int) async {
        guard pictures.indices.contains(index), loaded[index] == nil else { return }
        let path = pictures[index]
        let source: CheinImagePipeline.Source
        if path.contains("://") {
            guard let url = L01LivePicture.remoteURL(path) else { return }
            source = .remote(url)
        } else {
            source = .bundle(path)
        }
        guard let image = await CheinImagePipeline.shared.image(source, points: CGSize(width: 440, height: 960), scale: 3),
              !Task.isCancelled else { return }
        loaded[index] = image
        if let text = await Self.readCode(image), !Task.isCancelled { codes[index] = text }
    }

    /// The text after Photos answered: 已保存到相册 only when the picture was added.
    private func save(_ picture: CGImage) {
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            let saved = await CheinPhotoSave.save(image: picture)
            saving = false
            toasts.append(CheinToast(title: (saved ? CheinPhotoSave.saved : CheinPhotoSave.denied).text(lang), kind: saved ? .success : .error))
        }
    }

    nonisolated private static func readCode(_ image: CGImage) async -> String? {
        #if canImport(UIKit)
        guard let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: nil) else { return nil }
        return detector.features(in: CIImage(cgImage: image))
            .compactMap { ($0 as? CIQRCodeFeature)?.messageString }
            .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        #else
        return nil
        #endif
    }
}

// MARK: - 帖文 rows and pages (MP pages/talent/list: club posts and community posts, 20 at a time)

/// One row of the 帖文 feed. A club post and a community post may carry the same number, so `id` keeps them apart.
public struct L01FeedRow: Sendable, Equatable, Identifiable {
    public let post: L01LivePost
    /// The club of a club post (MP `source: 'club'`); nil for a community post.
    public let clubID: Int?
    /// A repost entry of a club post (MP `itemType: 'repost'`): its own row id; `post` is the original.
    public let repostID: Int?
    /// Who reposted it (MP `repostBy.nick`); nil for a post of its own, empty when the server named nobody.
    public let reposter: String?
    /// The theme the post refers to (MP `sportTopicId`), its name and cover; nil when the server sent none.
    public let topicID: Int?
    public let topicTitle: String?
    public let topicCover: String?
    /// MP `isFollowTheUser`: false shows the 「+」 badge; nil when the server did not say.
    public let followsAuthor: Bool?
    /// The viewer reposted this club post (MP `viewerReposted`).
    public let reposted: Bool
    /// The theme is a play template (server `isTopicTemplate`, sent on club and old-square posts); only then the card
    /// offers 改编.
    public let isTopicTemplate: Bool
    /// The time the lanes are merged by (publish time, or the repost time of a repost entry), as the server sent it.
    public let sortTime: String

    public init(post: L01LivePost, clubID: Int? = nil, repostID: Int? = nil, topicID: Int? = nil, topicTitle: String? = nil,
                topicCover: String? = nil, followsAuthor: Bool? = nil, reposted: Bool = false, sortTime: String? = nil,
                reposter: String? = nil, isTopicTemplate: Bool = false) {
        self.reposter = reposter
        self.post = post
        self.clubID = clubID.flatMap { $0 > 0 ? $0 : nil }
        self.repostID = repostID.flatMap { $0 > 0 ? $0 : nil }
        self.topicID = topicID.flatMap { $0 > 0 ? $0 : nil }
        self.topicTitle = topicTitle
        self.topicCover = topicCover
        self.followsAuthor = followsAuthor
        self.reposted = reposted
        self.sortTime = sortTime ?? post.createTime
        self.isTopicTemplate = isTopicTemplate && self.topicID != nil
    }

    public var id: String {
        guard clubID != nil else { return post.id }
        if let repostID { return "club-r\(repostID)" }
        return "club-" + post.id
    }
}

/// One row a lane's server page sent, in the server's order: the row the feed shows (nil: the server sent it, the feed
/// leaves it out), the id the lane's next page starts before, and the time the lanes are merged by.
public struct L01FeedLaneEntry: Sendable, Equatable {
    public let row: L01FeedRow?
    public let paging: Int
    public let time: String

    public init(row: L01FeedRow?, paging: Int, time: String) {
        self.row = row
        self.paging = paging
        self.time = time
    }
}

/// One server page of one lane. `hasMore` as the server said it; an empty page ends the lane (MP: `hasMore && rows.length`).
public struct L01FeedLanePage: Sendable, Equatable {
    public let entries: [L01FeedLaneEntry]
    public let hasMore: Bool

    public init(entries: [L01FeedLaneEntry], hasMore: Bool) {
        self.entries = entries
        self.hasMore = hasMore
    }

    var continues: Bool { hasMore && !entries.isEmpty }
}

/// The two lanes of 帖文, as MP `utils/discover-feed.js` `createFeedMerger` merges them, on the one cursor of
/// `l01PostsPage`. Both lanes page by id, newest first (`p.id < cursor`, `cp.id < beforeId` on the server), so the cursor
/// can stop a lane at any row: rows leave newest first, and when a lane that has more runs out on this page the page
/// ends there, so an older row never stands above a newer one. The rows of the other lane after that point come again on
/// the next page, from its own place in the cursor.
public enum L01FeedLanes {
    /// `community` / `club` nil: the lane is not read (it ended before, or the club lane is closed for this viewer).
    public static func merge(community: L01FeedLanePage?, club: L01FeedLanePage?, after cursor: L01PostsCursor?) -> L01LivePostsPage {
        let lanes: [L01FeedLanePage?] = [community, club]
        var taken: [Int] = [0, 0]
        var last: [Int?] = [nil, nil]
        var rows: [L01FeedRow] = []
        var seen: Set<String> = []
        while true {
            var pick: Int?
            var blocked = false
            for index in 0..<2 {
                guard let lane = lanes[index] else { continue }
                if taken[index] >= lane.entries.count {
                    if lane.continues { blocked = true }
                    continue
                }
                if let current = pick, let other = lanes[current] {
                    if Self.newer(lane.entries[taken[index]].time, than: other.entries[taken[current]].time) { pick = index }
                } else {
                    pick = index
                }
            }
            guard !blocked, let chosen = pick, let lane = lanes[chosen] else { break }
            let entry = lane.entries[taken[chosen]]
            taken[chosen] += 1
            last[chosen] = entry.paging
            if let row = entry.row, seen.insert(row.id).inserted { rows.append(row) }
        }
        let ended: [Bool] = (0..<2).map { (index: Int) -> Bool in
            guard let lane = lanes[index] else { return true }
            return taken[index] >= lane.entries.count && !lane.continues
        }
        if ended[0] && ended[1] { return L01LivePostsPage(feedRows: rows, next: nil) }
        let communityID: Int = last[0] ?? cursor?.id ?? 0
        let next = L01PostsCursor(
            id: communityID,
            score: nil,
            club: last[1] ?? cursor?.club,
            communityEnded: ended[0],
            clubEnded: ended[1]
        )
        // A cursor that does not move would read the same page for ever: the feed ends there.
        return L01LivePostsPage(feedRows: rows, next: next == cursor ? nil : next)
    }

    /// Newest first by the real time (`CheinPostTime.date`: with a zone or as a number too); an unreadable time is the
    /// oldest. Equal times keep the community row first.
    static func newer(_ time: String, than other: String) -> Bool {
        let left: Date = CheinPostTime.date(time) ?? .distantPast
        let right: Date = CheinPostTime.date(other) ?? .distantPast
        return left > right
    }
}

/// The writes of a 帖文 card that the community data does not cover: a club post's like and repost, and 「+」 on the
/// author. Paging stays with `L01FrameData.l01PostsPage`.
@MainActor
public protocol L01PostFeedData: AnyObject {
    /// MP utils/post-feed-actions.js `toggleLike` for a club post: `POST api/club/post/like` `{liked, postId}`. Done only
    /// when the server answers the asked state; no answer is `.unconfirmed`, never failed.
    func l01ClubLike(postID: Int, liked: Bool) async -> CheinSafetyResult
    /// MP `onFollowPost`: follow the author of a card (`api/user/follow/action`, follow 1). Done also when the author was
    /// already followed.
    func l01FollowAuthor(memberID: Int) async -> CheinSafetyResult
    /// MP utils/club-post-repost.js `toggleRepost`: `api/club/post/repost` or `repost/undo` `{postId}` from the state
    /// shown. `.busy` while a request for the same post runs (nothing is sent).
    func l01ClubRepost(postID: Int, reposted: Bool, count: Int) async -> L01RepostAnswer
}

/// What a card shows of a club post's reposts: whether the viewer reposted it, and the counter.
public struct L01FeedRepost: Sendable, Equatable {
    public let reposted: Bool
    public let count: Int

    public init(reposted: Bool, count: Int) {
        self.reposted = reposted
        self.count = max(0, count)
    }
}

public enum L01RepostAnswer: Sendable, Equatable {
    /// The server's state after the change.
    case done(L01FeedRepost)
    /// A request for this post is still running: nothing was sent.
    case busy
    /// Refused (with the server's sentence), not confirmed, or signed out.
    case failed(CheinSafetyResult)
}

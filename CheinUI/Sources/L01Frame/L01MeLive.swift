import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 主页, signed in

/// Native behaviour 7: 主页's system pull to refresh sits on `MeRoot`'s scroll view; the live profile below it hands its
/// read here.
final class L01MeReload {
    var action: (() async -> Bool)?

    /// Only a profile that came back replaces the shown one.
    static func replaces(_ result: CheinLoad<L01LiveProfile>) -> Bool {
        if case .loaded = result { return true }
        return false
    }
}
//
// Visual spec: handoff/parity-ref-1220/me.png, rendered from proto/integrated-1218 core/zzz-a1-roots-1219f.js `me`
// (Direction A 朱印). Order, top to bottom: centred 96 pt avatar with the coral ring and the 探 seal, 28 pt name,
// `Lv.N 城市探索者 · 城市`, four stat columns (关注 / 粉丝 / 连续探索 天 / 印章 枚), the season stamp strip, the cream 票夹
// capsule, the 我的 / 成就 / 帖文 / 关于 segmented track, then 订单 and 项目 as inset `.a1-list` rows.
// Numbers the server did not send read "—"; the page never paints sample values (those live in #Preview only).

struct L01MeLive: View {
    let account: L01CurrentAccount
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var live: CheinLoad<L01LiveProfile> = .loading
    /// Set only while the pass is for sale to this member (US App Store).
    @State private var pass: CheinPassEntry?
    /// 帖文 tab: the player's own published posts (the reader of 个人主页's posts); nil until the tab is first shown.
    @State private var ownPosts: CheinLoad<L01LiveOwnPosts>?
    @State private var ownPostsOwner: Int?
    @State private var readingMorePosts = false
    /// The next page of own posts did not come: the list offers 重试 instead of ending as if there were no more.
    @State private var morePostsFailed = false
    /// The local posts' revision the list was read at: publishing or deleting a post reads it again.
    @State private var ownPostsRevision = ""
    /// Times the composer sheet closed over this page.
    @State private var composes = 0

    /// #Preview only: a loaded profile so the canvas shows the reference state without a provider.
    var previewProfile: L01LiveProfile?
    /// 主页's pull to refresh (`MeRoot`) reaches this page through it.
    var reload: L01MeReload? = nil

    private var profile: L01LiveProfile? {
        if case .loaded(let value) = live { return value }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            CheinPaperStats(stats)
            if let book = profile?.stampBook {
                strip(book).padding(.top, 20)
            }
            ticketButton.padding(.top, 16)
            CheinPaperSegmented(
                [t("我的", "Profile"), t("成就", "Achievements"), t("帖文", "Posts"), t("关于", "About")],
                index: $session.meTab
            )
            .padding(.top, 24)
            Group {
                if case .failed = live {
                    CheinPaperUnavailable(
                        symbol: "wifi.slash",
                        title: t("加载失败", "Couldn't load"),
                        detail: t("检查网络后重试", "Check your connection and retry"),
                        actionTitle: t("重试", "Retry")
                    ) { Task { await load() } }
                } else {
                    switch session.meTab {
                    case 1: achievements
                    case 2: posts
                    case 3: about
                    default: mine
                    }
                }
            }
            .id(session.meTab)
            .transition(.opacity)
            .padding(.bottom, CheinSpace.rowHeight * 2)
        }
        .task(id: account.id) {
            reload?.action = { await refresh() }
            if let previewProfile {
                live = .loaded(previewProfile)
            } else {
                await load()
            }
        }
        .task(id: "\(account.id) \(session.meTab == 2) \(postsRevision)") {
            guard session.meTab == 2, previewProfile == nil else { return }
            guard L01MePostsRead.needsRead(ownPosts, owner: ownPostsOwner, account: account.id, revision: postsRevision,
                                          readAt: ownPostsRevision) else { return }
            await loadPosts()
        }
        .onChange(of: session.composePresented) { _, open in if !open { composes += 1 } }
        .task(id: account.id) {
            pass = nil
            guard previewProfile == nil, let entry = await CheinPassSale.data?.passEntry(), !Task.isCancelled else { return }
            pass = entry
        }
    }

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    /// Changes when the player publishes or deletes a post in this run (`CheinPostSession`), and when the composer
    /// closes: a live post goes to the server only, never into `posts.items`.
    private var postsRevision: String { "\(session.posts.items.count)-\(session.posts.removed.count)-\(composes)" }

    private func load() async {
        guard let provider = L01Live.provider else {
            live = .failed(message: "")
            return
        }
        if profile == nil { live = .loading }
        let result = await provider.l01Profile()
        guard !Task.isCancelled else { return }
        // Back from a pushed page while offline: the shown profile stays (`L01MeReload.replaces`), as after a pull.
        if profile != nil && !L01MeReload.replaces(result) { return }
        live = result
    }

    /// Pull to refresh (native behaviour 7): the profile again, and the posts while that tab shows. A read that fails
    /// keeps what is shown and answers false (the page says 加载失败 once); from the error box it is a plain retry.
    private func refresh() async -> Bool {
        guard previewProfile == nil, let provider = L01Live.provider else { return true }
        guard profile != nil else {
            await load()
            return true
        }
        let result = await provider.l01Profile()
        guard !Task.isCancelled else { return true }
        guard L01MeReload.replaces(result) else { return false }
        live = result
        if session.meTab == 2 {
            let revision = postsRevision
            let posts = await provider.l01OwnPosts(more: false)
            guard !Task.isCancelled else { return true }
            // A last post deleted elsewhere answers `.empty`: the list follows it.
            switch posts {
            case .loaded, .empty:
                ownPosts = posts
                ownPostsOwner = account.id
                ownPostsRevision = revision
                morePostsFailed = false
            case .failed: return false
            case .loading: break
            }
        }
        return true
    }

    /// The first page again. A read that was cancelled (tab left, page opened) leaves nothing behind, so the next
    /// visit reads again instead of keeping the skeleton (`L01MePostsRead`). After the composer closed the shown posts
    /// stay when the read fails, with the short line; the revision counts as read only when an answer came, so the next
    /// visit of the tab asks again.
    private func loadPosts() async {
        guard let provider = L01Live.provider else {
            ownPosts = .failed(message: "")
            return
        }
        let revision = postsRevision
        morePostsFailed = false
        if case .loaded? = ownPosts {} else { ownPosts = .loading }
        let result = await provider.l01OwnPosts(more: false)
        guard !Task.isCancelled else {
            if case .loading? = ownPosts { ownPosts = nil }
            return
        }
        if L01PullKeep.keepsShown(ownPosts, after: result) {
            session.toast(L01PullKeep.refreshFailed)
            return
        }
        ownPosts = result
        guard !L01PullKeep.isFailed(result) else { return }
        ownPostsOwner = account.id
        ownPostsRevision = revision
    }

    /// The next page, when the last card appears. A failed or cancelled page keeps the rows already shown.
    private func loadMorePosts() async {
        guard !readingMorePosts, let provider = L01Live.provider, case .loaded(let value)? = ownPosts, value.hasMore else { return }
        readingMorePosts = true
        morePostsFailed = false
        defer { readingMorePosts = false }
        let result = await provider.l01OwnPosts(more: true)
        guard !Task.isCancelled else { return }
        guard case .loaded = result else {
            morePostsFailed = true
            return
        }
        ownPosts = result
    }

    private func number(_ value: Int?) -> String {
        if case .loading = live { return "…" }
        return value.map { $0.formatted() } ?? "—"
    }

    // MARK: header (`.a1-me-h`)

    private var subtitle: String {
        let level = t("Lv.\(number(profile?.level)) 城市探索者", "Lv.\(number(profile?.level)) City Explorer")
        guard let city = profile?.city else { return level }
        return "\(level) · \(city)"
    }

    private var header: some View {
        L01MeA1Header(
            name: account.displayName.text(lang),
            subtitle: subtitle,
            sealed: (profile?.stampBook?.stamped ?? 0) > 0,
            avatarLabel: t("编辑资料", "Edit profile"),
            onAvatar: { session.open("profile-edit") },
            onName: { session.open("user-profile-self") }
        )
    }

    /// `A1.stats(…, { cols: 4 })`. 关注 / 粉丝 open the account's own lists.
    private var stats: [CheinPaperStat] {
        let day = lang == .en ? "d" : "天"
        let piece = lang == .en ? "" : "枚"
        // QA-183: the account's stamp total (the album the passport opens), the same number 首页 shows.
        let stamps = number(profile?.stamps ?? profile?.stampBook?.stamped)
        return [
            CheinPaperStat(t("关注", "Following"), value: number(profile?.following)) { session.open("follow-list") },
            CheinPaperStat(t("粉丝", "Followers"), value: number(profile?.followers)) { session.open("follow-list", params: ["tab": "1"]) },
            CheinPaperStat(t("连续探索", "Streak"), value: number(profile?.streakDays), unit: day) { session.open("growth") },
            CheinPaperStat(t("印章", "Stamps"), value: stamps, unit: piece) { session.open("roam-passport") }
        ]
    }

    /// `.a1-me-strip` (L01MeA1Strip).
    private func strip(_ book: L01LiveStampBook) -> some View {
        L01MeA1Strip(title: book.title, seals: book.seals) { session.open("stamp-set") }
    }

    /// `A1.cta('票夹', …, { icon: 'ticket' })`.
    private var ticketButton: some View {
        L01MeA1TicketButton(title: t("票夹", "Ticket wallet")) { session.open("ticket-wallet") }
    }

    // MARK: 我的

    private var mine: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperHead(t("订单", "Orders"), more: t("全部", "All")) { session.open("order-list") }
            orders
            CheinPaperHead(t("项目", "Projects"), more: t("管理", "Manage")) { session.open("my-projects") }
                .padding(.top, 32)
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperA1Row(lead: .icon("folder.fill", tint: CheinPaper.leadWell), title: t("我的项目", "My projects"),
                              sub: t("主题、模板与草稿", "Themes, templates and drafts"),
                              action: { session.open("my-projects") })
            }
            if let pass, pass.active || !pass.readOnly { passRow(pass) }
        }
        .padding(.top, 24)
    }

    private func passRow(_ pass: CheinPassEntry) -> some View {
        CheinPaperList(radius: CheinPaperMetric.a1Radius) {
            CheinPaperA1Row(lead: .icon("ticket.fill", tint: CheinPaper.tintGold), title: t("城瘾通行证", "Chein Pass"),
                            sub: pass.validTo.map { t("有效期至 \($0)", "Valid until \($0)") },
                            chevron: !pass.readOnly,
                            action: pass.readOnly ? nil : { session.open("market-membership") })
        }
        .accessibilityIdentifier("me.pass")
        .padding(.top, 16)
    }

    @ViewBuilder
    private var orders: some View {
        switch live {
        case .loading:
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: CheinRadius.s).fill(CheinPaper.raised).frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(CheinPaper.raised).frame(width: 150, height: 15)
                        Capsule().fill(CheinPaper.raised).frame(width: 96, height: 12)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 72)
                .accessibilityLabel(Text(t("正在加载", "Loading")))
            }
        case .loaded(let value) where !(value.orders ?? []).isEmpty:
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                ForEach(Array((value.orders ?? []).prefix(3).enumerated()), id: \.element.id) { index, order in
                    orderRow(order, divider: index > 0)
                }
            }
        case .loaded(let value) where value.orders == nil:
            // The order history was not read: no claim that there are none.
            CheinPaperUnavailable(symbol: "ticket", title: t("订单暂时无法显示", "Orders can't be shown right now"))
        case .failed:
            CheinPaperUnavailable(symbol: "ticket", title: t("订单暂时无法显示", "Orders can't be shown right now"))
        default:
            // 项目 has its own row below: an empty order history says orders only.
            CheinPaperUnavailable(
                symbol: "ticket",
                title: t("还没有订单", "No orders yet"),
                actionTitle: t("去逛逛", "Browse")
            ) { session.select(tab: .home) }
        }
    }

    private func orderRow(_ order: L01LiveOrderCard, divider: Bool) -> some View {
        CheinPaperA1Row(
            lead: .picture(AnyView(L01LivePicture(.live(url: order.coverURL), sample: "", symbol: "ticket"))),
            title: order.title.isEmpty ? "—" : order.title,
            sub: L01MeFormat.orderLine(order, lang: lang),
            divider: divider,
            action: { session.open("order-detail", params: ["id": order.id]) }
        ) {
            if let status = order.status {
                CheinStatusDot(status.text(lang), tone: L01MeFormat.tone(order.tone))
            }
        }
    }

    // MARK: 成就

    private var achievements: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperA1Row(lead: .icon("point.topleft.down.to.point.bottomright.curvepath", tint: CheinPaper.tintJade),
                              title: t("本月足迹", "This month"), action: { session.open("impact-month") })
                CheinPaperA1Row(lead: .icon("seal.fill", tint: CheinPaper.seal), title: t("城市点亮", "City lit"),
                              divider: true, action: { session.open("roam-passport") }) { EmptyView() }
                CheinPaperA1Row(lead: .icon("medal.fill", tint: CheinPaper.tintGold), title: t("徽章墙", "Badge wall"),
                              divider: true, action: { session.open("badges") }) {
                    if let badges = profile?.badgeCount { Text(verbatim: lang == .en ? badges.formatted() : "\(badges.formatted()) 枚") }
                }
                CheinPaperA1Row(lead: .icon("sparkles", tint: CheinPaper.tintSlate), title: t("成长中心", "Growth"),
                              divider: true, action: { session.open("growth") }) {
                    Text(verbatim: "Lv.\(number(profile?.level))")
                }
            }
            let tiles = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 10))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
            tiles {
                L01MeTile(
                    title: CheinCopy(zh: "积分", en: "Points"),
                    value: CheinCopy(zh: number(profile?.points), en: number(profile?.points)),
                    note: CheinCopy(zh: "积分明细", en: "Points history"),
                    spoken: CheinCopy(zh: "积分 \(number(profile?.points))", en: "\(number(profile?.points)) points")
                ) { session.open("points-history") }
                L01MeTile(
                    title: CheinCopy(zh: "排行榜", en: "Leaderboard"),
                    value: L01MeFormat.rank(profile) ?? CheinCopy(zh: number(nil), en: number(nil)),
                    note: CheinCopy(zh: "积分排名", en: "Points rank"),
                    spoken: L01MeFormat.spokenRank(profile)
                ) { session.open("leaderboard") }
            }
            .padding(.horizontal, CheinPaper.side)
            .padding(.top, 16)
        }
        .padding(.top, 24)
    }

    // MARK: 帖文

    /// zzz-a1-roots-1219f.js `pPosts`: 已发布 with the player's own posts in the feed's renderer; empty is 还没有帖文.
    /// 草稿 has no live source, so that section is left out.
    @ViewBuilder
    private var posts: some View {
        switch ownPosts {
        case .loaded(let value)?:
            let cards = value.rows.map(PostFeedPage.card)
            // Lazy: a plain stack puts every card on screen at once, so the last one asked for page after page.
            LazyVStack(alignment: .leading, spacing: 0) {
                CheinPaperHead(t("已发布", "Published"))
                    .padding(.top, 24)
                ForEach(Array(cards.enumerated()), id: \.element.id) { i, card in
                    VStack(spacing: 0) {
                        L01ThreadCard(card: card)
                        if i < cards.count - 1 { L01MeDivider() }
                    }
                    // Older posts: the next page is read when the last card appears.
                    .onAppear { if i == cards.count - 1 { Task { await loadMorePosts() } } }
                }
                if readingMorePosts {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .accessibilityLabel(Text(t("正在加载更多帖文", "Loading more posts")))
                } else if morePostsFailed {
                    Button { Task { await loadMorePosts() } } label: {
                        Text(t("加载失败，轻点重试", "Couldn't load. Tap to retry"))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L01HomeFadeStyle())
                }
            }
        case .empty?:
            CheinPaperUnavailable(symbol: "bubble.left.and.bubble.right", title: t("还没有帖文", "No posts yet"))
                .padding(.top, 24)
        case .failed?:
            CheinPaperUnavailable(
                symbol: "wifi.slash",
                title: t("帖文加载失败", "Couldn't load posts"),
                actionTitle: t("重试", "Retry")
            ) { Task { await loadPosts() } }
            .padding(.top, 24)
        case .loading?, nil:
            L01ClubsSkeleton(kind: .list)
                .padding(.top, 24)
        }
    }

    // MARK: 关于

    /// 分享我的主页 through the system share sheet at once. No card is drawn live, so the row does not promise one.
    private func shareRow(_ link: String, divider: Bool) -> some View {
        // Without a nickname the player is 探索者, as on the page the link opens.
        let name: String = account.nickname.isEmpty ? t("探索者", "Explorer") : account.nickname
        let title: String = lang == .en ? "\(name)'s city page" : "\(name) 的城市主页"
        return CheinShareNow(title: title, text: title, link: link) {
            CheinPaperA1Row(lead: .icon("square.and.arrow.up", tint: CheinPaper.tintSlate),
                            title: t("分享我的主页", "Share my profile"), divider: divider)
        }
        .buttonStyle(CheinPaperA1RowPress())
        .accessibilityIdentifier("me.shareProfile")
    }

    private var about: some View {
        // Not read yet, or not readable: no claim that the player wrote none.
        let intro = L01MeFormat.intro(profile)?.text(lang) ?? number(nil)
        return VStack(alignment: .leading, spacing: 12) {
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperA1Row(title: t("个人简介", "Bio"), sub: intro, dense: true,
                              action: { session.open("profile-edit") })
                // Decision 7: the profile's city is edited in 编辑资料 (the home city is chosen on 首页).
                CheinPaperA1Row(title: t("常驻城市", "Home city"), dense: true, divider: true, action: { session.open("profile-edit") }) {
                    Text(verbatim: profile?.city ?? "—")
                }
                if let joined = L01MeFormat.joined(profile?.joinDate, lang: lang) {
                    CheinPaperA1Row(title: t("加入城瘾", "Joined Chein"), dense: true, chevron: false, divider: true,
                                  action: nil, value: { Text(verbatim: joined) })
                }
            }
            let codeOpen: Bool = L01Live.provider?.l01PlayerCodeOpen == true
            let link: String? = L01MeFormat.profileLink(account.id)
            if codeOpen || link != nil {
                CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                    if L01Live.provider?.l01PlayerCodeOpen == true {
                        CheinPaperA1Row(lead: .icon("gift.fill", tint: CheinPaper.seal), title: t("邀请好友", "Invite friends"),
                                      sub: t("分享你的玩家码", "Share your player code"),
                                      action: { session.presentSheet(.playerCode) })
                            .accessibilityIdentifier("me.playerCode")
                    }
                    if let link { shareRow(link, divider: codeOpen) }
                }
            }
        }
        .padding(.top, 24)
    }
}

enum L01MeFormat {
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// 分享我的主页: the public page of a player (`pages/userinfo/userinfo?userId=`), as the profile of another player
    /// shares it. nil without a real member id or without the app's share address: no row then.
    static func profileLink(_ id: Int) -> String? {
        guard id > 0 else { return nil }
        return CheinShareLink.link("pages/userinfo/userinfo?userId=\(id)")
    }

    /// 第 N 名, or 未上榜 when the leaderboard answered without a rank. nil: it was not read, so nothing is claimed.
    static func rank(_ profile: L01LiveProfile?) -> CheinCopy? {
        guard let profile else { return nil }
        if let rank = profile.pointsRank { return CheinCopy(zh: "第 \(rank.formatted()) 名", en: "#\(rank.formatted())") }
        return profile.rankRead ? CheinCopy(zh: "未上榜", en: "Not ranked") : nil
    }

    static func spokenRank(_ profile: L01LiveProfile?) -> CheinCopy {
        if let rank = profile?.pointsRank { return CheinCopy(zh: "排行榜第 \(rank) 名", en: "Leaderboard rank \(rank)") }
        return profile?.rankRead == true
            ? CheinCopy(zh: "还没有上榜", en: "Not ranked yet") : CheinCopy(zh: "排行榜", en: "Leaderboard")
    }

    /// The bio, or 还没有填写简介 when the profile answered without one. nil: it was not read.
    static func intro(_ profile: L01LiveProfile?) -> CheinCopy? {
        guard let profile else { return nil }
        if !profile.intro.isEmpty { return CheinCopy(zh: profile.intro, en: profile.intro) }
        return profile.aboutRead ? CheinCopy(zh: "还没有填写简介", en: "No bio yet") : nil
    }
    /// "2026-12-12…" → "12月12日" / "Dec 12".
    static func day(_ raw: String?, lang: CheinLang) -> String? {
        guard let raw, raw.count >= 10,
              let month = Int(raw.dropFirst(5).prefix(2)), let day = Int(raw.dropFirst(8).prefix(2)),
              (1...12).contains(month) else { return nil }
        if lang == .en {
            return "\(months[month - 1]) \(day)"
        }
        return "\(month)月\(day)日"
    }

    static func price(_ amount: Decimal?) -> String? {
        guard let amount else { return nil }
        let value = NSDecimalNumber(decimal: amount).doubleValue
        return value.rounded() == value ? "¥\(Int(value))" : String(format: "¥%.2f", value)
    }

    /// `12月12日 · ¥68`
    static func orderLine(_ order: L01LiveOrderCard, lang: CheinLang) -> String? {
        let cost: String? = order.free ? (lang == .en ? "Free" : "免费") : price(order.amount)
        let parts = [day(order.startDate, lang: lang), cost].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func joined(_ raw: String?, lang: CheinLang) -> String? {
        guard let raw, raw.count >= 7,
              let year = Int(raw.prefix(4)), let month = Int(raw.dropFirst(5).prefix(2)),
              (1...12).contains(month) else { return nil }
        return lang == .en ? "\(months[month - 1]) \(year)" : "\(year) 年 \(month) 月"
    }

    static func tone(_ tone: L01LiveOrderCard.Tone) -> CheinStatusDot.Tone {
        switch tone {
        case .ok: .ok
        case .warn: .warn
        case .off: .off
        }
    }
}

#if DEBUG
#Preview("主页 · signed in") {
    let profile = L01LiveProfile(
        level: 6, city: "上海", following: 12, followers: 34, intro: "喜欢在城市里慢慢走的人。", joinDate: "2026-08-01",
        streakDays: 5, experience: 2_480, points: 1_260, pointsRank: 18, badgeCount: 6,
        orders: [L01LiveOrderCard(id: "o1", title: "外滩夜行路线", coverURL: nil, startDate: "2026-12-12 19:30:00",
                                  amount: 68, status: CheinCopy(zh: "已完成", en: "Completed"), tone: .off)],
        stampBook: L01LiveStampBook(id: "winter-old-town", title: "冬季 · 老城", seals: [
            .init(glyph: "园", stamped: true), .init(glyph: "庙", stamped: true), .init(glyph: "门", stamped: false),
            .init(glyph: "文", stamped: true), .init(glyph: "渡", stamped: true), .init(glyph: "铺", stamped: true),
            .init(glyph: "浜", stamped: false), .init(glyph: "南", stamped: false), .init(glyph: "阁", stamped: false),
            .init(glyph: "香", stamped: false), .init(glyph: "乔", stamped: false), .init(glyph: "书", stamped: false)
        ])
    )
    ScrollView {
        L01MeLive(account: L01CurrentAccount(id: 9001, nickname: "探索者"), previewProfile: profile)
    }
    .background(CheinPaper.ground)
    .environmentObject(L01Session())
    .preferredColorScheme(.dark)
}
#endif

/// 主页 › 帖文: when the tab reads the player's posts. Not read yet, still `.loading` (a cancelled read), another
/// account, or a publish or delete since the last read: read again. A list that came back stays.
enum L01MePostsRead {
    static func needsRead(_ load: CheinLoad<L01LiveOwnPosts>?, owner: Int?, account: Int, revision: String, readAt: String) -> Bool {
        guard let load else { return true }
        if owner != account || revision != readAt { return true }
        if case .loading = load { return true }
        return false
    }
}

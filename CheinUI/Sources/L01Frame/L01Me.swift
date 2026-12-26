import CheinAssets
import CheinDesign
import SwiftUI

// MARK: - 主页 root (proto/pages/core/roots.js `me` + member/zz-opt.js `meExtras` + core/zz-bg.js + core/zz-flow.js)
//
// Prototype behaviour carried over:
// - large title 主页; settings (gear) and 我的二维码 sit top-right; the player's blurred background behind the page;
// - tapping the avatar offers 编辑资料 / 更换主页背景 (zz-bg); while scrolling, the avatar shrinks, rises and fades
//   into the Dynamic Island (zz-flow P2);
// - 关注 / 粉丝 counts, a white 票夹 pill, then the four mini-program tabs 我的 / 成就 / 帖文 / 关于 with a sliding bar;
// - 成就: level card with an EXP bar that fills in, the week's streak, points + leaderboard tiles, 收集册 decks that
//   snap while scrolling, and the four achievement rows; the empty state keeps the level card and offers a first roam;
// - 帖文: drafts and published posts inline (owner 12-12), no composer;
// - 关于: bio, home city, join date, invite friends (player code) and share profile;
// - pull-to-refresh, stagger rise, press feedback and long-press lift menus as on every root.

struct MeRoot: View {
    @Environment(\.l01Account) private var source
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How far the page has scrolled up, clamped to the avatar's 140 pt sink.
    @State private var sink: CGFloat = 0
    @State private var backdropSheet = false
    @State private var reload = L01MeReload()
    /// The app still confirms the saved sign-in: nobody is signed out yet, so the page loads instead of asking to sign in.
    @State private var confirming = L01Live.provider?.l01HomeReady == false
    /// zz-bg.js `P.data.userBg`: empty = the default profile-hero.jpg.
    @AppStorage(L01Pictures.bUserBgKey) private var ownBackdrop: String = ""

    private var empty: Bool { state == "empty" }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01MeChrome(title: CheinCopy(zh: "主页", en: "Profile")) {
                    L01IconButton(system: "gearshape", label: CheinCopy(zh: "设置", en: "Settings"), identifier: "me.settings") { session.open("settings") }
                        .background(.ultraThinMaterial, in: Circle())
                    if source == .preview {
                        L01IconButton(system: "qrcode", label: CheinCopy(zh: "我的二维码", en: "My QR code")) { session.presentSheet(.qr) }
                            .background(.ultraThinMaterial, in: Circle())
                    } else if source.account != nil {
                        L01IconButton(system: "qrcode.viewfinder", label: CheinCopy(zh: "扫一扫", en: "Scan code"), identifier: "me.scan") { session.open("scan-entry") }
                            .background(.ultraThinMaterial, in: Circle())
                    }
                }
                if source == .signedOut && confirming {
                    L01MeA1Skeleton()
                } else if source.profileState(state) == "signed-out" {
                    L01TabState(
                        symbol: "person.fill",
                        title: CheinCopy(zh: "登录后查看主页", en: "Sign in to see your profile"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                    ) { session.open("login") }
                    .padding(.top, 40)
                } else if state == "error" {
                    CheinPaperUnavailable(
                        symbol: "wifi.slash",
                        title: t("加载失败", "Couldn't load"),
                        detail: t("检查网络后重试", "Check your connection and retry"),
                        actionTitle: t("重试", "Retry")
                    ) { session.setState("me", "normal") }
                    .padding(.top, 40)
                } else if let account = source.account {
                    // Another account starts from nothing: no number, order or post of the one before.
                    L01MeLive(account: account, reload: reload)
                        .id(account.id)
                } else if state == "loading" {
                    L01MeA1Skeleton()
                } else {
                    // Review host (fixture account): the same Direction A layout as L01MeLive.
                    L01MeA1Header(
                        name: L01Fixtures.meName.text(lang),
                        subtitle: (empty ? L01Fixtures.meLevelEmpty : L01Fixtures.meLevel).text(lang) + " · " + L01Fixtures.city.text(lang),
                        sealed: !empty,
                        avatarLabel: t("头像", "Avatar"),
                        onAvatar: avatarMenu
                    )
                    .opacity(reduce ? 1 : Double(max(0, 1 - sink / L01MeSize.sink * 1.1)))
                    CheinPaperStats(stats)
                    L01MeA1Strip(title: t("冬季 · 老城", "Winter · Old Town"), seals: seals) { session.open("stamp-set") }
                        .padding(.top, 20)
                    L01MeA1TicketButton(title: t("票夹", "Ticket wallet")) { session.open("ticket-wallet") }
                        .padding(.top, 16)
                    CheinPaperSegmented(
                        [t("我的", "Profile"), t("成就", "Achievements"), t("帖文", "Posts"), t("关于", "About")],
                        index: $session.meTab
                    )
                    .padding(.top, 24)
                    Group {
                        switch session.meTab {
                        case 1: achievements
                        case 2: posts
                        case 3: about
                        default: mine
                        }
                    }
                    .id(session.meTab)
                    .transition(.opacity)
                    .padding(.bottom, CheinSpace.rowHeight * 2)
                }
            }
            .overlay(alignment: .top) {
                if source == .preview {
                    L01TplPullRefresh(onScroll: { y in
                        let next = min(L01MeSize.sink, max(0, -y))
                        if next != sink { sink = next }
                    }) {
                        session.toast(L01TplPullRefresh.refreshed)
                    }
                }
            }
        }
        // Native behaviour 7: the signed-in profile reads again; the review host keeps its own pull (`L01TplPullRefresh`).
        .modifier(L01MeLiveRefresh(enabled: source != .preview && source.account != nil) { await pullRefresh() })
        .task { await waitForSignIn() }
        // Direction A 朱印: the plain paper-dark ground (`.amb{display:none}` on the a1 pages).
        .background(CheinPaper.ground.ignoresSafeArea())
        .cheinSheet(isPresented: $backdropSheet, kind: .tall) {
            L01BUserBgSheet(shown: $backdropSheet)
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
    }

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    /// Until the saved sign-in is confirmed or refused (`l01HomeReady`, as 首页 waits). That read ends after 30 s; the page
    /// never waits longer than 35.
    private func waitForSignIn() async {
        var waits = 0
        while confirming, L01Live.provider?.l01HomeReady == false, waits < 140 {
            waits += 1
            try? await Task.sleep(nanoseconds: 250_000_000)
            if Task.isCancelled { return }
        }
        confirming = false
    }

    private func pullRefresh() async {
        guard let action = reload.action else { return }
        let cameBack = await action()
        if !cameBack { session.toast(L01PullKeep.refreshFailed) }
    }

    // MARK: header (L01MeA1Header) · stats · strip

    /// Avatar tap (zz-bg): 编辑资料 / 更换主页背景.
    private func avatarMenu() {
        session.menu = L01Menu(
            title: CheinCopy(zh: "主页", en: "Profile"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "编辑资料", en: "Edit profile")) { session.open("profile-edit") },
                L01MenuItem(title: CheinCopy(zh: "更换主页背景", en: "Change profile background")) { backdropSheet = true }
            ]
        )
    }

    /// `A1.stats(…, { cols: 4 })`: 关注 / 粉丝 / 连续探索 天 / 印章 枚.
    private var stats: [CheinPaperStat] {
        let day = lang == .en ? "d" : "天"
        let piece = lang == .en ? "" : "枚"
        return [
            CheinPaperStat(t("关注", "Following"), value: "\(empty ? 0 : L01Fixtures.following)") { session.open("follow-list") },
            CheinPaperStat(t("粉丝", "Followers"), value: "\(empty ? 0 : L01Fixtures.fans)") { session.open("follow-list", params: ["tab": "1"]) },
            CheinPaperStat(t("连续探索", "Streak"), value: "\(empty ? 0 : L01Fixtures.streak)", unit: day) { session.open("growth") },
            CheinPaperStat(t("印章", "Stamps"), value: "\(seals.filter { $0.stamped }.count)", unit: piece) { session.open("roam-passport") }
        ]
    }

    /// 冬季 · 老城 (zzz-a1-roots-1219f.js `SET`); the empty account has every seal as an outline.
    private var seals: [L01LiveStampBook.Seal] {
        L01HomeContent.sample.pass.seals.map { L01LiveStampBook.Seal(glyph: $0.glyph, stamped: $0.stamped && !empty) }
    }

    // MARK: 我的

    @ViewBuilder
    private var mine: some View {
        if empty {
            CheinPaperUnavailable(
                symbol: "ticket",
                title: t("还没有订单和项目", "No orders or projects yet"),
                actionTitle: t("去逛逛", "Browse")
            ) { session.select(tab: .home) }
            .padding(.top, 24)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                CheinPaperHead(t("订单", "Orders"), more: t("全部", "All")) { session.open("order-list") }
                CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                    L01Hold(make: { session.cardHoldMenu(page: "order-detail", params: ["id": "o1"]) }) {
                        CheinPaperA1Row(
                            lead: .picture(AnyView(CheinPicture(L01Pictures.bOrderCover))),
                            title: t("外滩夜行路线", "Bund Night Walk route"),
                            sub: t("12月12日 · ¥68", "Dec 12 · ¥68"),
                            action: { session.consumeTap { session.open("order-detail", params: ["id": "o1"]) } }
                        ) { CheinStatusDot(t("已完成", "Completed"), tone: .off) }
                    }
                }
                .l01TplRise(0)
                // Video bounty removed (owner decision 8).
                CheinPaperHead(t("项目", "Projects"), more: t("管理", "Manage")) { session.open("my-projects") }
                    .padding(.top, 32)
                CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                    CheinPaperA1Row(
                        lead: .picture(AnyView(CheinPicture("shanghai-slice.jpg"))),
                        title: t("外滩夜行档案", "Bund Night Walk archive"),
                        sub: t("8月1日", "Aug 1"),
                        action: { session.open("project-detail") }
                    ) { CheinStatusDot(t("已发布", "Published"), tone: .ok) }
                }
                .l01TplRise(1)
            }
            .padding(.top, 24)
        }
    }

    // MARK: 成就

    private var achievements: some View {
        VStack(alignment: .leading, spacing: 0) {
            achievementRows
                .padding(.top, 24)
                .padding(.bottom, CheinRadius.s + 2)
                .l01TplRise(0)
            L01MeLevelCard(empty: empty)
                .padding(.top, CheinRadius.s)
                .l01TplRise(0)
            tiles
                .l01TplRise(1)
            if empty {
                firstRoam
                    .l01TplRise(2)
            } else {
                L01TplSectionHead(title: CheinCopy(zh: "收集册", en: "Collection"), linkTitle: CheinCopy(zh: "全部", en: "All"), top: CheinRadius.xs) {
                    session.open("collection-book")
                }
                decks
                    .l01TplRise(2)
            }
        }
    }

    /// pAch `A1.list`: 本月足迹 / 城市点亮 / 徽章墙 / 成长中心.
    private var achievementRows: some View {
        CheinPaperList(radius: CheinPaperMetric.a1Radius) {
            CheinPaperA1Row(lead: .icon("point.topleft.down.to.point.bottomright.curvepath", tint: CheinPaper.tintJade),
                            title: t("本月足迹", "This month"), sub: t("23 km · 4 家小店", "23 km · 4 shops"),
                            action: { session.open("impact-month") })
            CheinPaperA1Row(lead: .icon("seal.fill", tint: CheinPaper.seal), title: t("城市点亮", "City lit"),
                            divider: true, action: { session.open("roam-passport") }) { Text(verbatim: empty ? "0%" : "12%") }
            CheinPaperA1Row(lead: .icon("medal.fill", tint: CheinPaper.tintGold), title: t("徽章墙", "Badge wall"),
                            divider: true, action: { session.open("badges") }) { Text(verbatim: empty ? t("0 枚", "0") : t("6 枚", "6")) }
            CheinPaperA1Row(lead: .icon("sparkles", tint: CheinPaper.tintSlate), title: t("成长中心", "Growth"),
                            divider: true, action: { session.open("growth") }) { Text(verbatim: L01Live.level(empty ? "1" : "6").text(lang)) }
        }
    }

    private var tiles: some View {
        // Under each other at accessibility sizes, as on the live page: a figure broke in half of the width.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.s - 2))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s - 2))
        return layout {
            if empty {
                L01MeTile(
                    title: CheinCopy(zh: "积分", en: "Points"),
                    value: CheinCopy(zh: "0", en: "0"),
                    note: CheinCopy(zh: "完成第一站得 20", en: "+20 for your first stop"),
                    spoken: CheinCopy(zh: "积分 0", en: "0 points")
                ) { session.open("points-history") }
                L01MeTile(
                    title: CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"),
                    value: CheinCopy(zh: "未上榜", en: "Not ranked"),
                    note: CheinCopy(zh: "走完一站就上榜", en: "Finish one stop to get ranked"),
                    spoken: CheinCopy(zh: "还没有上榜", en: "Not ranked yet")
                ) { session.open("leaderboard") }
            } else {
                L01MeTile(
                    title: CheinCopy(zh: "积分", en: "Points"),
                    value: CheinCopy(zh: "2,860", en: "2,860"),
                    note: CheinCopy(zh: "本周 +180", en: "+180 this week"),
                    spoken: CheinCopy(zh: "积分 2860", en: "2,860 points")
                ) { session.open("points-history") }
                L01MeTile(
                    title: CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"),
                    value: CheinCopy(zh: "第 2 名", en: "2nd place"),
                    note: CheinCopy(zh: "比上周 ↑ 3", en: "Up 3 from last week"),
                    spoken: CheinCopy(zh: "总榜第 2 名", en: "Leaderboard rank 2")
                ) { session.open("leaderboard") }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2)
    }

    private var firstRoam: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L01Text(CheinCopy(zh: "开始第一次漫游", en: "Start your first roam"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(
                zh: "选一条附近的主题路线，走到第一站盖下你的第一枚印章。印章、徽章和明信片都会收进收集册。",
                en: "Pick a nearby theme route and get your first stamp at the first stop. Stamps, badges and postcards all go into your Collection."
            ))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            L01Button(title: CheinCopy(zh: "开始第一次漫游", en: "Start your first roam")) { session.open("play-hub") }
                .padding(.top, CheinRadius.xs * 0.75)
        }
        .padding(CheinSpace.side + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2)
    }

    private var decks: some View {
        let items: [(CheinCopy, CheinCopy, CheinCopy, Int)] = [
            (CheinCopy(zh: "印章", en: "Stamps"), CheinCopy(zh: "18 枚", en: "18"), CheinCopy(zh: "印章，18 枚", en: "Stamps, 18"), 0),
            (CheinCopy(zh: "徽章", en: "Badges"), CheinCopy(zh: "6 枚", en: "6"), CheinCopy(zh: "徽章，6 枚", en: "Badges, 6"), 1),
            (CheinCopy(zh: "明信片", en: "Postcards"), CheinCopy(zh: "9 张", en: "9"), CheinCopy(zh: "明信片，9 张", en: "Postcards, 9"), 2),
            (CheinCopy(zh: "角色卡", en: "Role cards"), CheinCopy(zh: "4 张", en: "4"), CheinCopy(zh: "角色卡，4 张", en: "Role cards, 4"), 3)
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinRadius.s + 2) {
                ForEach(items.indices, id: \.self) { i in
                    L01MeDeck(title: items[i].0, count: items[i].1, spoken: items[i].2, seed: items[i].3) {
                        session.open("collection-book", params: ["deck": ["seal", "badge", "post", "char"][i]])
                    }
                }
            }
            .padding(.vertical, CheinRadius.xs)
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .padding(.bottom, CheinRadius.xs)
    }

    // MARK: 帖文

    private var minePosts: [L01Fixtures.FeedCard] {
        session.publishedCards + ["p1", "p2", "th-a"].compactMap { id in
            L01Fixtures.feed.first { $0.id == id && !session.posts.removed.contains(id) }
        }.map { card in
            L01Fixtures.FeedCard(
                id: "me-\(card.id)", name: L01Fixtures.meName, follow: nil, topic: card.topic, when: card.when,
                body: card.body, likes: card.likes, comments: card.comments, reposts: card.reposts, shares: card.shares,
                verified: false, photos: card.photos, play: nil, mine: true
            )
        }
    }

    @ViewBuilder
    private var posts: some View {
        if empty && session.publishedCards.isEmpty {
            CheinPaperUnavailable(symbol: "bubble.left.and.bubble.right", title: t("还没有帖文", "No posts yet"))
                .padding(.top, 24)
        } else {
            let published = minePosts
            VStack(alignment: .leading, spacing: 0) {
                CheinPaperHead(t("草稿", "Drafts"))
                    .padding(.top, 24)
                CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                    CheinPaperA1Row(lead: .icon("pencil", tint: CheinSealTone.tileStone),
                                    title: t("外滩夜行 · 第三站的灯", "Bund Night Walk · the lights at stop 3"),
                                    sub: t("昨天 22:14 · 2 张图", "Yesterday 22:14 · 2 photos"),
                                    action: { session.open("post-compose") })
                    CheinPaperA1Row(lead: .icon("pencil", tint: CheinSealTone.tileStone),
                                    title: t("周末胶片散步记录", "Weekend film walk notes"),
                                    sub: t("12月8日", "Dec 8"), divider: true,
                                    action: { session.open("post-compose") })
                }
                .l01TplRise(0)
                CheinPaperHead(t("已发布", "Published"))
                    .padding(.top, 32)
                ForEach(Array(published.enumerated()), id: \.element.id) { i, card in
                    VStack(spacing: 0) {
                        L01ThreadCard(card: card)
                        if i < published.count - 1 { L01MeDivider() }
                    }
                    .l01TplRise(i + 1)
                }
            }
        }
    }

    // MARK: 关于

    private var about: some View {
        VStack(alignment: .leading, spacing: 12) {
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperA1Row(title: t("个人简介", "Bio"), sub: t("喜欢在城市里慢慢走的人。", "Someone who likes to wander the city slowly."),
                                dense: true, action: { session.open("profile-edit") })
                CheinPaperA1Row(title: t("常驻城市", "Home city"), dense: true, divider: true,
                                action: { session.open("profile-edit") }) { Text(verbatim: L01Fixtures.city.text(lang)) }
                CheinPaperA1Row(title: t("加入城瘾", "Joined Chein"), dense: true, chevron: false, divider: true,
                                action: nil) { Text(verbatim: t("2026 年 8 月", "Aug 2026")) }
            }
            .l01TplRise(0)
            if !empty {
                CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                    CheinPaperA1Row(lead: .icon("gift.fill", tint: CheinPaper.seal), title: t("邀请好友", "Invite friends"),
                                    sub: t("好友用你的玩家码注册，你们各得 200 积分", "Friends who sign up with your player code each get 200 points"),
                                    action: { session.presentSheet(.playerCode) })
                    CheinPaperA1Row(lead: .icon("square.and.arrow.up", tint: CheinPaper.tintSlate), title: t("分享我的主页", "Share my profile"),
                                    sub: t("生成主页卡片", "Create profile card"), divider: true,
                                    action: { session.presentSheet(.shareProfile) })
                }
                .l01TplRise(1)
            }
        }
        .padding(.top, 24)
    }
}

// MARK: - 主页 helpers

/// Measures from the prototype CSS (`.om-*`, the 我的 header, zz-flow's avatar sink).
enum L01MeSize {
    static let avatar: CGFloat = CheinSpace.rowHeight + CheinRadius.s
    static let sink: CGFloat = 140
    static let orderWidth: CGFloat = 230
    static let orderHeight: CGFloat = 140
    static let deckWidth: CGFloat = 120
    static let deckHeight: CGFloat = 150
    static let iconWell: CGFloat = 30
    static let expBar: CGFloat = 10
    static let day: CGFloat = 24
}

/// The mini-program tabs (proto `ui.seg` 'fill'): equal columns, a short bar that slides under the selection.
struct L01MeTabs: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Namespace private var bar

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard i != index else { return }
                    withAnimation(reduce ? nil : CheinMotion.push) { index = i }
                } label: {
                    VStack(spacing: CheinRadius.xs * 0.75) {
                        Text(titles[i].text(lang))
                            .font(.chein(.subhead, weight: index == i ? .semibold : .medium))
                            .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.8)
                            .fixedSize(horizontal: false, vertical: true)
                        ZStack {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum - CheinRadius.xs, height: CheinRadius.xs * 0.375)
                                    .matchedGeometryEffect(id: "bar", in: bar)
                            }
                        }
                        .frame(height: CheinRadius.xs * 0.375)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle())
                .accessibilityAddTraits(index == i ? .isSelected : [])
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: index)
    }
}

/// `d.large = false` on 主页: a centred 17 pt inline title with the glass circles at the trailing edge
/// (ref handoff/parity-ref-1220/me.png).
struct L01MeChrome<Actions: View>: View {
    let title: CheinCopy
    @ViewBuilder var actions: () -> Actions
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)
            actions()
        }
        .frame(minHeight: 44)
        .overlay {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .cheinBarText()
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
                .allowsHitTesting(false)
        }
        // Sits directly under the status bar like the reference nav row (the extra 8 pt pushed the page down).
        .padding(.horizontal, CheinSpace.side)
    }
}

/// Grouped list container (proto `.group`).
struct L01MeGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface.opacity(0.72), in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L01MeDivider: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.08))
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

/// A grouped row (proto `ui.cell`): optional icon well, title, subtitle, value, chevron; lights up while pressed.
struct L01MeCell: View {
    var symbol: String? = nil
    let title: CheinCopy
    var sub: CheinCopy? = nil
    var value: CheinCopy? = nil
    var chevron = true
    var action: (() -> Void)? = nil
    @State private var taps = 0

    var body: some View {
        if let action {
            Button {
                taps += 1
                action()
            } label: {
                row
            }
            .buttonStyle(L01TplRowPress())
            .cheinHaptic(.selection, trigger: taps)
        } else {
            row
                .accessibilityElement(children: .combine)
        }
    }

    private var row: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: L01MeSize.iconWell, height: L01MeSize.iconWell)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L01Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                if let sub {
                    L01Text(sub)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                L01Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.trailing)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }
}

/// Points / leaderboard tile (proto `.om-tile`).
struct L01MeTile: View {
    let title: CheinCopy
    let value: CheinCopy
    let note: CheinCopy
    let spoken: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L01Text(title)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                // `.om-tile b`: 24 pt.
                L01Text(value)
                    .font(.cheinNumber(24, relativeTo: .title2))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(note)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinRadius.s + 2)
            .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01PressStyle(scale: 0.97))
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken.text(lang)))
        .accessibilityAddTraits(.isButton)
    }
}

/// 收集册 stack (proto `.om-stack`): three bordered cards fanned at -7° / +5° / 0°; they fan wider while pressed.
struct L01MeDeck: View {
    let title: CheinCopy
    let count: CheinCopy
    let spoken: CheinCopy
    let seed: Int
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                L01MeDeckCards(seed: seed)
                    .frame(width: L01MeSize.deckWidth, height: L01MeSize.deckHeight)
                    .padding(.bottom, CheinRadius.xs)
                L01Text(title)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(count)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(width: L01MeSize.deckWidth, alignment: .leading)
            .multilineTextAlignment(.leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01MeDeckPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken.text(lang)))
        .accessibilityAddTraits(.isButton)
    }
}

private struct L01MeDeckSpread: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    fileprivate var l01MeDeckSpread: Bool {
        get { self[L01MeDeckSpread.self] }
        set { self[L01MeDeckSpread.self] = newValue }
    }
}

private struct L01MeDeckPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .environment(\.l01MeDeckSpread, configuration.isPressed)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

private struct L01MeDeckCards: View {
    let seed: Int
    @Environment(\.l01MeDeckSpread) private var spread
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let wide = spread && !reduce
        ZStack {
            ForEach(0..<3, id: \.self) { k in
                CheinPicture(L01Pictures.bDeck(seed)[k])
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                    .overlay(CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.textPrimary.opacity(0.85), lineWidth: 2))
                    .shadow(color: CheinColor.ground.opacity(0.35), radius: CheinRadius.xs, y: CheinRadius.xs)
                    .rotationEffect(.degrees(angle(k) * (wide ? 1.6 : 1)))
                    .offset(x: shift(k).width * (wide ? 1.6 : 1), y: shift(k).height)
            }
        }
        .accessibilityHidden(true)
    }

    private func angle(_ k: Int) -> Double {
        switch k {
        case 0: return -7
        case 1: return 5
        default: return 0
        }
    }

    private func shift(_ k: Int) -> CGSize {
        switch k {
        case 0: return CGSize(width: -6, height: 4)
        case 1: return CGSize(width: 6, height: 2)
        default: return .zero
        }
    }
}

/// Level card (zz-opt `levelCard`): level + EXP-to-next, an EXP bar that fills in, the week's streak.
struct L01MeLevelCard: View {
    let empty: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var filled = false

    private var ratio: CGFloat {
        empty ? 0 : CGFloat(L01Fixtures.exp) / CGFloat(max(L01Fixtures.expNext, 1))
    }

    var body: some View {
        let head = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.xs))
        VStack(alignment: .leading, spacing: CheinRadius.s - 2) {
            head {
                L01Text(empty ? L01Fixtures.meLevelEmpty : L01Fixtures.meLevel)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
                L01Text(empty
                    ? CheinCopy(zh: "再 100 经验升级", en: "100 XP to next level")
                    : CheinCopy(zh: "再 \(L01Fixtures.expNext - L01Fixtures.exp) 经验升级", en: "\(L01Fixtures.expNext - L01Fixtures.exp) XP to next level"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CheinColor.textPrimary.opacity(0.14))
                    Capsule()
                        .fill(LinearGradient(colors: [CheinColor.accent.opacity(0.7), CheinColor.accent], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * (filled || reduce ? ratio : 0))
                }
            }
            .frame(height: L01MeSize.expBar)
            // zz-en.js GLOSS: EXP → XP in English.
            Text(verbatim: (empty ? "0 / 100 " : "1,280 / 1,500 ") + (lang == .en ? "XP" : "EXP"))
                .font(.chein(.caption))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textSecondary)
            if !empty {
                week
                L01Text(CheinCopy(
                    zh: "🔥 连续探索 \(L01Fixtures.streak) 天 · 今天再走 1 站就能保持",
                    en: "🔥 \(L01Fixtures.streak)-day streak · walk 1 more stop today to keep it"
                ))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [CheinColor.accent.opacity(0.32), CheinColor.accent.opacity(0.14)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: CheinRadius.continuous(CheinRadius.card)
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text((empty
            ? CheinCopy(zh: "等级 1，0 经验，还没有开始探索", en: "Level 1, 0 XP, not started yet")
            : CheinCopy(
                zh: "等级 6，1280 / 1500 经验，连续探索 \(L01Fixtures.streak) 天",
                en: "Level 6, 1,280 of 1,500 XP, \(L01Fixtures.streak)-day streak"
            )
        ).text(lang)))
        .onAppear {
            guard !filled else { return }
            withAnimation(reduce ? nil : CheinMotion.push.delay(0.2)) { filled = true }
        }
    }

    private var week: some View {
        let marks = L01Week.marks(lang)
        return HStack(spacing: CheinRadius.xs * 0.75) {
            ForEach(marks.indices, id: \.self) { i in
                let on = i < min(7, L01Fixtures.streak)
                VStack(spacing: CheinRadius.xs / 2) {
                    Text(on ? "✓" : "")
                        .font(.chein(.caption, weight: .bold))
                        .cheinBarText()
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: L01MeSize.day, height: L01MeSize.day)
                        .background(on ? CheinColor.warning : CheinColor.textPrimary.opacity(0.1), in: Circle())
                    Text(marks[i])
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

#if DEBUG
#Preview("主页 · shell") {
    L01FrameShell(page: "me", state: "normal")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}
#endif

/// The system pull to refresh, only where the page reads the server.
private struct L01MeLiveRefresh: ViewModifier {
    let enabled: Bool
    let action: () async -> Void

    func body(content: Content) -> some View {
        if enabled {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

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
    /// How far the page has scrolled up, clamped to the avatar's 140 pt sink.
    @State private var sink: CGFloat = 0
    @State private var ticketTaps = 0
    @State private var backdropSheet = false
    /// zz-bg.js `P.data.userBg`: empty = the default profile-hero.jpg.
    @AppStorage(L01Pictures.bUserBgKey) private var ownBackdrop: String = ""

    private var empty: Bool { state == "empty" }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01RootChrome(title: CheinCopy(zh: "主页", en: "Profile")) {
                    L01IconButton(system: "gearshape", label: CheinCopy(zh: "设置", en: "Settings"), identifier: "me.settings") { session.open("settings") }
                        .background(.ultraThinMaterial, in: Circle())
                    if source == .preview {
                        L01IconButton(system: "qrcode", label: CheinCopy(zh: "我的二维码", en: "My QR code")) { session.presentSheet(.qr) }
                            .background(.ultraThinMaterial, in: Circle())
                    }
                }
                .padding(.bottom, CheinRadius.xs)
                if source.profileState(state) == "signed-out" {
                    L01TplStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                        detail: CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Sign in to Chein to sync your Tickets, clubs, and city stamps"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                    ) { session.open("login") }
                } else if state == "error" {
                    // State gap (create area): the profile request can fail; one forward action.
                    L01TplStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "主页没有加载出来，检查网络后重试", en: "Your profile didn't load. Check your connection and try again."),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { session.setState("me", "normal") }
                } else if let account = source.account {
                    Button { session.open("user-profile-self") } label: {
                        HStack(spacing: CheinRadius.s + 2) {
                            L01CurrentAvatar(size: L01MeSize.avatar)
                                .overlay(Circle().stroke(CheinColor.accent, lineWidth: 2))
                                .padding(CheinRadius.xs * 0.75)
                            L01Text(account.displayName)
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Image(systemName: "chevron.right").accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs * 0.75)
                    .padding(.bottom, CheinRadius.m)
                    L01MeGroup {
                        L01MeCell(title: CheinCopy(zh: "关注", en: "Following")) { session.open("follow-list") }
                        L01MeDivider()
                        L01MeCell(title: CheinCopy(zh: "粉丝", en: "Followers")) { session.open("follow-list", params: ["tab": "1"]) }
                        L01MeDivider()
                        L01MeCell(title: CheinCopy(zh: "扫一扫", en: "Scan code")) { session.open("scan-entry") }
                        L01MeDivider()
                        L01MeCell(title: CheinCopy(zh: "我的订单", en: "My orders")) { session.open("order-list") }
                        L01MeDivider()
                        L01MeCell(title: CheinCopy(zh: "我的票夹", en: "My tickets")) { session.open("ticket-wallet") }
                        L01MeDivider()
                        L01MeCell(title: CheinCopy(zh: "优惠券", en: "Coupons")) { session.open("coupon-wallet") }
                        L01MeDivider()
                        L01MeCell(title: CheinCopy(zh: "我的项目", en: "My projects")) { session.open("my-projects") }
                    }
                    .padding(.bottom, CheinSpace.rowHeight * 2)
                } else if state == "loading" {
                    L01TplSkeleton(kind: .profile)
                        .padding(.top, CheinSpace.side)
                } else {
                    header
                    stats
                    ticketButton
                    L01MeTabs(
                        titles: [
                            CheinCopy(zh: "我的", en: "Profile"),
                            CheinCopy(zh: "成就", en: "Achievements"),
                            CheinCopy(zh: "帖文", en: "Posts"),
                            CheinCopy(zh: "关于", en: "About")
                        ],
                        index: $session.meTab
                    )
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
        .background(alignment: .top) { L01BAmbient(picture: L01Pictures.bBackdrop(source == .preview ? ownBackdrop : "")) }
        .cheinSheet(isPresented: $backdropSheet, kind: .tall) {
            L01BUserBgSheet(shown: $backdropSheet)
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
    }

    // MARK: header

    private var header: some View {
        let p = sink / L01MeSize.sink
        return HStack(alignment: .center, spacing: CheinRadius.s + 2) {
            avatar
                .offset(y: reduce ? 0 : -sink * 0.55)
                .scaleEffect(reduce ? 1 : 1 - p * 0.75, anchor: .top)
                .opacity(reduce ? 1 : Double(max(0, 1 - p * 1.1)))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L01Text(L01Fixtures.meName)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(empty ? L01Fixtures.meLevelEmpty : L01Fixtures.meLevel)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
                    L01APin(style: .caption)
                    L01Text(empty
                        ? CheinCopy(zh: "上海 · 连续探索 0 天", en: "Shanghai · 0-day streak")
                        : CheinCopy(zh: "上海 · 连续探索 \(L01Fixtures.streak) 天", en: "Shanghai · \(L01Fixtures.streak)-day streak"))
                }
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs * 0.75)
        .padding(.bottom, CheinRadius.m)
    }

    private var avatar: some View {
        Button {
            session.menu = L01Menu(
                title: CheinCopy(zh: "主页", en: "Profile"),
                items: [
                    L01MenuItem(title: CheinCopy(zh: "编辑资料", en: "Edit profile")) { session.open("profile-edit") },
                    L01MenuItem(title: CheinCopy(zh: "更换主页背景", en: "Change profile background")) { backdropSheet = true }
                ]
            )
        } label: {
            CheinPicture(L01Pictures.meAvatar)
                .frame(width: L01MeSize.avatar, height: L01MeSize.avatar)
                .clipShape(Circle())
                .overlay(Circle().stroke(CheinColor.accent, lineWidth: 2))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "pencil")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinRadius.l - 2, height: CheinRadius.l - 2)
                        .background(.ultraThinMaterial, in: Circle())
                        .offset(x: CheinRadius.xs * 0.75, y: -CheinRadius.xs * 0.75)
                }
                .padding(CheinRadius.xs * 0.75)
                .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "头像", en: "Avatar").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "编辑资料或更换主页背景", en: "Edit your profile or change its background").text(lang)))
    }

    private var stats: some View {
        HStack(spacing: 0) {
            stat(empty ? 0 : L01Fixtures.following, CheinCopy(zh: "关注", en: "Following")) { session.open("follow-list") }
            // Prototype: a hairline between the two counts.
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.12))
                .frame(width: 0.5, height: CheinSpace.cta)
            stat(empty ? 0 : L01Fixtures.fans, CheinCopy(zh: "粉丝", en: "Followers")) { session.open("follow-list", params: ["tab": "1"]) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.m)
    }

    private func stat(_ value: Int, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs / 4) {
                Text("\(value)")
                    .font(.chein(.title2, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(label)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(value) \(label.text(lang))"))
        .accessibilityAddTraits(.isButton)
    }

    private var ticketButton: some View {
        Button {
            ticketTaps += 1
            session.open("ticket-wallet")
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "ticket.fill")
                    .accessibilityHidden(true)
                Text(CheinCopy(zh: "票夹", en: "Tickets").text(lang))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L01PressStyle(scale: 0.98))
        .cheinHaptic(.medium, trigger: ticketTaps)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.m)
    }

    // MARK: 我的

    @ViewBuilder
    private var mine: some View {
        if empty {
            L01TplStateBox(
                symbol: "ticket",
                title: CheinCopy(zh: "还没有订单和项目", en: "No orders or projects yet"),
                detail: CheinCopy(zh: "去发现一个感兴趣的主题吧", en: "Discover a theme you like"),
                actionTitle: CheinCopy(zh: "去逛逛", en: "Browse")
            ) { session.open("publish") }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                L01TplSectionHead(title: CheinCopy(zh: "我的订单", en: "My orders"), top: CheinSpace.titleToContent) {
                    session.open("order-list")
                }
                orderCard
                    .padding(.horizontal, CheinSpace.side)
                    .l01TplRise(0)
                L01TplSectionHead(title: CheinCopy(zh: "我的项目", en: "My projects"), linkTitle: CheinCopy(zh: "管理全部", en: "Manage all")) {
                    session.open("my-projects")
                }
                L01MeGroup {
                    L01MeCell(
                        title: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"),
                        sub: CheinCopy(zh: "8月1日 · 已发布", en: "Aug 1 · Published")
                    ) { session.open("project-detail") }
                    L01MeDivider()
                    L01MeCell(
                        symbol: "sparkles",
                        title: CheinCopy(zh: "视频悬赏", en: "Video bounty"),
                        sub: CheinCopy(zh: "参与城市影像征集", en: "Join the city video call-out")
                    ) { session.open("video-bounty") }
                }
                .l01TplRise(1)
            }
        }
    }

    private var orderCard: some View {
        L01Hold(make: { session.cardHoldMenu(page: "order-detail", params: ["id": "o1"]) }) {
            Button { session.consumeTap { session.open("order-detail", params: ["id": "o1"], fromCard: true) } } label: {
                ZStack(alignment: .bottomLeading) {
                    CheinPicture(L01Pictures.bOrderCover)
                    L01APictureBlur(picture: L01Pictures.bOrderCover)
                    LinearGradient(
                        stops: [
                            .init(color: Color.clear, location: 0.45),
                            .init(color: CheinColor.settingsGround.opacity(0.42), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .accessibilityHidden(true)
                    L01Text(CheinCopy(zh: "外滩夜行路线", en: "Bund Night Walk route"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.s)
                }
                .frame(width: L01MeSize.orderWidth, height: L01MeSize.orderHeight)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L01CardTap())
        }
    }

    // MARK: 成就

    private var achievements: some View {
        VStack(alignment: .leading, spacing: 0) {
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
            L01MeGroup {
                L01MeCell(
                    symbol: "point.bottomleft.forward.to.point.topright.scurvepath",
                    title: CheinCopy(zh: "本月足迹", en: "This month"),
                    sub: CheinCopy(zh: "23 km · 光顾 4 家独立小店 · 发现 12 个建筑年份", en: "23 km · 4 independent shops visited · 12 building years found")
                ) { session.open("impact-month") }
                L01MeDivider()
                L01MeCell(
                    symbol: "medal",
                    title: CheinCopy(zh: "城市点亮 12%", en: "City lit up 12%"),
                    sub: CheinCopy(zh: "上海 · 已点亮 38 个街区", en: "Shanghai · 38 blocks lit")
                ) { session.open("roam-passport") }
                L01MeDivider()
                L01MeCell(
                    symbol: "star",
                    title: CheinCopy(zh: "徽章墙", en: "Badge wall"),
                    sub: CheinCopy(zh: "已获得 6 枚", en: "Earned 6")
                ) { session.open("badges") }
                L01MeDivider()
                L01MeCell(
                    symbol: "sparkles",
                    title: CheinCopy(zh: "成长中心", en: "Growth"),
                    sub: CheinCopy(zh: "等级、经验与连续探索", en: "Level, XP, and streak")
                ) { session.open("growth") }
            }
            .padding(.top, CheinRadius.s)
            .l01TplRise(3)
        }
    }

    private var tiles: some View {
        HStack(alignment: .top, spacing: CheinRadius.s - 2) {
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
                en: "Pick a nearby theme route and stamp your first seal at the first stop. Seals, badges and postcards all go into your Collection."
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
            L01TplStateBox(
                symbol: "bubble.left.and.bubble.right",
                title: CheinCopy(zh: "还没有帖文和草稿", en: "No posts or drafts yet"),
                detail: CheinCopy(zh: "在帖文里发布后，会出现在这里", en: "Posts you publish will show up here")
            )
        } else {
            let published = minePosts
            VStack(alignment: .leading, spacing: 0) {
                L01TplSectionHead(title: CheinCopy(zh: "草稿", en: "Drafts"), count: "2", top: CheinSpace.titleToContent)
                L01MeGroup {
                    L01MeCell(
                        symbol: "pencil",
                        title: CheinCopy(zh: "外滩夜行 · 第三站的灯", en: "Bund Night Walk · the lights at stop 3"),
                        sub: CheinCopy(zh: "草稿 · 昨天 22:14 · 2 张图", en: "Draft · yesterday 22:14 · 2 photos")
                    ) { session.open("post-compose") }
                    L01MeDivider()
                    L01MeCell(
                        symbol: "pencil",
                        title: CheinCopy(zh: "周末胶片散步记录", en: "Weekend film walk notes"),
                        sub: CheinCopy(zh: "草稿 · 12月8日", en: "Draft · Dec 8")
                    ) { session.open("post-compose") }
                }
                .padding(.top, CheinRadius.xs)
                .l01TplRise(0)
                L01TplSectionHead(title: CheinCopy(zh: "已发布", en: "Published"), count: "\(published.count)", top: CheinSpace.titleToContent)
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
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L01MeGroup {
                L01MeCell(
                    title: CheinCopy(zh: "个人简介", en: "Bio"),
                    sub: CheinCopy(zh: "喜欢在城市里慢慢走的人。", en: "For people who like to wander the city slowly.")
                ) { session.open("profile-edit") }
                L01MeDivider()
                L01MeCell(title: CheinCopy(zh: "常驻城市", en: "Home city"), value: L01Fixtures.city) { session.open("city-picker") }
                L01MeDivider()
                L01MeCell(title: CheinCopy(zh: "加入城瘾", en: "Joined Chein"), value: CheinCopy(zh: "2026 年 8 月", en: "Aug 2026"), chevron: false)
            }
            .l01TplRise(0)
            if !empty {
                L01MeGroup {
                    L01MeCell(
                        symbol: "gift",
                        title: CheinCopy(zh: "邀请好友", en: "Invite friends"),
                        sub: CheinCopy(zh: "好友用你的玩家码注册，你们各得 200 积分", en: "Friends who sign up with your player code each get 200 points")
                    ) { session.presentSheet(.playerCode) }
                    L01MeDivider()
                    L01MeCell(
                        symbol: "square.and.arrow.up",
                        title: CheinCopy(zh: "分享我的主页", en: "Share my profile"),
                        sub: CheinCopy(zh: "生成主页卡片", en: "Create profile card")
                    ) { session.presentSheet(.shareProfile) }
                }
                .l01TplRise(1)
            }
        }
        .padding(.top, CheinRadius.s)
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
                L01Text(value)
                    .font(.chein(.title2, weight: .bold))
                    .monospacedDigit()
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
    @State private var filled = false

    private var ratio: CGFloat {
        empty ? 0 : CGFloat(L01Fixtures.exp) / CGFloat(max(L01Fixtures.expNext, 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s - 2) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                L01Text(empty ? L01Fixtures.meLevelEmpty : L01Fixtures.meLevel)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinRadius.xs)
                L01Text(empty
                    ? CheinCopy(zh: "再 100 经验升级", en: "100 XP to next level")
                    : CheinCopy(zh: "再 \(L01Fixtures.expNext - L01Fixtures.exp) 经验升级", en: "\(L01Fixtures.expNext - L01Fixtures.exp) XP to next level"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.trailing)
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
        let marks = lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"]
        return HStack(spacing: CheinRadius.xs * 0.75) {
            ForEach(marks.indices, id: \.self) { i in
                let on = i < min(7, L01Fixtures.streak)
                VStack(spacing: CheinRadius.xs / 2) {
                    Text(on ? "✓" : "")
                        .font(.chein(.caption, weight: .bold))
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

import CheinDesign
import Combine
import SwiftUI

struct MeRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var empty: Bool { state == "empty" }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01RootChrome(title: CheinCopy(zh: "主页", en: "Profile")) {
                    L01IconButton(system: "gearshape", label: CheinCopy(zh: "设置", en: "Settings")) { session.open("settings") }
                    L01IconButton(system: "qrcode", label: CheinCopy(zh: "我的二维码", en: "My QR code")) { session.presentSheet(.qr) }
                }
                if state == "signed-out" {
                    L01SignedOut()
                } else if state == "loading" {
                    L01Skeleton(rows: 6)
                } else {
                    profile
                    Button { session.open("ticket-wallet") } label: {
                        HStack(spacing: CheinSpace.cardGap) {
                            Image(systemName: "ticket")
                            Text(CheinCopy(zh: "票夹", en: "Tickets").text(lang))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L01PressStyle())
                    .padding(.horizontal, CheinSpace.side)
                    L01WideTabs(
                        titles: [
                            CheinCopy(zh: "我的", en: "Profile"),
                            CheinCopy(zh: "成就", en: "Achievements"),
                            CheinCopy(zh: "帖文", en: "Posts"),
                            CheinCopy(zh: "关于", en: "About")
                        ],
                        index: $session.meTab
                    )
                    switch session.meTab {
                    case 1: achievements
                    case 2: posts
                    case 3: about
                    default: mine
                    }
                }
            }
        }
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                Button {
                    session.menu = L01Menu(
                        title: CheinCopy(zh: "主页", en: "Profile"),
                        items: [
                            L01MenuItem(title: CheinCopy(zh: "编辑资料", en: "Edit profile")) { session.open("profile-edit") },
                            L01MenuItem(title: CheinCopy(zh: "更换主页背景", en: "Change profile background")) { session.presentSheet(.userBg) }
                        ]
                    )
                } label: {
                    Image(systemName: "person.fill")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(CheinColor.surface, in: Circle())
                        .overlay(Circle().stroke(CheinColor.accent, lineWidth: 2))
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "pencil")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                }
                .buttonStyle(L01PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "头像", en: "Avatar").text(lang)))
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(L01Fixtures.meName).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(empty ? L01Fixtures.meLevelEmpty : L01Fixtures.meLevel)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    L01Text(CheinCopy(
                        zh: empty ? "上海 · 连续探索 0 天" : "上海 · 连续探索 5 天",
                        en: empty ? "Shanghai · Streak 0 days" : "Shanghai · 5-day streak"
                    ))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            HStack {
                stat(empty ? "0" : "\(L01Fixtures.following)", CheinCopy(zh: "关注", en: "Following")) { session.open("follow-list") }
                stat(empty ? "0" : "\(L01Fixtures.fans)", CheinCopy(zh: "粉丝", en: "Followers")) { session.open("follow-list") }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func stat(_ value: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(label).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
    }

    private var mine: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if empty {
                L01Empty(
                    title: CheinCopy(zh: "还没有订单和项目", en: "No orders or projects yet"),
                    detail: CheinCopy(zh: "去发现一个感兴趣的主题吧", en: "Discover a theme you like"),
                    actionTitle: CheinCopy(zh: "去逛逛", en: "Browse")
                ) { session.open("publish") }
            } else {
                HStack {
                    L01Text(CheinCopy(zh: "我的订单", en: "My orders"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer(minLength: CheinSpace.side)
                    Button { session.open("order-list") } label: {
                        Image(systemName: "chevron.right")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L01PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "我的订单", en: "My orders").text(lang)))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.sectionTop)
                L01Hold(make: { session.cardHoldMenu(page: "order-detail") }) {
                Button { session.consumeTap { session.open("order-detail", fromCard: true) } } label: {
                    L01Text(CheinCopy(zh: "外滩夜行路线", en: "Bund Night Walk route"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .padding(CheinSpace.side)
                        .frame(width: CheinSpace.rowHeight * 4 - CheinSpace.side, height: CheinSpace.rowHeight * 2 + CheinSpace.side, alignment: .bottomLeading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L01PressStyle())
                .padding(.horizontal, CheinSpace.side)
                }
                L01SectionHead(title: CheinCopy(zh: "我的项目", en: "My projects"), actionTitle: CheinCopy(zh: "管理全部", en: "Manage all")) {
                    session.open("my-projects")
                }
                L01LinkRow(title: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), subtitle: CheinCopy(zh: "8月1日 · 已发布", en: "Aug 1 · Published")) { session.open("project-detail") }
                L01LinkRow(title: CheinCopy(zh: "视频悬赏", en: "Video bounty"), subtitle: CheinCopy(zh: "参与城市影像征集", en: "Join the city video call-out")) { session.open("video-bounty") }
            }
        }
    }

    private var achievements: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            levelCard
            if empty {
                HStack(spacing: CheinSpace.cardGap) {
                    tile(CheinCopy(zh: "积分", en: "pts"), "0", CheinCopy(zh: "完成第一站得 20", en: "+20 for your first stop"), a11y: CheinCopy(zh: "积分 0", en: "0 points")) { session.open("points-history") }
                    tile(CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"), CheinCopy(zh: "未上榜", en: "Not ranked").text(lang), CheinCopy(zh: "走完一站就上榜", en: "Finish one stop to get ranked").text(lang), a11y: CheinCopy(zh: "还没有上榜", en: "Not ranked yet")) { session.open("leaderboard") }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Empty(
                    title: CheinCopy(zh: "开始第一次漫游", en: "Start your first roam"),
                    detail: CheinCopy(zh: "选一条附近的主题路线，走到第一站盖下你的第一枚印章。印章、徽章和明信片都会收进收集册。", en: "Pick a nearby theme route and stamp your first seal at the first stop. Seals, badges and postcards all go into your Collection."),
                    actionTitle: CheinCopy(zh: "开始第一次漫游", en: "Start your first roam")
                ) { session.open("play-hub") }
            } else {
                HStack(spacing: CheinSpace.cardGap) {
                    tile(CheinCopy(zh: "积分", en: "pts"), "2,860", CheinCopy(zh: "本周 +180", en: "+180 this week"), a11y: CheinCopy(zh: "积分 2860", en: "pts 2860")) { session.open("points-history") }
                    tile(CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"), CheinCopy(zh: "第 2 名", en: "2nd place").text(lang), CheinCopy(zh: "比上周 ↑ 3", en: "Up 3 from last week").text(lang), a11y: CheinCopy(zh: "总榜第 2 名", en: "Leaderboard rank 2 名")) { session.open("leaderboard") }
                }
                .padding(.horizontal, CheinSpace.side)
                L01SectionHead(title: CheinCopy(zh: "收集册", en: "Collection"), actionTitle: CheinCopy(zh: "全部", en: "All")) {
                    session.open("collection-book")
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        deck(CheinCopy(zh: "印章", en: "Stamps"), CheinCopy(zh: "18 枚", en: "18"), spoken: CheinCopy(zh: "印章，18 枚", en: "Stamps, 18"))
                        deck(CheinCopy(zh: "徽章", en: "Badges"), CheinCopy(zh: "6 枚", en: "6"), spoken: CheinCopy(zh: "徽章，6 枚", en: "Badges, 6"))
                        deck(CheinCopy(zh: "明信片", en: "Postcards"), CheinCopy(zh: "9 张", en: "9"), spoken: CheinCopy(zh: "明信片，9 张", en: "Postcards, 9"))
                        deck(CheinCopy(zh: "角色卡", en: "Role card"), CheinCopy(zh: "4 张", en: "4"), spoken: CheinCopy(zh: "角色卡，4 张", en: "Role card, 4"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            L01LinkRow(title: CheinCopy(zh: "本月足迹", en: "This month"), subtitle: CheinCopy(zh: "23 km · 光顾 4 家独立小店 · 发现 12 个建筑年份", en: "23 km· 光顾 4 shops独立 Small shop· 发现 12 Building years")) { session.open("impact-month") }
            L01LinkRow(title: CheinCopy(zh: "城市点亮 12%", en: "City lit up 12%"), subtitle: CheinCopy(zh: "上海 · 已点亮 38 个街区", en: "Shanghai · 38 blocks lit")) { session.open("roam-passport") }
            L01LinkRow(title: CheinCopy(zh: "徽章墙", en: "Badge wall"), subtitle: CheinCopy(zh: "已获得 6 枚", en: "Earned 6")) { session.open("badges") }
            L01LinkRow(title: CheinCopy(zh: "成长中心", en: "Growth"), subtitle: CheinCopy(zh: "等级、经验与连续探索", en: "Level, XP, and streak")) { session.open("growth") }
        }
    }

    private var levelCard: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L01Text(empty ? L01Fixtures.meLevelEmpty : L01Fixtures.meLevel)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                L01Text(empty
                    ? CheinCopy(zh: "再 100 经验升级", en: "100 XP to next level")
                    : CheinCopy(zh: "再 220 经验升级", en: "220 XP to next level"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CheinColor.secondaryFill)
                    Capsule().fill(CheinColor.accent).frame(width: geo.size.width * (empty ? 0 : CGFloat(L01Fixtures.exp) / CGFloat(L01Fixtures.expNext)))
                }
            }
            .frame(height: CheinRadius.s)
            Text(empty ? "0 / 100 EXP" : "1,280 / 1,500 EXP")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            if !empty { week }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text((empty
            ? CheinCopy(zh: "等级 1，0 经验，还没有开始探索", en: "Level 1, 0 XP, not started yet")
            : CheinCopy(zh: "等级 6，1280 / 1500 经验，连续探索 5 天", en: "Level 6, 1280 / 1500 XP, streak explore 5 days")
        ).text(lang)))
    }

    private var week: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.cardGap) {
                let marks = lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"]
                ForEach(marks.indices, id: \.self) { i in
                    VStack(spacing: CheinRadius.xs) {
                        Text(i < L01Fixtures.streak ? "✓" : "")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinRadius.l, height: CheinRadius.l)
                            .background(i < L01Fixtures.streak ? CheinColor.warning : CheinColor.secondaryFill, in: Circle())
                        Text(marks[i])
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text(i < L01Fixtures.streak
                        ? CheinCopy(zh: "已探索", en: "Explored").text(lang)
                        : CheinCopy(zh: "未探索", en: "Not explored").text(lang)))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "本周已探索 5 天", en: "Explored this week 5 days").text(lang)))
            L01Text(CheinCopy(zh: "🔥 连续探索 5 天 · 今天再走 1 站就能保持", en: "🔥 5-day streak · walk 1 more stop today to keep it"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
        }
    }

    private func tile(_ title: CheinCopy, _ value: String, _ note: CheinCopy, a11y: CheinCopy? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                L01Text(note).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text((a11y ?? title).text(lang)))
    }

    private func tile(_ title: CheinCopy, _ value: String, _ note: String, a11y: CheinCopy? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                Text(note).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text((a11y ?? title).text(lang)))
    }

    private func deck(_ title: CheinCopy, _ count: CheinCopy, spoken: CheinCopy) -> some View {
        Button { session.open("collection-book") } label: {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ZStack {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.secondaryFill)
                        .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                        .rotationEffect(.degrees(-7))
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                        .rotationEffect(.degrees(5))
                }
                .frame(height: CheinSpace.rowHeight * 2)
                L01Text(title).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(count).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(spoken.text(lang)))
    }

    private func countHead(_ title: CheinCopy, _ count: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L01Text(title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            Text(count).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var minePosts: [L01Fixtures.FeedCard] {
        ["p1", "p2", "th-a"].compactMap { id in L01Fixtures.feed.first { $0.id == id } }.map { card in
            L01Fixtures.FeedCard(id: "me-\(card.id)", name: L01Fixtures.meName, follow: nil, topic: card.topic, when: card.when, body: card.body, likes: card.likes, comments: card.comments, reposts: card.reposts, shares: card.shares, verified: false, photos: card.photos, play: nil, mine: true)
        }
    }

    private var posts: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if empty {
                L01Empty(
                    title: CheinCopy(zh: "还没有帖文和草稿", en: "No posts or drafts yet"),
                    detail: CheinCopy(zh: "在帖文里发布后，会出现在这里", en: "Posts you publish will show up here")
                )
            } else {
                countHead(CheinCopy(zh: "草稿", en: "Drafts"), "2")
                L01LinkRow(title: CheinCopy(zh: "外滩夜行 · 第三站的灯", en: "Bund Night Walk · the lights at stop 3"), subtitle: CheinCopy(zh: "草稿 · 昨天 22:14 · 2 张图", en: "Draft · yesterday 22:14 · 2 photos")) { session.open("post-compose") }
                L01LinkRow(title: CheinCopy(zh: "周末胶片散步记录", en: "Weekend film walk notes"), subtitle: CheinCopy(zh: "草稿 · 12月8日", en: "Draft · Dec 8")) { session.open("post-compose") }
                countHead(CheinCopy(zh: "已发布", en: "Published"), "3")
                ForEach(minePosts) { card in
                    L01ThreadCard(card: card)
                }
            }
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01LinkRow(title: CheinCopy(zh: "个人简介", en: "Bio"), subtitle: CheinCopy(zh: "喜欢在城市里慢慢走的人。", en: "For people who like to wander the city slowly.")) { session.open("profile-edit") }
            L01LinkRow(title: CheinCopy(zh: "常驻城市", en: "Home city"), value: L01Fixtures.city) { session.open("city-picker") }
            CheinRow(CheinCopy(zh: "加入城瘾", en: "Join Chein").text(lang), value: CheinCopy(zh: "2026 年 8 月", en: "Aug 2026").text(lang))
            if !empty {
                L01LinkRow(title: CheinCopy(zh: "邀请好友", en: "Invite friends"), subtitle: CheinCopy(zh: "好友用你的玩家码注册，你们各得 200 积分", en: "Friends who sign up with your player code each get 200 points")) { session.presentSheet(.playerCode) }
                L01LinkRow(title: CheinCopy(zh: "分享我的主页", en: "Share my profile"), subtitle: CheinCopy(zh: "生成主页卡片", en: "Create profile card")) { session.presentSheet(.shareProfile) }
            }
        }
    }
}


struct MePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var empty: Bool { state == "empty" }
    @StateObject private var deck = L01Deck()
    @State private var likedPosts = Set<Int>()
    @State private var repostedPosts = Set<Int>()

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01IconButton(system: "gearshape", label: CheinCopy(zh: "设置", en: "Settings")) { session.open(CheinLink.to("settings")) }
                    Spacer()
                    L01Text(CheinCopy(zh: "主页", en: "Profile"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "qrcode", label: CheinCopy(zh: "我的二维码", en: "My QR code")) { deck.present(meSheetBody(.qr)) }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "signed-out" {
                    L01SignedOut()
                } else if state == "loading" {
                    L01Skeleton(rows: 6)
                } else {
                    profile
                    L01Button(title: CheinCopy(zh: "票夹", en: "Tickets")) { session.open(CheinLink.to("ticket-wallet")) }
                        .padding(.horizontal, CheinSpace.side)
                    L01Segments(
                        titles: [
                            CheinCopy(zh: "我的", en: "Profile"),
                            CheinCopy(zh: "成就", en: "Achievements"),
                            CheinCopy(zh: "帖文", en: "Posts"),
                            CheinCopy(zh: "关于", en: "About")
                        ],
                        index: $session.meTab
                    )
                    switch session.meTab {
                    case 1: achievements
                    case 2: posts
                    case 3: about
                    default: mine
                    }
                }
            }
        }
        .overlay { L01DeckHost(deck: deck) }
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Button { session.open(CheinLink.to("profile-edit")) } label: {
                Image(systemName: "person.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: Circle())
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "pencil")
                            .font(.chein(.caption, weight: .bold))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
            }
            .buttonStyle(L01RootMinePressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "头像", en: "Avatar").text(lang)))
            VStack(alignment: .leading, spacing: 0) {
                L01Text(L01Fixtures.meName).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(empty ? CheinCopy(zh: "Lv.1 新手探索者", en: "Lv.1 New Explorer") : L01Fixtures.meLevel)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                L01Text(CheinCopy(
                    zh: "上海 · 连续探索 \(empty ? 0 : 5) 天",
                    en: "Shanghai · \(empty ? 0 : 5)-day streak"
                ))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            }
            Spacer(minLength: CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
        HStack {
            stat(empty ? "0" : "12", CheinCopy(zh: "关注", en: "Following")) { session.open(CheinLink.to("follow-list")) }
            stat(empty ? "0" : "34", CheinCopy(zh: "粉丝", en: "Followers")) { session.open(CheinLink.to("follow-list")) }
        }
        .padding(.horizontal, CheinSpace.side)
        }
    }

    private func stat(_ value: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(label).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private var mine: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if empty {
                L01Empty(
                    title: CheinCopy(zh: "还没有订单和项目", en: "No orders or projects yet"),
                    detail: CheinCopy(zh: "去发现一个感兴趣的主题吧", en: "Discover a theme you like"),
                    actionTitle: CheinCopy(zh: "去逛逛", en: "Browse")
                ) { session.open(CheinLink.to("template")) }
            } else {
                L01SectionHead(title: CheinCopy(zh: "我的订单", en: "My orders")) { session.open(CheinLink.to("order-list")) }
                Button { session.open(CheinLink.to("order-detail")) } label: {
                    L01Text(CheinCopy(zh: "外滩夜行路线", en: "Bund Night Walk route"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .bottomLeading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L01RootMinePressStyle())
                .padding(.horizontal, CheinSpace.side)
                L01SectionHead(title: CheinCopy(zh: "我的项目", en: "My projects"), actionTitle: CheinCopy(zh: "管理全部", en: "Manage all")) {
                    session.open(CheinLink.to("my-projects"))
                }
                L01LinkRow(title: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), subtitle: CheinCopy(zh: "8月1日 · 已发布", en: "Aug 1 · Published")) { session.open(CheinLink.to("project-detail")) }
                L01LinkRow(title: CheinCopy(zh: "视频悬赏", en: "Video bounty"), subtitle: CheinCopy(zh: "参与城市影像征集", en: "Join the city video call-out")) { session.open(CheinLink.to("video-bounty")) }
            }
        }
    }

    private var achievements: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Card {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(empty ? CheinCopy(zh: "Lv.1 新手探索者", en: "Lv.1 New Explorer") : L01Fixtures.meLevel)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(empty
                        ? CheinCopy(zh: "再 100 经验升级", en: "100 XP to next level")
                        : CheinCopy(zh: "再 220 经验升级", en: "220 XP to next level"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CheinColor.secondaryFill)
                            Capsule().fill(CheinColor.accent).frame(width: geo.size.width * (empty ? 0 : 1280.0 / 1500.0))
                        }
                    }
                    .frame(height: CheinRadius.s)
                    L01Text(empty ? CheinCopy(zh: "0 / 100 EXP", en: "0 / 100 XP") : CheinCopy(zh: "1,280 / 1,500 EXP", en: "1,280 / 1,500 XP"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                    if !empty {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(Array(["一", "二", "三", "四", "五", "六", "日"].enumerated()), id: \.offset) { i, day in
                                let on = i < 5
                                VStack(spacing: CheinRadius.xs) {
                                    Text(on ? "✓" : "")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                        .background(on ? CheinColor.warning : CheinColor.secondaryFill, in: Circle())
                                    Text(lang == .en ? ["M", "T", "W", "T", "F", "S", "S"][i] : day)
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textTertiary)
                                }
                                .frame(maxWidth: .infinity)
                                .accessibilityLabel(Text(CheinCopy(zh: on ? "已探索" : "未探索", en: on ? "Explored" : "Not explored").text(lang)))
                            }
                        }
                        HStack(spacing: CheinSpace.cardGap) {
                            Image(systemName: "flame")
                                .font(.chein(.caption))
                                .accessibilityHidden(true)
                            L01Text(CheinCopy(zh: "连续探索 5 天 · 今天再走 1 站就能保持", en: "5-day streak · walk 1 more stop today to keep it"))
                                .font(.chein(.caption))
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text(CheinCopy(zh: "本周已探索 5 天", en: "Explored 5 days this week").text(lang)))
                    }
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                if empty {
                    tile(CheinCopy(zh: "积分", en: "pts"), "0", CheinCopy(zh: "完成第一站得 20", en: "+20 for your first stop")) { session.open(CheinLink.to("points-history")) }
                        .accessibilityLabel(Text(CheinCopy(zh: "积分 0", en: "0 points").text(lang)))
                    tile(CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"), CheinCopy(zh: "未上榜", en: "Not ranked").text(lang), CheinCopy(zh: "走完一站就上榜", en: "Finish one stop to get ranked").text(lang)) { session.open(CheinLink.to("leaderboard")) }
                        .accessibilityLabel(Text(CheinCopy(zh: "还没有上榜", en: "Not ranked yet").text(lang)))
                } else {
                    tile(CheinCopy(zh: "积分", en: "pts"), "2,860", CheinCopy(zh: "本周 +180", en: "+180 this week")) { session.open(CheinLink.to("points-history")) }
                    tile(CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"), CheinCopy(zh: "第 2 名", en: "2nd place").text(lang), CheinCopy(zh: "比上周 ↑ 3", en: "Up 3 from last week").text(lang)) { session.open(CheinLink.to("leaderboard")) }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            if empty {
                L01Empty(
                    title: CheinCopy(zh: "开始第一次漫游", en: "Start your first roam"),
                    detail: CheinCopy(zh: "选一条附近的主题路线，走到第一站盖下你的第一枚印章。印章、徽章和明信片都会收进收集册。", en: "Pick a nearby theme route and stamp your first seal at the first stop. Seals, badges and postcards all go into your Collection."),
                    actionTitle: CheinCopy(zh: "开始第一次漫游", en: "Start your first roam")
                ) { session.open(CheinLink.to("play-hub")) }
            } else {
                L01SectionHead(title: CheinCopy(zh: "收集册", en: "Collection"), actionTitle: CheinCopy(zh: "全部", en: "All")) {
                    session.open(CheinLink.to("collection-book"))
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        deck(CheinCopy(zh: "印章", en: "Stamps"), CheinCopy(zh: "18 枚", en: "18"))
                        deck(CheinCopy(zh: "徽章", en: "Badges"), CheinCopy(zh: "6 枚", en: "6"))
                        deck(CheinCopy(zh: "明信片", en: "Postcards"), CheinCopy(zh: "9 张", en: "9"))
                        deck(CheinCopy(zh: "角色卡", en: "Role card"), CheinCopy(zh: "4 张", en: "4"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            L01LinkRow(title: CheinCopy(zh: "本月足迹", en: "This month"), subtitle: CheinCopy(zh: "23 km · 光顾 4 家独立小店 · 发现 12 个建筑年份", en: "23 km · 4 independent shops · 12 building years")) { session.open(CheinLink.to("impact-month")) }
            L01LinkRow(title: CheinCopy(zh: "城市点亮 12%", en: "City lit up 12%"), subtitle: CheinCopy(zh: "上海 · 已点亮 38 个街区", en: "Shanghai · 38 blocks lit")) { session.open(CheinLink.to("roam-passport")) }
            L01LinkRow(title: CheinCopy(zh: "徽章墙", en: "Badge wall"), subtitle: CheinCopy(zh: "已获得 6 枚", en: "Earned 6")) { session.open(CheinLink.to("badges")) }
            L01LinkRow(title: CheinCopy(zh: "成长中心", en: "Growth"), subtitle: CheinCopy(zh: "等级、经验与连续探索", en: "Level, XP, and streak")) { session.open(CheinLink.to("growth")) }
        }
    }

    private func tile(_ title: CheinCopy, _ value: String, _ note: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(note).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private func tile(_ title: CheinCopy, _ value: String, _ note: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                Text(note).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private func deck(_ title: CheinCopy, _ count: CheinCopy) -> some View {
        Button { session.open(CheinLink.to("collection-book")) } label: {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ZStack {
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .fill(CheinColor.secondaryFill)
                        .rotationEffect(.degrees(-7))
                        .offset(x: -6, y: 4)
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .fill(CheinColor.surface)
                        .rotationEffect(.degrees(5))
                        .offset(x: 6, y: 2)
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .fill(CheinColor.secondaryFill)
                        .overlay(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).stroke(CheinColor.textPrimary.opacity(0.4), lineWidth: 1))
                }
                .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                L01Text(title).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(count).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private var posts: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if empty {
                L01Empty(
                    title: CheinCopy(zh: "还没有帖文和草稿", en: "No posts or drafts yet"),
                    detail: CheinCopy(zh: "在帖文里发布后，会出现在这里", en: "Posts you publish will show up here")
                )
            } else {
                counted(CheinCopy(zh: "草稿", en: "Drafts"), "2")
                L01LinkRow(title: CheinCopy(zh: "外滩夜行 · 第三站的灯", en: "Bund Night Walk · the lights at stop 3"), subtitle: CheinCopy(zh: "草稿 · 昨天 22:14 · 2 张图", en: "Draft · yesterday 22:14 · 2 photos")) { session.open(CheinLink.to("post-compose")) }
                L01LinkRow(title: CheinCopy(zh: "周末胶片散步记录", en: "Weekend film walk notes"), subtitle: CheinCopy(zh: "草稿 · 12月8日", en: "Draft · Dec 8")) { session.open(CheinLink.to("post-compose")) }
                counted(CheinCopy(zh: "已发布", en: "Published"), "\(published.count)")
                ForEach(published.indices, id: \.self) { index in
                    let post = published[index]
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        CheinThreadPost(
                            name: post.name.text(lang),
                            body: post.body.text(lang),
                            meta: post.meta.text(lang)
                        )
                        .padding(.horizontal, CheinSpace.side)
                        .onTapGesture { session.open(CheinLink.to("post-detail")) }
                        postActions(index, post)
                    }
                }
            }
        }
    }

    /// The me tab rewrites the first three threads to the signed-in player when fewer than two posts are theirs.
    private var published: [MinePost] {
        [
            MinePost(
                name: CheinCopy(zh: "探索者", en: "Explorer"),
                meta: CheinCopy(zh: "外滩夜行俱乐部 · 2小时", en: "Bund Night Walk Club · 2 h"),
                body: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."),
                likes: 23, comments: 5, reposts: 4, shares: 3
            ),
            MinePost(
                name: CheinCopy(zh: "探索者", en: "Explorer"),
                meta: CheinCopy(zh: "苏州河摄影社 · 昨天", en: "Suzhou Creek Photo Club · Yesterday"),
                body: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."),
                likes: 41, comments: 9, reposts: 7, shares: 5
            ),
            MinePost(
                name: CheinCopy(zh: "探索者", en: "Explorer"),
                meta: CheinCopy(zh: "城市夜行 · 23小时", en: "City night walk · 23 h"),
                body: CheinCopy(zh: "外滩夜行本周更新：第 3 站换到老码头，夜里江面的灯最好看。你还记得第一次走这条线是哪天吗？", en: "Bund Night Walk update this week: stop 3 moves to Old Dock, where the river lights look best at night. Remember what day you first walked this route?"),
                likes: 2935, comments: 50, reposts: 136, shares: 476
            )
        ]
    }

    private func counted(_ title: CheinCopy, _ count: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(count)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01LinkRow(title: CheinCopy(zh: "个人简介", en: "Bio"), subtitle: CheinCopy(zh: "喜欢在城市里慢慢走的人。", en: "For people who like to wander the city slowly.")) { session.open(CheinLink.to("profile-edit")) }
            L01LinkRow(title: CheinCopy(zh: "常驻城市", en: "Home city"), value: L01Fixtures.city) { session.open(CheinLink.to("city-picker")) }
            CheinRow(CheinCopy(zh: "加入城瘾", en: "Join Chein").text(lang), value: CheinCopy(zh: "2026 年 8 月", en: "August 2026").text(lang))
            if !empty {
                L01LinkRow(title: CheinCopy(zh: "邀请好友", en: "Invite friends"), subtitle: CheinCopy(zh: "好友用你的玩家码注册，你们各得 200 积分", en: "Friends who sign up with your player code each get 200 points")) { deck.present(meSheetBody(.player)) }
                L01LinkRow(title: CheinCopy(zh: "分享我的主页", en: "Share my profile"), subtitle: CheinCopy(zh: "生成主页卡片", en: "Create profile card")) { deck.present(meSheetBody(.profile)) }
            }
        }
    }

    private func postActions(_ index: Int, _ post: MinePost) -> some View {
        let liked = likedPosts.contains(index)
        let reposted = repostedPosts.contains(index)
        return HStack(spacing: CheinSpace.cardGap) {
            postAct(CheinCopy(zh: "赞", en: "Like"), count: post.likes + (liked ? 1 : 0), on: liked) {
                if liked { likedPosts.remove(index) } else { likedPosts.insert(index) }
            }
            postAct(CheinCopy(zh: "回复", en: "Reply"), count: post.comments, on: false) {
                session.open(CheinLink.to("post-detail"))
            }
            postAct(CheinCopy(zh: "转发", en: "Repost"), count: post.reposts + (reposted ? 1 : 0), on: reposted) {
                if reposted {
                    repostedPosts.remove(index)
                    session.toast(CheinCopy(zh: "已取消转发", en: "Repost canceled"))
                } else {
                    repostedPosts.insert(index)
                    deck.menu = L01Menu(items: [
                        L01MenuItem(title: CheinCopy(zh: "转发", en: "Repost")) {
                            session.toast(CheinCopy(zh: "已转发", en: "Reposted"))
                        },
                        L01MenuItem(title: CheinCopy(zh: "引用", en: "Quote")) {
                            session.open(CheinLink.to("post-compose"))
                        }
                    ])
                }
            }
            postAct(CheinCopy(zh: "分享", en: "Share"), count: post.shares, on: false) { deck.present(meSheetBody(.share)) }
            postAct(CheinCopy(zh: "更多", en: "More"), count: nil, on: false) {
                deck.menu = L01Menu(items: [
                    L01MenuItem(title: CheinCopy(zh: "保存", en: "Save")) { session.toast(CheinCopy(zh: "已保存", en: "Saved")) },
                    L01MenuItem(title: CheinCopy(zh: "复制链接", en: "Copy link")) { session.toast(CheinCopy(zh: "链接已复制", en: "Link copied")) },
                    L01MenuItem(title: CheinCopy(zh: "不感兴趣", en: "Not interested")) { session.toast(CheinCopy(zh: "将减少此类内容", en: "You'll see less of this")) },
                    L01MenuItem(title: CheinCopy(zh: "屏蔽", en: "Block")) { session.toast(CheinCopy(zh: "已屏蔽", en: "Blocked")) },
                    L01MenuItem(title: CheinCopy(zh: "举报", en: "Report"), destructive: true) { session.open(CheinLink.to("report")) }
                ])
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func postAct(_ title: CheinCopy, count: Int?, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                L01Text(title)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                if let count {
                    Text("\(count)")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01RootMinePressStyle())
        .accessibilityLabel(Text(title.text(lang)))
    }

    @ViewBuilder
    private func meSheetBody(_ which: MeSheet) -> some View {
        VStack(spacing: CheinSpace.side) {
            switch which {
            case .qr:
                L01Text(CheinCopy(zh: "我的城瘾码", en: "My Chein code"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Image(systemName: "qrcode")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                    .accessibilityLabel(Text(CheinCopy(zh: "城瘾二维码", en: "Chein QR code").text(lang)))
                L01Text(CheinCopy(zh: "让朋友扫一扫，加你为好友", en: "Let a friend scan to add you"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                L01Button(title: CheinCopy(zh: "保存图片", en: "Save image"), haptic: .success) {
                    session.toast(CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
                    deck.closeTop()
                }
            case .player:
                L01Text(CheinCopy(zh: "我的玩家码", en: "My player code"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Image(systemName: "qrcode")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                    .accessibilityLabel(Text(CheinCopy(zh: "玩家二维码", en: "Player QR code").text(lang)))
                Text(L01Fixtures.playerCode)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "好友扫码或输入玩家码注册，你们各得 200 积分。已邀请 3 人。", en: "Friends who sign up by scanning your code or entering your player code each get 200 points. 3 invited."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                L01Button(title: CheinCopy(zh: "复制玩家码", en: "Copy player code"), kind: .secondary, haptic: .success) {
                    session.toast(CheinCopy(zh: "玩家码已复制", en: "Player code copied"))
                }
                L01Button(title: CheinCopy(zh: "发给好友", en: "Send to friends")) { deck.present(meSheetBody(.share)) }
            case .profile:
                L01Text(CheinCopy(zh: "分享我的主页", en: "Share my profile"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L01Text(L01Fixtures.meName).font(.chein(.title3, weight: .bold))
                    L01Text(CheinCopy(zh: "Lv.6 城市探索者 · 上海", en: "Lv.6 City Explorer · Shanghai"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: CheinSpace.side) {
                        profileStat("18", CheinCopy(zh: "印章", en: "Stamps"))
                        profileStat("12.9%", CheinCopy(zh: "城市点亮", en: "City lit"))
                        profileStat("42.6", CheinCopy(zh: "公里", en: "km"))
                    }
                    L01Text(CheinCopy(zh: "\(L01Fixtures.playerCode) · 城瘾 CHEIN", en: "\(L01Fixtures.playerCode) · CHEIN"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(CheinCopy(zh: "主页分享卡片", en: "Profile share card").text(lang)))
                L01Button(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary, haptic: .success) {
                    session.toast(CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
                }
                L01Button(title: CheinCopy(zh: "分享", en: "Share")) { deck.present(meSheetBody(.share)) }
            case .share:
                L01Text(CheinCopy(zh: "分享", en: "Share"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                shareTargets
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .cheinGround(.content)
    }

    private var shareTargets: some View {
        let items: [(CheinCopy, CheinCopy, String)] = [
            (CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"), "bubble.left"),
            (CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments"), "sparkles"),
            (CheinCopy(zh: "复制链接", en: "Copy link"), CheinCopy(zh: "已复制链接", en: "Link copied"), "link"),
            (CheinCopy(zh: "生成海报", en: "Create poster"), CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Long-press to save"), "photo"),
            (CheinCopy(zh: "保存图片", en: "Save image"), CheinCopy(zh: "已保存到相册", en: "Saved to Photos"), "square.and.arrow.down")
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                ForEach(items.indices, id: \.self) { i in
                    Button {
                        session.toast(items[i].1)
                        deck.closeTop()
                    } label: {
                        VStack(spacing: CheinSpace.cardGap) {
                            Image(systemName: items[i].2)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                            Text(items[i].0.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L01RootMinePressStyle())
                }
            }
        }
    }

    private func profileStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum MeSheet: String, Identifiable {
    case qr, player, profile, share
    var id: String { rawValue }
}

private struct MinePost {
    let name: CheinCopy
    let meta: CheinCopy
    let body: CheinCopy
    let likes: Int
    let comments: Int
    let reposts: Int
    let shares: Int
}



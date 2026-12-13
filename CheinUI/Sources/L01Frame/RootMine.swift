import CheinDesign
import Combine
import SwiftUI

struct TemplatePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @StateObject private var deck = L01Deck()

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    Spacer()
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open(CheinLink.to("search")) }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Segments(
                    titles: [
                        CheinCopy(zh: "主题 \(L01Fixtures.topics.count)", en: "Themes \(L01Fixtures.topics.count)"),
                        CheinCopy(zh: "玩法 \(L01Fixtures.gameBadgeCount)", en: "Games \(L01Fixtures.gameBadgeCount)")
                    ],
                    index: $session.templateTab
                )
                if state == "loading" {
                    L01Skeleton()
                } else if state == "empty" {
                    L01Empty(
                        title: CheinCopy(zh: "还没有可用的模板", en: "No templates available yet"),
                        detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own"),
                        actionTitle: CheinCopy(zh: "发布模板", en: "Publish")
                    ) { publishMenu() }
                } else {
                    carousel
                    L01Segments(titles: L01Fixtures.templateChips, index: $session.templateChip)
                    if session.templateTab == 0 { themeLists } else { gameList }
                }
            }
        }
        .onAppear { session.startCarousel() }
        .overlay { L01DeckHost(deck: deck) }
    }

    private var allow: [String]? { L01Fixtures.templateAllow[min(session.templateChip, L01Fixtures.templateAllow.count - 1)] }

    private func matches(_ id: String) -> Bool {
        guard let allow else { return true }
        return allow.contains(id)
    }

    private var carousel: some View {
        let cards = Array(L01Fixtures.topics.prefix(3))
        return VStack(spacing: CheinSpace.cardGap) {
            if cards.indices.contains(session.carousel) {
                let topic = cards[session.carousel]
                Button { session.open(CheinLink.to("template-detail")) } label: {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(topic.tag)
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.success, in: Capsule())
                        L01Text(topic.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                        L01Text(topic.meta).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L01RootMinePressStyle())
                .padding(.horizontal, CheinSpace.side)
                .animation(CheinMotion.push, value: session.carousel)
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(cards.indices, id: \.self) { i in
                    Circle()
                        .fill(i == session.carousel ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
        }
    }

    private var themeLists: some View {
        let all = Array(L01Fixtures.topics.prefix(5)).filter { matches($0.id) }
        let quick = Array(L01Fixtures.topics.dropFirst(3)).filter { matches($0.id) }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if all.isEmpty && quick.isEmpty { filterEmpty }
            if !all.isEmpty {
                L01SectionHead(title: CheinCopy(zh: "全部主题", en: "All themes"), actionTitle: CheinCopy(zh: "更多", en: "More")) {
                    session.open(CheinLink.to("topic-list"))
                }
                ForEach(all) { row($0) }
            }
            if !quick.isEmpty {
                L01SectionHead(title: CheinCopy(zh: "两小时内玩完", en: "Done playing within two hours"))
                ForEach(quick) { row($0) }
            }
        }
    }

    private var gameList: some View {
        let games = (Array(L01Fixtures.topics.dropFirst(5)) + Array(L01Fixtures.topics.prefix(2))).filter { matches($0.id) }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if games.isEmpty { filterEmpty }
            else {
                L01SectionHead(title: CheinCopy(zh: "全部玩法", en: "All games"))
                ForEach(games) { row($0) }
            }
        }
    }

    private var filterEmpty: some View {
        L01Empty(
            title: CheinCopy(zh: "这个分类还没有模板", en: "No templates in this category yet"),
            detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own")
        )
    }

    private func row(_ topic: L01Fixtures.Topic) -> some View {
        Button { session.open(CheinLink.to("template-detail")) } label: {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.secondaryFill)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(topic.title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(topic.sub).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    L01Text(topic.tag).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.success)
                    L01Text(topic.meta).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L01RootMinePressStyle())
    }

    private func publishMenu() {
        deck.menu = L01Menu(
            title: CheinCopy(zh: "发布模板", en: "Publish"),
            message: CheinCopy(zh: "选择你要发布的内容", en: "What would you like to publish?"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "发布主题", en: "Publish theme")) { session.open(CheinLink.to("publish-topic")) },
                L01MenuItem(title: CheinCopy(zh: "发布玩法模板", en: "Publish game")) { session.open(CheinLink.to("publish-template")) }
            ]
        )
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

struct L01LinkRow: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var value: CheinCopy? = nil
    let action: () -> Void

    var body: some View {
        CheinRow(title.text(lang), subtitle: subtitle?.text(lang), value: value?.text(lang), action: action)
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

struct L01SwipeDelete<Content: View>: View {
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var offset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(role: .destructive, action: onDelete) {
                Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: CheinSpace.rowHeight)
            .background(CheinColor.destructive)
            content()
                .offset(x: offset)
                .gesture(
                    DragGesture(minimumDistance: CheinSpace.side)
                        .onChanged { value in
                            offset = min(0, value.translation.width)
                        }
                        .onEnded { value in
                            if value.translation.width < -CheinSpace.rowHeight {
                                onDelete()
                                offset = 0
                            } else if value.translation.width < -CheinSpace.hit {
                                withAnimation(CheinMotion.swipeBackFinish) { offset = -CheinSpace.rowHeight }
                            } else {
                                withAnimation(CheinMotion.swipeBackCancel) { offset = 0 }
                            }
                        }
                )
        }
        .clipped()
    }
}

struct LoginPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer()
                    CheinFormConfirm(isComplete: session.loginReady, missing: session.loginMissing.text(lang)) {
                        session.finishLogin()
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "登录城瘾", en: "Sign in to Chein"))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "同步你的票夹、俱乐部和城市印记", en: "Sync your wallet, clubs, and city stamps"))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(CheinCopy(zh: "手机号", en: "Phone number"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(CheinCopy(zh: "请输入手机号", en: "Enter a phone number").text(lang), text: $session.loginPhone)
                    L01Text(state == "error"
                        ? CheinCopy(zh: "验证码错误，请重新获取", en: "Wrong verification code. Request a new one")
                        : CheinCopy(zh: "我们会发送 6 位验证码", en: "We'll send a 6-digit code"))
                        .font(.chein(.footnote))
                        .foregroundStyle(state == "error" ? CheinColor.destructive : CheinColor.textSecondary)
                    L01Text(CheinCopy(zh: "验证码", en: "Verification code"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(CheinCopy(zh: "6 位验证码", en: "6-digit code").text(lang), text: $session.loginCode)
                    L01Button(title: CheinCopy(zh: "获取验证码", en: "Get verification code"), kind: .secondary, haptic: .light) {
                        session.sendCode()
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "submitting" {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                }
                L01Button(
                    title: CheinCopy(zh: "登录", en: "Log in"),
                    enabled: session.loginReady && state != "submitting",
                    disabledReason: state == "submitting" ? nil : (session.loginReady ? nil : session.loginMissing)
                ) { session.finishLogin() }
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple"), kind: .secondary) {
                    session.open(CheinLink.to("me"))
                }
                .padding(.horizontal, CheinSpace.side)
                legal
            }
        }
        .onAppear {
            if (state == "error" || state == "submitting") && session.loginPhone.isEmpty {
                session.loginPhone = "138 0000 0000"
            }
        }
    }

    private var legal: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01Text(CheinCopy(zh: "登录即表示同意", en: "By logging in, you agree to"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            HStack {
                Button { session.open(CheinLink.to("legal")) } label: {
                    Text(CheinCopy(zh: "用户协议", en: "User Agreement").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01RootMinePressStyle())
                Text(CheinCopy(zh: "和", en: "and").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                Button { session.open(CheinLink.to("legal")) } label: {
                    Text(CheinCopy(zh: "隐私政策", en: "Privacy policy").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01RootMinePressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

final class L01Deck: ObservableObject {
    struct Card: Identifiable {
        let id = UUID()
        let pop: Bool
        let body: AnyView
    }

    @Published var cards: [Card] = []
    @Published var menu: L01Menu?
    @Published var ask: L01Ask?

    func present<V: View>(_ view: V, pop: Bool = false) {
        cards.append(Card(pop: pop, body: AnyView(view)))
    }

    func closeTop() {
        if menu != nil { menu = nil; return }
        if ask != nil { ask = nil; return }
        if !cards.isEmpty { cards.removeLast() }
    }
}

private struct L01DismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var l01Dismiss: () -> Void {
        get { self[L01DismissKey.self] }
        set { self[L01DismissKey.self] = newValue }
    }
}

struct L01RootMinePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduce || !configuration.isPressed ? 1 : 0.94)
            .animation(reduce ? nil : CheinMotion.press, value: configuration.isPressed)
    }
}

struct L01PressHold<Content: View>: View {
    let tap: () -> Void
    let hold: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var down = false
    @State private var held = false
    @State private var moved = false
    @State private var wait: Task<Void, Never>?

    var body: some View {
        content()
            .scaleEffect(reduce || !down ? 1 : 0.94)
            .animation(reduce ? nil : CheinMotion.press, value: down)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if wait == nil {
                            down = true
                            moved = false
                            held = false
                            wait = Task {
                                try? await Task.sleep(nanoseconds: UInt64(L01Time.pressHold * 1_000_000_000))
                                guard !Task.isCancelled, !moved else { return }
                                held = true
                                down = false
                                hold()
                            }
                        } else if hypot(value.translation.width, value.translation.height) > CheinSpace.cardGap {
                            moved = true
                            wait?.cancel()
                            down = false
                        }
                    }
                    .onEnded { _ in
                        let fireTap = !held && !moved
                        wait?.cancel()
                        wait = nil
                        down = false
                        held = false
                        moved = false
                        if fireTap { tap() }
                    }
            )
    }
}

struct L01DeckHost: View {
    var deck: L01Deck
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @State private var drag: CGFloat = 0
    @State private var dragging = false

    private var open: Bool { deck.menu != nil || deck.ask != nil || !deck.cards.isEmpty }

    var body: some View {
        GeometryReader { geo in
            let travel = geo.size.height
            ZStack {
                if open {
                    CheinColor.ground
                        .opacity(0.72 * max(0, 1 - Double(drag) / Double(max(travel * 0.5, 1))))
                        .ignoresSafeArea()
                        .onTapGesture { close() }
                        .animation(reduce ? nil : CheinMotion.sheet, value: drag)
                }
                ForEach(Array(deck.cards.enumerated()), id: \.element.id) { index, card in
                    let top = index == deck.cards.count - 1
                    sheet(card, top: top, travel: travel)
                        .scaleEffect(!top && !card.pop ? 0.92 : 1)
                        .offset(y: !top && !card.pop ? -CheinSpace.side : 0)
                        .zIndex(Double(index))
                }
                if let menu = deck.menu {
                    menuCard(menu)
                        .transition(.scale(scale: 0.6))
                        .zIndex(40)
                }
                if let ask = deck.ask {
                    askCard(ask)
                        .transition(.scale(scale: 0.6))
                        .zIndex(50)
                }
            }
            .animation(reduce ? nil : CheinMotion.sheet, value: deck.cards.map(\.id))
            .animation(reduce ? nil : CheinMotion.pop, value: deck.menu?.id)
            .animation(reduce ? nil : CheinMotion.pop, value: deck.ask?.id)
            .animation(reduce ? nil : CheinMotion.glass, value: open)
        }
        .environment(\.l01Dismiss, { deck.closeTop() })
        .allowsHitTesting(open)
    }

    private func sheet(_ card: L01Deck.Card, top: Bool, travel: CGFloat) -> some View {
        VStack(spacing: 0) {
            if !card.pop {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinSpace.cta, height: CheinRadius.xs)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .gesture(dragGesture(travel, enabled: top))
                HStack {
                    Spacer()
                    CheinGlassClose { close() }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            ScrollView { card.body.padding(CheinSpace.side) }
        }
        .frame(maxWidth: .infinity, maxHeight: card.pop ? nil : travel * 0.92, alignment: .top)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: card.pop ? .center : .bottom)
        .offset(y: top && !card.pop ? max(0, drag) : 0)
        .animation(dragging || reduce ? nil : CheinMotion.sheet, value: drag)
        .transition(card.pop ? .scale(scale: 0.6) : .move(edge: .bottom))
    }

    private func dragGesture(_ travel: CGFloat, enabled: Bool) -> some Gesture {
        DragGesture()
            .onChanged { value in
                guard enabled else { return }
                dragging = true
                drag = max(0, value.translation.height)
            }
            .onEnded { value in
                guard enabled else { return }
                dragging = false
                if value.translation.height > travel * 0.5 {
                    withAnimation(reduce ? nil : CheinMotion.sheet) { drag = travel }
                    deck.closeTop()
                    drag = 0
                } else {
                    withAnimation(reduce ? nil : CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func close() {
        drag = 0
        withAnimation(reduce ? nil : CheinMotion.sheet) { deck.closeTop() }
    }

    private func menuCard(_ menu: L01Menu) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Capsule().fill(CheinColor.textTertiary).frame(width: CheinSpace.cta, height: CheinRadius.xs).frame(maxWidth: .infinity)
            if let title = menu.title {
                L01Text(title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            }
            if let message = menu.message {
                L01Text(message).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(menu.items) { item in
                Button {
                    deck.menu = nil
                    item.action()
                } label: {
                    L01Text(item.title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L01RootMinePressStyle())
            }
            L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) { close() }
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func askCard(_ ask: L01Ask) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(ask.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            L01Text(ask.message).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            L01Button(title: ask.confirm, haptic: ask.destructive ? .warning : .success) {
                deck.ask = nil
                ask.action()
            }
            L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) { close() }
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

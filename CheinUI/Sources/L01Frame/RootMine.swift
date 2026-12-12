import CheinDesign
import SwiftUI

struct TemplatePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "模板", en: "Templates"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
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
                Button { session.open("template-detail") } label: {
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
                .buttonStyle(.plain)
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
                    session.open("topic-list")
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
        Button { session.open("template-detail") } label: {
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
        .buttonStyle(.plain)
    }

    private func publishMenu() {
        session.menu = L01Menu(
            title: CheinCopy(zh: "发布模板", en: "Publish"),
            message: CheinCopy(zh: "选择你要发布的内容", en: "What would you like to publish?"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "发布主题", en: "Publish theme")) { session.open("publish-topic") },
                L01MenuItem(title: CheinCopy(zh: "发布玩法模板", en: "Publish game")) { session.open("publish-template") }
            ]
        )
    }
}

struct MePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var empty: Bool { state == "empty" }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01IconButton(system: "gearshape", label: CheinCopy(zh: "设置", en: "Settings")) { session.open("settings") }
                    Spacer()
                    L01Text(CheinCopy(zh: "主页", en: "Profile"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "qrcode", label: CheinCopy(zh: "我的二维码", en: "My QR code")) { session.sheet = .qr }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "signed-out" {
                    L01SignedOut()
                } else if state == "loading" {
                    L01Skeleton(rows: 6)
                } else {
                    profile
                    L01Button(title: CheinCopy(zh: "票夹", en: "Tickets")) { session.open("ticket-wallet") }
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
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Button { session.open("profile-edit") } label: {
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
            .buttonStyle(.plain)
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
            stat(empty ? "0" : "12", CheinCopy(zh: "关注", en: "Following")) { session.open("follow-list") }
            stat(empty ? "0" : "34", CheinCopy(zh: "粉丝", en: "Followers")) { session.open("follow-list") }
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
        .buttonStyle(.plain)
    }

    private var mine: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if empty {
                L01Empty(
                    title: CheinCopy(zh: "还没有订单和项目", en: "No orders or projects yet"),
                    detail: CheinCopy(zh: "去发现一个感兴趣的主题吧", en: "Discover a theme you like"),
                    actionTitle: CheinCopy(zh: "去逛逛", en: "Browse")
                ) { session.open("template") }
            } else {
                L01SectionHead(title: CheinCopy(zh: "我的订单", en: "My orders")) { session.open("order-list") }
                Button { session.open("order-detail") } label: {
                    L01Text(CheinCopy(zh: "外滩夜行路线", en: "Bund Night Walk route"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .bottomLeading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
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
                        L01Text(CheinCopy(zh: "🔥 连续探索 5 天 · 今天再走 1 站就能保持", en: "🔥 5-day streak · walk 1 more stop today to keep it"))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                if empty {
                    tile(CheinCopy(zh: "积分", en: "pts"), "0", CheinCopy(zh: "完成第一站得 20", en: "+20 for your first stop")) { session.open("points-history") }
                    tile(CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"), CheinCopy(zh: "未上榜", en: "Not ranked").text(lang), CheinCopy(zh: "走完一站就上榜", en: "Finish one stop to get ranked").text(lang)) { session.open("leaderboard") }
                } else {
                    tile(CheinCopy(zh: "积分", en: "pts"), "2,860", CheinCopy(zh: "本周 +180", en: "+180 this week")) { session.open("points-history") }
                    tile(CheinCopy(zh: "上海总榜", en: "Shanghai leaderboard"), CheinCopy(zh: "第 2 名", en: "2nd place").text(lang), CheinCopy(zh: "比上周 ↑ 3", en: "Up 3 from last week").text(lang)) { session.open("leaderboard") }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            if empty {
                L01Empty(
                    title: CheinCopy(zh: "开始第一次漫游", en: "Start your first roam"),
                    detail: CheinCopy(zh: "选一条附近的主题路线，走到第一站盖下你的第一枚印章。印章、徽章和明信片都会收进收集册。", en: "Pick a nearby theme route and stamp your first seal at the first stop. Seals, badges and postcards all go into your Collection."),
                    actionTitle: CheinCopy(zh: "开始第一次漫游", en: "Start your first roam")
                ) { session.open("play-hub") }
            } else {
                L01SectionHead(title: CheinCopy(zh: "收集册", en: "Collection"), actionTitle: CheinCopy(zh: "全部", en: "All")) {
                    session.open("collection-book")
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
            L01LinkRow(title: CheinCopy(zh: "本月足迹", en: "This month"), subtitle: CheinCopy(zh: "23 km · 光顾 4 家独立小店 · 发现 12 个建筑年份", en: "23 km · 4 independent shops · 12 building years")) { session.open("impact-month") }
            L01LinkRow(title: CheinCopy(zh: "城市点亮 12%", en: "City lit up 12%"), subtitle: CheinCopy(zh: "上海 · 已点亮 38 个街区", en: "Shanghai · 38 blocks lit")) { session.open("roam-passport") }
            L01LinkRow(title: CheinCopy(zh: "徽章墙", en: "Badge wall"), subtitle: CheinCopy(zh: "已获得 6 枚", en: "Earned 6")) { session.open("badges") }
            L01LinkRow(title: CheinCopy(zh: "成长中心", en: "Growth"), subtitle: CheinCopy(zh: "等级、经验与连续探索", en: "Level, XP, and streak")) { session.open("growth") }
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
        .buttonStyle(.plain)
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
        .buttonStyle(.plain)
    }

    private func deck(_ title: CheinCopy, _ count: CheinCopy) -> some View {
        Button { session.open("collection-book") } label: {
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
        .buttonStyle(.plain)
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
                L01LinkRow(title: CheinCopy(zh: "外滩夜行 · 第三站的灯", en: "Bund Night Walk · the lights at stop 3"), subtitle: CheinCopy(zh: "草稿 · 昨天 22:14 · 2 张图", en: "Draft · yesterday 22:14 · 2 photos")) { session.open("post-compose") }
                L01LinkRow(title: CheinCopy(zh: "周末胶片散步记录", en: "Weekend film walk notes"), subtitle: CheinCopy(zh: "草稿 · 12月8日", en: "Draft · Dec 8")) { session.open("post-compose") }
                counted(CheinCopy(zh: "已发布", en: "Published"), "\(published.count)")
                ForEach(published.indices, id: \.self) { index in
                    let post = published[index]
                    CheinThreadPost(
                        name: post.name.text(lang),
                        body: post.body.text(lang),
                        meta: post.meta.text(lang)
                    )
                    .padding(.horizontal, CheinSpace.side)
                    .onTapGesture { session.open("post-detail") }
                }
            }
        }
    }

    /// The me tab rewrites the first three threads to the signed-in player when fewer than two posts are theirs.
    private var published: [MinePost] {
        [
            MinePost(
                name: CheinCopy(zh: "探索者", en: "Explorer"),
                meta: CheinCopy(zh: "外滩夜行俱乐部 · 2小时 · 23 赞 · 5 回复 · 4 转发 · 3 分享", en: "Bund Night Walk Club · 2 h · 23 Like · 5 Reply · 4 Repost · 3 Share"),
                body: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock.")
            ),
            MinePost(
                name: CheinCopy(zh: "探索者", en: "Explorer"),
                meta: CheinCopy(zh: "苏州河摄影社 · 昨天 · 41 赞 · 9 回复 · 7 转发 · 5 分享", en: "Suzhou Creek Photo Club · Yesterday · 41 Like · 9 Reply · 7 Repost · 5 Share"),
                body: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right.")
            ),
            MinePost(
                name: CheinCopy(zh: "探索者", en: "Explorer"),
                meta: CheinCopy(zh: "城市夜行 · 23小时 · 2935 赞 · 50 回复 · 136 转发 · 476 分享", en: "City night walk · 23 h · 2935 Like · 50 Reply · 136 Repost · 476 Share"),
                body: CheinCopy(zh: "外滩夜行本周更新：第 3 站换到老码头，夜里江面的灯最好看。你还记得第一次走这条线是哪天吗？", en: "Bund Night Walk update this week: stop 3 moves to Old Dock, where the river lights look best at night. Remember what day you first walked this route?")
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
            L01LinkRow(title: CheinCopy(zh: "个人简介", en: "Bio"), subtitle: CheinCopy(zh: "喜欢在城市里慢慢走的人。", en: "For people who like to wander the city slowly.")) { session.open("profile-edit") }
            L01LinkRow(title: CheinCopy(zh: "常驻城市", en: "Home city"), value: L01Fixtures.city) { session.open("city-picker") }
            CheinRow(CheinCopy(zh: "加入城瘾", en: "Join Chein").text(lang), value: CheinCopy(zh: "2026 年 8 月", en: "August 2026").text(lang))
            if !empty {
                L01LinkRow(title: CheinCopy(zh: "邀请好友", en: "Invite friends"), subtitle: CheinCopy(zh: "好友用你的玩家码注册，你们各得 200 积分", en: "Friends who sign up with your player code each get 200 points")) { session.sheet = .playerCode }
                L01LinkRow(title: CheinCopy(zh: "分享我的主页", en: "Share my profile"), subtitle: CheinCopy(zh: "生成主页卡片", en: "Create profile card")) { session.sheet = .shareProfile }
            }
        }
    }
}

private struct MinePost {
    let name: CheinCopy
    let meta: CheinCopy
    let body: CheinCopy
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

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "频道", en: "Channels"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "plus", label: CheinCopy(zh: "新建", en: "New")) {
                        session.menu = L01Menu(items: [
                            L01MenuItem(title: CheinCopy(zh: "新建群聊", en: "New group chat")) { session.open("channel-create") },
                            L01MenuItem(title: CheinCopy(zh: "扫一扫加入", en: "Scan to join")) { session.toast(CheinCopy(zh: "打开扫码", en: "Open scanner")) }
                        ])
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后查看俱乐部频道和消息", en: "Log in to view club channels and messages"))
                } else if state == "empty" {
                    L01Empty(
                        title: CheinCopy(zh: "还没有频道", en: "No channels yet"),
                        detail: CheinCopy(zh: "加入俱乐部后，这里会出现俱乐部频道", en: "Club channels will appear here after you join a club"),
                        actionTitle: CheinCopy(zh: "去发现俱乐部", en: "Discover clubs")
                    ) { session.open("clubs") }
                } else {
                    CheinField(CheinCopy(zh: "搜索频道和消息", en: "Search channels and messages").text(lang), text: $session.channelQuery)
                        .padding(.horizontal, CheinSpace.side)
                    let rows = filtered
                    if rows.isEmpty {
                        L01Empty(
                            title: CheinCopy(zh: "没有匹配的频道", en: "No matching channels"),
                            detail: CheinCopy(zh: "换个词再搜一次", en: "Try a different word")
                        )
                    }
                    ForEach(rows) { channel in
                        swipeRow(channel)
                    }
                }
            }
        }
    }

    private var filtered: [L01Fixtures.Channel] {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return L01Fixtures.channels.filter { channel in
            guard !session.hiddenChannels.contains(channel.id) else { return false }
            guard !query.isEmpty else { return true }
            let bag = [channel.name.zh, channel.name.en, channel.preview.zh, channel.preview.en].joined(separator: " ")
            return bag.localizedCaseInsensitiveContains(query)
        }
    }

    private func swipeRow(_ channel: L01Fixtures.Channel) -> some View {
        L01SwipeDelete {
            session.deleteChannel(channel.id)
        } content: {
            Button { session.open("channel-chat") } label: {
                HStack(spacing: CheinSpace.side) {
                    Text(channel.mark)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            L01Text(channel.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            Spacer(minLength: CheinSpace.side)
                            L01Text(channel.time).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        }
                        HStack {
                            L01Text(channel.preview).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                            Spacer(minLength: CheinSpace.side)
                            if channel.unread > 0 {
                                Text("\(channel.unread)")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .frame(minWidth: CheinRadius.l, minHeight: CheinRadius.l)
                                    .background(CheinColor.primaryFill, in: Capsule())
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.ground)
            }
            .buttonStyle(.plain)
        }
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
                    session.toast(CheinCopy(zh: "已通过 Apple 登录", en: "Signed in with Apple"))
                    session.open("me")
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
                Button { session.open("legal") } label: {
                    Text(CheinCopy(zh: "用户协议", en: "User Agreement").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                Text(CheinCopy(zh: "和", en: "and").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                Button { session.open("legal") } label: {
                    Text(CheinCopy(zh: "隐私政策", en: "Privacy policy").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

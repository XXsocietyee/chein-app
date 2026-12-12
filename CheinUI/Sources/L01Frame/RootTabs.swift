import CheinDesign
import SwiftUI

struct HomePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                L01Scroll {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        header
                        Text("CHEIN")
                            .font(.chein(.largeTitle, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                        bodyContent
                    }
                    Color.clear.frame(height: CheinSpace.rowHeight).id("feed")
                    feedSpace
                }
                if !session.contentScrolled && state != "loading" {
                    L01IconButton(system: "chevron.down", label: CheinCopy(zh: "向下", en: "Down"), haptic: .light) {
                        withAnimation(CheinMotion.push) { proxy.scrollTo("feed", anchor: .top) }
                    }
                    .padding(CheinSpace.side)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Button { session.open("city-picker") } label: {
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "hexagon.fill")
                    Image(systemName: "mappin")
                    Text(L01Fixtures.city.text(lang))
                        .font(.chein(.body, weight: .semibold))
                    Image(systemName: "chevron.down")
                }
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(CheinCopy(zh: "切换城市", en: "Switch city").text(lang)))
            Spacer()
            L01IconButton(system: "person.crop.circle", label: CheinCopy(zh: "我的", en: "Profile")) {
                session.open(state == "signed-out" ? "login" : "me")
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var bodyContent: some View {
        if state == "loading" {
            L01Skeleton(rows: 5)
        } else {
            if state == "error" {
                L01Banner(
                    text: CheinCopy(zh: "首页内容加载失败", en: "Couldn't load home content"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry")
                ) {
                    session.setState("home", "normal")
                    session.toast(CheinCopy(zh: "首页已重新加载", en: "Home reloaded"))
                }
            }
            ForEach(L01Fixtures.homeMenu.indices, id: \.self) { i in
                let item = L01Fixtures.homeMenu[i]
                menuRow(item.title, item.eyebrow, big: item.big) { session.open(item.page) }
            }
            menuRow(CheinCopy(zh: "开始探索", en: "Start exploring"), "START EXPLORING", big: true) {
                session.open("roam")
            }
            if state == "signed-out" {
                menuRow(CheinCopy(zh: "登录城瘾", en: "Sign in to Chein"), "SIGN IN", big: true) {
                    session.open("login")
                }
            } else {
                menuRow(CheinCopy(zh: "我的票夹", en: "My tickets"), "MY TICKETS", big: true) {
                    session.open("ticket-wallet")
                }
            }
        }
    }

    private var feedSpace: some View {
        Color.clear
            .frame(minHeight: CheinSpace.rowHeight * 8)
            .id("home-feed")
    }

    private func menuRow(_ title: CheinCopy, _ eyebrow: String, big: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title)
                    .font(.chein(big ? .title1 : .title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(eyebrow)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: big ? CheinSpace.rowHeight : CheinSpace.fieldHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(.plain)
    }
}

struct RoamPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "漫游", en: "Roam"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "mappin", label: CheinCopy(zh: "定位", en: "Location")) { session.open("city-picker") }
                    L01IconButton(system: "map", label: CheinCopy(zh: "地图", en: "Map")) { session.open("roam-map") }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后开始漫游，点亮你走过的城市", en: "Log in to start roaming and light up the cities you’ve walked"))
                } else {
                    if state == "no-permission" { permission }
                    L01Segments(
                        titles: [CheinCopy(zh: "开始漫游", en: "Start roaming"), CheinCopy(zh: "漫游护照", en: "Roam Passport")],
                        index: $session.roamTab
                    )
                    if session.roamTab == 0 { startPane } else { passport }
                }
            }
        }
        .onChange(of: session.roamTab) { _, tab in
            session.objectWillChange.send()
            _ = tab
        }
    }

    private var permission: some View {
        L01Banner(
            text: CheinCopy(zh: "开启定位后才能点亮附近的街区", en: "Turn on location to light up nearby districts"),
            actionTitle: CheinCopy(zh: "开启", en: "Turn on")
        ) {
            session.askConfirm(L01Ask(
                title: CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?"),
                message: CheinCopy(zh: "用于显示附近路线和点亮城市地图", en: "Used to show nearby routes and light up the city map"),
                confirm: CheinCopy(zh: "允许", en: "Allow"),
                action: {
                    session.setState("roam", "normal")
                    session.toast(CheinCopy(zh: "定位已开启", en: "Location on"))
                }
            ))
        }
    }

    @ViewBuilder
    private var startPane: some View {
        if state == "empty" {
            L01Empty(
                title: CheinCopy(zh: "还没有漫游路线", en: "No Roam routes yet"),
                detail: CheinCopy(zh: "从附近活动或主题里选一条，开始你的第一次漫游", en: "Pick one from nearby events or themes to start your first roam"),
                actionTitle: CheinCopy(zh: "去看看主题", en: "See themes")
            ) { session.open("topic-list") }
        } else if state != "no-permission" {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(Array(L01Fixtures.topics.prefix(3).enumerated()), id: \.element.id) { index, topic in
                        Button { session.open("play-hub") } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                Text(String(format: "NO.0%d", index + 1))
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.textSecondary)
                                L01Text(topic.title)
                                    .font(.chein(.body, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                L01Text(topic.sub)
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            .frame(width: CheinSpace.rowHeight * 3, alignment: .leading)
                            .padding(CheinSpace.side)
                            .background(ticketFill(index), in: CheinRadius.continuous(CheinRadius.card))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            mapWindow
            L01SectionHead(title: CheinCopy(zh: "附近活动", en: "Nearby events"), actionTitle: CheinCopy(zh: "全部", en: "All")) {
                session.open("activity-list")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(L01Fixtures.activities) { activity in
                        Button { session.open("activity-detail") } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                L01Text(activity.title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                L01Text(activity.when).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                L01Text(activity.place).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                            }
                            .frame(minWidth: CheinSpace.rowHeight * 4, minHeight: CheinSpace.rowHeight * 2, alignment: .bottomLeading)
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        } else {
            mapWindow
        }
    }

    private var mapWindow: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.surface
                if state != "no-permission" {
                    pin("flag", x: geo.size.width * 0.22, y: geo.size.height * 0.30, page: "activity-detail")
                    pin("camera", x: geo.size.width * 0.80, y: geo.size.height * 0.24, page: "activity-detail")
                    pin("star", x: geo.size.width * 0.68, y: geo.size.height * 0.70, page: "activity-detail")
                    pin("point.topleft.down.to.point.bottomright.curvepath", x: geo.size.width * 0.32, y: geo.size.height * 0.72, page: "roam-start")
                    Circle()
                        .fill(CheinColor.primaryFill)
                        .frame(width: CheinRadius.m, height: CheinRadius.m)
                        .overlay(Circle().stroke(CheinColor.accent, lineWidth: CheinRadius.xs / 2))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }
        }
        .frame(height: CheinSpace.rowHeight * 3)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "地图", en: "Map").text(lang)))
    }

    private func pin(_ symbol: String, x: CGFloat, y: CGFloat, page: String) -> some View {
        Button { session.open(page) } label: {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(CheinCopy(zh: "地图标记", en: "Map pin").text(lang)))
        .position(x: x, y: y)
    }

    private func ticketFill(_ index: Int) -> Color {
        switch index {
        case 0: CheinColor.success.opacity(0.35)
        case 1: CheinColor.accent.opacity(0.35)
        default: CheinColor.warning.opacity(0.35)
        }
    }

    private var passport: some View {
        L01Card {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01Text(CheinCopy(zh: "漫游护照", en: "Roam Passport"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                Text("SHANGHAI")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
                L01Text(CheinCopy(zh: "继续游戏不出现在这一页", en: "Continue game stays off this page"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                L01Button(title: CheinCopy(zh: "打开护照", en: "Open passport"), kind: .secondary) {
                    session.open("roam-passport")
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

struct ClubsPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "俱乐部", en: "Clubs"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) { session.open("notifications") }
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后加入俱乐部、参加近期团", en: "Log in to join clubs and upcoming groups"))
                } else {
                    L01Segments(
                        titles: [
                            CheinCopy(zh: "推荐", en: "Recommended"),
                            CheinCopy(zh: "我加入的", en: "Joined"),
                            CheinCopy(zh: "附近", en: "Nearby")
                        ],
                        index: $session.clubsTab
                    )
                    HStack {
                        L01Text(CheinCopy(zh: "创建你自己的俱乐部", en: "Start your own club"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Spacer(minLength: CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L01Button(title: CheinCopy(zh: "创建俱乐部", en: "Create club"), kind: .secondary) {
                        session.open("club-create")
                    }
                    .padding(.horizontal, CheinSpace.side)
                    list
                }
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        if state == "loading" {
            L01Skeleton()
        } else if state == "empty" {
            empty
        } else if session.clubsTab == 1 {
            HStack {
                L01Text(CheinCopy(zh: "已加入 1 个俱乐部", en: "In 1 club"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                Spacer()
            }
            .padding(.horizontal, CheinSpace.side)
            L01Button(title: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs"), kind: .secondary) {
                session.open("club-mine")
            }
            .padding(.horizontal, CheinSpace.side)
            if let club = L01Fixtures.clubs.first { card(club) }
        } else {
            let clubs: [L01Fixtures.Club] = session.clubsTab == 2 ? Array(L01Fixtures.clubs.reversed()) : L01Fixtures.clubs
            ForEach(clubs) { club in card(club) }
        }
    }

    private var empty: some View {
        let titles = [
            CheinCopy(zh: "还没有推荐的俱乐部", en: "No recommended clubs yet"),
            CheinCopy(zh: "你还没加入俱乐部", en: "You haven't joined a club yet"),
            CheinCopy(zh: "附近还没有俱乐部", en: "No clubs nearby yet")
        ]
        let details = [
            CheinCopy(zh: "换个城市看看，或者自己创建一个", en: "Try another city, or create your own"),
            CheinCopy(zh: "去推荐里找一个感兴趣的加入", en: "Find one you like in Recommended"),
            CheinCopy(zh: "创建一个，邀请朋友一起玩", en: "Create one and invite friends to play")
        ]
        let tab = min(session.clubsTab, 2)
        return L01Empty(title: titles[tab], detail: details[tab], actionTitle: tab == 1 ? CheinCopy(zh: "去看推荐", en: "See recommended") : CheinCopy(zh: "创建俱乐部", en: "Create club")) {
            if tab == 1 {
                session.clubsTab = 0
                session.toast(CheinCopy(zh: "切到推荐", en: "Switched to Recommended"))
            } else {
                session.open("club-create")
            }
        }
    }

    private func card(_ club: L01Fixtures.Club) -> some View {
        Button { session.open("club-detail") } label: {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L01Text(club.city)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                L01Text(club.name)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(
                    zh: "\(club.members) 位成员 · \(club.groups) 个近期团",
                    en: "\(club.members) members · \(club.groups) upcoming groups"
                ))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                L01Text(club.free ? CheinCopy(zh: "免费加入", en: "Free to join") : CheinCopy(zh: "需申请", en: "Apply to join"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }
}

struct PostFeedPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "帖文", en: "Posts"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                    L01IconButton(system: "bell", label: CheinCopy(zh: "动态", en: "Updates")) { session.open("notifications") }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后查看和发布帖文", en: "Log in to view and publish posts"))
                } else {
                    L01Segments(
                        titles: [CheinCopy(zh: "为你推荐", en: "For you"), CheinCopy(zh: "关注", en: "Following")],
                        index: $session.postTab
                    )
                    compose
                    if state == "loading" {
                        L01Skeleton()
                    } else if state == "empty" {
                        L01Empty(
                            title: CheinCopy(zh: "还没有帖文", en: "No posts yet"),
                            detail: CheinCopy(zh: "发第一条，分享你在城市里的发现", en: "Post the first one and share what you found in the city"),
                            actionTitle: CheinCopy(zh: "发帖", en: "Post")
                        ) { session.open("post-compose") }
                    } else {
                        ForEach(visiblePosts) { post in
                            postCard(post)
                        }
                    }
                }
            }
        }
    }

    private var visiblePosts: [L01Fixtures.Post] {
        session.postTab == 0 ? L01Fixtures.posts : Array(L01Fixtures.posts.dropFirst().prefix(2))
    }

    private var compose: some View {
        Button { session.open("post-compose") } label: {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(L01Fixtures.meName).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "有什么新鲜事？", en: "What's new?"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }

    private func postCard(_ post: L01Fixtures.Post) -> some View {
        let liked = session.liked.contains(post.id)
        let likes = post.likes + (liked ? 1 : 0)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L01Text(post.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                if post.verified {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(CheinColor.textPrimary)
                }
                L01Text(post.when).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                Spacer()
                Button {
                    session.toggleFollow(post.id)
                } label: {
                    Image(systemName: session.followed.contains(post.id) ? "checkmark" : "plus")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "关注", en: "Follow").text(lang)))
                L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                    session.menu = L01Menu(items: [
                        L01MenuItem(title: CheinCopy(zh: "收藏", en: "Save")) { session.toast(CheinCopy(zh: "已收藏", en: "Saved")) },
                        L01MenuItem(title: CheinCopy(zh: "不感兴趣", en: "Not interested")) { session.toast(CheinCopy(zh: "将减少此类内容", en: "You'll see less of this")) },
                        L01MenuItem(title: CheinCopy(zh: "屏蔽", en: "Block")) { session.toast(CheinCopy(zh: "已屏蔽", en: "Blocked")) },
                        L01MenuItem(title: CheinCopy(zh: "举报", en: "Report"), destructive: true) { session.open("report") }
                    ])
                }
            }
            L01Text(post.whereText).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            Button { session.open("post-detail") } label: {
                L01Text(post.body)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if post.photoCount > 0 {
                Button {
                    session.toggleLike(post.id)
                } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(0..<post.photoCount, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                                .fill(CheinColor.secondaryFill)
                                .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "双击赞", en: "Double-tap to like").text(lang)))
                .simultaneousGesture(TapGesture(count: 2).onEnded { session.toggleLike(post.id) })
            }
            HStack(spacing: CheinSpace.side) {
                actionIcon(liked ? "heart.fill" : "heart", text: "\(likes)") { session.toggleLike(post.id) }
                actionIcon("bubble.right", text: "\(post.comments)") { session.open("post-detail") }
                actionIcon("arrow.2.squarepath", text: session.reposted.contains(post.id) ? "1" : "") { session.toggleRepost(post.id) }
                actionIcon("paperplane", text: "") { session.presentShare() }
            }
            L01Text(CheinCopy(zh: "\(post.comments) 条回复 · \(likes) 次赞", en: "\(post.comments) replies · \(likes) likes"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func actionIcon(_ symbol: String, text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                if !text.isEmpty { Text(text).font(.chein(.footnote)) }
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
    }
}

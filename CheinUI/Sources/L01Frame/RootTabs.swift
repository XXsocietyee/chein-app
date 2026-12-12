import CheinDesign
import SwiftUI

struct HomePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                header
                Text("CHEIN")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                bodyContent
                feedWrap
            }
        }
        .onPreferenceChange(L01FeedKey.self) { session.noteFeed($0) }
    }

    private var header: some View {
        HStack(spacing: CheinSpace.side) {
            Image(systemName: "hexagon.fill")
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Button { session.open("city-picker") } label: {
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "mappin")
                    Text(L01Fixtures.city.text(sessionLang))
                        .font(.chein(.footnote, weight: .semibold))
                    Image(systemName: "chevron.down")
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "切换城市", en: "Switch city").text(sessionLang)))
            Spacer(minLength: CheinSpace.side)
            L01IconButton(system: "person.crop.circle.fill", label: CheinCopy(zh: "我的", en: "Profile")) {
                session.open(state == "signed-out" ? "login" : "me")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    @Environment(\.cheinLang) private var sessionLang

    @ViewBuilder
    private var bodyContent: some View {
        if state == "loading" {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ForEach(0..<5, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(height: CheinRadius.l)
                        .padding(.trailing, CheinSpace.rowHeight * 2)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .accessibilityHidden(true)
        } else {
            if state == "error" {
                L01Banner(
                    text: CheinCopy(zh: "首页内容加载失败", en: "Couldn't load home content"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry")
                ) {
                    session.setState("home", "normal")
                }
            }
            ForEach(L01Fixtures.homeMenu.indices, id: \.self) { i in
                let item = L01Fixtures.homeMenu[i]
                menuRow(item.title, item.eyebrow, big: false) { session.open(item.page) }
            }
            if state != "error" {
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
    }

    private var feedWrap: some View {
        Color.clear
            .frame(minHeight: state == "loading" || state == "error" ? CheinSpace.rowHeight : CheinSpace.rowHeight * 8)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: L01FeedKey.self, value: geo.frame(in: .named("l01scroll")).minY)
                }
            }
            .accessibilityHidden(true)
    }

    private func menuRow(_ title: CheinCopy, _ eyebrow: String, big: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: big ? 0 : CheinSpace.cardGap) {
                L01Text(title)
                    .font(.chein(big ? .title1 : .title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(eyebrow)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: big ? CheinSpace.rowHeight : CheinHit.minimum, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, big ? CheinSpace.sectionTop : 0)
        }
        .buttonStyle(L01PressStyle())
    }
}

struct RoamPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var passportGrown = false

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01RootChrome(title: CheinCopy(zh: "漫游", en: "Roam")) {
                    L01IconButton(system: "mappin", label: CheinCopy(zh: "定位", en: "Location")) { session.open("city-picker") }
                    L01IconButton(system: "map", label: CheinCopy(zh: "地图", en: "Maps")) { session.open("roam-map") }
                }
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后开始漫游，点亮你走过的城市", en: "Sign in to start roaming and light up the cities you’ve walked"))
                } else {
                    if state == "no-permission" { permission }
                    L01WideTabs(
                        titles: [CheinCopy(zh: "开始漫游", en: "Start roaming"), CheinCopy(zh: "漫游护照", en: "Roam Passport")],
                        index: $session.roamTab
                    )
                    if session.roamTab == 0 { startPane } else { passport }
                }
            }
        }
        .overlay { passportZoom }
        .task(id: session.passportTile) { await finishPassportZoom() }
    }

    private var permission: some View {
        L01Banner(
            text: CheinCopy(zh: "开启定位后才能点亮附近的街区", en: "Turn on location to light up nearby districts"),
            symbol: "mappin",
            actionTitle: CheinCopy(zh: "开启", en: "Turn on")
        ) {
            session.askConfirm(L01Ask(
                title: CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?"),
                message: CheinCopy(zh: "用于显示附近路线和点亮城市地图", en: "Used to show nearby routes and light up the city map"),
                confirm: CheinCopy(zh: "允许", en: "Allow"),
                action: { session.setState("roam", "normal") }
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
        } else {
            tickets
        }
        mapWindow
        L01SectionHead(title: CheinCopy(zh: "附近活动", en: "Nearby events"), actionTitle: CheinCopy(zh: "全部", en: "All")) {
            session.open("activity-list")
        }
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(L01Fixtures.activities) { activity in
                    L01Hold(make: { session.cardHoldMenu(page: "activity-detail") }) {
                        Button { session.consumeTap { session.open("activity-detail", fromCard: true) } } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                Spacer(minLength: 0)
                                L01Text(activity.title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                L01Text(activityCaption(activity))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            .padding(CheinSpace.side)
                            .frame(width: CheinSpace.rowHeight * 4, height: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        }
                        .buttonStyle(L01PressStyle())
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        Color.clear.frame(height: CheinSpace.rowHeight).accessibilityHidden(true)
    }

    private var tickets: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(Array(L01Fixtures.topics.prefix(3).enumerated()), id: \.element.id) { index, topic in
                        L01Hold(make: { session.ticketHoldMenu() }) {
                            Button { session.consumeTap { session.open("play-hub", fromCard: true) } } label: {
                                HStack(spacing: 0) {
                                    VStack(alignment: .leading) {
                                        Image(systemName: ["point.topleft.down.to.point.bottomright.curvepath", "location.north.line", "flag"][index])
                                            .font(.chein(.title3, weight: .bold))
                                        Spacer(minLength: 0)
                                        Text(String(format: "NO.0%d", index + 1))
                                            .font(.chein(.caption, weight: .bold))
                                    }
                                    .foregroundStyle(ticketFill(index))
                                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                    .padding(.leading, CheinSpace.side)
                                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                        L01Text(topic.title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                        L01Text(topic.sub).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                    }
                                    .padding(CheinSpace.side)
                                    Spacer(minLength: 0)
                                }
                                .frame(width: CheinSpace.rowHeight * 5, height: CheinSpace.rowHeight + CheinSpace.side)
                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(ticketFill(index)).frame(width: CheinRadius.xs / 2)
                                }
                            }
                            .buttonStyle(L01PressStyle())
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(i == 0 ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
            .accessibilityHidden(true)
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
                        .overlay(Circle().stroke(CheinColor.accent, lineWidth: 2))
                        .position(x: geo.size.width * 0.52, y: geo.size.height * 0.50)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(height: CheinSpace.rowHeight * 3)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "地图", en: "Maps").text(lang)))
    }

    private func pin(_ symbol: String, x: CGFloat, y: CGFloat, page: String) -> some View {
        Button { session.open(page) } label: {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "地图标记", en: "Map marker").text(lang)))
        .position(x: x, y: y)
    }

    private func ticketFill(_ index: Int) -> Color {
        switch index {
        case 0: CheinColor.success
        case 1: CheinColor.accent
        default: CheinColor.warning
        }
    }

    private var passport: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            HStack(spacing: 0) {
                ForEach(L01Fixtures.passportStats) { stat in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(stat.value)
                            .font(.chein(.title1, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(stat.label).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(L01Fixtures.passportTiles) { tile in
                        Button { openTile(tile) } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                                    .fill(CheinColor.primaryFill)
                                    .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                                    .overlay {
                                        Image(systemName: tile.id == "history" ? "clock" : tile.id == "stamp" ? "seal" : "flag")
                                            .font(.chein(.largeTitle))
                                            .foregroundStyle(CheinColor.primaryText)
                                    }
                                L01Text(tile.title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                            }
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(tileSpoken(tile).text(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(L01Fixtures.passportPlays) { play in
                        Button { session.open(play.page) } label: {
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                                    .fill(CheinColor.surface)
                                VStack(spacing: CheinSpace.cardGap) {
                                    L01Text(play.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    L01Text(play.detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                }
                                .padding(CheinSpace.side)
                            }
                            .frame(width: CheinSpace.rowHeight * 5, height: CheinSpace.rowHeight * 3)
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(tileSpoken(play).text(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.bottom, CheinSpace.rowHeight)
    }

    @ViewBuilder
    private var passportZoom: some View {
        if let id = session.passportTile, let tile = L01Fixtures.passportTiles.first(where: { $0.id == id }) {
            ZStack {
                CheinColor.ground.opacity(0.55).ignoresSafeArea()
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Spacer()
                    Image(systemName: tile.id == "history" ? "clock" : tile.id == "stamp" ? "seal" : "flag")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    L01Text(tile.title).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(tile.detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity)
                .frame(height: CheinSpace.rowHeight * 6)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
                .padding(CheinSpace.side)
                .scaleEffect(passportGrown ? 1 : 0.35)
            }
            .onAppear {
                withAnimation(CheinMotion.push) { passportGrown = true }
            }
        }
    }

    private func openTile(_ tile: L01Fixtures.PassTile) {
        passportGrown = false
        if reduceMotion {
            session.open(tile.page, fromCard: true)
        } else {
            session.passportTile = tile.id
        }
    }

    private func finishPassportZoom() async {
        guard let id = session.passportTile, let tile = L01Fixtures.passportTiles.first(where: { $0.id == id }) else { return }
        try? await Task.sleep(nanoseconds: UInt64(L01Time.passportOpen * 1_000_000_000))
        guard session.passportTile == id else { return }
        session.passportTile = nil
        session.open(tile.page, fromCard: true)
    }
}

private func activityCaption(_ activity: L01Fixtures.Activity) -> CheinCopy {
        switch activity.id {
        case "a1": CheinCopy(zh: "今晚 19:30 · 外滩 · 2.1 km", en: "Tonight 19:30 · The Bund · 2.1 km")
        case "a2": CheinCopy(zh: "周六 14:00 · 武康路 · 3.4 km", en: "Sat 14:00 · Wukang Road · 3.4 km")
        case "a3": CheinCopy(zh: "周日 10:00 · 豫园 · 5.0 km", en: "Sun 10:00 · Yu Garden · 5.0 km")
        default: activity.when
        }
    }

    private func tileSpoken(_ tile: L01Fixtures.PassTile) -> CheinCopy {
        switch tile.id {
        case "history": CheinCopy(zh: "漫游记录 4 次已完成旅程", en: "Roam history 4 journeys completed")
        case "stamp": CheinCopy(zh: "集邮册 7 张本机邮票", en: "Stamp album 7 stamps on this device")
        case "goals": CheinCopy(zh: "探索目标 给自己定个小目标", en: "Exploration goal Set yourself a small goal")
        case "event": CheinCopy(zh: "官方活动 限时任务与奖励", en: "Official event Timed tasks and rewards")
        case "routes": CheinCopy(zh: "官方路线 6 条路线", en: "Official route 6 routes")
        case "discover": CheinCopy(zh: "发现附近店铺 现在能去哪", en: "Discover nearby shops Where you can go now")
        default: tile.title
        }
    }

private func clubLine(_ club: L01Fixtures.Club) -> CheinCopy {
    switch club.id {
    case "c1": CheinCopy(zh: "26 位成员 · 3 个近期团", en: "26 members · 3 upcoming groups")
    case "c2": CheinCopy(zh: "58 位成员 · 1 个近期团", en: "58 members · 1 upcoming group")
    case "c3": CheinCopy(zh: "12 位成员 · 0 个近期团", en: "12 members · 0 upcoming groups")
    default: club.name
    }
}

struct ClubsPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01RootChrome(title: CheinCopy(zh: "俱乐部", en: "Clubs")) {
                    L01IconButton(system: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) { session.open("notifications") }
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                }
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后加入俱乐部、参加近期团", en: "Sign in to join clubs and upcoming groups"))
                } else {
                    L01WideTabs(
                        titles: [
                            CheinCopy(zh: "推荐", en: "Recommended"),
                            CheinCopy(zh: "我加入的", en: "Joined"),
                            CheinCopy(zh: "附近", en: "Nearby")
                        ],
                        index: $session.clubsTab
                    )
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        L01Text(CheinCopy(zh: "创建你自己的俱乐部", en: "Start your own club"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Spacer(minLength: CheinSpace.side)
                        L01InlineButton(title: CheinCopy(zh: "创建俱乐部", en: "Create club")) { session.open("club-create") }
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
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "已加入 1 个俱乐部", en: "In 1 club"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    L01InlineButton(title: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs")) { session.open("club-mine") }
                }
                .padding(.horizontal, CheinSpace.side)
                if let club = L01Fixtures.clubs.first { card(club) }
            }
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
                session.toast(CheinCopy(zh: "切到推荐", en: "Switched to Recommended"))
            } else {
                session.open("club-create")
            }
        }
    }

    private func card(_ club: L01Fixtures.Club) -> some View {
        L01Hold(make: { session.cardHoldMenu(page: "club-detail") }) {
            Button { session.consumeTap { session.open("club-detail", fromCard: true) } } label: {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(club.city)
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.xs)
                        .background(.ultraThinMaterial, in: Capsule())
                    Spacer(minLength: CheinSpace.side)
                    L01Text(club.name).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(clubLine(club))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    L01Text(club.free ? CheinCopy(zh: "免费加入", en: "Free to join") : CheinCopy(zh: "需申请", en: "Apply to join"))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.xs)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .leading)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01PressStyle())
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct PostFeedPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            L01Scroll {
                VStack(alignment: .leading, spacing: 0) {
                    L01RootChrome(title: CheinCopy(zh: "帖文", en: "Posts")) {
                        L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                    }
                    if state == "signed-out" {
                        L01SignedOut(detail: CheinCopy(zh: "登录后查看和发布帖文", en: "Sign in to view and publish posts"))
                    } else {
                        compose
                        if state == "loading" {
                            L01Skeleton().padding(.top, CheinSpace.side)
                        } else if state == "empty" {
                            L01Empty(
                                title: CheinCopy(zh: "还没有帖文", en: "No posts yet"),
                                detail: CheinCopy(zh: "关注一些玩家，或者发第一条，分享你在城市里的发现", en: "Follow some players, or post the first one to share what you've found in the city"),
                                actionTitle: CheinCopy(zh: "发帖", en: "Post")
                            ) { session.open("post-compose") }
                        } else {
                            if state == "refreshing" {
                                ProgressView()
                                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            }
                            ForEach(Array(L01Fixtures.feed.enumerated()), id: \.element.id) { index, card in
                                L01ThreadCard(card: card)
                                if index == 1 { recs }
                            }
                        }
                    }
                }
            }
            if state != "signed-out" {
                L01Hold(hold: L01Time.fanHold, make: { session.fabMenu() }) {
                    Button { session.consumeTap { session.open("post-compose") } } label: {
                        Image(systemName: "plus")
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Circle())
                    }
                    .buttonStyle(L01PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "发帖", en: "Post").text(lang)))
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private var compose: some View {
        Button { session.open("post-compose") } label: {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(L01Fixtures.meName).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "有什么新鲜事？", en: "What's new?"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "发布帖文", en: "publish your post").text(lang)))
    }

    private var recs: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01Text(CheinCopy(zh: "为你推荐", en: "For you"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(L01Fixtures.feedRecs) { person in
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L01Text(person.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            L01Text(person.bio).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                            Button {
                                session.toggleFollow(person.id)
                            } label: {
                                Text(CheinCopy(zh: "关注", en: "Follow").text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                    .padding(.horizontal, CheinSpace.side)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            .buttonStyle(L01PressStyle())
                        }
                        .frame(width: CheinSpace.rowHeight * 4, alignment: .leading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.vertical, CheinSpace.side)
    }

    private func postCard(_ post: L01Fixtures.Post) -> some View {
        let liked = session.liked.contains(post.id)
        let likes = post.likes + (liked ? 1 : 0)
        return L01Hold(make: { session.postHoldMenu() }) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                VStack(spacing: CheinSpace.cardGap) {
                    ZStack(alignment: .bottomTrailing) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        Button { session.toggleFollow(post.id) } label: {
                            Image(systemName: session.followed.contains(post.id) ? "checkmark" : "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(session.followed.contains(post.id) ? CheinColor.textPrimary : CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(session.followed.contains(post.id) ? CheinColor.accent : CheinColor.primaryFill, in: Circle())
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "关注", en: "Following").text(lang)))
                    }
                    Capsule().fill(CheinColor.secondaryFill).frame(width: CheinRadius.xs / 2).frame(maxHeight: .infinity)
                    HStack(spacing: 0) {
                        Circle().fill(CheinColor.secondaryFill).frame(width: CheinRadius.m, height: CheinRadius.m)
                        Circle().fill(CheinColor.surface).frame(width: CheinRadius.m, height: CheinRadius.m).offset(x: -CheinRadius.xs)
                    }
                    .accessibilityHidden(true)
                }
                .frame(width: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                        L01Text(post.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        if post.verified {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(CheinColor.accent).accessibilityHidden(true)
                        }
                        Spacer(minLength: CheinSpace.side)
                        L01Text(post.when).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                        L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                            session.menu = session.postMoreMenu()
                        }
                    }
                    L01Text(post.whereText).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                    Button { session.open("post-detail") } label: {
                        L01Text(post.body).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(L01PressStyle())
                    if post.photoCount > 0 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinSpace.cardGap) {
                                ForEach(0..<post.photoCount, id: \.self) { _ in
                                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                        .fill(CheinColor.secondaryFill)
                                        .frame(width: post.photoCount > 1 ? CheinSpace.rowHeight * 3 : nil, height: CheinSpace.rowHeight * 3)
                                        .frame(maxWidth: post.photoCount > 1 ? nil : .infinity)
                                }
                            }
                        }
                        .onTapGesture(count: 2) { session.forceLike(post.id) }
                        .overlay {
                            if session.burstPost == post.id {
                                Image(systemName: "heart.fill")
                                    .font(.chein(.largeTitle))
                                    .foregroundStyle(CheinColor.sealInk)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "图片", en: "Image").text(lang)))
                    }
                    HStack(spacing: CheinSpace.cardGap) {
                        actionIcon(liked ? "heart.fill" : "heart", text: "\(likes)", tint: liked ? CheinColor.sealInk : CheinColor.textPrimary) { session.toggleLike(post.id) }
                        actionIcon("bubble.right", text: "\(post.comments)", tint: CheinColor.textPrimary) { session.open("post-detail") }
                        actionIcon("arrow.2.squarepath", text: "", tint: session.reposted.contains(post.id) ? CheinColor.success : CheinColor.textPrimary) { session.toggleRepost(post.id) }
                        actionIcon("paperplane", text: "", tint: CheinColor.textPrimary) { session.presentShare() }
                    }
                    L01Text(CheinCopy(zh: "\(post.comments) 条回复 · \(likes) 次赞", en: "\(post.comments) replies · \(likes) likes"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.side)
        }
    }

    private func actionIcon(_ symbol: String, text: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                if !text.isEmpty {
                    Text(text).font(.chein(.footnote)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
    }
}

struct L01ThreadCard: View {
    let card: L01Fixtures.FeedCard
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let liked = session.liked.contains(card.id)
        L01Hold(make: { session.postHoldMenu() }) {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: CheinSpace.cardGap) {
                        L01Text(card.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        if card.verified {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(CheinColor.accent).accessibilityHidden(true)
                        }
                        if let topic = card.topic {
                            Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            L01Text(topic).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    L01Text(card.when).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
                if let follow = card.follow, !card.mine {
                    Button { session.consumeTap { session.toggleFollow(card.id) } } label: {
                        Image(systemName: session.followed.contains(card.id) ? "checkmark" : "plus")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L01PressStyle())
                    .accessibilityLabel(Text(follow.text(lang)))
                }
                L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                    session.consumeTap { session.menu = session.postMoreMenu() }
                }
            }
            Button { session.consumeTap { session.open("post-detail", fromCard: true) } } label: {
                L01Text(card.body).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(L01PressStyle())
            if card.photos > 0 {
                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                    .fill(CheinColor.secondaryFill)
                    .frame(height: CheinSpace.rowHeight * 3)
                    .onTapGesture(count: 2) { session.forceLike(card.id) }
                    .accessibilityLabel(Text(CheinCopy(zh: "图片", en: "Image").text(lang)))
            }
            if let play = card.play {
                if play.host != nil {
                    Button { session.consumeTap { session.open("play-hub", fromCard: true) } } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            if let host = play.host { L01Text(host).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary) }
                            if let title = play.hostTitle { L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary) }
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L01PressStyle())
                } else {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(play.kind).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        L01Text(play.title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        L01Text(play.sub).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(play.actions.indices, id: \.self) { i in
                                Button { session.consumeTap { session.open(play.actions[i].page, fromCard: true) } } label: {
                                    Text(play.actions[i].title.text(lang))
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(minHeight: CheinHit.minimum)
                                        .padding(.horizontal, CheinSpace.side)
                                        .background(CheinColor.secondaryFill, in: Capsule())
                                }
                                .buttonStyle(L01PressStyle())
                            }
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text(play.aria.text(lang)))
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                countButton(liked ? "heart.fill" : "heart", fmt(card.likes + (liked ? 1 : 0)), CheinCopy(zh: "赞", en: "Like"), liked ? CheinColor.sealInk : CheinColor.textPrimary) {
                    session.consumeTap { session.toggleLike(card.id) }
                }
                countButton("bubble.right", fmt(card.comments), CheinCopy(zh: "回复", en: "Reply"), CheinColor.textPrimary) {
                    session.consumeTap { session.open("post-detail", fromCard: true) }
                }
                countButton("arrow.2.squarepath", fmt(card.reposts), CheinCopy(zh: "转发", en: "Repost"), CheinColor.textPrimary) {
                    session.consumeTap { session.menu = session.threadRepostMenu() }
                }
                countButton("paperplane", fmt(card.shares), CheinCopy(zh: "分享", en: "Share"), CheinColor.textPrimary) {
                    session.consumeTap { session.presentShare() }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side)
        }
    }

    private func countButton(_ symbol: String, _ text: String, _ label: CheinCopy, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                if !text.isEmpty {
                    Text(text).font(.chein(.footnote)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func fmt(_ n: Int) -> String {
        if n <= 0 { return "" }
        if n >= 10000 { return "\(n / 10000)万" }
        if n >= 1000 {
            let s = String(n)
            let split = s.index(s.endIndex, offsetBy: -3)
            return String(s[..<split]) + "," + String(s[split...])
        }
        return String(n)
    }
}

struct TemplateRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L01RootChrome(title: CheinCopy(zh: "模板", en: "Templates")) {
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                }
                L01FolderTabs(
                    titles: [CheinCopy(zh: "主题", en: "Themes"), CheinCopy(zh: "玩法", en: "Games")],
                    counts: [L01Fixtures.topics.count, L01Fixtures.gameBadgeCount],
                    index: $session.templateTab
                )
                if state == "loading" {
                    L01Skeleton()
                } else if state == "empty" {
                    L01Empty(
                        title: CheinCopy(zh: "还没有可用的模板", en: "No templates available yet"),
                        detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own"),
                        actionTitle: CheinCopy(zh: "发布模板", en: "Publish")
                    ) { session.menu = session.publishMenu() }
                } else {
                    carousel
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(L01Fixtures.templateChips.indices, id: \.self) { i in
                                CheinChip(L01Fixtures.templateChips[i].text(chipLang), isOn: session.templateChip == i) {
                                    session.templateChip = i
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .cheinHaptic(.selection, trigger: session.templateChip)
                    if session.templateTab == 0 { themeLists } else { gameList }
                }
            }
        }
        .onAppear { session.startCarousel() }
    }

    @Environment(\.cheinLang) private var chipLang

    private var allow: [String]? { L01Fixtures.templateAllow[min(session.templateChip, L01Fixtures.templateAllow.count - 1)] }

    private func matches(_ id: String) -> Bool {
        guard let allow else { return true }
        return allow.contains(id)
    }

    private var carousel: some View {
        let cards = Array(L01Fixtures.topics.prefix(3))
        return VStack(spacing: CheinSpace.cardGap) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(cards.indices, id: \.self) { i in
                            let topic = cards[i]
                            L01Hold(make: { session.cardHoldMenu(page: "template-detail") }) {
                            Button { session.consumeTap { session.open("template-detail", fromCard: true) } } label: {
                                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                    Spacer(minLength: 0)
                                    L01Text(topic.tag)
                                        .font(.chein(.caption, weight: .semibold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.success, in: Capsule())
                                    L01Text(topic.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    L01Text(topic.meta).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                }
                                .frame(minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
                                .padding(CheinSpace.side)
                                .containerRelativeFrame(.horizontal) { length, _ in length - CheinSpace.rowHeight }
                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                            }
                            .buttonStyle(L01PressStyle())
                            .id(i)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .onChange(of: session.carousel) { _, index in
                    withAnimation(CheinMotion.push) { proxy.scrollTo(index, anchor: .leading) }
                }
                .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in session.holdCarousel() })
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(cards.indices, id: \.self) { i in
                    Circle()
                        .fill(i == session.carousel ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(cards.indices.contains(session.carousel) ? cards[session.carousel].title.text(chipLang) : ""))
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
        L01Hold(make: { session.cardHoldMenu(page: "template-detail") }) {
        Button { session.consumeTap { session.open("template-detail", fromCard: true) } } label: {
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
        .buttonStyle(L01PressStyle())
        }
    }
}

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

struct ChannelRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if state == "signed-out" {
                L01SignedOut(detail: CheinCopy(zh: "登录后查看俱乐部服务器、频道和消息", en: "Sign in to see your club servers, channels and messages"))
                    .padding(.top, CheinSpace.rowHeight)
            } else if state == "loading" {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    L01Skeleton(rows: 5).frame(width: CheinSpace.rowHeight)
                    L01Skeleton(rows: 6)
                }
                .padding(.top, CheinSpace.side)
            } else {
                VStack(spacing: 0) {
                    if session.channelFromClub {
                        Button { session.open("clubs") } label: {
                            HStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: "chevron.left")
                                L01Text(CheinCopy(zh: "俱乐部", en: "Club"))
                                    .font(.chein(.body, weight: .semibold))
                            }
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang)))
                    }
                    HStack(alignment: .top, spacing: 0) {
                        rail
                        panel
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var rail: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                railButton(mark: "", system: "bubble.left.and.bubble.right", label: dmA11y, selected: session.channelServer == "dm", badge: dmUnread) {
                    session.channelServer = "dm"
                }
                Capsule().fill(CheinColor.secondaryFill).frame(width: CheinSpace.cta, height: 2)
                if state != "empty" {
                    ForEach(session.visibleServers) { server in
                        let muted = session.mutedServers.contains(server.id)
                        railButton(mark: server.mark, system: nil, label: serverA11y(server, muted: muted), selected: session.channelServer == server.id, badge: muted ? server.mention : max(server.mention, 0), unread: !muted && server.unread > 0 && server.mention == 0) {
                            session.channelServer = server.id
                        }
                    }
                }
                railButton(mark: "", system: "plus", label: CheinCopy(zh: "创建或加入服务器", en: "Create or join a server"), selected: false, badge: 0) {
                    session.open("dc-server-create")
                }
                railButton(mark: "", system: "safari", label: CheinCopy(zh: "发现俱乐部", en: "Discover clubs"), selected: false, badge: 0) {
                    session.open("clubs")
                }
            }
            .padding(.vertical, CheinSpace.side)
        }
        .frame(width: CheinSpace.rowHeight + CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "服务器", en: "Server").text(lang)))
    }

    private var dmA11y: CheinCopy {
        CheinCopy(zh: "消息，10 条未读", en: "Messages, 10 unread")
    }

    private func serverA11y(_ server: L01Fixtures.Server, muted: Bool) -> CheinCopy {
        if server.id == "c1" {
            return CheinCopy(zh: "外滩夜行俱乐部，2 条提及", en: "Bund Night Walk Club, 2 mentions")
        }
        if server.id == "c3" {
            return CheinCopy(zh: "圣诞颂歌 · 城市夜游，有未读", en: "Christmas Carol · City night walk, Unread")
        }
        if server.mention > 0 {
            return CheinCopy(zh: "\(server.name.zh)，\(server.mention) 条提及", en: "\(server.name.en), \(server.mention) mentions")
        }
        if !muted, server.unread > 0 {
            return CheinCopy(zh: "\(server.name.zh)，有未读", en: "\(server.name.en), Unread")
        }
        return server.name
    }

    private var dmUnread: Int {
        max(0, 10 - session.readInbox.count - session.hiddenInbox.count)
    }

    private func railButton(mark: String, system: String?, label: CheinCopy, selected: Bool, badge: Int, unread: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let system {
                        Image(systemName: system).font(.chein(.body, weight: .semibold))
                    } else {
                        Text(mark).font(.chein(.body, weight: .bold))
                    }
                }
                .foregroundStyle(selected && system != nil ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(selected && system != nil ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(selected ? CheinRadius.s : CheinRadius.m))
                if badge > 0 {
                    Text("\(badge)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinRadius.l, minHeight: CheinRadius.l)
                        .background(CheinColor.destructive, in: Capsule())
                } else if unread {
                    Circle().fill(CheinColor.textPrimary).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    @ViewBuilder
    private var panel: some View {
        if state == "empty" && session.channelServer != "dm" {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01Empty(
                    title: CheinCopy(zh: "还没有加入任何服务器", en: "You haven't joined any server yet"),
                    detail: CheinCopy(zh: "每个俱乐部都是一个服务器，加入后频道会出现在左侧", en: "Every club is a server. After joining, its channels appear on the left"),
                    actionTitle: CheinCopy(zh: "去发现俱乐部", en: "Discover clubs")
                ) { session.open("clubs") }
                L01Button(title: CheinCopy(zh: "创建频道", en: "Create channel"), kind: .secondary) { session.open("channel-create") }
                    .padding(.horizontal, CheinSpace.side)
            }
        } else if session.channelServer == "dm" {
            dmPanel
        } else if let server = session.server(id: session.channelServer) {
            serverPanel(server)
        }
    }

    private var dmPanel: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if state == "offline" {
                    L01Banner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection. Showing cached content"), symbol: "wifi.slash")
                        .padding(.horizontal, CheinSpace.side)
                }
                HStack {
                    L01Text(CheinCopy(zh: "消息", en: "Messages"))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    L01IconButton(system: "square.and.pencil", label: CheinCopy(zh: "新消息", en: "New messages")) { session.open("im-new") }
                    L01IconButton(system: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                        session.menu = L01Menu(items: [
                            L01MenuItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all read")) {
                                session.readInbox = Set(L01Fixtures.inbox.map(\.id))
                                session.toast(CheinCopy(zh: "已全部标为已读", en: "Marked all as read"))
                            },
                            L01MenuItem(title: CheinCopy(zh: "消息通知设置", en: "Message notification settings")) { session.open("notify-settings") },
                            L01MenuItem(title: CheinCopy(zh: "私信与帖文隐私", en: "DM and post privacy")) { session.open("social-privacy") },
                            L01MenuItem(title: CheinCopy(zh: "黑名单", en: "Blocked list")) { session.open("blocked-users") },
                            L01MenuItem(title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open("report-list") }
                        ])
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                CheinField(CheinCopy(zh: "搜索消息、通知和联系人", en: "Search messages, notifications and people").text(lang), text: $session.channelQuery)
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索消息", en: "Search messages").text(lang)))
                    .padding(.horizontal, CheinSpace.side)
                let rows = filteredInbox
                if rows.isEmpty && !session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    L01Empty(title: CheinCopy(zh: "没有找到相关消息", en: "No matching messages found"), detail: CheinCopy(zh: "换个关键词试试", en: "Try a different keyword"))
                } else if rows.isEmpty {
                    L01Empty(
                        title: CheinCopy(zh: "还没有消息", en: "No messages yet"),
                        detail: CheinCopy(zh: "私信、通知、互动和你发出的邀请都会出现在这里", en: "DMs, notifications, interactions, and invites you sent show up here")
                    )
                }
                ForEach(rows) { row in
                    inboxRow(row)
                }
                if !rows.isEmpty {
                    L01Text(CheinCopy(zh: "左滑一行可标已读、免打扰或删除，长按查看更多操作", en: "Swipe a row left to mark read, mute or delete. Long-press for more."))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "消息", en: "Messages").text(lang)))
    }

    private var filteredInbox: [L01Fixtures.InboxItem] {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return L01Fixtures.inbox.filter { row in
            guard !session.hiddenInbox.contains(row.id) else { return false }
            guard !query.isEmpty else { return true }
            return [row.title.zh, row.title.en, row.body.zh, row.body.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
    }

    private func inboxRow(_ row: L01Fixtures.InboxItem) -> some View {
        L01Hold(make: { inboxHoldMenu(row) }) {
            L01RowSwipe(
                actions: row.actions,
                onAction: { inboxAct(row, $0) },
                onDelete: { swipeDelete(row) }
            ) {
                Button { session.consumeTap { openInbox(row) } } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        Text(String(row.title.zh.prefix(1)))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: CheinSpace.cardGap) {
                                L01Text(row.title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                                if let tag = row.tag {
                                    L01Text(tag).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                L01Text(row.time).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            }
                            HStack(spacing: CheinSpace.cardGap) {
                                L01Text(row.body).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                if let topic = inviteTopic(row.id) {
                                    L01Text(topic).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                if let status = row.status {
                                    L01Text(status).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L01PressStyle())
                .accessibilityLabel(Text(row.title.text(lang)))
            }
        }
    }

    private func openInbox(_ row: L01Fixtures.InboxItem) {
        session.readInbox.insert(row.id)
        if row.kind == "invite" || row.kind == "outvite" {
            session.presentSheet(.collab)
            return
        }
        if row.id == "s3" {
            session.menu = L01Menu(
                title: CheinCopy(zh: "这条消息没有发送成功", en: "This message didn't send"),
                items: [
                    L01MenuItem(title: CheinCopy(zh: "重新发送", en: "Send again")) { session.toast(CheinCopy(zh: "已重新发送", en: "Sent again")) },
                    L01MenuItem(title: CheinCopy(zh: "打开会话", en: "Open chat")) { session.open("im-chat") },
                    L01MenuItem(title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { hideInbox(row.id) }
                ]
            )
            return
        }
        if row.id == "s2" {
            session.menu = L01Menu(
                title: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"),
                message: CheinCopy(zh: "林野还没有接受，邀请 48 小时内有效。", en: "Lin Ye hasn't accepted yet. The invite is valid for 48 hours."),
                items: [
                    L01MenuItem(title: CheinCopy(zh: "再提醒一次", en: "Remind again")) { session.toast(CheinCopy(zh: "已再次提醒", en: "Reminded again")) },
                    L01MenuItem(title: CheinCopy(zh: "撤回邀请", en: "Withdraw invite"), destructive: true) { hideInbox(row.id) }
                ]
            )
            return
        }
        session.open(row.page)
    }

    private func swipeDelete(_ row: L01Fixtures.InboxItem) {
        session.hiddenInbox.insert(row.id)
        session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
            session.hiddenInbox.remove(row.id)
        }
    }

    private func inboxHoldMenu(_ row: L01Fixtures.InboxItem) -> L01Menu {
        var items: [L01MenuItem] = []
        func add(_ title: CheinCopy, destructive: Bool = false, _ run: @escaping () -> Void) {
            items.append(L01MenuItem(title: title, destructive: destructive, action: run))
        }
        switch row.kind {
        case "conv":
            let muted = row.tag?.zh == "已开启免打扰"
            add(CheinCopy(zh: "打开会话", en: "Open conversation")) { openInbox(row) }
            add(CheinCopy(zh: "标为已读", en: "Mark as read")) { inboxAct(row, CheinCopy(zh: "标已读", en: "Mark read")) }
            add(muted ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Mute")) {
                inboxAct(row, muted ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Mute"))
            }
            add(CheinCopy(zh: "删除会话", en: "Delete conversation"), destructive: true) {
                inboxAct(row, CheinCopy(zh: "删除会话", en: "Delete conversation"))
            }
        case "note":
            add(CheinCopy(zh: "查看", en: "View")) { openInbox(row) }
            add(CheinCopy(zh: "标为已读", en: "Mark as read")) { inboxAct(row, CheinCopy(zh: "标已读", en: "Mark read")) }
            if row.tag?.zh != "系统" {
                add(CheinCopy(zh: "查看主页", en: "View profile")) { session.open("friend-profile") }
            }
            add(CheinCopy(zh: "删除", en: "Delete"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除", en: "Delete")) }
        case "invite":
            add(CheinCopy(zh: "查看邀请", en: "View invite")) { openInbox(row) }
            if row.status?.zh == "待确认" {
                add(CheinCopy(zh: "接受合作", en: "Accept collaboration")) { inboxAct(row, CheinCopy(zh: "接受合作", en: "Accept collaboration")) }
                add(CheinCopy(zh: "拒绝", en: "Decline"), destructive: true) { inboxAct(row, CheinCopy(zh: "拒绝", en: "Decline")) }
            } else {
                add(CheinCopy(zh: "删除", en: "Delete"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除", en: "Delete")) }
            }
        case "outvite":
            add(CheinCopy(zh: "查看邀请", en: "View invite")) { openInbox(row) }
            add(CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除记录", en: "Delete record")) }
        default:
            add(CheinCopy(zh: "查看", en: "View")) { openInbox(row) }
            if row.status?.zh == "待接受" {
                add(CheinCopy(zh: "撤回邀请", en: "Withdraw invite"), destructive: true) { inboxAct(row, CheinCopy(zh: "撤回邀请", en: "Withdraw invite")) }
            }
            if row.status?.zh == "发送失败" {
                add(CheinCopy(zh: "重新发送", en: "Resend")) { inboxAct(row, CheinCopy(zh: "重新发送", en: "Resend")) }
            }
            add(CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { inboxAct(row, CheinCopy(zh: "删除记录", en: "Delete record")) }
        }
        return L01Menu(title: row.title, items: items)
    }

    private func inboxAct(_ row: L01Fixtures.InboxItem, _ title: CheinCopy) {
        switch title.zh {
        case "标已读", "标为已读":
            session.readInbox.insert(row.id)
            session.toast(CheinCopy(zh: "已标为已读", en: "Marked as read"))
        case "免打扰":
            session.toast(CheinCopy(zh: "已开启免打扰", en: "Muted"))
        case "恢复提醒":
            session.toast(CheinCopy(zh: "已关闭免打扰", en: "Unmuted"))
        case "删除", "删除会话", "删除记录":
            if row.kind == "conv" || title.zh == "删除会话" {
                session.askConfirm(L01Ask(
                    title: CheinCopy(zh: "删除这个会话？", en: "Delete this chat?"),
                    message: CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。", en: "Chat history will be removed from this device and can't be restored."),
                    confirm: CheinCopy(zh: "删除", en: "Delete"),
                    destructive: true,
                    action: {
                        session.hiddenInbox.insert(row.id)
                        session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
                    }
                ))
            } else {
                session.hiddenInbox.insert(row.id)
                session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
            }
        case "撤回", "撤回邀请":
            session.toast(CheinCopy(zh: "已撤回邀请", en: "Invite withdrawn"))
            session.hiddenInbox.insert(row.id)
        case "重发", "重新发送":
            session.toast(CheinCopy(zh: "已重新发送", en: "Sent again"))
        case "拒绝":
            session.toast(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
            session.hiddenInbox.insert(row.id)
        case "接受", "接受合作":
            session.toast(CheinCopy(zh: "已接受合作，主办方会收到通知", en: "Collaboration accepted. The host will be notified"))
            session.hiddenInbox.insert(row.id)
        case "打开会话", "查看", "查看邀请":
            openInbox(row)
        default:
            session.toast(title)
        }
    }

    private func inviteTopic(_ id: String) -> CheinCopy? {
        switch id {
        case "iv1": CheinCopy(zh: "外滩夜行", en: "Bund Night Walk")
        case "iv2": CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project")
        case "iv3": CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter")
        default: nil
        }
    }

    private func hideInbox(_ id: String) {
        session.hiddenInbox.insert(id)
        session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
    }

    private var filteredDirects: [L01Fixtures.Direct] {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return session.orderedDirects().filter { row in
            guard !query.isEmpty else { return true }
            return [row.name.zh, row.name.en, row.preview.zh, row.preview.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
    }

    private func serverPanel(_ server: L01Fixtures.Server) -> some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack(alignment: .top) {
                        Button { session.presentSheet(.server) } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(spacing: CheinSpace.cardGap) {
                                    L01Text(server.name).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    if session.mutedServers.contains(server.id) {
                                        Image(systemName: "bell.slash").foregroundStyle(CheinColor.textSecondary)
                                    }
                                    Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                                }
                                L01Text(server.id == "c1"
                    ? CheinCopy(zh: "4 在线 · 6 位成员", en: "4 online · 6 members")
                    : CheinCopy(zh: "\(server.online) 在线 · \(server.members) 位成员", en: "\(server.online) online · \(server.members) members"))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "服务器信息", en: "Server info").text(lang)))
                        L01IconButton(system: "ellipsis", label: CheinCopy(zh: "服务器菜单", en: "Server menu")) {
                            openServerMenu(server)
                        }
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .bottomLeading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    quick(CheinCopy(zh: "搜索", en: "Search"), "magnifyingglass") { session.open("dc-search") }
                    quick(CheinCopy(zh: "邀请", en: "Invite"), "person.badge.plus") { session.presentSheet(.invite) }
                    quick(CheinCopy(zh: "活动", en: "Events"), "calendar") { session.open("dc-events") }
                    if server.hasClub {
                        quick(CheinCopy(zh: "俱乐部", en: "Club"), "person.2") { session.open("club-detail") }
                    } else {
                        quick(CheinCopy(zh: "通知", en: "Notifications"), "bell") { session.open("dc-notify") }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if let boost = server.boost {
                    Button { session.open("dc-events") } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            HStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: "rocket")
                                    .font(.chein(.footnote, weight: .semibold))
                                L01Text(boost)
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(CheinColor.secondaryFill)
                                    Capsule().fill(CheinColor.accent).frame(width: geo.size.width * 68 / 100)
                                }
                            }
                            .frame(height: CheinRadius.xs)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinSpace.cardGap)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(L01PressStyle())
                    .padding(.horizontal, CheinSpace.side)
                }
                if state == "offline" {
                    L01Banner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection; showing cached content"), symbol: "wifi.slash")
                }
                HStack(spacing: CheinSpace.cardGap) {
                    CheinField(CheinCopy(zh: "搜索频道", en: "Search channels").text(lang), text: $session.channelQuery)
                    L01IconButton(system: "plus", label: CheinCopy(zh: "创建频道", en: "Create channel")) {
                        session.open("dc-channel-create")
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                let groups = visibleGroups(server)
                if groups.isEmpty && !session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L01Text(CheinCopy(zh: "没有找到频道", en: "No channels found"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
                }
                ForEach(groups) { group in
                    if !group.rooms.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 0) {
                                Button {
                                    if session.closedRooms.contains(group.id) { session.closedRooms.remove(group.id) }
                                    else { session.closedRooms.insert(group.id) }
                                    session.closedRooms = session.closedRooms
                                } label: {
                                    HStack(spacing: CheinSpace.cardGap) {
                                        Image(systemName: "chevron.down")
                                            .rotationEffect(.degrees(session.closedRooms.contains(group.id) ? -90 : 0))
                                        L01Text(group.title).font(.chein(.caption, weight: .bold)).foregroundStyle(CheinColor.textTertiary)
                                        Spacer()
                                    }
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .frame(minHeight: CheinHit.minimum)
                                }
                                .buttonStyle(L01PressStyle())
                                L01IconButton(system: "plus", label: createLabel(group)) {
                                    session.open("dc-channel-create")
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            ForEach(group.rooms) { room in
                                if !session.closedRooms.contains(group.id) || room.unread > 0 || room.mention > 0 {
                                    roomRow(room)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func visibleGroups(_ server: L01Fixtures.Server) -> [L01Fixtures.RoomGroup] {
        let query = session.channelQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return server.groups }
        return server.groups.compactMap { group in
            let namedHit = group.rooms.contains { $0.kind != "voice" && roomMatches($0, query) }
            guard namedHit else { return nil }
            let rooms = group.rooms.filter { $0.kind == "voice" || roomMatches($0, query) }
            return L01Fixtures.RoomGroup(id: group.id, title: group.title, rooms: rooms)
        }
    }

    private func createLabel(_ group: L01Fixtures.RoomGroup) -> CheinCopy {
        switch group.title.zh {
        case "信息": CheinCopy(zh: "在信息中创建频道", en: "在 Info Create channel in")
        case "聊天": CheinCopy(zh: "在聊天中创建频道", en: "在 Chat Create channel in")
        case "语音": CheinCopy(zh: "在语音中创建频道", en: "在 Voice Create channel in")
        default: CheinCopy(zh: "在\(group.title.zh)中创建频道", en: "Create a channel in \(group.title.en)")
        }
    }

    private func roomMatches(_ room: L01Fixtures.Room, _ query: String) -> Bool {
        [room.name.zh, room.name.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
    }

    private func roomRow(_ room: L01Fixtures.Room) -> some View {
        let read = session.readRooms.contains(room.id)
        return L01Hold(make: { session.channelHoldMenu() }) {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    session.consumeTap {
                    if room.kind == "voice" {
                        let message = room.id == "c1~voice"
                            ? CheinCopy(zh: "群主·老陈、林野 正在语音中", en: "Lao Chen, Lin Ye In voice chat")
                            : (room.speaking.isEmpty
                                ? CheinCopy(zh: "现在没有人，开个头吧", en: "No one’s here yet. Start it off")
                                : CheinCopy(zh: "\(room.speaking.map(\.zh).joined(separator: "、")) 正在语音中", en: "\(room.speaking.map(\.en).joined(separator: ", ")) In voice chat"))
                        let title = room.id == "c1~voice"
                            ? CheinCopy(zh: "加入「夜行语音」？", en: "Join “ Night Walk voice”?")
                            : CheinCopy(zh: "加入「\(room.name.zh)」？", en: "Join “\(room.name.en)”?")
                        session.askConfirm(L01Ask(
                            title: title,
                            message: message,
                            confirm: CheinCopy(zh: "加入语音", en: "Join voice"),
                            action: { session.toast(CheinCopy(zh: "已加入语音频道 · 麦克风已静音", en: "Joined voice channel · Mic muted")) }
                        ))
                    } else {
                        session.readRooms.insert(room.id)
                        session.readRooms = session.readRooms
                        session.open("channel-chat")
                    }
                    }
                } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: room.kind == "voice" ? "speaker.wave.2" : room.kind == "announce" ? "megaphone" : "number")
                        L01Text(room.name)
                            .font(.chein(.body, weight: !read && (room.unread > 0 || room.mention > 0) ? .semibold : .regular))
                            .foregroundStyle(!read && (room.unread > 0 || room.mention > 0) ? CheinColor.textPrimary : CheinColor.textSecondary)
                        Spacer(minLength: CheinSpace.side)
                        if room.kind == "announce" {
                            Image(systemName: "lock").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        }
                        if room.kind == "voice", !room.speaking.isEmpty {
                            Text((room.speaking.count == 2 ? CheinCopy(zh: "2 人", en: "2 people") : CheinCopy(zh: "\(room.speaking.count) 人", en: "\(room.speaking.count) people")).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        if !read, room.mention > 0 {
                            Text("\(room.mention)")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(minWidth: CheinRadius.l, minHeight: CheinRadius.l)
                                .background(CheinColor.destructive, in: Capsule())
                                .accessibilityLabel(Text((room.mention == 1 ? CheinCopy(zh: "1 条提及", en: "1 mentions") : CheinCopy(zh: "\(room.mention) 条提及", en: "\(room.mention) mentions")).text(lang)))
                        }
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01PressStyle())
                if room.kind == "voice" {
                    ForEach(room.speaking.indices, id: \.self) { i in
                        HStack {
                            L01Text(room.speaking[i]).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                            Spacer()
                            if i == 0 {
                                L01Text(CheinCopy(zh: "● 说话中", en: "● Speaking")).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.success)
                            }
                        }
                        .padding(.leading, CheinSpace.rowHeight)
                        .padding(.trailing, CheinSpace.side)
                        .padding(.vertical, CheinSpace.cardGap)
                    }
                }
            }
        }
    }

    private func quick(_ title: CheinCopy, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Image(systemName: symbol)
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L01PressStyle())
    }

    private func openServerMenu(_ server: L01Fixtures.Server) {
        var items: [L01MenuItem] = []
        if server.hasClub {
            items.append(L01MenuItem(title: CheinCopy(zh: "查看俱乐部主页", en: "View club page")) { session.open("club-detail") })
        }
        items.append(L01MenuItem(title: CheinCopy(zh: "创建频道", en: "Create channel")) { session.open("dc-channel-create") })
        items.append(L01MenuItem(title: CheinCopy(zh: "创建分类", en: "Create category")) { session.open("dc-category-create") })
        items.append(L01MenuItem(title: CheinCopy(zh: "活动与日历", en: "Events and calendar")) { session.open("dc-events") })
        items.append(L01MenuItem(title: CheinCopy(zh: "邀请好友", en: "Invite friends")) { session.presentSheet(.invite) })
        let muted = session.mutedServers.contains(server.id)
        items.append(L01MenuItem(title: muted ? CheinCopy(zh: "恢复通知", en: "Restore notifications") : CheinCopy(zh: "服务器免打扰", en: "Server Do Not Disturb")) {
            session.toggleServerMute(server.id)
        })
        items.append(L01MenuItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all as read")) { session.markServerRead(server.id) })
        items.append(L01MenuItem(title: CheinCopy(zh: "服务器设置", en: "Server settings")) { session.open("channel-info") })
        items.append(L01MenuItem(title: CheinCopy(zh: "通知中心", en: "Notification center")) { session.open("dc-notify") })
        items.append(L01MenuItem(title: CheinCopy(zh: "退出服务器", en: "Leave server"), destructive: true) {
            session.askConfirm(L01Ask(
                title: CheinCopy(zh: "退出「\(server.name.zh)」？", en: "Leave “\(server.name.en)”?"),
                message: CheinCopy(zh: "退出后不会再收到这个服务器的消息，可以随时重新加入。", en: "After leaving, you won't get messages from this server. You can rejoin anytime."),
                confirm: CheinCopy(zh: "退出", en: "Leave"),
                destructive: true,
                action: { session.leaveServer(server.id) }
            ))
        })
        session.menu = L01Menu(items: items)
    }
}

struct LoginRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer()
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
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        CheinField(CheinCopy(zh: "6 位验证码", en: "6 people Verification code").text(lang), text: $session.loginCode)
                        L01InlineButton(title: CheinCopy(zh: "获取验证码", en: "Get verification code")) {
                            session.toast(CheinCopy(zh: "验证码已发送", en: "Verification code sent"))
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: state == "submitting" ? "" : "登录", en: state == "submitting" ? "" : "Log in")) {
                    if state != "submitting" { session.open("me") }
                }
                .overlay {
                    if state == "submitting" {
                        ProgressView()
                            .tint(CheinColor.primaryText)
                            .accessibilityLabel(Text(CheinCopy(zh: "正在登录", en: "Signing in").text(lang)))
                    }
                }
                .allowsHitTesting(state != "submitting")
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple"), kind: .secondary) {
                    session.open("me")
                }
                .padding(.horizontal, CheinSpace.side)
                Text(legalLine)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .tint(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                    .environment(\.openURL, OpenURLAction { _ in
                        session.open("legal")
                        return .handled
                    })
            }
        }
        .onAppear {
            if (state == "error" || state == "submitting") && session.loginPhone.isEmpty {
                session.loginPhone = "138 0000 0000"
            }
        }
    }

    private var legalLine: AttributedString {
        var head = AttributedString(CheinCopy(zh: "登录即表示同意 ", en: "By logging in, you agree to ").text(lang))
        var terms = AttributedString(CheinCopy(zh: "用户协议", en: "User Agreement").text(lang))
        terms.link = URL(string: "chein://legal")
        let mid = AttributedString(lang == .en ? " and " : " 和 ")
        var privacy = AttributedString(CheinCopy(zh: "隐私政策", en: "Privacy policy").text(lang))
        privacy.link = URL(string: "chein://legal")
        head.append(terms)
        head.append(mid)
        head.append(privacy)
        return head
    }
}

struct L01RootChrome<Actions: View>: View {
    let title: CheinCopy
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.cardGap) {
                Spacer(minLength: 0)
                actions()
            }
            .padding(.horizontal, CheinSpace.side)
            L01Text(title)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

struct L01InlineButton: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L01PressStyle())
        .cheinHaptic(.light, trigger: taps)
    }
}

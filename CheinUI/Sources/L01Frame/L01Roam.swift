import CheinDesign
import Combine
import SwiftUI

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



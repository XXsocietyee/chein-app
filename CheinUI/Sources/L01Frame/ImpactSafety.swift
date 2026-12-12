import CheinDesign
import SwiftUI

struct ImpactMonthPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var month: L01Fixtures.Month { state == "first-month" ? L01Fixtures.monthFirst : L01Fixtures.monthNormal }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01PushedHeader(title: CheinCopy(zh: "本月足迹", en: "This month")) {
                    L01IconButton(system: "square.and.arrow.up", label: CheinCopy(zh: "分享本月足迹卡", en: "Share this month's card")) {
                        session.sheet = .impactCard
                    }
                }
                L01Text(CheinCopy(zh: "2026 年 12 月 · 上海", en: "December 2026 · Shanghai"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                if state == "empty" {
                    L01Empty(
                        title: CheinCopy(zh: "这个月还没有出门", en: "You haven't been out this month"),
                        detail: CheinCopy(zh: "走一段路，这里会记下你光顾的小店、发现的老建筑和一起走过的人。", en: "Walk a little, and this page will remember the shops you visited, the old buildings you found, and the people you walked with."),
                        actionTitle: CheinCopy(zh: "开始漫游", en: "Start roaming")
                    ) { session.open("roam") }
                    Button { session.open("impact-memory") } label: {
                        L01Text(CheinCopy(zh: "看看大家的老城记忆地图", en: "See everyone's Old City Memory map"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CheinSpace.side)
                } else {
                    hero
                    spark
                    metrics
                    if state == "first-month" {
                        L01Card {
                            L01Text(CheinCopy(zh: "你在城瘾的第一个月", en: "Your first month on Chein"))
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                            L01Text(CheinCopy(zh: "数字还小，但每一步都算数。多走几次，这一页会越来越满。", en: "The numbers are still small, but every step counts. Walk a few more times and this page fills up."))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    shops
                    heritage
                    club
                    L01Button(title: CheinCopy(zh: "分享本月足迹卡", en: "Share this month's card")) { session.sheet = .impactCard }
                        .padding(.horizontal, CheinSpace.side)
                    L01Button(title: CheinCopy(zh: "本月路线", en: "This month's routes"), kind: .secondary) { session.open("roam-history") }
                        .padding(.horizontal, CheinSpace.side)
                    Button { session.open("tools-monthly-recap") } label: {
                        L01Text(CheinCopy(zh: "查看完整月度数据", en: "See the full monthly numbers"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
    }

    private var hero: some View {
        let whole = Int(month.km)
        let dec = Int((month.km - Double(whole)) * 10)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01Text(CheinCopy(zh: "这个月你走了", en: "This month you walked"))
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                Text("\(whole)")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(".\(dec)")
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
                Text("km")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            L01Text(CheinCopy(
                zh: "光顾了 \(month.shops) 家独立小店",
                en: "and supported \(month.shops) independent \(month.shops == 1 ? "shop" : "shops")"
            ))
            .font(.chein(.title3))
            .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private var spark: some View {
        let maxValue = max(month.daily.max() ?? 1, 1)
        return VStack(spacing: CheinSpace.cardGap) {
            HStack(alignment: .bottom, spacing: CheinRadius.xs / 2) {
                ForEach(0..<31, id: \.self) { day in
                    let value = day < month.daily.count ? month.daily[day] : 0
                    let future = day >= month.daily.count
                    Capsule()
                        .fill(future ? Color.clear : (value == 0 ? CheinColor.textTertiary : CheinColor.textPrimary))
                        .frame(height: future ? CheinRadius.xs : max(CheinRadius.xs, CheinSpace.rowHeight * CGFloat(value / maxValue)))
                        .overlay(alignment: .bottom) {
                            if future {
                                Rectangle().fill(CheinColor.textTertiary).frame(height: 1)
                            }
                        }
                }
            }
            .frame(height: CheinSpace.rowHeight, alignment: .bottom)
            HStack {
                L01Text(CheinCopy(zh: "12月1日", en: "Dec 1"))
                Spacer()
                L01Text(CheinCopy(zh: "今天", en: "Today"))
                Spacer()
                L01Text(CheinCopy(zh: "12月31日", en: "Dec 31"))
            }
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var metrics: some View {
        HStack(spacing: CheinSpace.cardGap) {
            metric("\(month.years)", CheinCopy(zh: "建筑年份", en: "Building years"))
            metric("\(month.club)", CheinCopy(zh: "俱乐部同行", en: "Club walks"))
            metric("\(month.lit)", CheinCopy(zh: "新点亮街区", en: "New blocks"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func metric(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var shops: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01SectionHead(title: CheinCopy(zh: "你光顾的独立小店", en: "Independent shops you visited"))
            L01Text(CheinCopy(zh: "每一站都是店主自己开的小店。你走进去，城市就多了一点生意。", en: "Every stop is a shop the owner runs themselves. When you walk in, the city gets a little more business."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            ForEach(month.list) { shop in
                Button { session.open(shop.page) } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(CheinColor.secondaryFill)
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        VStack(alignment: .leading, spacing: 0) {
                            L01Text(shop.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            L01Text(shop.whereText).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                            L01Text(shop.did).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        }
                        Spacer(minLength: CheinSpace.side)
                        VStack(alignment: .trailing, spacing: 0) {
                            L01Text(shop.when).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            if shop.visits > 1 {
                                L01Text(CheinCopy(zh: "去了 \(shop.visits) 次", en: "\(shop.visits) visits"))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
            L01Text(CheinCopy(zh: "「独立小店」指非连锁、由店主自己经营的门店：入驻时由商家申报，城瘾到店核实后才会标注。", en: "An independent shop is not a chain. The owner runs it, declares it when they join, and Chein labels it only after an in-person check."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var heritage: some View {
        let list = state == "first-month" ? Array(L01Fixtures.buildings.prefix(2)) : L01Fixtures.buildings
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01SectionHead(title: CheinCopy(zh: "老城记忆", en: "Old City Memory"))
            Button { session.open("impact-memory") } label: {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L01Text(CheinCopy(
                        zh: "你发现了 \(month.years) 个建筑年份，已收入「老城记忆」地图",
                        en: "You uncovered \(month.years) building years, now part of the Old City Memory map"
                    ))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CheinColor.secondaryFill).frame(height: CheinRadius.xs)
                            ForEach(list) { building in
                                Circle()
                                    .fill(building.confirmed ? CheinColor.warning : CheinColor.ground)
                                    .overlay(Circle().stroke(CheinColor.warning, lineWidth: 1))
                                    .frame(width: CheinRadius.s, height: CheinRadius.s)
                                    .position(x: geo.size.width * yearPosition(building.year), y: CheinRadius.xs)
                            }
                        }
                    }
                    .frame(height: CheinSpace.side)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func yearPosition(_ year: Int) -> CGFloat {
        let span = CGFloat(1950 - 1860)
        return min(1, max(0, CGFloat(year - 1860) / span))
    }

    private var club: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01SectionHead(title: CheinCopy(zh: "和俱乐部一起走", en: "Walk with a club"))
            if month.club == 0 {
                L01Card {
                    L01Text(CheinCopy(zh: "夜里结伴走更安心，也更好玩。找一个附近的俱乐部，下次一起出发。", en: "Walking together at night is safer, and more fun. Find a club nearby and set out together next time."))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                    L01Button(title: CheinCopy(zh: "找俱乐部", en: "Find a club"), kind: .secondary) { session.open("clubs") }
                }
            } else if let club = L01Fixtures.clubs.first {
                Button { session.open("club-detail") } label: {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L01Text(CheinCopy(
                            zh: "你和\(club.name.zh)一起走了 \(month.club) 次",
                            en: "You walked with \(club.name.en) \(month.club) times"
                        ))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        L01Text(CheinCopy(zh: "12月3日 · 外滩源", en: "Dec 3 · Bund Origin")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        L01Text(CheinCopy(zh: "12月6日 · 苏州河", en: "Dec 6 · Suzhou Creek")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        L01Text(CheinCopy(zh: "12月10日 · 北外滩", en: "Dec 10 · North Bund")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }
}

struct ImpactCardSheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var month: L01Fixtures.Month {
        session.state(for: "impact-month") == "first-month" ? L01Fixtures.monthFirst : L01Fixtures.monthNormal
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "本月足迹卡", en: "This month's card"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    Text("CHEIN · 城瘾").font(.chein(.caption, weight: .bold))
                    Spacer()
                    Text(lang == .en ? "DEC 2026" : "2026.12").font(.chein(.caption, weight: .bold))
                }
                .foregroundStyle(CheinColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                    Text(String(format: "%.1f", month.km)).font(.chein(.largeTitle, weight: .bold))
                    Text("km").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textSecondary)
                }
                .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(
                    zh: "一路光顾了 \(month.shops) 家独立小店",
                    en: "and \(month.shops) independent shops along the way"
                ))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                HStack {
                    cardStat("\(month.years)", CheinCopy(zh: "建筑年份", en: "building years"))
                    cardStat("\(month.club)", CheinCopy(zh: "俱乐部同行", en: "club walks"))
                    cardStat("\(month.lit)", CheinCopy(zh: "新街区", en: "new blocks"))
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(CheinCopy(
                zh: "足迹卡：\(month.km) 公里，\(month.shops) 家独立小店，\(month.years) 个建筑年份",
                en: "Share card: \(month.km) km, \(month.shops) independent shops, \(month.years) building years"
            ).text(lang)))
            let targets = [
                CheinCopy(zh: "微信好友", en: "WeChat friends"),
                CheinCopy(zh: "朋友圈", en: "Moments"),
                CheinCopy(zh: "小红书", en: "Xiaohongshu"),
                CheinCopy(zh: "保存图片", en: "Save image")
            ]
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                ForEach(targets.indices, id: \.self) { i in
                    Button {
                        session.toast(CheinCopy(zh: "已准备：\(targets[i].zh)", en: "Ready: \(targets[i].en)"))
                    } label: {
                        L01Text(targets[i])
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            L01Text(CheinCopy(zh: "卡片不显示具体路线、家附近的位置和时间，只显示本月总数。", en: "The card shows only this month's totals. It hides the route, anything near home, and the time."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
        }
    }

    private func cardStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ImpactMemoryPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private let eras: [(Int, Int)] = [(0, 9999), (0, 1899), (1900, 1929), (1930, 9999)]
    private let decades = [1860, 1870, 1880, 1890, 1900, 1910, 1920, 1930, 1940, 1950, 1960, 1970]

    private var mine: [L01Fixtures.Building] { state == "mine-empty" ? [] : L01Fixtures.buildings }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01PushedHeader(title: CheinCopy(zh: "老城记忆", en: "Old City Memory")) {
                    L01IconButton(system: "info.circle", label: CheinCopy(zh: "贡献怎么被使用", en: "How contributions are used")) {
                        session.toast(CheinCopy(zh: "向下滑动查看说明", en: "Scroll down for the explanation"))
                    }
                }
                L01Text(CheinCopy(zh: "玩家在门牌、奠基石和铭牌上读到的年份，一点点拼出这座城的年轮。", en: "Years players read on doorplates, foundation stones and plaques slowly draw the rings of this city."))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                map
                legend
                L01Segments(
                    titles: [
                        CheinCopy(zh: "全部", en: "All"),
                        CheinCopy(zh: "1900 前", en: "Before 1900"),
                        CheinCopy(zh: "1900–1929", en: "1900–1929"),
                        CheinCopy(zh: "1930 后", en: "1930 on")
                    ],
                    index: $session.memoryEra
                )
                stats
                histogram
                contributions
                how
                creditControls
            }
        }
        .onAppear {
            if state != "mine-empty", session.memoryID == nil { session.memoryID = "m8" }
        }
    }

    private var creditControls: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            CheinRow(CheinCopy(zh: "署名方式", en: "How you are credited").text(lang), value: creditValue.text(lang)) {
                    session.menu = L01Menu(
                        title: CheinCopy(zh: "在地图上怎么署名", en: "How your name appears on the map"),
                        items: [
                            L01MenuItem(title: CheinCopy(zh: "显示我的昵称", en: "Show my nickname")) {
                                session.creditAnonymous = false
                                session.toast(CheinCopy(zh: "署名：探索者", en: "Credit: Explorer"))
                            },
                            L01MenuItem(title: CheinCopy(zh: "匿名", en: "Anonymous")) {
                                session.creditAnonymous = true
                                session.toast(CheinCopy(zh: "之后的贡献将匿名显示", en: "Later contributions will be anonymous"))
                            }
                        ]
                    )
                }
                Button {
                    session.ask = L01Ask(
                        title: CheinCopy(zh: "撤回全部贡献？", en: "Withdraw every contribution?"),
                        message: CheinCopy(zh: "你发现的年份会从地图上移除；已经被其他玩家确认的年份会保留，但不再显示你的署名。", en: "Years you found leave the map. Years other players already confirmed stay, but your name comes off them."),
                        confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                        destructive: true
                    ) {
                        session.withdrawn = true
                        session.memoryID = nil
                        session.toast(CheinCopy(zh: "已撤回，地图会在几分钟内更新", en: "Withdrawn. The map updates in a few minutes"))
                    }
                } label: {
                    Text(CheinCopy(zh: "撤回我的全部贡献", en: "Withdraw all my contributions").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(.plain)
                .disabled(session.withdrawn || mine.isEmpty)
        }
    }

    private var creditValue: CheinCopy {
        session.creditAnonymous ? CheinCopy(zh: "匿名", en: "Anonymous") : CheinCopy(zh: "探索者", en: "Explorer")
    }

    private var map: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.accent.opacity(0.18)
                ForEach(visibleCommunity) { dot in
                    Button { session.memoryID = session.memoryID == dot.id ? nil : dot.id } label: {
                        Circle().fill(CheinColor.warning.opacity(0.7)).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .position(x: geo.size.width * dot.x, y: geo.size.height * dot.y)
                    .accessibilityLabel(Text(CheinCopy(zh: "社区贡献：\(dot.year) 年", en: "Community find: \(dot.year)").text(lang)))
                }
                ForEach(visibleMine) { building in
                    Button { session.memoryID = session.memoryID == building.id ? nil : building.id } label: {
                        Circle()
                            .fill(building.confirmed ? CheinColor.warning : CheinColor.ground)
                            .overlay(Circle().stroke(CheinColor.warning, lineWidth: 2))
                            .frame(width: CheinRadius.s, height: CheinRadius.s)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .position(x: geo.size.width * building.x, y: geo.size.height * building.y)
                    .accessibilityLabel(Text(CheinCopy(zh: "你的发现：\(building.name.zh) \(building.year) 年", en: "Your find: \(building.name.en) \(building.year)").text(lang)))
                }
                popup
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(height: CheinSpace.rowHeight * 5)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var era: (Int, Int) { eras[min(session.memoryEra, eras.count - 1)] }

    private func inEra(_ year: Int) -> Bool { year >= era.0 && year <= era.1 && !session.withdrawn }

    private var visibleCommunity: [L01Fixtures.MemoryDot] { L01Fixtures.community.filter { inEra($0.year) } }
    private var visibleMine: [L01Fixtures.Building] { mine.filter { inEra($0.year) } }

    @ViewBuilder
    private var popup: some View {
        if let id = session.memoryID, let building = mine.first(where: { $0.id == id }) {
            popCard(year: building.year, title: building.name, detail: CheinCopy(
                zh: "你在 \(building.found.zh) 发现 · \(building.confirmed ? "已确认" : "等待第 2 位玩家确认")",
                en: "You found it on \(building.found.en) · \(building.confirmed ? "confirmed" : "waiting for a second player")"
            ), mine: true)
        } else if let id = session.memoryID, let dot = L01Fixtures.community.first(where: { $0.id == id }) {
            popCard(
                year: dot.year,
                title: CheinCopy(zh: "其他玩家的发现", en: "Found by other players"),
                detail: CheinCopy(zh: "\(dot.count) 位玩家确认", en: "Confirmed by \(dot.count) players"),
                mine: false
            )
        }
    }

    private func popCard(year: Int, title: CheinCopy, detail: CheinCopy, mine: Bool) -> some View {
        HStack(spacing: CheinSpace.side) {
            Text("\(year)")
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(mine ? CheinColor.warning : CheinColor.sealInk)
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: CheinSpace.side)
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var legend: some View {
        HStack(spacing: CheinSpace.side) {
            legendDot(CheinColor.warning, CheinCopy(zh: "你的发现", en: "Your finds"))
            legendDot(CheinColor.warning.opacity(0.7), CheinCopy(zh: "其他玩家", en: "Other players"))
            legendDot(CheinColor.ground, CheinCopy(zh: "待确认", en: "Pending"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func legendDot(_ color: Color, _ title: CheinCopy) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Circle().fill(color).frame(width: CheinRadius.xs, height: CheinRadius.xs)
            L01Text(title).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
        }
    }

    private var stats: some View {
        HStack(spacing: CheinSpace.side) {
            stat("3,482", CheinCopy(zh: "个年份已上图", en: "years on the map"))
            stat("1,206", CheinCopy(zh: "位玩家贡献", en: "contributors"))
            stat("\(session.withdrawn ? 0 : mine.count)", CheinCopy(zh: "来自你", en: "from you"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var histogram: some View {
        let mineCounts = decades.map { decade in mine.filter { $0.year >= decade && $0.year < decade + 10 }.count }
        let communityCounts = decades.map { decade in L01Fixtures.community.filter { $0.year >= decade && $0.year < decade + 10 }.count }
        let maxBar = max((0..<decades.count).map { communityCounts[$0] + mineCounts[$0] }.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .firstTextBaseline) {
                L01Text(CheinCopy(zh: "上海的年轮", en: "Shanghai's rings"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                L01Text(CheinCopy(zh: "按年代", en: "by decade"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            HStack(alignment: .bottom, spacing: CheinRadius.xs / 2) {
                ForEach(decades.indices, id: \.self) { i in
                    let total = communityCounts[i] + (session.withdrawn ? 0 : mineCounts[i])
                    Capsule()
                        .fill(CheinColor.warning.opacity(0.34))
                        .frame(height: max(CheinRadius.xs, CheinSpace.rowHeight * 2 * CGFloat(total) / CGFloat(maxBar)))
                }
            }
            .frame(height: CheinSpace.rowHeight * 2, alignment: .bottom)
            .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinRadius.xs / 2) {
                ForEach(decades.indices, id: \.self) { i in
                    Text(i % 3 == 0 ? "\(decades[i])" : "")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var contributions: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            let confirmed = mine.filter(\.confirmed).count
            L01SectionHead(
                title: CheinCopy(zh: "你的贡献", en: "Your contributions"),
                actionTitle: mine.isEmpty ? nil : CheinCopy(zh: "\(confirmed) 个已确认", en: "\(confirmed) confirmed")
            )
            if mine.isEmpty || session.withdrawn {
                L01Text(CheinCopy(zh: "你还没有贡献年份。下次走到老建筑门口，留意门楣、奠基石或铭牌上的数字，打卡时拍下来就会出现在这里。", en: "You haven't contributed a year yet. Next time you reach an old building, look for a number on the lintel, foundation stone or plaque, and photograph it when you check in."))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "试试「老建筑年份线索」", en: "Try the old-building year clue")) { session.open("topic-detail") }
                    .padding(.horizontal, CheinSpace.side)
            } else {
                ForEach(mine) { building in
                    HStack(spacing: CheinSpace.side) {
                        Text("\(building.year)")
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.warning)
                            .frame(minWidth: CheinSpace.rowHeight, alignment: .leading)
                        VStack(alignment: .leading, spacing: 0) {
                            L01Text(building.name).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                            L01Text(CheinCopy(
                                zh: "\(building.found.zh) · \(building.confirmed ? "已确认" : "等待第 2 位玩家确认")",
                                en: "\(building.found.en) · \(building.confirmed ? "confirmed" : "waiting for a second player")"
                            ))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        }
                        Spacer(minLength: CheinSpace.side)
                        Text((building.confirmed ? CheinCopy(zh: "已上图", en: "On the map") : CheinCopy(zh: "待确认", en: "Pending")).text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(building.confirmed ? CheinColor.success : CheinColor.textSecondary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                }
            }
        }
    }

    private var how: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01SectionHead(title: CheinCopy(zh: "你的贡献怎么被使用", en: "How your contributions are used"))
            howRow("1", CheinCopy(zh: "收录什么", en: "What we keep"), CheinCopy(zh: "只收录你在打卡照片里读到的年份，和这栋建筑的大致位置。", en: "Only the year you read in a check-in photo, and the building's rough location."))
            howRow("2", CheinCopy(zh: "怎么确认", en: "How it is confirmed"), CheinCopy(zh: "至少 2 位玩家拍到同一个年份才会上图。还没对上的标「待确认」，不会算你答错。", en: "A year goes on the map only after at least 2 players photograph it. Unmatched years stay pending. They are never marked wrong."))
            howRow("3", CheinCopy(zh: "不收录什么", en: "What we leave out"), CheinCopy(zh: "照片里的人脸和车牌上传前会自动打码；你的轨迹、到达时间和账号信息都不进入这张地图。", en: "Faces and license plates are masked before upload. Your trail, arrival time and account never enter this map."))
            howRow("4", CheinCopy(zh: "用在哪里", en: "Where it is used"), CheinCopy(zh: "地图对所有玩家免费开放。我们不出售这些数据，也不拿来做广告。如果档案馆或学校想用于研究，会先在这里告诉你，你可以退出。", en: "The map is free for every player. We do not sell this data or use it for ads. If an archive or a school wants it for research, we will tell you here first, and you can opt out."))
        }
    }

    private func howRow(_ index: String, _ title: CheinCopy, _ detail: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Text(index)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinRadius.l, height: CheinRadius.l)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct SafetySharePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var noContacts: Bool { state == "no-contacts" }
    private var contact: L01Fixtures.Contact { L01Fixtures.contacts[min(session.safetyPick, L01Fixtures.contacts.count - 1)] }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01PushedHeader(title: CheinCopy(zh: "夜行安全", en: "Night safety"))
                if session.sharing { manage } else { form }
                footer
            }
        }
        .onAppear {
            if state == "sharing" { session.sharing = true }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            shareIntro
            durationBlock
            visibilityBlock
        }
    }

    private var shareIntro: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "把实时路线分享给朋友", en: "Share your live route with a friend"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
            L01Text(CheinCopy(zh: "夜里走路时，让一个信任的人知道你在哪。只有对方能看到，结束后立刻停止。", en: "When you walk at night, let someone you trust know where you are. Only they can see it, and it stops the moment you end it."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            L01Text(CheinCopy(zh: "分享给", en: "Share with"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            if noContacts {
                L01Text(CheinCopy(zh: "还没有可以分享的好友。加一位好友，或设置一位紧急联系人。", en: "No one to share with yet. Add a friend, or set an emergency contact."))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "添加联系人", en: "Add a contact"), kind: .secondary) { session.open("im-new") }
                    .padding(.horizontal, CheinSpace.side)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(L01Fixtures.contacts.indices, id: \.self) { i in
                            person(L01Fixtures.contacts[i], on: session.safetyPick == i) { session.safetyPick = i }
                        }
                        Button { session.open("im-new") } label: {
                            VStack(spacing: 0) {
                                Image(systemName: "plus")
                                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                    .background(CheinColor.secondaryFill, in: Circle())
                                L01Text(CheinCopy(zh: "更多", en: "More")).font(.chein(.footnote)).foregroundStyle(CheinColor.textPrimary)
                                L01Text(CheinCopy(zh: "通讯录", en: "Contacts")).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
    }

    private var durationBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "共享多久", en: "How long"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            L01Segments(
                titles: [
                    CheinCopy(zh: "到达终点", en: "Until I arrive"),
                    CheinCopy(zh: "1 小时", en: "1 hour"),
                    CheinCopy(zh: "直到我关闭", en: "Until I stop")
                ],
                index: $session.safetyDur
            )
            L01Text(durationNote)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var visibilityBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "对方能看到", en: "What they can see"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            seeRow(CheinCopy(zh: "实时路线", en: "Live route"), CheinCopy(zh: "你走过的路和现在的位置", en: "The path you walked and where you are now"), locked: true, on: true) {}
            seeRow(CheinCopy(zh: "手机电量", en: "Battery"), CheinCopy(zh: "电量低于 15% 时也会提醒对方", en: "They are also told when the battery drops below 15%"), locked: false, on: session.seeBattery) {
                session.seeBattery.toggle()
            }
            seeRow(CheinCopy(zh: "预计到达时间", en: "Estimated arrival"), CheinCopy(zh: "按你的步速估算", en: "Estimated from your pace"), locked: false, on: session.seeETA) {
                session.seeETA.toggle()
            }
            if !noContacts { preview }
            L01Button(
                title: CheinCopy(zh: "开始共享", en: "Start sharing"),
                enabled: !noContacts,
                disabledReason: noContacts ? CheinCopy(zh: "还没有可以分享的好友", en: "No one to share with yet") : nil,
                haptic: .success
            ) {
                session.sharing = true
                session.toast(CheinCopy(zh: "已开始与\(contact.name.zh)共享", en: "Sharing with \(contact.name.en)"))
            }
            .padding(.horizontal, CheinSpace.side)
            L01Text(CheinCopy(zh: "城瘾不会把你的位置给其他任何人。共享结束后，这段路线 24 小时内从服务器删除。", en: "Chein does not give your location to anyone else. After sharing ends, this route is deleted from the server within 24 hours."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
            sos
        }
    }

    private var durationNote: CheinCopy {
        switch session.safetyDur {
        case 0: CheinCopy(zh: "到达外滩源后自动结束", en: "Ends automatically when you reach the Bund Origin")
        case 1: CheinCopy(zh: "1 小时后自动结束", en: "Ends automatically after 1 hour")
        default: CheinCopy(zh: "一直共享，直到你关闭；每过 1 小时会提醒你一次", en: "Keeps sharing until you turn it off — we'll remind you every hour")
        }
    }

    private func person(_ item: L01Fixtures.Contact, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(item.glyph)
                    .font(.chein(.title3, weight: .bold))
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                L01Text(item.name).font(.chein(.footnote)).foregroundStyle(CheinColor.textPrimary)
                L01Text(item.role).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(minWidth: CheinHit.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func seeRow(_ title: CheinCopy, _ detail: CheinCopy, locked: Bool, on: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: CheinSpace.side)
            if locked {
                L01Text(CheinCopy(zh: "始终包含", en: "Always included"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            } else {
                Button(action: action) {
                    Text(on ? CheinCopy(zh: "开", en: "On").text(lang) : CheinCopy(zh: "关", en: "Off").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(title.text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var preview: some View {
        let who = contact.name
        var zh = "探索者 正在夜行，和你共享了实时路线。"
        var en = "Explorer is walking at night and shared their live route with you."
        if session.seeETA {
            zh += "预计 21:40 到达外滩源。"
            en += " Expected at the Bund Origin around 21:40."
        }
        if session.seeBattery {
            zh += "手机电量 64%。"
            en += " Battery 64%."
        }
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01Text(CheinCopy(zh: "\(who.zh) 会收到", en: "\(who.en) will receive"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            L01Text(CheinCopy(zh: zh, en: en))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var manage: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Card {
                L01Text(CheinCopy(zh: "正在与\(contact.name.zh)共享", en: "Sharing with \(contact.name.en)"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "\(contact.name.zh) 2 分钟前看过你的路线", en: "\(contact.name.en) viewed your route 2 min ago"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                remain
            }
            L01Button(title: CheinCopy(zh: "我已安全到达", en: "I'm safely there"), haptic: .success) {
                let name = contact.name
                session.sharing = false
                session.toast(CheinCopy(zh: "已告诉\(name.zh)：你安全到达了", en: "Told \(name.en) you got there safely"))
            }
            .padding(.horizontal, CheinSpace.side)
            if session.safetyDur == 1 {
                L01Button(title: CheinCopy(zh: "延长 30 分钟", en: "Extend 30 minutes"), kind: .secondary) {
                    session.shareMinutes += 30
                    session.toast(CheinCopy(zh: "已延长 30 分钟", en: "Extended by 30 minutes"))
                }
                .padding(.horizontal, CheinSpace.side)
            }
            L01Button(title: CheinCopy(zh: "停止共享", en: "Stop sharing"), kind: .secondary) {
                session.ask = L01Ask(
                    title: CheinCopy(zh: "停止共享？", en: "Stop sharing?"),
                    message: CheinCopy(zh: "对方会立刻看不到你的位置，并收到一条「已停止共享」的通知。", en: "They lose your location immediately and get a notice that sharing stopped."),
                    confirm: CheinCopy(zh: "停止共享", en: "Stop sharing"),
                    destructive: true
                ) {
                    let name = contact.name
                    session.sharing = false
                    session.toast(CheinCopy(zh: "已停止与\(name.zh)共享", en: "Stopped sharing with \(name.en)"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            sos
        }
    }

    @ViewBuilder
    private var remain: some View {
        switch session.safetyDur {
        case 0:
            L01Text(CheinCopy(zh: "到达外滩源后自动结束", en: "Until you arrive at the Bund Origin"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
        case 2:
            L01Text(CheinCopy(zh: "直到你关闭", en: "Until you stop"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
        default:
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                Text("\(session.shareMinutes)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "分钟后结束", en: "min left"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
    }

    private var sos: some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: 0) {
                L01Text(CheinCopy(zh: "遇到危险", en: "If you are in danger"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "请先报警，再告诉朋友。", en: "Call the police first, then tell a friend."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: CheinSpace.side)
            Button {
                session.ask = L01Ask(
                    title: CheinCopy(zh: "拨打 110？", en: "Call 110?"),
                    message: CheinCopy(zh: "将用电话拨打 110。通话时，你的实时路线会继续分享给已选的朋友。", en: "This places a phone call to 110. While you talk, your live route keeps sharing with the friend you chose."),
                    confirm: CheinCopy(zh: "拨打 110", en: "Call 110"),
                    destructive: true
                ) {
                    session.toast(CheinCopy(zh: "正在呼叫 110（演示）", en: "Calling 110 (demo)"))
                }
            } label: {
                Text(CheinCopy(zh: "拨打 110", en: "Call 110").text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.destructive, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            L01LinkRow(title: CheinCopy(zh: "附近可见与位置模糊", en: "Nearby visibility and blur")) { session.open("privacy-nearby") }
            L01LinkRow(title: CheinCopy(zh: "黑名单", en: "Blocked")) { session.open("blocked-users") }
            L01LinkRow(title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open("report-list") }
        }
    }
}

struct PrivacyNearbyPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01PushedHeader(title: CheinCopy(zh: "附近可见", en: "Nearby visibility"))
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后管理谁能在附近看到你", en: "Sign in to choose who can see you nearby"))
                } else {
                    bodyContent
                }
            }
        }
        .onAppear {
            if state == "visible" { session.nearbyWho = max(session.nearbyWho, 1) }
            if state == "normal" { session.nearbyWho = 0 }
        }
    }

    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "「附近的局」能帮你找到一起走的人。是否出现在里面，由你决定，默认不出现。", en: "Nearby games can help you find people to walk with. You decide whether you appear. By default, you don't."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            fuzz
            L01Text(CheinCopy(zh: "别人只能看到一个约 200 米的范围，圆心还会随机偏移，看不出你在哪栋楼；位置每 15 分钟才更新一次，看不出你往哪走。", en: "Other people only see a blur of about 200 meters. The center shifts at random, so they can't tell which building you're in. It updates every 15 minutes, so they can't tell which way you're walking."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: 0) {
                L01SectionHead(title: CheinCopy(zh: "谁可以在附近看到我", en: "Who can see me nearby"))
                whoRow(0, CheinCopy(zh: "没有人", en: "Nobody"), CheinCopy(zh: "默认。附近的局里不会出现你", en: "Default. You don't appear in nearby games"))
                whoRow(1, CheinCopy(zh: "好友", en: "Friends"), CheinCopy(zh: "只有互相关注的好友能看到你在附近", en: "Only friends you follow each other with"))
                whoRow(2, CheinCopy(zh: "俱乐部成员", en: "Club members"), CheinCopy(zh: "同一个俱乐部的成员能看到你在附近", en: "Members of the same club"))
            }
            VStack(alignment: .leading, spacing: 0) {
            L01SectionHead(title: CheinCopy(zh: "夜间", en: "At night"))
            toggleRow(CheinCopy(zh: "夜里漫游时隐藏我", en: "Hide me on night roams"), CheinCopy(zh: "每晚 21:00 – 次日 06:00 开始漫游后，附近的人看不到你", en: "From 21:00 to 06:00, people nearby can't see you once a roam starts"), on: session.hideNight) {
                session.hideNight.toggle()
                session.toast(session.hideNight ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "已关闭", en: "Off"))
            }
            toggleRow(CheinCopy(zh: "漫游时一律隐藏", en: "Always hide while roaming"), CheinCopy(zh: "只要在漫游，任何时间都不出现在附近", en: "While a roam is on, you never appear nearby"), on: session.hideRoam) {
                session.hideRoam.toggle()
                session.toast(session.hideRoam ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "已关闭", en: "Off"))
            }
            L01LinkRow(title: CheinCopy(zh: "分享实时路线给朋友", en: "Share a live route with a friend"), subtitle: CheinCopy(zh: "只给你选的人看，和「附近」无关", en: "Only the person you pick. Unrelated to Nearby")) { session.open("safety-share") }
            }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01SectionHead(title: CheinCopy(zh: "举报与拉黑", en: "Report and block"))
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                explain(
                    CheinCopy(zh: "拉黑", en: "Block"),
                    CheinCopy(zh: "对方马上看不到你：不出现在对方的「附近」，看不到你的帖文和组局，不能私信你。对方不会收到通知。", en: "They stop seeing you right away: not in their Nearby, not your posts or games, and they can't message you. They are not notified.")
                )
                explain(
                    CheinCopy(zh: "举报", en: "Report"),
                    CheinCopy(zh: "在对方主页、消息或「附近的局」里长按即可举报。24 小时内处理，对方看不到是谁举报的，可以同时拉黑。紧急情况请直接拨打 110。", en: "Long-press their profile, a message, or a nearby game to report. We handle it within 24 hours. They never see who reported, and you can block at the same time. In an emergency, call 110.")
                )
            }
            .padding(.horizontal, CheinSpace.side)
            Button { session.open("report") } label: {
                Text(CheinCopy(zh: "举报", en: "Report").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
            L01LinkRow(title: CheinCopy(zh: "黑名单", en: "Blocked")) { session.open("blocked-users") }
            L01LinkRow(title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open("report-list") }
            }
        }
    }

    private var fuzz: some View {
        HStack(spacing: CheinSpace.cardGap) {
            fuzzCard(CheinCopy(zh: "你的真实位置", en: "Your real location"), CheinCopy(zh: "只有你自己能看到", en: "Only you can see this"), hidden: false)
            fuzzCard(
                CheinCopy(zh: "别人看到的", en: "What others see"),
                session.nearbyWho == 0 ? CheinCopy(zh: "没有人能看到你", en: "Nobody can see you") : CheinCopy(zh: "一个模糊范围 · 约 200 米", en: "A blur of about 200 m"),
                hidden: session.nearbyWho == 0
            )
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func fuzzCard(_ title: CheinCopy, _ detail: CheinCopy, hidden: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ZStack {
                CheinColor.accent.opacity(hidden ? 0.05 : 0.25)
                if hidden {
                    L01Text(CheinCopy(zh: "已隐藏", en: "Hidden"))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                } else {
                    Circle()
                        .fill(CheinColor.primaryFill)
                        .frame(width: CheinRadius.m, height: CheinRadius.m)
                        .overlay(Circle().stroke(CheinColor.accent, lineWidth: CheinRadius.xs / 2))
                }
            }
            .frame(height: CheinSpace.rowHeight * 2)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            L01Text(title).font(.chein(.footnote, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(detail).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func whoRow(_ index: Int, _ title: CheinCopy, _ detail: CheinCopy) -> some View {
        let on = session.nearbyWho == index
        return Button {
            session.nearbyWho = index
            let toast: CheinCopy
            switch index {
            case 0: toast = CheinCopy(zh: "附近没有人能看到你", en: "Nobody nearby can see you")
            case 1: toast = CheinCopy(zh: "好友可以看到你 · 约 200 米范围", en: "Visible to: Friends · about 200 m")
            default: toast = CheinCopy(zh: "俱乐部成员可以看到你 · 约 200 米范围", en: "Visible to: Club members · about 200 m")
            }
            session.toast(toast)
        } label: {
            HStack(spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                Circle()
                    .stroke(CheinColor.textPrimary, lineWidth: 2)
                    .frame(width: CheinRadius.l, height: CheinRadius.l)
                    .overlay {
                        if on {
                            Circle().fill(CheinColor.primaryFill).padding(CheinRadius.xs / 2)
                        }
                    }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func toggleRow(_ title: CheinCopy, _ detail: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                Text(on ? CheinCopy(zh: "开", en: "On").text(lang) : CheinCopy(zh: "关", en: "Off").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
    }

    private func explain(_ title: CheinCopy, _ detail: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01Text(title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

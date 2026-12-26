import CheinDesign
import CheinRoute
import SwiftUI

/// 本月足迹 from the live monthly recap (`L01FrameData.l01Month`). Same page rhythm as the prototype body
/// (hero number, 每日 chart card, three flat stats, a grouped list, the 本月路线 / 完整月度数据 rows), but only facts the
/// recap really returns: routes, places and stamps of this Shanghai month and the route records themselves.
/// Distance, independent shops, building years and club walks have no source yet, so they are not shown.
struct L01ImpactMonthLiveBody: View {
    let month: L01LiveMonth
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 112
    @State private var grown = false
    /// Hero number as it counts up (prototype bind: 0 → total over 900 ms, ease-out cubic).
    @State private var shownRoutes = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero.padding(.top, CheinRadius.xs)
            if Self.showsDays(month) {
                G1BDailyChart(
                    title: CheinCopy(zh: "每日路线", en: "Daily routes"),
                    daily: month.daily,
                    days: max(month.daysInMonth, 1),
                    start: CheinCopy(zh: "\(month.month)月1日", en: "\(L01ImpactMonthLiveBody.monthName(month.month)) 1"),
                    end: CheinCopy(zh: "\(month.month)月\(max(month.daysInMonth, 1))日", en: "\(L01ImpactMonthLiveBody.monthName(month.month)) \(max(month.daysInMonth, 1))"),
                    grown: grown
                )
                .padding(.top, CheinSpace.titleToContent)
            }
            G1BStats(items: [
                G1BStat(value: month.routes.formatted(), label: CheinCopy(zh: "路线", en: "Routes")) { session.open(CheinLink.to("roam-history")) },
                G1BStat(value: month.places.formatted(), label: CheinCopy(zh: "地点", en: "Places")),
                G1BStat(value: month.stamps.formatted(), label: CheinCopy(zh: "邮票", en: "Stamps")),
            ])
            if !month.items.isEmpty { routes }
            G1BList {
                G1BRow(title: CheinCopy(zh: "本月路线", en: "This month's routes"), action: { session.open(CheinLink.to("roam-history")) }) {
                    G1BIconTile(symbol: "point.topleft.down.curvedto.point.bottomright.up", tint: G1BTone.jadeTile)
                }
                G1BRow(title: CheinCopy(zh: "完整月度数据", en: "Full monthly stats"), action: { session.open(CheinLink.to("tools-monthly-recap")) }) {
                    G1BIconTile(symbol: "calendar", tint: G1BTone.stoneTile)
                }
            }
            .padding(.top, CheinSpace.titleToContent + 4)
        }
        .onAppear {
            grown = false
            Task { @MainActor in grown = true }
        }
        .task(id: month.routes) { await countUp() }
    }

    /// The bars and their 天 count need every record of the month. With only its first page read they would claim that
    /// the player stayed in on the earlier days, so the chart is left out then.
    static func showsDays(_ month: L01LiveMonth) -> Bool { !month.partial }

    private func countUp() async {
        let target: Int = month.routes
        if reduce || target <= 0 {
            shownRoutes = target
            return
        }
        shownRoutes = 0
        let start = Date()
        while !Task.isCancelled {
            let p: Double = min(1, Date().timeIntervalSince(start) / L01ImpactTime.countUp)
            let eased: Double = 1 - pow(1 - p, 3)
            let next = Int((Double(target) * eased).rounded())
            if next != shownRoutes {
                withAnimation(CheinMotion.press) { shownRoutes = next }
            }
            if p >= 1 { break }
            try? await Task.sleep(nanoseconds: UInt64(L01ImpactTime.frame * 1_000_000_000))
        }
        if !Task.isCancelled { shownRoutes = target }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            L01Text(CheinCopy(zh: "这个月你走了", en: "This month you walked"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(shownRoutes.formatted())
                    .font(.system(size: heroSize, weight: .heavy))
                    .contentTransition(.numericText(value: Double(shownRoutes)))
                    .tracking(-5)
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "条路线", en: month.routes == 1 ? "route" : "routes"))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.vertical, -min(11, heroSize * 0.1))
            placesLine
                .font(.cheinSerif(24, relativeTo: .title2))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "这个月你走了 \(month.routes) 条路线，去了 \(month.places) 个地点",
            en: "This month you walked \(month.routes) \(month.routes == 1 ? "route" : "routes") and visited \(month.places) \(month.places == 1 ? "place" : "places")"
        ).text(lang)))
    }

    private var placesLine: Text {
        let count = Text(" \(month.places.formatted()) ").foregroundStyle(CheinColor.accent)
        if lang == .en {
            return Text("and visited") + count + Text(month.places == 1 ? "place" : "places")
        }
        return Text("去了") + count + Text("个地点")
    }

    private var routes: some View {
        VStack(alignment: .leading, spacing: 0) {
            G1BSection(title: CheinCopy(zh: "本月走过的路线", en: "Routes this month"))
            G1BList {
                ForEach(month.items) { item in
                    G1BRow(
                        title: CheinCopy(zh: item.title.isEmpty ? "未命名路线" : item.title, en: item.title.isEmpty ? "Untitled route" : item.title),
                        value: CheinCopy(zh: "\(item.month)月\(item.day)日", en: "\(L01ImpactMonthLiveBody.monthName(item.month)) \(item.day)"),
                        action: { session.open(CheinLink.to("roam-history")) }
                    ) {
                        G1BIconTile(symbol: "point.topleft.down.curvedto.point.bottomright.up", tint: CheinColor.accent.opacity(0.32))
                    }
                }
            }
        }
    }

    static func monthName(_ month: Int) -> String {
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        guard month >= 1 && month <= 12 else { return "\(month)" }
        return names[month - 1]
    }
}

import CheinDesign
import CheinRoute
import SwiftUI

/// 本月足迹 from the live monthly recap (`L01FrameData.l01Month`). Same page rhythm as the prototype body
/// (hero number, 31-day spark, three metric tiles, a grouped list, pills, the 完整月度数据 link), but only facts the
/// recap really returns: routes, places and stamps of this Shanghai month and the route records themselves.
/// Distance, independent shops, building years and club walks have no source yet, so they are not shown.
struct L01ImpactMonthLiveBody: View {
    let month: L01LiveMonth
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 104
    @State private var grown = false
    /// Hero number as it counts up (prototype bind: 0 → total over 900 ms, ease-out cubic).
    @State private var shownRoutes = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero.padding(.top, CheinSpace.titleToContent)
            spark.padding(.top, 20)
            metrics.padding(.top, 22)
            if !month.items.isEmpty { routes }
            L01ImpactFlow(spacing: CheinRadius.xs) {
                L01ImpactPill(title: CheinCopy(zh: "本月路线", en: "This month's routes"), symbol: "point.topleft.down.curvedto.point.bottomright.up", kind: .primary, tall: false, haptic: .selection) {
                    session.open(CheinLink.to("roam-history"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            Button { session.open(CheinLink.to("tools-monthly-recap")) } label: {
                HStack(spacing: CheinRadius.xs / 2) {
                    L01Text(CheinCopy(zh: "查看完整月度数据", en: "See the full monthly numbers")).multilineTextAlignment(.center)
                    Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold))
                }
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01ImpactFadePress())
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
        }
        .onAppear {
            grown = false
            Task { @MainActor in grown = true }
        }
        .task(id: month.routes) { await countUp() }
    }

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
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            L01Text(CheinCopy(zh: "这个月你走了", en: "This month you walked"))
                .font(.chein(.title3))
                .fontDesign(.serif)
                .foregroundStyle(CheinColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(shownRoutes)")
                    .font(.system(size: heroSize, weight: .heavy))
                    .contentTransition(.numericText(value: Double(shownRoutes)))
                    .tracking(-5)
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "条路线", en: month.routes == 1 ? "route" : "routes"))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.vertical, -min(11, heroSize * 0.1))
            placesLine
                .font(.chein(.title2))
                .fontDesign(.serif)
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "这个月你走了 \(month.routes) 条路线，去了 \(month.places) 个地点",
            en: "This month you walked \(month.routes) routes and visited \(month.places) places"
        ).text(lang)))
    }

    private var placesLine: Text {
        let count = Text(" \(month.places) ").font(.chein(.largeTitle, weight: .heavy)).fontDesign(.default).foregroundStyle(CheinColor.textPrimary)
        if lang == .en {
            return Text("and visited") + count + Text(month.places == 1 ? "place" : "places")
        }
        return Text("去了") + count + Text("个地点")
    }

    private var spark: some View {
        let daily = month.daily
        let maxValue = max(daily.max() ?? 1, 1)
        let height = CheinSpace.hit + CheinRadius.xs / 4
        let days = max(month.daysInMonth, 1)
        return VStack(spacing: CheinRadius.xs / 2) {
            HStack(alignment: .bottom, spacing: CheinRadius.xs / 2.6) {
                ForEach(0..<days, id: \.self) { day in
                    bar(day, daily: daily, maxValue: maxValue, height: height)
                }
            }
            .frame(height: height, alignment: .bottom)
            .accessibilityHidden(true)
            HStack {
                L01Text(CheinCopy(zh: "\(month.month)月1日", en: "\(L01ImpactMonthLiveBody.monthName(month.month)) 1"))
                Spacer()
                L01Text(CheinCopy(zh: "今天", en: "Today"))
                Spacer()
                L01Text(CheinCopy(zh: "\(month.month)月\(days)日", en: "\(L01ImpactMonthLiveBody.monthName(month.month)) \(days)"))
            }
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private func bar(_ day: Int, daily: [Double], maxValue: Double, height: CGFloat) -> some View {
        if day >= daily.count {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle()
                    .stroke(CheinColor.textPrimary.opacity(0.18), style: StrokeStyle(lineWidth: 2, dash: [1, 2]))
                    .frame(height: 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let value = daily[day]
            let share = value > 0 ? max(0.08, value / maxValue) : 0.06
            UnevenRoundedRectangle(cornerRadii: .init(topLeading: 3, bottomLeading: 3, bottomTrailing: 3, topTrailing: 3), style: .continuous)
                .fill(CheinColor.textPrimary.opacity(value > 0 ? 0.88 : 0.16))
                .frame(maxWidth: .infinity)
                .frame(height: max(3, height * CGFloat(share)))
                .scaleEffect(x: 1, y: grown || reduce ? 1 : 0.001, anchor: .bottom)
                .animation(reduce ? nil : CheinMotion.push.delay(Double(day) * L01ImpactTime.barStagger), value: grown)
        }
    }

    private var metrics: some View {
        HStack(spacing: CheinRadius.xs) {
            metric("\(month.routes)", CheinCopy(zh: "路线", en: "Routes"))
            metric("\(month.places)", CheinCopy(zh: "地点", en: "Places"))
            metric("\(month.stamps)", CheinCopy(zh: "邮票", en: "Stamps"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func metric(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(value)
                .font(.chein(.title1, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(label)
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, 18)
        .padding(.bottom, CheinSpace.side)
        .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }

    private var routes: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01SectionHead(title: CheinCopy(zh: "本月走过的路线", en: "Routes this month"))
                .padding(.bottom, CheinRadius.s)
            L01ImpactGroup {
                ForEach(month.items) { item in
                    HStack(spacing: CheinRadius.s) {
                        L01Text(CheinCopy(zh: item.title.isEmpty ? "未命名路线" : item.title, en: item.title.isEmpty ? "Untitled route" : item.title))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(item.month)/\(item.day)")
                            .font(.chein(.caption, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs + CheinRadius.xs / 4)
                    .frame(minHeight: CheinHit.minimum)
                    .accessibilityElement(children: .combine)
                }
            }
            if month.partial {
                L01ImpactNote(text: CheinCopy(zh: "这里只列出最近的路线，完整记录在月度数据里。", en: "Only the latest routes are listed here. The full record is in the monthly numbers."))
                    .padding(.top, CheinRadius.xs)
            }
        }
        .padding(.top, CheinSpace.sectionTop)
    }

    static func monthName(_ month: Int) -> String {
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        guard month >= 1 && month <= 12 else { return "\(month)" }
        return names[month - 1]
    }
}

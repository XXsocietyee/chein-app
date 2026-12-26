import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// Two texts side by side; at the accessibility sizes one stands under the other, so neither is squeezed or cut.
enum L04Pair {
    static func layout(_ size: DynamicTypeSize, alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) -> AnyLayout {
        if size.isAccessibilitySize { return AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs)) }
        return AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }
}

/// What the app says of a failed request: its own text in the page's language, or the server's sentence, which is Chinese.
/// The English page shows its own line for a Chinese one (as `L15ALive.serverCopy`); the Chinese page keeps it.
enum L04ServerLine {
    static let notAccepted = CheinCopy(zh: "未通过", en: "Not accepted")

    static func copy(_ message: String, or own: CheinCopy = notAccepted) -> CheinCopy {
        let sentence = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sentence.isEmpty else { return own }
        let chinese: Bool = sentence.unicodeScalars.contains { scalar in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
        return CheinCopy(zh: sentence, en: chinese ? own.en : sentence)
    }
}

struct MonthlyPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var month = 12
    @State private var kind = 0
    @State private var selectedWeek: Int?
    @State private var extra = false
    @State private var readingMore = false
    /// Live months ("yyyy-MM", newest first) and the read page when the app registered `L04PassportData`.
    @State private var liveMonths: [String] = []
    @State private var liveRecap: L04LiveRecap?
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var liveData: L04PassportData? { l04Live(L04PassportData.self) }
    private var accountEpoch: Int { liveData?.l04AccountEpoch ?? 0 }
    private var liveMonth: String? {
        let index = 12 - month
        guard index >= 0, index < liveMonths.count else { return nil }
        return liveMonths[index]
    }
    private var oldestMonth: Int {
        if liveMonths.isEmpty { return 10 }
        return 12 - (liveMonths.count - 1)
    }

    private var kinds: [CheinCopy] { [L04Copy.routeKind, L04Copy.firstPlace, L04Copy.fortune] }
    private var counts: [Int] {
        if mode == "empty" { return [0, 0, 0] }
        if let liveRecap { return liveRecap.counts.count == 3 ? liveRecap.counts : [0, 0, 0] }
        if liveData != nil { return [0, 0, 0] }
        if month <= 10 { return [0, 0, 0] }
        return month == 11 ? L04Data.countsNovember : L04Data.countsDecember
    }
    private var zero: Bool { mode == "empty" || counts.allSatisfy { $0 == 0 } }
    private var weeks: [Int] {
        if let liveRecap { return liveRecap.weeks }
        let table = month == 11 ? L04Data.novemberWeeks : L04Data.decemberWeeks
        return table.map { $0[kind] }
    }

    private func loadLive(refreshing: Bool = false) async {
        guard let data = liveData else { return }
        // The live months come first, so even the signed-out month bar never shows the prototype's months.
        if liveMonths.isEmpty { liveMonths = data.l04RecapMonths() }
        guard data.l04SignedIn else {
            liveRecap = nil
            mode = "signed-out"
            return
        }
        let epoch = accountEpoch
        guard let key = liveMonth, let recapKind = L04LiveRecapKind(rawValue: kind) else { return }
        // Native behaviour 7: a pull to refresh keeps the shown page while it reads and when the read fails.
        let keeps = refreshing && (mode == "normal" || mode == "empty" || mode == "pending")
        if !keeps {
            liveRecap = nil
            mode = "loading"
        }
        let result: CheinLoad<L04LiveRecap> = await data.l04MonthlyRecap(month: key, kind: recapKind, beforeID: nil)
        // Cancelled, or an answer for the account before.
        if Task.isCancelled || epoch != accountEpoch { return }
        switch result {
        case .loaded(let value):
            liveRecap = value
            extra = value.nextBeforeID == nil
            withAnimation(CheinMotion.push) { mode = "normal" }
        case .empty:
            liveRecap = nil
            extra = true
            mode = "empty"
        case .failed:
            if keeps { session.say(L04Copy.refreshFailed) } else { mode = "error" }
        case .loading:
            break
        }
    }

    private func loadMoreLive(_ data: L04PassportData) {
        guard let current = liveRecap, let before = current.nextBeforeID, let key = liveMonth,
              let recapKind = L04LiveRecapKind(rawValue: kind) else { return }
        readingMore = true
        let epoch = accountEpoch
        Task { @MainActor in
            let result: CheinLoad<L04LiveRecap> = await data.l04MonthlyRecap(month: key, kind: recapKind, beforeID: before)
            readingMore = false
            // Another month, kind or a refresh came first: this page, its end and its failure belong to a list that is gone.
            guard liveMonth == key, kind == recapKind.rawValue, liveRecap?.nextBeforeID == before else { return }
            guard epoch == accountEpoch else { return }
            switch result {
            case .loaded(let next):
                liveRecap = current.appending(next)
                extra = next.nextBeforeID == nil
            case .empty:
                extra = true
            case .failed:
                session.warn()
                session.say(L04Copy.readFailed)
            case .loading:
                break
            }
        }
    }

    var body: some View {
        ScrollView {
            // .§mrnav / .§hero / .chips / .§chart sit 16–18 pt apart, not a section gap.
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L04Header(title: L04Copy.monthly)
                monthBar
                if mode == "error" {
                    L04Banner(text: L04Copy.monthlyUnread, actionTitle: L04Copy.retry, busy: true) {
                        if liveData != nil { liveTick += 1 } else { mode = "normal" }
                    }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginToUse, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                }
                if mode == "loading" {
                    Text(L04Copy.readingMonth.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                // Reference tools-monthly-recap@error: the banner and chips only, no figures from a read that failed.
                if zero == false && mode != "loading" && mode != "signed-out" && mode != "error" { hero }
                chips
                if zero == false && mode == "normal" && (weeks.max() ?? 0) > 0 { chart }
                if mode == "normal" && zero == false { rows }
                if (mode == "normal" || mode == "empty" || mode == "signed-out") && (zero || items.isEmpty || mode == "signed-out") {
                    Text(L04Copy.noneThisKind.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                }
                // proto recaps.js: 更多回顾 → 本周城市日记 / 最近一局回顾. Review host only: neither page has a live
                // reader yet, and owner decision 58 keeps the weekly diary unstarted.
                // The 12-20 references keep 更多回顾 under every state (empty, loading, error, signed-out).
                if CheinData.showsSample("crew-diary") { L04MoreRecaps() }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        // On the page's own scroll view, so the date wheels in the sheet over it never start a refresh.
        .refreshable { if liveData != nil { await loadLive(refreshing: true) } }
        .l04Fill(CheinColor.ground)
        // The saved sign-in came back after the page opened, or another account signed in: read again.
        .task(id: "\(month)-\(kind)-\(liveTick)-\(accountEpoch)") { await loadLive() }
    }

    private var monthBar: some View {
        HStack {
            arrow("chevron.left", L04Copy.lastMonth, enabled: month > oldestMonth) {
                month = max(oldestMonth, month - 1)
                selectedWeek = nil
                extra = false
            }
            Text(monthLabel(month).text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText(value: Double(month)))
                .animation(CheinMotion.push, value: month)
            arrow("chevron.right", L04Copy.nextMonth, enabled: month < 12) {
                month = min(12, month + 1)
                selectedWeek = nil
                extra = false
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func arrow(_ symbol: String, _ label: CheinCopy, enabled: Bool, action: @escaping () -> Void) -> some View {
        L04Hit(haptic: .selection) { if enabled { action() } } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(enabled ? CheinColor.textPrimary : CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.surface, in: Circle())
        }
        .accessibilityLabel(Text(label.text(lang)))
        .disabled(enabled == false)
        .opacity(enabled ? 1 : 0.3)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.§hero`: 900 italic 95 px, 4 px closer, on a line of its own height; a long number gets smaller, never cut.
            Text("\(counts[0])")
                .font(.cheinNumber(95, relativeTo: .largeTitle, weight: .black).italic())
                .tracking(-4)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(CheinColor.textPrimary)
                .l04Counter(counts[0])
                .padding(.vertical, -CheinRadius.xs)
            Text(L04Copy.unit(L04Copy.routesDone, one: "route completed", counts[0]).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinSpace.side)
            // `.§stats`: two equal columns (`flex: 1`) of 27 pt bold readings over 13 pt grey labels; no footnote.
            let stats = L04Pair.layout(typeSize, alignment: .top, spacing: 0)
            stats {
                sideStat(counts[1], L04Copy.firstPlace)
                sideStat(counts[2], L04Copy.fortune)
            }
        }
        // .§hero / .§stats are inset 16 pt.
        .padding(.horizontal, CheinSpace.side)
    }

    private func sideStat(_ value: Int, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(value)")
                .font(.chein(.title1, weight: .bold).monospacedDigit())
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText(value: Double(value)))
            Text(label.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs + CheinRadius.xs / 4) {
                ForEach(kinds.indices, id: \.self) { index in
                    L04Chip(title: kinds[index].text(lang), isOn: kind == index) {
                        kind = index
                        selectedWeek = nil
                        extra = false
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// `.mr-chart`: "每周…" 20 pt title (22 above, 8 below), then a 177 pt surface card (20 pt corners, 14/16/12
    /// padding) of bars, 8 pt top and 4 pt bottom corners; the peak or tapped week is white with its count.
    private var chart: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(weeklyTitle(kind).text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs - 2)
            if typeSize.isAccessibilitySize { weekRows } else { bars }
        }
    }

    private var bars: some View {
        let peak = weeks.max() ?? 0
        return HStack(alignment: .bottom, spacing: CheinRadius.xs) {
            ForEach(weeks.indices, id: \.self) { index in
                let count = weeks[index]
                let on = selectedWeek == index || (peak > 0 && count == peak)
                L04Hit(haptic: .selection) {
                    selectedWeek = index
                    session.say(weekOutcome(index + 1, count))
                } label: {
                    VStack(spacing: CheinRadius.xs - 2) {
                        Text("\(count)")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .opacity(on ? 1 : 0)
                        UnevenRoundedRectangle(
                            topLeadingRadius: CheinRadius.xs,
                            bottomLeadingRadius: CheinRadius.xs / 2,
                            bottomTrailingRadius: CheinRadius.xs / 2,
                            topTrailingRadius: CheinRadius.xs,
                            style: .continuous
                        )
                            .fill(on ? CheinColor.primaryFill : CheinColor.primaryFill.opacity(0.55))
                            // `.§bar` fills its week column (8 pt gutters), as in the reference.
                            .frame(maxWidth: .infinity)
                            .frame(height: barHeight(count, peak: peak))
                        Text(weekName(index + 1).text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .l04Wrap(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(weekOutcome(index + 1, count).text(lang)))
                .accessibilityAddTraits(selectedWeek == index ? .isSelected : [])
            }
        }
        .padding(.top, CheinRadius.m - 2)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .frame(minHeight: MonthlyChart.height)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.push, value: kind)
        .animation(CheinMotion.push, value: month)
        .animation(CheinMotion.push, value: selectedWeek)
    }

    /// The largest text: a week's name is wider than its bar, so the weeks stand under each other.
    private var weekRows: some View {
        VStack(spacing: 0) {
            ForEach(weeks.indices, id: \.self) { index in
                L04Hit(haptic: .selection) {
                    selectedWeek = index
                    session.say(weekOutcome(index + 1, weeks[index]))
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        Text(weekName(index + 1).text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l04Wrap()
                        Spacer(minLength: CheinRadius.xs)
                        Text("\(weeks[index])")
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(weekOutcome(index + 1, weeks[index]).text(lang)))
                .accessibilityAddTraits(selectedWeek == index ? .isSelected : [])
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    /// `.§bar` height: `count / max × 106`, what the 177 pt card leaves for the peak; an empty week keeps a hairline so the column still reads.
    private func barHeight(_ count: Int, peak: Int) -> CGFloat {
        guard peak > 0, count > 0 else { return 0 }
        return MonthlyChart.barMax * CGFloat(count) / CGFloat(peak)
    }

    private var items: [(String, CheinCopy)] {
        if zero { return [] }
        if let liveRecap {
            let kindCopy = kind == 1 ? L04Copy.onePlace : kinds[max(0, min(2, kind))]
            return liveRecap.rows.map { (row: L04LiveRecapRow) -> (String, CheinCopy) in
                // `.§mrrow`: the day reads `12/18`, not the full yyyy-MM-dd.
                let parts = row.day.split(separator: "-")
                let day = parts.count == 3 ? "\(parts[1])/\(parts[2])" : row.day
                // A record without a title of its own is named by its kind, never an empty line.
                return (row.title.isEmpty ? kindCopy.text(lang) : row.title, L04Copy.c("\(day) · \(kindCopy.zh)", "\(day) · \(kindCopy.en)"))
            }
        }
        switch kind {
        case 1:
            return [
                (L04Copy.rockbund.text(lang), recordLine(month: month, day: "10", kind: 1)),
                (L04Copy.oldGate.text(lang), recordLine(month: month, day: "10", kind: 1))
            ]
        case 2:
            return [(L04Copy.fucheng.text(lang), recordLine(month: month, day: "10", kind: 2))]
        default:
            return [
                (L04Copy.miniLoop.text(lang), recordLine(month: month, day: "10", kind: 0)),
                (L04Copy.filmPlan.text(lang), recordLine(month: month, day: "06", kind: 0)),
                (L04Copy.oldTown.text(lang), recordLine(month: month, day: "03", kind: 0))
            ]
        }
    }

    private var rows: some View {
        VStack(spacing: CheinSpace.side) {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                recordRow(item.0, item.1.text(lang))
            }
            if extra && liveRecap == nil {
                recordRow(L04Copy.wukang.text(lang), recordLine(month: month, day: "01", kind: kind).text(lang))
            }
        }
        // `.group`: 6 pt above and below its rows.
        .padding(.vertical, 6)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
            if extra == false {
                L04Hit(haptic: .selection) { loadMore() } label: {
                    Text((readingMore ? L04Copy.loading : L04Copy.nextPage).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
            }
        }
    }

    /// Sample rows open the sample record. A live recap row is a route, place or city stamp, not a walk record, so it
    /// names no `ts` for roam-record: it stays a plain row instead of opening 找不到这次漫游 (std-roam-1223).
    @ViewBuilder private func recordRow(_ title: String, _ subtitle: String) -> some View {
        if liveData == nil {
            L04Hit(haptic: .selection) { session.open(CheinLink.to("roam-record")) } label: {
                recordLabel(title, subtitle)
            }
        } else {
            recordLabel(title, subtitle)
                .accessibilityElement(children: .combine)
        }
    }

    private func recordLabel(_ title: String, _ subtitle: String) -> some View {
        Group {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(subtitle)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
            }
            .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
            .padding(.horizontal, 18)
            .contentShape(Rectangle())
            .modifier(L04Rise())
        }
    }

    private func loadMore() {
        if let data = liveData {
            if readingMore == false { loadMoreLive(data) }
            return
        }
        readingMore = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            extra = true
            readingMore = false
        }
    }

    private func monthLabel(_ month: Int) -> CheinCopy {
        let index = 12 - month
        if index >= 0, index < liveMonths.count {
            let parts = liveMonths[index].split(separator: "-")
            if parts.count == 2, let year = Int(parts[0]), let value = Int(parts[1]), value >= 1, value <= 12 {
                let names: [String] = ["January", "February", "March", "April", "May", "June", "July",
                                       "August", "September", "October", "November", "December"]
                return L04Copy.c("\(year) 年 \(value) 月", "\(names[value - 1]) \(year)")
            }
        }
        switch month {
        case 10: return L04Copy.c("2026 年 10 月", "October 2026")
        case 11: return L04Copy.c("2026 年 11 月", "November 2026")
        case 12: return L04Copy.c("2026 年 12 月", "December 2026")
        default: return L04Copy.monthTitle(month)
        }
    }

    private func weeklyTitle(_ index: Int) -> CheinCopy {
        switch index {
        case 1: return L04Copy.c("每周首次地点", "Weekly new places")
        case 2: return L04Copy.c("每周城市签", "Weekly city fortunes")
        default: return L04Copy.c("每周路线", "Weekly routes")
        }
    }

    private func weekName(_ week: Int) -> CheinCopy {
        switch week {
        case 1: return L04Copy.c("第1周", "Week 1")
        case 2: return L04Copy.c("第2周", "Week 2")
        case 3: return L04Copy.c("第3周", "Week 3")
        case 4: return L04Copy.c("第4周", "Week 4")
        default: return L04Copy.weekLabel(week)
        }
    }

    private func weekOutcome(_ week: Int, _ count: Int) -> CheinCopy {
        switch (week, count) {
        case (1, 0): return L04Copy.c("第1周 · 0 次", "Week 1 · 0 times")
        case (1, 1): return L04Copy.c("第1周 · 1 次", "Week 1 · 1 time")
        case (1, 2): return L04Copy.c("第1周 · 2 次", "Week 1 · 2 times")
        case (2, 0): return L04Copy.c("第2周 · 0 次", "Week 2 · 0 times")
        case (2, 1): return L04Copy.c("第2周 · 1 次", "Week 2 · 1 time")
        case (2, 2): return L04Copy.c("第2周 · 2 次", "Week 2 · 2 times")
        case (3, 0): return L04Copy.c("第3周 · 0 次", "Week 3 · 0 times")
        case (3, 1): return L04Copy.c("第3周 · 1 次", "Week 3 · 1 time")
        case (3, 2): return L04Copy.c("第3周 · 2 次", "Week 3 · 2 times")
        case (4, 0): return L04Copy.c("第4周 · 0 次", "Week 4 · 0 times")
        case (4, 1): return L04Copy.c("第4周 · 1 次", "Week 4 · 1 time")
        case (4, 2): return L04Copy.c("第4周 · 2 次", "Week 4 · 2 times")
        default: return L04Copy.weekToast(week, count)
        }
    }

    private func recordLine(month: Int, day: String, kind: Int) -> CheinCopy {
        let lines: [String: CheinCopy] = [
            "12-10-0": L04Copy.c("12/10 · 路线", "12/10 · Route"),
            "12-06-0": L04Copy.c("12/06 · 路线", "12/06 · Route"),
            "12-03-0": L04Copy.c("12/03 · 路线", "12/03 · Route"),
            "12-01-0": L04Copy.c("12/01 · 路线", "12/01 · Route"),
            "12-10-1": L04Copy.c("12/10 · 首次地点", "12/10 · New place"),
            "12-01-1": L04Copy.c("12/01 · 首次地点", "12/01 · New place"),
            "12-10-2": L04Copy.c("12/10 · 城市签", "12/10 · City fortune"),
            "12-01-2": L04Copy.c("12/01 · 城市签", "12/01 · City fortune"),
            "11-10-0": L04Copy.c("11/10 · 路线", "11/10 · Route"),
            "11-06-0": L04Copy.c("11/06 · 路线", "11/06 · Route"),
            "11-03-0": L04Copy.c("11/03 · 路线", "11/03 · Route"),
            "11-01-0": L04Copy.c("11/01 · 路线", "11/01 · Route"),
            "11-10-1": L04Copy.c("11/10 · 首次地点", "11/10 · New place"),
            "11-01-1": L04Copy.c("11/01 · 首次地点", "11/01 · New place"),
            "11-10-2": L04Copy.c("11/10 · 城市签", "11/10 · City fortune"),
            "11-01-2": L04Copy.c("11/01 · 城市签", "11/01 · City fortune")
        ]
        if let line = lines["\(month)-\(day)-\(kind)"] { return line }
        let kindCopy = kinds[kind]
        return L04Copy.c("\(month)/\(day) · \(kindCopy.zh)", "\(month)/\(day) · \(kindCopy.en)")
    }
}

/// `.§kv` row of 探索目标 and 导出: 15 pt label (ink2) and value (ink3), a small chevron, 62 pt tall, 18 pt in.
struct L04RangeRow: View {
    let title: CheinCopy
    let value: String
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        L04Hit(haptic: .selection, action: action) {
            HStack(spacing: CheinRadius.s) {
                let texts = L04Pair.layout(typeSize, spacing: CheinRadius.s)
                texts {
                    Text(title.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap()
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
                    Text(verbatim: value)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, 18)
            .contentShape(Rectangle())
        }
    }
}

struct GoalsPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var goals: [L04Goal] = L04Data.goals
    @State private var routesMetric = true
    @State private var target = 5
    @State private var period = 1
    @State private var startDate = "2026-12-11"
    @State private var endDate = "2027-01-01"
    @State private var dateField: L04DateField?
    @State private var askCancel = false
    @State private var creating = false
    /// The sign-in ended under the open form (`holdForm`): what was typed stays here until the person is back.
    @State private var keepsForm = false
    /// The name the form was opened under (`L04GoalForm.sameOwner`).
    @State private var formOwner: String?
    @Environment(\.cheinMe) private var me
    /// Live goals when the app registered `L04PassportData`; nil keeps the prototype goals.
    @State private var liveGoals: [L04LiveGoal]?
    @State private var livePeriods: [L04LiveRange] = []
    @State private var selectedGoalID: String?
    @State private var liveTick = 0
    /// One request at a time: a second tap on 取消此目标 or 以原操作重试 sends nothing.
    @State private var cancelling = false
    @State private var retrying = false
    @Namespace private var metricThumb
    @Environment(\.dynamicTypeSize) private var typeSize
    /// `.§step b` size, scaled with Dynamic Type.
    @ScaledMetric(relativeTo: .largeTitle) private var targetSize: CGFloat = 64
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(state: String) {
        self.state = state
        // Live: the first frame is the loading state, never the prototype's goals (nor under a form opened meanwhile).
        let live = l04Live(L04PassportData.self) != nil
        _mode = State(initialValue: live && state == "normal" ? "loading" : state)
        if live { _goals = State(initialValue: []) }
    }

    private var liveData: L04PassportData? { l04Live(L04PassportData.self) }
    private var accountEpoch: Int { liveData?.l04AccountEpoch ?? 0 }

    /// The saved sign-in came back after the page opened, or another account signed in: nothing of the account before
    /// stays, and the goals are read again. Only a form whose sign-in ended is kept, for the same person: an expired
    /// sign-in keeps the open pages (`expiredPages`), and the frame closes this one on a real sign-out and when
    /// somebody else signs in (`L01Session.accountChanged`).
    private func accountChanged() {
        if liveData?.l04SignedIn != true {
            holdForm()
        } else if mode == "creating" || !L04GoalForm.sameOwner(formOwner, me?.nickname) {
            // One account took the place of another while the form was open.
            keepsForm = false
        }
        liveGoals = nil
        goals = []
        selectedGoalID = nil
        askCancel = false
        dateField = nil
        mode = "loading"
        liveTick += 1
    }

    /// Before the page turns to 请先登录: an open form is remembered, its values stay in the page.
    private func holdForm() {
        if mode == "creating" { keepsForm = true }
    }

    /// The goals were read after the sign-in: the kept form opens again. A create still unconfirmed comes first (its
    /// values were sent), and a form of another name is dropped.
    private func reopenForm() {
        guard keepsForm, mode == "normal" || mode == "empty" || mode == "pending" else { return }
        keepsForm = false
        guard mode != "pending", L04GoalForm.sameOwner(formOwner, me?.nickname) else { return }
        mode = "creating"
    }

    private var periods: [(CheinCopy, String, String)] {
        let sample = L04Data.goalPeriods
        guard livePeriods.count == sample.count else { return sample }
        var result: [(CheinCopy, String, String)] = []
        for index in sample.indices {
            result.append((sample[index].0, livePeriods[index].start, livePeriods[index].endExclusive))
        }
        return result
    }

    private var selectedGoal: L04Goal? {
        // A chosen goal that left the list is no goal: 取消此目标 must never reach another one.
        if let selectedGoalID { return goals.first(where: { $0.id == selectedGoalID }) }
        return goals.first
    }

    private var selectedCancellable: Bool {
        guard let liveGoals else { return true }
        guard let goal = selectedGoal else { return false }
        return liveGoals.first(where: { $0.id == goal.id })?.cancellable ?? false
    }

    private func loadLive(refreshing: Bool = false) async {
        guard let data = liveData else { return }
        guard data.l04SignedIn else {
            holdForm()
            mode = "signed-out"
            return
        }
        let epoch = accountEpoch
        livePeriods = data.l04GoalPeriods()
        // Native behaviour 7: a pull to refresh keeps the shown page while it reads and when the read fails.
        let keeps = refreshing && (mode == "normal" || mode == "empty" || mode == "pending")
        if liveGoals == nil && mode != "creating" { mode = "loading" }
        let result: CheinLoad<[L04LiveGoal]> = await L04GoalsRead.shared.value(account: epoch) { await data.l04Goals() }
        // Cancelled, or an answer for the account before.
        if Task.isCancelled || epoch != accountEpoch { return }
        // The form was opened while this read ran: the goals under it change, the form and what is typed stay.
        let editing = mode == "creating"
        switch result {
        case .loaded(let value):
            liveGoals = value
            goals = value.map { L04GoalsLive.goal($0) }
            if !editing { mode = data.l04GoalPending ? "pending" : "normal" }
        case .empty:
            liveGoals = []
            goals = []
            if !editing { mode = data.l04GoalPending ? "pending" : "empty" }
        case .failed:
            // Never show the prototype goals g1 / g2 under a live read failure.
            if liveGoals == nil { goals = [] }
            if editing { break }
            if keeps && liveGoals != nil { session.say(L04Copy.refreshFailed) } else { mode = "error" }
        case .loading:
            break
        }
        reopenForm()
    }

    private func liveWrite(_ result: L04LiveWrite, done: CheinCopy) {
        switch result {
        case .done:
            session.succeed()
            session.say(done)
            liveTick += 1
        case .pending:
            session.warn()
            mode = "pending"
        case .signedOut:
            holdForm()
            mode = "signed-out"
        case .failed(let message):
            session.warn()
            session.say(L04ServerLine.copy(message))
            // 以原操作重试 was refused for good: with nothing pending the button would claim a retry that sends nothing.
            let settled = mode == "pending" && liveData?.l04GoalPending == false
            if mode == "detail" || settled { mode = "normal" }
        }
    }

    /// 先不定: back to the list. Goals that were never read are read now, not shown as none.
    private func closeForm() {
        guard let data = liveData else {
            mode = "normal"
            return
        }
        if liveGoals == nil {
            mode = "loading"
            liveTick += 1
        } else {
            mode = data.l04GoalPending ? "pending" : "normal"
        }
    }

    /// 还没有探索目标 only once the goals were really read.
    private var showsNone: Bool {
        guard listed.isEmpty, liveData == nil || liveGoals != nil else { return false }
        return mode != "loading" && mode != "error" && mode != "signed-out"
    }

    /// 以原操作重试 stays while a request waits for its answer, also with a goal open.
    private var asksAgain: Bool {
        mode == "pending" || (mode == "detail" && liveData?.l04GoalPending == true)
    }

    /// What stands open over the list: the form, or one goal.
    private var opened: String {
        switch mode {
        case "creating": return "creating"
        case "detail": return "goal-\(selectedGoalID ?? "")"
        default: return ""
        }
    }

    private var listed: [L04Goal] {
        // Reference tools-goals@error: the list stays empty under the banner.
        if mode == "empty" || mode == "loading" || mode == "signed-out" || mode == "error" { return [] }
        return goals
    }

    var body: some View {
        ScrollView {
            // The goals list runs on a 12pt rhythm (section head, cards, 读取更多), not 30pt section gaps.
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L04Header(title: L04Copy.goals, titleSpacing: mode == "creating" ? 0 : CheinSpace.side)
                    .id(L04ScrollTop.anchor)
                if mode == "error" {
                    L04Banner(text: L04Copy.goalsListUnread, actionTitle: L04Copy.retry, busy: true) {
                        if liveData != nil { liveTick += 1 } else { mode = "normal" }
                    }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                }
                if asksAgain {
                    L04SpinButton(title: L04Copy.retryOriginal, loading: retrying) {
                        if let data = liveData {
                            guard retrying == false else { return }
                            retrying = true
                            let epoch = accountEpoch
                            Task { @MainActor in
                                let result: L04LiveWrite = await data.l04RetryGoal()
                                retrying = false
                                guard epoch == accountEpoch else { return }
                                if result == .done { mode = "normal" }
                                liveWrite(result, done: L04Copy.retriedOriginal)
                            }
                        } else {
                            mode = "normal"
                            session.say(L04Copy.retriedOriginal)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                if mode == "detail", let goal = selectedGoal { detail(goal) }
                if mode == "creating" { form.padding(.top, CheinRadius.xs) }
                header
                    .padding(.top, CheinRadius.m)
                if mode == "loading" {
                    Text(L04Copy.loading.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                ForEach(listed) { goal in
                    goalCard(goal)
                }
                if showsNone {
                    // `xcxArt` (tools.js 78): the kit's drawing (168 × 150) over one 15 pt semibold line, on the page.
                    VStack(spacing: 18) {
                        CheinEmptyFigure()
                        Text(L04Copy.noGoals.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l04Wrap(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 48)
                    .padding(.horizontal, CheinSpace.titleToContent)
                }
                // The prototype's 读取更多 only ever says 没有更多了: the live list is complete, so it is not drawn there.
                if listed.isEmpty == false && liveData == nil {
                    L04Hit(haptic: .selection) { session.say(L04Copy.noMore) } label: {
                        Text(L04Copy.loadMore.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                }
            }
            .padding(.bottom, L04Metric.tile)
        }
        // On the page's own scroll view, so the date wheels in the sheet over it never start a refresh.
        .refreshable { if liveData != nil { await loadLive(refreshing: true) } }
        .modifier(L04ScrollTop(opened: opened))
        .l04Fill(CheinColor.ground)
        .overlay(alignment: .bottomTrailing) {
            // Signed out there is nothing to create a goal for (and no live periods): no 定一个新目标.
            if mode != "creating" && mode != "signed-out" { fab }
        }
        .overlay { cancelLayer }
        .overlay { goalDateLayer }
        .animation(CheinMotion.pop, value: askCancel)
        .onChange(of: accountEpoch) { _, _ in accountChanged() }
        .task(id: liveTick) { await loadLive() }
    }

    @ViewBuilder private var cancelLayer: some View {
        if askCancel {
            L04Confirm(
                title: L04Copy.cancelGoalTitle,
                message: L04Copy.cancelGoalBody,
                confirm: L04Copy.cancelGoal,
                cancel: L04Copy.notNow,
                destructive: true,
                onConfirm: cancelGoal,
                onCancel: { askCancel = false }
            )
        }
    }

    @ViewBuilder private var goalDateLayer: some View {
        if let field = dateField {
            L04MotionSheet(onDismiss: { dateField = nil }) {
                L04DateSheet(
                    title: field == .start ? L04Copy.start : L04Copy.endExclusive,
                    initial: field == .start ? startDate : endDate
                ) { value in
                    if field == .start { startDate = value } else { endDate = value }
                    // A date picked by hand is no longer 本周 / 本月 / 30 天: no chip is on (as on 导出).
                    period = -1
                }
            }
            .transition(.move(edge: .bottom))
        }
    }

    private func detail(_ goal: L04Goal) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(goal.metric.text(lang)) · \(goal.status.text(lang))")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                // 900 italic 56 px over a 20 px target.
                Text(goal.progressKnown ? "\(goal.progress)" : "—")
                    .font(.cheinNumber(56, relativeTo: .largeTitle, weight: .black).italic())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("/ \(goal.target)")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
            }
            .foregroundStyle(CheinColor.textPrimary)
            L04Bar(fraction: CGFloat(goal.progress) / CGFloat(max(goal.target, 1)), height: 6)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
            Text(span(goal.start, goal.end).text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            let buttons = L04Pair.layout(typeSize, spacing: CheinRadius.s)
            buttons {
                L04Hit(haptic: .selection) { mode = liveData?.l04GoalPending == true ? "pending" : "normal" } label: {
                    L04AnnPill(title: L04Copy.collapse.text(lang))
                }
                if selectedCancellable {
                    L04Hit(haptic: .light) { askCancel = true } label: {
                        L04AnnPill(title: L04Copy.c("取消此目标", "Cancel this goal").text(lang), ink: CheinColor.destructive)
                    }
                    .disabled(cancelling)
                    .opacity(cancelling ? 0.38 : 1)
                }
            }
            // The pills are 32 pt in a 44 pt target: 6 of the 12 pt above them are in it.
            .padding(.top, 6)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            // `.gl-seg`: a 44 pt well with 12 pt corners; the chosen half is a raised 38 pt block with 8 pt corners.
            // The two measures stand under each other at the accessibility sizes: half the width breaks their words.
            let tabs = L04Pair.layout(typeSize, spacing: 0)
            tabs {
                metricTab(L04Copy.distinctRoutes, on: routesMetric) { withAnimation(reduceMotion ? nil : CheinMotion.glass) { routesMetric = true } }
                metricTab(L04Copy.daysExplored, on: routesMetric == false) { withAnimation(reduceMotion ? nil : CheinMotion.glass) { routesMetric = false } }
            }
            .padding(.horizontal, 3)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            let stepper = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
                : AnyLayout(HStackLayout(spacing: 28))
            VStack(spacing: 4) {
                stepper {
                    step(L04Copy.decrease, -1)
                    Text("\(target)")
                        // `.§step b`: 900 italic 64 pt display.
                        .font(.system(size: targetSize, weight: .black).italic())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Counter(target)
                        .frame(minWidth: 80)
                    step(L04Copy.increase, 1)
                }
                .frame(maxWidth: .infinity)
                Text(targetUnit)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .frame(maxWidth: .infinity)
            }
            Text(L04Copy.timeRange.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 14)
            // The chips scroll sideways, as on 月度回顾 and 导出: at large text none is cut to "…".
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(periods.indices, id: \.self) { index in
                        let item = periods[index]
                        L04Chip(title: item.0.text(lang), isOn: period == index) {
                            period = index
                            startDate = item.1
                            endDate = item.2
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.horizontal, -CheinSpace.side)
            VStack(spacing: 0) {
                L04RangeRow(title: L04Copy.start, value: startDate) { dateField = .start }
                L04RangeRow(title: L04Copy.endExclusive, value: endDate) { dateField = .end }
            }
            .padding(.vertical, 6)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            VStack(spacing: CheinRadius.xs) {
                createControl
                CheinButton(L04Copy.decideLater.text(lang), kind: .secondary) { closeForm() }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// What the figure counts: one route or one day in the singular.
    private var targetUnit: String {
        let unit: CheinCopy = routesMetric ? L04Copy.differentRoutes : L04Copy.exploreDays
        return lang == .en ? L04Copy.goalUnitEN(unit, target) : unit.zh
    }

    private func metricTab(_ title: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        L04Hit(haptic: .selection, action: action) {
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textSecondary)
                .l04Wrap(.center)
                .padding(.horizontal, CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background {
                    // One raised block slides between the two halves.
                    if on {
                        CheinRadius.continuous(CheinRadius.xs)
                            .fill(CheinColor.strong)
                            .matchedGeometryEffect(id: "thumb", in: metricThumb)
                    }
                }
                // The 3 pt of the well above and below belong to the 44 pt target.
                .padding(.vertical, 3)
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func span(_ start: String, _ end: String) -> CheinCopy {
        if start == "2026-10-15" && end == "2026-11-01" {
            return L04Copy.c("2026-10-15 至 2026-11-01（不含）", "2026-10-15 to 2026-11-01 (end not included)")
        }
        return L04Copy.c("\(start) 至 \(end)（不含）", "\(start) to \(end) (end not included)")
    }

    private func goalTitle(_ goal: L04Goal) -> CheinCopy {
        if goal.id == "g1" { return L04Copy.c("2 / 5 条路线", "2 / 5 routes") }
        if goal.id == "g2" { return L04Copy.c("3 / 3 个探索日", "3 / 3 exploration days") }
        let done = goal.progressKnown ? "\(goal.progress)" : "—"
        return L04Copy.c("\(done) / \(goal.target) \(goal.unit.zh)", "\(done) / \(goal.target) \(L04Copy.goalUnitEN(goal.unit, goal.target))")
    }

    private func goalMeta(_ goal: L04Goal) -> CheinCopy {
        if goal.id == "g1" {
            return L04Copy.c("2026-10-15 – 2026-11-01 · 不同路线数", "2026-10-15 – 2026-11-01 · Number of distinct routes")
        }
        if goal.id == "g2" {
            return L04Copy.c("2026-11-01 – 2026-11-08 · 探索自然日数", "2026-11-01 – 2026-11-08 · Days explored")
        }
        return L04Copy.c("\(goal.start) – \(goal.end) · \(goal.metric.zh)", "\(goal.start) – \(goal.end) · \(goal.metric.en)")
    }

    private func goalsCount(_ count: Int) -> CheinCopy {
        if count == 1 { return L04Copy.c("1 个", "1 goal") }
        if count == 2 { return L04Copy.c("2 个", "2 goals") }
        return L04Copy.goalCount(count)
    }

    private var createControl: some View {
        Group {
            if creating {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .accessibilityLabel(Text(L04Copy.loading.text(lang)))
            } else {
                CheinButton(L04Copy.createGoal.text(lang)) { beginCreate() }
            }
        }
    }

    private func step(_ label: CheinCopy, _ delta: Int) -> some View {
        L04Hit(haptic: .selection) { target = L04GoalTarget.step(target, by: delta) } label: {
            Text(delta < 0 ? "−" : "+")
                .font(.chein(.title1))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Circle())
        }
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityValue(Text("\(target)"))
    }

    private var header: some View {
        // Under each other at the accessibility sizes: 我的目标 and the count do not fit one line there.
        let head = L04Pair.layout(typeSize)
        return head {
            Text(L04Copy.myGoals.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer() }
            if listed.isEmpty == false {
                Text(goalsCount(listed.count).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func goalCard(_ goal: L04Goal) -> some View {
        L04Hit(haptic: .selection) {
            selectedGoalID = goal.id
            mode = "detail"
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                let head = L04Pair.layout(typeSize)
                head {
                    Text(goalTitle(goal).text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinSpace.side) }
                    Text(goal.status.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(goal.tone.color)
                        .l04Wrap(.center)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, 3)
                        .background(goal.tone.color.opacity(0.16), in: Capsule())
                }
                L04Bar(fraction: CGFloat(goal.progress) / CGFloat(max(goal.target, 1)), height: 6)
                    .padding(.top, CheinRadius.s)
                    .padding(.bottom, CheinRadius.xs)
                Text(goalMeta(goal).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
            }
            // `.§card`: 16pt padding, 16pt radius, 12pt below.
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .modifier(L04Rise())
        }
    }

    private var fab: some View {
        L04Hit(haptic: .light) {
            // The goals could not be read after the sign-in: the form that waits for them opens, not an empty one.
            let waits = keepsForm && mode == "error" && L04GoalForm.sameOwner(formOwner, me?.nickname)
            keepsForm = false
            formOwner = me?.nickname
            if waits {
                mode = "creating"
                return
            }
            routesMetric = true
            target = 5
            period = 1
            startDate = periods[1].1
            endDate = periods[1].2
            mode = "creating"
        } label: {
            Image(systemName: "plus")
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Circle())
                // `.§fab`: box-shadow 0 8px 24px rgba(0,0,0,.5) — it floats over the goal cards.
                .shadow(color: CheinColor.ground.opacity(0.5), radius: CheinRadius.s, y: CheinRadius.xs * 2)
        }
        // `.gl-fab`: 40 pt from the trailing edge, 34 pt (the home indicator's inset) from the bottom.
        .padding(.trailing, 40)
        .padding(.bottom, CheinRadius.xs / 2)
        .accessibilityLabel(Text(L04Copy.newGoal.text(lang)))
    }

    private func cancelGoal() {
        askCancel = false
        if let data = liveData {
            guard let goal = selectedGoal, cancelling == false else { return }
            let id = goal.id
            cancelling = true
            let epoch = accountEpoch
            Task { @MainActor in
                let result: L04LiveWrite = await data.l04CancelGoal(id: id)
                cancelling = false
                guard epoch == accountEpoch else { return }
                if result == .done { withAnimation(CheinMotion.push) { mode = "normal" } }
                liveWrite(result, done: L04Copy.goalCancelled)
            }
            return
        }
        withAnimation(CheinMotion.push) { mode = "normal" }
        session.say(L04Copy.goalCancelled)
    }

    private func beginCreate() {
        if endDate <= startDate {
            session.warn()
            session.say(L04Copy.endAfterStart)
            return
        }
        creating = true
        if let data = liveData {
            let routes = routesMetric
            let goalTarget = target
            let start = startDate
            let end = endDate
            let epoch = accountEpoch
            Task { @MainActor in
                let result: L04LiveWrite = await data.l04CreateGoal(routes: routes, target: goalTarget, start: start, endExclusive: end)
                creating = false
                // Created although the sign-in ended meanwhile: the kept form would only create it a second time.
                if result == .done && epoch != accountEpoch { keepsForm = false }
                // Another account signed in meanwhile: the answer is not about its goals.
                guard epoch == accountEpoch else { return }
                if result == .done { mode = "normal" }
                liveWrite(result, done: L04Copy.goalCreated)
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            session.succeed()
            let unit = routesMetric ? L04Copy.routeUnit : L04Copy.exploreDays
            let metric = routesMetric ? L04Copy.distinctRoutes : L04Copy.daysExplored
            goals.insert(L04Goal(id: "new-\(goals.count)", progress: 0, target: target, unit: unit, metric: metric, status: L04Copy.notStarted, tone: .off, start: startDate, end: endDate), at: 0)
            creating = false
            mode = "normal"
            session.say(L04Copy.goalCreated)
        }
    }
}

/// The form and the open goal stand at the top of the page. Opened from a card or from + further down a long list they
/// were out of sight, and the tap seemed to do nothing: the page goes to them.
private struct L04ScrollTop: ViewModifier {
    static let anchor = "l04-top"
    let opened: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content.onChange(of: opened) { _, now in
                guard now.isEmpty == false else { return }
                withAnimation(reduceMotion ? nil : CheinMotion.push) { proxy.scrollTo(Self.anchor, anchor: .top) }
            }
        }
    }
}

/// The goals read outlives the page that asked for it. The app keeps one goals coordinator per account, and a read
/// cancelled with its page left that coordinator loading for ever: the page then said 还没有探索目标 without asking the
/// server, and no goal could be created. A page opened again while the read runs waits for the same answer; one opened
/// for another account (`account`: the epoch of its page) never does.
@MainActor final class L04GoalsRead {
    static let shared = L04GoalsRead()
    private var running: Task<CheinLoad<[L04LiveGoal]>, Never>?
    private var account = 0

    func value(account: Int = 0, _ read: @escaping @MainActor () async -> CheinLoad<[L04LiveGoal]>) async -> CheinLoad<[L04LiveGoal]> {
        if let running, self.account == account { return await running.value }
        let task = Task { @MainActor in await read() }
        running = task
        self.account = account
        let result = await task.value
        if running == task { running = nil }
        return result
    }
}

/// Whose 创建目标 form it is. The frame closes the page for another person; the name is the page's own second check.
enum L04GoalForm {
    /// False only for two known, different names: a name the server has not told yet is nobody else's.
    static func sameOwner(_ before: String?, _ now: String?) -> Bool {
        guard let before, let now, !before.isEmpty, !now.isEmpty else { return true }
        return before == now
    }
}

/// `gStep` of the prototype and the server: 1 to 100.
enum L04GoalTarget {
    static func step(_ target: Int, by delta: Int) -> Int { min(100, max(1, target + delta)) }
}

/// Maps live goals onto the prototype goal cards.
enum L04GoalsLive {
    static func goal(_ value: L04LiveGoal) -> L04Goal {
        let status: CheinCopy
        let tone: L04Badge
        switch value.state {
        case .active:
            status = L04Copy.inProgress
            tone = .progress
        case .achieved:
            status = L04Copy.completed
            tone = .done
        case .scheduled:
            status = L04Copy.notStarted
            tone = .off
        case .ended:
            status = L04Copy.c("已结束", "Ended")
            tone = .off
        case .cancelled:
            status = L04Copy.c("已取消", "Canceled")
            tone = .off
        }
        return L04Goal(
            id: value.id,
            progress: value.progress ?? 0,
            target: value.target,
            unit: value.routes ? L04Copy.routeUnit : L04Copy.exploreDays,
            metric: value.routes ? L04Copy.distinctRoutes : L04Copy.daysExplored,
            status: status,
            tone: tone,
            start: value.start,
            end: value.endExclusive,
            progressKnown: value.progress != nil
        )
    }
}

struct AnniversaryPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var day = "2026-12-11"
    @State private var picking = false
    /// Live memories when the app registered `L04PassportData`; nil keeps the prototype cards.
    @State private var liveItems: [L04LiveMemory]?
    @State private var liveCursor: String?
    @State private var livePicked = false
    @State private var liveTick = 0
    @State private var liveReadingMore = false
    /// The `liveTick` whose list is on the page.
    @State private var shownTick: Int?

    init(state: String) {
        self.state = state
        // Live: the first frame is the loading state and the day is today (server day, China time), never the
        // prototype's 12.11 memories.
        let live = l04Live(L04PassportData.self) != nil
        _mode = State(initialValue: live && state == "normal" ? "loading" : state)
        if live { _day = State(initialValue: Self.todayInChina()) }
    }

    private static func todayInChina(_ now: Date = Date()) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", parts.year ?? 2026, parts.month ?? 1, parts.day ?? 1)
    }

    private var liveData: L04PassportData? { l04Live(L04PassportData.self) }
    private var accountEpoch: Int { liveData?.l04AccountEpoch ?? 0 }

    private func loadLive(refreshing: Bool = false) async {
        guard let data = liveData else { return }
        guard data.l04SignedIn else {
            mode = "signed-out"
            return
        }
        let epoch = accountEpoch
        let pair = monthDay
        // Native behaviour 7: a pull to refresh keeps the shown page while it reads and when the read fails.
        let keeps = refreshing && (mode == "normal" || mode == "empty" || mode == "pending")
        if !keeps { mode = "loading" }
        let result: CheinLoad<L04LiveAnniversary> = await data.l04Anniversary(
            month: livePicked ? pair.0 : nil, day: livePicked ? pair.1 : nil, cursor: nil)
        // Cancelled, or an answer for the account before.
        if Task.isCancelled || epoch != accountEpoch { return }
        switch result {
        case .loaded(let value):
            day = String(format: "%04d-%02d-%02d", value.referenceYear, value.month, value.day)
            liveItems = value.items
            liveCursor = value.nextCursor
            shownTick = liveTick
            if value.items.isEmpty {
                // A day with no memories is the prototype `empty` state, not a bare 读取更多.
                mode = "empty"
            } else {
                withAnimation(CheinMotion.push) { mode = "normal" }
            }
        case .empty:
            liveItems = []
            liveCursor = nil
            mode = "empty"
        case .failed:
            if keeps { session.say(L04Copy.refreshFailed) } else { mode = "error" }
        case .loading:
            break
        }
    }

    private func loadMoreLive(_ data: L04PassportData) {
        guard let cursor = liveCursor else {
            session.say(L04Copy.noMore)
            return
        }
        guard liveReadingMore == false else { return }
        liveReadingMore = true
        let pair = monthDay
        let picked = livePicked
        let epoch = accountEpoch
        Task { @MainActor in
            let result: CheinLoad<L04LiveAnniversary> = await data.l04Anniversary(
                month: picked ? pair.0 : nil, day: picked ? pair.1 : nil, cursor: cursor)
            liveReadingMore = false
            // 换一天 or a refresh came first: this page belongs to a list that is no longer shown.
            guard liveCursor == cursor, livePicked == picked, monthDay == pair else { return }
            guard epoch == accountEpoch else { return }
            switch result {
            case .loaded(let value):
                let current = liveItems ?? []
                liveItems = current + value.items.filter { item in current.contains { $0.id == item.id } == false }
                liveCursor = value.nextCursor
            case .empty:
                liveCursor = nil
                session.say(L04Copy.noMore)
            case .failed:
                session.warn()
                session.say(L04Copy.memoryUnread)
            case .loading:
                break
            }
        }
    }

    /// A route without a title (missing or empty) is 这条路线, never an empty line.
    static func title(_ item: L04LiveMemory) -> CheinCopy {
        guard let title = item.title, !title.isEmpty else { return L04Copy.c("这条路线", "This route") }
        return CheinCopy(zh: title, en: title)
    }

    private func liveLine(_ item: L04LiveMemory) -> CheinCopy {
        L04Copy.c("\(item.completedAt) \(L04Copy.completedWord.zh)", "\(item.completedAt) \(L04Copy.completedWord.en)")
    }

    private var monthDay: (Int, Int) {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        let month = parts.count > 1 ? parts[1] : 12
        let date = parts.count > 2 ? parts[2] : 11
        return (month, date)
    }

    var body: some View {
        ScrollView {
            // `.§an` cards are 14pt apart, the date row 14pt above them.
            VStack(alignment: .leading, spacing: CheinRadius.s + CheinRadius.xs / 4) {
                L04Header(title: L04Copy.anniversary)
                // `900 italic 64px/1` date beside a `.§pill`, 20pt in.
                // The date has one fixed size; at the accessibility sizes the pill goes under it instead of cutting it.
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: CheinSpace.side))) {
                    Text(heading)
                        .font(L04Font(.largeTitle, weight: .black, italic: true))
                        .dynamicTypeSize(.accessibility5)
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinSpace.side) }
                    L04Hit(haptic: .selection) { picking = true } label: {
                        L04AnnPill(title: L04Copy.pickDay.text(lang))
                    }
                }
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                if mode == "error" {
                    L04Banner(text: L04Copy.memoryUnread, actionTitle: L04Copy.retry, busy: true) {
                        if liveData != nil { liveTick += 1 } else { mode = "normal" }
                    }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                }
                if mode == "loading" {
                    // `ui.skeleton('cards')`: three 180pt blocks, 12pt apart, shimmering.
                    VStack(spacing: CheinSpace.cardGap) {
                        ForEach(0..<3, id: \.self) { _ in
                            CheinRadius.continuous(CheinRadius.s)
                                .fill(CheinColor.surface)
                                .frame(height: L04Metric.cardMap)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .l04Shimmer()
                    .accessibilityElement()
                    .accessibilityLabel(Text(L04Copy.loading.text(lang)))
                }
                if mode == "normal", let liveItems {
                    ForEach(Array(liveItems.enumerated()), id: \.element.id) { index, item in
                        memory(
                            item.yearsAgo,
                            Self.title(item),
                            "",
                            "",
                            line: liveLine(item),
                            topicID: item.topicID,
                            rise: index
                        )
                    }
                    // 读取更多 only while the server gave a next page, as on the goals page.
                    if liveCursor != nil {
                        L04Hit(haptic: .selection) { if let data = liveData { loadMoreLive(data) } } label: {
                            Text((liveReadingMore ? L04Copy.loading : L04Copy.loadMore).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        }
                    }
                } else if mode == "normal" {
                    memory(1, L04Copy.bundNight, "14:00", "fe-night.jpg")
                    memory(2, L04Copy.filmPlan, "10:20", "shanghai-slice.jpg")
                    L04Hit(haptic: .selection) { session.say(L04Copy.noMore) } label: {
                        Text(L04Copy.loadMore.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                }
                if mode == "empty" {
                    Text(L04Copy.noMemory.text(lang))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinSpace.sectionTop)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        // On the page's own scroll view, so the date wheels in the sheet over it never start a refresh.
        .refreshable { if liveData != nil { await loadLive(refreshing: true) } }
        .l04Fill(CheinColor.ground)
        .overlay {
            if picking {
                L04MotionSheet(onDismiss: { picking = false }) {
                    L04DateSheet(title: L04Copy.pickDay, initial: day) { next in
                        day = next
                        if liveData != nil {
                            livePicked = true
                            liveTick += 1
                            session.say(switched(next))
                            return
                        }
                        let christmas = next.hasSuffix("12-25")
                        if christmas {
                            mode = "empty"
                        } else if mode == "empty" {
                            mode = "normal"
                        }
                        session.say(switched(next))
                    }
                }
            }
        }
        // The saved sign-in came back after the page opened, or another account signed in: read again.
        .onChange(of: accountEpoch) { _, _ in
            liveItems = nil
            liveCursor = nil
            shownTick = nil
            mode = "loading"
            liveTick += 1
        }
        .task(id: liveTick) {
            // Back from 查看路线 the list stays, with every page read so far and the player's place in it.
            if shownTick == liveTick, mode == "normal", liveData?.l04SignedIn == true { return }
            await loadLive()
        }
    }

    private var heading: String {
        let pair = monthDay
        return "\(pair.0).\(pair.1 < 10 ? "0\(pair.1)" : "\(pair.1)")"
    }

    /// `.§ancv`: the memory's own cover (外滩夜行 → fe-night.jpg, 苏州河胶片计划 → shanghai-slice.jpg), centre/cover,
    /// under the prototype's 135° warm-brown wash (rgba(90,70,50,.85) → rgba(30,25,21,.95)).
    private func memory(
        _ years: Int, _ title: CheinCopy, _ time: String, _ cover: String,
        line: CheinCopy? = nil, topicID: String? = nil, rise: Int? = nil
    ) -> some View {
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            ZStack(alignment: .bottomLeading) {
                // A live memory has no cover of its own: the wash alone, no prototype photo.
                if !cover.isEmpty { CheinPicture(cover) }
                LinearGradient(
                    colors: [CheinColor.surface.opacity(0.85), CheinColor.ground.opacity(0.95)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                LinearGradient(
                    colors: [CheinColor.warning.opacity(0.12), CheinColor.warning.opacity(0.03)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                // `.§ancv`: 900 italic 30px, 14/18 in.
                Text(yearsLabel(years).text(lang))
                    .font(L04Font(.title1, weight: .black, italic: true))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
                    .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            }
            .frame(maxWidth: .infinity, alignment: .bottomLeading)
            .frame(minHeight: CheinSpace.rowHeight + CheinSpace.cta)
            // Body `padding:14px 16px 16px`: 17pt bold title, 4pt, the 80%-white line, 10pt, a `.§pill`.
            VStack(alignment: .leading, spacing: 0) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text((line ?? finishedLine(years, time)).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .l04Wrap()
                    .padding(.top, CheinRadius.xs * 3 / 4)
                // Live: only a memory that names its route opens it; the sample route r1 is for previews only.
                if topicID != nil || liveItems == nil {
                    L04Hit(haptic: .selection) {
                        if let topicID {
                            session.open(CheinLink.to("topic-detail"), params: ["id": topicID])
                        } else {
                            session.open(CheinLink.to("official-route"), params: ["id": "r1"])
                        }
                    } label: {
                        L04AnnPill(title: L04Copy.viewRoute.text(lang))
                    }
                    // Every card has the same button: VoiceOver says of which route it is.
                    .accessibilityLabel(Text("\(L04Copy.viewRoute.text(lang)), \(title.text(lang))"))
                    .padding(.top, CheinRadius.xs * 3 / 4)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            // The card stack's 12pt gap plus 2pt makes the 14pt top; the 44pt hit frame supplies 6 of the 16pt bottom.
            .padding(.top, CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.xs + CheinRadius.xs / 4)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .l04Rise(rise ?? (years - 1))
    }

    private func yearsLabel(_ years: Int) -> CheinCopy {
        if years == 1 { return L04Copy.c("1 年前", "1 year ago") }
        if years == 2 { return L04Copy.c("2 年前", "2 years ago") }
        return L04Copy.yearsAgo(years)
    }

    private func finishedLine(_ years: Int, _ time: String) -> CheinCopy {
        let pair = monthDay
        if years == 1 && time == "14:00" && pair == (12, 11) {
            return L04Copy.c("2025-12-11 14:00 完成", "Completed 2025-12-11 14:00")
        }
        if years == 2 && time == "10:20" && pair == (12, 11) {
            return L04Copy.c("2024-12-11 10:20 完成", "Completed 2024-12-11 10:20")
        }
        let stamp = String(format: "%d-%02d-%02d", 2026 - years, pair.0, pair.1) + " " + time
        return L04Copy.c("\(stamp) \(L04Copy.completedWord.zh)", "\(stamp) \(L04Copy.completedWord.en)")
    }

    private func switched(_ day: String) -> CheinCopy {
        if day == "2026-12-25" { return L04Copy.c("已换到 2026-12-25", "Switched to 2026-12-25") }
        if day == "2026-12-11" { return L04Copy.c("已换到 2026-12-11", "Switched to 2026-12-11") }
        return L04Copy.switched(day)
    }
}

struct ExportPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var range = 0
    @State private var startDate = L04Data.exportRanges[0].1
    @State private var endDate = L04Data.exportRanges[0].2
    @State private var read = 0
    @State private var dateField: L04DateField?
    @State private var shareOpen = false
    /// Live export when the app registered `L04PassportData`; nil keeps the prototype's 128 rows.
    @State private var liveTotal: Int?
    @State private var liveFile: L04LiveExportFile?
    @State private var liveRanges: [L04LiveRange] = []
    /// 准备导出 was sent and has not answered: the range is fixed until it does, and no second request starts.
    @State private var preparing = false
    /// The part being read. It outlives the page's own task: a page shown again while it runs waits for this answer.
    @State private var partRead: Task<L04LiveExportStep, Never>?

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
        if state == "reading" || state == "incomplete" { _read = State(initialValue: 64) }
        if state == "ready" { _read = State(initialValue: 128) }
        if state == "no-records" { _read = State(initialValue: 0) }
    }

    private var liveData: L04PassportData? { l04Live(L04PassportData.self) }
    private var accountEpoch: Int { liveData?.l04AccountEpoch ?? 0 }

    /// The saved sign-in came back after the page opened, or another account signed in: 准备导出 works again, and
    /// nothing prepared for the account before stays.
    private func accountChanged() {
        partRead = nil
        liveFile = nil
        liveTotal = nil
        read = 0
        shareOpen = false
        mode = "normal"
        setUpLive()
    }
    private var total: Int {
        if mode == "no-records" { return 0 }
        if liveData != nil { return liveTotal ?? 0 }
        return 128
    }
    private var ranges: [(CheinCopy, String, String)] {
        let sample = L04Data.exportRanges
        guard liveRanges.count == sample.count else { return sample }
        var result: [(CheinCopy, String, String)] = []
        for index in sample.indices {
            result.append((sample[index].0, liveRanges[index].start, liveRanges[index].endExclusive))
        }
        return result
    }

    private func setUpLive() {
        guard let data = liveData else { return }
        // The live ranges come first, so a signed-out page never shows the prototype's dates.
        if liveRanges.isEmpty {
            liveRanges = data.l04ExportRanges()
            if let first = liveRanges.first, mode == "normal" {
                startDate = first.start
                endDate = first.endExclusive
            }
        }
        if data.l04SignedIn == false {
            mode = "signed-out"
        } else if mode == "signed-out" {
            // Back from 登录: 准备导出 works again.
            mode = "normal"
        }
    }

    private func apply(_ step: L04LiveExportStep) {
        switch step {
        case .prepared(let done, let expected):
            read = done
            liveTotal = expected
            if mode != "reading" { mode = "prepared" }
        case .ready(let file):
            // No file on the phone (the write failed): never fall into the prototype's 已保存到手机.
            guard file.url != nil else {
                liveFile = nil
                mode = "error"
                return
            }
            liveFile = file
            liveTotal = file.rows
            read = file.rows
            session.succeed()
            mode = "ready"
        case .noRecords:
            liveFile = nil
            liveTotal = 0
            read = 0
            mode = "no-records"
        case .signedOut:
            mode = "signed-out"
        case .restart:
            liveFile = nil
            session.warn()
            session.say(L04Copy.c("记录有变化，请重新选择范围", "Your records changed. Choose the range again"))
            mode = "normal"
        case .failed(let message):
            session.warn()
            mode = L04ExportFlow.afterFailure(mode, total: liveTotal)
            // The reason of a refused prepare (more than 366 days, for one): 重试 alone cannot tell it.
            if mode == "error" { session.say(L04ServerLine.copy(message)) }
        }
    }

    private func prepareLive(_ data: L04PassportData) {
        // 重试 and 准备导出 each wait 0.9 s before they send: the later of the two finds the export prepared already.
        guard preparing == false, choosing else { return }
        if endDate <= startDate {
            session.warn()
            session.say(L04Copy.endAfterStart)
            return
        }
        preparing = true
        mode = "normal"
        read = 0
        liveTotal = nil
        liveFile = nil
        partRead = nil
        let start = startDate
        let end = endDate
        let epoch = accountEpoch
        Task { @MainActor in
            let step: L04LiveExportStep = await data.l04PrepareExport(start: start, endExclusive: end)
            preparing = false
            guard epoch == accountEpoch else { return }
            apply(step)
        }
    }
    private var percent: Int {
        if total == 0 { return 100 }
        return Int((Double(read) / Double(total) * 100).rounded())
    }
    private var choosing: Bool { mode == "normal" || mode == "error" || mode == "signed-out" || mode == "stale" }

    var body: some View {
        ScrollView {
            // chips → 12 → group → 20 → button; .§card blocks 12 apart.
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L04Header(title: L04Copy.exportTitle)
                if mode == "error" {
                    L04Banner(text: L04Copy.exportNotReady, actionTitle: L04Copy.retry, busy: true) {
                        if let data = liveData { prepareLive(data) } else { mode = "normal" }
                    }
                }
                if mode == "stale" {
                    L04Banner(text: L04Copy.sourceChanged)
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                }
                if choosing {
                    chips
                        .disabled(preparing)
                    VStack(spacing: 0) {
                        L04RangeRow(title: L04Copy.start, value: startDate) { dateField = .start }
                        L04RangeRow(title: L04Copy.endExclusive, value: endDate) { dateField = .end }
                    }
                    .padding(.vertical, 6)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    .disabled(preparing)
                    L04SpinButton(title: L04Copy.prepareExport, enabled: mode != "signed-out", disabledReason: L04Copy.loginFirst, loading: preparing) {
                        if let data = liveData {
                            prepareLive(data)
                            return
                        }
                        read = 0
                        mode = "prepared"
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs / 2)
                } else {
                    // `.§card`: the blocks of a prepared export are 12 pt apart.
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        progressCard
                        if mode == "no-records" {
                            Text(L04Copy.noRecordsRange.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l04Wrap(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, CheinRadius.xs)
                        }
                        if mode == "incomplete" {
                            L04Banner(text: L04Copy.exportUnfinished)
                        }
                        if mode == "ready" {
                            fileCard
                                .transition(.scale(scale: 0.96).combined(with: .opacity))
                        }
                        actions
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .overlay { exportDateLayer }
        .overlay { shareLayer }
        .task(id: mode) { await readForward() }
        .task { setUpLive() }
        .onChange(of: accountEpoch) { _, _ in accountChanged() }
        .animation(CheinMotion.push, value: mode)
    }

    @ViewBuilder private var exportDateLayer: some View {
        if let field = dateField {
            L04MotionSheet(onDismiss: { dateField = nil }) {
                L04DateSheet(
                    title: field == .start ? L04Copy.start : L04Copy.endExclusive,
                    initial: field == .start ? startDate : endDate
                ) { value in
                    if field == .start { startDate = value } else { endDate = value }
                    // A date picked by hand is no longer the preset: no chip is on, the file is titled by its dates.
                    range = -1
                }
            }
        }
    }

    @ViewBuilder private var shareLayer: some View {
        if shareOpen {
            L04MotionSheet(onDismiss: { shareOpen = false }) {
                L04ShareSurface()
            }
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(ranges.indices, id: \.self) { index in
                    L04Chip(title: ranges[index].0.text(lang), isOn: range == index) {
                        range = index
                        startDate = ranges[index].1
                        endDate = ranges[index].2
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            let figures = L04Pair.layout(typeSize, alignment: .firstTextBaseline)
            figures {
                Text("\(percent)%")
                    .font(.cheinNumber(44, relativeTo: .largeTitle, weight: .black).italic())
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Counter(percent)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text(readLabel(read, total).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .l04Wrap(.trailing)
                    .contentTransition(.numericText(value: Double(read)))
            }
            // .§tbar: a 6 pt track, the fill slides with the spring.
            L04Bar(fraction: CGFloat(percent) / 100, height: 6)
                .animation(CheinMotion.push, value: read)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var fileCard: some View {
        let card = L04Pair.layout(typeSize, spacing: CheinRadius.s + CheinRadius.xs / 4)
        return card {
            Text(L04Copy.explorationLog.text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .l04Wrap(.center)
                .padding(CheinRadius.xs / 2)
                // One character of the largest text is wider than the tile: there it takes the width it needs.
                .frame(width: typeSize.isAccessibilitySize ? nil : 46)
                .frame(minHeight: 54)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(fileTitle(range).text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(jsonlLabel(total).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: CheinRadius.xs) {
            if mode == "ready", let url = liveFile?.url {
                ShareLink(item: url) {
                    Text(L04Copy.share.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .l04Wrap(.center)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                ShareLink(item: url) {
                    Text(L04Copy.savePhone.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            } else if mode == "ready" {
                CheinButton(L04Copy.share.text(lang)) { shareOpen = true }
                    .accessibilityLabel(Text(L04Copy.shareFullFile.text(lang)))
                L04SpinButton(title: L04Copy.savePhone, kind: .secondary) {
                    session.say(L04Copy.savedOnPhone)
                }
                .accessibilityLabel(Text(L04Copy.saveFullFile.text(lang)))
            } else if mode == "incomplete" {
                CheinButton(L04Copy.share.text(lang)) { session.say(L04Copy.exportUnfinished) }
                    .accessibilityLabel(Text(L04Copy.shareFullFile.text(lang)))
                CheinButton(L04Copy.keepReading.text(lang), kind: .secondary) {
                    mode = "reading"
                }
            } else if mode == "reading" {
                Text(L04Copy.nextChunk.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .frame(maxWidth: .infinity)
            } else if mode == "prepared" {
                CheinButton(L04Copy.startReading.text(lang)) {
                    if liveData == nil { read = 64 }
                    mode = "reading"
                }
            }
            CheinButton(L04Copy.chooseRange.text(lang), kind: .secondary) { mode = "normal" }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func readForward() async {
        guard mode == "reading" else { return }
        if let data = liveData {
            // Read chunk after chunk until the snapshot is complete or a step needs the player.
            while mode == "reading" {
                // Not cancelled with the page: a cancelled part leaves the app's reader "reading" for good. The part is
                // kept there, and the page goes on with the next one when it is shown again. A page shown again before
                // the answer takes that same answer: a second request would find the reader busy and end in 导出未完成.
                let part = partRead ?? Task { @MainActor in await data.l04ReadExport() }
                partRead = part
                let step: L04LiveExportStep = await part.value
                if Task.isCancelled { return }
                partRead = nil
                if case .prepared = step {
                    apply(step)
                    continue
                }
                apply(step)
                return
            }
            return
        }
        var count = read
        while count < 128 {
            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled { return }
            count = min(128, count + 16)
            read = count
        }
        try? await Task.sleep(for: .milliseconds(400))
        if Task.isCancelled == false { mode = "ready" }
    }

    private func readLabel(_ done: Int, _ total: Int) -> CheinCopy {
        switch (done, total) {
        case (0, 128): return L04Copy.c("已读取 0 / 128 条", "Read 0 / 128 items")
        case (64, 128): return L04Copy.c("已读取 64 / 128 条", "Read 64 / 128 items")
        case (80, 128): return L04Copy.c("已读取 80 / 128 条", "Read 80 / 128 items")
        case (96, 128): return L04Copy.c("已读取 96 / 128 条", "Read 96 / 128 items")
        case (112, 128): return L04Copy.c("已读取 112 / 128 条", "Read 112 / 128 items")
        case (128, 128): return L04Copy.c("已读取 128 / 128 条", "Read 128 / 128 items")
        case (0, 0): return L04Copy.c("已读取 0 / 0 条", "Read 0 / 0 items")
        default: return L04Copy.readCount(done, total)
        }
    }

    private func fileTitle(_ index: Int) -> CheinCopy {
        switch index {
        case 0: return L04Copy.c("探索记录 · 近 30 天", "Exploration log · Last 30 days")
        case 1: return L04Copy.c("探索记录 · 今年", "Exploration log · This year")
        case 2: return L04Copy.c("探索记录 · 近一年", "Exploration log · Last 12 months")
        default: return L04Copy.c("探索记录 · \(startDate) – \(endDate)", "Exploration log · \(startDate) – \(endDate)")
        }
    }

    private func jsonlLabel(_ count: Int) -> CheinCopy {
        if count == 128 { return L04Copy.c("128 条 · JSONL", "128 items · JSONL") }
        if count == 0 { return L04Copy.c("0 条 · JSONL", "0 items · JSONL") }
        return L04Copy.jsonlCount(count)
    }
}

enum L04ExportFlow {
    /// A part that could not be read: the parts read so far stay and 继续读取 asks for the same part again
    /// (`incomplete`). Anything that fails before the reading starts is 导出暂时没准备好.
    static func afterFailure(_ mode: String, total: Int?) -> String {
        mode == "reading" && (total ?? 0) > 0 ? "incomplete" : "error"
    }
}

private enum L04DateField: String, Identifiable {
    case start
    case end
    var id: String { rawValue }
}

struct L04DateSheet: View {
    let title: CheinCopy
    let initial: String
    let onSave: (String) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.l04SheetClose) private var closeSheet
    @State private var year: Int
    @State private var month: Int
    @State private var day: Int

    init(title: CheinCopy, initial: String, onSave: @escaping (String) -> Void) {
        self.title = title
        self.initial = initial
        self.onSave = onSave
        let parts = initial.split(separator: "-").compactMap { Int($0) }
        _year = State(initialValue: parts.count > 0 ? min(2028, max(2023, parts[0])) : 2026)
        _month = State(initialValue: parts.count > 1 ? min(12, max(1, parts[1])) : 12)
        _day = State(initialValue: parts.count > 2 ? min(31, max(1, parts[2])) : 11)
    }

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                L04Hit(haptic: .light) { closeSheet() } label: {
                    Image(systemName: "xmark")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel(Text(L04Copy.close.text(lang)))
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
                    .frame(maxWidth: .infinity)
                CheinFormConfirm(isComplete: true, missing: "") {
                    onSave(formatted)
                    closeSheet()
                }
                .accessibilityLabel(Text(L04Copy.c("完成", "Done").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            ZStack {
                CheinRadius.continuous(CheinRadius.xs)
                    .fill(CheinColor.textPrimary.opacity(0.1))
                    .frame(height: row)
                    .allowsHitTesting(false)
                HStack(alignment: .top, spacing: 0) {
                    L04Wheel(id: "y", name: L04Copy.c("年份", "Year"), values: Array(2023...2028), selection: $year, row: row, pad: pad) { value in
                        yearCopy(value).text(lang)
                    }
                    L04Wheel(id: "m", name: L04Copy.c("月份", "Month"), values: Array(1...12), selection: $month, row: row, pad: pad) { value in
                        monthCopy(value).text(lang)
                    }
                    L04Wheel(id: "d", name: L04Copy.c("日期", "Day"), values: Array(1...31), selection: $day, row: row, pad: pad) { value in
                        dayCopy(value).text(lang)
                    }
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black, location: 0.3),
                            .init(color: .black, location: 0.7),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .frame(height: L04WheelBand.height)
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.vertical, CheinSpace.side)
        .cheinSheetBody()
        .l04Fill(CheinColor.ground)
    }

    /// One wheel row grows with Dynamic Type (title3), so a large year or month is never cut.
    @ScaledMetric(relativeTo: .title3) private var row: CGFloat = CheinSpace.titleToContent + CheinRadius.s
    private var pad: CGFloat { L04WheelBand.pad(row: row) }

    private var formatted: String {
        String(format: "%04d-%02d-%02d", year, month, min(day, maxDay))
    }

    private var maxDay: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
        return calendar.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    private func yearCopy(_ year: Int) -> CheinCopy {
        switch year {
        case 2023: return L04Copy.c("2023 年", "2023")
        case 2024: return L04Copy.c("2024 年", "2024")
        case 2025: return L04Copy.c("2025 年", "2025")
        case 2026: return L04Copy.c("2026 年", "2026")
        case 2027: return L04Copy.c("2027 年", "2027")
        case 2028: return L04Copy.c("2028 年", "2028")
        default: return L04Copy.c("\(year) 年", "\(year)")
        }
    }

    private func monthCopy(_ month: Int) -> CheinCopy {
        switch month {
        case 1: return L04Copy.c("1 月", "January")
        case 2: return L04Copy.c("2 月", "February")
        case 3: return L04Copy.c("3 月", "March")
        case 4: return L04Copy.c("4 月", "April")
        case 5: return L04Copy.c("5 月", "May")
        case 6: return L04Copy.c("6 月", "June")
        case 7: return L04Copy.c("7 月", "July")
        case 8: return L04Copy.c("8 月", "August")
        case 9: return L04Copy.c("9 月", "September")
        case 10: return L04Copy.c("10 月", "October")
        case 11: return L04Copy.c("11 月", "November")
        case 12: return L04Copy.c("12 月", "December")
        default: return L04Copy.c("\(month) 月", "\(month)")
        }
    }

    private func dayCopy(_ day: Int) -> CheinCopy {
        switch day {
        case 1: return L04Copy.c("1 日", "1")
        case 2: return L04Copy.c("2 日", "2")
        case 3: return L04Copy.c("3 日", "3")
        case 4: return L04Copy.c("4 日", "4")
        case 5: return L04Copy.c("5 日", "5")
        case 6: return L04Copy.c("6 日", "6")
        case 7: return L04Copy.c("7 日", "7")
        case 8: return L04Copy.c("8 日", "8")
        case 9: return L04Copy.c("9 日", "9")
        case 10: return L04Copy.c("10 日", "10")
        case 11: return L04Copy.c("11 日", "11")
        case 12: return L04Copy.c("12 日", "12")
        case 13: return L04Copy.c("13 日", "13")
        case 14: return L04Copy.c("14 日", "14")
        case 15: return L04Copy.c("15 日", "15")
        case 16: return L04Copy.c("16 日", "16")
        case 17: return L04Copy.c("17 日", "17")
        case 18: return L04Copy.c("18 日", "18")
        case 19: return L04Copy.c("19 日", "19")
        case 20: return L04Copy.c("20 日", "20")
        case 21: return L04Copy.c("21 日", "21")
        case 22: return L04Copy.c("22 日", "22")
        case 23: return L04Copy.c("23 日", "23")
        case 24: return L04Copy.c("24 日", "24")
        case 25: return L04Copy.c("25 日", "25")
        case 26: return L04Copy.c("26 日", "26")
        case 27: return L04Copy.c("27 日", "27")
        case 28: return L04Copy.c("28 日", "28")
        case 29: return L04Copy.c("29 日", "29")
        case 30: return L04Copy.c("30 日", "30")
        case 31: return L04Copy.c("31 日", "31")
        default: return L04Copy.c("\(day) 日", "\(day)")
        }
    }

}

/// The three wheels of the date sheet: the space above the first value leaves the chosen one in the middle, under the
/// lighter band, also when the rows have grown with the text.
enum L04WheelBand {
    static var height: CGFloat { CheinSpace.rowHeight * 3 + CheinSpace.sectionTop }
    static func pad(row: CGFloat) -> CGFloat { max(0, (height - row) / 2) }
}

private struct L04Wheel: View {
    let id: String
    let name: CheinCopy
    let values: [Int]
    @Binding var selection: Int
    let row: CGFloat
    let pad: CGFloat
    let label: (Int) -> String
    @State private var live = false
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear.frame(height: pad)
                    ForEach(values, id: \.self) { value in
                        Text(label(value))
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.textPrimary)
                            // A row is one line high: a long month at the largest text gets smaller, never cut.
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .frame(maxWidth: .infinity)
                            .frame(height: row)
                            .id(value)
                    }
                    Color.clear.frame(height: pad)
                }
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: L04WheelOffset.self,
                            value: [id: geo.frame(in: .named(id)).minY]
                        )
                    }
                }
            }
            .coordinateSpace(name: id)
            .scrollIndicators(.hidden)
            .onAppear {
                proxy.scrollTo(selection, anchor: .center)
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(120))
                    live = true
                }
            }
            .onPreferenceChange(L04WheelOffset.self) { offsets in
                guard live, let minY = offsets[id] else { return }
                let index = Int(((-minY) / row).rounded())
                let next = values[min(max(0, index), values.count - 1)]
                if selection != next { selection = next }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(name.text(lang)))
            .accessibilityValue(Text(label(selection)))
            .accessibilityAdjustableAction { direction in
                guard let index = values.firstIndex(of: selection) else { return }
                let nextIndex = direction == .increment ? index + 1 : index - 1
                guard values.indices.contains(nextIndex) else { return }
                selection = values[nextIndex]
                withAnimation(CheinMotion.glass) { proxy.scrollTo(values[nextIndex], anchor: .center) }
            }
        }
    }
}

private struct L04WheelOffset: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct L04SpinButton: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var enabled: Bool = true
    var disabledReason: CheinCopy? = nil
    var compact: Bool = false
    /// The request the action sent is still running: the button waits and takes no second tap.
    var loading: Bool = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var busy = false
    private var waits: Bool { busy || loading }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L04Hit(haptic: .medium) { run() } label: {
                HStack(spacing: CheinRadius.xs) {
                    Text(title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .l04Wrap(.center)
                    if waits {
                        ProgressView()
                            .controlSize(.small)
                            .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                    }
                }
                .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
                .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .overlay {
                    if kind == .secondary {
                        Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                    }
                }
            }
            .disabled(waits || enabled == false)
            .opacity(enabled ? 1 : 0.4)
            .accessibilityValue(Text(waits ? L04Copy.loading.text(lang) : ""))
            if enabled == false, let disabledReason {
                Text(disabledReason.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func run() {
        guard waits == false, enabled else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            // The prototype's `data-busy` success. Live, nothing was sent yet: only the answer may feel like success.
            if CheinData.samplesAllowed { session.succeed() }
            busy = false
            action()
        }
    }
}

private struct L04SheetCloseKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}


extension EnvironmentValues {
    var l04SheetClose: () -> Void {
        get { self[L04SheetCloseKey.self] }
        set { self[L04SheetCloseKey.self] = newValue }
    }
}

struct L04MotionSheet<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        CheinSheetHost(onClose: onDismiss) {
            content()
                .environment(\.l04SheetClose, onDismiss)
        }
    }
}

struct L04ShareSurface: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L04Copy.shareFullFile.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            Text(L04Copy.exportJSONL.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            L04SpinButton(title: L04Copy.share) {
                session.say(L04Copy.fileShared)
            }
            L04SpinButton(title: L04Copy.saveFullFile, kind: .secondary) {
                session.say(L04Copy.savedOnPhone)
            }
        }
        .padding(CheinSpace.side)
    }
}

/// `.§pill`: 32pt tall, 14pt in, 600 13px on 12% white — drawn inside a 44pt hit area.
fileprivate struct L04AnnPill: View {
    let title: String
    var ink: Color = CheinColor.textPrimary
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(ink)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
            .frame(minHeight: CheinSpace.sectionTop + CheinRadius.xs / 4)
            .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Capsule())
    }
}

/// tools.js `.mr-chart` metrics.
private enum MonthlyChart {
    static let height: CGFloat = 177
    static let barMax: CGFloat = 106
}

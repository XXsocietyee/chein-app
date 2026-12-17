import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct MonthlyPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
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

    private var liveData: L04PassportData? { CheinData.resolve(L04PassportData.self) }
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

    private func loadLive() async {
        guard let data = liveData else { return }
        guard data.l04SignedIn else {
            mode = "signed-out"
            return
        }
        if liveMonths.isEmpty { liveMonths = data.l04RecapMonths() }
        guard let key = liveMonth, let recapKind = L04LiveRecapKind(rawValue: kind) else { return }
        liveRecap = nil
        mode = "loading"
        let result: CheinLoad<L04LiveRecap> = await data.l04MonthlyRecap(month: key, kind: recapKind, beforeID: nil)
        if Task.isCancelled { return }
        switch result {
        case .loaded(let value):
            liveRecap = value
            extra = value.nextBeforeID == nil
            withAnimation(CheinMotion.push) { mode = "normal" }
        case .empty:
            extra = true
            mode = "empty"
        case .failed:
            mode = "error"
        case .loading:
            break
        }
    }

    private func loadMoreLive(_ data: L04PassportData) {
        guard let current = liveRecap, let before = current.nextBeforeID, let key = liveMonth,
              let recapKind = L04LiveRecapKind(rawValue: kind) else { return }
        readingMore = true
        Task { @MainActor in
            let result: CheinLoad<L04LiveRecap> = await data.l04MonthlyRecap(month: key, kind: recapKind, beforeID: before)
            readingMore = false
            switch result {
            case .loaded(let next):
                guard liveMonth == key, kind == recapKind.rawValue else { return }
                var merged = current
                merged.rows = current.rows + next.rows.filter { row in current.rows.contains { $0.id == row.id } == false }
                merged.nextBeforeID = next.nextBeforeID
                liveRecap = merged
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
                    L04Banner(text: L04Copy.readFailed, actionTitle: L04Copy.retry, busy: true) {
                        if liveData != nil { liveTick += 1 } else { mode = "normal" }
                    }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginToUse, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                }
                if mode == "loading" {
                    Text(L04Copy.readingMonth.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                if zero == false && mode != "loading" && mode != "signed-out" { hero }
                chips
                if zero == false && mode == "normal" && weeks.isEmpty == false { chart }
                if mode == "normal" && zero == false { rows }
                if (mode == "normal" || mode == "empty") && (zero || items.isEmpty) {
                    Text(L04Copy.noneThisKind.text(lang))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinSpace.sectionTop + CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .l04SwipeBack { session.pop() }
        .task(id: "\(month)-\(kind)-\(liveTick)") { await loadLive() }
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
            // `.§hero`: 900 italic 88px. The largest Dynamic Type large title (60pt) grown to the prototype's size.
            Text("\(counts[0])")
                .font(L04Font(.largeTitle, weight: .black, italic: true))
                .dynamicTypeSize(.accessibility5)
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .l04Counter(counts[0])
                .scaleEffect(1.45, anchor: .topLeading)
                .padding(.bottom, CheinSpace.sectionTop)
                .padding(.top, CheinRadius.xs)
            Text(L04Copy.routesDone.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinSpace.side)
            // `.§stats`: 26pt 800 italic readings, 60pt apart, 18pt above the chips.
            HStack(alignment: .top, spacing: CheinSpace.side + CheinSpace.side + CheinSpace.titleToContent + CheinRadius.xs / 2) {
                sideStat(counts[1], L04Copy.firstPlace)
                sideStat(counts[2], L04Copy.fortune)
            }
            if mode == "normal" {
                Text(L04Copy.recapFootnote.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
                    .padding(.top, CheinRadius.s)
            }
        }
        // .§hero / .§stats are inset 20 pt.
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
    }

    private func sideStat(_ value: Int, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text("\(value)")
                .font(L04Font(.title1, weight: .heavy, italic: true))
                .foregroundStyle(CheinColor.textPrimary)
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap()
        }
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

    private var chart: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(weeklyTitle(kind).text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            let peak = weeks.max() ?? 0
            HStack(alignment: .bottom, spacing: CheinRadius.s) {
                ForEach(weeks.indices, id: \.self) { index in
                    let count = weeks[index]
                    let on = selectedWeek == index || (peak > 0 && count == peak)
                    L04Hit(haptic: .selection) {
                        selectedWeek = index
                        session.say(weekOutcome(index + 1, count))
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Text("\(count)")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                            // .§bar: 8 pt top corners, 4 pt bottom corners.
                            UnevenRoundedRectangle(
                                topLeadingRadius: CheinRadius.xs,
                                bottomLeadingRadius: CheinRadius.xs / 2,
                                bottomTrailingRadius: CheinRadius.xs / 2,
                                topTrailingRadius: CheinRadius.xs,
                                style: .continuous
                            )
                                .fill(on ? CheinColor.primaryFill : CheinColor.secondaryFill)
                                .frame(height: barHeight(count, peak: peak))
                            Text(weekName(index + 1).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .l04Wrap(.center)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .bottom)
                    }
                }
            }
            .frame(height: L04Metric.chart)
            .animation(CheinMotion.push, value: kind)
            .animation(CheinMotion.push, value: month)
            .animation(CheinMotion.push, value: selectedWeek)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func barHeight(_ count: Int, peak: Int) -> CGFloat {
        let maxBar = CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.s
        let floor = CheinRadius.xs * 0.75
        guard peak > 0, count > 0 else { return floor }
        return max(floor, maxBar * CGFloat(count) / CGFloat(peak))
    }

    private var items: [(String, CheinCopy)] {
        if zero { return [] }
        if let liveRecap {
            let kindCopy = kinds[max(0, min(2, kind))]
            return liveRecap.rows.map { row in
                (row.title, L04Copy.c("\(row.day) · \(kindCopy.zh)", "\(row.day) · \(kindCopy.en)"))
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

    private func recordRow(_ title: String, _ subtitle: String) -> some View {
        L04Hit(haptic: .selection) { session.open(CheinLink.to("roam-record")) } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(subtitle)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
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
        case 1: return L04Copy.c("每周首次地点", "Weekly first location")
        case 2: return L04Copy.c("每周城市签", "Weekly city fortune")
        default: return L04Copy.c("每周路线", "Weekly route")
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
            "12-10-0": L04Copy.c("2026-12-10 · 路线", "2026-12-10 · Route"),
            "12-06-0": L04Copy.c("2026-12-06 · 路线", "2026-12-06 · Route"),
            "12-03-0": L04Copy.c("2026-12-03 · 路线", "2026-12-03 · Route"),
            "12-01-0": L04Copy.c("2026-12-01 · 路线", "2026-12-01 · Route"),
            "12-10-1": L04Copy.c("2026-12-10 · 首次地点", "2026-12-10 · First location"),
            "12-01-1": L04Copy.c("2026-12-01 · 首次地点", "2026-12-01 · First location"),
            "12-10-2": L04Copy.c("2026-12-10 · 城市签", "2026-12-10 · City fortune"),
            "12-01-2": L04Copy.c("2026-12-01 · 城市签", "2026-12-01 · City fortune"),
            "11-10-0": L04Copy.c("2026-11-10 · 路线", "2026-11-10 · Route"),
            "11-06-0": L04Copy.c("2026-11-06 · 路线", "2026-11-06 · Route"),
            "11-03-0": L04Copy.c("2026-11-03 · 路线", "2026-11-03 · Route"),
            "11-01-0": L04Copy.c("2026-11-01 · 路线", "2026-11-01 · Route"),
            "11-10-1": L04Copy.c("2026-11-10 · 首次地点", "2026-11-10 · First location"),
            "11-01-1": L04Copy.c("2026-11-01 · 首次地点", "2026-11-01 · First location"),
            "11-10-2": L04Copy.c("2026-11-10 · 城市签", "2026-11-10 · City fortune"),
            "11-01-2": L04Copy.c("2026-11-01 · 城市签", "2026-11-01 · City fortune")
        ]
        if let line = lines["\(month)-\(day)-\(kind)"] { return line }
        let kindCopy = kinds[kind]
        return L04Copy.c("2026-\(month)-\(day) · \(kindCopy.zh)", "2026-\(month)-\(day) · \(kindCopy.en)")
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
    @State private var endDate = "2026-12-31"
    @State private var dateField: L04DateField?
    @State private var askCancel = false
    @State private var creating = false
    /// Live goals when the app registered `L04PassportData`; nil keeps the prototype goals.
    @State private var liveGoals: [L04LiveGoal]?
    @State private var livePeriods: [L04LiveRange] = []
    @State private var selectedGoalID: String?
    @State private var liveTick = 0
    @Namespace private var metricThumb
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var goalSize: CGFloat = 64

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var liveData: L04PassportData? { CheinData.resolve(L04PassportData.self) }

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
        if let selectedGoalID, let goal = goals.first(where: { $0.id == selectedGoalID }) { return goal }
        return goals.first
    }

    private var selectedCancellable: Bool {
        guard let liveGoals else { return true }
        guard let goal = selectedGoal else { return false }
        return liveGoals.first(where: { $0.id == goal.id })?.cancellable ?? false
    }

    private func loadLive() async {
        guard let data = liveData else { return }
        guard data.l04SignedIn else {
            mode = "signed-out"
            return
        }
        livePeriods = data.l04GoalPeriods()
        if liveGoals == nil { mode = "loading" }
        let result: CheinLoad<[L04LiveGoal]> = await data.l04Goals()
        if Task.isCancelled { return }
        switch result {
        case .loaded(let value):
            liveGoals = value
            goals = value.map { L04GoalsLive.goal($0) }
            mode = data.l04GoalPending ? "pending" : "normal"
        case .empty:
            liveGoals = []
            goals = []
            mode = data.l04GoalPending ? "pending" : "empty"
        case .failed:
            // Never show the prototype goals g1 / g2 under a live read failure.
            if liveGoals == nil { goals = [] }
            mode = "error"
        case .loading:
            break
        }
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
            mode = "signed-out"
        case .failed(let message):
            session.warn()
            session.say(CheinCopy(zh: message, en: message))
            if mode == "detail" { mode = "normal" }
        }
    }

    private var listed: [L04Goal] {
        if mode == "empty" || mode == "loading" || mode == "signed-out" { return [] }
        return goals
    }

    var body: some View {
        ScrollView {
            // The goals list runs on a 12pt rhythm (section head, cards, 读取更多), not 30pt section gaps.
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L04Header(title: L04Copy.goals, titleSpacing: mode == "creating" ? 0 : CheinSpace.side)
                if mode == "error" {
                    L04Banner(text: L04Copy.goalUnread, actionTitle: L04Copy.retry, busy: true) {
                        if liveData != nil { liveTick += 1 } else { mode = "normal" }
                    }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                }
                if mode == "pending" {
                    L04SpinButton(title: L04Copy.retryOriginal) {
                        if let data = liveData {
                            Task { @MainActor in
                                let result: L04LiveWrite = await data.l04RetryGoal()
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
                    .padding(.top, CheinRadius.s)
                if mode == "loading" {
                    Text(L04Copy.loading.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                ForEach(listed) { goal in
                    goalCard(goal)
                }
                if listed.isEmpty && mode != "loading" && mode != "error" {
                    L04StateBox(symbol: "flag", title: L04Copy.noGoals)
                }
                if listed.isEmpty == false {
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
        .l04Fill(CheinColor.ground)
        .overlay(alignment: .bottomTrailing) {
            if mode != "creating" { fab }
        }
        .overlay { cancelLayer }
        .overlay { goalDateLayer }
        .animation(CheinMotion.pop, value: askCancel)
        .l04SwipeBack { session.pop() }
        .task(id: liveTick) { await loadLive() }
    }

    @ViewBuilder private var cancelLayer: some View {
        if askCancel {
            ZStack {
                CheinColor.ground.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture { askCancel = false }
                cancelDialog
            }
            .transition(.scale(scale: 0.6).combined(with: .opacity))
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
                }
            }
            .transition(.move(edge: .bottom))
        }
    }

    private func detail(_ goal: L04Goal) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text("\(goal.metric.text(lang)) · \(goal.status.text(lang))")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                Text("\(goal.progress)")
                    .font(L04Font(.largeTitle, weight: .heavy, italic: true))
                Text("/ \(goal.target)")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .foregroundStyle(CheinColor.textPrimary)
            L04Bar(fraction: CGFloat(goal.progress) / CGFloat(goal.target))
            Text(span(goal.start, goal.end).text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            HStack(spacing: CheinSpace.side) {
                L04Hit(haptic: .selection) { mode = "normal" } label: {
                    Text(L04Copy.collapse.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                if selectedCancellable {
                    L04Hit(haptic: .light) { askCancel = true } label: {
                        Text(L04Copy.c("取消此目标", "Cancel this goal").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.destructive)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: 0) {
                metricTab(L04Copy.distinctRoutes, on: routesMetric) { withAnimation(CheinMotion.glass) { routesMetric = true } }
                metricTab(L04Copy.daysExplored, on: routesMetric == false) { withAnimation(CheinMotion.glass) { routesMetric = false } }
            }
            .padding(CheinRadius.xs / 2)
            .background(CheinColor.surface, in: Capsule())
            let stepper = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
                : AnyLayout(HStackLayout(spacing: 28))
            stepper {
                step(L04Copy.decrease, -1)
                Text("\(target)")
                    .font(.system(size: goalSize, weight: .black).italic())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Counter(target)
                    .frame(minWidth: 80)
                step(L04Copy.increase, 1)
            }
            .frame(maxWidth: .infinity)
            Text((routesMetric ? L04Copy.differentRoutes : L04Copy.exploreDays).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
                .frame(maxWidth: .infinity)
            Text(L04Copy.timeRange.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            HStack(spacing: CheinRadius.xs) {
                ForEach(periods.indices, id: \.self) { index in
                    let item = periods[index]
                    L04Chip(title: item.0.text(lang), isOn: period == index) {
                        period = index
                        startDate = item.1
                        endDate = item.2
                    }
                }
            }
            VStack(spacing: 0) {
                CheinRow(L04Copy.start.text(lang), value: startDate) { dateField = .start }
                CheinRow(L04Copy.endExclusive.text(lang), value: endDate) { dateField = .end }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            createControl
                .padding(.top, CheinRadius.xs)
            CheinButton(L04Copy.decideLater.text(lang), kind: .secondary) { mode = "normal" }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func metricTab(_ title: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        L04Hit(haptic: .selection, action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                .l04Wrap(.center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinRadius.xs)
                .background {
                    // .seg .thumb: one white capsule slides between the two halves.
                    if on {
                        Capsule()
                            .fill(CheinColor.primaryFill)
                            .matchedGeometryEffect(id: "thumb", in: metricThumb)
                    }
                }
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func span(_ start: String, _ end: String) -> CheinCopy {
        if start == "2026-10-15" && end == "2026-11-01" {
            return L04Copy.c("2026-10-15 至 2026-11-01（不含）", "2026-10-15 to 2026-11-01 (exclusive)")
        }
        return L04Copy.c("\(start) 至 \(end)（不含）", "\(start) to \(end) (exclusive)")
    }

    private func goalTitle(_ goal: L04Goal) -> CheinCopy {
        if goal.id == "g1" { return L04Copy.c("2 / 5 条路线", "2 / 5 routes") }
        if goal.id == "g2" { return L04Copy.c("3 / 3 个探索日", "3 / 3 exploration days") }
        return L04Copy.c("\(goal.progress) / \(goal.target) \(goal.unit.zh)", "\(goal.progress) / \(goal.target) \(goal.unit.en)")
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
        L04Hit(haptic: .selection) { target = min(99, max(1, target + delta)) } label: {
            Text(delta < 0 ? "−" : "+")
                .font(.chein(.title1))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Circle())
        }
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var header: some View {
        HStack {
            Text(L04Copy.myGoals.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Spacer()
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
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                HStack {
                    Text(goalTitle(goal).text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Spacer(minLength: CheinSpace.side)
                    Text(goal.status.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(goal.tone.color)
                        .l04Wrap(.center)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, CheinRadius.xs / 2)
                        .background(goal.tone.color.opacity(0.16), in: Capsule())
                }
                L04Bar(fraction: CGFloat(goal.progress) / CGFloat(max(goal.target, 1)), height: CheinRadius.xs - CheinRadius.xs / 4)
                Text(goalMeta(goal).text(lang))
                    .font(.chein(.footnote))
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
        .padding(CheinSpace.side)
        .accessibilityLabel(Text(L04Copy.newGoal.text(lang)))
    }

    private var cancelDialog: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L04Copy.cancelGoalTitle.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            Text(L04Copy.cancelGoalBody.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            L04Hit(haptic: .light) {
                askCancel = false
                if let data = liveData, let goal = selectedGoal {
                    let id = goal.id
                    Task { @MainActor in
                        let result: L04LiveWrite = await data.l04CancelGoal(id: id)
                        if result == .done { withAnimation(CheinMotion.push) { mode = "normal" } }
                        liveWrite(result, done: L04Copy.goalCancelled)
                    }
                    return
                }
                withAnimation(CheinMotion.push) { mode = "normal" }
                session.say(L04Copy.goalCancelled)
            } label: {
                Text(L04Copy.cancelGoal.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.destructive, in: Capsule())
            }
            CheinButton(L04Copy.notNow.text(lang), kind: .secondary) { askCancel = false }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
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
            Task { @MainActor in
                let result: L04LiveWrite = await data.l04CreateGoal(routes: routes, target: goalTarget, start: start, endExclusive: end)
                creating = false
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
            status = L04Copy.c("已取消", "Cancelled")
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
            end: value.endExclusive
        )
    }
}

struct AnniversaryPage: View {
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

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var liveData: L04PassportData? { CheinData.resolve(L04PassportData.self) }

    private func loadLive() async {
        guard let data = liveData else { return }
        guard data.l04SignedIn else {
            mode = "signed-out"
            return
        }
        let pair = monthDay
        mode = "loading"
        let result: CheinLoad<L04LiveAnniversary> = await data.l04Anniversary(
            month: livePicked ? pair.0 : nil, day: livePicked ? pair.1 : nil, cursor: nil)
        if Task.isCancelled { return }
        switch result {
        case .loaded(let value):
            day = String(format: "%04d-%02d-%02d", value.referenceYear, value.month, value.day)
            liveItems = value.items
            liveCursor = value.nextCursor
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
            mode = "error"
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
        Task { @MainActor in
            let result: CheinLoad<L04LiveAnniversary> = await data.l04Anniversary(
                month: picked ? pair.0 : nil, day: picked ? pair.1 : nil, cursor: cursor)
            liveReadingMore = false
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
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Text(heading)
                        .font(L04Font(.largeTitle, weight: .black, italic: true))
                        .dynamicTypeSize(.accessibility5)
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: CheinSpace.side)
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
                }
                if mode == "normal", let liveItems {
                    ForEach(Array(liveItems.enumerated()), id: \.element.id) { index, item in
                        memory(
                            item.yearsAgo,
                            item.title.map { CheinCopy(zh: $0, en: $0) } ?? L04Copy.c("这条路线", "This route"),
                            "",
                            index % 2 == 0 ? "fe-night.jpg" : "shanghai-slice.jpg",
                            line: liveLine(item),
                            topicID: item.topicID,
                            rise: index
                        )
                    }
                    L04Hit(haptic: .selection) { if let data = liveData { loadMoreLive(data) } } label: {
                        Text((liveReadingMore ? L04Copy.loading : L04Copy.loadMore).text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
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
        .l04SwipeBack { session.pop() }
        .task(id: liveTick) { await loadLive() }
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
                CheinPicture(cover)
                LinearGradient(
                    colors: [CheinColor.surface.opacity(0.85), CheinColor.ground.opacity(0.95)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                LinearGradient(
                    colors: [CheinColor.warning.opacity(0.22), CheinColor.warning.opacity(0.06)],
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
            .frame(height: CheinSpace.rowHeight + CheinSpace.cta)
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
                    .padding(.top, CheinRadius.xs / 2)
                L04Hit(haptic: .selection) {
                    if let topicID {
                        session.open(CheinLink.to("topic-detail"), params: ["id": topicID])
                    } else {
                        session.open(CheinLink.to("official-route"), params: ["id": "r1"])
                    }
                } label: {
                    L04AnnPill(title: L04Copy.viewRoute.text(lang))
                }
                .padding(.top, CheinRadius.xs / 4)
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
            return L04Copy.c("2025-12-11 14:00 完成", "2025-12-11 14:00 completed")
        }
        if years == 2 && time == "10:20" && pair == (12, 11) {
            return L04Copy.c("2024-12-11 10:20 完成", "2024-12-11 10:20 completed")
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

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
        if state == "reading" || state == "incomplete" { _read = State(initialValue: 64) }
        if state == "ready" { _read = State(initialValue: 128) }
        if state == "no-records" { _read = State(initialValue: 0) }
    }

    private var liveData: L04PassportData? { CheinData.resolve(L04PassportData.self) }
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
        if data.l04SignedIn == false {
            mode = "signed-out"
            return
        }
        if liveRanges.isEmpty {
            liveRanges = data.l04ExportRanges()
            if let first = liveRanges.first, mode == "normal" {
                startDate = first.start
                endDate = first.endExclusive
            }
        }
    }

    private func apply(_ step: L04LiveExportStep) {
        switch step {
        case .prepared(let done, let expected):
            read = done
            liveTotal = expected
            if mode != "reading" { mode = "prepared" }
        case .ready(let file):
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
        case .failed:
            mode = "error"
        }
    }

    private func prepareLive(_ data: L04PassportData) {
        if endDate <= startDate {
            session.warn()
            session.say(L04Copy.endAfterStart)
            return
        }
        read = 0
        liveTotal = nil
        liveFile = nil
        let start = startDate
        let end = endDate
        Task { @MainActor in
            let step: L04LiveExportStep = await data.l04PrepareExport(start: start, endExclusive: end)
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
                    L04Banner(text: L04Copy.exportNotReady, actionTitle: L04Copy.retry, busy: true) { mode = "normal" }
                }
                if mode == "stale" {
                    L04Banner(text: L04Copy.sourceChanged)
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                }
                if choosing {
                    chips
                    VStack(spacing: 0) {
                        CheinRow(L04Copy.start.text(lang), value: startDate) { dateField = .start }
                        CheinRow(L04Copy.endExclusive.text(lang), value: endDate) { dateField = .end }
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    L04SpinButton(title: L04Copy.prepareExport, enabled: mode != "signed-out", disabledReason: L04Copy.loginFirst) {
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
                    progressCard
                    if mode == "no-records" {
                        Text(L04Copy.noRecordsRange.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l04Wrap(.center)
                            .frame(maxWidth: .infinity)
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
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .overlay { exportDateLayer }
        .overlay { shareLayer }
        .l04SwipeBack { session.pop() }
        .task(id: mode) { await readForward() }
        .task { setUpLive() }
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
            HStack(spacing: CheinRadius.xs) {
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
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(percent)%")
                    .font(L04Font(.largeTitle, weight: .black, italic: true))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Counter(percent)
                Spacer()
                Text(readLabel(read, total).text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .l04Wrap(.trailing)
                    .contentTransition(.numericText(value: Double(read)))
            }
            // .§tbar: a 6 pt track, the fill slides with the spring.
            L04Bar(fraction: CGFloat(percent) / 100, height: CheinRadius.xs * 0.75)
                .animation(CheinMotion.push, value: read)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var fileCard: some View {
        HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
            Text(L04Copy.explorationLog.text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .l04Wrap(.center)
                .padding(CheinRadius.xs / 2)
                .frame(width: CheinSpace.cta - CheinRadius.xs, height: CheinSpace.fieldHeight)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(fileTitle(range).text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(jsonlLabel(total).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: CheinSpace.side) {
            if mode == "ready", let url = liveFile?.url {
                ShareLink(item: url) {
                    Text(L04Copy.share.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                ShareLink(item: url) {
                    Text(L04Copy.savePhone.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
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
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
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
                let step: L04LiveExportStep = await data.l04ReadExport()
                if Task.isCancelled { return }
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
        case 2: return L04Copy.c("探索记录 · 近一年", "Exploration log · Last year")
        default: return L04Copy.c("探索记录 · 近 30 天", "Exploration log · Last 30 days")
        }
    }

    private func jsonlLabel(_ count: Int) -> CheinCopy {
        if count == 128 { return L04Copy.c("128 条 · JSONL", "128 items · JSONL") }
        if count == 0 { return L04Copy.c("0 条 · JSONL", "0 items · JSONL") }
        return L04Copy.jsonlCount(count)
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
                    .l04HeaderDrag()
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
                    L04Wheel(id: "y", values: Array(2023...2028), selection: $year, row: row, pad: pad) { value in
                        yearCopy(value).text(lang)
                    }
                    L04Wheel(id: "m", values: Array(1...12), selection: $month, row: row, pad: pad) { value in
                        monthCopy(value).text(lang)
                    }
                    L04Wheel(id: "d", values: Array(1...31), selection: $day, row: row, pad: pad) { value in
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
            .frame(height: CheinSpace.rowHeight * 3 + CheinSpace.sectionTop)
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.vertical, CheinSpace.side)
        .l04Fill(CheinColor.ground)
        #if os(iOS)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        #endif
    }

    private var row: CGFloat { CheinSpace.titleToContent + CheinRadius.s }
    private var pad: CGFloat { CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.xs / 2 }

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

private struct L04Wheel: View {
    let id: String
    let values: [Int]
    @Binding var selection: Int
    let row: CGFloat
    let pad: CGFloat
    let label: (Int) -> String
    @State private var live = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear.frame(height: pad)
                    ForEach(values, id: \.self) { value in
                        Text(label(value))
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l04Wrap(.center)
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
            .accessibilityLabel(Text(label(selection)))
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
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L04Hit(haptic: .medium) { run() } label: {
                HStack(spacing: CheinRadius.xs) {
                    Text(title.text(lang))
                        .font(.chein(compact ? .footnote : .body, weight: .semibold))
                        .l04Wrap(.center)
                    if busy {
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
            .disabled(busy || enabled == false)
            .opacity(enabled ? 1 : 0.4)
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
        guard busy == false, enabled else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            session.succeed()
            busy = false
            action()
        }
    }
}

struct L04SheetDragAction {
    var move: (CGFloat) -> Void
    var end: (CGFloat, CGFloat, CGFloat) -> Void
}

struct L04SheetDragKey: EnvironmentKey {
    static let defaultValue: L04SheetDragAction? = nil
}

private struct L04SheetCloseKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

private struct L04SheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension EnvironmentValues {
    var l04SheetDrag: L04SheetDragAction? {
        get { self[L04SheetDragKey.self] }
        set { self[L04SheetDragKey.self] = newValue }
    }

    var l04SheetClose: () -> Void {
        get { self[L04SheetCloseKey.self] }
        set { self[L04SheetCloseKey.self] = newValue }
    }
}

extension View {
    func l04HeaderDrag() -> some View {
        modifier(L04HeaderDrag())
    }

    func l04SwipeBack(back: @escaping () -> Void) -> some View {
        modifier(L04SwipeBack(back: back))
    }
}

private struct L04HeaderDrag: ViewModifier {
    @Environment(\.l04SheetDrag) private var drag

    func body(content: Content) -> some View {
        content.gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in drag?.move(value.translation.height) }
                .onEnded { value in
                    drag?.end(value.translation.height, value.predictedEndTranslation.height, value.velocity.height)
                }
        )
    }
}

struct L04MotionSheet<Content: View>: View {
    let onDismiss: () -> Void
    var tucked: Bool = false
    @ViewBuilder var content: () -> Content
    @State private var on = false
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var height: CGFloat = 360
    @State private var dismissTick = 0
    @State private var releaseV: CGFloat = 0
    @State private var snapIn = false
    @State private var snapGave = false
    @State private var dismissTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let travel = max(height, 1)
            ZStack(alignment: .bottom) {
                CheinColor.ground.opacity(0.55 * scrim)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close(travel) }
                VStack(spacing: 0) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.sectionTop + CheinSpace.side, height: CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .l04HeaderDrag()
                    content()
                }
                .background(CheinColor.ground)
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: CheinRadius.sheet,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: CheinRadius.sheet
                    )
                )
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: L04SheetHeightKey.self, value: proxy.size.height)
                    }
                }
                .scaleEffect(tucked ? 0.92 : 1, anchor: .bottom)
                .offset(y: (on ? 0 : geo.size.height) + drag)
            }
            .animation(dragging ? nil : sheetMotion, value: drag)
            .animation(dragging ? nil : sheetMotion, value: on)
            .animation(CheinMotion.sheet, value: tucked)
            .environment(\.l04SheetDrag, L04SheetDragAction(
                move: { value in
                    dismissTask?.cancel()
                    let cap = max(travel, 1)
                    let inside = value > cap * 0.45
                    if inside && !snapIn {
                        snapIn = true
                        snapGave = true
                        dismissTick += 1
                    } else if !inside {
                        snapIn = false
                    }
                    var tx = Transaction()
                    tx.disablesAnimations = true
                    withTransaction(tx) {
                        dragging = true
                        on = true
                        drag = L04Feel.resist(value, range: 0...cap)
                    }
                },
                end: { value, predicted, velocity in
                    dragging = false
                    snapIn = false
                    releaseV = velocity
                    if predicted > travel * 0.45 || value > travel * 0.45 {
                        let tick = !snapGave
                        snapGave = false
                        close(travel, velocity: velocity, tick: tick)
                    } else {
                        snapGave = false
                        drag = 0
                    }
                }
            ))
            .environment(\.l04SheetClose, { close(travel) })
            .onPreferenceChange(L04SheetHeightKey.self) { height = $0 }
            .onAppear { withAnimation(CheinMotion.sheet) { on = true } }
        }
        .ignoresSafeArea(edges: .bottom)
        .cheinHaptic(.light, trigger: dismissTick)
    }

    private var scrim: CGFloat {
        guard on else { return 0 }
        return max(0, 1 - max(0, drag) / max(height, 1))
    }

    private var sheetMotion: Animation {
        releaseV == 0 ? CheinMotion.sheet : L04Feel.spring(response: 0.33, dampingFraction: 1, velocity: releaseV)
    }

    private func close(_ travel: CGFloat, velocity: CGFloat = 0, tick: Bool = true) {
        dismissTask?.cancel()
        if tick { dismissTick += 1 }
        dragging = false
        releaseV = velocity
        drag = travel
        on = false
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            guard !Task.isCancelled else { return }
            onDismiss()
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
                .l04HeaderDrag()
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

private struct L04SwipeBack: ViewModifier {
    let back: () -> Void
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var tracking = false
    @State private var finishing = false
    @State private var width: CGFloat = 390
    @State private var releaseV: CGFloat = 0
    @State private var snapIn = false
    @State private var snapTick = 0
    @State private var popTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .offset(x: drag)
            .preference(key: CheinInnerNavigation.self, value: true)
            .animation(dragging ? nil : swipeMotion, value: drag)
            .cheinHaptic(.selection, trigger: snapTick)
            .background {
                GeometryReader { geo in
                    Color.clear
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, next in width = next }
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .local)
                    .onChanged { value in
                        guard value.startLocation.x < CheinSpace.side + CheinRadius.s else { return }
                        if tracking == false && abs(value.translation.width) < abs(value.translation.height) { return }
                        popTask?.cancel()
                        let limit = max(width, 1)
                        let inside = value.translation.width > limit * 0.5
                        if inside && !snapIn {
                            snapIn = true
                            snapTick += 1
                        } else if !inside {
                            snapIn = false
                        }
                        var tx = Transaction()
                        tx.disablesAnimations = true
                        withTransaction(tx) {
                            tracking = true
                            dragging = true
                            finishing = false
                            drag = L04Feel.resist(value.translation.width, range: 0...limit)
                        }
                    }
                    .onEnded { value in
                        guard tracking else { return }
                        let limit = max(width, 1)
                        dragging = false
                        tracking = false
                        snapIn = false
                        releaseV = value.velocity.width
                        let go = value.predictedEndTranslation.width > limit * 0.5
                        if go {
                            finishing = true
                            drag = limit
                            popTask = Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(360))
                                guard !Task.isCancelled else { return }
                                back()
                            }
                        } else {
                            finishing = false
                            drag = 0
                        }
                    }
            )
    }

    private var swipeMotion: Animation {
        if releaseV == 0 {
            return finishing ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel
        }
        return finishing
            ? L04Feel.spring(response: 0.32, dampingFraction: 1, velocity: releaseV)
            : L04Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: releaseV)
    }
}

/// `.§pill`: 32pt tall, 14pt in, 600 13px on 12% white — drawn inside a 44pt hit area.
fileprivate struct L04AnnPill: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
            .frame(minHeight: CheinSpace.sectionTop + CheinRadius.xs / 4)
            .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Capsule())
    }
}

import SwiftUI
import CheinDesign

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

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var kinds: [CheinCopy] { [L04Copy.routeKind, L04Copy.firstPlace, L04Copy.fortune] }
    private var counts: [Int] {
        if mode == "empty" || month <= 10 { return [0, 0, 0] }
        return month == 11 ? L04Data.countsNovember : L04Data.countsDecember
    }
    private var zero: Bool { mode == "empty" || counts.allSatisfy { $0 == 0 } }
    private var weeks: [Int] {
        let table = month == 11 ? L04Data.novemberWeeks : L04Data.decemberWeeks
        return table.map { $0[kind] }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.monthly)
                monthBar
                if mode == "error" {
                    L04Banner(text: L04Copy.readFailed, actionTitle: L04Copy.retry) { mode = "normal" }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginToUse, actionTitle: L04Copy.login) { session.open("login") }
                }
                if mode == "loading" {
                    Text(L04Copy.readingMonth.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                if zero == false && mode != "loading" && mode != "signed-out" { hero }
                chips
                if zero == false && mode == "normal" { chart }
                if mode == "normal" && zero == false { rows }
                if (mode == "normal" || mode == "empty") && (zero || items.isEmpty) {
                    Text(L04Copy.noneThisKind.text(lang))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinSpace.sectionTop)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
    }

    private var monthBar: some View {
        HStack {
            arrow("chevron.left", L04Copy.lastMonth, enabled: month > 10) { month = max(10, month - 1) }
            Text(L04Copy.monthTitle(month).text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
                .frame(maxWidth: .infinity)
            arrow("chevron.right", L04Copy.nextMonth, enabled: month < 12) { month = min(12, month + 1) }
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
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text("\(counts[0])")
                .font(L04Font(.largeTitle, weight: .heavy, italic: true))
                .foregroundStyle(CheinColor.textPrimary)
            Text(L04Copy.routesDone.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
            HStack(alignment: .top, spacing: CheinSpace.sectionTop) {
                sideStat(counts[1], L04Copy.firstPlace)
                sideStat(counts[2], L04Copy.fortune)
            }
        }
        .padding(.horizontal, CheinSpace.side)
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
            HStack(spacing: CheinSpace.side) {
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
            Text(L04Copy.weekly(kinds[kind], lang: lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            let peak = weeks.max() ?? 0
            HStack(alignment: .bottom, spacing: CheinSpace.side) {
                ForEach(weeks.indices, id: \.self) { index in
                    let count = weeks[index]
                    let on = selectedWeek == index || (selectedWeek == nil && count == peak && peak > 0 && index == weeks.firstIndex(of: peak))
                    L04Hit(haptic: .selection) {
                        selectedWeek = index
                        session.say(L04Copy.weekToast(index + 1, count))
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Text("\(count)")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                            CheinRadius.continuous(CheinRadius.xs)
                                .fill(on ? CheinColor.primaryFill : CheinColor.secondaryFill)
                                .frame(height: barHeight(count, peak: peak))
                            Text(L04Copy.weekLabel(index + 1).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .l04Wrap(.center)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .bottom)
                    }
                }
            }
            .frame(height: L04Metric.chart)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func barHeight(_ count: Int, peak: Int) -> CGFloat {
        let track = L04Metric.chart - CheinSpace.rowHeight
        guard peak > 0 else { return CheinRadius.xs }
        return max(CheinRadius.xs, track * CGFloat(count) / CGFloat(peak))
    }

    private var items: [(String, String)] {
        if zero { return [] }
        let day = month
        switch kind {
        case 1:
            return [(L04Copy.rockbund.text(lang), "2026-\(day)-10"), (L04Copy.oldGate.text(lang), "2026-\(day)-10")]
        case 2:
            return [(L04Copy.fucheng.text(lang), "2026-\(day)-10")]
        default:
            return [
                (L04Copy.miniLoop.text(lang), "2026-\(day)-10"),
                (L04Copy.filmPlan.text(lang), "2026-\(day)-06"),
                (L04Copy.oldTown.text(lang), "2026-\(day)-03")
            ]
        }
    }

    private var rows: some View {
        VStack(spacing: CheinSpace.side) {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                CheinRow(item.0, subtitle: "\(item.1) · \(kinds[kind].text(lang))") {
                    session.open("roam-record")
                }
            }
            if extra {
                CheinRow(L04Copy.wukang.text(lang), subtitle: "2026-\(month)-01 · \(kinds[kind].text(lang))") {
                    session.open("roam-record")
                }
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

    private func loadMore() {
        readingMore = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            extra = true
            readingMore = false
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
    @State private var endDate = "2026-12-31"
    @State private var pickingStart = false
    @State private var showEnd = false
    @State private var draft = Date()
    @State private var askCancel = false
    @State private var creating = false

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var listed: [L04Goal] {
        if mode == "empty" || mode == "loading" || mode == "signed-out" { return [] }
        return goals
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.goals)
                if mode == "error" {
                    L04Banner(text: L04Copy.goalUnread, actionTitle: L04Copy.retry) { mode = "normal" }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open("login") }
                }
                if mode == "pending" {
                    L04BusyButton(title: L04Copy.retryOriginal) {
                        mode = "normal"
                        session.say(L04Copy.retriedOriginal)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                if mode == "detail", let goal = goals.first { detail(goal) }
                if mode == "creating" { form }
                header
                if mode == "loading" {
                    Text(L04Copy.loading.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                ForEach(listed) { goal in
                    goalCard(goal)
                }
                if listed.isEmpty && mode != "loading" {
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
        .overlay { if askCancel { cancelDialog } }
        .sheet(isPresented: $pickingStart) { dateSheet }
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
            Text("\(goal.start) – \(goal.end)")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            HStack(spacing: CheinSpace.side) {
                L04Hit(haptic: .selection) { mode = "normal" } label: {
                    Text(L04Copy.collapse.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                L04Hit(haptic: .warning) { askCancel = true } label: {
                    Text(L04Copy.cancelGoal.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                L04Chip(title: L04Copy.distinctRoutes.text(lang), isOn: routesMetric) { routesMetric = true }
                L04Chip(title: L04Copy.daysExplored.text(lang), isOn: routesMetric == false) { routesMetric = false }
            }
            HStack(spacing: CheinSpace.sectionTop) {
                step(L04Copy.decrease, -1)
                Text("\(target)")
                    .font(L04Font(.largeTitle, weight: .heavy, italic: true))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinSpace.rowHeight)
                step(L04Copy.increase, 1)
            }
            .frame(maxWidth: .infinity)
            Text((routesMetric ? L04Copy.differentRoutes : L04Copy.exploreDays).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
            Text(L04Copy.timeRange.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            HStack(spacing: CheinSpace.side) {
                ForEach(L04Data.goalPeriods.indices, id: \.self) { index in
                    let item = L04Data.goalPeriods[index]
                    L04Chip(title: item.0.text(lang), isOn: period == index) {
                        period = index
                        startDate = item.1
                        endDate = item.2
                    }
                }
            }
            VStack(spacing: 0) {
                CheinRow(L04Copy.start.text(lang), value: startDate) {
                    draft = Self.parse(startDate)
                    pickingStart = true
                }
                CheinRow(L04Copy.endExclusive.text(lang), value: endDate) {
                    draft = Self.parse(endDate)
                    pickingStart = false
                    showEnd = true
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            createControl
            CheinButton(L04Copy.decideLater.text(lang), kind: .secondary) { mode = "normal" }
        }
        .padding(.horizontal, CheinSpace.side)
        .sheet(isPresented: $showEnd) { endSheet }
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
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.surface, in: Circle())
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
                Text(L04Copy.goalCount(listed.count).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func goalCard(_ goal: L04Goal) -> some View {
        L04Hit(haptic: .selection) { mode = "detail" } label: {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    Text(L04Copy.goalLine(goal.progress, goal.target, goal.unit, lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Spacer(minLength: CheinSpace.side)
                    Text(goal.status.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(goal.tone.color)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                L04Bar(fraction: CGFloat(goal.progress) / CGFloat(max(goal.target, 1)))
                Text("\(goal.start) – \(goal.end) · \(goal.metric.text(lang))")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var fab: some View {
        L04Hit(haptic: .light) { mode = "creating" } label: {
            Image(systemName: "plus")
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Circle())
        }
        .padding(CheinSpace.side)
        .accessibilityLabel(Text(L04Copy.newGoal.text(lang)))
    }

    private var cancelDialog: some View {
        L04Confirm(
            title: L04Copy.cancelGoalTitle,
            message: L04Copy.cancelGoalBody,
            confirm: L04Copy.cancelGoal,
            cancel: L04Copy.notNow,
            destructive: true,
            onConfirm: {
                askCancel = false
                mode = "normal"
            },
            onCancel: { askCancel = false }
        )
    }

    private var dateSheet: some View {
        datePicker(L04Copy.start, date: startDate) { startDate = $0 }
    }

    private var endSheet: some View {
        datePicker(L04Copy.endExclusive, date: endDate) { endDate = $0 }
    }

    private func datePicker(_ title: CheinCopy, date: String, save: @escaping (String) -> Void) -> some View {
        VStack(spacing: CheinSpace.side) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            DatePicker("", selection: $draft, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(CheinColor.textPrimary)
            CheinFormConfirm(isComplete: true, missing: "") {
                save(Self.format(draft))
                pickingStart = false
                showEnd = false
            }
        }
        .padding(CheinSpace.side)
        .l04Fill(CheinColor.ground)
        .onAppear { draft = Self.parse(date) }
    }

    private func beginCreate() {
        if endDate <= startDate {
            session.warn()
            session.say(L04Copy.endAfterStart)
            return
        }
        creating = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            session.succeed()
            let unit = routesMetric ? L04Copy.routeUnit : L04Copy.exploreDays
            let metric = routesMetric ? L04Copy.distinctRoutes : L04Copy.daysExplored
            goals.insert(L04Goal(id: "new-\(goals.count)", progress: 0, target: target, unit: unit, metric: metric, status: L04Copy.notStarted, tone: .off, start: startDate, end: endDate), at: 0)
            creating = false
            mode = "normal"
            session.say(L04Copy.goalCreated)
        }
    }

    private static func parse(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: text) ?? Date()
    }

    private static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

struct AnniversaryPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var day = "2026-12-11"
    @State private var picking = false
    @State private var draft = Date()

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var monthDay: (Int, Int) {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        let month = parts.count > 1 ? parts[1] : 12
        let date = parts.count > 2 ? parts[2] : 11
        return (month, date)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.anniversary)
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Text(heading)
                        .font(L04Font(.largeTitle, weight: .heavy, italic: true))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Spacer(minLength: CheinSpace.side)
                    L04Hit(haptic: .selection) { picking = true } label: {
                        Text(L04Copy.pickDay.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if mode == "error" {
                    L04Banner(text: L04Copy.memoryUnread, actionTitle: L04Copy.retry) { mode = "normal" }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open("login") }
                }
                if mode == "loading" {
                    CheinRadius.continuous(CheinRadius.card)
                        .fill(CheinColor.surface)
                        .frame(height: L04Metric.cardMap)
                        .padding(.horizontal, CheinSpace.side)
                }
                if mode == "normal" {
                    memory(1, L04Copy.bundNight, "14:00")
                    memory(2, L04Copy.filmPlan, "10:20")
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
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinSpace.sectionTop)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .sheet(isPresented: $picking) { picker }
    }

    private var heading: String {
        let pair = monthDay
        return "\(pair.0).\(pair.1 < 10 ? "0\(pair.1)" : "\(pair.1)")"
    }

    private func memory(_ years: Int, _ title: CheinCopy, _ time: String) -> some View {
        let pair = monthDay
        let stamp = "\(2026 - years)-\(pair.0)-\(pair.1) \(time)"
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            ZStack(alignment: .bottomLeading) {
                CheinColor.surface
                Text(L04Copy.yearsAgo(years).text(lang))
                    .font(L04Font(.title2, weight: .heavy, italic: true))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(CheinSpace.side)
            }
            .frame(height: L04Metric.cardMap)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
                .padding(.horizontal, CheinSpace.side)
            Text("\(stamp) \(L04Copy.completedWord.text(lang))")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .padding(.horizontal, CheinSpace.side)
            L04Hit(haptic: .selection) { session.open("official-route") } label: {
                Text(L04Copy.viewRoute.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var picker: some View {
        VStack(spacing: CheinSpace.side) {
            Text(L04Copy.pickDay.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            DatePicker("", selection: $draft, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(CheinColor.textPrimary)
            CheinFormConfirm(isComplete: true, missing: "") {
                let formatter = DateFormatter()
                formatter.calendar = Calendar(identifier: .gregorian)
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyy-MM-dd"
                let next = formatter.string(from: draft)
                day = next
                let christmas = next.hasSuffix("12-25")
                if christmas {
                    mode = "empty"
                } else if mode == "empty" {
                    mode = "normal"
                }
                session.say(L04Copy.switched(next))
                picking = false
            }
        }
        .padding(CheinSpace.side)
        .l04Fill(CheinColor.ground)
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
    @State private var pickingStart = false
    @State private var showEnd = false
    @State private var draft = Date()

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
        if state == "reading" { _read = State(initialValue: 64) }
        if state == "ready" { _read = State(initialValue: 128) }
        if state == "no-records" { _read = State(initialValue: 0) }
    }

    private var total: Int { mode == "no-records" ? 0 : 128 }
    private var percent: Int {
        if total == 0 { return 100 }
        return Int((Double(read) / Double(total) * 100).rounded())
    }
    private var choosing: Bool { mode == "normal" || mode == "error" || mode == "signed-out" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.exportTitle)
                if mode == "error" {
                    L04Banner(text: L04Copy.exportNotReady, actionTitle: L04Copy.retry) { mode = "normal" }
                }
                if mode == "signed-out" {
                    L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open("login") }
                }
                if choosing {
                    chips
                    VStack(spacing: 0) {
                        CheinRow(L04Copy.start.text(lang), value: startDate) {
                            draft = GoalsPage.parseDate(startDate)
                            pickingStart = true
                        }
                        CheinRow(L04Copy.endExclusive.text(lang), value: endDate) {
                            draft = GoalsPage.parseDate(endDate)
                            showEnd = true
                        }
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    L04BusyButton(title: L04Copy.prepareExport, enabled: mode != "signed-out", disabledReason: L04Copy.loginFirst) {
                        read = 0
                        mode = "prepared"
                    }
                    .padding(.horizontal, CheinSpace.side)
                } else {
                    progressCard
                    if mode == "no-records" {
                        Text(L04Copy.noRecordsRange.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l04Wrap(.center)
                            .frame(maxWidth: .infinity)
                    }
                    if mode == "ready" { fileCard }
                    actions
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .sheet(isPresented: $pickingStart) { dateSheet(L04Copy.start) { startDate = $0 } }
        .sheet(isPresented: $showEnd) { dateSheet(L04Copy.endExclusive) { endDate = $0 } }
        .task(id: mode) { await readForward() }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.side) {
                ForEach(L04Data.exportRanges.indices, id: \.self) { index in
                    L04Chip(title: L04Data.exportRanges[index].0.text(lang), isOn: range == index) {
                        range = index
                        startDate = L04Data.exportRanges[index].1
                        endDate = L04Data.exportRanges[index].2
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
                    .font(L04Font(.largeTitle, weight: .heavy, italic: true))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(L04Copy.readCount(read, total).text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.trailing)
            }
            L04Bar(fraction: CGFloat(percent) / 100)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var fileCard: some View {
        HStack(spacing: CheinSpace.side) {
            Text(L04Copy.explorationLog.text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .l04Wrap(.center)
                .frame(width: CheinSpace.cta, height: CheinSpace.rowHeight)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(L04Copy.logFile(L04Data.exportRanges[range].0, lang: lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(L04Copy.jsonlCount(total).text(lang))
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
            if mode == "ready" {
                CheinButton(L04Copy.share.text(lang)) { session.presentShare() }
                L04BusyButton(title: L04Copy.savePhone, kind: .secondary, busyTitle: L04Copy.fileShared) {
                    session.say(L04Copy.fileShared)
                }
            } else if mode == "reading" {
                Text(L04Copy.nextChunk.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
            } else if mode == "prepared" {
                CheinButton(L04Copy.startReading.text(lang)) {
                    read = 64
                    mode = "reading"
                }
            }
            CheinButton(L04Copy.chooseRange.text(lang), kind: .secondary) { mode = "normal" }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func dateSheet(_ title: CheinCopy, save: @escaping (String) -> Void) -> some View {
        VStack(spacing: CheinSpace.side) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            DatePicker("", selection: $draft, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(CheinColor.textPrimary)
            CheinFormConfirm(isComplete: true, missing: "") {
                save(GoalsPage.formatDate(draft))
                pickingStart = false
                showEnd = false
            }
        }
        .padding(CheinSpace.side)
        .l04Fill(CheinColor.ground)
    }

    private func readForward() async {
        guard mode == "reading" else { return }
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
}

extension GoalsPage {
    static func parseDate(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: text) ?? Date()
    }

    static func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

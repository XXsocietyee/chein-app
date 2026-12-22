import CheinDesign
import CheinRoute
import Charts
import SwiftUI

/// studio2-site · 几点到才开门 (spec §st phone S2). Seven bars, one per weekday; the line is when the player arrives.
/// Dragging it (or the stepper beside it, or VoiceOver's adjust) turns the days that are closed then grey, and the
/// title names them. Below: 非营业时间到访 (optional), 等候位置, 轮椅通行. 保存 keeps it; going back keeps it too.
struct Studio2SiteHoursPage: View {
    @ObservedObject var model: Studio2SiteModel
    let chapterID: String

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @State private var hours: Studio2SiteHours
    @State private var kept: Studio2SiteHours
    @State private var dragFrom: Int?
    @State private var editing: Studio2SiteDayEdit?
    @State private var saving = false
    @State private var failed = false
    @ScaledMetric(relativeTo: .body) private var plotHeight: CGFloat = 188

    init(model: Studio2SiteModel, chapterID: String) {
        _model = ObservedObject(wrappedValue: model)
        self.chapterID = chapterID
        let start = model.hours(chapterID)
        _hours = State(initialValue: start)
        _kept = State(initialValue: start)
    }

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }
    private var week: [Studio2SiteDay?] { hours.week }
    private var axis: ClosedRange<Int> { Studio2SiteLogic.axis(week) }
    private var closed: [Int] { hours.closedDays }
    private var title: String { hours.title(english: en) }
    private func isFilled(_ index: Int) -> Bool { hours.filled.contains(index) }
    private var names: [String] { en ? Studio2SiteLogic.weekdayEN : Studio2SiteLogic.weekdayZH }
    private var arriveText: String { Studio2SiteLogic.clock(hours.arrive, english: en) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if let door = model.chapter(chapterID) {
                    // Proto `.S`: the chapter under the title, 13.5 px grey.
                    Text(t("第 \(door.number) 章 · \(door.chapter.title)", "Chapter \(door.number) · \(door.chapter.title)"))
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                }
                // Proto `.hrs`: the week plot, the weekday names and the arrival in one white card.
                Studio2Card(padded: true) {
                    plot
                    weekdayRow
                    Studio2Hairline(inset: 0)
                        .padding(.top, CheinRadius.xs)
                    Stepper(value: arrival, in: axis.lowerBound + 20...axis.upperBound - 20, step: 10) {
                        HStack(spacing: CheinRadius.s) {
                            Text(t("到达", "Arrival"))
                                .foregroundStyle(palette.textPrimary)
                            Spacer(minLength: 0)
                            Text(arriveText)
                                .monospacedDigit()
                                .foregroundStyle(palette.textSecondary)
                        }
                        .font(.chein(.body))
                    }
                    .frame(minHeight: CheinFormMetrics.rowHeight)
                }
                // Proto `.lst`: icon, label, value on the right; 54 pt rows with hairlines.
                Studio2Card {
                    Studio2SiteInfoRow(title: t("非营业时间到访", "Outside opening hours"), symbol: "umbrella") {
                        TextField(t("非营业时间到访", "Outside opening hours"), text: $hours.rainPlace, prompt: Text(t("选填", "Optional")))
                            .multilineTextAlignment(.trailing)
                    }
                    Studio2SiteInfoRow(title: t("等候位置", "Waiting spot"), symbol: "figure.stand", separator: true) {
                        TextField(t("等候位置", "Waiting spot"), text: $hours.standAt, prompt: Text(t("未填写", "Not set")))
                            .multilineTextAlignment(.trailing)
                    }
                    Studio2SiteInfoRow(title: t("轮椅通行", "Wheelchair access"), symbol: "figure.roll", separator: true) {
                        Picker(selection: $hours.wheelchair) {
                            Text(t("未填写", "Not set")).tag(Studio2SiteWheelchair?.none)
                            ForEach(Studio2SiteWheelchair.allCases, id: \.self) { option in
                                Text(option.label(english: en)).tag(Optional(option))
                            }
                        } label: {
                            Text(t("轮椅通行", "Wheelchair access"))
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                    }
                }
                if failed {
                    Text(t("保存失败，请重试", "Couldn't save. Try again"))
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.destructive)
                        .padding(.horizontal, CheinSpace.side)
                }
                CheinFormDockSlot()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .cheinFormDock {
            Button {
                Task { await keep(thenLeave: true) }
            } label: {
                Text(t("保存", "Save"))
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(saving)
        }
        .sheet(item: $editing) { edit in
            Studio2SiteDaySheet(weekday: edit.weekday, start: week[edit.weekday], filled: isFilled(edit.weekday),
                                offerSame: hours.filled.isEmpty) { day, sameEveryDay in
                hours.days = week
                if sameEveryDay {
                    hours.days = Array(repeating: day, count: 7)
                    hours.filled = Studio2SiteLogic.everyDay
                } else {
                    hours.days[edit.weekday] = day
                    hours.filled.insert(edit.weekday)
                }
                hours.arrive = Studio2SiteLogic.snappedArrival(hours.arrive, axis: Studio2SiteLogic.axis(hours.week))
            }
        }
        .sensoryFeedback(.selection, trigger: closed)
        .onChange(of: hours.rainPlace) { hours.rainPlace = String(hours.rainPlace.prefix(30)) }
        .onChange(of: hours.standAt) { hours.standAt = String(hours.standAt.prefix(30)) }
        .onDisappear {
            // Going back keeps what was changed, like 保存.
            if hours != kept { Task { await keep(thenLeave: false) } }
        }
        .studio2AuthorSide()
    }

    private var arrival: Binding<Int> {
        Binding(get: { hours.arrive }, set: { hours.arrive = Studio2SiteLogic.snappedArrival($0, axis: axis) })
    }

    /// The bars and the line, drawn with Swift Charts (time runs down, like the HTML).
    private var plot: some View {
        Chart {
            ForEach(0..<7, id: \.self) { index in
                let stretches = bars(index)
                if !isFilled(index) {
                    // Not filled in: a light, empty bar. Never drawn as open or closed.
                    BarMark(x: .value("day", names[index]), yStart: .value("time", -axis.upperBound), yEnd: .value("time", -axis.lowerBound), width: .fixed(20))
                        .foregroundStyle(palette.systemFill.opacity(0.5))
                        .cornerRadius(10)
                } else if stretches.isEmpty {
                    BarMark(x: .value("day", names[index]), yStart: .value("time", -axis.upperBound), yEnd: .value("time", -axis.lowerBound), width: .fixed(20))
                        .foregroundStyle(palette.systemFill)
                        .cornerRadius(10)
                } else {
                    ForEach(stretches.indices, id: \.self) { k in
                        BarMark(x: .value("day", names[index]), yStart: .value("time", -stretches[k].upperBound), yEnd: .value("time", -stretches[k].lowerBound), width: .fixed(20))
                            .foregroundStyle(closed.contains(index) ? palette.strong : palette.primaryFill)
                            .cornerRadius(10)
                    }
                }
            }
            RuleMark(y: .value("arrive", -hours.arrive))
                .foregroundStyle(palette.primaryFill)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .annotation(position: .overlay, alignment: .center) {
                    Text(t("\(arriveText) 到达", "Arrive \(arriveText)"))
                        .font(.chein(.subhead, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryText)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, 4)
                        .background(palette.primaryFill, in: Capsule())
                }
        }
        .chartXScale(domain: names)
        .chartYScale(domain: (-axis.upperBound)...(-axis.lowerBound))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .frame(height: plotHeight)
        .contentShape(Rectangle())
        .highPriorityGesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    let from = dragFrom ?? hours.arrive
                    if dragFrom == nil { dragFrom = from }
                    let span = Double(axis.upperBound - axis.lowerBound)
                    let moved = Int((Double(value.translation.height) / Double(plotHeight) * span).rounded())
                    hours.arrive = Studio2SiteLogic.snappedArrival(from + moved, axis: axis)
                }
                .onEnded { _ in
                    dragFrom = nil
                    AccessibilityNotification.Announcement(title).post()
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t("到达时间", "Arrival time"))
        .accessibilityValue("\(arriveText)，\(title)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: hours.arrive = Studio2SiteLogic.snappedArrival(hours.arrive + 10, axis: axis)
            case .decrement: hours.arrive = Studio2SiteLogic.snappedArrival(hours.arrive - 10, axis: axis)
            @unknown default: break
            }
        }
    }

    /// One button per weekday: bold when open at the arrival time; it opens that day's hours.
    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { index in
                Button {
                    editing = Studio2SiteDayEdit(weekday: index)
                } label: {
                    Text(names[index])
                        .font(.chein(.footnote, weight: closed.contains(index) || !isFilled(index) ? .regular : .semibold))
                        .foregroundStyle(closed.contains(index) || !isFilled(index) ? palette.textTertiary : palette.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFilled(index)
                    ? t("周\(Studio2SiteLogic.weekdayZH[index])，\(Studio2SiteLogic.dayText(week[index]))", "\(Studio2SiteLogic.weekdayEN[index]), \(Studio2SiteLogic.dayText(week[index], english: true))")
                    : t("周\(Studio2SiteLogic.weekdayZH[index])，未填写", "\(Studio2SiteLogic.weekdayEN[index]), not set"))
                .accessibilityValue(!isFilled(index) ? "" : closed.contains(index) ? t("未营业", "Closed") : t("营业中", "Open"))
                .accessibilityHint(t("编辑营业时间", "Edit hours"))
            }
        }
    }

    /// The open stretches drawn for a weekday, clipped to the axis; the night before shows when it ran past midnight.
    private func bars(_ index: Int) -> [ClosedRange<Int>] {
        let own = week[index]?.segments ?? []
        let night = (week[(index + 6) % 7]?.segments ?? []).map { ($0.lowerBound - 1440)...($0.upperBound - 1440) }
        return (own + night).compactMap { stretch in
            let low = max(stretch.lowerBound, axis.lowerBound), high = min(stretch.upperBound + 1, axis.upperBound)
            return low < high ? low...high : nil
        }
    }

    private func keep(thenLeave: Bool) async {
        saving = true
        let ok = await model.keepHours(hours, chapterID: chapterID)
        saving = false
        failed = !ok
        if ok {
            kept = hours
            if thenLeave { dismiss() }
        }
    }
}

struct Studio2SiteDayEdit: Identifiable {
    let weekday: Int
    var id: Int { weekday }
}

/// One weekday's hours: open or closed, from and to (to may be next day), and an optional break.
struct Studio2SiteDaySheet: View {
    let weekday: Int
    /// The first day set on this page: offer 每天都一样 for the other six.
    let offerSame: Bool
    let done: (Studio2SiteDay?, Bool) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var isOpen: Bool
    @State private var day: Studio2SiteDay
    @State private var sameEveryDay = false

    init(weekday: Int, start: Studio2SiteDay?, filled: Bool, offerSame: Bool, done: @escaping (Studio2SiteDay?, Bool) -> Void) {
        self.weekday = weekday
        self.offerSame = offerSame
        self.done = done
        // A day not filled in yet starts as open 10:00–22:00 for the author to adjust; it counts only after 好.
        _isOpen = State(initialValue: !filled || start != nil)
        _day = State(initialValue: start ?? Studio2SiteDay(open: 10 * 60, close: 22 * 60))
    }

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }
    private func times(_ from: Int, _ to: Int) -> [Int] { from <= to ? Array(stride(from: from, through: to, by: 30)) : [] }
    private func clock(_ minute: Int) -> String { Studio2SiteLogic.clock(minute, english: en) }

    private var hasBreak: Binding<Bool> {
        Binding(get: { day.hasBreak }, set: { on in
            if on, day.close - day.open >= 180 {
                day.breakStart = day.open + 120
                day.breakEnd = min(day.close - 30, day.open + 180)
            } else {
                day.breakStart = nil
                day.breakEnd = nil
            }
        })
    }

    var body: some View {
        NavigationStack {
            // Proto `.shx`: bold weekday header, then the switches and the time choices, 12 pt apart.
            ScrollView {
                VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                    Studio2SheetHeader(t("周\(Studio2SiteLogic.weekdayZH[weekday])", Studio2SiteLogic.weekdayEN[weekday]))
                        .padding(.bottom, CheinRadius.xs)
                    CheinToggleField(t("营业", "Open"), isOn: $isOpen)
                    if isOpen {
                        Studio2SiteTimeField(title: t("开门时间", "Opens"), selection: $day.open,
                                             options: times(0, 23 * 60 + 30), clock: clock)
                        Studio2SiteTimeField(title: t("关门时间", "Closes"), selection: $day.close,
                                             options: times(day.open + 30, Studio2SiteDay.latestClose), clock: clock)
                    }
                    if offerSame {
                        CheinToggleField(t("应用到每天", "Apply to every day"), isOn: $sameEveryDay)
                    }
                    if isOpen {
                        CheinToggleField(t("休息时段", "Break"), isOn: hasBreak)
                            .disabled(day.close - day.open < 180 && !day.hasBreak)
                        if day.hasBreak, let start = day.breakStart, let end = day.breakEnd {
                            Studio2SiteTimeField(title: t("休息开始", "Break starts"),
                                                 selection: Binding(get: { start }, set: { day.breakStart = $0; if (day.breakEnd ?? 0) <= $0 { day.breakEnd = $0 + 30 } }),
                                                 options: times(day.open + 30, day.close - 60), clock: clock)
                            Studio2SiteTimeField(title: t("休息结束", "Break ends"),
                                                 selection: Binding(get: { end }, set: { day.breakEnd = $0 }),
                                                 options: times(start + 30, day.close - 30), clock: clock)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinSpace.titleToContent)
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(t("取消", "Cancel"), role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(t("完成", "Done")) {
                        done(isOpen ? day : nil, offerSame && sameEveryDay)
                        dismiss()
                    }
                }
            }
            .onChange(of: day.open) { normalise() }
            .onChange(of: day.close) { normalise() }
        }
        .presentationDetents([.medium, .large])
        .studio2Sheet()
        // The light author side, as before (a plain sheet: no role boundary of its own).
        .environment(\.cheinPalette, .merchant)
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.light)
    }

    /// Keeps close after open and the break inside the day.
    private func normalise() {
        if day.close <= day.open { day.close = min(day.open + 30, Studio2SiteDay.latestClose) }
        if let start = day.breakStart, let end = day.breakEnd, start <= day.open || end >= day.close || start >= end {
            day.breakStart = nil
            day.breakEnd = nil
        }
    }
}

/// One time choice in the day sheet: the kit field capsule (as `CheinToggleField`) with the label leading and a menu
/// of half-hour times trailing (proto `.shx .tr` + `select`).
private struct Studio2SiteTimeField: View {
    let title: String
    @Binding var selection: Int
    let options: [Int]
    let clock: (Int) -> String

    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinSheetDepth) private var depth

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(palette.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            Picker(title, selection: $selection) {
                ForEach(options, id: \.self) { Text(clock($0)).tag($0) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .font(.chein(.body))
            .monospacedDigit()
            .tint(palette.textSecondary)
        }
        .padding(.leading, CheinFormMetrics.fieldInset)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: CheinFormMetrics.fieldHeight)
        .background(palette.fieldRest(inSheet: depth > 0), in: Capsule(style: .continuous))
    }
}

/// One `.lst` row on the hours page: symbol and label leading (hidden from VoiceOver, the control carries the same
/// label), the control trailing; 56 pt minimum, hairline above when `separator`.
private struct Studio2SiteInfoRow<Control: View>: View {
    let title: String
    let symbol: String
    var separator = false
    @ViewBuilder var control: Control

    @Environment(\.cheinPalette) private var palette

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Label {
                Text(title)
                    .foregroundStyle(palette.textPrimary)
            } icon: {
                Image(systemName: symbol)
                    .foregroundStyle(palette.textPrimary)
            }
            .layoutPriority(1)
            .accessibilityHidden(true)
            control
                .foregroundStyle(palette.textSecondary)
                .tint(palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.chein(.subhead))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.rowHeight, alignment: .leading)
        .overlay(alignment: .top) {
            if separator { Studio2Hairline() }
        }
    }
}

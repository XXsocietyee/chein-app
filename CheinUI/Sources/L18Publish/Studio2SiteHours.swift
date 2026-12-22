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
        Form {
            Section {
                plot
                weekdayRow
                Stepper(value: arrival, in: axis.lowerBound + 20...axis.upperBound - 20, step: 10) {
                    LabeledContent(t("到达", "Arrival"), value: arriveText)
                        .monospacedDigit()
                }
            } header: {
                if let door = model.chapter(chapterID) {
                    Text(t("第 \(door.number) 章 · \(door.chapter.title)", "Chapter \(door.number) · \(door.chapter.title)"))
                        .textCase(nil)
                }
            }
            Section {
                LabeledContent {
                    TextField(t("非营业时间到访", "Outside opening hours"), text: $hours.rainPlace, prompt: Text(t("选填", "Optional")))
                        .multilineTextAlignment(.trailing)
                } label: {
                    Label(t("非营业时间到访", "Outside opening hours"), systemImage: "umbrella")
                }
                LabeledContent {
                    TextField(t("等候位置", "Waiting spot"), text: $hours.standAt, prompt: Text(t("未填写", "Not set")))
                        .multilineTextAlignment(.trailing)
                } label: {
                    Label(t("等候位置", "Waiting spot"), systemImage: "figure.stand")
                }
                Picker(selection: $hours.wheelchair) {
                    Text(t("未填写", "Not set")).tag(Studio2SiteWheelchair?.none)
                    ForEach(Studio2SiteWheelchair.allCases, id: \.self) { option in
                        Text(option.label(english: en)).tag(Optional(option))
                    }
                } label: {
                    Label(t("轮椅通行", "Wheelchair access"), systemImage: "figure.roll")
                }
            } footer: {
                if failed {
                    Text(t("保存失败，请重试", "Couldn't save. Try again"))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(.background.secondary)
        .tint(.primary)
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .safeAreaInset(edge: .bottom) {
            Button {
                Task { await keep(thenLeave: true) }
            } label: {
                Text(t("保存", "Save"))
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(saving)
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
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
                        .foregroundStyle(Color.secondary.opacity(0.06))
                        .cornerRadius(10)
                } else if stretches.isEmpty {
                    BarMark(x: .value("day", names[index]), yStart: .value("time", -axis.upperBound), yEnd: .value("time", -axis.lowerBound), width: .fixed(20))
                        .foregroundStyle(Color.secondary.opacity(0.12))
                        .cornerRadius(10)
                } else {
                    ForEach(stretches.indices, id: \.self) { k in
                        BarMark(x: .value("day", names[index]), yStart: .value("time", -stretches[k].upperBound), yEnd: .value("time", -stretches[k].lowerBound), width: .fixed(20))
                            .foregroundStyle(closed.contains(index) ? Color.secondary.opacity(0.35) : Color.primary)
                            .cornerRadius(10)
                    }
                }
            }
            RuleMark(y: .value("arrive", -hours.arrive))
                .foregroundStyle(Color.primary)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .annotation(position: .overlay, alignment: .center) {
                    Text(t("\(arriveText) 到达", "Arrive \(arriveText)"))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.background)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Color.primary, in: Capsule())
                }
        }
        .chartXScale(domain: names)
        .chartYScale(domain: (-axis.upperBound)...(-axis.lowerBound))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .frame(height: plotHeight)
        .padding(.vertical, 6)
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
                        .font(.subheadline.weight(closed.contains(index) || !isFilled(index) ? .regular : .semibold))
                        .foregroundStyle(closed.contains(index) || !isFilled(index) ? Color.secondary : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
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
            Form {
                Section {
                    Toggle(t("营业", "Open"), isOn: $isOpen)
                        .toggleStyle(.chein)
                    if isOpen {
                        Picker(t("开门时间", "Opens"), selection: $day.open) {
                            ForEach(times(0, 23 * 60 + 30), id: \.self) { Text(clock($0)).tag($0) }
                        }
                        Picker(t("关门时间", "Closes"), selection: $day.close) {
                            ForEach(times(day.open + 30, Studio2SiteDay.latestClose), id: \.self) { Text(clock($0)).tag($0) }
                        }
                    }
                }
                if offerSame {
                    Section {
                        Toggle(t("应用到每天", "Apply to every day"), isOn: $sameEveryDay)
                            .toggleStyle(.chein)
                    }
                }
                if isOpen {
                    Section {
                        Toggle(t("休息时段", "Break"), isOn: hasBreak)
                            .toggleStyle(.chein)
                            .disabled(day.close - day.open < 180 && !day.hasBreak)
                        if day.hasBreak, let start = day.breakStart, let end = day.breakEnd {
                            Picker(t("休息开始", "Break starts"), selection: Binding(get: { start }, set: { day.breakStart = $0; if (day.breakEnd ?? 0) <= $0 { day.breakEnd = $0 + 30 } })) {
                                ForEach(times(day.open + 30, day.close - 60), id: \.self) { Text(clock($0)).tag($0) }
                            }
                            Picker(t("休息结束", "Break ends"), selection: Binding(get: { end }, set: { day.breakEnd = $0 })) {
                                ForEach(times(start + 30, day.close - 30), id: \.self) { Text(clock($0)).tag($0) }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(.background.secondary)
            .tint(.primary)
            .navigationTitle(t("周\(Studio2SiteLogic.weekdayZH[weekday])", Studio2SiteLogic.weekdayEN[weekday]))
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
        .presentationDragIndicator(.visible)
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

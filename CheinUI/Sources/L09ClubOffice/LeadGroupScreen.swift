import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - lead-group (带队) — the page for the person who leads a group through the evening
//
// HTML: proto/pages/zz-bets-clubs/zz-lead-group.js (PR #734), spec handoff/ui2-1222/r3-phones.html #rn.
// The HTML decides what is shown and in what order: the evening (the next thing and the minutes left, then the
// whole evening; 暂停行进 and 点名), the roll call (one huge number, the missing names in one line, the faces, one
// button that turns white only when everybody is there) and stop first (hold the circle, then 继续前进; the phone
// numbers are always there). The platform decides the components: system navigation and back, the roll call as a
// push, ⋯ as a toolbar Menu with a confirmation dialog, the segmented control, stop first as a full-screen cover with
// Close at the cancellation position. Dark player page. The screen stays awake on this page only.

struct LeadGroupScreen: View {
    static let states = [
        "normal", "all-here", "last-count", "plan", "plan-done", "before-start", "stop", "holding", "stopped",
        "stop-failed", "no-duty-phone", "offline", "no-permission", "signed-out", "loading", "error", "not-open",
    ]
    static let rollStates: Set<String> = ["normal", "all-here", "last-count", "offline"]
    static let stopStates: Set<String> = ["stop", "holding", "stopped", "stop-failed", "no-duty-phone"]

    let state: String
    @StateObject private var store: LeadGroupStore
    @State private var rolling = false
    @State private var stopping = false
    @State private var didPreset = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.cheinPushedPage) private var pushed

    init(state: String, eventID: Int?) {
        self.state = state
        _store = StateObject(wrappedValue: LeadGroupStore(state: state, eventID: eventID))
    }

    var body: some View {
        content
            .background(CheinColor.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "带队", en: "Lead the group").text(lang))
            .officeTitleMode(large: false)
            .toolbar {
                if !pushed {
                    ToolbarItem(placement: .officeLead) {
                        CheinBackButton { office.back() }
                    }
                }
            }
            .navigationDestination(isPresented: $rolling) {
                LeadGroupRollView(store: store, onDone: { rolling = false })
            }
            .leadGroupCover(isPresented: $stopping) {
                LeadGroupStopView(store: store, holding: state == "holding")
            }
            .task {
                await store.load()
                presetOnce()
            }
            .leadGroupKeepsAwake()
            .environment(\.colorScheme, .dark)
            .cheinPageColorScheme(.dark)
            .cheinRoleBoundary(fixed: .dark)
            .preferredColorScheme(.dark)
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .loading:
            LeadGroupSkeleton()
        case .ready:
            LeadGroupEveningView(store: store, onRoll: {
                store.count = store.nextCount()
                rolling = true
            }, onStop: {
                store.clearFailedStop()
                stopping = true
            })
        case .failed:
            ContentUnavailableView {
                Label(CheinCopy(zh: "加载失败", en: "Couldn't load").text(lang), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(CheinCopy(zh: "重试", en: "Try again").text(lang)) { Task { await store.reload() } }
                    .buttonStyle(.cheinPrimary)
            }
        case .noPermission:
            ContentUnavailableView {
                Label(CheinCopy(zh: "仅限领队", en: "Group leaders only").text(lang), systemImage: "lock")
            } actions: {
                Button(CheinCopy(zh: "返回", en: "Back").text(lang)) { office.back() }
                    .buttonStyle(.cheinPrimary)
            }
        case .signedOut:
            ContentUnavailableView {
                Label(CheinCopy(zh: "请先登录", en: "Sign in first").text(lang), systemImage: "person.crop.circle")
            } actions: {
                Button(CheinCopy(zh: "登录", en: "Sign in").text(lang)) { office.open("login") }
                    .buttonStyle(.cheinPrimary)
            }
        case .missingEvent:
            ContentUnavailableView {
                Label(CheinCopy(zh: "活动不存在", en: "Event not found").text(lang), systemImage: "calendar")
            } actions: {
                Button(CheinCopy(zh: "返回", en: "Back").text(lang)) { office.back() }
                    .buttonStyle(.cheinPrimary)
            }
        case .notOpen:
            ScrollView {
                CheinUnavailable(actionTitle: CheinCopy(zh: "返回", en: "Back")) { office.back() }
            }
        }
    }

    /// Sample states open on the screen the drawing shows.
    private func presetOnce() {
        guard !didPreset, store.phase == .ready, store.isSample else { return }
        didPreset = true
        #if DEBUG
        store.preset(state: state)
        #endif
        if Self.rollStates.contains(state) { rolling = true }
        if Self.stopStates.contains(state) { stopping = true }
    }
}

/// How many of the page's screens (the evening, the roll call, the stop screen) are showing. Pushing the roll call
/// or covering with the stop screen makes the evening disappear, so one on/off flag would let the phone sleep there.
struct LeadGroupAwakeCount: Equatable {
    private(set) var holders = 0
    var isOn: Bool { holders > 0 }
    mutating func hold() { holders += 1 }
    mutating func release() { holders = max(0, holders - 1) }
}

/// Keeps the screen on while any screen of this page is shown, and only then.
enum LeadGroupAwake {
    @MainActor private static var count = LeadGroupAwakeCount()

    @MainActor static func hold() { count.hold(); apply() }
    @MainActor static func release() { count.release(); apply() }

    @MainActor private static func apply() {
        #if canImport(UIKit) && os(iOS)
        if UIApplication.shared.isIdleTimerDisabled != count.isOn {
            UIApplication.shared.isIdleTimerDisabled = count.isOn
        }
        #endif
    }
}

extension View {
    /// The screen stays on while this view is shown (counted with the page's other screens).
    func leadGroupKeepsAwake() -> some View {
        onAppear { LeadGroupAwake.hold() }
            .onDisappear { LeadGroupAwake.release() }
    }
}

private extension View {
    @ViewBuilder
    func leadGroupCover<Cover: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Cover) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}

// MARK: - The evening

struct LeadGroupEveningView: View {
    @ObservedObject var store: LeadGroupStore
    let onRoll: () -> Void
    let onStop: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 60

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                LeadGroupOfflineLine(store: store)
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    next(now: store.fixedNow ?? LeadGroupClock.minutes(of: context.date))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                rail
                    .padding(.top, 20)
                    .padding(.horizontal, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { dock }
    }

    @ViewBuilder private func next(now: Int) -> some View {
        let steps = store.evening?.steps ?? []
        VStack(alignment: .leading, spacing: 4) {
            if store.done >= steps.count {
                Text(CheinCopy(zh: "已结束", en: "Ended").text(lang))
                    .font(.cheinDisplay(62, relativeTo: .largeTitle))
            } else {
                let left = store.minutesLeft(now: now) ?? 0
                Group {
                    if left > 0 {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text("\(left)")
                                .font(.cheinDisplay(62, relativeTo: .largeTitle))
                                .monospacedDigit()
                            Text(CheinCopy(zh: "分钟后", en: "min").text(lang))
                                .font(.chein(.title2, weight: .bold))
                        }
                    } else {
                        Text(CheinCopy(zh: "现在", en: "Now").text(lang))
                            .font(.cheinDisplay(62, relativeTo: .largeTitle))
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                Text(steps[store.done].title)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var rail: some View {
        let steps = store.evening?.steps ?? []
        return VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                LeadGroupStepRow(step: step, index: index, count: steps.count, done: store.done, minHeight: rowHeight) {
                    store.tap(step: index)
                }
            }
        }
        .cheinHaptic(.selection, trigger: store.done)
    }

    private var dock: some View {
        // While 原地等我 is on, the left button says so and opens the stopped screen with 继续前进.
        let stop = Button(action: onStop) {
            Text(store.isStopped
                 ? CheinCopy(zh: "队员等待中", en: "Group waiting").text(lang)
                 : CheinCopy(zh: "暂停行进", en: "Pause the group").text(lang))
        }
        .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
        let roll = Button(action: onRoll) {
            Text(CheinCopy(zh: "点名", en: "Roll call").text(lang))
        }
        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 8) { roll; stop }
            } else {
                HStack(spacing: 8) { stop; roll }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(CheinColor.ground)
    }
}

/// One line of the evening: time, the rail dot, title and note. Tap checks it off (and everything before it);
/// tap a done line to undo it.
struct LeadGroupStepRow: View {
    let step: LeadGroupStep
    let index: Int
    let count: Int
    let done: Int
    let minHeight: CGFloat
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    private var isDone: Bool { index < done }
    private var isCurrent: Bool { index == done }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 16) {
                Text(step.at)
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(isDone ? CheinColor.textTertiary : CheinColor.textSecondary)
                    .frame(minWidth: 48, alignment: .leading)
                dot
                VStack(alignment: .leading, spacing: 2) {
                    Text(step.title)
                        .font(.chein(isCurrent ? .title3 : .body, weight: isCurrent ? .bold : .semibold))
                        .foregroundStyle(isDone ? CheinColor.textTertiary : CheinColor.textPrimary)
                    Text(step.note)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: minHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(step.at) \(step.title)，\(step.note)"))
        .accessibilityValue(Text(isDone ? CheinCopy(zh: "已完成", en: "Completed").text(lang) : CheinCopy(zh: "未完成", en: "Not completed").text(lang)))
        .accessibilityHint(Text(isDone ? CheinCopy(zh: "轻点撤销", en: "Tap to undo").text(lang) : CheinCopy(zh: "轻点标记完成", en: "Tap to mark complete").text(lang)))
        .accessibilityAddTraits(isDone ? .isSelected : [])
    }

    /// Filled = done, ring = the current step, hollow = later. The line runs between the dots.
    private var dot: some View {
        VStack(spacing: 0) {
            Rectangle().fill(index == 0 ? Color.clear : CheinColor.raised).frame(width: 2).frame(maxHeight: .infinity)
            ZStack {
                if isCurrent {
                    Circle().stroke(CheinColor.textPrimary, lineWidth: 3).frame(width: 22, height: 22)
                    Circle().fill(CheinColor.textPrimary).frame(width: 12, height: 12)
                } else if isDone {
                    Circle().fill(CheinColor.textPrimary).frame(width: 14, height: 14)
                } else {
                    Circle().stroke(CheinColor.textTertiary, lineWidth: 2).frame(width: 14, height: 14)
                }
            }
            .frame(width: 22, height: 22)
            Rectangle().fill(index == count - 1 ? Color.clear : CheinColor.raised).frame(width: 2).frame(maxHeight: .infinity)
        }
        .frame(width: 22)
        .accessibilityHidden(true)
    }
}

/// 没网 · N 项待发, with a retry. Counts and checks keep working on the device meanwhile.
struct LeadGroupOfflineLine: View {
    @ObservedObject var store: LeadGroupStore
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if store.offline {
            Button {
                Task { await store.flush() }
            } label: {
                Label {
                    Text(store.outbox.isEmpty
                         ? CheinCopy(zh: "网络异常", en: "No connection").text(lang)
                         : CheinCopy(zh: "网络异常 · \(store.outbox.count) 项待发送", en: "No connection · \(store.outbox.count) pending").text(lang))
                } icon: {
                    Image(systemName: "wifi.slash")
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, 14)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text(CheinCopy(zh: "轻点重试", en: "Tap to try again").text(lang)))
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        }
    }
}

// MARK: - Roll call

struct LeadGroupRollView: View {
    @ObservedObject var store: LeadGroupStore
    let onDone: () -> Void
    @State private var askingReset = false
    @State private var menuOpen = false
    @State private var doneTick = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var face: CGFloat = 58

    private var missing: [LeadGroupPerson] { store.roll.missing(store.count) }
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 0), count: typeSize.isAccessibilitySize ? 2 : 4)
    }

    private var countChoice: some View {
        CheinSegmentedChoice(
            CheinCopy(zh: "哪一次点名", en: "Which count").text(lang),
            selection: $store.count,
            options: LeadGroupCount.allCases.map { ($0, store.label($0, lang: lang)) }
        )
    }

    private var menuSheet: some View {
        let label: String = store.label(store.count, lang: lang)
        let names: String = missing.map(\.name).joined(separator: lang == .en ? ", " : "、")
        return OfficeSheet(title: CheinCopy(zh: label, en: label), onClose: { menuOpen = false }) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                OfficeText(
                    copy: missing.isEmpty
                        ? CheinCopy(zh: "已到齐", en: "All here")
                        : CheinCopy(zh: "未到 \(missing.count) 人：\(names)", en: "\(missing.count) not here: \(names)"),
                    style: .body,
                    color: CheinColor.textSecondary
                )
                if missing.isEmpty {
                    CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary, haptic: .light) { menuOpen = false }
                } else {
                    CheinButton(CheinCopy(zh: "有人提前离开", en: "Someone left early").text(lang)) {
                        menuOpen = false
                        finish(.leftEarly)
                    }
                    CheinButton(CheinCopy(zh: "继续等待", en: "Keep waiting").text(lang), kind: .secondary, haptic: .light) { menuOpen = false }
                }
                Button {
                    menuOpen = false
                    if store.roll.resetNeedsConfirm(store.count) { askingReset = true } else { store.reset() }
                } label: {
                    OfficeText(copy: CheinCopy(zh: "重新点名", en: "Recount"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(OfficePressStyle())
            }
            .padding(CheinSpace.side)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // HTML `.lg-hd`: back · segmented · ⋯ in one bar. At accessibility sizes the control needs the width.
                if typeSize.isAccessibilitySize {
                    countChoice
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 8)
                }
                LeadGroupOfflineLine(store: store)
                number
                    .padding(.top, 18)
                Text(store.roll.missingLine(store.count, lang: lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 2)
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(store.roll.people) { person in faceButton(person) }
                }
                // On the grid, not the page: one confirmation dialog per view.
                .confirmationDialog(
                    CheinCopy(zh: "清空已签到的 \(store.roll.present(store.count)) 人？", en: "Clear \(store.roll.present(store.count)) checked in?").text(lang),
                    isPresented: $askingReset,
                    titleVisibility: .visible
                ) {
                    Button(CheinCopy(zh: "清空", en: "Clear").text(lang), role: .destructive) { store.reset() }
                    Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                }
                .padding(.horizontal, 12)
                .padding(.top, 20)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollIndicators(.hidden)
        .background(CheinColor.ground.ignoresSafeArea())
        // The title stays for the back menu; the bar itself shows the count control, as the HTML.
        .navigationTitle(CheinCopy(zh: "点名", en: "Roll call").text(lang))
        .officeTitleMode(large: false)
        .toolbar {
            if !typeSize.isAccessibilitySize {
                ToolbarItem(placement: .principal) { countChoice }
            }
            ToolbarItem(placement: .officeTrail) {
                Button { menuOpen = true } label: {
                    Image(systemName: "ellipsis")
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
            }
        }
        // HTML ⋯: the count's sheet — who is missing, 有人提前离开 / 继续等待 (or 已到齐 · 关闭), then 重新点名.
        .officeSheet(isPresented: $menuOpen, kind: .medium) { menuSheet }
        .safeAreaInset(edge: .bottom) {
            Button {
                finish(nil)
            } label: {
                Text(missing.isEmpty
                     ? goTitle
                     : CheinCopy(zh: "未到 \(missing.count) 人", en: "\(missing.count) not here").text(lang))
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(!missing.isEmpty)
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(CheinColor.ground)
        }
        .cheinHaptic(.success, trigger: doneTick)
        .leadGroupKeepsAwake()
    }

    private var goTitle: String {
        switch store.count {
        case .gather: return CheinCopy(zh: "出发", en: "Depart").text(lang)
        case .stop: return CheinCopy(zh: "继续前进", en: "Continue").text(lang)
        case .end: return CheinCopy(zh: "结束", en: "Finish").text(lang)
        }
    }

    private var number: some View {
        let present = store.roll.present(store.count)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(present)")
                .font(.cheinDisplay(136, relativeTo: .largeTitle))
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText(value: Double(present)))
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8), value: present)
            Text("/ \(store.total)")
                .font(.cheinDisplay(40, relativeTo: .title))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .minimumScaleFactor(0.5)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "\(store.label(store.count, lang: lang))，到了 \(present) 个，一共 \(store.total) 个",
            en: "\(store.label(store.count, lang: lang)): \(present) of \(store.total) here").text(lang)))
    }

    private func faceButton(_ person: LeadGroupPerson) -> some View {
        let here = store.roll.isHere(person.id, in: store.count)
        let marked = store.roll.isMarkedSelf(person, in: store.count)
        return Button {
            store.toggle(person)
        } label: {
            VStack(spacing: 5) {
                Text(person.initial)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(here ? CheinColor.primaryText : CheinColor.textTertiary)
                    .frame(width: face, height: face)
                    .background {
                        if here {
                            Circle().fill(CheinColor.primaryFill)
                        } else {
                            Circle().strokeBorder(CheinColor.textTertiary, lineWidth: 1.5)
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if here && marked {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText, CheinColor.primaryFill)
                                .background(Circle().fill(CheinColor.ground).padding(-2))
                                .accessibilityHidden(true)
                        }
                    }
                    .scaleEffect(here || reduceMotion ? 1 : 0.88)
                    .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7), value: here)
                Text(person.name)
                    .font(.chein(.footnote))
                    .foregroundStyle(here ? CheinColor.textPrimary : CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(person.name))
        .accessibilityValue(Text([
            here ? CheinCopy(zh: "已到", en: "Present").text(lang) : CheinCopy(zh: "未到", en: "Absent").text(lang),
            marked ? CheinCopy(zh: "已自行签到", en: "Self check-in").text(lang) : "",
        ].filter { !$0.isEmpty }.joined(separator: "，")))
        .accessibilityAddTraits(here ? .isSelected : [])
        .cheinHaptic(.selection, trigger: here)
    }

    private func finish(_ reason: LeadGroupLeaveReason?) {
        let count = store.count
        let present = store.roll.present(count)
        store.finish(reason: reason)
        doneTick += 1
        let label = store.label(count, lang: lang)
        let waiting = store.offline ? CheinCopy(zh: " · 待发送", en: " · pending").text(lang) : ""
        office.report(CheinCopy(zh: "\(label)：\(present) / \(store.total)\(waiting)", en: "\(label): \(present) / \(store.total)\(waiting)"), .success)
        onDone()
    }
}

// MARK: - Loading

struct LeadGroupSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 20) {
            RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                .fill(CheinColor.surface)
                .frame(width: 200, height: 120)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 24) {
                ForEach(0..<12, id: \.self) { _ in
                    Circle().fill(CheinColor.surface).frame(width: 58, height: 58)
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.top, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

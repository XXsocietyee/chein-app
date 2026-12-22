import CheinDesign
import CheinRoute
import SwiftUI

// r17 lane C on the live run page: progress clocks, the festival narration line, the heads-up layer and 遇到问题.
// Everything comes through `L19GamesData`; a provider that knows none of it (older server, previews) leaves the page
// exactly as it was.

/// One route progress clock (`JourneyRpg.clocks`).
public struct L19PlayClock: Sendable, Equatable, Identifiable {
    public let id: String
    public let label: String
    public let value: Int
    public let segments: Int

    public init(id: String, label: String, value: Int, segments: Int) {
        self.id = id
        self.label = label
        self.value = value
        self.segments = segments
    }

    public var fraction: Double {
        guard segments > 0 else { return 0 }
        return min(1, max(0, Double(value) / Double(segments)))
    }

    /// At most three rings, so they never crowd the page.
    public static func shown(_ clocks: [L19PlayClock]) -> [L19PlayClock] {
        Array(clocks.filter { $0.segments > 0 }.prefix(3))
    }
}

/// Festival narration for the route (`GET api/festival/overlay`): lines beside the story, never story text.
public struct L19Festival: Sendable, Equatable {
    public let enter: [String]
    public let checkin: [String]
    public let finish: [String]

    public init(enter: [String], checkin: [String], finish: [String]) {
        self.enter = enter
        self.checkin = checkin
        self.finish = finish
    }

    /// The line after a read that moved the finished stops from `before` to `done`; nil keeps the one on screen.
    /// `before == nil` is the first read. Lines rotate by the count, so every device shows the same one.
    public func line(before: Int?, done: Int, completed: Bool) -> String? {
        if completed { return Self.pick(finish, done) }
        guard let before else { return enter.first }
        return done > before ? Self.pick(checkin, done) : nil
    }

    private static func pick(_ lines: [String], _ count: Int) -> String? {
        lines.isEmpty ? nil : lines[max(0, count - 1) % lines.count]
    }
}

/// What the run page asks for beside the stations. Empty when the server has none of it.
public struct L19PlayExtras: Sendable, Equatable {
    public let clocks: [L19PlayClock]
    public let festival: L19Festival?

    public init(clocks: [L19PlayClock] = [], festival: L19Festival? = nil) {
        self.clocks = clocks
        self.festival = festival
    }
}

/// 遇到问题: the mini program's five choices, in its order and words. `rawValue` is the server's code.
public enum L19IssueChoice: String, CaseIterable, Sendable {
    case stuck = "STUCK"
    case notFound = "NOT_FOUND"
    case altMaterial = "ALT_MATERIAL"
    case logicError = "LOGIC_ERROR"
    case other = "OTHER"

    public var title: CheinCopy {
        switch self {
        case .stuck: return CheinCopy(zh: "卡住了，点了没反应", en: "I'm stuck, nothing happens")
        case .notFound: return CheinCopy(zh: "找不到地方", en: "I can't find the place")
        case .altMaterial: return CheinCopy(zh: "现场和描述不一样", en: "The place doesn't match")
        case .logicError: return CheinCopy(zh: "题目或提示不对", en: "The question or hint is wrong")
        case .other: return CheinCopy(zh: "其他", en: "Something else")
        }
    }
}

public enum L19IssueOutcome: Sendable, Equatable {
    /// The server stored it, or it was noted for the route when the run has no id yet.
    case received
    /// Sent, no answer. The same report is checked, never sent twice.
    case unconfirmed
    case failed(String)
}

/// Moments only the page sees, for the usage events. Ids and durations only.
public enum L19PlayNote: Sendable, Equatable {
    /// The app left the screen after `milliseconds` on the run.
    case hidden(milliseconds: Int)
    /// 保存并退出 before the route is finished.
    case left
}

/// r17-L16 heads-up layer, the same thresholds as the mini program.
/// - Walking (speed ≥ 0.8 m/s): the first tap on the run page shows 抬头看路，停下再点 once per phone.
/// - Over 25 km/h for two samples in a row: arriving pauses and 你是乘客吗 is asked. 我是乘客 goes on for the rest of
///   this run; 不是 stays paused until the speed is back under 25 km/h.
public struct L19HeadsUp: Sendable, Equatable {
    public static let walkingSpeed = 0.8
    public static let passengerSpeed = 6.94
    public static let consecutiveFastSamples = 2
    static let reminderKey = "play.headsUp.walkingReminderShown.v1"

    public private(set) var reminderShown: Bool
    public private(set) var fastSamples = 0
    /// Arriving is paused.
    public private(set) var paused = false
    public private(set) var asking = false
    public private(set) var passenger = false
    public private(set) var lastSpeed: Double?

    public init(reminderShown: Bool) {
        self.reminderShown = reminderShown
    }

    /// Negative and non-finite speeds (CoreLocation's "unknown") change nothing.
    public mutating func observe(_ speed: Double) {
        guard speed.isFinite, speed >= 0 else { return }
        lastSpeed = speed
        guard speed > Self.passengerSpeed else {
            fastSamples = 0
            paused = false
            asking = false
            return
        }
        fastSamples += 1
        guard !passenger, !paused, fastSamples >= Self.consecutiveFastSamples else { return }
        paused = true
        asking = true
    }

    public mutating func answer(passenger isPassenger: Bool) {
        asking = false
        guard isPassenger else { return }
        passenger = true
        paused = false
    }

    /// True exactly once per phone, when the last speed says the player is walking.
    public mutating func tap() -> Bool {
        guard !reminderShown, let lastSpeed, lastSpeed >= Self.walkingSpeed else { return false }
        reminderShown = true
        return true
    }

    /// Location stopped (another app, permission taken back): an old speed must not hold the run.
    public mutating func lostLocation() {
        fastSamples = 0
        paused = false
        asking = false
        lastSpeed = nil
    }

    public mutating func newRun() {
        lostLocation()
        passenger = false
    }
}

enum L19RunCopy {
    static let issue = CheinCopy(zh: "遇到问题", en: "Report a problem")
    static let issueSent = CheinCopy(zh: "收到了，谢谢", en: "Got it, thanks")
    static let issueUnconfirmed = CheinCopy(zh: "还没确认收到，可以再点一次核对", en: "Not confirmed yet. Tap again to check")
    static let issueFailed = CheinCopy(zh: "没有提交成功", en: "Couldn't send")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let offline = CheinCopy(zh: "离线中，仅可查看", en: "Offline. View only")
    static let lookUp = CheinCopy(zh: "抬头看路，停下再点", en: "Look up. Stop before you tap")
    static let paused = CheinCopy(zh: "速度过快，到站已暂停", en: "Moving fast. Arriving is paused")
    static let passengerAsk = CheinCopy(zh: "你是乘客吗？", en: "Are you a passenger?")
    static let passengerYes = CheinCopy(zh: "我是乘客", en: "I'm a passenger")
    static let passengerNo = CheinCopy(zh: "不是", en: "No")
    static let flawless = CheinCopy(zh: "零提示 · 全站满分", en: "No hints · full marks at every stop")
    static let badgeWall = CheinCopy(zh: "去徽章墙", en: "Open badge wall")
    static let accuracyNoCode = CheinCopy(zh: "定位不准，到空旷处再试；并在设置里为城瘾打开「精确位置」",
                                          en: "Location is imprecise. Try in the open, and turn on Precise Location for Chein in Settings")
    static let locationOffNoCode = CheinCopy(zh: "没拿到定位。打开定位权限再试", en: "No location. Allow location and try again")
    static let permissionNoCode = CheinCopy(zh: "这条路线没有现场编号，要打开定位才能到站。", en: "This route has no on-site codes. Turn on location to arrive.")

    /// Straight line through the stops that are left, so "about".
    static func left(_ meters: Double, _ lang: CheinLang) -> String {
        let text = meters >= 1000 ? (meters / 1000).formatted(.number.precision(.fractionLength(1))) + (lang == .en ? " km" : " 公里")
            : "\(Int((meters / 10).rounded()) * 10)" + (lang == .en ? " m" : " 米")
        return lang == .en ? "About \(text) left" : "剩余约 \(text)"
    }
}

/// Under the run's progress: distance left, clocks, offline, festival line, the passenger question.
struct L19RunLayer: View {
    let read: L19PlayRead
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let clocks = L19PlayClock.shown(model.extras.clocks)
        if let meters = read.remainingMeters {
            L19Text(text: L19RunCopy.left(meters, lang), style: .footnote, color: CheinColor.textSecondary)
                .accessibilityIdentifier("play.live.remaining")
        }
        if !clocks.isEmpty {
            HStack(spacing: CheinSpace.side) {
                ForEach(clocks) { L19ClockRing(clock: $0) }
            }
            .accessibilityIdentifier("play.live.clocks")
        }
        if read.offline {
            L19Banner(text: L19RunCopy.offline.text(lang), tone: CheinColor.textSecondary, icon: "wifi.slash")
                .accessibilityIdentifier("play.live.offline")
        }
        L19FestivalLine()
        L19PassengerCheck()
    }
}

struct L19FestivalLine: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let line = model.festivalLine {
            L19Banner(text: line, tone: CheinColor.textSecondary, icon: "sparkles",
                      actionTitle: L19LiveCopy.close.text(lang), action: { model.festivalLine = nil })
                .accessibilityIdentifier("play.live.festival")
        }
    }
}

/// Inline, so it also shows inside an open stop; it never closes what the player is doing.
struct L19PassengerCheck: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if model.headsUp.paused {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Banner(text: L19RunCopy.paused.text(lang), icon: "car.fill")
                if model.headsUp.asking {
                    L19Text(text: L19RunCopy.passengerAsk.text(lang), style: .body, weight: .semibold)
                    HStack(spacing: CheinSpace.side) {
                        CheinButton(L19RunCopy.passengerYes.text(lang), haptic: .light, identifier: "play.live.passenger.yes") { model.answerPassenger(true) }
                        CheinButton(L19RunCopy.passengerNo.text(lang), kind: .secondary, haptic: .light, identifier: "play.live.passenger.no") { model.answerPassenger(false) }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("play.live.passenger")
        }
    }
}

private struct L19ClockRing: View {
    let clock: L19PlayClock

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            ZStack {
                Circle().stroke(CheinColor.separator, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: clock.fraction)
                    .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 18, height: 18)
            Text(clock.label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: clock.label))
        .accessibilityValue(Text(verbatim: "\(clock.value)/\(clock.segments)"))
    }
}

/// 遇到问题 at the end of the stop list: the five choices in a system dialog, one tap sends.
struct L19IssueButton: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var choosing = false

    var body: some View {
        if model.canReportIssue {
            CheinButton(L19RunCopy.issue.text(lang), kind: .secondary, enabled: !model.issueSending, haptic: .light, identifier: "play.live.issue") {
                choosing = true
            }
            .confirmationDialog(L19RunCopy.issue.text(lang), isPresented: $choosing, titleVisibility: .visible) {
                ForEach(L19IssueChoice.allCases, id: \.self) { choice in
                    Button(choice.title.text(lang)) { Task { await model.reportIssue(choice) } }
                }
                Button(L19RunCopy.cancel.text(lang), role: .cancel) {}
            }
        }
    }
}

/// Reads extras after every read that changed progress, and speeds while a started run is on screen.
struct L19RunLayerTasks: ViewModifier {
    @EnvironmentObject private var model: L19Session
    @Environment(\.scenePhase) private var scenePhase

    private struct ExtrasKey: Equatable { let scope: L19PlayScope?; let done: Int; let offline: Bool }

    private var started: Bool { model.livePlay?.stations.contains { $0.done || $0.arrived } == true }

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(TapGesture().onEnded { model.tappedRun() })
            .task(id: ExtrasKey(scope: model.livePlay?.scope, done: model.livePlay?.doneCount ?? 0, offline: model.livePlay?.offline == true)) {
                await model.loadExtras()
            }
            .task(id: started && scenePhase == .active) {
                guard started, scenePhase == .active else { return }
                await model.followSpeed()
            }
    }
}

// MARK: Session

extension L19Session {
    var canReportIssue: Bool {
        guard let read = livePlay, !read.offline, let data = CheinData.resolve(L19GamesData.self) else { return false }
        return data.l19CanReportIssue(scope: read.scope)
    }

    /// Clocks and festival lines for the run on screen. A failed read keeps what is shown.
    func loadExtras() async {
        guard let read = livePlay, !read.offline, let data = CheinData.resolve(L19GamesData.self) else { return }
        guard let next = await data.l19Extras(scope: read.scope), livePlay?.scope == read.scope else { return }
        extras = next
        narrate(read)
    }

    /// The festival line that belongs to this read. The first read enters; later ones speak only when a stop landed.
    func narrate(_ read: L19PlayRead) {
        guard let festival = extras.festival else { return }
        let completed = read.availability == .completed
        if completed, finishNarrated { return }
        if let line = festival.line(before: narratedCount, done: read.doneCount, completed: completed) { festivalLine = line }
        if completed { finishNarrated = true }
        narratedCount = read.doneCount
    }

    func forgetRunLayer() {
        extras = L19PlayExtras()
        festivalLine = nil
        narratedCount = nil
        finishNarrated = false
        issueSending = false
        headsUp.newRun()
        speedAt = nil
        runShownAt = nil
    }

    // MARK: Heads-up

    /// Follows the device speed until the page goes away. Never asks for permission.
    func followSpeed() async {
        guard let data = CheinData.resolve(L19GamesData.self), let speeds = data.l19Speeds() else { return }
        for await speed in speeds {
            speedAt = Date()
            let wasAsking = headsUp.asking
            headsUp.observe(speed)
            if headsUp.asking, !wasAsking { pulse(.warning) }
        }
        if !Task.isCancelled { headsUp.lostLocation() }
    }

    func tappedRun() {
        guard headsUp.tap() else { return }
        UserDefaults.standard.set(true, forKey: L19HeadsUp.reminderKey)
        report(L19RunCopy.lookUp, haptic: .warning)
    }

    func answerPassenger(_ yes: Bool) {
        headsUp.answer(passenger: yes)
        pulse(.light)
    }

    /// True while arriving is paused. A speed older than a minute no longer counts.
    func arrivalPaused(now: Date = Date()) -> Bool {
        guard headsUp.paused else { return false }
        guard let speedAt, now.timeIntervalSince(speedAt) <= 60 else {
            headsUp.lostLocation()
            return false
        }
        return true
    }

    // MARK: 遇到问题

    func reportIssue(_ choice: L19IssueChoice) async {
        guard !issueSending, let read = livePlay, let data = CheinData.resolve(L19GamesData.self) else { return }
        issueSending = true
        let stop = read.stations.first { !$0.done && !$0.locked }?.id
        let outcome = await data.l19ReportIssue(scope: read.scope, stationID: stop, choice: choice)
        issueSending = false
        guard livePlay?.scope == read.scope else { return }
        switch outcome {
        case .received: report(L19RunCopy.issueSent, haptic: .success)
        case .unconfirmed: report(L19RunCopy.issueUnconfirmed, haptic: .warning)
        case .failed(let message):
            report(message.isEmpty ? L19RunCopy.issueFailed : CheinCopy(zh: message, en: message), haptic: .warning)
        }
    }

    // MARK: Usage notes

    func noteRunHidden(at now: Date) {
        guard liveRun, let shown = runShownAt, let scope = livePlay?.scope else { return }
        runShownAt = nil
        CheinData.resolve(L19GamesData.self)?.l19Note(.hidden(milliseconds: Int(max(0, now.timeIntervalSince(shown)) * 1000)), scope: scope)
    }
}

import Foundation
import os
import SwiftUI
#if os(iOS)
import QuartzCore
import UIKit
#endif

// O6 (wave-1224) performance budgets. Points of Interest intervals around the core actions, read by Instruments and by
// `XCTOSSignpostMetric(subsystem: CheinPerf.subsystem, category: CheinPerf.category, name: <action.rawValue>)` in
// `Tests/AppUITests/PerformanceBudgetUITests.swift`.
//
// Budgets: every core action P95 < 1.5 s; cold launch to interactive < 2 s (simulator); scroll / map / animation at
// 60 fps without hitches (`cheinFrameMeter`, Debug only). Names are static: no account, page parameter, coordinate,
// URL or content value is ever attached, so a shared trace carries no user data.

/// A measured core action. `rawValue` is the signpost name.
public enum CheinPerfAction: String, CaseIterable, Sendable {
    case coldLaunch = "launch.cold"
    case openPage = "page.open"
    case startGame = "game.start"
    case submitAnswer = "answer.submit"
    case openMap = "map.open"
    case themePicker = "themePicker.open"

    /// Seconds. P95 over the Debug samples is checked against this.
    public var budget: Double { self == .coldLaunch ? 2.0 : 1.5 }

    /// OSSignposter needs a literal; each one equals `rawValue`.
    var signpostName: StaticString {
        switch self {
        case .coldLaunch: return "launch.cold"
        case .openPage: return "page.open"
        case .startGame: return "game.start"
        case .submitAnswer: return "answer.submit"
        case .openMap: return "map.open"
        case .themePicker: return "themePicker.open"
        }
    }
}

/// One open interval. Ending it twice is a no-op, so every exit (success, failure, disappear) may end it.
@MainActor
public final class CheinPerfInterval {
    public let action: CheinPerfAction
    let started: TimeInterval
    private var state: OSSignpostIntervalState?

    fileprivate init(_ action: CheinPerfAction, started: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        self.action = action
        self.started = started
        state = CheinPerf.signposter.beginInterval(action.signpostName, id: CheinPerf.signposter.makeSignpostID())
    }

    public var isOpen: Bool { state != nil }

    /// Ends the interval; `record: false` drops it from the Debug budget stats (an abandoned push, a cancelled load).
    public func end(record: Bool = true) {
        guard let state else { return }
        self.state = nil
        CheinPerf.signposter.endInterval(action.signpostName, state)
        if record { CheinPerf.record(action, seconds: ProcessInfo.processInfo.systemUptime - started) }
    }
}

@MainActor
public enum CheinPerf {
    public static let subsystem = "Questify.CheinUI"
    /// `OSLog.Category.pointsOfInterest`, spelled as XCTest's `XCTOSSignpostMetric` wants it.
    public static let category = "PointsOfInterest"

    nonisolated static let signposter = OSSignposter(subsystem: subsystem, category: .pointsOfInterest)
    nonisolated static let log = Logger(subsystem: subsystem, category: "perf")

    /// Starts an interval the caller ends.
    public static func begin(_ action: CheinPerfAction) -> CheinPerfInterval {
        CheinPerfInterval(action)
    }

    /// Measures an async action (submit an answer: request out to result applied).
    public static func measure<T>(_ action: CheinPerfAction, _ body: () async throws -> T) async rethrows -> T {
        let interval = begin(action)
        defer { interval.end() }
        return try await body()
    }

    // MARK: Pending intervals (begin and end live in different views)

    private static var pending: [CheinPerfAction: CheinPerfInterval] = [:]

    /// Begins `action` unless one is already pending (the earliest request wins: a push measures from the tap). A
    /// pending interval older than 5 s never reached the screen; it is dropped and this request starts a fresh one.
    public static func beginPending(_ action: CheinPerfAction) {
        if let open = pending[action], open.isOpen {
            guard ProcessInfo.processInfo.systemUptime - open.started > 5 else { return }
            open.end(record: false)
        }
        pending[action] = CheinPerfInterval(action)
    }

    /// Ends the pending `action` once the frame that shows it has been committed (the next main-queue turn after
    /// `onAppear`, which runs before SwiftUI's render commit).
    public static func endPendingAfterCommit(_ action: CheinPerfAction) {
        guard pending[action] != nil else { return }
        DispatchQueue.main.async {
            MainActor.assumeIsolated { _ = pending.removeValue(forKey: action)?.end() }
        }
    }

    /// Drops a pending interval that will never be shown (the page went away first).
    public static func cancelPending(_ action: CheinPerfAction) {
        pending.removeValue(forKey: action)?.end(record: false)
    }

    // MARK: Cold launch

    private static var launch: CheinPerfInterval?
    private static var launchDone = false

    /// Called by `CheinApp.install` (the first CheinUI code at launch). Runs once per process.
    public static func launchBegan() {
        guard launch == nil, !launchDone else { return }
        launch = CheinPerfInterval(.coldLaunch)
    }

    /// Called when the root shell appears; ends on the commit after it (first interactive frame).
    public static func launchInteractive() {
        guard !launchDone, launch != nil else { return }
        launchDone = true
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                launch?.end()
                launch = nil
            }
            #if DEBUG
            if let since = processAge() {
                let flag = since <= CheinPerfAction.coldLaunch.budget ? "ok" : "OVER BUDGET"
                log.notice("[perf] launch.cold process start → interactive \(String(format: "%.3f", since), privacy: .public)s (budget 2.000s) \(flag, privacy: .public)")
            }
            #endif
        }
    }

    /// Seconds since the process was created (kernel start time), Debug log only.
    nonisolated static func processAge() -> Double? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else { return nil }
        let start = info.kp_proc.p_un.__p_starttime
        let started = Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000
        return Date().timeIntervalSince1970 - started
    }

    // MARK: Debug budget stats

    #if DEBUG
    private static var samples: [CheinPerfAction: [Double]] = [:]
    #endif

    fileprivate static func record(_ action: CheinPerfAction, seconds: Double) {
        #if DEBUG
        var list = samples[action, default: []]
        list.append(seconds)
        if list.count > 100 { list.removeFirst(list.count - 100) }
        samples[action] = list
        let p95 = percentile(list, 0.95)
        let flag = p95 < action.budget ? "ok" : "OVER BUDGET"
        log.notice("[perf] \(action.rawValue, privacy: .public) \(String(format: "%.3f", seconds), privacy: .public)s · P95 \(String(format: "%.3f", p95), privacy: .public)s over \(list.count, privacy: .public) (budget \(String(format: "%.1f", action.budget), privacy: .public)s) \(flag, privacy: .public)")
        #endif
    }

    /// Nearest-rank percentile (`q` in 0…1). Empty input is 0.
    nonisolated public static func percentile(_ values: [Double], _ q: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let rank = Int((q * Double(sorted.count)).rounded(.up))
        return sorted[min(max(rank - 1, 0), sorted.count - 1)]
    }
}

// MARK: - Page-level intervals

private struct CheinPerfOpenModifier: ViewModifier {
    let action: CheinPerfAction
    let endOnAppear: Bool
    @State private var shown = false

    func body(content: Content) -> some View {
        // The first body of this page starts the interval; later bodies (state changes after it is on screen) do not.
        let _ = shown ? () : CheinPerf.beginPending(action)
        content
            .onAppear {
                shown = true
                if endOnAppear { CheinPerf.endPendingAfterCommit(action) }
            }
            .onDisappear { CheinPerf.cancelPending(action) }
    }
}

extension View {
    /// Measures this page from its first body to the first committed frame that shows it. With `endOnAppear: false`
    /// the page ends the interval itself (`CheinPerf.endPendingAfterCommit`), e.g. a map once its camera settles.
    public func cheinPerfOpen(_ action: CheinPerfAction, endOnAppear: Bool = true) -> some View {
        modifier(CheinPerfOpenModifier(action: action, endOnAppear: endOnAppear))
    }
}

// MARK: - Frame-interval meter (Debug only)

/// The scene kinds the frame meter reports separately.
public enum CheinSceneKind: String, CaseIterable, Sendable {
    case map, video, ar, audio, web
}

#if DEBUG && os(iOS)
/// A `CADisplayLink` that logs frame pacing for one on-screen scene every 2 s: average fps, worst frame and hitches
/// (a frame that took longer than 1.5 × the display's frame interval). Off with `-CheinFrameMeter NO`.
@MainActor
final class CheinFrameMeter {
    private static var meters: [CheinSceneKind: (meter: CheinFrameMeter, users: Int)] = [:]

    /// On unless `-CheinFrameMeter NO` (the argument domain stores the string, so `bool(forKey:)` reads it).
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: "CheinFrameMeter") == nil || UserDefaults.standard.bool(forKey: "CheinFrameMeter")
    }

    static func start(_ kind: CheinSceneKind) {
        guard enabled else { return }
        if var entry = meters[kind] {
            entry.users += 1
            meters[kind] = entry
            return
        }
        let meter = CheinFrameMeter(kind: kind)
        meters[kind] = (meter, 1)
        meter.run()
    }

    static func stop(_ kind: CheinSceneKind) {
        guard var entry = meters[kind] else { return }
        entry.users -= 1
        if entry.users > 0 {
            meters[kind] = entry
        } else {
            entry.meter.finish()
            meters.removeValue(forKey: kind)
        }
    }

    /// Breaks the display link's strong reference to its target.
    private final class Proxy: NSObject {
        weak var meter: CheinFrameMeter?
        @objc func tick(_ link: CADisplayLink) {
            MainActor.assumeIsolated { meter?.tick(link) }
        }
    }

    private let kind: CheinSceneKind
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var windowStart: CFTimeInterval = 0
    private var frames = 0
    private var hitches = 0
    private var hitchTime: CFTimeInterval = 0
    private var worst: CFTimeInterval = 0

    private init(kind: CheinSceneKind) { self.kind = kind }

    private func run() {
        let proxy = Proxy()
        proxy.meter = self
        let link = CADisplayLink(target: proxy, selector: #selector(Proxy.tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func finish() {
        flush(now: last)
        link?.invalidate()
        link = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        defer { last = now }
        guard last > 0 else { windowStart = now; return }
        let delta = now - last
        let expected = max(link.duration, 1.0 / 120.0)
        frames += 1
        worst = max(worst, delta)
        if delta > expected * 1.5 {
            hitches += 1
            hitchTime += delta - expected
        }
        if now - windowStart >= 2 { flush(now: now) }
    }

    private func flush(now: CFTimeInterval) {
        let span = now - windowStart
        guard frames > 0, span > 0 else { return }
        let fps = Double(frames) / span
        let ratio = hitchTime * 1000 / span
        let flag = hitches == 0 && fps >= 58 ? "ok" : "HITCHES"
        CheinPerf.log.notice("[frames] \(self.kind.rawValue, privacy: .public) \(String(format: "%.1f", fps), privacy: .public) fps · worst \(String(format: "%.1f", self.worst * 1000), privacy: .public) ms · hitches \(self.hitches, privacy: .public) (\(String(format: "%.1f", ratio), privacy: .public) ms/s) \(flag, privacy: .public)")
        windowStart = now
        frames = 0
        hitches = 0
        hitchTime = 0
        worst = 0
    }
}
#endif

private struct CheinFrameMeterModifier: ViewModifier {
    let kind: CheinSceneKind

    func body(content: Content) -> some View {
        #if DEBUG && os(iOS)
        content
            .onAppear { CheinFrameMeter.start(kind) }
            .onDisappear { CheinFrameMeter.stop(kind) }
        #else
        content
        #endif
    }
}

extension View {
    /// Debug: logs this scene's frame pacing to the console while it is on screen (`[frames] map 60.0 fps …`).
    /// Release: no-op.
    public func cheinFrameMeter(_ kind: CheinSceneKind) -> some View {
        modifier(CheinFrameMeterModifier(kind: kind))
    }
}

import Foundation
import CheinRoute

/// Live data for lane L04 (passport, history, monthly recap, goals, anniversary, export).
///
/// The app registers `L04PassportLive` (App/CheinDataL04PassportLive.swift), built from the same
/// Core readers the old screens used. When nothing is registered (previews, CheinHost, tests) the
/// pages keep the prototype sample data, so every prototype state still renders.
@MainActor public protocol L04PassportData: AnyObject {
    /// False for guests: pages show their prototype `signed-out` state and the deferred sign-in.
    var l04SignedIn: Bool { get }

    /// 漫游护照 totals (server summary: trips, shops, active days, distance).
    func l04Summary() async -> CheinLoad<L04LiveSummary>

    /// 漫游记录: this account's settled walks on this device, newest first.
    func l04History() async -> CheinLoad<L04LiveHistory>

    /// 月度回顾: up to three Shanghai months, newest first ("yyyy-MM"), the current month first.
    func l04RecapMonths() -> [String]
    func l04MonthlyRecap(month: String, kind: L04LiveRecapKind, beforeID: String?) async -> CheinLoad<L04LiveRecap>

    /// 那年今日: nil month/day reads "today" (Asia/Shanghai).
    func l04Anniversary(month: Int?, day: Int?, cursor: String?) async -> CheinLoad<L04LiveAnniversary>

    /// 探索目标
    func l04Goals() async -> CheinLoad<[L04LiveGoal]>
    /// 本周 / 本月 / 30 天 presets from today (the server refuses a past start day).
    func l04GoalPeriods() -> [L04LiveRange]
    func l04CreateGoal(routes: Bool, target: Int, start: String, endExclusive: String) async -> L04LiveWrite
    func l04CancelGoal(id: String) async -> L04LiveWrite
    /// A create was sent but its outcome is unconfirmed: new creates stay locked until it settles.
    var l04GoalPending: Bool { get }
    /// 重试原请求: resend (or read back) the same unconfirmed create, never a new one.
    func l04RetryGoal() async -> L04LiveWrite

    /// 导出探索记录: 近 30 天 / 今年 / 近一年 presets.
    func l04ExportRanges() -> [L04LiveRange]
    /// Prepare a server snapshot for the range. Reading starts only on an explicit tap.
    func l04PrepareExport(start: String, endExclusive: String) async -> L04LiveExportStep
    /// Read the next chunk of the prepared snapshot.
    func l04ReadExport() async -> L04LiveExportStep
}

public struct L04LiveSummary: Sendable, Equatable {
    public var trips: Int
    public var shops: Int?
    public var days: Int?
    public var kilometers: Double?

    public init(trips: Int, shops: Int?, days: Int?, kilometers: Double?) {
        self.trips = trips
        self.shops = shops
        self.days = days
        self.kilometers = kilometers
    }
}

public struct L04LiveRun: Sendable, Equatable, Identifiable {
    /// Local record timestamp (ms) as text; the record page reads it as `ts`.
    public var id: String
    public var zone: String?
    public var recordedAtMs: Int64
    public var kilometers: Double?
    public var shops: Int?
    public var duration: String?
    public var seconds: Int?
    public var medals: [String]
    public var stamps: Int

    public init(id: String, zone: String?, recordedAtMs: Int64, kilometers: Double?, shops: Int?,
                duration: String?, seconds: Int?, medals: [String], stamps: Int) {
        self.id = id
        self.zone = zone
        self.recordedAtMs = recordedAtMs
        self.kilometers = kilometers
        self.shops = shops
        self.duration = duration
        self.seconds = seconds
        self.medals = medals
        self.stamps = stamps
    }
}

public struct L04LiveHistory: Sendable, Equatable {
    public var runs: [L04LiveRun]
    /// A walk on this device is unfinished or its finish is still pending.
    public var walkInProgress: Bool

    public init(runs: [L04LiveRun], walkInProgress: Bool) {
        self.runs = runs
        self.walkInProgress = walkInProgress
    }
}

public enum L04LiveRecapKind: Int, Sendable, Equatable {
    case routes = 0
    case places = 1
    case stamps = 2
}

public struct L04LiveRecapRow: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    /// "yyyy-MM-dd" (Asia/Shanghai).
    public var day: String

    public init(id: String, title: String, day: String) {
        self.id = id
        self.title = title
        self.day = day
    }
}

public struct L04LiveRecap: Sendable, Equatable {
    public var month: String
    /// routes, places, stamps
    public var counts: [Int]
    public var rows: [L04LiveRecapRow]
    /// Five week columns once the whole month was read; empty otherwise (no invented partial chart).
    public var weeks: [Int]
    public var nextBeforeID: String?

    public init(month: String, counts: [Int], rows: [L04LiveRecapRow], weeks: [Int], nextBeforeID: String?) {
        self.month = month
        self.counts = counts
        self.rows = rows
        self.weeks = weeks
        self.nextBeforeID = nextBeforeID
    }
}

public struct L04LiveMemory: Sendable, Equatable, Identifiable {
    public var id: String
    public var topicID: String
    public var title: String?
    /// "yyyy-MM-dd HH:mm"
    public var completedAt: String
    public var yearsAgo: Int

    public init(id: String, topicID: String, title: String?, completedAt: String, yearsAgo: Int) {
        self.id = id
        self.topicID = topicID
        self.title = title
        self.completedAt = completedAt
        self.yearsAgo = yearsAgo
    }
}

public struct L04LiveAnniversary: Sendable, Equatable {
    public var month: Int
    public var day: Int
    public var referenceYear: Int
    public var items: [L04LiveMemory]
    public var nextCursor: String?

    public init(month: Int, day: Int, referenceYear: Int, items: [L04LiveMemory], nextCursor: String?) {
        self.month = month
        self.day = day
        self.referenceYear = referenceYear
        self.items = items
        self.nextCursor = nextCursor
    }
}

public enum L04LiveGoalState: Sendable, Equatable {
    case active
    case scheduled
    case ended
    case achieved
    case cancelled
}

public struct L04LiveGoal: Sendable, Equatable, Identifiable {
    public var id: String
    public var routes: Bool
    public var target: Int
    /// nil when the server omitted the count (not zero).
    public var progress: Int?
    public var state: L04LiveGoalState
    public var start: String
    public var endExclusive: String

    public init(id: String, routes: Bool, target: Int, progress: Int?, state: L04LiveGoalState, start: String, endExclusive: String) {
        self.id = id
        self.routes = routes
        self.target = target
        self.progress = progress
        self.state = state
        self.start = start
        self.endExclusive = endExclusive
    }

    public var cancellable: Bool { state == .active || state == .scheduled }
}

public struct L04LiveRange: Sendable, Equatable {
    public var start: String
    public var endExclusive: String

    public init(start: String, endExclusive: String) {
        self.start = start
        self.endExclusive = endExclusive
    }
}

public enum L04LiveWrite: Sendable, Equatable {
    case done
    /// Sent, but the outcome is not confirmed: the page offers 重试原请求.
    case pending
    case signedOut
    case failed(message: String)
}

public struct L04LiveExportFile: Sendable, Equatable {
    public var fileName: String
    public var rows: Int
    /// The finished JSONL file in the app's temporary directory, for the share sheet.
    public var url: URL?

    public init(fileName: String, rows: Int, url: URL?) {
        self.fileName = fileName
        self.rows = rows
        self.url = url
    }
}

public enum L04LiveExportStep: Sendable, Equatable {
    case prepared(read: Int, expected: Int)
    case ready(L04LiveExportFile)
    case noRecords
    case signedOut
    /// The records changed while reading: choose the range again.
    case restart
    case failed(message: String)
}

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

    /// Counts the changes of the signed-in account; read in a page's body (Observation). A page opened before the
    /// saved sign-in is back, or by the account before, reads again when it changes.
    var l04AccountEpoch: Int { get }

    /// 漫游护照 totals (server summary: trips, shops, active days, distance).
    func l04Summary() async -> CheinLoad<L04LiveSummary>
    /// 去走走 · 官方活动: the roam events open now (`api/official/active-for-roam`); `.empty` when there is none.
    func l04ActiveEvents() async -> CheinLoad<L04LiveActiveEvents>
    /// 去走走 · 官方路线: how many official city routes the server lists (`api/preset/route/list`).
    func l04OfficialRoutes() async -> CheinLoad<L04LiveOfficialRoutes>

    /// 漫游记录: this account's server roam history plus settled walks on this device it does not list yet, newest first.
    func l04History() async -> CheinLoad<L04LiveHistory>
    /// 加载更多: the server walks older than `before` (`L04LiveHistory.nextBefore`).
    func l04MoreHistory(before: String) async -> CheinLoad<L04LiveHistory>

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

    /// 今日城市签 / 城市贴纸: the live camera may upload, create and exchange a stamp for this account.
    var l04CityStampEnabled: Bool { get }
    /// Upload the captured photo (JPEG) with the line, then create the stamp (`api/roam/stamp/create`).
    /// The app crops to 4:5 and strips metadata (same pipeline as the stamp camera).
    func l04CityStampCreate(jpeg: Data, caption: String) async -> L04LiveStampCreate
    /// 投一张换一张 (`api/roam/stamp/exchange`); idempotent per created stamp, so a retry reuses it.
    func l04CityStampExchange(stampID: Int) async -> L04LiveStampExchange
    /// 保存到相册: the received ticket picture, add-only Photos permission, only on an explicit tap.
    func l04CityStampSavePhoto(picture: String) async -> L04LiveWrite
}

extension L04PassportData {
    /// A provider whose account never changes while a page is open (samples, fixtures, tests).
    public var l04AccountEpoch: Int { 0 }
    /// A provider without these reads: the cards keep their own line and picture.
    public func l04ActiveEvents() async -> CheinLoad<L04LiveActiveEvents> { .empty }
    public func l04OfficialRoutes() async -> CheinLoad<L04LiveOfficialRoutes> { .empty }
    /// A provider that lists every walk at once never sends a `nextBefore`, so it is never asked for more.
    public func l04MoreHistory(before: String) async -> CheinLoad<L04LiveHistory> { .empty }
}

public enum L04LiveStampCreate: Sendable, Equatable {
    case created(id: Int)
    case signedOut
    /// The camera write is not available for this account or deployment.
    case unavailable
    /// Upload or create failed; the photo and the line stay so the player can retry.
    case failed(message: String)
}

/// The ticket someone else left at this stop (the exchanged stamp).
public struct L04LiveTicket: Sendable, Equatable {
    /// "NO. 0012"
    public var serial: String
    /// Approved https picture URL, or "" when the picture can't be shown.
    public var picture: String
    public var caption: String?
    /// "yyyy-MM-dd HH:mm"
    public var leftAt: String?

    public init(serial: String, picture: String, caption: String?, leftAt: String?) {
        self.serial = serial
        self.picture = picture
        self.caption = caption
        self.leftAt = leftAt
    }
}

public enum L04LiveStampExchange: Sendable, Equatable {
    case ticket(L04LiveTicket)
    /// Nothing to swap: the line waits for the next person. `reason` is the server's own sentence when it sent one.
    case noTicket(reason: String?)
    case signedOut
    case failed(message: String)
}

public struct L04LiveSummary: Sendable, Equatable {
    public var trips: Int
    public var shops: Int?
    public var days: Int?
    public var kilometers: Double?
    /// Growth center: consecutive days, level and EXP; nil when not sent.
    public var streakDays: Int?
    public var level: Int?
    public var experience: Int?

    public init(trips: Int, shops: Int?, days: Int?, kilometers: Double?,
                streakDays: Int? = nil, level: Int? = nil, experience: Int? = nil) {
        self.trips = trips
        self.shops = shops
        self.days = days
        self.kilometers = kilometers
        self.streakDays = streakDays
        self.level = level
        self.experience = experience
    }
}

/// The 官方活动 card of the passport: the first open event and how many there are.
public struct L04LiveActiveEvents: Sendable, Equatable {
    public var title: String
    public var count: Int
    /// https picture of the first event; nil keeps the card's own picture.
    public var cover: String?

    public init(title: String, count: Int, cover: String?) {
        self.title = title
        self.count = count
        self.cover = cover
    }
}

/// The 官方路线 card of the passport.
public struct L04LiveOfficialRoutes: Sendable, Equatable {
    public var count: Int
    /// https picture of the first route; nil keeps the card's own picture.
    public var cover: String?

    public init(count: Int, cover: String?) {
        self.count = count
        self.cover = cover
    }
}

public struct L04LiveRun: Sendable, Equatable, Identifiable {
    /// Local record timestamp (ms) as text, or `server:<sessionId>` for a server walk with no record on this device;
    /// the record page reads it as `ts`.
    public var id: String
    public var zone: String?
    public var recordedAtMs: Int64
    public var kilometers: Double?
    public var shops: Int?
    public var duration: String?
    public var seconds: Int?
    public var medals: [String]
    public var stamps: Int
    /// Finished on this device, not listed by the server yet: no stats are shown or counted.
    public var syncing: Bool

    public init(id: String, zone: String?, recordedAtMs: Int64, kilometers: Double?, shops: Int?,
                duration: String?, seconds: Int?, medals: [String], stamps: Int, syncing: Bool = false) {
        self.id = id
        self.zone = zone
        self.recordedAtMs = recordedAtMs
        self.kilometers = kilometers
        self.shops = shops
        self.duration = duration
        self.seconds = seconds
        self.medals = medals
        self.stamps = stamps
        self.syncing = syncing
    }
}

public struct L04LiveHistory: Sendable, Equatable {
    public var runs: [L04LiveRun]
    /// A walk on this device is unfinished or its finish is still pending.
    public var walkInProgress: Bool
    /// The server's cursor when older walks are left unread; nil once the last page was read.
    public var nextBefore: String?
    /// The server walks were read, this phone's own records were not: the page says so (`local`).
    public var localUnread: Bool

    public init(runs: [L04LiveRun], walkInProgress: Bool, nextBefore: String? = nil, localUnread: Bool = false) {
        self.runs = runs
        self.walkInProgress = walkInProgress
        self.nextBefore = nextBefore
        self.localUnread = localUnread
    }

    /// The page state of a read that lists walks.
    var listState: String { localUnread ? "local" : "normal"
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

    /// The five week columns of a month read to its end over several pages (days 1–7, 8–14 … 29–31), as the mini-program
    /// counts them; empty when a day cannot be read, so no record is left out silently.
    static func weekCounts(_ rows: [L04LiveRecapRow]) -> [Int] {
        var weeks = [0, 0, 0, 0, 0]
        for row in rows {
            let parts = row.day.split(separator: "-")
            guard parts.count == 3, let day = Int(parts[2]), (1...31).contains(day) else { return [] }
            weeks[(day - 1) / 7] += 1
        }
        return rows.isEmpty ? [] : weeks
    }

    /// 读取更多: the next page appended without repeating a record already listed (a page boundary that moved
    /// between reads must not show the same route twice). Counts stay the server's, the weeks
    /// are counted once the last page is there; the cursor moves on.
    public func appending(_ next: L04LiveRecap) -> L04LiveRecap {
        var seen = Set(rows.map(\.id))
        var merged = self
        merged.rows = rows + next.rows.filter { seen.insert($0.id).inserted }
        merged.nextBeforeID = next.nextBeforeID
        if merged.nextBeforeID == nil, merged.weeks.isEmpty { merged.weeks = Self.weekCounts(merged.rows) }
        return merged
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

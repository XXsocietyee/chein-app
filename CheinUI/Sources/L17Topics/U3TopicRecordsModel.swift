import Foundation

// u3 · 12-22 topic-records / topic-record (my past runs of a theme).
// Spec: handoff/u3b/topic-records.md + topic-records.html phones 1 and 2 (branch proto/u3-spec-1222).
// Server (live, nothing new): GET /api/play/theme/history?topicId&beforeSessionId&limit, GET /api/play/theme/card?sessionId,
// POST /api/play/theme/replay {sessionId}. The fields below are the ones Core's `TopicThemeRecord` / `TopicThemeCard`
// already decode (the retired `App/TopicThemeRecordsView.swift` shows each of them); no field is added.
// Foundation only, so ordering, titles, dates and paging are unit-tested.

/// How a run ended, from the history row's `result`.
public enum U3TopicRecordsOutcome: Sendable, Hashable {
    /// `result.title` from the server: the ending reached.
    case titled(String)
    /// A successful result without a title: shown as 走完了.
    case finished
    /// A result without success and without a title (a `reason`): shown as 本局结束, as the old screen did.
    case ended
    /// No result yet: the run is still open (还没走完, 接着走).
    case unfinished
}

/// A calendar day as the server wrote it (civil wall time, or epoch milliseconds turned into the phone's day).
public struct U3TopicRecordsDay: Sendable, Hashable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// `endedAt` text: `2026-12-12 18:20:00`, `2026-12-12T18:20:00`, `2026/12/12`, `2026-12-12`, or epoch milliseconds
    /// (`1765534800000`, as `PlayThemeHistoryRow` reads it). Anything else is no date.
    public static func parse(_ raw: String?, calendar: Calendar = .current) -> U3TopicRecordsDay? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        if text.allSatisfy(\.isNumber) {
            guard text.count >= 10, let millis = Double(text), millis > 0 else { return nil }
            let parts = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: millis / 1000))
            guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
            return U3TopicRecordsDay(year: year, month: month, day: day)
        }
        let head = text.prefix(10)
        let pieces = head.split(whereSeparator: { $0 == "-" || $0 == "/" || $0 == "." })
        guard pieces.count == 3, let year = Int(pieces[0]), let month = Int(pieces[1]), let day = Int(pieces[2]),
              (1000...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
        return U3TopicRecordsDay(year: year, month: month, day: day)
    }

    /// 12月12日 / Dec 12; the year is added when it is not `currentYear`.
    public func text(english: Bool, currentYear: Int) -> String {
        if english {
            let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            let name = months[max(0, min(11, month - 1))]
            return year == currentYear ? "\(name) \(day)" : "\(name) \(day), \(year)"
        }
        return year == currentYear ? "\(month)月\(day)日" : "\(year)年\(month)月\(day)日"
    }
}

/// One run of the theme (a history row).
public struct U3TopicRecordsRun: Sendable, Identifiable, Hashable {
    public let sessionID: Int
    public let scene: String?
    public let outcome: U3TopicRecordsOutcome
    public let summary: String?
    public let endedOn: U3TopicRecordsDay?
    public var id: Int { sessionID }

    public init(sessionID: Int, scene: String?, outcome: U3TopicRecordsOutcome, summary: String?, endedOn: U3TopicRecordsDay?) {
        self.sessionID = sessionID
        self.scene = U3TopicRecordsText.clean(scene)
        self.outcome = outcome
        self.summary = U3TopicRecordsText.clean(summary)
        self.endedOn = endedOn
    }

    public var isUnfinished: Bool { outcome == .unfinished }

    /// The ending's name, or nil when the server sent none (the page shows 走完了). Unfinished runs have no title.
    public var endingTitle: String? {
        if case .titled(let title) = outcome { return U3TopicRecordsText.clean(title) }
        return nil
    }
}

/// One page of history, in the server's order (newest first).
public struct U3TopicRecordsPage: Sendable {
    public let runs: [U3TopicRecordsRun]
    /// Another page may exist (the server filled the page).
    public let hasMore: Bool

    public init(runs: [U3TopicRecordsRun], hasMore: Bool) {
        self.runs = runs
        self.hasMore = hasMore
    }
}

/// The result card of one run (`GET /api/play/theme/card`).
public struct U3TopicRecordsCard: Sendable, Hashable {
    public enum ValueName: Sendable, Hashable {
        /// A name the theme gave the value (`hpName`, `luckName`).
        case server(String)
        /// 生命值 / 幸运值 / 行动次数 / 获救次数
        case hp, luck, actions, rescues
    }

    public struct Value: Sendable, Hashable {
        public let name: ValueName
        public let value: String
        public init(name: ValueName, value: String) {
            self.name = name
            self.value = value
        }
    }

    public struct Count: Sendable, Hashable {
        public let name: String
        public let quantity: Int?
        public init(name: String, quantity: Int?) {
            self.name = name
            self.quantity = quantity
        }
    }

    public struct Epilogue: Sendable, Hashable {
        public let name: String
        public let line: String?
        public init(name: String, line: String?) {
            self.name = name
            self.line = line
        }
    }

    public let title: String?
    public let summary: String?
    public let values: [Value]
    public let items: [Count]
    public let medals: [Count]
    public let epilogues: [Epilogue]
    public let exhibits: [String]
    public let knownEndings: [String]
    /// The mini-program shows 找到过的结局 only when `unlocks` is present; false → no list at all.
    public let showsDiscoveredEndings: Bool

    public init(title: String?, summary: String?, values: [Value] = [], items: [Count] = [], medals: [Count] = [],
                epilogues: [Epilogue] = [], exhibits: [String] = [], knownEndings: [String] = [], showsDiscoveredEndings: Bool = false) {
        self.title = U3TopicRecordsText.clean(title)
        self.summary = U3TopicRecordsText.clean(summary)
        self.values = values
        self.items = items
        self.medals = medals
        self.epilogues = epilogues
        self.exhibits = exhibits.compactMap { U3TopicRecordsText.clean($0) }
        self.knownEndings = knownEndings.compactMap { U3TopicRecordsText.clean($0) }
        self.showsDiscoveredEndings = showsDiscoveredEndings
    }

    /// Up to three numbers, as drawn.
    public var shownValues: [Value] { Array(values.prefix(3)) }

    /// 找到过的结局: each found ending once, in the server's order; `isThisRun` marks the one this run reached (这一次).
    /// Never says how many are left. Empty when `showsDiscoveredEndings` is false.
    public func foundEndings(thisRun: String?) -> [(title: String, isThisRun: Bool)] {
        guard showsDiscoveredEndings else { return [] }
        var seen = Set<String>()
        let mine = U3TopicRecordsText.clean(thisRun ?? title)
        return knownEndings.filter { seen.insert($0).inserted }.map { ($0, $0 == mine) }
    }
}

/// Why a read did not come back.
public enum U3TopicRecordsFailure: Error, Sendable, Equatable {
    /// 401 / no session: 登录.
    case signedOut
    /// No connection: keep what is on screen.
    case offline
    /// Anything else: 重试.
    case failed
    /// No reader in this build (release without a provider).
    case unavailable
}

/// The loaded runs of one theme, in the order the page shows them.
public struct U3TopicRecordsList: Sendable, Equatable {
    public static let pageSize = 20

    /// Server order, de-duplicated (newest first).
    private(set) var serverOrder: [U3TopicRecordsRun] = []
    /// Another page may exist.
    public private(set) var hasMore = true
    /// True once the first page arrived.
    public private(set) var started = false

    public init() {}

    /// Unfinished runs first (newest first among them), then the finished ones in the server's order.
    public var runs: [U3TopicRecordsRun] {
        serverOrder.filter(\.isUnfinished) + serverOrder.filter { !$0.isUnfinished }
    }

    public var count: Int { serverOrder.count }
    public var isEmpty: Bool { serverOrder.isEmpty }

    /// `beforeSessionId` for the next read: the last row of the server's order, not of the shown order
    /// (an unfinished run moved to the top must not move the cursor).
    public var cursor: Int? { serverOrder.last?.sessionID }
    public var canLoadMore: Bool { started && hasMore }

    public mutating func apply(_ page: U3TopicRecordsPage) {
        var seen = Set(serverOrder.map(\.sessionID))
        let fresh = page.runs.filter { $0.sessionID > 0 && seen.insert($0.sessionID).inserted }
        serverOrder += fresh
        // A page that brought nothing new ends the list, so a server that repeats itself cannot loop.
        hasMore = page.hasMore && !fresh.isEmpty
        started = true
    }

    /// 走过 3 次 / 3 runs. While more pages may exist the number is what is loaded so far, with a plus (no total on the wire).
    public func countText(english: Bool) -> String {
        let plus = hasMore ? "+" : ""
        if english { return count == 1 && !hasMore ? "1 run" : "\(count)\(plus) runs" }
        return "走过 \(count)\(plus) 次"
    }

    /// Prefetch when a row this close to the end appears.
    public func shouldPrefetch(at sessionID: Int) -> Bool {
        guard canLoadMore, let index = runs.firstIndex(where: { $0.sessionID == sessionID }) else { return false }
        return index >= runs.count - 5
    }
}

enum U3TopicRecordsText {
    /// Trimmed, non-empty, and not an oversized blob (the same 2000 limit as `PlayThemeText`).
    static func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || text.count > 2000 ? nil : text
    }
}

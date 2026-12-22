import Foundation

// r17-L16 shared contract (docs/delivery/r17/L16-contract.md): festival overlay and calendar (§1), weekly city streak (§3),
// daily city question with the spoiler-free grid (§4), and the author node funnel (§5). Parsed from the envelope `data`
// so an absent optional field stays empty; a missing required field fails the read. Server clock, Asia/Shanghai.

private func retentionText(_ value: PlayWireValue) -> String? {
    guard let text = value.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
    return text
}

private func retentionCount(_ value: PlayWireValue) -> Int {
    max(0, value.tolerantInteger ?? 0)
}

// MARK: §1 Festival calendar and overlay

public struct FestivalWindow: Equatable, Sendable {
    public let key: String
    public let name: String
    public let startAt: String
    public let endAt: String
    /// Seconds until `endAt` for the active window; nil for upcoming ones.
    public let endsInSec: Int?

    public init(key: String, name: String, startAt: String, endAt: String, endsInSec: Int? = nil) {
        self.key = key; self.name = name; self.startAt = startAt; self.endAt = endAt; self.endsInSec = endsInSec
    }

    public static func read(_ raw: PlayWireValue) -> FestivalWindow? {
        guard raw.object != nil, let key = retentionText(raw["key"]), let name = retentionText(raw["name"]) else { return nil }
        let seconds = raw["endsInSec"].tolerantInteger.flatMap { $0 >= 0 ? $0 : nil }
        return FestivalWindow(key: key, name: name, startAt: retentionText(raw["startAt"]) ?? "", endAt: retentionText(raw["endAt"]) ?? "",
                              endsInSec: seconds)
    }

    /// `[startAt, endAt)`: the first day and the last day the window covers. Nil when either bound does not parse.
    public var days: (first: Date, last: Date)? {
        guard let start = Self.instant(startAt), let end = Self.instant(endAt), end > start else { return nil }
        return (start, end.addingTimeInterval(-1))
    }

    public static func instant(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: text)
    }
}

public struct FestivalCalendar: Equatable, Sendable {
    public let now: String?
    public let active: FestivalWindow?
    public let upcoming: [FestivalWindow]
    public let xmasRetired: Bool
    public let xmasEndsAt: String?

    public init(now: String?, active: FestivalWindow?, upcoming: [FestivalWindow], xmasRetired: Bool, xmasEndsAt: String?) {
        self.now = now; self.active = active; self.upcoming = upcoming; self.xmasRetired = xmasRetired; self.xmasEndsAt = xmasEndsAt
    }

    public static func read(_ raw: PlayWireValue) -> FestivalCalendar? {
        guard raw.object != nil else { return nil }
        return FestivalCalendar(now: retentionText(raw["now"]), active: FestivalWindow.read(raw["active"]),
                                upcoming: (raw["upcoming"].array ?? []).compactMap(FestivalWindow.read),
                                xmasRetired: raw["xmasRetired"].bool == true, xmasEndsAt: retentionText(raw["xmasEndsAt"]))
    }

    /// Fail-open: Christmas entry modules stay until the server says `xmasRetired == true`. A failed or missing read keeps them.
    public static func showsChristmasEntry(_ calendar: FestivalCalendar?) -> Bool {
        calendar?.xmasRetired != true
    }
}

/// Moments the overlay narrates. Raw values are the contract's `lines` keys.
public enum FestivalMoment: String, CaseIterable, Sendable {
    case enter
    case checkinSuccess = "checkin_success"
    case finish
}

/// Overlay lines are a festival narration strip, never story text. `active == nil` means the route is not covered.
public struct FestivalOverlay: Equatable, Sendable {
    public static let maximumLineLength = 200

    public let active: FestivalWindow?
    public let lines: [FestivalMoment: [String]]

    public init(active: FestivalWindow?, lines: [FestivalMoment: [String]]) {
        self.active = active; self.lines = lines
    }

    public static func read(_ raw: PlayWireValue) -> FestivalOverlay? {
        guard raw.object != nil else { return nil }
        var lines: [FestivalMoment: [String]] = [:]
        for moment in FestivalMoment.allCases {
            let rows = (raw["lines"][moment.rawValue].array ?? []).compactMap(retentionText)
                .filter { $0.count <= maximumLineLength }
            if !rows.isEmpty { lines[moment] = rows }
        }
        return FestivalOverlay(active: FestivalWindow.read(raw["active"]), lines: lines)
    }

    public func lines(for moment: FestivalMoment) -> [String] {
        guard active != nil else { return [] }
        return lines[moment] ?? []
    }
}

// MARK: §3 Weekly city streak

public enum RetentionWeekState: String, CaseIterable, Sendable {
    case done = "DONE", frozen = "FROZEN", miss = "MISS", open = "OPEN"
}

public struct RetentionWeek: Equatable, Sendable, Identifiable {
    public let weekKey: String
    public let state: RetentionWeekState
    public var id: String { weekKey }
    public init(weekKey: String, state: RetentionWeekState) { self.weekKey = weekKey; self.state = state }
}

/// Freezes are earned only (one per four DONE weeks, at most two). There is no purchase.
public struct RetentionStreak: Equatable, Sendable {
    public static let defaultFreezeMax = 2

    public let weekKey: String
    public let current: Int
    public let best: Int
    public let freezes: Int
    public let freezeMax: Int
    public let thisWeekDone: Bool
    public let weeks: [RetentionWeek]

    public init(weekKey: String, current: Int, best: Int, freezes: Int, freezeMax: Int, thisWeekDone: Bool, weeks: [RetentionWeek]) {
        self.weekKey = weekKey; self.current = current; self.best = best; self.freezes = freezes
        self.freezeMax = freezeMax; self.thisWeekDone = thisWeekDone; self.weeks = weeks
    }

    public static func read(_ raw: PlayWireValue) -> RetentionStreak? {
        guard raw.object != nil, let current = raw["current"].tolerantInteger, current >= 0 else { return nil }
        let freezeMax = raw["freezeMax"].tolerantInteger.flatMap { $0 > 0 ? $0 : nil } ?? defaultFreezeMax
        let weeks: [RetentionWeek] = (raw["weeks"].array ?? []).compactMap { row in
            guard let key = retentionText(row["weekKey"]), let state = retentionText(row["state"]).flatMap(RetentionWeekState.init(rawValue:))
            else { return nil }
            return RetentionWeek(weekKey: key, state: state)
        }
        return RetentionStreak(weekKey: retentionText(raw["weekKey"]) ?? "", current: current, best: max(current, retentionCount(raw["best"])),
                               freezes: min(retentionCount(raw["freezes"]), freezeMax), freezeMax: freezeMax,
                               thisWeekDone: raw["thisWeekDone"].bool == true, weeks: weeks)
    }
}

// MARK: §4 Daily city question and grid

public struct DailyQuestionOption: Equatable, Sendable, Identifiable {
    public let id: String
    public let text: String
    public init(id: String, text: String) { self.id = id; self.text = text }
}

public enum DailyGridCell: String, CaseIterable, Sendable {
    case hit = "HIT", miss = "MISS", blank = "NONE"
}

/// Right / wrong only, Monday first. It never carries the question or the answer.
public struct DailyGrid: Equatable, Sendable {
    public let text: String
    public let cells: [DailyGridCell]
    public let streak: Int

    public init(text: String, cells: [DailyGridCell], streak: Int) {
        self.text = text; self.cells = cells; self.streak = streak
    }

    public static func read(_ raw: PlayWireValue) -> DailyGrid? {
        guard raw.object != nil else { return nil }
        let cells = (raw["cells"].array ?? []).map { retentionText($0).flatMap(DailyGridCell.init(rawValue:)) ?? DailyGridCell.blank }
        let text = raw["text"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty || !cells.isEmpty else { return nil }
        return DailyGrid(text: text, cells: cells, streak: retentionCount(raw["streak"]))
    }
}

public struct DailyAnswerResult: Equatable, Sendable {
    public let correct: Bool
    public let correctOptionID: String?
    /// The route the question teases. Nil when the server names none.
    public let teaseTopicID: Int?
    public let grid: DailyGrid?

    public init(correct: Bool, correctOptionID: String?, teaseTopicID: Int?, grid: DailyGrid?) {
        self.correct = correct; self.correctOptionID = correctOptionID; self.teaseTopicID = teaseTopicID; self.grid = grid
    }

    public static func read(_ raw: PlayWireValue) -> DailyAnswerResult? {
        guard raw.object != nil, let correct = raw["correct"].bool else { return nil }
        let topic = raw["teaseTopicId"].tolerantInteger.flatMap { $0 > 0 ? $0 : nil }
        return DailyAnswerResult(correct: correct, correctOptionID: retentionText(raw["correctOptionId"]), teaseTopicID: topic,
                                 grid: DailyGrid.read(raw["grid"]))
    }
}

/// The server sends no answer before the player answers; `result` stays nil until then.
public struct DailyQuestion: Equatable, Sendable {
    public let date: String
    public let no: Int
    public let city: String?
    public let prompt: String
    public let options: [DailyQuestionOption]
    public let answered: Bool
    public let result: DailyAnswerResult?

    public init(date: String, no: Int, city: String?, prompt: String, options: [DailyQuestionOption], answered: Bool, result: DailyAnswerResult?) {
        self.date = date; self.no = no; self.city = city; self.prompt = prompt; self.options = options
        self.answered = answered; self.result = result
    }

    public static func read(_ raw: PlayWireValue) -> DailyQuestion? {
        guard raw.object != nil, let date = retentionText(raw["date"]), let prompt = retentionText(raw["prompt"]) else { return nil }
        var seen = Set<String>()
        let options: [DailyQuestionOption] = (raw["options"].array ?? []).compactMap { row in
            guard let id = retentionText(row["id"]), let text = retentionText(row["text"]), seen.insert(id).inserted else { return nil }
            return DailyQuestionOption(id: id, text: text)
        }
        guard options.count >= 2 else { return nil }
        let result = DailyAnswerResult.read(raw["result"])
        return DailyQuestion(date: date, no: retentionCount(raw["no"]), city: retentionText(raw["city"]), prompt: prompt, options: options,
                             answered: raw["answered"].bool == true || result != nil, result: result)
    }

    /// Returns this question with the answer applied, so the screen moves to the result without a second read.
    public func answering(_ result: DailyAnswerResult) -> DailyQuestion {
        DailyQuestion(date: date, no: no, city: city, prompt: prompt, options: options, answered: true, result: result)
    }
}

// MARK: §5 Author node funnel

public struct AuthorFunnelNode: Equatable, Sendable, Identifiable {
    public let nodeID: Int
    public let title: String
    public let order: Int
    public let reached: Int
    public let passed: Int
    public let hintUsed: Int
    public let dropAfter: Int
    public var id: Int { nodeID }

    public init(nodeID: Int, title: String, order: Int, reached: Int, passed: Int, hintUsed: Int, dropAfter: Int) {
        self.nodeID = nodeID; self.title = title; self.order = order; self.reached = reached
        self.passed = passed; self.hintUsed = hintUsed; self.dropAfter = dropAfter
    }
}

public struct AuthorFunnel: Equatable, Sendable {
    public let topicID: Int
    public let runs: Int
    public let finished: Int
    /// Ordered by `order`, then node id.
    public let nodes: [AuthorFunnelNode]

    public init(topicID: Int, runs: Int, finished: Int, nodes: [AuthorFunnelNode]) {
        self.topicID = topicID; self.runs = runs; self.finished = finished; self.nodes = nodes
    }

    public static func read(_ raw: PlayWireValue) -> AuthorFunnel? {
        guard raw.object != nil, let topicID = raw["topicId"].tolerantInteger, topicID > 0 else { return nil }
        var seen = Set<Int>()
        let nodes: [AuthorFunnelNode] = (raw["nodes"].array ?? []).compactMap { row in
            guard let id = row["nodeId"].tolerantInteger, id > 0, seen.insert(id).inserted else { return nil }
            return AuthorFunnelNode(nodeID: id, title: retentionText(row["title"]) ?? "", order: row["order"].tolerantInteger ?? 0,
                                    reached: retentionCount(row["reached"]), passed: retentionCount(row["passed"]),
                                    hintUsed: retentionCount(row["hintUsed"]), dropAfter: retentionCount(row["dropAfter"]))
        }
        .sorted { ($0.order, $0.nodeID) < ($1.order, $1.nodeID) }
        return AuthorFunnel(topicID: topicID, runs: retentionCount(raw["runs"]), finished: retentionCount(raw["finished"]), nodes: nodes)
    }
}

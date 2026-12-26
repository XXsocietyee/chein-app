#if DEBUG
import Foundation
import CheinRoute
import CheinDesign

/// Fixture-world provider for lane L04 (`handoff/fixtures/fixture-passport-1224.json`). Debug only: reads come from the
/// fixture document, writes succeed in memory and never reach a server, Core or the disk.
@MainActor
public final class L04PassportFixtureData: L04PassportData, CheinCityStampGateData {
    private let signedIn: Bool
    private let summary: L04LiveSummary
    private let activeEvents: L04LiveActiveEvents?
    private let officialRoutes: L04LiveOfficialRoutes?
    private let history: L04LiveHistory
    private let months: [String]
    private let recaps: [String: CheinFixtureNode]
    private let anniversary: L04LiveAnniversary
    private var goals: [L04LiveGoal]
    private let periods: [L04LiveRange]
    private let ranges: [L04LiveRange]
    private let exportRows: Int
    private let exportChunk: Int
    private let exportFileName: String
    private var exportRead = 0
    private var exportPrepared = false
    private let stampEnabled: Bool
    private let ticket: L04LiveTicket?
    private var nextStampID = 9001
    private var nextGoalID = 100

    public init(_ doc: CheinFixtureNode) {
        signedIn = doc.bool("signedIn", true)

        let s = doc["summary"] ?? .null
        summary = L04LiveSummary(
            trips: s.int("trips"),
            shops: s.optInt("shops"),
            days: s.optInt("days"),
            kilometers: s["kilometers"]?.doubleValue,
            streakDays: s.optInt("streakDays"),
            level: s.optInt("level"),
            experience: s.optInt("experience")
        )

        activeEvents = doc["activeEvents"].map { L04LiveActiveEvents(title: $0.str("title"), count: $0.int("count"), cover: nil) }
        officialRoutes = doc.optInt("officialRoutes").map { L04LiveOfficialRoutes(count: $0, cover: nil) }

        let h = doc["history"] ?? .null
        let runs: [L04LiveRun] = h.list("runs").map { r in
            L04LiveRun(
                id: r.str("id"),
                zone: r.optStr("zone"),
                recordedAtMs: Int64(r.double("recordedAtMs")),
                kilometers: r["kilometers"]?.doubleValue,
                shops: r.optInt("shops"),
                duration: r.optStr("duration"),
                seconds: r.optInt("seconds"),
                medals: r.strings("medals"),
                stamps: r.int("stamps"),
                syncing: r.bool("syncing")
            )
        }
        history = L04LiveHistory(runs: runs, walkInProgress: h.bool("walkInProgress"))

        months = doc.strings("recapMonths")
        var recapNodes: [String: CheinFixtureNode] = [:]
        if let recapRoot = doc["recaps"] {
            for key in recapRoot.keys {
                if let node = recapRoot[key] { recapNodes[key] = node }
            }
        }
        recaps = recapNodes

        let a = doc["anniversary"] ?? .null
        anniversary = L04LiveAnniversary(
            month: a.int("month", 12),
            day: a.int("day", 22),
            referenceYear: a.int("referenceYear", 2026),
            items: a.list("items").map { m in
                L04LiveMemory(id: m.str("id"), topicID: m.str("topicID"), title: m.optStr("title"),
                              completedAt: m.str("completedAt"), yearsAgo: m.int("yearsAgo", 1))
            },
            nextCursor: nil
        )

        goals = doc.list("goals").map { g in
            L04LiveGoal(id: g.str("id"), routes: g.bool("routes"), target: g.int("target"), progress: g.optInt("progress"),
                        state: L04PassportFixtureData.goalState(g.str("state")), start: g.str("start"), endExclusive: g.str("endExclusive"))
        }
        periods = doc.list("goalPeriods").map { L04LiveRange(start: $0.str("start"), endExclusive: $0.str("endExclusive")) }
        ranges = doc.list("exportRanges").map { L04LiveRange(start: $0.str("start"), endExclusive: $0.str("endExclusive")) }

        let e = doc["export"] ?? .null
        exportRows = max(0, e.int("rows"))
        exportChunk = max(1, e.int("chunk", 5))
        exportFileName = e.str("fileName", "chein-roam-export-fixture.jsonl")

        stampEnabled = doc.bool("cityStampEnabled", true)
        if let t = doc["cityStampTicket"] {
            ticket = L04LiveTicket(serial: t.str("serial"), picture: t.str("picture"), caption: t.optStr("caption"), leftAt: t.optStr("leftAt"))
        } else {
            ticket = nil
        }
    }

    static func goalState(_ raw: String) -> L04LiveGoalState {
        switch raw {
        case "scheduled": return .scheduled
        case "ended": return .ended
        case "achieved", "met": return .achieved
        case "cancelled", "canceled": return .cancelled
        default: return .active
        }
    }

    // MARK: L04PassportData

    public var l04SignedIn: Bool { signedIn }

    public func l04Summary() async -> CheinLoad<L04LiveSummary> { .loaded(summary) }

    public func l04ActiveEvents() async -> CheinLoad<L04LiveActiveEvents> {
        guard let activeEvents else { return .empty }
        return .loaded(activeEvents)
    }

    public func l04OfficialRoutes() async -> CheinLoad<L04LiveOfficialRoutes> {
        guard let officialRoutes else { return .empty }
        return .loaded(officialRoutes)
    }

    public func l04History() async -> CheinLoad<L04LiveHistory> {
        history.runs.isEmpty ? .empty : .loaded(history)
    }

    public func l04RecapMonths() -> [String] { months }

    public func l04MonthlyRecap(month: String, kind: L04LiveRecapKind, beforeID: String?) async -> CheinLoad<L04LiveRecap> {
        guard let node = recaps[month] else { return .failed(message: CheinFixtureCopy.refused.zh) }
        // The fixture hands the whole month in one page, so a "load more" cursor reads nothing further.
        if beforeID != nil { return .loaded(L04LiveRecap(month: month, counts: Self.counts(node), rows: [], weeks: node.list("weeks").compactMap(\.intValue), nextBeforeID: nil)) }
        let key: String
        switch kind {
        case .routes: key = "routes"
        case .places: key = "places"
        case .stamps: key = "stamps"
        }
        let rows: [L04LiveRecapRow] = node.list(key).map { L04LiveRecapRow(id: $0.str("id"), title: $0.str("title"), day: $0.str("day")) }
        let counts = Self.counts(node)
        if counts.allSatisfy({ $0 == 0 }) && rows.isEmpty { return .empty }
        return .loaded(L04LiveRecap(month: month, counts: counts, rows: rows, weeks: node.list("weeks").compactMap(\.intValue), nextBeforeID: nil))
    }

    private static func counts(_ node: CheinFixtureNode) -> [Int] {
        let raw = node.list("counts").compactMap(\.intValue)
        return raw.count == 3 ? raw : [0, 0, 0]
    }

    public func l04Anniversary(month: Int?, day: Int?, cursor: String?) async -> CheinLoad<L04LiveAnniversary> {
        if cursor != nil { return .empty }
        let m = month ?? anniversary.month
        let d = day ?? anniversary.day
        guard m == anniversary.month, d == anniversary.day else { return .empty }
        return anniversary.items.isEmpty ? .empty : .loaded(anniversary)
    }

    public func l04Goals() async -> CheinLoad<[L04LiveGoal]> {
        goals.isEmpty ? .empty : .loaded(goals)
    }

    public func l04GoalPeriods() -> [L04LiveRange] { periods }

    public func l04CreateGoal(routes: Bool, target: Int, start: String, endExclusive: String) async -> L04LiveWrite {
        nextGoalID += 1
        let goal = L04LiveGoal(id: "fx-goal-new-\(nextGoalID)", routes: routes, target: target, progress: 0,
                               state: .active, start: start, endExclusive: endExclusive)
        goals.insert(goal, at: 0)
        return .done
    }

    public func l04CancelGoal(id: String) async -> L04LiveWrite {
        guard let index = goals.firstIndex(where: { $0.id == id }) else { return .failed(message: CheinFixtureCopy.refused.zh) }
        goals[index].state = .cancelled
        return .done
    }

    public var l04GoalPending: Bool { false }

    public func l04RetryGoal() async -> L04LiveWrite { .done }

    public func l04ExportRanges() -> [L04LiveRange] { ranges }

    public func l04PrepareExport(start: String, endExclusive: String) async -> L04LiveExportStep {
        exportRead = 0
        guard exportRows > 0 else {
            exportPrepared = false
            return .noRecords
        }
        exportPrepared = true
        return .prepared(read: 0, expected: exportRows)
    }

    public func l04ReadExport() async -> L04LiveExportStep {
        guard exportPrepared else { return .restart }
        exportRead = min(exportRows, exportRead + exportChunk)
        if exportRead < exportRows { return .prepared(read: exportRead, expected: exportRows) }
        exportPrepared = false
        // No file is written in the fixture world, so the share sheet has nothing to attach.
        return .ready(L04LiveExportFile(fileName: exportFileName, rows: exportRows, url: nil))
    }

    public var l04CityStampEnabled: Bool { stampEnabled }
    public var cityStampOpen: Bool { stampEnabled }

    public func l04CityStampCreate(jpeg: Data, caption: String) async -> L04LiveStampCreate {
        nextStampID += 1
        return .created(id: nextStampID)
    }

    public func l04CityStampExchange(stampID: Int) async -> L04LiveStampExchange {
        guard let ticket else { return .noTicket(reason: nil) }
        return .ticket(ticket)
    }

    public func l04CityStampSavePhoto(picture: String) async -> L04LiveWrite { .done }
}
#endif

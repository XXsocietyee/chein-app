import SwiftUI
import CheinDesign

struct L04Run: Identifiable {
    var id: String
    var title: CheinCopy
    var dateCard: CheinCopy
    var dateFull: CheinCopy
    var start: String
    var km: String
    var shops: Int
    var time: String
    var foot: Int
    var pct: Int
    var medals: [CheinCopy]
    var stamps: Int
    var month: CheinCopy?
}

struct L04Place: Identifiable {
    var id: String
    var name: CheinCopy
    var kind: CheinCopy
    var note: CheinCopy
    /// Prototype pin tone, mapped onto a CheinColor. p1 warning, p2 success, p3 accent.
    var tint: Color
}

enum L04Badge {
    case progress
    case done
    case off

    var color: Color {
        switch self {
        case .progress: CheinColor.warning
        case .done: CheinColor.success
        case .off: CheinColor.textTertiary
        }
    }
}

struct L04Goal: Identifiable {
    var id: String
    var progress: Int
    var target: Int
    var unit: CheinCopy
    var metric: CheinCopy
    var status: CheinCopy
    var tone: L04Badge
    var start: String
    var end: String
}

struct L04District: Identifiable {
    var id: String { name.zh }
    var name: CheinCopy
    var fraction: CGFloat
    var tier: CheinCopy
}

struct L04Riddle: Identifiable {
    var id: Int
    var tag: CheinCopy
    var text: CheinCopy
    var done: Bool
}

enum L04Data {
    static let anchor = "2026-12-11"

    static let runs: [L04Run] = [
        L04Run(id: "s1", title: L04Copy.miniLoop, dateCard: L04Copy.dec10, dateFull: L04Copy.fullDec10, start: "15:42", km: "3.2", shops: 3, time: "1:12", foot: 6, pct: 18, medals: [L04Copy.oldTownWalker], stamps: 2, month: L04Copy.monthDec),
        L04Run(id: "s2", title: L04Copy.filmPlan, dateCard: L04Copy.dec6, dateFull: L04Copy.fullDec6, start: "10:05", km: "4.6", shops: 2, time: "1:48", foot: 5, pct: 12, medals: [], stamps: 1, month: nil),
        L04Run(id: "s3", title: L04Copy.freeRoam, dateCard: L04Copy.nov29, dateFull: L04Copy.fullNov29, start: "19:20", km: "1.8", shops: 1, time: "0:41", foot: 3, pct: 6, medals: [], stamps: 0, month: L04Copy.monthNov),
        L04Run(id: "s4", title: L04Copy.oldTown, dateCard: L04Copy.nov15, dateFull: L04Copy.fullNov15, start: "14:00", km: "4.0", shops: 4, time: "1:30", foot: 7, pct: 9, medals: [L04Copy.firstRoamBadge], stamps: 1, month: nil)
    ]

    static let extraRun = L04Run(id: "s5", title: L04Copy.wukang, dateCard: L04Copy.oct30, dateFull: L04Copy.oct30, start: "", km: "2.4", shops: 2, time: "0:58", foot: 0, pct: 0, medals: [], stamps: 1, month: L04Copy.monthOct)

    /// A history card can carry a timestamp that is not in the session list.
    /// The record page then shows the first session, matching `sessions.find(ts) || sessions[0]`.
    static func run(_ id: String) -> L04Run {
        runs.first { $0.id == id } ?? runs[0]
    }

    static let places: [L04Place] = [
        L04Place(id: "p1", name: L04Copy.riverside, kind: L04Copy.coffee, note: L04Copy.baseInteract, tint: CheinColor.warning),
        L04Place(id: "p2", name: L04Copy.rockbund, kind: L04Copy.landmark, note: L04Copy.officialStop, tint: CheinColor.success),
        L04Place(id: "p3", name: L04Copy.oldGate, kind: L04Copy.placeKind, note: L04Copy.fortuneSwap, tint: CheinColor.accent)
    ]

    /// The footprint card reused from the live recap. It is not the selected history row.
    static let cardKm = "3.2"
    static let cardExplore = "18%"
    static let cardReached = "4"

    static let goals: [L04Goal] = [
        L04Goal(id: "g1", progress: 2, target: 5, unit: L04Copy.routeUnit, metric: L04Copy.distinctRoutes, status: L04Copy.inProgress, tone: .progress, start: "2026-10-15", end: "2026-11-01"),
        L04Goal(id: "g2", progress: 3, target: 3, unit: L04Copy.exploreDays, metric: L04Copy.daysExplored, status: L04Copy.completed, tone: .done, start: "2026-11-01", end: "2026-11-08")
    ]

    static let districts: [L04District] = [
        L04District(name: L04Copy.huangpu, fraction: 0.42, tier: L04Copy.regular),
        L04District(name: L04Copy.jingan, fraction: 0.18, tier: L04Copy.passed),
        L04District(name: L04Copy.xuhui, fraction: 0.07, tier: L04Copy.firstSight),
        L04District(name: L04Copy.hongkou, fraction: 0.02, tier: L04Copy.notYet)
    ]

    static let riddles: [L04Riddle] = [
        L04Riddle(id: 0, tag: L04Copy.one, text: L04Copy.riddle1, done: true),
        L04Riddle(id: 1, tag: L04Copy.two, text: L04Copy.riddle2, done: false),
        L04Riddle(id: 2, tag: L04Copy.three, text: L04Copy.riddle3, done: false)
    ]

    /// December weeks by kind: routes, first places, city fortunes. From the prototype MONTHS table.
    static let decemberWeeks: [[Int]] = [
        [1, 0, 1],
        [2, 1, 0],
        [0, 2, 1],
        [2, 1, 0]
    ]
    static let novemberWeeks: [[Int]] = [
        [1, 1, 0],
        [0, 0, 1],
        [2, 1, 0],
        [0, 0, 0]
    ]
    static let countsDecember = [5, 4, 2]
    static let countsNovember = [3, 2, 1]

    static let goalPeriods: [(CheinCopy, String, String)] = [
        (L04Copy.thisWeek, "2026-12-11", "2026-12-14"),
        (L04Copy.thisMonth, "2026-12-11", "2026-12-31"),
        (L04Copy.thirtyDays, "2026-12-11", "2027-01-10")
    ]

    static let exportRanges: [(CheinCopy, String, String)] = [
        (L04Copy.last30, "2026-11-12", "2026-12-12"),
        (L04Copy.thisYear, "2026-01-01", "2026-12-12"),
        (L04Copy.lastYear, "2025-12-11", "2026-12-12")
    ]
}

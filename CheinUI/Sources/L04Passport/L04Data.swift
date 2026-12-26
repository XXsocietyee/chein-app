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
    var route: String
    var syncing = false
}

struct L04Place: Identifiable {
    var id: String
    var name: CheinCopy
    var kind: CheinCopy
    var note: CheinCopy
    /// Prototype pin tone, mapped onto a CheinColor. p1 warning, p2 success, p3 accent.
    var tint: Color
    var at: CGPoint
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
    /// False when the server sent no progress: the figure shows 「—」, never an invented 0.
    var progressKnown: Bool = true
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
        L04Run(id: "s1", title: L04Copy.miniLoop, dateCard: L04Copy.dec10, dateFull: L04Copy.fullDec10, start: "15:42", km: "3.2", shops: 3, time: "1:12", foot: 6, pct: 18, medals: [L04Copy.oldTownWalker], stamps: 2, month: L04Copy.monthDec, route: "live"),
        L04Run(id: "s2", title: L04Copy.filmPlan, dateCard: L04Copy.dec6, dateFull: L04Copy.fullDec6, start: "10:05", km: "4.6", shops: 2, time: "1:48", foot: 5, pct: 12, medals: [], stamps: 1, month: nil, route: "c"),
        L04Run(id: "s3", title: L04Copy.freeRoam, dateCard: L04Copy.nov29, dateFull: L04Copy.fullNov29, start: "19:20", km: "1.8", shops: 1, time: "0:41", foot: 3, pct: 6, medals: [], stamps: 0, month: L04Copy.monthNov, route: "a"),
        L04Run(id: "s4", title: L04Copy.oldTown, dateCard: L04Copy.nov15, dateFull: L04Copy.fullNov15, start: "14:00", km: "4.0", shops: 4, time: "1:30", foot: 7, pct: 9, medals: [L04Copy.firstRoamBadge], stamps: 1, month: nil, route: "b")
    ]

    static let extraRun = L04Run(id: "s5", title: L04Copy.wukang, dateCard: L04Copy.oct30, dateFull: L04Copy.oct30, start: "", km: "2.4", shops: 2, time: "0:58", foot: 0, pct: 0, medals: [], stamps: 1, month: L04Copy.monthOct, route: "d")

    /// A history card can carry a timestamp that is not in the session list.
    /// The record page then shows the first session, matching `sessions.find(ts) || sessions[0]`.
    static func run(_ id: String?) -> L04Run {
        runs.first { $0.id == id } ?? runs[0]
    }

    static let places: [L04Place] = [
        L04Place(id: "p1", name: L04Copy.riverside, kind: L04Copy.coffee, note: L04Copy.baseInteract, tint: CheinColor.warning, at: L04City.point(5, 2)),
        L04Place(id: "p2", name: L04Copy.rockbund, kind: L04Copy.landmark, note: L04Copy.officialStop, tint: CheinColor.success, at: L04City.point(4, 3)),
        L04Place(id: "p3", name: L04Copy.oldGate, kind: L04Copy.placeKind, note: L04Copy.fortuneSwap, tint: CheinColor.accent, at: L04City.point(3, 2))
    ]

    // The code page accepts all six POIs. Replay pins stay limited to p1–p3.
    static func codeTitle(_ id: String) -> CheinCopy {
        switch id {
        case "p4": L04Copy.c("巷口豆浆", "Soy milk at the alley entrance")
        case "p5": L04Copy.c("苏州河书店", "Suzhou Creek Bookstore")
        case "p6": L04Copy.c("弄堂照相馆", "Alley Photo Studio")
        default: places.first(where: { $0.id == id })?.name ?? L04Copy.riverside
        }
    }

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
        (L04Copy.thisMonth, "2026-12-11", "2027-01-01"),
        (L04Copy.thirtyDays, "2026-12-11", "2027-01-10")
    ]

    static let exportRanges: [(CheinCopy, String, String)] = [
        (L04Copy.last30, "2026-11-12", "2026-12-12"),
        (L04Copy.thisYear, "2026-01-01", "2026-12-12"),
        (L04Copy.lastYear, "2025-12-11", "2026-12-12")
    ]
}

enum L04MapScene: Equatable {
    case overview
    case card(String)
    case record(String)
    case share
}

/// City board from the prototype map: a 4×6 district grid, the river, and the saved routes.
enum L04City {
    static let historyBox = CGRect(x: 0, y: 160, width: 400, height: 520)
    static let cardBox = CGRect(x: 20, y: 200, width: 360, height: 360)
    static let recordBox = CGRect(x: 20, y: 200, width: 360, height: 420)
    static let shareBox = CGRect(x: 40, y: 220, width: 320, height: 470)

    static func point(_ row: Int, _ column: Int) -> CGPoint { grid[row][column] }

    static let grid: [[CGPoint]] = [
        [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 200, y: 0), CGPoint(x: 300, y: 0), CGPoint(x: 400, y: 0)],
        [CGPoint(x: 0, y: 133), CGPoint(x: 104, y: 126), CGPoint(x: 185, y: 117), CGPoint(x: 315, y: 153), CGPoint(x: 400, y: 133)],
        [CGPoint(x: 0, y: 267), CGPoint(x: 102, y: 283), CGPoint(x: 182, y: 274), CGPoint(x: 313, y: 264), CGPoint(x: 400, y: 267)],
        [CGPoint(x: 0, y: 400), CGPoint(x: 100, y: 395), CGPoint(x: 180, y: 386), CGPoint(x: 311, y: 422), CGPoint(x: 400, y: 400)],
        [CGPoint(x: 0, y: 533), CGPoint(x: 98, y: 553), CGPoint(x: 178, y: 543), CGPoint(x: 309, y: 533), CGPoint(x: 400, y: 533)],
        [CGPoint(x: 0, y: 667), CGPoint(x: 96, y: 664), CGPoint(x: 176, y: 655), CGPoint(x: 307, y: 645), CGPoint(x: 400, y: 667)],
        [CGPoint(x: 0, y: 800), CGPoint(x: 100, y: 800), CGPoint(x: 200, y: 800), CGPoint(x: 300, y: 800), CGPoint(x: 400, y: 800)]
    ]

    static let routeStops: [String: [(Int, Int)]] = [
        "live": [(5, 1), (5, 2), (4, 2), (4, 3), (3, 3), (3, 2), (2, 2), (2, 1), (3, 1)],
        "a": [(4, 1), (4, 2), (3, 2), (3, 3), (2, 3)],
        "b": [(2, 2), (2, 3), (3, 3), (4, 3), (4, 2)],
        "c": [(5, 2), (4, 2), (4, 1), (3, 1), (3, 2), (2, 2)],
        "d": [(3, 1), (3, 2), (4, 2)]
    ]

    static let lit: [String: Set<Int>] = [
        "live": [9, 10, 13, 14, 15, 18, 19, 21, 22],
        "a": [11, 14, 15, 17, 18],
        "b": [10, 11, 15, 18, 19],
        "c": [10, 13, 14, 17, 18, 22],
        "d": [13, 14, 18],
        "overview": [9, 10, 11, 13, 14, 15, 17, 18, 19, 21, 22]
    ]

    static func route(_ key: String) -> [CGPoint] {
        (routeStops[key] ?? []).map { grid[$0.0][$0.1] }
    }

    static func district(_ index: Int) -> [CGPoint] {
        let row = index / 4
        let column = index % 4
        return [grid[row][column], grid[row][column + 1], grid[row + 1][column + 1], grid[row + 1][column]]
    }

    static func center(_ index: Int) -> CGPoint {
        let corners = district(index)
        let x = corners.reduce(CGFloat(0)) { $0 + $1.x } / CGFloat(corners.count)
        let y = corners.reduce(CGFloat(0)) { $0 + $1.y } / CGFloat(corners.count)
        return CGPoint(x: x, y: y)
    }

    /// The map fills its card, like `preserveAspectRatio="xMidYMid slice"`.
    static func scale(box: CGRect, size: CGSize) -> CGFloat {
        max(size.width / box.width, size.height / box.height)
    }

    static func project(_ point: CGPoint, box: CGRect, size: CGSize) -> CGPoint {
        let scale = scale(box: box, size: size)
        return CGPoint(x: size.width / 2 + (point.x - box.midX) * scale, y: size.height / 2 + (point.y - box.midY) * scale)
    }

    /// Lets a canvas draw in map units.
    static func fit(_ context: inout GraphicsContext, box: CGRect, size: CGSize) {
        let scale = scale(box: box, size: size)
        context.translateBy(x: size.width / 2, y: size.height / 2)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.midX, y: -box.midY)
    }

    static func walked(_ points: [CGPoint], fraction: CGFloat) -> [CGPoint] {
        guard points.count > 1 else { return points }
        let fraction = min(1, max(0, fraction))
        if fraction >= 1 { return points }
        var total = CGFloat(0)
        for index in 1..<points.count {
            total += hypot(points[index].x - points[index - 1].x, points[index].y - points[index - 1].y)
        }
        var remain = total * fraction
        var prefix = [points[0]]
        for index in 1..<points.count {
            let start = points[index - 1]
            let end = points[index]
            let length = hypot(end.x - start.x, end.y - start.y)
            if remain <= length {
                let step = length == 0 ? 0 : remain / length
                prefix.append(CGPoint(x: start.x + (end.x - start.x) * step, y: start.y + (end.y - start.y) * step))
                return prefix
            }
            remain -= length
            prefix.append(end)
        }
        return prefix
    }
}

/// One seal of the passport's seal book: the glyph carved for a place, and its 据点 when it has one.
struct L04BookPlace: Identifiable {
    var id: String { glyph }
    var glyph: String
    var name: CheinCopy
    var poi: String?
}

extension L04Data {
    /// owner-1219f R4 `BOOK`: places stamped in Shanghai (catalog harness only; live hides the book, no server feed yet).
    static let book: [L04BookPlace] = [
        L04BookPlace(glyph: "源", name: L04Copy.c("外滩源", "Rockbund"), poi: "p2"),
        L04BookPlace(glyph: "邮", name: L04Copy.c("邮政大楼", "Post Office Building")),
        L04BookPlace(glyph: "湾", name: L04Copy.c("苏河湾", "Suhe Bay")),
        L04BookPlace(glyph: "渡", name: L04Copy.c("外白渡桥", "Waibaidu Bridge")),
        L04BookPlace(glyph: "仓", name: L04Copy.c("四行仓库", "Sihang Warehouse")),
        L04BookPlace(glyph: "园", name: L04Copy.c("豫园", "Yu Garden")),
        L04BookPlace(glyph: "庙", name: L04Copy.c("城隍庙", "City God Temple")),
        L04BookPlace(glyph: "书", name: L04Copy.c("苏州河书店", "Suzhou Creek Bookshop"), poi: "p5"),
        L04BookPlace(glyph: "门", name: L04Copy.c("老门柱", "Old gatepost"), poi: "p3"),
        L04BookPlace(glyph: "楼", name: L04Copy.c("和平饭店", "Peace Hotel")),
        L04BookPlace(glyph: "乍", name: L04Copy.c("乍浦路桥", "Zhapu Road Bridge")),
        L04BookPlace(glyph: "香", name: L04Copy.c("香港路", "Hong Kong Road"))
    ]
    static let bookEarned = 7
    static let bookNextDistance = "1.2 km"
    /// R4 `PLACE_G`: the seal glyph of each replay place.
    static func placeGlyph(_ id: String, name: String) -> String {
        switch id {
        case "p1": "咖"
        case "p2": "源"
        case "p3": "门"
        case "p4": "豆"
        case "p5": "书"
        case "p6": "照"
        default: String(name.prefix(1))
        }
    }
}

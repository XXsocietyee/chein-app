import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif
#if canImport(ActivityKit) && canImport(AppIntents) && os(iOS)
import AppIntents
#endif

/// City Monopoly island (cloud-1205 monopoly-island): navigation, guided steps, tips and alerts of City Monopoly in the
/// Dynamic Island / Live Activity, ported from the owner-approved prototype v26 (`design/prototypes/city-monopoly/src/mono17.js`).
/// Compiled into the app and the `QuestifyLiveActivity` extension (`tools/generate_project.py` shares this file), like
/// `QuestLiveActivityContent`. Foundation / ActivityKit / AppIntents only. Display values only: no account, token or server id,
/// and no coordinate — the route is already projected into the mini map's own 0…1 box by the app (`CityIslandMapGeometry`).
/// City Monopoly only; the Mist fog game never writes here.

/// What the island is showing. Priority (prototype `islMode`): alerts, then guided steps, then navigation, then passing tips.
public enum CityIslandMode: String, Codable, Hashable, Sendable {
    case alert, guide, nav, tip

    /// `islMode()`: the highest-priority mode among what is live, or nil (no island).
    public static func resolve(alert: Bool, guide: Bool, navigating: Bool, tip: Bool) -> CityIslandMode? {
        if alert { return .alert }
        if guide { return .guide }
        if navigating { return .nav }
        if tip { return .tip }
        return nil
    }
}

/// Store type of the destination (prototype `CAT`), with the chance square. Colours are the prototype's hex values.
public enum CityIslandShopType: String, Codable, Hashable, Sendable, CaseIterable {
    case restaurant, cafe, bakery, bar, bookstore, shop, landmark, park, lane, chance

    /// `catC`: the type colour (`#8E8E93` is the prototype's fallback for an unknown type, see `CityIslandStyle.unknownHex`).
    public var hex: UInt32 {
        switch self {
        case .restaurant: return 0xFF9F0A
        case .cafe: return 0xAC8E68
        case .bakery: return 0xFF8FA3
        case .bar: return 0xBF5AF2
        case .bookstore: return 0x0A84FF
        case .shop: return 0x64D2FF
        case .landmark: return 0x5E5CE6
        case .park: return 0x30D158
        case .lane: return 0xFF453A
        case .chance: return 0xFFD60A
        }
    }

    /// Widget / app catalog key of the type name (`餐厅`, `机会格` …).
    public var labelKey: String { "cityIsland.type.\(rawValue)" }

    /// The prototype's Chinese category names, for sources that still carry them.
    public init?(prototypeName: String) {
        switch prototypeName {
        case "餐厅": self = .restaurant
        case "咖啡": self = .cafe
        case "烘焙": self = .bakery
        case "酒吧": self = .bar
        case "书店": self = .bookstore
        case "小店": self = .shop
        case "地标": self = .landmark
        case "公园": self = .park
        case "里弄": self = .lane
        case "机会格": self = .chance
        default: return nil
        }
    }
}

/// Who holds the destination (the footer line of the expanded island).
public enum CityIslandOwner: String, Codable, Hashable, Sendable {
    /// Another player: "<name>的店 · 到了打卡付 N 城币".
    case other
    /// The viewer: "你的店 · 回去看看，顺便保住它".
    case mine
    /// Nobody (prototype `house`): "无人持有 · 到了可以圈下".
    case house
}

public enum CityIslandStyle {
    /// `catC` fallback.
    public static let unknownHex: UInt32 = 0x8E8E93
    /// Alert / avatar fallback disc (`#3A3A3C`).
    public static let neutralHex: UInt32 = 0x3A3A3C
    /// Guided steps and tips: the yellow bulb dot.
    public static let guideHex: UInt32 = 0xFFD60A

    /// The prototype's demo players (`PEOPLE`: 小周 / Mika), used by the app's debug demo of the island.
    public static let demoZhouHex: UInt32 = 0xF97316
    public static let demoMikaHex: UInt32 = 0x14B8A6

    /// `catInk`: black ink on light colours (luma > 0.62), white otherwise.
    public static func inkIsDark(_ hex: UInt32) -> Bool {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255 > 0.62
    }
}

/// A point in the mini map's 0…1 box (x right, y down). The box has the prototype's 353 × 116 aspect.
public struct CityIslandPoint: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

/// Navigation to one shop (prototype `G.route` + `islandTick`).
public struct CityIslandNav: Codable, Hashable, Sendable {
    public var shopName: String
    public var type: CityIslandShopType?
    public var owner: CityIslandOwner
    /// Holder's display name (`other` only).
    public var ownerName: String?
    /// One-character avatar mark and its disc colour (prototype `avatar()` draws the person's initial on their colour).
    public var ownerMark: String?
    public var ownerHex: UInt32?
    /// `visitPrice` in 城币 for another player's shop; nil hides the amount (never a fake zero).
    public var visitPrice: Int?
    /// Distance left in metres; nil while unknown (shows a dash).
    public var distanceMeters: Int?
    /// Distance when the route started (`navTotal = max(40, dm(s))`).
    public var totalMeters: Int
    /// 开始走 was pressed (prototype `G.walk`).
    public var walking: Bool
    /// The route in the map box, at most `CityIslandMapGeometry.maxPoints` points, start first.
    public var route: [CityIslandPoint]
    /// Index of the route point nearest the player: the walked part is `route[0...walkedIndex]` + `me`.
    public var walkedIndex: Int
    public var me: CityIslandPoint?
    public var destination: CityIslandPoint?

    public init(shopName: String, type: CityIslandShopType?, owner: CityIslandOwner, ownerName: String? = nil,
                ownerMark: String? = nil, ownerHex: UInt32? = nil, visitPrice: Int? = nil, distanceMeters: Int?,
                totalMeters: Int, walking: Bool = false, route: [CityIslandPoint] = [], walkedIndex: Int = 0,
                me: CityIslandPoint? = nil, destination: CityIslandPoint? = nil) {
        self.shopName = shopName; self.type = type; self.owner = owner; self.ownerName = ownerName
        self.ownerMark = ownerMark; self.ownerHex = ownerHex; self.visitPrice = visitPrice
        self.distanceMeters = distanceMeters; self.totalMeters = max(CityIslandNav.arrivalMeters, totalMeters)
        self.walking = walking; self.route = route; self.walkedIndex = walkedIndex; self.me = me; self.destination = destination
    }

    /// Prototype `AT`: within 40 m you are at the door (打卡 range).
    public static let arrivalMeters = 40
    /// Prototype `walkMin`: 80 m a minute.
    public static let metersPerMinute = 80.0

    public var hex: UInt32 { type?.hex ?? CityIslandStyle.unknownHex }
    public var isChance: Bool { type == .chance }
    /// `near = d <= AT`. Unknown distance is never "arrived".
    public var arrived: Bool { (distanceMeters ?? .max) <= Self.arrivalMeters }
    /// `walkMin(d) = max(1, round(d / 80))`; nil while the distance is unknown.
    public var minutes: Int? {
        guard let distanceMeters, distanceMeters >= 0 else { return nil }
        return max(1, Int((Double(distanceMeters) / Self.metersPerMinute).rounded()))
    }
    /// The two split-flap digits (`padStart(2, "0")`, capped at 99). "--" while unknown.
    public var flapDigits: String {
        guard let minutes else { return "--" }
        let capped = min(99, minutes)
        return capped < 10 ? "0\(capped)" : "\(capped)"
    }
    /// `p = clamp(1 - d / navTotal, 0, 1)`; 0 while unknown.
    public var progress: Double {
        guard let distanceMeters else { return 0 }
        return min(1, max(0, 1 - Double(distanceMeters) / Double(max(1, totalMeters))))
    }
    /// Fill of progress segment `index` (0…2): `clamp(p * 3 - i, 0, 1)`.
    public func segmentFill(_ index: Int) -> Double { min(1, max(0, progress * 3 - Double(index))) }
}

/// A guided step (`coachStep`, compact "引导 1/3") or a passing tip (`tipOnce`, compact "提示").
/// Text is already localized by the app (it carries shop and player names).
public struct CityIslandGuide: Codable, Hashable, Sendable {
    /// "1/3" for a guided step; nil for a tip.
    public var step: String?
    public var title: String
    public var subtitle: String?
    /// The step's primary button (`带我过去` / `知道了`), nil when the step has none.
    public var primary: CityIslandGuideButton?
    public init(step: String?, title: String, subtitle: String? = nil, primary: CityIslandGuideButton? = nil) {
        self.step = step; self.title = title; self.subtitle = subtitle; self.primary = primary
    }
}

public enum CityIslandGuideButton: String, Codable, Hashable, Sendable {
    /// 带我过去 (step 1/3): starts navigation to the step's shop.
    case takeMe
    /// 知道了 (step 3/3).
    case gotIt
}

/// Someone checked in at your shop, an attack, a set completed … (prototype `banner(icon, title, sub, amt, col)`).
public struct CityIslandAlert: Codable, Hashable, Sendable {
    /// Bumped per alert so two identical alerts still read as new.
    public var id: Int
    public var title: String
    public var subtitle: String?
    /// "+7", "×2"; nil shows 新消息 in the compact island.
    public var amount: String?
    public var hex: UInt32?
    /// Icon: a person's initial on `hex`, else an SF Symbol name.
    public var mark: String?
    public var symbol: String?
    public init(id: Int, title: String, subtitle: String? = nil, amount: String? = nil, hex: UInt32? = nil,
                mark: String? = nil, symbol: String? = nil) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.amount = amount
        self.hex = hex; self.mark = mark; self.symbol = symbol
    }
    /// Prototype `until: now + 3600`.
    public static let lifetime: TimeInterval = 3.6
}

/// ActivityKit `ContentState`. Only the winning mode's payload is drawn; `nav` stays filled under an alert or a step so the
/// island can fall back without a gap. Well under the 4 KB ActivityKit payload limit (route ≤ 24 points).
public struct CityIslandContent: Codable, Hashable, Sendable {
    public var mode: CityIslandMode
    public var nav: CityIslandNav?
    public var guide: CityIslandGuide?
    public var alert: CityIslandAlert?
    public init(mode: CityIslandMode, nav: CityIslandNav? = nil, guide: CityIslandGuide? = nil, alert: CityIslandAlert? = nil) {
        self.mode = mode; self.nav = nav; self.guide = guide; self.alert = alert
    }

    /// Whether an ActivityKit update is worth sending: a different mode or payload, ignoring map-only jitter below
    /// `CityIslandThrottle.distanceStep` metres.
    public func showsSame(as other: CityIslandContent?) -> Bool {
        guard let other, mode == other.mode, guide == other.guide, alert == other.alert else { return false }
        switch (nav, other.nav) {
        case (nil, nil): return true
        case let (a?, b?):
            guard a.shopName == b.shopName, a.type == b.type, a.owner == b.owner, a.ownerName == b.ownerName,
                  a.visitPrice == b.visitPrice, a.walking == b.walking, a.arrived == b.arrived,
                  a.minutes == b.minutes, a.walkedIndex == b.walkedIndex else { return false }
            return CityIslandText.distance(a.distanceMeters) == CityIslandText.distance(b.distanceMeters)
        default: return false
        }
    }
}

/// Update pacing. ActivityKit throttles frequent local updates (and the system island redraws at most about once a second),
/// so the app sends one when something visible changes, and distance-only changes at most every `minInterval` seconds.
public enum CityIslandThrottle {
    public static let minInterval: TimeInterval = 5
    public static let distanceStep = 10
    /// Prototype: a new route opens the island for 5.2 s; a tip closes after 7 s.
    public static let navOpenSeconds: TimeInterval = 5.2
    public static let tipLifetime: TimeInterval = 7
}

/// Plain text that is not localized by a catalog (numbers and units in the prototype's own format).
public enum CityIslandText {
    /// Prototype `fmtD`: under 1 km rounded to 5 m (never "0 m"), from 1 km one decimal. Nil shows a dash.
    public static func distance(_ meters: Int?) -> String {
        guard let meters, meters >= 0 else { return "—" }
        if meters < 1000 {
            let rounded = Int((Double(meters) / 5).rounded()) * 5
            return "\(rounded == 0 ? 5 : rounded) m"
        }
        let tenths = Int((Double(meters) / 100).rounded())
        return "\(tenths / 10).\(tenths % 10) km"
    }
}

/// Projects a walking route into the mini map's box (prototype `islandMap`: fit the route, the player and the shop with
/// 45 pt side and 22 pt top/bottom margins of a 353 × 116 box, min span 60 × 40 m) and thins it to `maxPoints`.
/// Inputs are local metres east / south of any origin, so this file stays free of coordinates.
public enum CityIslandMapGeometry {
    public static let width = 353.0
    public static let height = 116.0
    public static let maxPoints = 24

    public struct Projection: Hashable, Sendable {
        public let route: [CityIslandPoint]
        public let me: CityIslandPoint?
        public let destination: CityIslandPoint?
        public let walkedIndex: Int
    }

    /// `path`, `me` and `shop` in metres (x east, y south). Returns 0…1 points.
    public static func project(path: [(x: Double, y: Double)], me: (x: Double, y: Double)?,
                               shop: (x: Double, y: Double)) -> Projection {
        let all = path + [shop] + (me.map { [$0] } ?? [])
        let xs = all.map { $0.x }, ys = all.map { $0.y }
        let x0 = xs.min() ?? 0, x1 = xs.max() ?? 0
        let y0 = ys.min() ?? 0, y1 = ys.max() ?? 0
        let k = min((width - 90) / max(60, x1 - x0), (height - 44) / max(40, y1 - y0))
        let cx = (x0 + x1) / 2, cy = (y0 + y1) / 2
        func box(_ p: (x: Double, y: Double)) -> CityIslandPoint {
            CityIslandPoint(x: (width / 2 + (p.x - cx) * k) / width, y: (height / 2 + 4 + (p.y - cy) * k) / height)
        }
        // Nearest route point to the player (`bi`), on the full path, then carried onto the thinned one.
        var nearest = 0
        if let me {
            var best = Double.greatestFiniteMagnitude
            for (i, p) in path.enumerated() {
                let d = hypot(p.x - me.x, p.y - me.y)
                if d < best { best = d; nearest = i }
            }
        }
        let keep = thinnedIndices(count: path.count)
        let walked = keep.lastIndex(where: { $0 <= nearest }) ?? 0
        return Projection(route: keep.map { box(path[$0]) }, me: me.map(box), destination: box(shop), walkedIndex: walked)
    }

    /// Evenly spaced indices that always keep the first and last point.
    public static func thinnedIndices(count: Int) -> [Int] {
        guard count > maxPoints else { return Array(0..<count) }
        let step = Double(count - 1) / Double(maxPoints - 1)
        var result: [Int] = []
        for i in 0..<maxPoints {
            let index = Int((Double(i) * step).rounded())
            if result.last != index { result.append(index) }
        }
        if result.last != count - 1 { result.append(count - 1) }
        return result
    }
}

/// What an island button asks the app to do. Each re-enters the same code path as the in-app control.
public enum CityIslandAction: String, Codable, Hashable, Sendable {
    /// 结束导航 (prototype `route-x`).
    case endRoute
    /// 开始走 (prototype `route-go`).
    case startWalk
    /// 带我过去 on guided step 1/3 (`coach-walk`).
    case guideTakeMe
    /// 知道了 / 跳过 / the tip's close (`coach-done`).
    case guideDone
}

/// Hands island actions to the app. The app (`CityIslandModel`) installs `handler`; the widget extension never does.
@MainActor public enum CityIslandActionRouter {
    public static var handler: ((CityIslandAction) -> Bool)?

    @discardableResult
    public static func route(_ action: CityIslandAction) -> Bool { handler?(action) ?? false }
}

#if canImport(ActivityKit) && os(iOS)
/// Static attributes: one activity per City Monopoly session; every mode is content state.
public struct CityIslandActivityAttributes: ActivityAttributes {
    public typealias ContentState = CityIslandContent
    /// The prototype's game name is never shown; this only tells a relaunch which activities are City Monopoly's.
    public let game: String
    public init(game: String = "cityMonopoly") { self.game = game }
}
#endif

#if canImport(ActivityKit) && canImport(AppIntents) && os(iOS)
/// 结束导航 / 开始走 / guided-step buttons on the Dynamic Island and Lock Screen. A `LiveActivityIntent` runs in the app's
/// process without bringing it forward; with no handler (app not running) the island ends its own route locally.
public struct CityIslandActionIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "cityIsland.intent.action"
    public static var description = IntentDescription("cityIsland.intent.action.description")
    public static var isDiscoverable: Bool = false
    @Parameter(title: "cityIsland.intent.kind") public var action: String

    public init() {}
    public init(_ action: CityIslandAction) { self.action = action.rawValue }

    @MainActor public func perform() async throws -> some IntentResult {
        guard let target = CityIslandAction(rawValue: action) else { return .result() }
        if CityIslandActionRouter.route(target) { return .result() }
        if target == .endRoute {
            for activity in Activity<CityIslandActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        return .result()
    }
}
#endif

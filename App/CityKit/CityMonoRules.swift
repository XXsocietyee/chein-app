import SwiftUI
import CoreLocation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// City Monopoly game screen: the fixed rules of the owner-approved prototype (chengyin
// `design/mist-monopoly-prototypes`, city-monopoly-plan.md §2 and layers mono4…mono17). Numbers and Chinese copy are
// ported verbatim; nothing here is a reinterpretation. City Monopoly is app only and has no fog layer: nothing in this
// file reads or writes the Mist (迷雾) game.
//
// LOCAL MODEL markers: every value the backend does not send yet is computed or stored here and marked
// `LOCAL MODEL` so the PR can list it (store type, reputation, regulars, deeds, today's route, friends, visitors,
// invites, softer loss, attack pacing).

// MARK: - Store type (colour means store type only)

/// LOCAL MODEL: the server has no shop category yet. A place's type comes from its tier with the prototype's tier
/// table (`TIER`: 小店 = T1; 咖啡/酒吧/书店/烘焙/餐厅 = T2; 公园/里弄 = T3; 地标 = T4) and, inside a tier, a stable hash of
/// the place id. Replace `resolve` with the server field when it exists.
enum CityMonoType: String, CaseIterable, Codable, Sendable {
    case restaurant, coffee, bakery, bar, books, shop, landmark, park, lane

    func name(chinese: Bool) -> String {
        switch self {
        case .restaurant: return chinese ? "餐厅" : "Restaurant"
        case .coffee: return chinese ? "咖啡" : "Coffee"
        case .bakery: return chinese ? "烘焙" : "Bakery"
        case .bar: return chinese ? "酒吧" : "Bar"
        case .books: return chinese ? "书店" : "Books"
        case .shop: return chinese ? "小店" : "Shop"
        case .landmark: return chinese ? "地标" : "Landmark"
        case .park: return chinese ? "公园" : "Park"
        case .lane: return chinese ? "里弄" : "Lane"
        }
    }

    var color: Color { CYCityPalette.monoType(rawValue) }
    var ink: Color { CYCityPalette.monoInk(rawValue) }
    /// The type glyph next to the colour (Differentiate Without Color). Stand-in until the custom set (PR: art).
    var symbol: String {
        switch self {
        case .restaurant: return "fork.knife"
        case .coffee: return "cup.and.saucer.fill"
        case .bakery: return "birthday.cake.fill"
        case .bar: return "wineglass.fill"
        case .books: return "book.fill"
        case .shop: return "bag.fill"
        case .landmark: return "building.columns.fill"
        case .park: return "tree.fill"
        case .lane: return "house.fill"
        }
    }
    /// The prototype's `TIER` table (1…4).
    var tier: Int {
        switch self {
        case .shop: return 1
        case .coffee, .bar, .books, .bakery, .restaurant: return 2
        case .park, .lane: return 3
        case .landmark: return 4
        }
    }

    static func resolve(_ place: CityPlace) -> CityMonoType {
        let hash = CityMonoRules.stableHash(place.id)
        let tierTwo: [CityMonoType] = [.restaurant, .coffee, .bakery, .bar, .books]
        let tierThree: [CityMonoType] = [.park, .lane]
        switch place.tier {
        case .t1?: return .shop
        case .t2?: return tierTwo[hash % tierTwo.count]
        case .t3?: return tierThree[hash % tierThree.count]
        case .t4?: return .landmark
        case nil: return allCases[hash % allCases.count]
        }
    }
}

// MARK: - Rules (plan §2.4, mono11, mono12)

enum CityMonoRules {
    /// Check-in range, metres (`AT`).
    static let checkinRange: Double = 40
    /// Claim price and base rent by tier (`PRICE`, `BASE`), index 1…4.
    static let price: [Int64] = [0, 60, 120, 240, 400]
    static let baseRent: [Int64] = [0, 3, 5, 8, 12]
    /// Level multiplier 插旗, 前哨, 据点, 地标旗 (`U`) and upgrade factors (`UPG`).
    static let levelMultiplier: [Double] = [1, 1.4, 1.8, 2.4]
    static let upgradeFactor: [Double] = [0.5, 0.8, 1.2]
    /// Weathering: 7 days without a visit halves rent. Softer loss: at 15 days the shop fades and can be reclaimed at
    /// half price for 7 more days (mono12 `lapse20`, `reclaimPrice`).
    static let weatherDays = 7
    static let fadeDays = 15
    static let reclaimDays = 7
    /// Visitor reputation, first-visit extra and the regular threshold (mono11).
    static let visitorRep = 3
    static let firstVisitRep = 2
    /// From the 3rd visit the rent is half (`VN[s.id] >= 2` before this visit).
    static let regularFromVisit = 3
    /// Claim: free check-in, then 60 s at the door, then pay. Protected 24 h.
    static let claimDwellSeconds = 60
    static let protectionHours = 24
    static let shieldCost: Int64 = 60
    static let shieldHours = 12
    /// Chance squares: 2 draws a day, +15 coins.
    static let chanceDrawsPerDay = 2
    static let chanceReward: Int64 = 15
    /// Reputation levels and what each unlocks (`REP_TIERS`, `REP_UNLOCK`).
    static let repTiers = [0, 10, 30, 60, 100, 160]
    static let repUnlock: [(zh: String, en: String)] = [
        ("写文字留言", "Text notes"), ("留言可以带照片", "Photo notes"), ("3D 扫描 · 置顶 1 条", "3D scan · pin 1 note"),
        ("掷骰挑战 +1", "Dice +1"), ("向店主发收购报价", "Buyout offers"), ("创建战队 · 常客称号", "Teams · regular title")]
    /// Season: 28 days, three goals, prize.
    static let seasonDays = 28
    /// AI attacks: at most one every 5 real minutes, one per shop per game day.
    static let attackMinInterval: TimeInterval = 300
    /// The defend window (mono12: a 10-minute window, no visible seconds).
    static let defendWindowMinutes = 10
    static let buyoutFactor = 1.6
    static let raiseFactor: Int64 = 2
    /// Walking speed the prototype uses for minutes (`walkMin`): 80 m a minute.
    static let walkMetersPerMinute: Double = 80
    /// The shop cap shown as `n/9`.
    static let shopCap = 9

    static func rent(type: CityMonoType, level: Int, setMultiplier: Double, weathered: Bool) -> Int64 {
        let raw = Double(baseRent[type.tier]) * levelMultiplier[min(max(level, 0), 3)] * setMultiplier * (weathered ? 0.5 : 1)
        return Int64(raw.rounded())
    }
    /// What this visit costs: half (rounded up) for a regular.
    static func visitPrice(rent: Int64, previousVisits: Int) -> Int64 {
        previousVisits >= regularFromVisit - 1 ? Int64((Double(rent) / 2).rounded(.up)) : rent
    }
    static func claimPrice(_ type: CityMonoType) -> Int64 { price[type.tier] }
    static func reclaimPrice(_ type: CityMonoType) -> Int64 { Int64((Double(price[type.tier]) / 2).rounded()) }
    static func value(_ type: CityMonoType, level: Int) -> Int64 {
        var v = Double(price[type.tier])
        for index in 0..<min(max(level, 0), 3) { v += Double(price[type.tier]) * upgradeFactor[index] }
        return Int64(v.rounded())
    }
    static func challengeFee(_ type: CityMonoType, level: Int) -> Int64 { max(30, Int64((Double(value(type, level: level)) * 0.5).rounded())) }
    static func dc(level: Int, weathered: Bool) -> Int { min(20, 10 + 2 * level - (weathered ? 2 : 0)) }
    /// The face to beat; Lv3 reputation takes one off (`dice +1`).
    static func need(level: Int, weathered: Bool, repLevel: Int) -> Int {
        min(20, max(2, dc(level: level, weathered: weathered) - (repLevel >= 3 ? 1 : 0)))
    }
    static func winPercent(need: Int) -> Int { (21 - need) * 5 }

    static func repLevel(_ rep: Int) -> Int { repTiers.filter { rep >= $0 }.count - 1 }
    /// Progress to the next level, points left and what it unlocks (`repNext`).
    static func repNext(_ rep: Int, chinese: Bool) -> (progress: Double, left: Int, unlock: String) {
        let level = repLevel(rep)
        guard level + 1 < repTiers.count else { return (1, 0, chinese ? "已满级" : "Max level") }
        let lo = repTiers[level], hi = repTiers[level + 1]
        let unlock = chinese ? repUnlock[level + 1].zh : repUnlock[level + 1].en
        return (Double(rep - lo) / Double(hi - lo), hi - rep, unlock)
    }

    /// A number or the honest dash.
    static func dash(_ value: Int?) -> String { value.map(String.init) ?? "—" }
    static func walkMinutes(_ metres: Double) -> Int { max(1, Int((metres / walkMetersPerMinute).rounded())) }
    /// `fmtD`: 5 m steps under a kilometre, one decimal above.
    static func distanceText(_ metres: Double) -> String {
        if metres < 1000 { return "\(max(5, Int((metres / 5).rounded()) * 5)) m" }
        return String(format: "%.1f km", metres / 1000)
    }
    static func levelName(_ level: Int, chinese: Bool) -> String { CityMonopolyLevel.name(level, chinese: chinese) }

    /// A stable (launch-independent) hash: `String.hashValue` is seeded per launch.
    static func stableHash(_ text: String) -> Int {
        var value: UInt32 = 5381
        for byte in text.utf8 { value = (value &<< 5) &+ value &+ UInt32(byte) }
        return Int(value % 1_000_003)
    }

    /// Asia/Shanghai calendar day, used for "today" keys.
    static func dayKey(_ date: Date = Date()) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}

// MARK: - Shops on the board

/// Ownership in words, never colour: you are white, other owners neutral grey.
enum CityMonoOwner: Equatable, Hashable {
    case me
    case player(String)
    case none

    var playerName: String? { if case .player(let name) = self { return name }; return nil }
}

/// One shop as the game screen shows it: the real `CityPlace` plus the local type.
struct CityMonoShop: Identifiable, Equatable {
    let place: CityPlace
    let type: CityMonoType
    /// LOCAL MODEL: chance squares (机会格) have no server source yet; always false until one exists.
    let isChance: Bool
    var id: String { place.id }
    var coordinate: CLLocationCoordinate2D { place.clCoordinate }
    var level: Int { place.level }
    var weathered: Bool { place.isWeathered }
    var photoURL: URL? { place.photoURL.flatMap(URL.init(string:)) }
    /// The district a colour set counts in.
    var districtKey: String { place.districtId ?? "district-\(place.districtIndex)" }

    var owner: CityMonoOwner {
        switch place.ownership {
        case .mine: return .me
        case .other: return .player(place.holderName ?? "")
        case .open, .fogged: return .none
        }
    }

    /// The shop name, or empty when the server sent none.
    var name: String { place.title ?? "" }
    var tint: Color { isChance ? CYCityPalette.monoType("chance") : type.color }
    var ink: Color { isChance ? CYCityPalette.monoInk("chance") : type.ink }
    func typeName(chinese: Bool) -> String { isChance ? (chinese ? "机会格" : "Chance") : type.name(chinese: chinese) }
}

// MARK: - Local state (persisted per device)

/// LOCAL MODEL: everything the backend has no contract for yet. Stored in UserDefaults under `CityMonoLocal.key`.
struct CityMonoLocal: Codable, Equatable {
    struct Deed: Codable, Equatable {
        var count: Int
        var seasonDay: Int?
        /// The photo file the player took (Application Support / CityMonoDeeds), nil until a photo exists.
        var file: String?
    }
    struct Today: Codable, Equatable {
        var day: String
        var ids: [String]
        /// id → "mine" (arrived at your own shop) / "in" (checked in).
        var seen: [String: String]
        var done: Bool
    }
    struct Lapse: Codable, Equatable {
        var level: Int
        var at: Date
    }
    struct Visitor: Codable, Equatable, Identifiable {
        var id: String
        var who: String
        var shopID: String
        var shopName: String
        var what: String
        var at: Date
        var fresh: Bool
    }

    static let key = "city.mono.local.v1"

    /// Visits per shop (`VN`).
    var visits: [String: Int] = [:]
    /// Checked-in today: id → day key.
    var checked: [String: String] = [:]
    var rep: Int = 0
    var deeds: [String: Deed] = [:]
    var today: Today?
    var friends: [String] = []
    var sent: [String] = []
    var requests: [String] = []
    /// 在地图上显示我的状态 (on by default).
    var showStatus = true
    var coachDone = false
    var tips: [String] = []
    /// day key → draws used.
    var chanceDraws: [String: Int] = [:]
    var lapsed: [String: Lapse] = [:]
    var ownerVisits: [String: Date] = [:]
    var lastAttackAt: Date?
    /// shop id → day key of the last attack shown.
    var attackedOn: [String: String] = [:]
    var visitors: [Visitor] = []

    static func load(_ defaults: UserDefaults = .standard) -> CityMonoLocal {
        guard let data = defaults.data(forKey: key), let value = try? JSONDecoder().decode(CityMonoLocal.self, from: data) else { return CityMonoLocal() }
        return value
    }
    func save(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}

/// LOCAL MODEL pacing for attack alerts (plan §2.4): at most one every 5 real minutes, one per shop per game day.
enum CityMonoAttackGate {
    static func allows(shopID: String, now: Date, state: CityMonoLocal) -> Bool {
        if let last = state.lastAttackAt, now.timeIntervalSince(last) < CityMonoRules.attackMinInterval { return false }
        return state.attackedOn[shopID] != CityMonoRules.dayKey(now)
    }
    static func record(shopID: String, now: Date, state: inout CityMonoLocal) {
        state.lastAttackAt = now
        state.attackedOn[shopID] = CityMonoRules.dayKey(now)
    }
}

// MARK: - Colour sets and season goals (mono11)

struct CityMonoSet: Identifiable, Equatable {
    let districtKey: String
    let districtName: String
    let type: CityMonoType
    let shops: [CityMonoShop]
    var id: String { districtKey + "|" + type.rawValue }
    var mine: Int { shops.filter { $0.owner == .me }.count }
    var done: Bool { mine == shops.count }
}

enum CityMonoBoard {
    /// All shops of one type in one district, when there are 2 or more (`setOf`).
    static func set(of shop: CityMonoShop, in shops: [CityMonoShop]) -> [CityMonoShop]? {
        guard !shop.isChance else { return nil }
        let members = shops.filter { !$0.isChance && $0.districtKey == shop.districtKey && $0.type == shop.type }
        return members.count >= 2 ? members : nil
    }
    /// ×2 for a complete set, ×1.2 for half a district (2 or more), else ×1 (`setMult20`).
    static func setMultiplier(_ shop: CityMonoShop, in shops: [CityMonoShop]) -> Double {
        guard shop.owner != .none else { return 1 }
        if let members = set(of: shop, in: shops), members.allSatisfy({ $0.owner == shop.owner }) { return 2 }
        let district = shops.filter { $0.districtKey == shop.districtKey }
        let held = district.filter { $0.owner == shop.owner }.count
        return held * 2 >= district.count && held > 1 ? 1.2 : 1
    }
    static func allSets(_ shops: [CityMonoShop], districtName: (CityMonoShop) -> String) -> [CityMonoSet] {
        var seen = Set<String>(), out: [CityMonoSet] = []
        for shop in shops {
            guard let members = set(of: shop, in: shops) else { continue }
            let key = shop.districtKey + "|" + shop.type.rawValue
            guard seen.insert(key).inserted else { continue }
            out.append(CityMonoSet(districtKey: shop.districtKey, districtName: districtName(shop), type: shop.type, shops: members))
        }
        return out.sorted { a, b in
            let ra = Double(a.mine) / Double(a.shops.count), rb = Double(b.mine) / Double(b.shops.count)
            return ra != rb ? ra > rb : a.shops.count < b.shops.count
        }
    }
}

/// The three season goals (`GOALS`): own 5 shops, complete 1 colour set, reach 声望 Lv3.
struct CityMonoGoal: Identifiable, Equatable {
    enum Kind: String { case shops, set, rep }
    let kind: Kind
    let value: Int
    let target: Int
    var id: String { kind.rawValue }
    var done: Bool { value >= target }
    func title(chinese: Bool) -> String {
        switch kind {
        case .shops: return chinese ? "拥有 5 家店" : "Own 5 shops"
        case .set: return chinese ? "集齐 1 组同类店" : "Complete 1 colour set"
        case .rep: return chinese ? "声望升到 Lv3" : "Reach reputation Lv3"
        }
    }
    var symbol: String {
        switch kind {
        case .shops: return "house"
        case .set: return "trophy"
        case .rep: return "star"
        }
    }
}

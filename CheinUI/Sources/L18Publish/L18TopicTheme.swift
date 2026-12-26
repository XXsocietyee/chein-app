import Foundation

// publish-topic theme settings beyond the route's rows. The page keeps only the values the author set
// (`L18TopicThemeEdits`, nil = untouched); the provider changes a stored value only when the page set one and it
// differs from what is stored. `L18TopicStoredTheme` is what the page can show of the stored route.

/// 通关条件: every stop, or at least `count` stops (`completeRuleJson.nodeCompletion`). City routes only.
public struct L18TopicClearRule: Codable, Sendable, Equatable {
    public var all: Bool
    /// Stops needed when `all` is false (at least 1).
    public var count: Int

    public init(all: Bool, count: Int = 0) {
        self.all = all
        self.count = all ? 0 : max(1, count)
    }

    public static let everyStop = L18TopicClearRule(all: true)
}

/// 画面风格 (`look`): style, palette, and for 末世 its weather and each chapter's time of day.
public struct L18TopicLook: Codable, Sendable, Equatable {
    /// In the page's order (星尘, 纸本, 末世, 城市).
    public static let styles: [String] = ["STARDUST", "PAPER", "SURVIVAL", "CYBER"]
    /// In the page's order (默认, 暖黄, 雾蓝, 素白, 绯红).
    public static let palettes: [String] = ["DEFAULT", "YELLOW", "BLUE", "WHITE", "RED"]
    public static let weathers: [String] = ["CLEAR", "RAIN", "STORM", "SAND"]
    public static let times: [String] = ["DAWN", "NOON", "DUSK", "NIGHT"]
    public static let survival = "SURVIVAL"
    /// 末世's weather when its params are new.
    public static let firstWeather = "RAIN"

    public var style: String
    /// "" when the route has none.
    public var palette: String
    /// 末世 only; nil when not 末世 or the stored value is not one the page can show.
    public var weather: String?
    /// Time of day per chapter position ("" none); nil when the stored list is not one the page can show.
    public var times: [String]?

    public init(style: String, palette: String, weather: String?, times: [String]?) {
        self.style = style
        self.palette = palette
        self.weather = weather
        self.times = times
    }

    public static let newRoute = L18TopicLook(style: "STARDUST", palette: "", weather: nil, times: [])
}

/// 玩家组队 (`teamMode`, `teamMaxMembers`): off, at sign-up or after sign-up; 2 to 4 players. City routes only.
public struct L18TopicTeam: Codable, Sendable, Equatable {
    public static let modes: ClosedRange<Int> = 0...2
    public static let sizes: ClosedRange<Int> = 2...4
    /// 0 off, 1 when signing up, 2 after signing up.
    public var mode: Int
    public var maximum: Int

    public init(mode: Int, maximum: Int) {
        self.mode = mode
        self.maximum = maximum
    }

    public static let newRoute = L18TopicTeam(mode: 0, maximum: 4)
}

/// 画面风格 values the author set (nil = untouched). `times` is page chapter id → time ("" none).
public struct L18TopicLookEdits: Codable, Sendable, Equatable {
    public var style: String?
    public var palette: String?
    public var weather: String?
    public var times: [String: String]?

    public init(style: String? = nil, palette: String? = nil, weather: String? = nil, times: [String: String]? = nil) {
        self.style = style
        self.palette = palette
        self.weather = weather
        self.times = times
    }
}

/// The theme values the author changed on the page. Kept inside the page form (`L18TopicForm.archive`).
public struct L18TopicThemeEdits: Codable, Sendable, Equatable {
    public var clearRule: L18TopicClearRule?
    public var look: L18TopicLookEdits?
    public var team: L18TopicTeam?
    /// 开放给商家承接 (`openMerchantPool`).
    public var merchantPool: Bool?
    /// 邀请俱乐部带队 (`openClubPool`).
    public var clubLead: Bool?

    public init(clearRule: L18TopicClearRule? = nil, look: L18TopicLookEdits? = nil, team: L18TopicTeam? = nil,
                merchantPool: Bool? = nil, clubLead: Bool? = nil) {
        self.clearRule = clearRule
        self.look = look
        self.team = team
        self.merchantPool = merchantPool
        self.clubLead = clubLead
    }
}

/// What the page can show of the stored route's theme values. Nil: the stored value is not one the page can show,
/// and its control is hidden (the stored value stays as it is).
public struct L18TopicStoredTheme: Sendable, Equatable {
    public var clearRule: L18TopicClearRule?
    public var look: L18TopicLook?
    public var team: L18TopicTeam?
    public var merchantPool: Bool?
    /// Nil also when the route has an owning club (only a route without one is offered to club leads).
    public var clubLead: Bool?

    public init(clearRule: L18TopicClearRule?, look: L18TopicLook? = nil, team: L18TopicTeam? = nil,
                merchantPool: Bool? = nil, clubLead: Bool? = nil) {
        self.clearRule = clearRule
        self.look = look
        self.team = team
        self.merchantPool = merchantPool
        self.clubLead = clubLead
    }

    /// A new route: the editor's own defaults.
    public static let newRoute = L18TopicStoredTheme(clearRule: .everyStop, look: .newRoute, team: .newRoute,
                                                     merchantPool: false, clubLead: false)
    /// Nothing read: every control is hidden.
    public static let unknown = L18TopicStoredTheme(clearRule: nil)
}

enum L18TopicThemeRules {
    /// The rule the page shows: the author's own choice, else the stored one.
    static func clearRule(_ edits: L18TopicThemeEdits?, stored: L18TopicStoredTheme) -> L18TopicClearRule? {
        guard stored.clearRule != nil else { return nil }
        return edits?.clearRule ?? stored.clearRule
    }

    /// The stops a 至少完成 rule can ask for (1 to the route's stop count).
    static func countRange(totalStops: Int) -> ClosedRange<Int> { 1...max(1, totalStops) }

    /// Switching to 至少完成: all stops but one, at least 1.
    static func firstCount(totalStops: Int) -> Int { max(1, totalStops - 1) }

    /// 玩家组队 to show: the author's choice, else the stored one; nil hides it.
    static func team(_ edits: L18TopicThemeEdits?, stored: L18TopicStoredTheme) -> L18TopicTeam? {
        guard let was = stored.team else { return nil }
        return edits?.team ?? was
    }

    /// The look the page shows: the author's choices over the stored look. Nil when the stored look can't be shown.
    /// `chapterIDs` are the page's chapters in order (a stored time belongs to a chapter position).
    static func look(_ edits: L18TopicThemeEdits?, stored: L18TopicStoredTheme, chapterIDs: [String]) -> L18TopicLook? {
        guard let was = stored.look else { return nil }
        let set: L18TopicLookEdits = edits?.look ?? L18TopicLookEdits()
        let style: String = set.style ?? was.style
        var out = L18TopicLook(style: style, palette: set.palette ?? was.palette, weather: nil, times: nil)
        guard style == L18TopicLook.survival else { return out }
        // A newly chosen 末世 starts from its own weather, as the send does.
        let storedWeather: String? = style == was.style ? was.weather : L18TopicLook.firstWeather
        out.weather = storedWeather == nil ? nil : (set.weather ?? storedWeather)
        if let had = was.times {
            var times: [String] = []
            for (index, id) in chapterIDs.enumerated() {
                times.append(set.times?[id] ?? (index < had.count ? had[index] : ""))
            }
            out.times = times
        }
        return out
    }
}

// MARK: 到访方式 (free-explore stops, its own server write per tap)

/// One stored stop's 到访方式 as the server lists it. Only stops the server has (`stopID` is its id).
public struct L18StopVisit: Sendable, Equatable {
    public enum Method: String, Sendable, Equatable, CaseIterable { case gps, scan, online }
    public static let radii: [Int] = [300, 400, 500]

    public var stopID: Int
    public var method: Method
    /// GPS only: metres (the server default when it has none).
    public var radius: Int?
    /// GPS needs the stop's coordinates on the server.
    public var hasPlace: Bool

    public init(stopID: Int, method: Method, radius: Int?, hasPlace: Bool) {
        self.stopID = stopID
        self.method = method
        self.radius = radius
        self.hasPlace = hasPlace
    }
}

public enum L18StopVisitSave: Sendable, Equatable {
    /// The server took it; the list as the server reads it now.
    case saved([L18StopVisit])
    /// Refused; nothing changed. `message` is the server's own sentence when it gave one.
    case refused(message: String?)
    /// GPS without coordinates on the server.
    case needsPlace
    /// Sent, answer unknown; the list was read again (nil when that read failed too).
    case unconfirmed([L18StopVisit]?)
    case failed
}

/// 到访方式 for a free-explore route's stored stops. A provider that does not offer it is not cast to this.
@MainActor public protocol L18TopicVisitData: AnyObject {
    /// Nil when this build, account or route offers no 到访方式 (the rows are hidden then).
    func l18StopVisits(topicID: Int) async -> [L18StopVisit]?
    func l18SaveStopVisit(topicID: Int, stopID: Int, method: L18StopVisit.Method, radius: Int?) async -> L18StopVisitSave
}

enum L18TopicVisits {
    /// A page stop's server id: stored stops carry the key `s<id>`.
    static func serverID(_ stopID: String) -> Int? {
        guard stopID.hasPrefix("s"), let id = Int(stopID.dropFirst()), id > 0 else { return nil }
        return id
    }

    static func byStop(_ rows: [L18StopVisit]) -> [Int: L18StopVisit] {
        var out: [Int: L18StopVisit] = [:]
        for row in rows { out[row.stopID] = row }
        return out
    }
}

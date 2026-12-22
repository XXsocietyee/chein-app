import Foundation

/// Production readers for the layout binding stubs. Every value comes from a response
/// the app already decodes, or from the absence of that field. Nothing here fabricates
/// a filing number, a coordinate, a score, a price, or a count.

public struct PlayThemeServerFacts: Equatable, Sendable {
    public var aiGenerated: Bool
    public var productType: Int?
    public var coverURL: URL?
    public var look: PlayThemeLookTokens?

    public init(aiGenerated: Bool = false, productType: Int? = nil, coverURL: URL? = nil, look: PlayThemeLookTokens? = nil) {
        self.aiGenerated = aiGenerated
        self.productType = productType
        self.coverURL = coverURL
        self.look = look
    }

    /// Only an http(s) URL with a host and no userinfo. Anything else is absent.
    public static func coverURL(_ raw: String?) -> URL? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let parts = URLComponents(string: raw),
              let scheme = parts.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil,
              let url = parts.url else { return nil }
        return url
    }

    /// Missing, null, or a non-integer stays nil. A bad value does not fail the parent decode.
    public static func lenientInt<K: CodingKey>(_ container: KeyedDecodingContainer<K>, _ key: K) -> Int? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) != true else { return nil }
        if let value = try? container.decode(Int.self, forKey: key) { return value }
        if let text = try? container.decode(String.self, forKey: key) {
            return Int(text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let value = try? container.decode(Double.self, forKey: key),
           value.isFinite, value == value.rounded(), abs(value) < Double(Int.max) {
            return Int(value)
        }
        return nil
    }
}

/// `look_json` style / palette / params.neon. Unknown style is no look. Unknown palette or neon
/// falls back the same way as the mini-program normalizer: DEFAULT and YELLOW_CYAN.
/// r17-L25: the rest of `theme-look.normalizeLook` rides on the same reading (style params, text effect, map,
/// skins, weather / time of day and the per-chapter arrays, `story`); the fields above keep this line's rules.
public struct PlayThemeLookTokens: Equatable, Sendable {
    public struct Story: Equatable, Sendable {
        public var year: Int?
        public var guide: String?
        public var open: String?
        public var keep: String?
        public var mark: String?
        public var povs: [String]
        public init(year: Int? = nil, guide: String? = nil, open: String? = nil, keep: String? = nil, mark: String? = nil, povs: [String] = []) {
            self.year = year; self.guide = guide; self.open = open; self.keep = keep; self.mark = mark; self.povs = povs
        }
        public var isEmpty: Bool { year == nil && guide == nil && open == nil && keep == nil && mark == nil && povs.isEmpty }
    }

    public let style: String
    /// Nil when the look sets no (known) palette: MP play-look.js `_themePalette` leaves it unset and each
    /// chapter keeps its own atmosphere palette.
    public let palette: String?
    public let neon: String
    /// SURVIVAL only (`params.climate` CLEAR / RAIN / STORM / SAND, MP default RAIN); nil for the other styles.
    public let climate: String?
    /// SURVIVAL only (`params.volatility` CALM / SHIFTING / VIOLENT, MP default SHIFTING).
    public let volatility: String?
    /// MP theme-look.js `resolveTransition`: the chapter transition; AUTO (or unknown) follows the style
    /// (星尘 IRIS, 纸本 PAGE, 末世 GUST, 夜城 SURGE).
    public let transition: String
    /// MP theme-look.js:45-47 STORY_FONTS (HAND / SONG / KAI / HEI / BOLD), default HAND.
    public let storyFont: String
    /// r17-L25: style params (`density`/`drift`/`tone`, `paper`/`grain`/`stamp`, `climate`/`volatility`/`edge`,
    /// `neon`/`current`/`glitch`), always complete for the style. `neon`, `climate` and `volatility` mirror the fields above.
    public let params: [String: String]
    public let textFx: String?
    public let map: String?
    /// Common skins (`gate`/`pop`/`bag`/`answer`): absent = follow the style.
    public let gate: String?
    public let pop: String?
    public let bag: String?
    public let answer: String?
    public let weather: String?
    public let tod: String?
    public let press: String?
    public let intro: String?
    public let companion: String?
    /// Per-chapter time of day / weather, trailing blanks dropped (≤ 60).
    public let times: [String]
    public let weathers: [String]
    public let story: Story?

    public init?(style raw: String?, palette: String?, neon: String?, climate: String? = nil, volatility: String? = nil,
                 transition: String? = nil, storyFont: String? = nil) {
        // MP theme-look.js:101: a look with an unknown or missing style is STARDUST; only an absent look is legacy.
        guard let raw else { return nil }
        var doc: [String: PlayWireValue] = ["style": .string(raw)]
        if let palette { doc["palette"] = .string(palette) }
        var params: [String: PlayWireValue] = [:]
        if let neon { params["neon"] = .string(neon) }
        if let climate { params["climate"] = .string(climate) }
        if let volatility { params["volatility"] = .string(volatility) }
        if !params.isEmpty { doc["params"] = .object(params) }
        if let transition { doc["transition"] = .string(transition) }
        if let storyFont { doc["storyFont"] = .string(storyFont) }
        self.init(document: .object(doc))
    }

    /// The whole normalizer over one `look` object. A present look without a (known) style is STARDUST.
    public init?(document: PlayWireValue) {
        guard document.object != nil else { return nil }
        let up: (PlayWireValue) -> String = { ($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
        let pick: (String, Set<String>) -> String? = { key, allowed in
            let value = up(document[key]); return allowed.contains(value) ? value : nil
        }
        let given = up(document["style"])
        let style = Self.styles.contains(given) ? given : "STARDUST"
        self.style = style
        let palette = up(document["palette"])
        self.palette = Self.palettes.contains(palette) ? palette : nil
        let params = document["params"]
        // Old rows kept neon at the top level; the params value wins when both are present.
        let neon = up(params["neon"]).isEmpty ? up(document["neon"]) : up(params["neon"])
        self.neon = Self.neons.contains(neon) ? neon : "YELLOW_CYAN"
        let climate = up(params["climate"]), volatility = up(params["volatility"])
        self.climate = style == "SURVIVAL" ? (Self.climates.contains(climate) ? climate : "RAIN") : nil
        self.volatility = style == "SURVIVAL" ? (Self.volatilities.contains(volatility) ? volatility : "SHIFTING") : nil
        let chosen = up(document["transition"])
        self.transition = Self.transitions.contains(chosen) ? chosen : (Self.styleTransition[style] ?? "IRIS")
        self.storyFont = pick("storyFont", Self.storyFonts) ?? "HAND"
        var resolved: [String: String] = [:]
        for (key, options, fallback) in Self.styleParams[style] ?? [] {
            let value = up(params[key])
            resolved[key] = options.contains(value) ? value : fallback
        }
        if style == "CYBER" { resolved["neon"] = self.neon }
        if style == "SURVIVAL" { resolved["climate"] = self.climate; resolved["volatility"] = self.volatility }
        self.params = resolved
        let fx = (document["textFx"].text ?? "").lowercased()
        textFx = Self.textEffects.contains(fx) ? fx : nil
        let mapRaw = (document["map"].text ?? (document["map"].integer.map { String($0) } ?? "")).lowercased()
        map = Self.maps.contains(mapRaw) ? mapRaw : nil
        gate = pick("gate", Self.skins); pop = pick("pop", Self.skins)
        bag = pick("bag", Self.skins); answer = pick("answer", Self.skins)
        weather = style == "SURVIVAL" ? nil : pick("weather", Self.weathers)
        tod = pick("tod", Self.times)
        press = pick("press", ["SPRING", "PLAIN"])
        intro = pick("intro", ["ON", "OFF"])
        companion = pick("companion", ["NONE", "CAT", "POSTMAN", "CLOCK", "GRANDPA", "METER"])
        times = Self.chapterList(document["times"], Self.times)
        weathers = Self.chapterList(document["weathers"], Self.weathers)
        story = Self.story(document["story"])
    }

    public static func read<K: CodingKey>(_ container: KeyedDecodingContainer<K>, _ key: K) -> PlayThemeLookTokens? {
        guard container.contains(key), let wire = try? container.decode(PlayWireValue.self, forKey: key) else { return nil }
        if wire.object != nil { return PlayThemeLookTokens(document: wire) }
        if let text = wire.text, let data = text.data(using: .utf8),
           let parsed = try? JSONDecoder().decode(PlayWireValue.self, from: data), parsed.object != nil {
            return PlayThemeLookTokens(document: parsed)
        }
        return nil
    }

    /// 第五种外观「圣诞」= 星尘 + 配色 XMAS (`theme-look.isXmas`).
    public var isXmas: Bool { style == "STARDUST" && palette == Self.xmas }
    /// The transition the chapter uses. This line already resolves AUTO by style in `transition`.
    public var resolvedTransition: String { transition }
    /// `theme-look.skinOf`: an explicit skin, else the style.
    public func skin(_ key: String) -> String {
        switch key {
        case "gate": return gate ?? style
        case "pop": return pop ?? style
        case "bag": return bag ?? style
        case "answer": return answer ?? style
        default: return style
        }
    }
    /// `theme-look.chapterLook`: the chapter's own weather / time of day, else the theme's; '' when neither.
    public func chapterLook(_ index: Int) -> (weather: String, tod: String) {
        let w = index >= 0 && index < weathers.count && !weathers[index].isEmpty ? weathers[index] : (weather ?? "")
        let t = index >= 0 && index < times.count && !times[index].isEmpty ? times[index] : (tod ?? "")
        return (w, t)
    }
    /// `theme-look.textFxFor`: the chosen effect, else the style pool in rotation.
    public func paragraphTextFx(_ index: Int) -> String {
        if let textFx { return textFx }
        let pool = Self.stylePools[style] ?? Self.stylePools["STARDUST"]!
        return pool[((index % pool.count) + pool.count) % pool.count]
    }

    public static let xmas = "XMAS"
    static let storyFonts: Set<String> = ["HAND", "SONG", "KAI", "HEI", "BOLD"]
    static let textEffects: Set<String> = ["rise", "type", "ink", "gather", "glow", "wipe", "drop", "wind", "signal",
                                           "fog", "neon", "scan", "decode"]
    static let stylePools: [String: [String]] = [
        "STARDUST": ["gather", "rise", "glow"], "PAPER": ["type", "ink", "drop"],
        "SURVIVAL": ["wind", "signal", "fog", "drop"], "CYBER": ["decode", "neon", "scan", "wipe"],
    ]
    static let maps: Set<String> = ["white", "black", "paper", "2077"]
    static let skins: Set<String> = ["STARDUST", "PAPER", "SURVIVAL", "CYBER"]
    static let weathers: Set<String> = ["CLEAR", "RAIN", "STORM", "SNOW", "FOG"]
    static let times: Set<String> = ["DAWN", "NOON", "DUSK", "NIGHT"]
    /// `theme-look.STYLES[].params`: key, allowed values, default.
    static let styleParams: [String: [(String, Set<String>, String)]] = [
        "STARDUST": [("density", ["SPARSE", "NORMAL", "DENSE"], "NORMAL"), ("drift", ["SLOW", "NORMAL", "FAST"], "SLOW"),
                     ("tone", ["WHITE", "WARM", "COOL"], "WHITE")],
        "PAPER": [("paper", ["KRAFT", "XUAN", "CARD"], "KRAFT"), ("grain", ["LIGHT", "MEDIUM", "HEAVY"], "MEDIUM"),
                  ("stamp", ["VERIFIED", "VISITED", "SEAL"], "VERIFIED")],
        "SURVIVAL": [("climate", ["CLEAR", "RAIN", "STORM", "SAND", "SNOW", "FOG"], "RAIN"),
                     ("volatility", ["CALM", "SHIFTING", "VIOLENT"], "SHIFTING"), ("edge", ["HP", "FIXED", "OFF"], "HP")],
        "CYBER": [("neon", ["YELLOW_CYAN", "CYAN_PINK", "RED_CYAN"], "YELLOW_CYAN"), ("current", ["LOW", "MID", "HIGH"], "MID"),
                  ("glitch", ["TRANSITION", "OFF"], "TRANSITION")],
    ]

    /// `theme-look.chapterList`: array (or `{0:…}` object), ≤ 60, unknown → '', trailing blanks dropped.
    static func chapterList(_ value: PlayWireValue, _ allowed: Set<String>) -> [String] {
        var source: [PlayWireValue] = []
        if let array = value.array { source = array }
        else if let object = value.object, object["0"] != nil {
            let indices = object.keys.compactMap { Int($0) }.filter { $0 >= 0 }
            if let top = indices.max() { source = (0...min(top, 59)).map { object[String($0)] ?? .null } }
        }
        var out = source.prefix(60).map { item -> String in
            let text = (item.text ?? "").uppercased(); return allowed.contains(text) ? text : ""
        }
        while let last = out.last, last.isEmpty { out.removeLast() }
        return Array(out)
    }

    /// `theme-look.storyOf`: year 1–9999, guide ≤ 12, open ≤ 80, keep ≤ 20, mark ≤ 6, povs ≤ 6 × 8 chars.
    static func story(_ value: PlayWireValue) -> Story? {
        guard value.object != nil else { return nil }
        let clip: (PlayWireValue, Int) -> String? = { raw, limit in
            let text = String((raw.text ?? raw.integer.map { String($0) } ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(limit))
            return text.isEmpty ? nil : text
        }
        var story = Story()
        let yearText = value["year"].text.map { String($0.trimmingCharacters(in: .whitespaces).prefix { $0.isNumber }) }
        if let year = value["year"].integer ?? value["year"].double.flatMap({ $0.isFinite && abs($0) < 1_000_000 ? Int($0) : nil }) ?? yearText.flatMap({ Int($0) }), (1...9999).contains(year) {
            story.year = year
        }
        story.guide = clip(value["guide"], 12)
        story.open = clip(value["open"], 80)
        story.keep = clip(value["keep"], 20)
        story.mark = clip(value["mark"], 6)
        var povSource: [PlayWireValue] = value["povs"].array ?? []
        if povSource.isEmpty, let object = value["povs"].object, object["0"] != nil {
            let indices = object.keys.compactMap { Int($0) }.filter { $0 >= 0 }
            if let top = indices.max() { povSource = (0...min(top, 5)).map { object[String($0)] ?? .null } }
        }
        story.povs = povSource.prefix(6).compactMap { clip($0, 8) }
        return story.isEmpty ? nil : story
    }

    private static let styles: Set<String> = ["STARDUST", "PAPER", "SURVIVAL", "CYBER"]
    /// XMAS = the 圣诞 look (owner decision 4, backend `ThemeLook.java` PALETTES); only meaningful with STARDUST.
    private static let palettes: Set<String> = ["DEFAULT", "BLUE", "RED", "YELLOW", "WHITE", "XMAS"]
    private static let neons: Set<String> = ["YELLOW_CYAN", "CYAN_PINK", "RED_CYAN"]
    private static let climates: Set<String> = ["CLEAR", "RAIN", "STORM", "SAND"]
    private static let volatilities: Set<String> = ["CALM", "SHIFTING", "VIOLENT"]
    /// MP TRANSITIONS minus AUTO (光圈 / 翻页 / 擦除 / 百叶 / 像素 / 跃迁 / 风刮 / 调频 / 故障 / 电流 / 墨晕 / 幕布 / 推近 / 淡出).
    public static let transitions: Set<String> = ["FADE", "IRIS", "PAGE", "WIPE", "SHUTTER", "PIXEL", "WARP", "GUST", "STATIC", "GLITCH", "SURGE", "INK", "CURTAIN", "ZOOM"]
    private static let styleTransition: [String: String] = ["STARDUST": "IRIS", "PAPER": "PAGE", "SURVIVAL": "GUST", "CYBER": "SURGE"]
}

@MainActor public protocol ProfileParticipantListFactsReading: AnyObject {
    func profileParticipantListFacts() async throws -> ProfileParticipantListFacts
}

extension ProfileSessionReader: ProfileParticipantListFactsReading {}

@MainActor public protocol OrientScoreEntryProviding: AnyObject {
    /// Nil hides the entry. The loader returns nil when this player has no single round here.
    func orientScoreLoader(topicID: Int, activityID: Int) -> (() async throws -> OrientSessionScore?)?
    /// Nil hides the entry. Given an optional chosen session id, returns one score, the player's own rounds to choose
    /// from (mini-program `state === 'choosing'`), or nothing (PLY-25-1).
    func orientScoreRoundsLoader(topicID: Int, activityID: Int) -> ((Int?) async throws -> OrientScoreLoad)?
}

/// One round's score, the player's own rounds to choose from, or no round at all.
public enum OrientScoreLoad {
    case score(OrientSessionScore)
    case choose([OrientSessionView])
    case none
}

public extension OrientScoreEntryProviding {
    /// Providers without session discovery keep the single-round loader; a chosen id is ignored.
    func orientScoreRoundsLoader(topicID: Int, activityID: Int) -> ((Int?) async throws -> OrientScoreLoad)? {
        guard let single = orientScoreLoader(topicID: topicID, activityID: activityID) else { return nil }
        return { _ in try await single().map(OrientScoreLoad.score) ?? .none }
    }
}

/// `current` then `score` for the player's own round. `orientScoreLoader` never picks a row when there is more
/// than one session; `orientScoreRoundsLoader` returns the rows so the player chooses (mini-program chooser).
/// Sync, settle, appeal, and dispute are not called.
@MainActor public final class OrientScoreEntryProvider: OrientScoreEntryProviding {
    private let service: OrientSessionService?
    private let token: () -> String?

    public init(service: OrientSessionService?, token: @escaping () -> String?) {
        self.service = service
        self.token = token
    }

    public func orientScoreLoader(topicID: Int, activityID: Int) -> (() async throws -> OrientSessionScore?)? {
        guard let service, service.supportsSessionDiscovery, topicID > 0, activityID >= 0 else { return nil }
        let token = self.token
        return {
            guard let token = token(), AuthRequestBuilder.isValidToken(token) else { throw APIError.unauthorized }
            let list = try await service.current(topicID: topicID, activityID: activityID, token: token)
            guard list.sessions.count == 1, let session = list.sessions.first else { return nil }
            return try await service.score(sessionID: session.sessionID, scope: session.scope, token: token)
        }
    }

    public func orientScoreRoundsLoader(topicID: Int, activityID: Int) -> ((Int?) async throws -> OrientScoreLoad)? {
        guard let service, service.supportsSessionDiscovery, topicID > 0, activityID >= 0 else { return nil }
        let token = self.token
        return { chosen in
            guard let token = token(), AuthRequestBuilder.isValidToken(token) else { throw APIError.unauthorized }
            let list = try await service.current(topicID: topicID, activityID: activityID, token: token)
            // Only a session the server listed for this player is read; a stale choice goes back to the chooser.
            if let chosen, let session = list.sessions.first(where: { $0.sessionID == chosen }) {
                return .score(try await service.score(sessionID: session.sessionID, scope: session.scope, token: token))
            }
            switch list.sessions.count {
            case 0: return .none
            case 1:
                let session = list.sessions[0]
                return .score(try await service.score(sessionID: session.sessionID, scope: session.scope, token: token))
            default: return .choose(list.sessions)
            }
        }
    }
}

public enum AIGCFilingNumber {
    /// `aigcFilingNo` only when it is a JSON string. Trimmed, capped at 64, empty is nil.
    /// A number or bool is not coerced into a filing number.
    public static func parse(_ data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = root["code"] as? NSNumber, CFGetTypeID(code) != CFBooleanGetTypeID(), code.intValue == 200,
              let values = root["data"] as? [String: Any],
              let raw = values["aigcFilingNo"] as? String else { return nil }
        let value = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        return value.isEmpty ? nil : value
    }
}

public enum ReportProgressUnread {
    /// Unread community notifications whose payload action starts with `REPORT_`.
    /// This is the count of the rows actually returned, not a guessed total.
    public static func count(_ notices: [SquareGovernanceNotification]) -> Int {
        notices.reduce(0) { $0 + (($1.unread && $1.action.hasPrefix("REPORT_")) ? 1 : 0) }
    }
}

/// Reads `api/v1/community/notifications` only when that service's read grant is already on.
/// A disabled grant returns nil so the badge stays hidden. It does not turn the grant on,
/// and `markOpened()` does not send mark-read.
@MainActor public final class ReportProgressUnreadReader {
    private let service: SquareGovernanceService
    private let token: () -> String?
    private let accountID: () -> Int?

    public init(service: SquareGovernanceService, token: @escaping () -> String?, accountID: @escaping () -> Int?) {
        self.service = service
        self.token = token
        self.accountID = accountID
    }

    public func unreadCount() async -> Int? {
        guard service.readsEnabled else { return nil }
        let owner = accountID()
        guard let token = token(), AuthRequestBuilder.isValidToken(token), owner != nil else { return nil }
        do {
            let page = try await service.notifications(token: token) {
                guard accountID() == owner else { throw SquareGovernanceFailure.signedOut }
            }
            guard accountID() == owner else { return nil }
            return ReportProgressUnread.count(page)
        } catch is CancellationError {
            return nil
        } catch {
            return nil
        }
    }

    /// Mark-read belongs to `SquareGovernanceCoordinator`. This reader never builds
    /// `POST api/v1/community/notifications/{id}/read`, even when the lease allows it,
    /// so a badge refresh is not a write. Callers must not treat `false` as "nothing was unread".
    public func markOpened() async -> Bool {
        guard service.readsEnabled, service.allows(.markRead(notificationID: 1)) else { return false }
        return false
    }
}

public struct CloudB3RawBody: Equatable, Sendable {
    public let body: Data
    public let status: Int
    public init(body: Data, status: Int) { self.body = body; self.status = status }
}

@MainActor public protocol InformationListReceiptReading: AnyObject {
    func informationListReceipt() async throws -> CloudB3RawBody
}

@MainActor public protocol SquareDetailRawReading: AnyObject {
    func squareDetailBody(id: Int) async throws -> Data
    func squareCommentsBody(postID: Int, pageNumber: Int) async throws -> Data
}

@MainActor public protocol TopicListRawReading: AnyObject {
    func topicListDocument(query: TopicQuery, pageNumber: Int) async throws -> TopicListDocument
}

@MainActor public protocol OfficialEventsReceiptReading: AnyObject {
    func officialEventsReceipt(city: String?) async throws -> CloudB3RawBody
}

extension SocialAccountSessionReader: InformationListReceiptReading {}
extension SquareSessionReader: SquareDetailRawReading {}
extension TopicSessionReader: TopicListRawReading {}
extension OfficialSessionReader: OfficialEventsReceiptReading {}

public struct TopicListDocument: Equatable {
    public let page: TopicPage
    public let body: Data
    public init(page: TopicPage, body: Data) { self.page = page; self.body = body }
}

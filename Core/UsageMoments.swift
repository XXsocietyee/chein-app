import Foundation

/// The moments the native screens report, and the one place that turns each into a server event.
/// Names, `bizType` and properties follow the mini-program callers of `utils/analytics.js`, so figures compare.
/// Only ids, counts and fixed codes are here: no search text, names, coordinates, addresses or free text.
public enum UsageMoment: Equatable, Sendable {
    public enum Play: Hashable, Sendable {
        case activity(Int), topic(Int)
        var biz: (type: String, id: Int) {
            switch self {
            case .activity(let id): return ("activity", id)
            case .topic(let id): return ("topic", id)
            }
        }
    }

    /// A signed-in launch. The server does not list `app_open` yet, so nothing is sent (`awaitingServer`).
    case appOpened
    case topicOpened(topicID: Int)
    /// `resultCount` is nil when the search failed.
    case searchSubmitted(resultCount: Int?, categoryID: Int?)
    case checkoutOpened(topicID: Int)
    case paymentStarted(topicID: Int)
    case paymentCancelled(topicID: Int)
    case paymentFailed(topicID: Int, reason: String)
    /// Sign-up done and, for a priced theme, payment done: the server's order read says so.
    case signUpConfirmed(topicID: Int, registrationID: Int)
    case roamStarted
    case roamPlaceReached(placeID: Int)
    case roamFinished(sessionID: Int, shops: Int, places: Int)
    case routeStarted(Play)
    case stopReached(Play, stationID: Int)
    case routeFinished(Play)
    case topicShared(topicID: Int, channel: String, done: Bool)
    case postShared(postID: Int)
    /// G7: one of the owner's city games (本地试玩) really showed: loaded, or a paused game continued (`resumed`).
    case cityGameStarted(CityGame, resumed: Bool)
    /// G7: the game reached its own end (Mist's walk result, Orienteering's finale). City Monopoly has none.
    case cityGameFinished(CityGame)
    /// G7: the game file did not load, or its web content crashed a second time.
    case cityGameFailed(CityGame, reason: CityGameFailure)

    /// The owner's city games. Orienteering and orient-world are the same game.
    public enum CityGame: String, Equatable, Sendable, CaseIterable {
        case monopoly, mist, orienteering
    }

    public enum CityGameFailure: String, Equatable, Sendable, CaseIterable {
        case load, crash
    }
    /// r17-L22: 遇到问题, a slow verdict, leaving or hiding the run page, a failed read (`PlayFeedbackLoop`).
    case playFeedback(PlayFeedbackEvent)

    /// Names the server's list lacks. `AnalyticsEventClient` refuses them: one unknown name makes the server
    /// refuse the whole batch. Move a name to `AnalyticsEventClient.allowedEvents` once the server accepts it.
    public static let awaitingServer: Set<String> = ["app_open", "content_share_fail", "city_game_start", "city_game_finish", "city_game_fail"]

    public static func checkout(_ step: TopicSelfPlayFlow.UsageStep, topicID: Int) -> UsageMoment {
        switch step {
        case .paymentStarted: return .paymentStarted(topicID: topicID)
        case .paymentCancelled: return .paymentCancelled(topicID: topicID)
        case .paymentFailed(let reason): return .paymentFailed(topicID: topicID, reason: reason)
        case .confirmed(let id): return .signUpConfirmed(topicID: topicID, registrationID: id)
        }
    }

    public var events: [UsageEvent] {
        switch self {
        case .appOpened:
            return [UsageEvent("app_open", page: "/pages/index/index", once: .launch("app_open"))]
        case .topicOpened(let id):
            return [topic("content_view", id)]
        case .searchSubmitted(let count, let category):
            var properties: [String: PlayWireValue] = [:]
            if let count { properties["resultCount"] = .integer(Int64(count)) }
            if let category, category > 0 { properties["categoryId"] = .integer(Int64(category)) }
            return [UsageEvent("search_submit", biz: "search", page: "/pages/search2/index", properties)]
        case .checkoutOpened(let id):
            return [topic("checkout_open", id)]
        case .paymentStarted(let id):
            return [topic("pay_start", id, ["channel": .string("wxpay")])]
        case .paymentCancelled(let id):
            return [topic("pay_cancel", id, ["reason": .string("user_cancel")])]
        case .paymentFailed(let id, let reason):
            return [topic("pay_fail", id, ["reason": .string(reason)])]
        case .signUpConfirmed(let id, let registration):
            return [topic("solo_ticket_purchase", id, once: .account("solo_ticket_purchase_\(registration)"))]
        case .roamStarted:
            return [roam("roam_start")]
        case .roamPlaceReached(let id):
            return [roam("roam_poi_found", id)]
        case .roamFinished(let id, let shops, let places):
            return [roam("roam_finish", id, ["shops": .integer(Int64(shops)), "pois": .integer(Int64(places))],
                         once: .account("roam_finish_\(id)"))]
        case .routeStarted(let play):
            return [route("play_start", play)]
        case .stopReached(let play, let station):
            return [route("play_arrive_success", play, ["nodeId": .integer(Int64(station))])]
        case .routeFinished(let play):
            return [route("route_finish", play)]
        case .topicShared(let id, let channel, let done):
            return [topic(done ? "content_share" : "content_share_fail", id, ["channel": .string(channel)])]
        case .postShared(let id):
            return ["content_share", "square_share_complete"].map {
                UsageEvent($0, biz: "square", id: id, page: "/pages/square/detail/index")
            }
        case .cityGameStarted(let game, let resumed):
            return [cityGame("city_game_start", game, ["resumed": .bool(resumed)])]
        case .cityGameFinished(let game):
            return [cityGame("city_game_finish", game)]
        case .cityGameFailed(let game, let reason):
            return [cityGame("city_game_fail", game, ["reason": .string(reason.rawValue)])]
        case .playFeedback(let event):
            return [UsageEvent(event.name, biz: event.bizType, id: event.bizID, page: "/pages/play/index", event.properties, key: event.idempotencyKey)]
        }
    }

    private func topic(_ name: String, _ id: Int, _ properties: [String: PlayWireValue] = [:], once: UsageEvent.Once? = nil) -> UsageEvent {
        UsageEvent(name, biz: "topic", id: id, page: "/pages/topic/index/index", properties, once: once)
    }
    private func roam(_ name: String, _ id: Int? = nil, _ properties: [String: PlayWireValue] = [:], once: UsageEvent.Once? = nil) -> UsageEvent {
        UsageEvent(name, biz: "roam", id: id, page: "/pages/roam/index", properties, once: once)
    }
    private func route(_ name: String, _ play: Play, _ properties: [String: PlayWireValue] = [:]) -> UsageEvent {
        UsageEvent(name, biz: play.biz.type, id: play.biz.id, page: "/pages/play/index", properties)
    }
    /// No bizId: the games are bundled pages, not server records. Only the game key and fixed codes go in.
    private func cityGame(_ name: String, _ game: CityGame, _ properties: [String: PlayWireValue] = [:]) -> UsageEvent {
        var all = properties
        all["game"] = .string(game.rawValue)
        return UsageEvent(name, biz: "city_game", page: "/pages/games/index", all)
    }
}

/// One server event built from a moment.
public struct UsageEvent: Equatable, Sendable {
    public enum Once: Equatable, Sendable {
        /// Once per app launch and account.
        case launch(String)
        /// Once per account on this device, also after a relaunch (an order or a walk can be read back again).
        case account(String)
    }
    public let name: String
    public let bizType: String
    public let bizID: Int?
    public let pagePath: String
    public let properties: [String: PlayWireValue]
    public let once: Once?
    /// The mini program's own key for this occurrence; nil lets the client make one.
    public let key: String?

    init(_ name: String, biz: String = "", id: Int? = nil, page: String, _ properties: [String: PlayWireValue] = [:], once: Once? = nil, key: String? = nil) {
        self.name = name; bizType = biz; bizID = MiniProgramAnalytics.bizID(id); pagePath = page
        self.properties = properties; self.once = once; self.key = key
    }
}

/// Sends moments through the signed-in account's client, and nothing without the accepted privacy agreement.
@MainActor public final class UsageMomentRecorder {
    static let storePrefix = "usage_moments_sent_v1"
    static let storeLimit = 200
    private let consented: () -> Bool
    private let client: () -> AnalyticsEventClient?
    private let defaults: UserDefaults
    private var launchKeys: Set<String> = []

    public init(consented: @escaping () -> Bool, client: @escaping () -> AnalyticsEventClient?, defaults: UserDefaults = .standard) {
        self.consented = consented; self.client = client; self.defaults = defaults
    }

    /// True when every event of the moment is in the queue (or, for a once-only event, was already sent).
    @discardableResult public func record(_ moment: UsageMoment) -> Bool {
        guard consented(), let client = client() else { return false }
        var queued = true
        for event in moment.events {
            switch event.once {
            case nil:
                if !send(event, client, key: event.key) { queued = false }
            case .launch(let key)?:
                let scoped = "\(client.accountID):\(key)"
                if !launchKeys.contains(scoped) {
                    if send(event, client) { launchKeys.insert(scoped) } else { queued = false }
                }
            case .account(let key)?:
                // The server refuses a repeated key whose time or session differs, with its whole batch, so the
                // repeat is stopped here and never sent.
                let store = "\(Self.storePrefix):\(client.accountID)"
                let sent = defaults.stringArray(forKey: store) ?? []
                if !sent.contains(key) {
                    if send(event, client, key: "ios_\(key)") {
                        defaults.set(Array((sent + [key]).suffix(Self.storeLimit)), forKey: store)
                    } else { queued = false }
                }
            }
        }
        return queued
    }

    @discardableResult private func send(_ event: UsageEvent, _ client: AnalyticsEventClient, key: String? = nil) -> Bool {
        client.track(event.name, bizType: event.bizType, bizID: event.bizID, pagePath: event.pagePath,
                     properties: event.properties, idempotencyKey: key)
    }
}

/// Turns server reads of one play into moments. The first read is only the starting point, so opening, resuming or
/// reloading a play reports nothing; a stop counts when a read confirms it after this device acted on it.
public struct PlayUsageTracker {
    private var landed: Set<Int>?
    private var completed = false
    private var acted: Set<Int> = []
    private var tookPart = false

    public init() {}

    public mutating func acting(on station: Int) { acted.insert(station) }
    public mutating func refused(_ station: Int) { acted.remove(station) }

    /// `landed`: stations the server reports as reached or done.
    public mutating func observe(play: UsageMoment.Play, landed next: Set<Int>, completed nextCompleted: Bool) -> [UsageMoment] {
        defer { landed = next; completed = nextCompleted }
        // Fewer stations than before is a new run of the same play: start over from this read.
        guard let before = landed, before.isSubset(of: next) else {
            if landed != nil { acted = []; tookPart = false }
            return []
        }
        let own = next.subtracting(before).intersection(acted)
        acted.subtract(own)
        var moments: [UsageMoment] = []
        if !own.isEmpty {
            if before.isEmpty { moments.append(.routeStarted(play)) }
            moments += own.sorted().map { .stopReached(play, stationID: $0) }
            tookPart = true
        }
        if nextCompleted, !completed, tookPart { moments.append(.routeFinished(play)) }
        return moments
    }
}

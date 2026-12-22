import Foundation

/// One queued event, in the mini-program `normalizePayload` shape. No openid, device id, or free text.
public struct AnalyticsQueuedEvent: Codable, Equatable {
    public let eventName: String
    public let anonymousId: String
    public let actorScope: String
    public let sessionId: String
    public let source: String
    public let pagePath: String
    public let bizType: String
    public let bizId: Int?
    public let cityCode: String
    public let propertiesJson: String
    public let idempotencyKey: String
    public let occurredAt: String
    /// r17-L04 self-check: batches the server answered but did not take ("refused") that carried this event.
    /// Local only: never sent and ignored when matching a reply to its queued event. Old stored queues decode it as nil.
    public var tries: Int? = nil

    /// The event without its local retry count, so a counted copy still matches its in-flight snapshot.
    var identity: AnalyticsQueuedEvent { var copy = self; copy.tries = nil; return copy }

    var wire: PlayWireValue {
        .object(["eventName": .string(eventName), "anonymousId": .string(anonymousId), "actorScope": .string(actorScope),
                 "sessionId": .string(sessionId), "source": .string(source), "pagePath": .string(pagePath),
                 "bizType": .string(bizType), "bizId": bizId.map { .int($0) } ?? .null, "cityCode": .string(cityCode),
                 "propertiesJson": .string(propertiesJson), "idempotencyKey": .string(idempotencyKey), "occurredAt": .string(occurredAt)])
    }
}

/// r17-L04 self-check: what the server said about one batch, in `analytics.js postBatch` terms. Deploy order must not
/// matter: an app that ships before the server meets an older server that refuses a whole batch for one newer event
/// name (`code 500 "不支持的埋点事件：X"`) or has no endpoint (HTTP 4xx). Such refusals are counted per event and dropped
/// after `AnalyticsEventClient.maxRefusedTries`; a named event is dropped as a class. Offline, timeouts and 5xx are not counted.
public enum AnalyticsBatchOutcome: Equatable {
    /// Every event has a verdict: `accepted` plus `rejected[]` covers the batch. The batch leaves the queue.
    case settled
    /// The server answered without taking the batch. `unsupportedEvent` is the event name an older server refused.
    case refused(unsupportedEvent: String?)
    /// No usable answer: keep the batch, do not count it.
    case unknown

    public static func classify(envelope: PlayWireValue?, status: Int, count: Int) -> AnalyticsBatchOutcome {
        if (400..<500).contains(status) { return [401, 408, 429].contains(status) ? .unknown : .refused(unsupportedEvent: nil) }
        guard (200..<300).contains(status), let envelope, let code = envelope["code"].tolerantInteger else { return .unknown }
        guard code == 200 else { return code == 401 ? .unknown : .refused(unsupportedEvent: unsupportedEvent(envelope["msg"].text)) }
        let rejected: Int
        switch envelope["data"]["rejected"] { case .array(let rows): rejected = rows.count; default: rejected = 0 }
        guard let accepted = envelope["data"]["accepted"].integer, accepted + rejected == count else { return .refused(unsupportedEvent: nil) }
        return .settled
    }

    /// The event name in an older server's whole-batch refusal `不支持的埋点事件：<name>`.
    static func unsupportedEvent(_ message: String?) -> String? {
        let text = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["不支持的埋点事件：", "不支持的埋点事件:"] where text.hasPrefix(prefix) {
            let name = text.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
            if name.range(of: "^[A-Za-z0-9_]{1,64}$", options: .regularExpression) != nil { return name }
        }
        return nil
    }
}

/// Where the queue lives. Per-account key, as `p3_analytics_queue_v1:<account>`.
public protocol AnalyticsQueueStoring: AnyObject {
    /// Nil is "unreadable", never an empty queue.
    func load(accountID: Int) -> [AnalyticsQueuedEvent]?
    func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool
}

public final class AnalyticsDefaultsQueueStore: AnalyticsQueueStoring {
    public static let prefix = "p3_analytics_queue_v1"
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func load(accountID: Int) -> [AnalyticsQueuedEvent]? {
        guard let data = defaults.data(forKey: "\(Self.prefix):\(accountID)") else { return [] }
        return try? JSONDecoder().decode([AnalyticsQueuedEvent].self, from: data)
    }
    public func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool {
        guard let data = try? JSONEncoder().encode(queue) else { return false }
        defaults.set(data, forKey: "\(Self.prefix):\(accountID)")
        return defaults.data(forKey: "\(Self.prefix):\(accountID)") == data
    }
}

/// Port of `utils/analytics.js`: allow-listed events, a persisted queue of at most 100, batches of at most 50,
/// one batch in flight, and per-batch acknowledgement: `accepted` plus per-event `rejected[]` must cover the batch
/// (r17-L04; rejected events leave the queue and are not retried). A refused batch counts against each of its events and an
/// event refused `maxRefusedTries` times, older than the server's 14-day window, or named unsupported by the server is
/// dropped, so the queue never stalls whatever the deploy order. Built only when the player
/// grant admits `api/analytics/events/batch`; otherwise the app has no client and tracks nothing.
@MainActor public final class AnalyticsEventClient {
    public static let maxQueue = 100
    public static let maxBatch = 50
    public static let source = "ios_app"
    public static let maxRefusedTries = 3
    /// The server's `MAX_EVENT_AGE_MILLIS`: an older event can never be accepted.
    public static let maxEventAge: TimeInterval = 14 * 24 * 60 * 60
    public static let allowedEvents: Set<String> = [
        "search_submit", "content_view", "content_like", "content_favorite", "content_share", "signup_submit",
        "payment_success", "topic_publish_success", "activity_publish_success", "template_reuse", "coupon_verify",
        "withdrawal_submit", "solo_ticket_purchase", "play_arrive_success", "play_arrive_fallback", "node_abandon",
        "drop_shown", "citymap_view", "citymap_share", "track_record_start", "track_record_finish", "track_to_topic",
        "xp_alloc_done", "become_leader_cta", "play_rec_swap", "play_rec_accept",
        "finish_route_recommendation_shown", "finish_route_recommendation_click",
        "roam_start", "roam_poi_found", "roam_finish", "roam_route_story_shown", "roam_poi_meaning_shown",
        "roam_footprint_hint_shown", "roam_footprint_hint_dismissed", "roam_discover_reward_click",
        "roam_exploreday_reco_shown", "roam_exploreday_reco_click", "roam_share_channel", "roam_share_complete",
        "roam_share_fail", "square_share_complete", "square_share_fail", "chapter_blocks_parse_failed",
        "npc_profile_loaded", "npc_bubble_impression", "npc_chat_open", "npc_chat_submit", "npc_chat_complete", "npc_chat_cancel",
        "finish_offer_shown", "finish_offer_click",
        // r17-L04 make stuck visible (`PlayChapterAnalytics`), same names and fields as the mini program.
        "chapter_enter", "chapter_end_shown", "chapter_continue_tap", "tap_dead", "kit_fail",
        // r17-L22 feedback loop (same names as the mini program and the backend allow-list).
        "stage_issue_report", "play_start", "route_finish", "route_survey", "play_hide", "verdict_wait", "flow_dead_end", "client_error"
    ]

    private let accountID: Int
    private let store: any AnalyticsQueueStoring
    private let post: ([AnalyticsQueuedEvent]) async -> AnalyticsBatchOutcome
    /// False once the session that built this client is gone; late replies then touch nothing.
    private let isCurrent: () -> Bool
    private let now: () -> Date
    private let sessionID: String
    private var sequence = 0
    private var flushing = false
    /// Event names the server said it does not support; dropped and no longer queued in this process.
    private var droppedEvents: Set<String> = []

    public init(accountID: Int, store: any AnalyticsQueueStoring, isCurrent: @escaping () -> Bool,
                now: @escaping () -> Date = Date.init, post: @escaping ([AnalyticsQueuedEvent]) async -> AnalyticsBatchOutcome) {
        self.accountID = accountID; self.store = store; self.isCurrent = isCurrent; self.now = now; self.post = post
        sessionID = "s_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    /// `sanitizeProperties`: drop sensitive keys, nulls, long or contact-like strings, and credential/secret patterns.
    public static func sanitize(_ properties: [String: PlayWireValue]) -> [String: PlayWireValue] {
        let sensitive = "(phone|mobile|bank|card|identity|idcard|realname|name|email|address|location|latitude|longitude|openid|unionid|session|token|secret|password|passwd|authorization|bearer|cookie|credential|private_?key|api_?key|access_?key|passcode|otp|keyword|content|comment|message|reply|input|output|text|title|description)"
        var result: [String: PlayWireValue] = [:]
        for (key, value) in properties where key.range(of: sensitive, options: [.regularExpression, .caseInsensitive]) == nil {
            switch value {
            case .integer, .bool: result[key] = value
            case .number(let n) where n.isFinite: result[key] = value
            case .string(let s) where s.count <= 64:
                let mobile = s.range(of: "^1[3-9][0-9]{9}$", options: .regularExpression) != nil
                let email = s.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil
                let longDigits = s.range(of: "^[0-9]{15,19}$", options: .regularExpression) != nil
                let bearer = s.range(of: "^(Bearer|Basic)\\s+", options: [.regularExpression, .caseInsensitive]) != nil
                if !mobile && !email && !longDigits && !bearer { result[key] = value }
            default: break
            }
        }
        return result
    }

    static func occurredDate(_ text: String) -> Date? {
        let fractional = ISO8601DateFormatter(); fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }

    /// `pruneQueue`: drop events the server will never take (unsupported name, refused too often, past the age window).
    func pruned(_ queue: [AnalyticsQueuedEvent]) -> [AnalyticsQueuedEvent] {
        let cutoff = now().addingTimeInterval(-Self.maxEventAge)
        return queue.filter { event in
            !droppedEvents.contains(event.eventName) && (event.tries ?? 0) < Self.maxRefusedTries
                && (Self.occurredDate(event.occurredAt).map { $0 >= cutoff } ?? true)
        }
    }

    /// `track`: false when the event is not allow-listed, the queue is unreadable or full, or the key repeats.
    @discardableResult
    public func track(_ eventName: String, bizType: String = "", bizID: Int? = nil, pagePath: String,
                      properties: [String: PlayWireValue] = [:], idempotencyKey: String? = nil) -> Bool {
        guard Self.allowedEvents.contains(eventName), !droppedEvents.contains(eventName), isCurrent(),
              let stored = store.load(accountID: accountID) else { return false }
        var queue = pruned(stored)
        guard queue.count < Self.maxQueue else { return false }
        sequence += 1
        let date = now()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let json = (try? encoder.encode(PlayWireValue.object(Self.sanitize(properties)))).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let event = AnalyticsQueuedEvent(eventName: eventName, anonymousId: "", actorScope: "member:\(accountID)", sessionId: sessionID,
            source: Self.source, pagePath: pagePath, bizType: bizType, bizId: bizID, cityCode: "", propertiesJson: json,
            idempotencyKey: idempotencyKey ?? "\(eventName)_\(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased())",
            occurredAt: formatter.string(from: date))
        if queue.contains(where: { $0.eventName == event.eventName && $0.idempotencyKey == event.idempotencyKey }) {
            Task { await flush() }; return false
        }
        queue.append(event)
        guard store.save(queue, accountID: accountID) else { return false }
        Task { await flush() }
        return true
    }

    /// `flush`: drain in batches; each queued event is tried at most once per flush; an acknowledged batch leaves the queue.
    public func flush() async {
        guard !flushing, isCurrent() else { return }
        flushing = true
        defer { flushing = false }
        var attempted: [AnalyticsQueuedEvent] = []
        while isCurrent() {
            guard let stored = store.load(accountID: accountID) else { return }
            let latest = pruned(stored)
            if latest.count != stored.count { guard store.save(latest, accountID: accountID) else { return } }
            var tried = attempted
            let batch = Array(latest.filter { event in
                if let index = tried.firstIndex(of: event.identity) { tried.remove(at: index); return false }
                return true
            }.prefix(Self.maxBatch))
            guard !batch.isEmpty else { return }
            let snapshots = batch.map(\.identity)
            attempted += snapshots
            let outcome = await post(snapshots)
            guard isCurrent() else { return }
            if outcome == .unknown { continue }
            guard let current = store.load(accountID: accountID) else { return }
            var next: [AnalyticsQueuedEvent] = []
            if case .refused(let name?) = outcome, batch.contains(where: { $0.eventName == name }) {
                // An older server named the event it does not know: drop that class; the rest of the batch is not
                // counted and goes again this round (each pass drops at least one class, so this ends).
                droppedEvents.insert(name)
                attempted.removeLast(snapshots.count)
                next = current
            } else {
                var pending = snapshots
                for event in current {
                    guard let index = pending.firstIndex(of: event.identity) else { next.append(event); continue }
                    pending.remove(at: index)
                    if outcome == .settled { continue }
                    var counted = event
                    counted.tries = (event.tries ?? 0) + 1
                    next.append(counted)
                }
            }
            guard store.save(pruned(next), accountID: accountID) else { return }
        }
    }
}

/// U08-02 finish-route card events (`finish-route-recommendation.js trackProperties`).
public struct FinishRouteAnalyticsSource: Equatable {
    public let impressionID: String
    public let sourceActivityID: String?
    public let sourceTopicID: String?
    public let sourceRunID: String?

    /// `impressionSource`: one id ties a click to its impression.
    public init(activityID: Int?, topicID: Int?, runID: Int?, now: Date = Date()) {
        _ = now
        impressionID = "frr-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        sourceActivityID = activityID.map(String.init); sourceTopicID = topicID.map(String.init); sourceRunID = runID.map(String.init)
    }

    public func properties(mode: Int?) -> [String: PlayWireValue] {
        let text: (String?) -> PlayWireValue = { $0.map(PlayWireValue.string) ?? .null }
        return ["mode": mode.map { .int($0) } ?? .null, "placement": .string("play_finish"), "impressionId": .string(impressionID),
                "sourceActivityId": text(sourceActivityID), "sourceTopicId": text(sourceTopicID), "sourceRunId": text(sourceRunID)]
    }
}

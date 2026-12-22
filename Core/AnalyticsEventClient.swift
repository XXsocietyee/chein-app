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
/// event refused `maxRefusedTries` times, past the age window, or named unsupported by the server is
/// dropped, so the queue never stalls whatever the deploy order. Built only when the player
/// grant admits `api/analytics/events/batch`; otherwise the app has no client and tracks nothing.
@MainActor public final class AnalyticsEventClient {
    public static let maxQueue = 100
    public static let maxBatch = 50
    public static let source = "ios_app"
    public static let maxRefusedTries = 3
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
        "stage_enter", "hint_open", "stage_skip", "stage_issue_report", "material_view",
        "checkout_open", "checkout_profile_done", "pay_start", "pay_cancel", "pay_fail", "play_start", "route_finish"
    ]
    /// r17-L04 make stuck visible (`PlayChapterAnalytics`), same names and fields as the mini program. Not sendable yet:
    /// the server list this app is checked against (Tests/ContractChecks/fixtures/analytics_server_contract.json, the
    /// backend's ApiAnalyticsController) does not have them, and one unknown name refuses a whole batch. `track` refuses
    /// them until they move into `allowedEvents` together with that list.
    public static let awaitingServerEvents: Set<String> = ["chapter_enter", "chapter_end_shown", "chapter_continue_tap", "tap_dead", "kit_fail",
        // r17-L22 feedback loop (`PlayFeedbackLoop`): stage_issue_report, play_start and route_finish are already in
        // `allowedEvents`; these five are not on the server list yet and wait the same way.
        "route_survey", "play_hide", "verdict_wait", "flow_dead_end", "client_error"]
    /// Values the server list does not take yet inside an event it does take. The master / r16-z25 servers accept
    /// `stage_issue_report.issueKind` ALT_MATERIAL, NOT_FOUND, UNREADABLE and LOGIC_ERROR only; STUCK is new in r17 and an
    /// older server refuses the whole batch for it. `track` refuses these the same way as `awaitingServerEvents`; move
    /// a value out together with that server list.
    public static let awaitingServerValues: [String: [String: Set<String>]] = ["stage_issue_report": ["issueKind": ["STUCK"]]]

    static func awaitsServer(_ eventName: String, _ properties: [String: PlayWireValue]) -> Bool {
        guard let held = awaitingServerValues[eventName] else { return false }
        return held.contains { key, values in properties[key]?.text.map(values.contains) ?? false }
    }
    /// The server refuses a batch holding an event older than 14 days; one day of margin.
    static let maxAge: TimeInterval = 13 * 24 * 60 * 60

    public let accountID: Int
    private let store: any AnalyticsQueueStoring
    private let post: ([AnalyticsQueuedEvent]) async -> AnalyticsBatchOutcome
    /// False once the session that built this client is gone; late replies then touch nothing.
    private let isCurrent: () -> Bool
    /// st-privacy: the 使用数据 switch (`PrivacyAnalyticsGate`). False refuses new events; flush also waits while a
    /// signed-out choice is still unsent. Defaults to always-on so existing callers and tests keep their behaviour.
    private let mayTrack: () -> Bool
    private let mayFlush: () -> Bool
    private let now: () -> Date
    private let sessionID: String
    private var sequence = 0
    private var flushing = false
    /// Shrinks after a refused batch. The server refuses a whole batch for one bad event, so smaller batches let the
    /// good ones through; a delivered batch grows it back.
    private var batchLimit = AnalyticsEventClient.maxBatch
    /// Event names the server said it does not support; dropped and no longer queued in this process.
    private var droppedEvents: Set<String> = []

    public init(accountID: Int, store: any AnalyticsQueueStoring, isCurrent: @escaping () -> Bool,
                now: @escaping () -> Date = Date.init, mayTrack: @escaping () -> Bool = { true },
                mayFlush: @escaping () -> Bool = { true }, post: @escaping ([AnalyticsQueuedEvent]) async -> AnalyticsBatchOutcome) {
        self.accountID = accountID; self.store = store; self.isCurrent = isCurrent; self.now = now; self.post = post
        self.mayTrack = mayTrack; self.mayFlush = mayFlush
        sessionID = "s_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    /// A post that only says delivered or not: false is "no usable answer" (`.unknown`), never counted against an event.
    public convenience init(accountID: Int, store: any AnalyticsQueueStoring, isCurrent: @escaping () -> Bool,
                            now: @escaping () -> Date = Date.init, mayTrack: @escaping () -> Bool = { true },
                            mayFlush: @escaping () -> Bool = { true }, post: @escaping ([AnalyticsQueuedEvent]) async -> Bool) {
        self.init(accountID: accountID, store: store, isCurrent: isCurrent, now: now, mayTrack: mayTrack, mayFlush: mayFlush,
                  post: { batch -> AnalyticsBatchOutcome in await post(batch) ? .settled : .unknown })
    }

    /// The `/api/analytics/events/batch` body: `{events}` plus only the known batch attribution keys, so an event
    /// list can never be overwritten and no other field leaks in.
    public static let attributionKeys: Set<String> = ["platform", "appVersion", "region", "entryChannel", "testBuild"]
    public static func batchBody(_ events: [AnalyticsQueuedEvent], attribution: [String: PlayWireValue]) -> [String: PlayWireValue] {
        var body = attribution.filter { attributionKeys.contains($0.key) }
        body["events"] = .array(events.map(\.wire))
        return body
    }

    /// Batch fields from the same checked facts the diagnostics upload sends (`platform`, `appVersion`, `region`,
    /// `testBuild`). No `entryChannel`: the app has no channel source yet.
    public static func attribution(_ facts: MetricKitDiagnosticsUpload.AppFacts) -> [String: PlayWireValue] {
        var fields: [String: PlayWireValue] = ["platform": .string("ios"), "testBuild": .bool(facts.testBuild)]
        if let version = facts.appVersion { fields["appVersion"] = .string(version) }
        if let region = facts.region { fields["region"] = .string(region) }
        return fields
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

    /// `track`: false when the event is not allow-listed, the queue is unreadable or full, or the key repeats.
    @discardableResult
    public func track(_ eventName: String, bizType: String = "", bizID: Int? = nil, pagePath: String,
                      properties: [String: PlayWireValue] = [:], idempotencyKey: String? = nil) -> Bool {
        // The server ties these two to a registration of the same activity or topic and refuses the batch otherwise.
        if ["signup_submit", "payment_success"].contains(eventName),
           bizID == nil || (properties["registrationId"]?.integer ?? 0) <= 0 { return false }
        guard Self.allowedEvents.contains(eventName), !Self.awaitsServer(eventName, properties), !droppedEvents.contains(eventName), isCurrent(),
              mayTrack(), var queue = store.load(accountID: accountID).map(pruned),
              queue.count < Self.maxQueue else { return false }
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

    /// st-privacy: 使用数据 turned off. Waiting events are dropped, never sent later. False when the store did not save.
    @discardableResult
    public func dropQueued() -> Bool { store.save([], accountID: accountID) }

    /// `flush`: drain in batches; each queued event is tried at most once per flush; an acknowledged batch leaves the queue.
    public func flush() async {
        guard !flushing, isCurrent(), mayFlush() else { return }
        flushing = true
        defer { flushing = false }
        var attempted: [AnalyticsQueuedEvent] = []
        var refusals = 0
        while isCurrent(), mayFlush() {
            guard let stored = store.load(accountID: accountID) else { return }
            let latest = pruned(stored)
            if latest.count != stored.count, !store.save(latest, accountID: accountID) { return }
            var tried = attempted
            let batch = Array(latest.filter { event in
                if let index = tried.firstIndex(of: event.identity) { tried.remove(at: index); return false }
                return true
            }.prefix(batchLimit))
            guard !batch.isEmpty else { return }
            let snapshots = batch.map(\.identity)
            attempted += snapshots
            let outcome = await post(snapshots)
            guard isCurrent() else { return }
            if case .refused(let name?) = outcome, batch.contains(where: { $0.eventName == name }) {
                // r17-L04: an older server named the event it does not know: drop that class; the rest of the batch is
                // not counted and goes again this round (each pass drops at least one class, so this ends).
                droppedEvents.insert(name)
                attempted.removeLast(snapshots.count)
                guard let current = store.load(accountID: accountID), store.save(pruned(current), accountID: accountID) else { return }
                continue
            }
            if outcome == .settled {
                batchLimit = min(Self.maxBatch, batchLimit * 2)
            } else {
                batchLimit = max(1, batch.count / 2)
                refusals += 1
            }
            if outcome != .unknown {
                guard let current = store.load(accountID: accountID) else { return }
                var next: [AnalyticsQueuedEvent] = []
                var pending = snapshots
                for event in current {
                    guard let index = pending.firstIndex(of: event.identity) else { next.append(event); continue }
                    pending.remove(at: index)
                    if outcome == .settled { continue }
                    var counted = event
                    counted.tries = (event.tries ?? 0) + 1
                    next.append(counted)
                }
                guard store.save(pruned(next), accountID: accountID) else { return }
            }
            if refusals >= 3 { return } // Offline or a bad stretch: the next flush goes on.
        }
    }

    /// `pruneQueue` (r17-L04): drop events the server will never take (unsupported name, refused too often, past the age window).
    func pruned(_ queue: [AnalyticsQueuedEvent]) -> [AnalyticsQueuedEvent] {
        queue.filter { event in
            !droppedEvents.contains(event.eventName) && (event.tries ?? 0) < Self.maxRefusedTries && !expired(event)
        }
    }

    private func expired(_ event: AnalyticsQueuedEvent) -> Bool {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: event.occurredAt) else { return false }
        return now().timeIntervalSince(date) > Self.maxAge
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

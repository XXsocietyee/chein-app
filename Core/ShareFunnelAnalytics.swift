import Foundation

/// One step of the share funnel: share_created → link_opened → detail_visible → run_started.
/// Only link kinds, public content ids and channel names travel; never a token, team code, member id or name.
public enum ShareFunnelStep: Equatable {
    /// `kind` is the link kind (`topic`, `event`, …); `publicID` the topic / recap / stamp id (nil for event and team).
    case shareCreated(kind: String, publicID: Int?, channel: String)
    /// `source` is `universal_link` or `url`.
    case linkOpened(kind: String, publicID: Int?, source: String)
    case detailVisible(page: String, id: Int?, entryChannel: String)
    case runStarted(topicID: Int?, activityID: Int?, entryChannel: String)
}

public struct ShareFunnelPayload: Equatable {
    public let eventName: String
    public let bizType: String
    public let bizID: Int?
    public let pagePath: String
    public let properties: [String: PlayWireValue]
    /// The B06 event-level `entryChannel`; nil unless attribution (`platformMetrics`) is on.
    public let entryChannel: String?
}

public enum ShareFunnelAnalytics {
    public static let shareLinkChannel = "share_link"
    public static let inAppChannel = "in_app"

    /// `attribution` is the server flag `platformMetrics`: only then does the event carry `entryChannel`.
    public static func payload(_ step: ShareFunnelStep, attribution: Bool) -> ShareFunnelPayload {
        switch step {
        case .shareCreated(let kind, let id, let channel):
            return ShareFunnelPayload(eventName: "share_created", bizType: bizType(kind), bizID: positive(id), pagePath: "/share/" + code(kind),
                                      properties: ["link_type": .string(code(kind)), "channel": .string(code(channel))], entryChannel: nil)
        case .linkOpened(let kind, let id, let source):
            return ShareFunnelPayload(eventName: "link_opened", bizType: bizType(kind), bizID: positive(id), pagePath: "/share/" + code(kind),
                                      properties: ["link_type": .string(code(kind)), "open_source": .string(code(source)),
                                                   "entry_channel": .string(shareLinkChannel)],
                                      entryChannel: attribution ? shareLinkChannel : nil)
        case .detailVisible(let page, let id, let entry):
            return ShareFunnelPayload(eventName: "detail_visible", bizType: bizType(page: page), bizID: positive(id), pagePath: "/" + code(page),
                                      properties: ["page": .string(code(page)), "entry_channel": .string(code(entry))],
                                      entryChannel: attribution ? code(entry) : nil)
        case .runStarted(let topic, let activity, let entry):
            let id = positive(activity) ?? positive(topic)
            return ShareFunnelPayload(eventName: "run_started", bizType: positive(activity) == nil ? "topic" : "activity", bizID: id,
                                      pagePath: "/pages/play/index", properties: ["entry_channel": .string(code(entry))],
                                      entryChannel: attribution ? code(entry) : nil)
        }
    }

    /// The B06 channel code rule `[a-z0-9][a-z0-9_.:-]{0,39}`: lower-cased, anything else becomes `_`, cut to 40.
    public static func code(_ raw: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789_.:-")
        var text = String(raw.lowercased().map { allowed.contains($0) ? $0 : "_" }.prefix(40))
        while let first = text.first, !(first.isLetter || first.isNumber) { text.removeFirst() }
        return text.isEmpty ? "unknown" : text
    }

    private static func positive(_ id: Int?) -> Int? { id.flatMap { $0 > 0 ? $0 : nil } }

    private static func bizType(_ kind: String) -> String {
        switch kind {
        case "event": "activity"
        case "topic": "topic"
        case "recap": "recap"
        case "stamp": "stamp"
        case "team": "team"
        default: "share"
        }
    }

    private static func bizType(page: String) -> String {
        switch page {
        case "activity-detail": "activity"
        case "topic-detail": "topic"
        case "club-detail": "club"
        default: "page"
        }
    }
}

/// Remembers the last content opened from a share link, so a run started from it is attributed to `share_link`.
/// In memory only, one entry, 24 hours; each run scope reports `run_started` once per app launch.
public struct ShareFunnelAttribution {
    public static let window: TimeInterval = 24 * 60 * 60
    private var opened: (topicID: Int?, activityID: Int?, at: Date)?
    private var started: Set<String> = []

    public init() {}

    public mutating func noteOpened(topicID: Int?, activityID: Int?, at date: Date) {
        guard topicID != nil || activityID != nil else { return }
        opened = (topicID, activityID, date)
    }

    /// The entry channel for a run of this scope, or nil when this scope already reported a start.
    public mutating func runStarted(topicID: Int?, activityID: Int?, at date: Date) -> String? {
        let key = "\(topicID ?? 0):\(activityID ?? 0)"
        guard started.insert(key).inserted else { return nil }
        guard let opened, date.timeIntervalSince(opened.at) >= 0, date.timeIntervalSince(opened.at) <= Self.window else {
            return ShareFunnelAnalytics.inAppChannel
        }
        let topicMatch = topicID != nil && opened.topicID == topicID
        let activityMatch = activityID != nil && opened.activityID == activityID
        return topicMatch || activityMatch ? ShareFunnelAnalytics.shareLinkChannel : ShareFunnelAnalytics.inAppChannel
    }
}

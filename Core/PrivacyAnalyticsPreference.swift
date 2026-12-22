import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// ui-1 st-privacy (WIP). 隐私与定位 › 你的数据 › 使用数据.
// Backend contract (open draft, not live, not on TEST):
//   POST /api/privacy/analytics/state (no body)              → { enabled, changedAt (ms or null), source: DEFAULT | MEMBER }
//   POST /api/privacy/analytics/set   { "enabled": Bool }     → same answer
//   errors: ANALYTICS_LOGIN_REQUIRED, ANALYTICS_ENABLED_REQUIRED, ANALYTICS_PREFERENCE_UNAVAILABLE (try again); 20 changes a minute.
// Both paths are refused by the reviewed allowlist today ("/api/privacy/" is in backendAbsentGrantPaths); until a
// reviewer admits them every call ends as `.notOffered` and the row stays hidden.

public struct PrivacyAnalyticsState: Equatable, Sendable {
    public enum Source: String, Sendable { case `default` = "DEFAULT", member = "MEMBER" }
    public let enabled: Bool
    /// Milliseconds since 1970; nil when the server sends null.
    public let changedAt: Int?
    public let source: Source

    public init(enabled: Bool, changedAt: Int?, source: Source) {
        self.enabled = enabled; self.changedAt = changedAt; self.source = source
    }

    /// Only an exact JSON boolean `enabled` and a known `source` make an answer.
    public init?(_ data: PlayWireValue) {
        guard let enabled = data["enabled"].bool, let raw = data["source"].text, let source = Source(rawValue: raw) else { return nil }
        let changed = data["changedAt"]
        if changed == .null { changedAt = nil }
        else if let ms = changed.integer, ms >= 0 { changedAt = ms }
        else { return nil }
        self.enabled = enabled; self.source = source
    }
}

public enum PrivacyAnalyticsReply: Equatable, Sendable {
    case state(PrivacyAnalyticsState)
    /// Route refused by the allowlist, 404, or an answer this build cannot read: hide the switch, never show an error.
    case notOffered
    case loginRequired
    /// ANALYTICS_PREFERENCE_UNAVAILABLE, network or 5xx: the switch goes back, try again. (The 20-a-minute limit is
    /// counted on the page, `PrivacyUsageWindow`, so the 21st change never leaves the phone.)
    case tryAgain

    public static func classify(envelope: PlayWireValue?, status: Int) -> PrivacyAnalyticsReply {
        if status == 404 { return .notOffered }
        let code = envelope?["code"].tolerantInteger
        let errorCode = envelope?["errorCode"].text ?? envelope?["data"]["errorCode"].text
        if status == 401 || code == 401 || errorCode == "ANALYTICS_LOGIN_REQUIRED" { return .loginRequired }
        if errorCode == "ANALYTICS_PREFERENCE_UNAVAILABLE" || errorCode == "ANALYTICS_ENABLED_REQUIRED" { return .tryAgain }
        guard (200..<300).contains(status), let envelope, let code else { return .tryAgain }
        if code == 404 { return .notOffered }
        guard code == 200 else { return .tryAgain }
        guard let state = PrivacyAnalyticsState(envelope["data"]) else { return .notOffered }
        return .state(state)
    }
}

extension PlayerGapService {
    public static let privacyAnalyticsPaths: Set<String> = ["api/privacy/analytics/state", "api/privacy/analytics/set"]

    public func privacyAnalyticsState() async -> PrivacyAnalyticsReply {
        await privacyAnalytics("api/privacy/analytics/state", json: [:])
    }

    public func privacyAnalyticsSet(enabled: Bool) async -> PrivacyAnalyticsReply {
        await privacyAnalytics("api/privacy/analytics/set", json: ["enabled": .bool(enabled)])
    }

    private func privacyAnalytics(_ path: String, json: [String: PlayWireValue]) async -> PrivacyAnalyticsReply {
        guard let request = try? makeRequest(path, method: "POST", json: json) else { return .notOffered }
        guard let (envelope, status) = await sendRaw(request) else { return .tryAgain }
        return PrivacyAnalyticsReply.classify(envelope: envelope, status: status)
    }
}

/// The one gate in front of usage events (`AnalyticsEventClient.track` and `.flush`).
///
/// - A member's choice is kept per account id, so one member's choice never reaches the next (sign-out or an account
///   change reads another key; nothing is copied across).
/// - A signed-out person's choice is kept on the phone (`device`) and marked unsent. Right after sign-in it is sent with
///   `/set` before any waiting event: while it is unsent, `mayFlush` is false for every account.
/// - Off means: `mayTrack` false at once, and the caller drops the waiting queue (`AnalyticsEventClient.dropQueued`).
/// - No choice anywhere = the server default; the app keeps sending as it does today.
@MainActor public final class PrivacyAnalyticsGate {
    public static let shared = PrivacyAnalyticsGate(defaults: .standard)
    static let memberPrefix = "privacy_analytics_member_v1"
    static let deviceKey = "privacy_analytics_device_v1"
    static let deviceUnsentKey = "privacy_analytics_device_unsent_v1"

    private let defaults: UserDefaults
    public init(defaults: UserDefaults) { self.defaults = defaults }

    /// Called by the client on every event and every flush.
    public func mayTrack(accountID: Int) -> Bool {
        if deviceUnsent, let device = deviceChoice { return device }
        return memberChoice(accountID) ?? true
    }

    public func mayFlush(accountID: Int) -> Bool { !deviceUnsent && mayTrack(accountID: accountID) }

    public func memberChoice(_ accountID: Int) -> Bool? {
        defaults.object(forKey: "\(Self.memberPrefix):\(accountID)") as? Bool
    }

    public var deviceChoice: Bool? { defaults.object(forKey: Self.deviceKey) as? Bool }
    public var deviceUnsent: Bool { defaults.bool(forKey: Self.deviceUnsentKey) }

    /// The server's answer for this member (state read or a confirmed set).
    public func recordServer(_ state: PrivacyAnalyticsState, accountID: Int) {
        defaults.set(state.enabled, forKey: "\(Self.memberPrefix):\(accountID)")
    }

    /// Signed out: kept on the phone until the next sign-in.
    public func recordSignedOut(_ enabled: Bool) {
        defaults.set(enabled, forKey: Self.deviceKey)
        defaults.set(true, forKey: Self.deviceUnsentKey)
    }

    /// After the post-sign-in `/set` succeeded: the phone's choice now belongs to that member only.
    public func deviceChoiceSent(_ state: PrivacyAnalyticsState, accountID: Int) {
        recordServer(state, accountID: accountID)
        defaults.removeObject(forKey: Self.deviceKey)
        defaults.removeObject(forKey: Self.deviceUnsentKey)
    }
}

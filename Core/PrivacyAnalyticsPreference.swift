import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// 隐私与定位 › 你的数据 › 使用数据. The switch is OFF until the person turns it on (coordinator 2026-12-22): without that
// choice the app queues and sends no usage event, signed in or not.
// Backend contract (chengyin #469, docs/api/analytics-opt-out.md, on master since 2026-12-22, ApiPrivacyAnalyticsController):
//   POST /api/privacy/analytics/state (no body)              → { enabled, changedAt (ms, date text or null), source: DEFAULT | MEMBER }
//   POST /api/privacy/analytics/set   { "enabled": Bool }     → same answer
//   errors: ANALYTICS_LOGIN_REQUIRED, ANALYTICS_ENABLED_REQUIRED, ANALYTICS_PREFERENCE_UNAVAILABLE (try again); 20 changes a minute.
// `source: DEFAULT` is the server's own setting for a member who never chose. It is not this person's choice, so the app
// reads it as off whatever `enabled` says.
// Release admits both paths for the signed-in member's own token (`ReleaseReviewedRouteAdmission.signedInRawRoutes`, exact
// bodies). A server that does not answer them (an older one: 404 or an unreadable answer) hides the row and nothing is sent.

public struct PrivacyAnalyticsState: Equatable, Sendable {
    public enum Source: String, Sendable { case `default` = "DEFAULT", member = "MEMBER" }
    public let enabled: Bool
    /// Milliseconds since 1970; nil when the server sends null or date text.
    public let changedAt: Int?
    public let source: Source

    public init(enabled: Bool, changedAt: Int?, source: Source) {
        self.enabled = enabled; self.changedAt = changedAt; self.source = source
    }

    /// Only an exact JSON boolean `enabled` and a known `source` make an answer.
    public init?(_ data: PlayWireValue) {
        guard let enabled = data["enabled"].bool, let raw = data["source"].text, let source = Source(rawValue: raw) else { return nil }
        // The server sends the time as date text (QA-443), its document says a number. Nothing decides by it, so any other
        // form is "no time" and never makes the answer unreadable.
        if let ms = data["changedAt"].integer, ms >= 0 { changedAt = ms } else { changedAt = nil }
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

    /// Whether the switch can work on this host: Release admits the route (the reviewed list, with the body `set` sends).
    /// The signed-out row asks this too, so nobody turns on what a member could not turn off again.
    public static func offersPrivacyAnalytics(baseURL: URL?) -> Bool {
        guard baseURL != nil else { return false } // no API host: nothing could be read or sent
        let set = "api/privacy/analytics/set"
        return TestHostOnlyRouteAdmission.admitsSignedInRoute(relative: set, method: "POST")
            || ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: set, method: "POST", body: Data(#"{"enabled":false}"#.utf8))
            || ChinaReviewedRouteCapability.offersFeature("/" + set, baseURL: baseURL)
    }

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
/// - No choice anywhere = off. Only the person's own choice turns it on; a server `DEFAULT` never does.
/// - A stored "on" counts only on a host that offers the switch. Without that, a tester who goes from a TEST build to the
///   store version would send events with no switch to stop them.
@MainActor public final class PrivacyAnalyticsGate {
    public static let shared = PrivacyAnalyticsGate(defaults: .standard)
    static let memberPrefix = "privacy_analytics_member_v1"
    static let deviceKey = "privacy_analytics_device_v1"
    static let deviceUnsentKey = "privacy_analytics_device_unsent_v1"

    private let defaults: UserDefaults
    public init(defaults: UserDefaults) { self.defaults = defaults }

    /// Called by the client on every event and every flush.
    public func mayTrack(accountID: Int, baseURL: URL?) -> Bool {
        guard PlayerGapService.offersPrivacyAnalytics(baseURL: baseURL) else { return false }
        if deviceUnsent, let device = deviceChoice { return device }
        return memberChoice(accountID) ?? false
    }

    public func mayFlush(accountID: Int, baseURL: URL?) -> Bool {
        !deviceUnsent && mayTrack(accountID: accountID, baseURL: baseURL)
    }

    public func memberChoice(_ accountID: Int) -> Bool? {
        defaults.object(forKey: "\(Self.memberPrefix):\(accountID)") as? Bool
    }

    public var deviceChoice: Bool? { defaults.object(forKey: Self.deviceKey) as? Bool }
    public var deviceUnsent: Bool { defaults.bool(forKey: Self.deviceUnsentKey) }

    /// The server's answer for this member (state read or a confirmed set). `DEFAULT` = no choice made, which is off.
    public func recordServer(_ state: PrivacyAnalyticsState, accountID: Int) {
        guard state.source == .member else { forgetMember(accountID); return }
        defaults.set(state.enabled, forKey: "\(Self.memberPrefix):\(accountID)")
    }

    public func forgetMember(_ accountID: Int) {
        defaults.removeObject(forKey: "\(Self.memberPrefix):\(accountID)")
    }

    /// `/set` failed. A failed "on" goes back to what was stored. A failed "off" never brings an earlier "on" back: the
    /// person said no, so nothing is sent until a later read gives the member's choice.
    public func setFailed(wanted: Bool, previous: Bool?, accountID: Int) {
        guard let previous else { forgetMember(accountID); return }
        defaults.set(wanted && previous, forKey: "\(Self.memberPrefix):\(accountID)")
    }

    /// Signed out: kept on the phone until the next sign-in.
    public func recordSignedOut(_ enabled: Bool) {
        defaults.set(enabled, forKey: Self.deviceKey)
        defaults.set(true, forKey: Self.deviceUnsentKey)
    }

    /// After the post-sign-in `/set` succeeded: the phone's choice now belongs to that member only.
    public func deviceChoiceSent(_ state: PrivacyAnalyticsState, accountID: Int) {
        recordServer(state, accountID: accountID)
        forgetDevice()
    }

    /// A choice made after sign-in replaces an unsent one from before it, so the older one never goes out later.
    public func forgetDevice() {
        defaults.removeObject(forKey: Self.deviceKey)
        defaults.removeObject(forKey: Self.deviceUnsentKey)
    }
}

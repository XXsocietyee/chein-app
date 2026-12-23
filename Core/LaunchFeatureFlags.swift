import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Mini-program app.js loadFeatureFlags: POST /api/config/features (anonymous, token optional,
/// 6 s timeout) on every launch, after sign-in and when the account changes. Only an exact
/// JSON true enables a flag; anything else stays off. A response that arrives after the
/// account or token changed is discarded.
public struct LaunchFeatureFlags: Equatable {
    public static let knownKeys = ["drops", "roamDemoPois", "finishNearbyRoute", "clubMembership", "roamNpcEvent", "roamNpcChat",
                                   "shopNpcChat", "shopNpcVoice", "shopNpcVoiceAvailable", "merchantNpcChat", "communityPostRead", "communityPostWrite",
                                   "externalGames",
                                   "personalDataCopy",
                                   // Backend ApiConfigController also sends these; MP shezhi.js:68 / participation-detail:204 read them.
                                   "userInvoice", "freeExploreBundle", "merchantDeskProducts",
                                   // Club loop (ClubLoopFeature): RSVP, calendar feed, meetup check-in, pick-up teams.
                                   "clubRsvp", "clubCalendarFeed", "clubMeetupCheckin", "pickupTeams",
                                   // club-event-ops: series dates in the leader's own zone (`timezone` on create / update-future).
                                   "clubEventTimezone",
                                   // be-platform: chengyin #423 (MetricKit upload) and #416 (analytics batch attribution).
                                   "appDiagnostics", "platformMetrics",
                                   // r17-L12 / L25: default-on 完成页「下一条路线」 kill switch.
                                   "finishNextRoute",
                                   // BRIEF-5 city-channel: City Orienteering's own channel (people here, invites, team); off by default.
                                   "playTogether",
                                   // chengyin docs/api/account-link.md: phone linking. The server does not send it yet, so it is off.
                                   AccountPhoneLinkContract.featureFlagKey,
                                   // chengyin docs/api/password-sign-in.md: phone number and password. The server does not send it yet, so it is off.
                                   PasswordSignInContract.featureFlagKey]
    /// Default-on flags (r17-L12): on unless the server sends an exact JSON `false`
    /// (mini-program `finish-route-recommendation.isEnabled`: `!(features && features.finishNextRoute === false)`).
    public static let defaultOnKeys: Set<String> = ["finishNextRoute"]
    public let enabled: Set<String>
    /// Known keys the server sent as an exact JSON `false`. Only default-on flags read it.
    public let explicitlyOff: Set<String>
    public static let allOff = LaunchFeatureFlags(enabled: [])
    public init(enabled: Set<String>, explicitlyOff: Set<String> = []) {
        self.enabled = enabled.intersection(Self.knownKeys)
        self.explicitlyOff = explicitlyOff.intersection(Self.knownKeys).subtracting(self.enabled)
    }
    public func isOn(_ key: String) -> Bool { enabled.contains(key) }
    /// A default-on flag: true unless the server explicitly switched it off.
    public func isNotSwitchedOff(_ key: String) -> Bool { !explicitlyOff.contains(key) }

    public static func decode(_ data: Data) throws -> LaunchFeatureFlags {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = root["code"] as? NSNumber, CFGetTypeID(code) != CFBooleanGetTypeID(), code.intValue == 200 else {
            throw APIError.malformedResponse
        }
        guard let values = root["data"] as? [String: Any] else { return .allOff }
        let on = values.compactMap { key, value -> String? in
            guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID(), number.boolValue else { return nil }
            return key
        }
        let off = values.compactMap { key, value -> String? in
            guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID(), !number.boolValue else { return nil }
            return key
        }
        return LaunchFeatureFlags(enabled: Set(on), explicitlyOff: Set(off))
    }
}

public enum LaunchFeatureFlagsOutcome: Equatable {
    case loaded(LaunchFeatureFlags)
    /// Endpoint not on the reviewed allowlist, no configuration, or a failed/late read: all flags off.
    case unavailable
}

public enum LaunchFeatureFlagsMountState: Equatable {
    case unmountedAllowlistPending
    case loaded([String: Bool])
    case failed

    public func isEnabled(_ flag: String) -> Bool {
        guard case let .loaded(flags) = self, LaunchFeatureFlags.knownKeys.contains(flag) else {
            return false
        }
        return flags[flag] == true
    }

    public var statusNotice: String {
        switch self {
        case .unmountedAllowlistPending:
            return "功能开关待接入白名单"
        case .loaded:
            return "功能开关已加载"
        case .failed:
            return "功能开关加载失败，已回退默认关闭"
        }
    }

    public static func fromOutcome(_ outcome: LaunchFeatureFlagsOutcome, approved: Bool = false) -> LaunchFeatureFlagsMountState {
        guard approved else { return .unmountedAllowlistPending }
        switch outcome {
        case let .loaded(flags):
            var values: [String: Bool] = [:]
            for key in LaunchFeatureFlags.knownKeys {
                values[key] = flags.isOn(key)
            }
            return .loaded(values)
        case .unavailable:
            return .failed
        }
    }
}

public struct PrivacyGuideSummaryItem: Equatable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String

    public init(id: String, title: String, detail: String) {
        self.id = id
        self.title = title
        self.detail = detail
    }
}

public struct PrivacyGuideSummaryPresentation: Equatable {
    public static let defaultItems: [PrivacyGuideSummaryItem] = [
        PrivacyGuideSummaryItem(
            id: "collection_scope",
            title: "信息收集范围",
            detail: "仅在提供剧本组局、漫游打卡与账号安全服务所必需的范围内收集基础账号信息。"
        ),
        PrivacyGuideSummaryItem(
            id: "permission_usage",
            title: "权限使用说明",
            detail: "位置、相册与通知等系统权限仅在对应功能触发时申请，拒绝授权不影响基础浏览。"
        ),
        PrivacyGuideSummaryItem(
            id: "revoke_and_deregister",
            title: "撤回同意与注销入口",
            detail: "可随时在设置与隐私保护页面撤回位置、营销授权或发起账号注销申请。"
        ),
        PrivacyGuideSummaryItem(
            id: "play_records",
            title: "游玩记录与报错",
            detail: "游玩中的章节进度、答题与提示次数、问题反馈和报错只用于修复与改进玩法；结局占比只按全城汇总展示；角色消息与来电卡均为预设台词，合成配音会标注「AI 合成」。"
        )
    ]

    public let items: [PrivacyGuideSummaryItem]
    public let pendingBundledSourceNotice: String

    public init(
        items: [PrivacyGuideSummaryItem] = PrivacyGuideSummaryPresentation.defaultItems,
        pendingBundledSourceNotice: String = "完整隐私保护指引正文待法务终稿内置，当前展示核心合规摘要。"
    ) {
        self.items = items
        self.pendingBundledSourceNotice = pendingBundledSourceNotice
    }
}

public final class LaunchFeatureFlagsReader {
    public static let path = "api/config/features"
    private let configuration: APIConfiguration?
    private let transport: HTTPTransport?
    private let approved: Bool
    private let currentIdentity: () -> String?

    /// `approved` must come from the reviewed per-market endpoint allowlist; it is false today.
    public init(configuration: APIConfiguration?, transport: HTTPTransport?, approved: Bool, currentIdentity: @escaping () -> String?) {
        self.configuration = configuration; self.transport = transport; self.approved = approved; self.currentIdentity = currentIdentity
    }

    public static func request(baseURL: URL, token: String?) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path), timeoutInterval: 6)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token, AuthRequestBuilder.isValidToken(token) { request.setValue(token, forHTTPHeaderField: "Authorization") }
        return request
    }

    public func load(token: String?) async -> LaunchFeatureFlagsOutcome {
        guard approved, let configuration, let transport else { return .unavailable }
        let identity = currentIdentity()
        do {
            let (data, status) = try await transport.send(Self.request(baseURL: configuration.baseURL, token: token))
            guard status == 200, currentIdentity() == identity else { return .unavailable }
            return .loaded(try LaunchFeatureFlags.decode(data))
        } catch { return .unavailable }
    }
}

/// r17-L12 完成页「下一条路线」 remote kill switch (`feature.flag.finishNextRoute`). Default on: a missing flag, a
/// failed or unavailable flag read, or anything but an exact `false` keeps the server `nextRoute` card. The card itself
/// is still only what the run report sends; this gate never invents one.
public enum PlayFinishNextRouteGate {
    public static func allows(_ outcome: LaunchFeatureFlagsOutcome?) -> Bool {
        guard case .loaded(let flags)? = outcome else { return true }
        return flags.isNotSwitchedOff("finishNextRoute")
    }
}

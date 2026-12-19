import Foundation
import CheinRoute

/// Session plumbing for the creator studio and collectible providers (chengyin #421 / #427 / #425 / #435).
/// Everything is behind `POST /api/config/features`; a failed, refused or late read keeps the features off.
extension AppSession {
    /// The server flags, read at most once a minute per account (the read itself is the G6 reader:
    /// China runtime only, production only when the reviewed allowlist admits it).
    func creatorFeatureFlags() async -> LaunchFeatureFlags {
        let token = g6Token()
        if let cached = CreatorFeatureFlagCache.shared.flags(for: self, token: token) { return cached }
        guard let reader = g6FeatureFlagsReader() else { return .allOff }
        guard case .loaded(let flags) = await reader.load(token: token), g6Token() == token else { return .allOff }
        CreatorFeatureFlagCache.shared.store(flags, for: self, token: token)
        return flags
    }

    /// A client for one flag-gated feature on the current account; nil without an API configuration.
    func featureAPIClient(flag: String) -> FeatureAPIClient? {
        guard let configuration = regionalConfiguration?.apiConfiguration else { return nil }
        let token = g6Token()
        return FeatureAPIClient(baseURL: configuration.baseURL, transport: runtimeHTTPTransport, token: { token },
                                featureOn: { [weak self] in await self?.creatorFeatureFlags().isOn(flag) ?? false })
    }
}

@MainActor final class CreatorFeatureFlagCache {
    static let shared = CreatorFeatureFlagCache()
    static let lifetime: TimeInterval = 60
    private var entry: (session: ObjectIdentifier, token: String?, at: Date, flags: LaunchFeatureFlags)?

    func flags(for session: AppSession, token: String?, now: Date = Date()) -> LaunchFeatureFlags? {
        guard let entry, entry.session == ObjectIdentifier(session), entry.token == token,
              now.timeIntervalSince(entry.at) < Self.lifetime else { return nil }
        return entry.flags
    }
    func store(_ flags: LaunchFeatureFlags, for session: AppSession, token: String?, now: Date = Date()) {
        entry = (ObjectIdentifier(session), token, now, flags)
    }
    func clear() { entry = nil }
}

/// zh / en text for the stable failure codes (`tools/creators_collectibles_localizations.json`).
enum CreatorsCollectiblesCopy {
    static func text(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), locale: .current))
    }

    static func issue(_ issue: FeatureAPIIssue) -> CheinFieldIssue {
        let fallback = text("miniTemplate.issue." + issue.code)
        return CheinFieldIssue(field: issue.field, code: issue.code, message: issue.message.isEmpty ? fallback : issue.message)
    }

    static func creator<Value: Sendable>(_ error: Error) -> CheinFeatureResult<Value> {
        guard let failure = error as? FeatureAPIError else {
            return .failed(reason: MiniTemplateFailure.server.rawValue, message: text(MiniTemplateFailure.server.labelKey))
        }
        let reason = MiniTemplateFailure(failure)
        switch reason {
        case .featureOff: return .off
        case .signedOut: return .signedOut
        case .invalid:
            if !failure.issues.isEmpty { return .invalid(failure.issues.map(issue)) }
            return .failed(reason: reason.rawValue, message: failure.serverMessage ?? text(reason.labelKey))
        default:
            return .failed(reason: reason.rawValue, message: text(reason.labelKey))
        }
    }

    static func collectible<Value: Sendable>(_ error: Error) -> CheinFeatureResult<Value> {
        guard let failure = error as? FeatureAPIError else {
            return .failed(reason: CollectibleFailure.server.rawValue, message: text(CollectibleFailure.server.labelKey))
        }
        let reason = CollectibleFailure(failure)
        switch reason {
        case .disabled: return .off
        case .signedOut: return .signedOut
        case .notAvailable:
            let why = CollectibleFailure.availability(failure)?.rawValue ?? ""
            return .failed(reason: reason.rawValue, message: text(why.isEmpty ? reason.labelKey : "collectible.availability." + why))
        case .badRequest, .textRejected, .merchantDenied:
            // These name the field or the rule in the server's own words.
            return .failed(reason: reason.rawValue, message: failure.serverMessage ?? text(reason.labelKey))
        default:
            return .failed(reason: reason.rawValue, message: text(reason.labelKey))
        }
    }

    static func load<Value: Sendable>(_ error: Error, collectible: Bool) -> CheinLoad<Value> {
        let result: CheinFeatureResult<Value> = collectible ? self.collectible(error) : creator(error)
        switch result {
        case .failed(_, let message): return .failed(message: message)
        case .off: return .failed(message: text(collectible ? CollectibleFailure.disabled.labelKey : MiniTemplateFailure.featureOff.labelKey))
        case .signedOut: return .failed(message: text(MiniTemplateFailure.signedOut.labelKey))
        case .invalid(let issues): return .failed(message: issues.first?.message ?? "")
        case .done: return .failed(message: "")
        }
    }

    static func date(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: raw) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: raw)
    }

    static func iso(_ date: Date, timeZone: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: timeZone) ?? TimeZone(secondsFromGMT: 8 * 3600)
        return formatter.string(from: date)
    }
}

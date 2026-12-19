import Foundation

/// A field problem from a flag-gated feature write (the server's `issues[]`, or the same check run on device).
public struct CheinFieldIssue: Sendable, Equatable {
    /// Request path of the field, e.g. `stops[1].task.correctOption`.
    public var field: String
    /// Stable code, e.g. `STOP_TOO_CLOSE`.
    public var code: String
    /// Localized text for the page.
    public var message: String
    public init(field: String, code: String, message: String) { self.field = field; self.code = code; self.message = message }
}

/// Result of a write (or a read that pages branch on) for features behind a server flag from
/// `POST /api/config/features`. `off` = the flag is off: the entry stays hidden and nothing was sent.
public enum CheinFeatureResult<Value: Sendable>: Sendable {
    case done(Value)
    case invalid([CheinFieldIssue])
    case off
    case signedOut
    /// `reason` is a stable code (`notAtShop`, `versionConflict`, `consentRequired` …); `message` is localized.
    case failed(reason: String, message: String)
}

extension CheinFeatureResult: Equatable where Value: Equatable {}

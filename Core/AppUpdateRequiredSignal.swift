import Foundation

/// st-update (ui-1, 12-22): the update-needed cover. Every response that passes `URLSessionTransport` is classified
/// here; the native UI (CheinUI L15Account `L15AppUpdateGate`) listens for the two notifications by name, so neither
/// package imports the other.
///
/// Review on #712: a bare 426 (HTTP or business code) is NOT "this version is no longer served" on our server: single
/// old features answer 426 too (comments, square posts, chapter editing, after-care proofs, retired self-reported
/// hours), see `AuthChannelUpgradeRequiredTests.testOtherHTTPStatusesAndBusiness426DoNotAcquireUpgradeMeaning`. So:
/// - raise only when the answer is 426 (HTTP or business `code`) AND carries the app-wide marker
///   `errorCode == "APP_VERSION_UNSUPPORTED"` (confirmed by the backend lead on #712);
/// - clear only when a path that was refused succeeds again (public or storage addresses succeed whatever the
///   version, so another path's 2xx says nothing);
/// - every other answer leaves the state as it is.
/// Only the status, the URL path and the top-level `code` / `errorCode` are read: never a header, token, query or
/// other body field.
public enum AppUpdateRequiredSignal {
    /// Posted on the main queue when a response says this version is no longer served. No `userInfo`.
    public static let requiredName = Notification.Name("chein.appUpdate.required")
    /// Posted on the main queue when a refused path succeeds again. No `userInfo`.
    public static let clearedName = Notification.Name("chein.appUpdate.cleared")
    /// The app-wide marker the server adds to a version refusal.
    public static let marker = "APP_VERSION_UNSUPPORTED"

    public enum Verdict: Equatable, Sendable {
        /// 426 (HTTP or business) with the app-wide marker.
        case updateRequired
        /// A 2xx answer that is not a marked refusal. Clears only for a path that was refused.
        case succeeded
        /// Everything else, including a bare 426: leaves the state as it is.
        case unrelated
    }

    /// Bodies larger than this are not inspected (a refusal envelope is a few hundred bytes).
    static let inspectLimit = 64 * 1024

    public static func classify(status: Int, body: Data) -> Verdict {
        let envelope = markedEnvelope(body)
        if let envelope, status == 426 || envelope.code == 426 { return .updateRequired }
        return (200..<300).contains(status) ? .succeeded : .unrelated
    }

    /// The top-level `code` of a small JSON object whose top-level `errorCode` is the marker; nil otherwise.
    /// Parsed only when the body mentions the marker at all, so ordinary answers are never parsed twice.
    struct MarkedEnvelope: Equatable { let code: Int? }

    static func markedEnvelope(_ body: Data) -> MarkedEnvelope? {
        guard !body.isEmpty, body.count <= inspectLimit,
              body.range(of: Data(marker.utf8)) != nil,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              object["errorCode"] as? String == marker else { return nil }
        if let number = object["code"] as? Int { return MarkedEnvelope(code: number) }
        if let text = object["code"] as? String { return MarkedEnvelope(code: Int(text)) }
        return MarkedEnvelope(code: nil)
    }

    /// The refused paths, per process. Thread-safe: transports answer on any queue.
    final class Tracker: @unchecked Sendable {
        private let lock = NSLock()
        private var refused: Set<String> = []

        enum Change: Equatable { case raised, cleared, none }

        func record(_ verdict: Verdict, path: String) -> Change {
            let key = Self.key(path)
            lock.lock(); defer { lock.unlock() }
            switch verdict {
            case .updateRequired:
                refused.insert(key)
                return .raised
            case .succeeded:
                guard refused.contains(key) else { return .none }
                // A refused path is served again: the server accepts this version, so every refusal is over.
                refused.removeAll()
                return .cleared
            case .unrelated:
                return .none
            }
        }

        var refusedPaths: Set<String> { lock.lock(); defer { lock.unlock() }; return refused }

        static func key(_ path: String) -> String {
            var p = path.isEmpty ? "/" : path
            while p.count > 1, p.hasSuffix("/") { p.removeLast() }
            return p
        }
    }

    static let shared = Tracker()

    /// Classifies one response for `path` (the URL path, no query) and posts the matching notification.
    /// `tracker` and `center` are injectable for tests.
    public static func observe(status: Int, body: Data, path: String,
                               center: NotificationCenter = .default) {
        observe(status: status, body: body, path: path, tracker: shared, center: center)
    }

    static func observe(status: Int, body: Data, path: String, tracker: Tracker, center: NotificationCenter) {
        let name: Notification.Name
        switch tracker.record(classify(status: status, body: body), path: path) {
        case .raised: name = requiredName
        case .cleared: name = clearedName
        case .none: return
        }
        if Thread.isMainThread {
            center.post(name: name, object: nil)
        } else {
            DispatchQueue.main.async { center.post(name: name, object: nil) }
        }
    }
}

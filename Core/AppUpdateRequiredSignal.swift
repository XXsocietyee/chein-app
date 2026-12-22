import Foundation

/// st-update (ui-1, 12-22): the server refuses this app version with HTTP 426, or with the business code 426 inside a
/// normal JSON envelope (`{"code": 426, …}`, the same key `BackendErrorCatalog` maps to "update the app"). Every
/// response that passes `URLSessionTransport` is classified here; the native UI (CheinUI L15Account
/// `CheinAppUpdateGate`) listens for the two notifications by name, so neither package imports the other.
///
/// Rules (BRIEF-3 st-update): one refused request is enough; the next request that succeeds clears it; no other error
/// raises it. Only the status and the top-level `code` are read: never a header, token, query or other body field.
public enum AppUpdateRequiredSignal {
    /// Posted on the main queue when a response says this version is no longer served. No `userInfo`.
    public static let requiredName = Notification.Name("chein.appUpdate.required")
    /// Posted on the main queue when a later response succeeds. No `userInfo`.
    public static let clearedName = Notification.Name("chein.appUpdate.cleared")

    public enum Verdict: Equatable, Sendable {
        /// HTTP 426, or business code 426 in the JSON envelope.
        case updateRequired
        /// A 2xx answer that is not business code 426: the server serves this version again.
        case succeeded
        /// Any other failure (401, 403, 429, 5xx, …): leaves the current state as it is.
        case unrelated
    }

    /// Bodies larger than this are not inspected for a business code (a 426 envelope is a few hundred bytes).
    static let inspectLimit = 64 * 1024

    public static func classify(status: Int, body: Data) -> Verdict {
        if status == 426 { return .updateRequired }
        guard (200..<300).contains(status) else { return .unrelated }
        return businessCode(in: body) == 426 ? .updateRequired : .succeeded
    }

    /// The top-level integer `code` of a small JSON object, read only when the body mentions `426` at all
    /// (so ordinary answers are never parsed twice).
    static func businessCode(in body: Data) -> Int? {
        guard !body.isEmpty, body.count <= inspectLimit,
              body.range(of: Data("426".utf8)) != nil,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return nil }
        if let number = object["code"] as? Int { return number }
        if let text = object["code"] as? String { return Int(text) }
        return nil
    }

    /// Classifies one response and posts the matching notification. `center` is injectable for tests.
    public static func observe(status: Int, body: Data, center: NotificationCenter = .default) {
        let name: Notification.Name
        switch classify(status: status, body: body) {
        case .updateRequired: name = requiredName
        case .succeeded: name = clearedName
        case .unrelated: return
        }
        if Thread.isMainThread {
            center.post(name: name, object: nil)
        } else {
            DispatchQueue.main.async { center.post(name: name, object: nil) }
        }
    }
}

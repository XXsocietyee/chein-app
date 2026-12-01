import Foundation

/// MP `pages/playkit/utils/kit-draft.js`: a half-written note or profile survives closing the kit or the app.
/// Key `cy_kit_draft:<account + session + node>:<kit>`; an empty scope stores and reads nothing. A failed read is
/// "no draft". The kit clears it once the server says done.
public struct PlayKitDraftStore {
    public static let prefix = "cy_kit_draft:"
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public static func key(scope: String?, kind: String) -> String? {
        guard let scope, !scope.isEmpty, !kind.isEmpty else { return nil }
        return prefix + scope + ":" + kind
    }
    public func read(_ key: String?) -> [String: String] {
        guard let key, let value = defaults.dictionary(forKey: key) else { return [:] }
        return value.compactMapValues { $0 as? String }
    }
    public func write(_ key: String?, _ value: [String: String]) {
        guard let key else { return }
        defaults.set(value, forKey: key)
    }
    public func clear(_ key: String?) {
        guard let key else { return }
        defaults.removeObject(forKey: key)
    }
}

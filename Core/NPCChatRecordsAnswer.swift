import Foundation

/// The last answer to "does this account have AI chat records?", one yes/no per account on this phone. Settings uses it
/// while a read runs or after one failed. No chat text is stored. Sign-out and account deletion remove it.
public struct NPCChatRecordsAnswer {
    static let key = "npcChat.hasRecords"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Nil when this phone has no answer for the account.
    public func last(namespace: String, accountID: Int) -> Bool? {
        answers[Self.name(namespace, accountID)]
    }

    public func save(_ hasRecords: Bool, namespace: String, accountID: Int) {
        guard accountID > 0 else { return }
        var next = answers
        next[Self.name(namespace, accountID)] = hasRecords
        defaults.set(next, forKey: Self.key)
    }

    public func removeAll() {
        defaults.removeObject(forKey: Self.key)
    }

    private var answers: [String: Bool] { defaults.dictionary(forKey: Self.key) as? [String: Bool] ?? [:] }
    private static func name(_ namespace: String, _ accountID: Int) -> String { namespace + ":" + String(accountID) }
}

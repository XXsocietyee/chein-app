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
    static func name(_ namespace: String, _ accountID: Int) -> String { namespace + ":" + String(accountID) }
}

/// When Settings may ask the server. The export address returns every record and logs each call as an export by that
/// person, so a "yes" on the phone asks nothing (the sheet reads when it is opened, and that corrects the answer), and a
/// "no" or no answer asks at most once per account and app start. A failed read may be tried again.
@MainActor public final class NPCChatRecordsAsks {
    public static let shared = NPCChatRecordsAsks()
    private var answered: Set<String> = []

    public init() {}

    /// Nil when the read failed. `read` returns nil for a failure and is only called when the server may be asked.
    public func hasRecords(_ answer: NPCChatRecordsAnswer, namespace: String, accountID: Int, read: @MainActor () async -> Bool?) async -> Bool? {
        if let last = answer.last(namespace: namespace, accountID: accountID),
           last || answered.contains(NPCChatRecordsAnswer.name(namespace, accountID)) { return last }
        guard let value = await read() else { return nil }
        record(value, in: answer, namespace: namespace, accountID: accountID)
        return value
    }

    /// The server's answer from any read, or a confirmed delete.
    public func record(_ hasRecords: Bool, in answer: NPCChatRecordsAnswer, namespace: String, accountID: Int) {
        answered.insert(NPCChatRecordsAnswer.name(namespace, accountID))
        answer.save(hasRecords, namespace: namespace, accountID: accountID)
    }

    /// Sign-out, account deletion or a changed account.
    public func reset(_ answer: NPCChatRecordsAnswer) {
        answered.removeAll()
        answer.removeAll()
    }
}

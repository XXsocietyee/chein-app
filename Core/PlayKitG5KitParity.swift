import Foundation

// G5-kits: pure rules the mini-program kits (feature/wave2-integrated-1130, chengyinhub-xcx/pages/playkit) apply
// on the phone. Views in App/PlayKit* and App/NativeR2/Games read these; nothing here talks to the network.

/// MP `pages/playkit/utils/hand-mark.js` `stripLeadingHandMark`: one leading `[手写]` plus one optional ASCII or
/// full-width space is removed from kit feedback, pass, wrong and answer text. Story body paragraphs use
/// `StoryHandwriting` instead (they switch to the handwriting style).
public enum PlayKitHandMark {
    public static func strip(_ text: String) -> String {
        guard text.hasPrefix(StoryHandwriting.marker) else { return text }
        var rest = Substring(text.dropFirst(StoryHandwriting.marker.count))
        if let first = rest.first, first == " " || first == "\u{3000}" { rest = rest.dropFirst() }
        return String(rest)
    }
    public static func strip(_ text: String?) -> String? { text.map { strip($0) } }
}

/// MP `pages/play/utils/playkit-view.js` `cooldownOf(seg, view)`: the kit segment first, then the `playKit` root;
/// `> 0 ? min(30, floor(n)) : 0`. The server clamps to 0...15 already; this never invents a default for a kit.
public enum PlayKitMistakeCooldownSource {
    /// Kits whose MP component runs the wrong-answer cooldown (barter and mixer have no app renderer).
    public static let kinds: Set<PlayKitScreenKind> = [.qa, .sort, .match, .classify, .blindTaste]

    public static func seconds(segment: PlayWireValue, playKit: PlayWireValue = .null) -> Int {
        for source in [segment["mistakeCooldownSec"], playKit["mistakeCooldownSec"]] {
            if let value = source.parityNumber {
                return value > 0 ? min(PlayMistakeCooldown.maxSeconds, Int(value.rounded(.down))) : 0
            }
        }
        return 0
    }

    /// A server-judged wrong answer that should start the cooldown: the attempt count rose since the last read
    /// and the kit is neither passed nor finished. The first read (`previous == nil`) never counts.
    public static func isNewMistake(previousAttempts: Int?, attempts: Int?, passed: Bool, finished: Bool) -> Bool {
        guard let previousAttempts, let attempts, attempts > previousAttempts else { return false }
        return !passed && !finished
    }
}

/// MP `pages/playkit/utils/mistake-cooldown.js` `startCooldown`: `total = clamp(0...30, floor(sec))`, a 1 s tick,
/// `pct = round(left / total * 100)`; at 0 it clears.
public struct PlayKitCooldownClock: Equatable {
    public private(set) var total = 0
    public private(set) var left = 0
    public init() {}
    public var active: Bool { left > 0 }
    public var percent: Int { total > 0 && left > 0 ? Int((Double(left) / Double(total) * 100).rounded()) : 0 }
    public mutating func start(_ seconds: Int) {
        let clamped = max(0, min(PlayMistakeCooldown.maxSeconds, seconds))
        total = clamped; left = clamped
    }
    public mutating func tick() {
        guard left > 0 else { return }
        left -= 1
        if left == 0 { total = 0 }
    }
    public mutating func clear() { total = 0; left = 0 }
}

extension PlayKitReferenceImage {
    /// MP `referenceUrlOf(seg, view)`: `seg.referenceImage`, `seg.remoteFallbackImage`, then `playKit.remoteFallbackImage`.
    public static func source(in segment: PlayWireValue, playKit: PlayWireValue) -> String? {
        if let own = source(in: segment) { return own }
        let fallback = playKit["remoteFallbackImage"].parityText
        return fallback.isEmpty ? nil : fallback
    }
}

extension PlayKitHangmanProjection {
    /// MP `playkit-hangman` `overLimit`: more non-blank characters typed than editable cells. The field keeps the
    /// text (no maxlength); the error line `最多填 {N} 个字` shows and submit stays off.
    public func overLimit(_ text: String) -> Bool {
        let count = Self.codePoints(text).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
        return blankCount > 0 && count > blankCount
    }
}

/// MP `kitDraft.flush/drop` (playkit-note, playkit-profile): the typed note or profile answers are saved on the phone
/// per (account, run, node) on every edit and on close/hide, restored on reopen, and dropped once the kit is done.
/// Never uploaded; the server write is still the reviewed SUBMIT action.
public struct PlayKitDraftStore {
    public static let prefix = "playkit.draft."
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public static func key(account: String?, sessionID: Int?, nodeID: Int?, kind: PlayKitScreenKind) -> String? {
        guard let account = account?.trimmingCharacters(in: .whitespacesAndNewlines), !account.isEmpty,
              let sessionID, let nodeID else { return nil }
        return "\(prefix)\(account).\(sessionID).\(nodeID).\(kind.rawValue)"
    }

    public func note(_ key: String) -> String? { defaults.string(forKey: key) }
    public func answers(_ key: String) -> [String: String]? { defaults.dictionary(forKey: key) as? [String: String] }

    public func save(note: String, key: String) {
        if note.isEmpty { defaults.removeObject(forKey: key) } else { defaults.set(note, forKey: key) }
    }
    public func save(answers: [String: String], key: String) {
        let kept = answers.filter { !$0.value.isEmpty }
        if kept.isEmpty { defaults.removeObject(forKey: key) } else { defaults.set(kept, forKey: key) }
    }
    public func drop(_ key: String) { defaults.removeObject(forKey: key) }
}

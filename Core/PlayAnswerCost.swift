import Foundation

/// r17 #9 cost of answering (mini-program pages/play/index.js `costLine` / `ANSWER_COOLDOWN` / `ANSWER_TRIES_EXHAUSTED`).
/// Every number and the display line are server facts: the first try is full marks, each wrong answer costs 15
/// down to a floor of 40, the cooldown escalates 2/5/10 s from the server's last wrong time, and a PICK has
/// options − 1 tries. Nothing is counted, timed or scored on the device.
public struct PlayAnswerCost: Equatable, Sendable {
    public let scoreIfCorrect: Int
    public let nextWrongCost: Int
    public let wrongCount: Int
    /// Seconds left of the server cooldown when the reply was produced. 0 = may answer now.
    public let retryAfterSec: Int
    public let maxTries: Int?
    public let triesLeft: Int?
    /// 「答对 +85 · 再错 −15 · 还剩 2 次」, shown exactly as sent (both clients show the same sentence).
    public let line: String?
    /// Out of tries: only "see the answer" (this stop scores 0) remains.
    public let triesExhausted: Bool

    /// `answerCost` on a node, or the `data` of a wrong-answer / cooldown / tries-exhausted reply.
    public init?(_ raw: PlayWireValue) {
        guard raw.object != nil, let score = raw["scoreIfCorrect"].tolerantInteger, score >= 0,
              let next = raw["nextWrongCost"].tolerantInteger, next >= 0 else { return nil }
        scoreIfCorrect = score; nextWrongCost = next
        wrongCount = max(0, raw["wrongCount"].tolerantInteger ?? 0)
        retryAfterSec = max(0, raw["retryAfterSec"].tolerantInteger ?? 0)
        maxTries = raw["maxTries"].tolerantInteger.flatMap { $0 > 0 ? $0 : nil }
        let left = raw["triesLeft"].tolerantInteger.flatMap { $0 >= 0 ? $0 : nil }
        triesLeft = left
        line = raw["line"].text.flatMap { $0.isEmpty ? nil : $0 }
        triesExhausted = raw["triesExhausted"].bool == true || left == 0
    }
}

public enum PlayAnswerRefusalKind: Equatable, Sendable {
    /// Server cooldown still running. Not a wrong answer and not counted; wait `retryAfterSec`, then resend.
    case cooldown(retryAfterSec: Int)
    /// PICK out of tries (options − 1): only "see the answer" (0 points) continues.
    case triesExhausted
    /// "See the answer" before one attempt or 90 s at the stop. The server sentence is shown as is.
    case answerLocked
}

public extension PlayCommandRefusal {
    static let answerCooldown = "ANSWER_COOLDOWN"
    static let answerTriesExhausted = "ANSWER_TRIES_EXHAUSTED"
    static let answerLocked = "ANSWER_LOCKED"

    var answerRefusal: PlayAnswerRefusalKind? {
        switch errorCode {
        case Self.answerCooldown: return .cooldown(retryAfterSec: max(0, retryAfterSec ?? answerCost?.retryAfterSec ?? 0))
        case Self.answerTriesExhausted: return .triesExhausted
        case Self.answerLocked: return .answerLocked
        default: return nil
        }
    }
}

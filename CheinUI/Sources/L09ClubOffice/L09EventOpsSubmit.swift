import CheinDesign
import Foundation

/// The state of one write on `club-event-ops` (create, edit, cancel or mark): busy, its answer, and the `requestId`.
/// The same `requestId` is kept until the server has answered; it changes after a definite answer (done or refused).
struct L09EventOpsSubmit: Equatable {
    enum Phase: Equatable {
        case idle
        /// The write is on its way: the button shows its busy state and can't be tapped again.
        case sending
        /// 查看结果 is reading the answer.
        case checking
        case done(id: Int?)
        case refused(message: String)
        /// 内容已更新，请重新确认.
        case conflict
        /// 未确认: only 查看结果 is offered; nothing is sent again.
        case notConfirmed
        case network
        case signedOut
        case unavailable
    }

    private(set) var phase: Phase = .idle
    private(set) var requestID: String
    private let makeID: @Sendable () -> String

    init(makeID: @escaping @Sendable () -> String = { UUID().uuidString }) {
        self.makeID = makeID
        requestID = makeID()
    }

    static func == (lhs: L09EventOpsSubmit, rhs: L09EventOpsSubmit) -> Bool {
        lhs.phase == rhs.phase && lhs.requestID == rhs.requestID
    }

    var busy: Bool { phase == .sending || phase == .checking }

    /// 取消本场 is offered only before any cancel was sent: after a refused or unclear cancel the server may still be
    /// carrying the first one out (payments closed, event not cancelled yet), so the page shows 结果待确认 and 刷新.
    var offersCancel: Bool { phase == .idle || phase == .unavailable }

    /// After a cancel's answer: true when nothing was sent (the coordinator holds no lock), so 取消本场 stays.
    static func cancelStillOffered(after result: L09EventOpsWriteResult) -> Bool {
        switch result {
        case .network, .refused, .signedOut, .conflict, .unavailable: return true
        case .done, .notConfirmed, .pending: return false
        }
    }

    /// The session block for a live hub: 结果待确认 while a cancel is held and the session isn't cancelled.
    static func cancelPendingShown(cancelled: Bool, lockHeld: Bool, sentHere: Bool) -> Bool {
        !cancelled && (lockHeld || sentHere)
    }

    /// After 未确认 the write is never sent again from this form; only 查看结果.
    var awaitsCheck: Bool { phase == .notConfirmed }

    /// Starts a send. nil while busy or while an earlier send is not confirmed: no second write leaves.
    mutating func begin() -> String? {
        guard !busy, !awaitsCheck else { return nil }
        phase = .sending
        return requestID
    }

    /// The server's answer.
    mutating func finish(_ result: L09EventOpsWriteResult) {
        switch result {
        case .done(let id):
            phase = .done(id: id)
            requestID = makeID()
        case .refused(let message):
            phase = .refused(message: message)
            requestID = makeID()
        case .conflict:
            phase = .conflict
            requestID = makeID()
        case .notConfirmed, .pending:
            phase = .notConfirmed
        case .network:
            phase = .network
        case .signedOut:
            phase = .signedOut
        case .unavailable:
            phase = .unavailable
        }
    }

    /// Starts 查看结果. False unless the last send is not confirmed.
    mutating func beginCheck() -> Bool {
        guard phase == .notConfirmed else { return false }
        phase = .checking
        return true
    }

    /// The answer of 查看结果: `created` settles it; anything else stays 未确认 with the same `requestId`.
    mutating func finishCheck(created: Bool, id: Int?) {
        guard phase == .checking else { return }
        if created {
            phase = .done(id: id)
            requestID = makeID()
        } else {
            phase = .notConfirmed
        }
    }

    /// 查看结果 found nothing was applied and the lock is gone: the form may send again with the same `requestId`.
    mutating func checkFoundNothing() {
        guard phase == .checking else { return }
        phase = .idle
    }

    /// Back to the form after a result was shown (the typed values stay).
    mutating func settle() {
        guard !busy, !awaitsCheck else { return }
        phase = .idle
    }

    /// A new form (another series, another session): a fresh `requestId`, unless an answer is still open.
    mutating func reset() {
        guard !busy, !awaitsCheck else { return }
        phase = .idle
        requestID = makeID()
    }
}

/// The reason of a refused write: the server's (or the app's own) sentence when a reader can use it, else our general
/// line. A Chinese sentence is for the Chinese page only; a code or a raw error never shows.
enum L09Reason {
    static func words(_ message: String?, else general: CheinCopy) -> CheinCopy {
        let text: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let low: String = text.lowercased()
        guard !text.isEmpty, text.count <= 80, !low.contains("exception"), !low.contains("error") else { return general }
        if L09EventOpsText.hasChinese(text) { return CheinCopy(zh: text, en: general.en) }
        guard let first = text.first, first.isUppercase, text.contains(" "), !text.contains("(") else { return general }
        return CheinCopy(zh: general.zh, en: text)
    }
}

/// Server sentences on `club-event-ops`.
enum L09EventOpsText {
    /// True when the text holds a CJK ideograph or CJK punctuation.
    static func hasChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            switch scalar.value {
            case 0x3000...0x303F, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFF00...0xFFEF: return true
            default: return false
            }
        }
    }
}

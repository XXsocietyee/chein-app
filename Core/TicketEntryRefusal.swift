import Foundation

/// O8: what a refused ticket entry code (`api/verify/dyncode/issue`) means for the player.
/// A ticket that was already scanned is not a retryable error: the wallet shows the prototype's
/// 已签到 / Checked in state (ticketing-a zzz-r2-1219f.js l.221) and never offers 重试, so a second
/// check-in is refused on the client too. The server has no stable code for it yet, so this matches its
/// known reasons (MP scene-qr-ticket: 该票已核销; seat receipts: 此席已核销，请勿重复提供权益).
public enum TicketEntryRefusal: Equatable, Sendable {
    case alreadyUsed
    case retryable(String?)

    private static let usedMarks = ["已核销", "已签到", "已使用", "已入场", "重复核销", "重复签到"]

    public static func classify(message: String?, seatVerified: Bool) -> TicketEntryRefusal {
        if seatVerified { return .alreadyUsed }
        let text = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if usedMarks.contains(where: { text.contains($0) }) { return .alreadyUsed }
        return .retryable(text.isEmpty ? nil : text)
    }
}

/// O8: phone numbers are always shown masked (`138****5621`), as every prototype roster, order and call sheet
/// does; the full number stays only inside a dial action. Already-masked input passes through; anything
/// that is not a phone number becomes nil so it is never shown as contact info.
public enum ContactPhoneMask {
    public static func display(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.range(of: #"^\+?[0-9]{2,4}\*{3,6}[0-9]{2,4}$"#, options: .regularExpression) != nil { return text }
        var digits = text.filter(\.isNumber)
        if digits.count == 13, digits.hasPrefix("86") { digits.removeFirst(2) }
        guard digits.count == 11, text.allSatisfy({ $0.isNumber || $0 == " " || $0 == "-" || $0 == "+" }) else { return nil }
        return String(digits.prefix(3)) + "****" + String(digits.suffix(4))
    }
}

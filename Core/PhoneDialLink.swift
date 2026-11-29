import Foundation

/// MP `wx.makePhoneCall({ phoneNumber })` takes the number as typed ("021-6123 4567", "138 0000 0000").
/// `URL(string: "tel:" + raw)` returns nil for spaces, so those buttons did nothing. Keep ASCII digits and one
/// leading "+", the same rule as the play-tools contact sheet.
public enum PhoneDialLink {
    public static func url(_ raw: String?) -> URL? {
        let text = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = String(text.unicodeScalars.filter { $0.isASCII && CharacterSet.decimalDigits.contains($0) })
        guard digits.count >= 3 else { return nil }
        let prefix = text.hasPrefix("+") ? "+" : ""
        return URL(string: "tel:" + prefix + digits)
    }
}

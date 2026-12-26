import CheinDesign
import CheinRoute
import Foundation

/// The country of a participant's phone. The server keeps the bare 11 digits of a mainland number and `+1` with ten
/// digits for a US one (Core `ParticipantFormDraft`, `PhoneCountryCode`); the form shows and types the national number.
enum ParticipantPhone: String, CaseIterable {
    case china
    case unitedStates

    /// The country of a stored number.
    static func region(of stored: String) -> ParticipantPhone {
        stored.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("+1") ? .unitedStates : .china
    }

    /// The country a new participant starts on: +1 for a US player, +86 for everyone else.
    static func start(market: String?) -> ParticipantPhone { market == "US" ? .unitedStates : .china }

    /// The country of a masked number. A dial code in it decides; else the leading group of `138****0000` (a mainland
    /// mobile starts with 1, a US area code with 2 to 9); else the player's market.
    static func region(ofMasked masked: String, market: String?) -> ParticipantPhone {
        let text = masked.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("+86") { return .china }
        if text.hasPrefix("+1") { return .unitedStates }
        let groups = text.split(separator: "*", omittingEmptySubsequences: true)
        if groups.count == 2, let lead = groups.first?.filter(\.isNumber), lead.count == 3, let first = lead.first {
            if first == "1" { return .china }
            if ("2"..."9").contains(first) { return .unitedStates }
        }
        return start(market: market)
    }

    /// A masked number with its dial code: +86 138 **** 0000 / +1 415 *** 0132, as the participant list writes them.
    static func shown(masked: String, market: String?) -> String {
        let country = Self.region(ofMasked: masked, market: market)
        var text = masked.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix(country.dialCode) { text = String(text.dropFirst(country.dialCode.count)) }
        text = text.filter { $0 != " " }
        let groups = text.split(separator: "*", omittingEmptySubsequences: true)
        let mask = country == .china ? "****" : "***"
        return country.dialCode + " " + (groups.count == 2 ? "\(groups[0]) \(mask) \(groups[1])" : text)
    }

    var dialCode: String { self == .china ? "+86" : "+1" }

    /// The names of the sign-in page's 国家或地区 field.
    var name: CheinCopy {
        self == .china ? C("中国大陆", "Mainland China") : C("美国", "United States")
    }

    var invalid: CheinCopy {
        self == .china ? C("请输入 11 位手机号", "Enter an 11-digit mobile number") : C("请输入 10 位美国手机号", "Enter a 10-digit US phone number")
    }

    /// The national digits of a typed, pasted or stored number, without its country code.
    func national(_ raw: String) -> String {
        let digits = raw.filter { $0.isASCII && $0.isNumber }
        switch self {
        case .china:
            return digits.count == 13 && digits.hasPrefix("86") ? String(digits.dropFirst(2)) : digits
        case .unitedStates:
            return String((digits.count >= 11 && digits.hasPrefix("1") ? String(digits.dropFirst()) : digits).prefix(10))
        }
    }

    /// The field's text while typing: a mainland number as typed, a US one as (415) 555-0132.
    func typed(_ raw: String) -> String {
        switch self {
        case .china:
            let digits = raw.filter { $0.isASCII && $0.isNumber }
            if digits.count == 13, digits.hasPrefix("86") { return shown(raw) }
            return String(raw.filter { ($0.isASCII && $0.isNumber) || $0 == " " }.prefix(13))
        case .unitedStates:
            return shown(raw)
        }
    }

    /// A stored number in the field: 138 0000 8001 / (415) 555-0132.
    func shown(_ raw: String) -> String {
        let digits = national(raw)
        switch self {
        case .china:
            guard digits.count == 11 else { return raw }
            return "\(digits.prefix(3)) \(digits.dropFirst(3).prefix(4)) \(digits.suffix(4))"
        case .unitedStates:
            guard digits.count > 3 else { return digits }
            let area = "(\(digits.prefix(3))) "
            guard digits.count > 6 else { return area + String(digits.dropFirst(3)) }
            return area + "\(digits.dropFirst(3).prefix(3))-\(digits.dropFirst(6))"
        }
    }

    /// The rules the save checks: 1 and 3 to 9 for a mainland mobile, area code and exchange from 2 for a US number.
    func isValid(_ raw: String) -> Bool {
        let digits = Array(national(raw))
        switch self {
        case .china: return digits.count == 11 && digits[0] == "1" && ("3"..."9").contains(digits[1])
        case .unitedStates: return digits.count == 10 && ("2"..."9").contains(digits[0]) && ("2"..."9").contains(digits[3])
        }
    }

    /// The server's value.
    func stored(_ raw: String) -> String {
        self == .china ? national(raw) : dialCode + national(raw)
    }
}

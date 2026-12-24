import CheinDesign
import CheinRoute
import Foundation

/// How the club pages show what the server sends as text: dates as a player reads them (12月13日 周六 19:30 /
/// Sat, Dec 13 · 19:30), parts joined without a dot left over from a missing one, and no stand-in for a missing name.
/// Nil (or an empty copy) when there is nothing readable: the page leaves it out. Pure functions, tested in
/// L08LiveTextTests.swift.
enum L08LiveText {
    /// The zone the server's wall-clock text is written in.
    static let serverZone: TimeZone = CheinZone.beijing

    /// A server date or date-and-time ("2026-12-13", "2026-12-13 19:30[:00]", ISO 8601). A date alone is shown without
    /// a time and on the day the server wrote; a time is shown in `shown` (the phone's zone unless the event has one).
    static func when(_ raw: String?, shown: TimeZone? = nil) -> CheinCopy? {
        guard let text = raw?.trimmingCharacters(in: .whitespaces), !text.isEmpty, let date = L08MeetDate.parse(text) else {
            return nil
        }
        if isDateOnly(text) {
            return L08MeetDate.copy(date, zh: "M月d日 EEE", en: "EEE, MMM d", zone: serverZone)
        }
        return L08MeetDate.copy(date, zh: "M月d日 EEE HH:mm", en: "EEE, MMM d · HH:mm", zone: shown ?? CheinZone.player)
    }

    /// An event's start: the UTC moment when the server sends one, else its China-time text; shown in the event's
    /// zone (else the phone's).
    static func eventStart(_ start: String, startAt: String?, timeZone: String?, phone: TimeZone = CheinZone.player)
        -> CheinCopy? {
        let zone: TimeZone = L08MeetDate.shownZone(named: timeZone, phone: phone)
        if let moment = ClubDatesSessions.moment(utc: startAt, china: nil) {
            return L08MeetDate.copy(moment, zh: "M月d日 EEE HH:mm", en: "EEE, MMM d, HH:mm", zone: zone)
        }
        // No inner dot in English either: the tag is "<start> · <status>".
        guard let text = when(start, shown: zone) else { return nil }
        return CheinCopy(zh: text.zh, en: text.en.replacingOccurrences(of: " · ", with: ", "))
    }

    /// A day with its year (加入 2026年3月2日 / Joined Mar 2, 2026), read on the day the server wrote.
    static func day(_ raw: String?) -> CheinCopy? {
        guard let text = raw?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let head: String = String(text.prefix(10))
        guard isDateOnly(head), let date = L08MeetDate.parse(head) else { return nil }
        return L08MeetDate.copy(date, zh: "yyyy年M月d日", en: "MMM d, yyyy", zone: serverZone)
    }

    /// A month and day without a year ("12-31", "08-09 18:00"): 12月31日 / Dec 31, with the time when there is one.
    static func monthDay(_ raw: String?) -> CheinCopy? {
        guard let text = raw?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let utc: TimeZone = TimeZone(identifier: "UTC") ?? .current
        for (format, zh, en) in [("MM-dd HH:mm", "M月d日 HH:mm", "MMM d · HH:mm"), ("MM-dd", "M月d日", "MMM d")] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = utc
            formatter.dateFormat = format
            formatter.isLenient = false
            // 2000 is a leap year, so 02-29 reads too.
            formatter.defaultDate = Date(timeIntervalSince1970: 946_684_800)
            if let date = formatter.date(from: text), formatter.string(from: date) == text {
                return L08MeetDate.copy(date, zh: zh, en: en, zone: utc)
            }
        }
        return nil
    }

    /// The parts that are there, joined by " · " (never a leading or trailing dot).
    static func joined(_ parts: [CheinCopy?]) -> CheinCopy {
        let shown: [CheinCopy] = parts.compactMap { $0 }.filter { (part: CheinCopy) -> Bool in
            !part.zh.trimmingCharacters(in: .whitespaces).isEmpty
        }
        return CheinCopy(zh: shown.map(\.zh).joined(separator: " · "), en: shown.map(\.en).joined(separator: " · "))
    }

    /// A person's name, or the app's own name for a player who has none (城瘾玩家). Never a dash.
    static func person(_ raw: String?) -> String {
        let text: String = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty || isFiller(text) ? "城瘾玩家" : text
    }

    /// A dash or dot a provider sends for a missing value.
    static func isFiller(_ text: String) -> Bool {
        ["—", "-", "–", "--", "·", "."].contains(text.trimmingCharacters(in: .whitespaces))
    }

    private static func isDateOnly(_ text: String) -> Bool {
        text.count == 10 && text.split(separator: "-").count == 3
    }
}

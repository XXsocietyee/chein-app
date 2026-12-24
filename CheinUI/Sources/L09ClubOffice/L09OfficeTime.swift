import Foundation

/// Server times on the club office pages, in the approved HTML's own forms: `2026-08-31 14:00`, `08-31 14:08`,
/// `14:08`. The server's text without a zone is China time; it is shown in the event's zone when there is one,
/// else in the phone's. A day without a time never gets a time. A dash or an empty text is no time (nil).
enum L09OfficeTime {
    /// A parsed server time: the instant, and whether the server sent a clock time at all.
    struct Moment: Equatable {
        let instant: Date
        let hasClock: Bool
    }

    /// `yyyy-MM-dd[ HH:mm[:ss]]`, `T` or `/` allowed, read in `source` (China time by default).
    static func parse(_ raw: String?, source: TimeZone = L09EventOpsZone.china) -> Moment? {
        guard let raw else { return nil }
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "T", with: " ")
            .replacingOccurrences(of: "/", with: "-")
        guard text.count >= 10 else { return nil }
        let dayText: String = String(text.prefix(10))
        guard let day = L09EventOpsZone.dayParts(dayText) else { return nil }
        let rest: String = String(text.dropFirst(10)).trimmingCharacters(in: .whitespaces)
        var calendar: Calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = source
        if rest.isEmpty {
            guard let date = calendar.date(from: DateComponents(year: day.0, month: day.1, day: day.2, hour: 12)) else { return nil }
            return Moment(instant: date, hasClock: false)
        }
        let clock: [Substring] = rest.split(separator: ":")
        guard clock.count >= 2, clock.count <= 3, clock[0].count == 2, clock[1].count == 2,
              let hour = Int(clock[0]), let minute = Int(clock[1]), (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        guard let date = calendar.date(from: DateComponents(year: day.0, month: day.1, day: day.2, hour: hour, minute: minute)) else { return nil }
        return Moment(instant: date, hasClock: true)
    }

    /// An instant with a clock time: ISO 8601 with an offset, else the server's text read in China time.
    static func parseInstant(_ raw: String?) -> Date? {
        guard let text = present(raw) else { return nil }
        let iso: ISO8601DateFormatter = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        guard let moment = parse(text), moment.hasClock else { return nil }
        return moment.instant
    }

    /// The zone a time is shown in: the event's own when it has a readable one, else the rule for events.
    static func zone(_ eventZone: String?, phone: TimeZone = .current) -> TimeZone {
        L09EventOpsZone.displayZone(sessionZone: eventZone, phone: phone)
    }

    /// `2026-08-31 14:00`; a day alone is `2026-08-31`.
    static func full(_ moment: Moment, in zone: TimeZone) -> String {
        let parts: (date: String, time: String) = L09EventOpsZone.civil(moment.instant, in: moment.hasClock ? zone : L09EventOpsZone.china)
        return moment.hasClock ? parts.date + " " + parts.time : parts.date
    }

    /// `08-31 14:08`; a day alone is `08-31`.
    static func short(_ moment: Moment, in zone: TimeZone) -> String {
        let parts: (date: String, time: String) = L09EventOpsZone.civil(moment.instant, in: moment.hasClock ? zone : L09EventOpsZone.china)
        let monthDay: String = String(parts.date.dropFirst(5))
        return moment.hasClock ? monthDay + " " + parts.time : monthDay
    }

    /// `14:08` when `moment` falls on `sameDayAs`'s day in `zone`, else the short form.
    static func clockOrShort(_ moment: Moment, sameDayAs other: Moment?, in zone: TimeZone) -> String {
        guard moment.hasClock, let other, other.hasClock else { return short(moment, in: zone) }
        let mine: (date: String, time: String) = L09EventOpsZone.civil(moment.instant, in: zone)
        let theirs: (date: String, time: String) = L09EventOpsZone.civil(other.instant, in: zone)
        return mine.date == theirs.date ? mine.time : short(moment, in: zone)
    }

    /// A server time text in the full form; a text that is no time stays as sent, a dash or nothing is nil.
    static func fullText(_ raw: String?, zone: TimeZone) -> String? {
        guard let shown = L09OfficeTime.present(raw) else { return nil }
        guard let moment = parse(shown) else { return shown }
        return full(moment, in: zone)
    }

    /// A server time text in the short form; a text that is no time stays as sent, a dash or nothing is nil.
    static func shortText(_ raw: String?, zone: TimeZone) -> String? {
        guard let shown = L09OfficeTime.present(raw) else { return nil }
        guard let moment = parse(shown) else { return shown }
        return short(moment, in: zone)
    }

    /// The text when it says something: not empty, not a dash or a dot left from a missing value.
    static func present(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || ["—", "-", "--", "·", ".", "UNKNOWN", "null"].contains(text) { return nil }
        return text
    }
}

/// A person on the club office pages: the server's name, or 城瘾玩家 / Chein player when there is none.
enum L09OfficeName {
    static func person(_ raw: String?) -> (zh: String, en: String) {
        guard let name = L09OfficeTime.present(raw) else { return ("城瘾玩家", "Chein player") }
        return (name, name)
    }
}

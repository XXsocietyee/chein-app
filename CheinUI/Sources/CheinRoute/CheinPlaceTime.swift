import Foundation

/// The time of an event, route, ticket or order at its PLACE (plan us-event-timezone-20261224, step 5). It adds
/// to `CheinZone` and does not replace it: `CheinZone` decides the zone when the server sends none (rule 2 there);
/// this type covers the server's newer fields only, and says "not known" otherwise, so the page keeps today's path.
///
/// Rules (one place for them, pure, no `Locale.current` and no phone zone read here: callers pass `phone`):
/// 1. The moment: the server's UTC field (`startAtUtc`, `endAtUtc`, `signupDeadlineUtc`, `usableFromUtc`,
///    `usableUntilUtc`, `refundDeadlineUtc`; ISO-8601 with `Z` or an offset) when it is there and readable, else
///    the old text (`yyyy-MM-dd HH:mm:ss`) read as China time. Never as the phone's time.
/// 2. The zone: the server's `timezone` when it is an IANA region name the phone knows (like the server's
///    `ClubEventZone.stored`: offsets such as `+08:00`, `GMT+8`, `Etc/GMT-8` are refused). Missing, blank, unknown
///    or refused: `nil`, and the page shows exactly what it shows today. Never guessed from a country or market.
/// 3. The short zone name (`PST`, `PDT`, `GMT+8`) is added only when the place's offset differs from the phone's
///    at that moment. A China event on a phone in China never gets one.
/// 4. Day, weekday and time all come from the place's zone, so a local date that differs from the China date and
///    both nights when the clocks change come out right.
///
/// Foundation only, so the Linux harness (`tools/linux-core-harness`) compiles it on its own.
public enum CheinPlaceTime {
    /// China time: the zone of every server text without a zone.
    public static var china: TimeZone { TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)! }

    // MARK: zone

    /// Rule 2: the place's zone from the server's `timezone`, or nil (unknown: keep today's output).
    public static func zone(_ identifier: String?) -> TimeZone? {
        guard let text = identifier?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, text.count <= 64, !offsetLike(text) else { return nil }
        guard text == "UTC" || text == "GMT" || TimeZone.knownTimeZoneIdentifiers.contains(text) else { return nil }
        return TimeZone(identifier: text)
    }

    /// `Etc/GMT+8`, `GMT-03`, `UTC+8`, `+08:00`: an offset dressed as a name (the server refuses them too).
    static func offsetLike(_ text: String) -> Bool {
        let lower = text.lowercased()
        if lower.hasPrefix("+") || lower.hasPrefix("-") { return true }
        let bare = lower.hasPrefix("etc/") ? String(lower.dropFirst(4)) : lower
        return ["gmt+", "gmt-", "utc+", "utc-", "ut+", "ut-"].contains { bare.hasPrefix($0) }
    }

    // MARK: moment

    /// Rule 1: the moment from the UTC field, else from the China text. Nil when neither reads.
    public static func moment(utc: String?, chinaText: String?) -> Date? {
        utcMoment(utc) ?? chinaMoment(chinaText)
    }

    /// An ISO-8601 instant with its own offset (`2026-12-11T00:40:00Z`, `…+08:00`, fractions allowed). A text
    /// without an offset is refused: it would have to be guessed.
    public static func utcMoment(_ raw: String?) -> Date? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), text.count >= 20 else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = text.contains(".") ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        return iso.date(from: text)
    }

    /// The server's wall-clock text read as China time. A day without a time of day is not a moment: nil.
    public static func chinaMoment(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        return chinaRead(raw)?.date
    }

    /// The server's wall-clock text (`yyyy-MM-dd HH:mm:ss`, `yyyy-MM-dd HH:mm`, with `T` or `/` too) read in
    /// China time, with the pattern it was written in. `CheinZone.wallText` uses this reader.
    public static func chinaRead(_ raw: String) -> (date: Date, pattern: String)? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let pattern = wallPattern(text) else { return nil }
        guard let date = formatter(pattern, zone: china, locale: posix).date(from: text) else { return nil }
        return (date, pattern)
    }

    static func wallPattern(_ text: String) -> String? {
        let chars = Array(text)
        func shape(_ form: String) -> Bool {
            let marks = Array(form)
            guard marks.count == chars.count else { return false }
            return zip(marks, chars).allSatisfy { mark, char in
                mark == "9" ? (char.isASCII && char.isNumber) : mark == char
            }
        }
        let forms: [(String, String)] = [
            ("9999-99-99 99:99:99", "yyyy-MM-dd HH:mm:ss"), ("9999-99-99T99:99:99", "yyyy-MM-dd'T'HH:mm:ss"),
            ("9999-99-99 99:99", "yyyy-MM-dd HH:mm"), ("9999-99-99T99:99", "yyyy-MM-dd'T'HH:mm"),
            ("9999/99/99 99:99:99", "yyyy/MM/dd HH:mm:ss"), ("9999/99/99 99:99", "yyyy/MM/dd HH:mm"),
        ]
        return forms.first { shape($0.0) }?.1
    }

    // MARK: short zone name

    /// Rule 3: true when the place's offset differs from the phone's at `moment`.
    public static func needsZoneName(place: TimeZone, phone: TimeZone, at moment: Date) -> Bool {
        place.secondsFromGMT(for: moment) != phone.secondsFromGMT(for: moment)
    }

    /// The short English name of `zone` at `moment` (`PST` in winter, `PDT` in summer; `GMT+8` for a zone without
    /// one). The same in Chinese and English, like the server's `ClubEventZone.label`.
    public static func shortName(_ zone: TimeZone, at moment: Date) -> String {
        formatter("zzz", zone: zone, locale: Locale(identifier: "en_US")).string(from: moment)
    }

    // MARK: texts

    /// How a moment is written. Chinese and English as the pages write event times today.
    public enum Style: Equatable, Sendable {
        /// 「12月13日 周六 19:30」 / 「Sat, Dec 13 19:30」 (club sessions, event cards).
        case dayTime
        /// 「12月13日 19:30」 / 「Dec 13 19:30」 (orders, refund deadline, ticket validity).
        case monthDayTime
        /// 「12月13日」 / 「Dec 13」.
        case day
        /// 「19:30」.
        case time
        /// 「2026-12-13 19:30」 in both languages (rows that show the server's text today).
        case wall
        /// Own `DateFormatter` patterns, for a page whose words are its own.
        case pattern(zh: String, en: String)

        var patterns: (zh: String, en: String) {
            switch self {
            case .dayTime: return ("M月d日 EEE HH:mm", "EEE, MMM d HH:mm")
            case .monthDayTime: return ("M月d日 HH:mm", "MMM d HH:mm")
            case .day: return ("M月d日", "MMM d")
            case .time: return ("HH:mm", "HH:mm")
            case .wall: return ("yyyy-MM-dd HH:mm", "yyyy-MM-dd HH:mm")
            case .pattern(let zh, let en): return (zh, en)
            }
        }
    }

    /// One moment written at its place.
    public struct Shown: Equatable, Sendable {
        public let moment: Date
        public let zone: TimeZone
        /// The short zone name when rule 3 adds one, else nil.
        public let zoneName: String?
        /// The texts with `zoneName` already added.
        public let zh: String
        public let en: String
    }

    /// `moment` written in `place`, with the short zone name when it differs from `phone` (rule 3).
    public static func shown(_ moment: Date, in place: TimeZone, phone: TimeZone, style: Style) -> Shown {
        let patterns = style.patterns
        let name = needsZoneName(place: place, phone: phone, at: moment) ? shortName(place, at: moment) : nil
        func write(_ pattern: String, _ locale: Locale) -> String {
            let text = formatter(pattern, zone: place, locale: locale).string(from: moment)
            return name.map { "\(text) \($0)" } ?? text
        }
        return Shown(moment: moment, zone: place, zoneName: name,
                     zh: write(patterns.zh, Locale(identifier: "zh_CN")), en: write(patterns.en, Locale(identifier: "en_US")))
    }

    /// The whole rule from the server's fields. Nil when `timezone` is missing or unknown, or no moment reads: the
    /// page then shows exactly what it shows today (an older server sends none of the fields).
    public static func shown(utc: String?, chinaText: String?, timezone: String?, phone: TimeZone,
                             style: Style) -> Shown? {
        guard let place = zone(timezone), let instant = Self.moment(utc: utc, chinaText: chinaText) else { return nil }
        return shown(instant, in: place, phone: phone, style: style)
    }

    /// For a page that slices the server's text today: the same text, in the same pattern, at the place
    /// (`2026-12-12 08:40:00` in China is `2026-12-11 16:40:00` in Los Angeles). No zone name is added. Nil when
    /// `timezone` is unknown or the text does not read (keep the text as today).
    public static func wallText(utc: String?, chinaText: String?, timezone: String?) -> String? {
        guard let place = zone(timezone), let text = chinaText, let read = chinaRead(text) else { return nil }
        let instant = utcMoment(utc) ?? read.date
        return formatter(read.pattern, zone: place, locale: posix).string(from: instant)
    }

    // MARK: parts

    static let posix = Locale(identifier: "en_US_POSIX")

    static func formatter(_ pattern: String, zone: TimeZone, locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(identifier: zone.identifier) ?? zone
        formatter.dateFormat = pattern
        return formatter
    }
}

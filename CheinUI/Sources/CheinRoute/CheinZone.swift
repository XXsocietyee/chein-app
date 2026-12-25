import Foundation

/// Which time zone a time on screen is shown in. The app ships in China and in the US, so this is one rule for every
/// lane (approved 2026-12-22):
///
/// 1. Things that happened to the player use the phone's zone (`player`): messages, posts and replies, walks, runs,
///    check-ins, stamps, visits, notifications, orders (when one was placed or paid, and until when it must be paid).
/// 2. Events and sessions use the zone of their place (`place(_:)`): the zone id the server sends for the item (also
///    when it is Asia/Shanghai), else `eventFallback`: Beijing time for a player of the China market, the phone's zone
///    for everyone else (QA-437: event page, order and ticket say the same time). The same rule shows until when a
///    ticket can be used. The moment itself does not change: a UTC value when the server sends one, else its text
///    read as Beijing time (rule 4), so a US player sees the China text converted, never the raw text.
/// 3. A server day without a time of day, money statements (wallet months, income, invoices, settlements) and a day
///    the server counts (daily check-in, streak, season day) keep Beijing (`beijing`).
/// 4. Reading a server text without a zone keeps Beijing: that is how the server writes it. Only showing it, and
///    grouping it by day, month, today or yesterday, follows rules 1 and 2.
/// 5. A phone in China is on Beijing time, so rule 1 changes nothing there.
///
/// Sample and picture states keep their own pinned zone (Shanghai) so that their pictures do not change.
/// Never keep a `DateFormatter` or `Calendar` built with `player` in a static: the phone's zone can change while the
/// app runs. Read `player` each time, or take the zone as a parameter.
public enum CheinZone {
    /// Rule 1: the phone's zone, following the phone when it changes.
    public static var player: TimeZone { TimeZone.autoupdatingCurrent }

    /// Rules 3 and 4: Beijing time, the zone of server texts that carry none, of server days and of money statements.
    public static var beijing: TimeZone { TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)! }

    /// Rule 2: the zone an event is shown in: the zone id the server sent when it is a valid one, else
    /// `eventFallback`. Tests pass `phone` and `market`.
    public static func place(_ identifier: String?, phone: TimeZone = player,
                             market: String? = CheinRoutePrice.market()) -> TimeZone {
        let text = identifier?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (text.isEmpty ? nil : TimeZone(identifier: text)) ?? eventFallback(phone: phone, market: market)
    }

    /// Rule 2 for an event the server sends no zone for. `market`: the player's market ("CN" / "US", nil while it is
    /// unknown), the one answer the app installs at launch (`CheinRoutePrice.market`).
    public static func eventFallback(phone: TimeZone = player, market: String? = CheinRoutePrice.market()) -> TimeZone {
        market == "CN" ? beijing : phone
    }

    /// A Gregorian calendar in `zone`, for days, months, today and yesterday.
    public static func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    /// `date` written with `style` (its fields and locale kept) in `zone`, by default the phone's.
    public static func formatted(_ date: Date, _ style: Date.FormatStyle, zone: TimeZone = player) -> String {
        var style = style
        style.timeZone = fixed(zone)
        return date.formatted(style)
    }

    /// A fixed copy of `zone` (an `autoupdatingCurrent` value is resolved to the phone's zone right now), for a
    /// formatter that is kept or cached under the zone's id.
    public static func fixed(_ zone: TimeZone) -> TimeZone {
        TimeZone(identifier: zone.identifier) ?? TimeZone(secondsFromGMT: zone.secondsFromGMT()) ?? zone
    }

    /// The server's wall-clock text (`yyyy-MM-dd HH:mm:ss`, `yyyy-MM-dd HH:mm`, with `T` or `/` too), read in Beijing
    /// time and written again in the same pattern in `zone`. A text with its own offset, a day without a time of day
    /// (rule 3) and anything unreadable come back unchanged, so a phone in China shows exactly what the server sent.
    public static func wallText(_ raw: String, in zone: TimeZone) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let pattern = wallPattern(text) else { return raw }
        let read = DateFormatter()
        read.locale = Locale(identifier: "en_US_POSIX")
        read.calendar = Calendar(identifier: .gregorian)
        read.timeZone = beijing
        read.dateFormat = pattern
        guard let date = read.date(from: text) else { return raw }
        let write = DateFormatter()
        write.locale = Locale(identifier: "en_US_POSIX")
        write.calendar = Calendar(identifier: .gregorian)
        write.timeZone = fixed(zone)
        write.dateFormat = pattern
        return write.string(from: date)
    }

    /// `wallText` for an optional value.
    public static func wallText(_ raw: String?, in zone: TimeZone) -> String? {
        raw.map { wallText($0, in: zone) }
    }

    private static func wallPattern(_ text: String) -> String? {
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
}

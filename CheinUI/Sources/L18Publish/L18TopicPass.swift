import Foundation

// publish-topic · 通行证: a route outside mainland China has no tickets and no price. Players enter with the pass,
// which Apple sells; the server needs a self-play price for it, an internal value that is never shown.

/// The pass price itself is one constant on the app side (`L18TopicEditWire.passSelfPlayPrice`); this page never sees it.
enum L18TopicPass {
    /// The route's country: the places decide once one is picked (`L18TopicDraft.stopCountryCodes`, first code; mixed
    /// countries are refused separately), before that the player's market (storefront).
    static func country(placeCodes: [String], storefront: String?) -> String? {
        placeCodes.first ?? L18PublishPlace.normalizedCountry(storefront)
    }

    /// A pass route is any known country other than CN. Unknown stays a Chinese route (tickets in ¥).
    static func isPassRoute(country: String?) -> Bool {
        guard let country else { return false }
        return country != "CN"
    }

    /// The server reads route dates as China time (GMT+8), whatever the phone's time zone is.
    static let chinaTime: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!

    private static func formatter(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = chinaTime
        f.calendar = calendar
        f.timeZone = chinaTime
        f.dateFormat = pattern
        return f
    }

    /// Default dates of a pass route: start today, end (and end of sale) one year later, in the page's
    /// `yyyy-MM-dd HH:mm` shape.
    static func defaultDates(now: Date, calendar given: Calendar = Calendar(identifier: .gregorian)) -> (start: String, end: String) {
        var calendar = given
        calendar.timeZone = chinaTime
        let day = formatter("yyyy-MM-dd")
        let startOfDay = calendar.startOfDay(for: now)
        let later = calendar.date(byAdding: .year, value: 1, to: startOfDay) ?? startOfDay
        return (day.string(from: startOfDay) + " 00:00", day.string(from: later) + " 23:59")
    }

    /// Today's date in China time, the calendars' today (the server reads the dates as China time).
    static func today(now: Date = Date()) -> (y: Int, m: Int, d: Int) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = chinaTime
        let parts: DateComponents = calendar.dateComponents([.year, .month, .day], from: now)
        return (parts.year ?? 2026, parts.month ?? 1, parts.day ?? 1)
    }

    /// The day `days` after the given one.
    static func day(_ y: Int, _ m: Int, _ d: Int, plus days: Int) -> (y: Int, m: Int, d: Int) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = chinaTime
        guard let start = calendar.date(from: DateComponents(year: y, month: m, day: d)),
              let later = calendar.date(byAdding: .day, value: days, to: start) else { return (y, m, d) }
        let parts: DateComponents = calendar.dateComponents([.year, .month, .day], from: later)
        return (parts.year ?? y, parts.month ?? m, parts.day ?? d)
    }

    /// The end of sale (`saleEndAt`) is the route's end: true when that lies after `now`. `yyyy-MM-dd` means the end
    /// of that day.
    static func saleEndIsAhead(end: String, now: Date) -> Bool {
        let text = end.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = formatter("yyyy-MM-dd HH:mm:ss").date(from: text) ?? formatter("yyyy-MM-dd HH:mm").date(from: text) {
            return value > now
        }
        if let day = formatter("yyyy-MM-dd").date(from: text) {
            return day.addingTimeInterval(24 * 60 * 60 - 1) > now
        }
        return false
    }
}

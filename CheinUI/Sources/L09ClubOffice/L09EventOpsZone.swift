import CheinRoute
import Foundation

/// `club-event-ops` dates and times. The app converts nothing: date and time go out exactly as picked. Without the
/// server's `clubEventTimezone` switch the server reads them as China time, so only a phone in China time may create
/// or edit dates; with the switch they carry `timezone` (IANA) and the server reads them in that zone.
public enum L09EventOpsZone {
    /// China time (the server's zone without the switch).
    public static let china: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600) ?? .current

    /// The zone the form's dates and times are picked in.
    public enum Input: String, Sendable, Equatable, CaseIterable {
        /// The phone's own zone (the default).
        case phone
        /// 北京时间 (offered when the phone is elsewhere).
        case china
    }

    /// True when `zone` keeps China's offset on that day (the phone is in China time).
    public static func isChinaTime(_ zone: TimeZone, at instant: Date) -> Bool {
        zone.secondsFromGMT(for: instant) == china.secondsFromGMT(for: instant)
    }

    /// The zone the picked values are in.
    public static func zone(_ input: Input, phone: TimeZone) -> TimeZone {
        input == .china ? china : phone
    }

    /// Creating and editing dates (every pattern): in China time as today, anywhere with the switch on.
    /// Switch off and the phone elsewhere: 暂未开放 before the form.
    public static func seriesWritesOpen(phone: TimeZone, zoneSwitch: Bool, now: Date) -> Bool {
        zoneSwitch || isChinaTime(phone, at: now)
    }

    /// The 时区 row: only with the switch on.
    public static func showsZoneRow(zoneSwitch: Bool) -> Bool { zoneSwitch }

    /// The row's choices: the phone's zone, and 北京时间 when the phone is elsewhere.
    public static func choices(phone: TimeZone, now: Date) -> [Input] {
        isChinaTime(phone, at: now) ? [.phone] : [.phone, .china]
    }

    /// The `timezone` a series write carries: none without the switch; for update-future the series' own zone
    /// (from `series/detail`); for a create the picked zone's IANA name.
    public static func sentZone(zoneSwitch: Bool, input: Input, phone: TimeZone, editing: Bool, seriesZone: String?) -> String? {
        guard zoneSwitch else { return nil }
        if editing { return seriesZone }
        return zone(input, phone: phone).identifier
    }

    /// The zone the dates of the visible form are picked in: an edited series' own zone when it has one.
    public static func pickZone(input: Input, phone: TimeZone, editing: Bool, seriesZone: String?) -> TimeZone {
        if editing, let seriesZone, let zone = TimeZone(identifier: seriesZone) { return zone }
        return zone(input, phone: phone)
    }

    /// `yyyy-MM-dd` of `now` in `zone`.
    public static func today(in zone: TimeZone, now: Date) -> String {
        civil(now, in: zone).date
    }

    /// `count` days from `start` (`yyyy-MM-dd`), start included. Empty when `start` does not parse.
    public static func days(from start: String, count: Int) -> [String] {
        guard count > 0, let parts = dayParts(start) else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? china
        guard let origin = calendar.date(from: DateComponents(year: parts.0, month: parts.1, day: parts.2)) else { return [] }
        var out: [String] = []
        for offset in 0..<count {
            guard let day = calendar.date(byAdding: .day, value: offset, to: origin) else { continue }
            let c = calendar.dateComponents([.year, .month, .day], from: day)
            out.append(String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0))
        }
        return out
    }

    /// The zone a listed session is shown in: the session's own when the server sends one (Asia/Shanghai too),
    /// else the one rule for events (`CheinZone.place`): Beijing in the China market, the phone's elsewhere.
    public static func displayZone(sessionZone: String?, phone: TimeZone,
                                   market: String? = CheinRoutePrice.market()) -> TimeZone {
        CheinZone.place(sessionZone, phone: phone, market: market)
    }

    /// A listed session's moment: 「12月13日 周六 19:30」 and 「Sat, Dec 13 19:30」 in `zone`, with the zone's short name
    /// when it is not the phone's.
    public static func sessionText(_ instant: Date, zone: TimeZone, phone: TimeZone) -> (zh: String, en: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c = calendar.dateComponents([.month, .day, .weekday, .hour, .minute], from: instant)
        let month: Int = c.month ?? 1
        let day: Int = c.day ?? 1
        let weekday: Int = min(max((c.weekday ?? 1) - 1, 0), 6)
        let clock: String = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        let zhWeek: [String] = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let enWeek: [String] = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        let enMonth: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        var zh: String = "\(month)月\(day)日 \(zhWeek[weekday]) \(clock)"
        var en: String = "\(enWeek[weekday]), \(enMonth[min(max(month - 1, 0), 11)]) \(day) \(clock)"
        if zone.identifier != phone.identifier, let short = zone.abbreviation(for: instant) {
            zh += " \(short)"
            en += " \(short)"
        }
        return (zh, en)
    }

    // MARK: parts

    static func instant(date: String, time: String, zone: TimeZone) -> Date? {
        guard let day = dayParts(date) else { return nil }
        let clock = time.split(separator: ":")
        guard clock.count == 2, clock[0].count == 2, clock[1].count == 2,
              let hour = Int(clock[0]), let minute = Int(clock[1]), (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let components = DateComponents(year: day.0, month: day.1, day: day.2, hour: hour, minute: minute)
        guard let instant = calendar.date(from: components) else { return nil }
        // A time skipped by a clock change does not exist on that day.
        let back = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: instant)
        guard back.year == day.0, back.month == day.1, back.day == day.2, back.hour == hour, back.minute == minute else { return nil }
        return instant
    }

    static func civil(_ instant: Date, in zone: TimeZone) -> (date: String, time: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: instant)
        return (String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0),
                String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0))
    }

    static func dayParts(_ key: String) -> (Int, Int, Int)? {
        let parts = key.split(separator: "-")
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? china
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else { return nil }
        let back = calendar.dateComponents([.year, .month, .day], from: date)
        guard back.year == year, back.month == month, back.day == day else { return nil }
        return (year, month, day)
    }
}

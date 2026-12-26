import CheinRoute
import Foundation

/// topic-merchant-apply 可配合日期: one month of the range calendar. Days are keyed `yyyymmdd` (`20261211`), so a
/// range may span months and `<` / `>` still order them. Previews keep the prototype's December 2026 sheet
/// (days before the 11th disabled); live mode starts at today's month and pages forward.
struct L18TpmMonth: Equatable {
    let year: Int
    let month: Int
    /// Blank cells before day 1 (Sunday-first grid).
    let leading: Int
    let count: Int

    static let prototype = L18TpmMonth(year: 2026, month: 12, leading: 2, count: 31)
    static let prototypeMin: Int = 20261211
    /// How far ahead live mode may page (MP merchantapply allows the topic's season; six months covers it).
    static let liveSpan: Int = 6

    static func make(year: Int, month: Int) -> L18TpmMonth {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        var parts = DateComponents()
        parts.year = year
        parts.month = month
        parts.day = 1
        guard let first: Date = calendar.date(from: parts) else { return prototype }
        let weekday: Int = calendar.component(.weekday, from: first)
        let days: Int = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        return L18TpmMonth(year: year, month: month, leading: weekday - 1, count: days)
    }

    /// The offered days are server days, so today is the Beijing day, not the phone's (QA1226-D-09).
    private static var serverCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = CheinZone.beijing
        return calendar
    }

    static func current(_ now: Date = Date()) -> L18TpmMonth {
        let calendar = serverCalendar
        return make(year: calendar.component(.year, from: now), month: calendar.component(.month, from: now))
    }

    static func todayKey(_ now: Date = Date()) -> Int {
        let calendar = serverCalendar
        return calendar.component(.year, from: now) * 10000 + calendar.component(.month, from: now) * 100
            + calendar.component(.day, from: now)
    }

    func key(_ day: Int) -> Int { year * 10000 + month * 100 + day }

    func shifted(_ delta: Int) -> L18TpmMonth {
        let index: Int = year * 12 + (month - 1) + delta
        return L18TpmMonth.make(year: index / 12, month: index % 12 + 1)
    }

    /// Months between `self` and `other` (other − self).
    func distance(to other: L18TpmMonth) -> Int { (other.year * 12 + other.month) - (year * 12 + month) }

    var title: (zh: String, en: String) {
        let names: [String] = ["January", "February", "March", "April", "May", "June", "July", "August",
                               "September", "October", "November", "December"]
        let en: String = month >= 1 && month <= 12 ? "\(names[month - 1]) \(year)" : "\(year)-\(month)"
        return ("\(year)年\(month)月", en)
    }

    /// `20261211` → `2026-12-11` (the wire format of `createStartDay` / `createEndDay`).
    static func wire(_ key: Int) -> String {
        String(format: "%04d-%02d-%02d", key / 10000, (key / 100) % 100, key % 100)
    }

    /// `2026-12-11` (or a longer timestamp starting with it) → `20261211`; nil when it doesn't parse.
    static func key(wire: String) -> Int? {
        let parts: [Substring] = wire.prefix(10).split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              year > 1900, (1...12).contains(month), (1...31).contains(day) else { return nil }
        return year * 10000 + month * 100 + day
    }

    /// `20261211` → (`12月11日`, `Dec 11`).
    static func short(_ key: Int) -> (zh: String, en: String) {
        let names: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let month: Int = (key / 100) % 100
        let day: Int = key % 100
        let en: String = month >= 1 && month <= 12 ? "\(names[month - 1]) \(day)" : "\(month)/\(day)"
        return ("\(month)月\(day)日", en)
    }
}

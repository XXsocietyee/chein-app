import CheinDesign
import CheinRoute
import Foundation

/// How the club pages show what the server sends as text, in the approved HTML's own forms: dates as the HTML writes
/// them on each page, parts joined without a dot left over from a missing one, and no dash for a missing name. Nil (or
/// an empty copy) when there is nothing readable: the page leaves it out. Pure functions, tested in
/// L08LiveTextTests.swift.
enum L08LiveText {
    /// The zone the server's wall-clock text is written in.
    static let serverZone: TimeZone = CheinZone.beijing

    /// club-members `加入 2026-03-02`, club-enroll `2026-08-09`: the server's day as `yyyy-MM-dd`, with ` HH:mm` when
    /// `withTime` and a time is sent. Nil when it cannot be read.
    static func isoDay(_ raw: String?, withTime: Bool = false) -> CheinCopy? {
        guard let text = clean(raw), let date = L08MeetDate.parse(text) else { return nil }
        let format: String = withTime && !isDateOnly(text) ? "yyyy-MM-dd HH:mm" : "yyyy-MM-dd"
        let shown: String = fixed(date, format)
        return CheinCopy(zh: shown, en: shown)
    }

    /// club-enroll `截止 08-09 18:00`: month, day and time when the server sent one.
    static func deadline(_ raw: String?) -> CheinCopy? {
        guard let text = clean(raw), let date = L08MeetDate.parse(text) else { return nil }
        let shown: String = fixed(date, isDateOnly(text) ? "MM-dd" : "MM-dd HH:mm")
        return CheinCopy(zh: shown, en: shown)
    }

    /// club-detail 活动 tag `12月12日 19:30` / `Dec 12, 19:30`: the UTC moment when the server sends one, else its
    /// China-time text, shown in the event's zone (else the phone's). A date alone gets no time.
    static func eventStart(_ start: String, startAt: String?, timeZone: String?, phone: TimeZone = CheinZone.player)
        -> CheinCopy? {
        let zone: TimeZone = L08MeetDate.shownZone(named: timeZone, phone: phone)
        if let moment = ClubDatesSessions.moment(utc: startAt, china: nil) {
            return L08MeetDate.copy(moment, zh: "M月d日 HH:mm", en: "MMM d, HH:mm", zone: zone)
        }
        guard let text = clean(start), let date = L08MeetDate.parse(text) else { return nil }
        if isDateOnly(text) { return L08MeetDate.copy(date, zh: "M月d日", en: "MMM d", zone: serverZone) }
        return L08MeetDate.copy(date, zh: "M月d日 HH:mm", en: "MMM d, HH:mm", zone: zone)
    }

    /// club-join-requests `10 分钟前` / `昨天` for the first week (`CheinPostTime`), then `12月8日 09:12` / `Dec 8, 09:12`.
    static func requestTime(_ raw: String?, now: Date = Date(), phone: TimeZone = CheinZone.player) -> CheinCopy? {
        guard let text = clean(raw), let date = CheinPostTime.date(text) ?? L08MeetDate.parse(text) else { return nil }
        if now.timeIntervalSince(date) < 7 * 24 * 3600 {
            let label: CheinCopy = CheinPostTime.label(text, now: now, timeZone: phone)
            return label.zh.isEmpty ? nil : label
        }
        return L08MeetDate.copy(date, zh: "M月d日 HH:mm", en: "MMM d, HH:mm", zone: phone)
    }

    /// club-group-code: `外滩夜行 · 12月13日 19:30` / `外滩夜行 · Dec 13, 19:30`. No name: the start alone; neither:
    /// 场次 / Session (never a server id). A session with only its Chinese label (samples) keeps the label.
    static func codeSession(_ session: L08CodeSession) -> CheinCopy {
        guard session.hasFields else { return CheinCopy(zh: session.label, en: session.label) }
        let name: CheinCopy? = clean(session.name).flatMap { (text: String) -> CheinCopy? in
            isFiller(text) ? nil : CheinCopy(zh: text, en: text)
        }
        let start: CheinCopy? = codeStart(date: session.startDate, time: session.startTime, timezone: session.timezone,
                                          utc: session.startAtUtc)
        let line: CheinCopy = joined([name, start])
        return line.zh.isEmpty ? CheinCopy(zh: "场次", en: "Session") : line
    }

    /// The start of a session from `startDate` and `startTime` (or a time inside `startDate`), China time read and
    /// shown in China time as the old screen did, or at the route's place when `timezone` names a zone
    /// (`CheinPlaceTime.wallText`, from `utc` when it reads). Nil unless both a day and a time can be read.
    static func codeStart(date: String?, time: String?, timezone: String? = nil, utc: String? = nil) -> CheinCopy? {
        guard let dateText = clean(date) else { return nil }
        let day: String = String(dateText.prefix(10))
        guard isDateOnly(day) else { return nil }
        let timeText: String? = clean(time) ?? (dateText.count > 11 ? String(dateText.dropFirst(11).prefix(5)) : nil)
        guard let clock = timeText else { return nil }
        let china: String = "\(day) \(clock.prefix(5))"
        let wall: String = CheinPlaceTime.wallText(utc: utc, chinaText: china, timezone: timezone) ?? china
        guard let moment = L08MeetDate.parse(wall) else { return nil }
        return L08MeetDate.copy(moment, zh: "M月d日 HH:mm", en: "MMM d, HH:mm", zone: serverZone)
    }

    /// A month and day without a year ("12-31", "08-09 18:00"): 12月31日 / Dec 31, with the time when there is one.
    static func monthDay(_ raw: String?) -> CheinCopy? {
        guard let text = clean(raw) else { return nil }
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

    /// The app's own name for a player who has none, as L06 shows it.
    static let unnamed = CheinCopy(zh: "城瘾玩家", en: "Chein player")

    /// A person's name, or `unnamed` when the server sends none (or a dash). Never a dash.
    static func person(_ raw: String?) -> CheinCopy {
        let text: String = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty || isFiller(text) ? unnamed : CheinCopy(zh: text, en: text)
    }

    /// A dash or dot a provider sends for a missing value.
    static func isFiller(_ text: String) -> Bool {
        ["—", "-", "–", "--", "·", "."].contains(text.trimmingCharacters(in: .whitespaces))
    }

    private static func clean(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        return text
    }

    private static func isDateOnly(_ text: String) -> Bool {
        text.count == 10 && text.split(separator: "-").count == 3
    }

    /// The server's wall-clock text again, in a fixed form (China time, Gregorian, POSIX digits).
    private static func fixed(_ date: Date, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = serverZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}

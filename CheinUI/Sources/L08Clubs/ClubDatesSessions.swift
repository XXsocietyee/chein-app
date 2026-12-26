import CheinDesign
import CheinRoute
import Foundation

// MARK: - club-calendar: `POST /api/club/calendar/sessions`
//
// Review on #792 / #794 (12-22): every row gets five optional fields — `coverUrl`, `placeName`, `myReply`
// (`GOING` or null), `attended` (true / false / null) and `timeZone` (IANA). Not on a server yet; decoded as optional.
// The route's decoder in Core (`Core/ClubCalendarSessions.swift`) is shared and does not decode them, so the page asks
// the app (`ClubDatesSessionsData`) for each month's `data` object as bytes and reads the rows itself. Without a
// registered provider the page keeps `L08ClubsData.clubEvents`; a theme none of the shown sessions belongs to stays
// in the calendar (`withThemes`), and a session without a picture has its theme's (`withCover`).
//
// Missing or null always means: do not show it. No cover → the plain grey digits, never a stock picture.
// `attended == false` shows nothing (no reproach).
//
// Times (server answer on #898, 12-23), the one rule for the calendar:
// 1. The moment: `startAt` / `endAt` (UTC, ISO 8601) when they are sent, else `startDate` / `endDate` read as China
//    time (GMT+8, `ClubDatesRules.legacyZone`), for clubs abroad too. The text is never read in the event's own zone.
// 2. The zone it is shown in: the event's `timezone` (or the present `timeZone`) when it is a valid IANA name, else
//    the phone's zone. No zone name is shown. A series the server set up has "Asia/Shanghai" stored: shown as sent.
// 3. An event stands under the month and day of its start in that zone, never under the server's `month` / `date`
//    (China days). The page reads one month more on each side and keeps each `activityID` once (`shown`).
// 4. The event page, the check-in page and the .ics use the same moment and the same zone: `L08MeetLive.event` takes
//    `startAt` and the event's `timezone` / `timeZone` the same way (`L08MeetEvent.zone`, nil: the phone's zone), and
//    `L08MeetDate` formats in that zone. The text is read as China time everywhere; the .ics stays UTC.

/// The calendar month read. The app registers it with `CheinData.register(ClubDatesSessionsData.self, …)`.
@MainActor
public protocol ClubDatesSessionsData: AnyObject {
    /// The `data` object of `POST /api/club/calendar/sessions` for `clubId` and `month` ("yyyy-MM"), as JSON bytes.
    /// Fail with `ClubDatesSessionsFail.signedOut` / `.membersOnly` / `.gone` when the server says so.
    func clubDatesSessions(clubID: String, month: String) async -> CheinLoad<Data>
}

/// Failure messages a `ClubDatesSessionsData` provider uses so the page can show the right state.
public enum ClubDatesSessionsFail {
    public static let signedOut = "club-dates.signed-out"
    /// 这个俱乐部只对成员开放
    public static let membersOnly = "club-dates.members-only"
    /// 俱乐部不存在
    public static let gone = "club-dates.gone"
}

/// What one month read gave.
enum ClubDatesMonthRead: Equatable {
    case rows([ClubDatesSession])
    case empty
    /// `ClubDatesSessionsFail` message, or nil for any other failure (also a response for another club or month).
    case failed(String?)
}

/// One session row as the server sends it; every new field optional.
struct ClubDatesSession: Equatable {
    enum State: String { case published = "PUBLISHED", unpublished = "UNPUBLISHED", cancelled = "CANCELLED" }

    var activityID: Int
    var name: String?
    /// Wall-clock text, "yyyy-MM-dd HH:mm:ss".
    var startDate: String
    var endDate: String?
    var state: State
    var coverURL: String?
    var placeName: String?
    /// "GOING" or nil.
    var myReply: String?
    var attended: Bool?
    /// IANA name such as "Asia/Shanghai" (`timezone`, or the present `timeZone`). The zone the event is shown in.
    var timeZone: String?
    /// The moment in UTC ("2026-12-20T11:30:00Z"), sent by a newer server. Wins over `startDate` / `endDate`.
    var startAt: String? = nil
    var endAt: String? = nil
    /// The session's topic, when it has one (`topicId`, optional on the server's row). Never an activity id.
    var topicID: Int? = nil
}

enum ClubDatesSessions {
    /// The row as a calendar item, or nil when its start cannot be read. `phone`: the phone's zone (tests pass one).
    static func item(_ row: ClubDatesSession, now: Date, phone: TimeZone = .current) -> ClubDatesItem? {
        let zone = CheinZone.place(row.timeZone, phone: phone)
        guard let start = moment(utc: row.startAt, china: row.startDate) else { return nil }
        let end = moment(utc: row.endAt, china: row.endDate)
        let ended = (end ?? start.addingTimeInterval(2 * 3600)) < now
        let title = clean(row.name) ?? ""
        let place = clean(row.placeName) ?? ""
        let event = L08MeetEvent(
            id: String(row.activityID), activityID: String(row.activityID), topicID: row.topicID.map(String.init), title: CheinCopy(zh: title, en: title), cover: clean(row.coverURL).flatMap(webURL) ?? "",
            month: ClubDatesRules.string(start, "MM", .zh, zone: zone), day: ClubDatesRules.string(start, "dd", .zh, zone: zone),
            dateLine: CheinCopy(zh: "", en: ""), timeLine: CheinCopy(zh: "", en: ""), rowLine: CheinCopy(zh: place, en: place),
            place: CheinCopy(zh: place, en: place), address: CheinCopy(zh: "", en: ""),
            going: nil, cap: nil, ended: ended, reply: row.myReply == "GOING" ? .going : nil, start: start, end: end,
            topicState: ended ? "club-ended" : "club-session"
        )
        return ClubDatesItem(event: event, cancelled: row.state == .cancelled, attended: ended ? row.attended : nil,
                             timeZone: zone, unpublished: row.state == .unpublished)
    }

    /// Rule 1: the UTC moment when the server sends one, else the text read as China time. Never the event's zone.
    static func moment(utc: String?, china: String?) -> Date? {
        if let text = clean(utc) {
            let iso = ISO8601DateFormatter()
            if let date = iso.date(from: text) { return date }
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = iso.date(from: text) { return date }
        }
        return clean(china).flatMap { parse($0, zone: ClubDatesRules.legacyZone) }
    }

    /// Rule 3: the events to show. Every read month in order, each `activityID` once, and an event only when its start
    /// falls in one of the shown months in the zone it is shown in. Events without a start stay (时间待定).
    static func shown(_ months: [String: [ClubDatesItem]], order: [String], shownMonths: [String]) -> [ClubDatesItem] {
        let shownSet = Set(shownMonths)
        var seen = Set<String>()
        var out: [ClubDatesItem] = []
        for key in order {
            for item in months[key] ?? [] {
                guard seen.insert(item.id).inserted else { continue }
                if let start = item.event.start {
                    guard let month = monthKey(start, calendar: ClubDatesRules.calendar(item.zone)),
                          shownSet.contains(month) else { continue }
                }
                out.append(item)
            }
        }
        return out
    }

    /// The calendar's list: the sessions, and every theme of the club none of them belongs to, so an event is there
    /// once. A theme's id gets a prefix: a theme and a session can have the same number.
    static func withThemes(_ sessions: [ClubDatesItem], themes: [ClubDatesItem]) -> [ClubDatesItem] {
        let covered = Set(sessions.compactMap { $0.event.topicID })
        let events = themes.map(\.event)
        var out: [ClubDatesItem] = sessions.map { (item: ClubDatesItem) -> ClubDatesItem in
            var next = item
            next.event = withCover(item.event, themes: events)
            return next
        }
        for theme in themes {
            guard let topicID = theme.event.topicID, !covered.contains(topicID) else { continue }
            var next = theme
            next.event.id = "topic-\(topicID)"
            out.append(next)
        }
        return out
    }

    /// A session without a picture has its own theme's. The place is never taken from the theme: a session can meet
    /// somewhere else.
    static func withCover(_ event: L08MeetEvent, themes: [L08MeetEvent]) -> L08MeetEvent {
        guard event.cover.isEmpty, let topicID = event.topicID,
              let theme = themes.first(where: { $0.topicID == topicID }) else { return event }
        var next = event
        next.cover = theme.cover
        return next
    }

    /// The page state when a month was not read: a refusal before a plain failure. Nil when every month was read.
    static func failedState(_ reads: [ClubDatesMonthRead]) -> String? {
        let states: [String] = reads.compactMap { (read: ClubDatesMonthRead) -> String? in
            guard case .failed(let message) = read else { return nil }
            return state(for: message)
        }
        return states.first { $0 != "error" } ?? states.first
    }

    /// The rows of one month's `data` object. Nil when the response is not for this club and month or a required
    /// field is broken (the page then shows no half list). Optional fields that are missing, null or of the wrong type
    /// are simply not shown.
    static func decode(_ data: Data, clubID: String, month: String) -> [ClubDatesSession]? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        guard text(object["clubId"]) == clubID, object["month"] as? String == month,
              let rows = object["sessions"] as? [[String: Any]] else { return nil }
        var out: [ClubDatesSession] = []
        for row in rows {
            guard let id = int(row["activityId"]), id > 0,
                  let start = row["startDate"] as? String, start.hasPrefix(month),
                  let state = ClubDatesSession.State(rawValue: (row["state"] as? String) ?? "PUBLISHED") else { return nil }
            out.append(ClubDatesSession(
                activityID: id, name: row["name"] as? String, startDate: start, endDate: row["endDate"] as? String,
                state: state, coverURL: row["coverUrl"] as? String, placeName: row["placeName"] as? String,
                myReply: row["myReply"] as? String, attended: row["attended"] as? Bool,
                timeZone: (row["timezone"] as? String) ?? (row["timeZone"] as? String),
                startAt: (row["startAtUtc"] as? String) ?? (row["startAt"] as? String),
                endAt: (row["endAtUtc"] as? String) ?? (row["endAt"] as? String),
                topicID: int(row["topicId"]).flatMap { $0 > 0 ? $0 : nil }
            ))
        }
        return out
    }

    /// One provider answer for one month.
    static func read(_ load: CheinLoad<Data>, clubID: String, month: String) -> ClubDatesMonthRead {
        switch load {
        case .loaded(let data):
            guard let rows = decode(data, clubID: clubID, month: month) else { return .failed(nil) }
            return .rows(rows)
        case .empty: return .empty
        case .failed(let message): return .failed(message)
        case .loading: return .failed(nil)
        }
    }

    /// The phone's zone in a Gregorian calendar: the server's month keys are Gregorian ("2026-12"), whatever calendar
    /// the phone uses (Buddhist or Japanese would give "2569-12" / "0008-12").
    static var phoneCalendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = .current
        return value
    }

    /// The months the page asks for: two back, this one and three ahead ("yyyy-MM", Gregorian, in the phone's zone).
    static func months(around now: Date, calendar: Calendar = phoneCalendar) -> [String] {
        (-2...3).compactMap { offset in
            guard let date = calendar.date(byAdding: .month, value: offset, to: now) else { return nil }
            return monthKey(date, calendar: calendar)
        }
    }

    /// The months the page reads: the shown range and one more on each side. The server's months are China months,
    /// so an evening at the end of a month in the US arrives with the next month (rule 3).
    static func readMonths(around now: Date, calendar: Calendar = phoneCalendar) -> [String] {
        (-3...4).compactMap { offset in
            guard let date = calendar.date(byAdding: .month, value: offset, to: now) else { return nil }
            return monthKey(date, calendar: calendar)
        }
    }

    /// The month key ("yyyy-MM") of `date`, always Gregorian (any other calendar is read as Gregorian in its zone).
    static func monthKey(_ date: Date, calendar: Calendar = phoneCalendar) -> String? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month], from: date)
        guard let year = parts.year, let month = parts.month else { return nil }
        return String(format: "%04d-%02d", year, month)
    }

    /// The month an item was read for: the key it is kept under, not the phone's month of its date (an event on
    /// 1 January 08:00 in Shanghai is still 31 December on a phone in the US).
    static func readMonth(of id: String, in months: [String: [ClubDatesItem]]) -> String? {
        months.first { $0.value.contains { $0.id == id } }?.key
    }

    /// The page state for a failed read: a known failure's state, or the error page.
    static func state(for message: String?) -> String {
        switch message {
        case ClubDatesSessionsFail.signedOut?: return "signed-out"
        case ClubDatesSessionsFail.membersOnly?: return "members-only"
        case ClubDatesSessionsFail.gone?: return "gone"
        default: return "error"
        }
    }

    /// Wall-clock text read in `zone`.
    static func parse(_ text: String, zone: TimeZone) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    private static func int(_ value: Any?) -> Int? {
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() { return number.intValue }
        if let text = value as? String { return Int(text) }
        return nil
    }

    private static func text(_ value: Any?) -> String? {
        if let number = int(value) { return String(number) }
        return value as? String
    }

    private static func clean(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    private static func webURL(_ text: String) -> String? {
        if text.hasPrefix("https://") || text.hasPrefix("http://") { return text }
        #if DEBUG
        // The scripted calendar of the `@live` host states sends a bundled picture name (never the app's provider).
        if L08LiveSamplePictures.bundled.contains(text) { return text }
        #endif
        return nil
    }
}

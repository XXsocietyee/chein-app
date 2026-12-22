import CheinDesign
import CheinRoute
import Foundation

// MARK: - club-calendar: the month read `POST /api/club/calendar/sessions`
//
// Review on #792 (12-22): every row gets five optional fields — `coverUrl`, `placeName`, `myReply` (`GOING` or null),
// `attended` (true / false / null) and `timeZone` (IANA). Not on a server yet; decoded as optional now.
// Missing or null always means: do not show it. No cover → the plain grey digits, never a stock picture. `attended ==
// false` shows nothing (no reproach). Days and times are computed in `timeZone` when it is there, else in the phone's zone.
//
// The route's existing decoder (`Core/ClubCalendarSessions.swift`) is shared and not this page's to change, so the page
// asks for the response's `data` object as bytes and reads the rows itself. When the app registers no provider, the page
// keeps reading `L08ClubsData.clubEvents` as before.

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

/// One session row as the server sends it.
struct ClubDatesSession: Equatable {
    enum State: String { case published = "PUBLISHED", unpublished = "UNPUBLISHED", cancelled = "CANCELLED" }

    var activityID: Int
    var topicID: Int?
    var name: String?
    var startDate: String
    var endDate: String?
    var state: State
    var coverURL: String?
    var placeName: String?
    var going: Bool
    var attended: Bool?
    var timeZone: TimeZone?
}

enum ClubDatesSessions {
    /// The rows of one month's `data` object. Nil when the response is not for this club and month or a required field
    /// is broken (the page then shows its error state rather than half a month). Optional fields that are missing,
    /// null or of the wrong type are simply not shown.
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
                activityID: id,
                topicID: int(row["topicId"]).flatMap { $0 > 0 ? $0 : nil },
                name: nonEmpty(row["name"]),
                startDate: start,
                endDate: nonEmpty(row["endDate"]),
                state: state,
                coverURL: nonEmpty(row["coverUrl"]).flatMap(webURL),
                placeName: nonEmpty(row["placeName"]),
                going: (row["myReply"] as? String) == "GOING",
                attended: row["attended"] as? Bool,
                timeZone: nonEmpty(row["timeZone"]).flatMap(TimeZone.init(identifier:))
            ))
        }
        return out
    }

    /// A row as a calendar item. Times are read in the row's zone, else the phone's.
    static func item(_ row: ClubDatesSession, now: Date) -> ClubDatesItem? {
        let zone = row.timeZone ?? .current
        guard let start = parse(row.startDate, zone: zone) else { return nil }
        let end = row.endDate.flatMap { parse($0, zone: zone) }
        let ended = (end ?? start.addingTimeInterval(2 * 3600)) < now
        let title = row.name ?? ""
        let place = row.placeName ?? ""
        let event = L08MeetEvent(
            id: String(row.activityID), title: CheinCopy(zh: title, en: title), cover: row.coverURL ?? "",
            month: ClubDatesRules.string(start, "MM", .zh, zone: zone), day: ClubDatesRules.string(start, "dd", .zh, zone: zone),
            dateLine: CheinCopy(zh: "", en: ""), timeLine: CheinCopy(zh: "", en: ""), rowLine: CheinCopy(zh: place, en: place),
            place: CheinCopy(zh: place, en: place), address: CheinCopy(zh: "", en: ""),
            going: nil, cap: nil, ended: ended, reply: row.going ? .going : nil, start: start, end: end,
            topicState: ended ? "club-ended" : "club-session"
        )
        return ClubDatesItem(event: event, cancelled: row.state == .cancelled, attended: ended ? row.attended : nil, timeZone: zone)
    }

    /// The months the page reads: two back, this one and three ahead ("yyyy-MM", in the phone's zone).
    static func months(around now: Date, calendar: Calendar = .current) -> [String] {
        (-2...3).compactMap { offset in
            guard let date = calendar.date(byAdding: .month, value: offset, to: now) else { return nil }
            let parts = calendar.dateComponents([.year, .month], from: date)
            guard let year = parts.year, let month = parts.month else { return nil }
            return String(format: "%04d-%02d", year, month)
        }
    }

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

    private static func nonEmpty(_ value: Any?) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    private static func webURL(_ text: String) -> String? {
        text.hasPrefix("https://") || text.hasPrefix("http://") ? text : nil
    }
}

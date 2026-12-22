import CheinDesign
import Foundation

// MARK: - club-calendar: mapping prepared for `POST /api/club/calendar/sessions`
//
// Review on #792 / #794 (12-22): every row will get five optional fields — `coverUrl`, `placeName`, `myReply`
// (`GOING` or null), `attended` (true / false / null) and `timeZone` (IANA). Not on a server yet, and the reader in
// Core (`Core/ClubCalendarSessions.swift`) does not decode them yet, so this page does not read the route. This file
// is only the pure mapping from such a row into `ClubDatesItem`, tested, for the day the reader exists.
//
// Missing or null always means: do not show it. No cover → the plain grey digits, never a stock picture.
// `attended == false` shows nothing (no reproach). The dates are the event's wall-clock text: they are read and shown
// in one zone per event — `timeZone` when the server sends it, else Asia/Shanghai — never in the phone's zone.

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
    /// IANA name such as "Asia/Shanghai".
    var timeZone: String?
}

enum ClubDatesSessions {
    /// The row as a calendar item, or nil when its start cannot be read.
    static func item(_ row: ClubDatesSession, now: Date) -> ClubDatesItem? {
        let named = clean(row.timeZone).flatMap(TimeZone.init(identifier:))
        let zone = named ?? ClubDatesRules.legacyZone
        guard let start = parse(row.startDate, zone: zone) else { return nil }
        let end = row.endDate.flatMap { parse($0, zone: zone) }
        let ended = (end ?? start.addingTimeInterval(2 * 3600)) < now
        let title = clean(row.name) ?? ""
        let place = clean(row.placeName) ?? ""
        let event = L08MeetEvent(
            id: String(row.activityID), title: CheinCopy(zh: title, en: title), cover: clean(row.coverURL).flatMap(webURL) ?? "",
            month: ClubDatesRules.string(start, "MM", .zh, zone: zone), day: ClubDatesRules.string(start, "dd", .zh, zone: zone),
            dateLine: CheinCopy(zh: "", en: ""), timeLine: CheinCopy(zh: "", en: ""), rowLine: CheinCopy(zh: place, en: place),
            place: CheinCopy(zh: place, en: place), address: CheinCopy(zh: "", en: ""),
            going: nil, cap: nil, ended: ended, reply: row.myReply == "GOING" ? .going : nil, start: start, end: end,
            topicState: ended ? "club-ended" : "club-session"
        )
        return ClubDatesItem(event: event, cancelled: row.state == .cancelled, attended: ended ? row.attended : nil, timeZone: named)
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

    private static func clean(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    private static func webURL(_ text: String) -> String? {
        text.hasPrefix("https://") || text.hasPrefix("http://") ? text : nil
    }
}

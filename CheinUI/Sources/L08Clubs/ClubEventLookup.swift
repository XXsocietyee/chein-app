import CheinDesign
import Foundation

// MARK: - club-event: which event the page shows, and which id each of its actions reads (QA-423)
//
// Two ids, never mixed. A calendar session has an activity id (cms_activity) and may have a topic id; a club-events row
// (`L08ClubsData.clubEvents`) is a topic. The route says which one it carries: `activityId` (with the session's `month`,
// read again from `ClubDatesSessionsData`, the same read as the calendar) or `topicId` (looked up among the club-events
// rows). An id that is not there is 活动不存在, never another row. Pure functions, tested in ClubEventLookupTests.swift.

/// The event the page shows, with what the calendar row says about it.
struct ClubEventShown: Equatable {
    var event: L08MeetEvent
    var cancelled: Bool = false

    /// The live page state: a cancelled event stays cancelled, also once it is over.
    var state: String {
        if cancelled { return "cancelled" }
        return event.ended ? "ended" : "normal"
    }
}

enum ClubEventLookup {
    /// What the route asks for.
    struct Ask: Equatable {
        var activityID: String?
        var topicID: String?
        /// The calendar month ("yyyy-MM") the session was read in.
        var month: String?

        init(activityID: String? = nil, topicID: String? = nil, month: String? = nil) {
            self.activityID = Self.clean(activityID)
            self.topicID = Self.clean(topicID)
            self.month = Self.clean(month)
        }

        /// An id param that is not an id (`strict` only): the asked event is not there, never another one.
        var broken = false

        init(params: [String: String]) {
            self.init(activityID: params["activityId"], topicID: params["topicId"], month: params["month"])
        }

        /// `strict`: a route from outside the lane (a link, an invitation), where only positive whole numbers count as
        /// ids and only `yyyy-MM` as a month (`L08Launch`).
        init(params: [String: String], strict: Bool) {
            guard strict else {
                self.init(params: params)
                return
            }
            self.init(activityID: L08Launch.id(params["activityId"]), topicID: L08Launch.id(params["topicId"]),
                      month: L08Launch.month(params["month"]))
            broken = L08Launch.broken(params)
        }

        private static func clean(_ text: String?) -> String? {
            guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return value
        }
    }

    /// The event for `ask`. `sessionRows`: the month's session rows (nil when they were not read). `events`: the
    /// club-events rows. An activity id is looked up only among the sessions, a topic id only among the club-events rows.
    static func find(_ ask: Ask, sessionRows: [ClubDatesSession]?, events: [L08MeetEvent], now: Date,
                     phone: TimeZone = .current) -> ClubEventShown? {
        if ask.broken { return nil }
        if let activityID = ask.activityID {
            guard let rows = sessionRows else { return nil }
            return session(activityID, in: rows, now: now, phone: phone)
        }
        if let topicID = ask.topicID { return topic(topicID, in: events) }
        return nil
    }

    /// What the month reads gave for one activity id.
    enum MonthsResult: Equatable {
        case found(ClubEventShown)
        case notFound
        /// A month could not be read (its `ClubDatesSessionsFail` message, or nil) and no read month has the session.
        case failed(String?)
    }

    /// One activity id among several month reads: with no month in the route (an invitation, a message, another page),
    /// the months the calendar reads (`ClubDatesSessions.readMonths(around:)`). The session itself wins wherever it is:
    /// an activity id is one session, so it can never be another row. Not there and a month not read: failed, never
    /// "not found".
    static func session(_ activityID: String, reads: [ClubDatesMonthRead], now: Date,
                        phone: TimeZone = .current) -> MonthsResult {
        var failure: String??
        for read in reads {
            switch read {
            case .rows(let rows):
                if let hit = session(activityID, in: rows, now: now, phone: phone) { return .found(hit) }
            case .empty:
                continue
            case .failed(let message):
                if failure == nil { failure = .some(message) }
            }
        }
        if let failure { return .failed(failure) }
        return .notFound
    }

    /// The tapped session, as the calendar row shows it.
    static func session(_ activityID: String, in rows: [ClubDatesSession], now: Date,
                        phone: TimeZone = .current) -> ClubEventShown? {
        guard let row = rows.first(where: { String($0.activityID) == activityID }),
              let item = ClubDatesSessions.item(row, now: now, phone: phone) else { return nil }
        return shown(item)
    }

    /// A club-events row by its topic id.
    static func topic(_ topicID: String, in events: [L08MeetEvent]) -> ClubEventShown? {
        events.first { $0.topicID == topicID }.map { ClubEventShown(event: $0) }
    }

    /// A calendar item as the event page shows it: the same name, start, end, zone, place and cover; the date and
    /// time lines in the zone the calendar row uses.
    static func shown(_ item: ClubDatesItem) -> ClubEventShown {
        var event = item.event
        let zone = item.zone
        event.zone = zone
        if let start = event.start {
            event.dateLine = ClubDatesRules.copy(start, zh: "M月d日 EEE", en: "EEE, MMM d", zone: zone)
            let from = ClubDatesRules.copy(start, zh: "HH:mm", en: "HH:mm", zone: zone)
            if let end = event.end {
                let to = ClubDatesRules.copy(end, zh: "HH:mm", en: "HH:mm", zone: zone)
                event.timeLine = CheinCopy(zh: "\(from.zh) – \(to.zh)", en: "\(from.en) – \(to.en)")
            } else {
                event.timeLine = from
            }
        }
        return ClubEventShown(event: event, cancelled: item.cancelled)
    }

    /// The route from a calendar row to `club-event`: the ids the row knows, the club from the route, the read month.
    static func calendarRoute(_ item: ClubDatesItem, clubID: String?, month: String?) -> [String: String] {
        var params: [String: String] = [:]
        if let id = item.event.activityID {
            params["activityId"] = id
            if let month { params["month"] = month }
        }
        if let id = item.event.topicID { params["topicId"] = id }
        if let clubID { params["clubId"] = clubID }
        return params
    }

    /// "主理人 · 俱乐部", empty while no club is loaded (never a sample name).
    static func hostLine(_ club: L08MeetClub?) -> CheinCopy {
        guard let club else { return CheinCopy(zh: "", en: "") }
        // Only the parts the server sent: no dot left over from a missing host.
        return L08LiveText.joined([club.host, club.name])
    }
}

/// Where each action of the event page goes, with the id its target reads. Nil: the id is not known, the action is
/// not offered.
struct ClubEventLinks: Equatable {
    struct Target: Equatable {
        var page: String
        var state: String
        var params: [String: String]
    }

    /// The activity id the check-in form (`ClubArrivalSource`) sends. Nil: no check-in form.
    var checkIn: String?
    /// The session's topic page (`topic-detail` reads a topic id).
    var topic: Target?
    /// 我去: the topic page when there is one, else the page that sells or registers the activity (`activity-detail`).
    var reply: Target?
    /// 看相册 (`meetup-album` reads an activity id).
    var album: Target?
    /// 看下一场: the club's calendar.
    var calendar: Target?

    /// `clubID`: the club of the route (never a sample club in a live page).
    static func of(_ event: L08MeetEvent, clubID: String?) -> ClubEventLinks {
        var club: [String: String] = [:]
        if let clubID, !clubID.isEmpty { club["clubId"] = clubID }
        let topic = event.topicID.map {
            Target(page: "topic-detail", state: "club-session",
                   params: ["id": $0, "via": "session"].merging(club) { first, _ in first })
        }
        let activity = event.activityID.map { Target(page: "activity-detail", state: "normal", params: ["id": $0]) }
        return ClubEventLinks(
            checkIn: event.activityID,
            topic: topic,
            reply: topic ?? activity,
            album: event.activityID.map {
                Target(page: "meetup-album", state: "normal", params: ["activityId": $0].merging(club) { first, _ in first })
            },
            calendar: club.isEmpty ? nil : Target(page: "club-calendar", state: "normal", params: club)
        )
    }
}

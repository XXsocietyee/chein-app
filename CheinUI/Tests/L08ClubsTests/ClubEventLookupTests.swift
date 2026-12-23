import Foundation
import Testing
import CheinDesign
@testable import L08Clubs

// QA-423: the club calendar opens the event that was tapped, and every action reads the id its target reads
// (ClubEventLookup.swift). Functions with their input as parameters; no page is drawn.

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let newYork = TimeZone(identifier: "America/New_York")!

private func session(_ id: Int, name: String = "外滩夜行", start: String = "2026-12-25 19:30:00", end: String? = nil,
                     state: ClubDatesSession.State = .published, place: String? = nil, cover: String? = nil,
                     zone: String? = "Asia/Shanghai", startAt: String? = nil, endAt: String? = nil,
                     topic: Int? = nil) -> ClubDatesSession {
    ClubDatesSession(activityID: id, name: name, startDate: start, endDate: end, state: state, coverURL: cover,
                     placeName: place, myReply: nil, attended: nil, timeZone: zone, startAt: startAt, endAt: endAt,
                     topicID: topic)
}

/// A club-events row (a topic), as `L08MeetLive.event` maps it.
private func topicRow(_ id: String, name: String, start: String = "2026-12-24 19:30:00") -> L08MeetEvent {
    L08MeetLive.event(L08LiveEvent(id: id, name: name, address: "外白渡桥北堍", coverURL: "", start: start,
                                   status: "recruiting", orienteering: false, signups: nil, stations: nil, kilometres: nil),
                      phone: shanghai)
}

private func now() throws -> Date { try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai)) }

private let board = [topicRow("61", name: "苏州河胶片散步"), topicRow("62", name: "豫园寻宝")]

@MainActor @Test func clubEventUnknownIdsAreNotFound() throws {
    let rows = [session(11), session(12)]
    // A board with other upcoming events never stands in for the asked one.
    #expect(ClubEventLookup.find(.init(topicID: "99"), sessionRows: rows, events: board, now: try now()) == nil)
    #expect(ClubEventLookup.find(.init(activityID: "99", month: "2026-12"), sessionRows: rows, events: board,
                                 now: try now()) == nil)
    // An activity id is never looked up among the topic rows, also when the month was not read.
    #expect(ClubEventLookup.find(.init(activityID: "61"), sessionRows: nil, events: board, now: try now()) == nil)
    // No id at all: not found.
    #expect(ClubEventLookup.find(.init(), sessionRows: rows, events: board, now: try now()) == nil)
    #expect(ClubEventLookup.find(.init(params: ["eventId": "61", "clubId": "9"]), sessionRows: rows, events: board,
                                 now: try now()) == nil)
}

@MainActor @Test func clubEventActivityIdNeverOpensATopicWithTheSameNumber() throws {
    // Session 12 belongs to topic 61; topic 11 is another event. Activity id 11 is not session 12, and not topic 11.
    let rows = [session(12, topic: 61)]
    let events = [topicRow("11", name: "另一场")]
    #expect(ClubEventLookup.find(.init(activityID: "11", month: "2026-12"), sessionRows: rows, events: events,
                                 now: try now()) == nil)
    // A topic id that is the number of a session opens no session either.
    #expect(ClubEventLookup.find(.init(topicID: "12"), sessionRows: rows, events: events, now: try now()) == nil)
    let hit = try #require(ClubEventLookup.find(.init(activityID: "12", topicID: "61", month: "2026-12"),
                                                sessionRows: rows, events: events, now: try now()))
    #expect(hit.event.activityID == "12")
    #expect(hit.event.topicID == "61")
    #expect(hit.event.title.zh == "外滩夜行")
}

@MainActor @Test func clubEventShowsTheTappedSessionAsTheCalendarRow() throws {
    let rows = [
        session(11, name: "外滩夜行", place: "外白渡桥北堍"),
        session(12, name: "纽约夜行", start: "2026-12-26 08:30:00", state: .cancelled, place: "Brooklyn Bridge",
                cover: "https://img.example/ny.jpg", zone: "America/New_York",
                startAt: "2026-12-26T00:30:00Z", endAt: "2026-12-26T02:30:00Z")
    ]
    let ask = ClubEventLookup.Ask(params: ["activityId": "12", "month": "2026-12", "clubId": "9"])
    let hit = try #require(ClubEventLookup.find(ask, sessionRows: rows, events: board, now: try now(), phone: shanghai))
    let item = try #require(ClubDatesSessions.item(rows[1], now: try now(), phone: shanghai))
    #expect(hit.event.title.zh == "纽约夜行")
    #expect(hit.event.start == item.event.start)
    #expect(hit.event.end == item.event.end)
    #expect(hit.event.start == ISO8601DateFormatter().date(from: "2026-12-26T00:30:00Z"))
    #expect(hit.event.zone?.identifier == "America/New_York")
    #expect(hit.event.place.zh == "Brooklyn Bridge")
    #expect(hit.event.cover == "https://img.example/ny.jpg")
    // The time as the calendar row shows it: in the event's zone, never Shanghai's.
    #expect(hit.event.timeLine.en == "19:30 – 21:30")
    #expect(hit.event.dateLine.en.contains("Dec 25"))
    #expect(hit.cancelled)
    #expect(hit.state == "cancelled")
    // Over and cancelled: still cancelled.
    let later = try #require(ClubDatesSessions.parse("2027-01-05 09:00:00", zone: shanghai))
    let past = try #require(ClubEventLookup.find(ask, sessionRows: rows, events: board, now: later, phone: shanghai))
    #expect(past.event.ended)
    #expect(past.state == "cancelled")
    // The other row keeps its own name and place.
    let first = try #require(ClubEventLookup.session("11", in: rows, now: try now(), phone: shanghai))
    #expect(first.event.title.zh == "外滩夜行")
    #expect(first.event.place.zh == "外白渡桥北堍")
    #expect(!first.cancelled)
    #expect(first.state == "normal")
}

@MainActor @Test func clubEventCalendarRouteCarriesBothIdsSeparately() throws {
    let item = try #require(ClubDatesSessions.item(session(12, topic: 61), now: try now(), phone: shanghai))
    #expect(ClubEventLookup.calendarRoute(item, clubID: "9", month: "2026-12")
            == ["activityId": "12", "topicId": "61", "month": "2026-12", "clubId": "9"])
    let noTopic = try #require(ClubDatesSessions.item(session(13), now: try now(), phone: shanghai))
    #expect(ClubEventLookup.calendarRoute(noTopic, clubID: "9", month: "2026-12")["topicId"] == nil)
    // The club-events fallback lists topics: only a topic id, never as an activity id.
    let topic = ClubDatesItem(event: topicRow("61", name: "苏州河胶片散步"))
    #expect(ClubEventLookup.calendarRoute(topic, clubID: "9", month: nil) == ["topicId": "61", "clubId": "9"])
}

@MainActor @Test func clubEventSessionRowDecodesItsTopicId() throws {
    let json = #"""
    {"clubId":9,"month":"2026-12","sessions":[
     {"activityId":12,"topicId":61,"startDate":"2026-12-25 19:30:00","state":"PUBLISHED"},
     {"activityId":13,"topicId":null,"startDate":"2026-12-26 19:30:00","state":"PUBLISHED"},
     {"activityId":14,"topicId":0,"startDate":"2026-12-27 19:30:00","state":"PUBLISHED"},
     {"activityId":15,"startDate":"2026-12-28 19:30:00","state":"CANCELLED"}]}
    """#
    let rows = try #require(ClubDatesSessions.decode(Data(json.utf8), clubID: "9", month: "2026-12"))
    #expect(rows.map(\.topicID) == [61, nil, nil, nil])
    #expect(rows.map(\.activityID) == [12, 13, 14, 15])
}

@MainActor @Test func clubEventLinksUseTheIdTheirTargetReads() {
    var both = topicRow("61", name: "外滩夜行")
    both.activityID = "501"
    let links = ClubEventLinks.of(both, clubID: "9")
    #expect(links.checkIn == "501")
    #expect(links.topic?.page == "topic-detail")
    #expect(links.topic?.params["id"] == "61")
    #expect(links.reply == links.topic)
    #expect(links.album?.page == "meetup-album")
    #expect(links.album?.params["activityId"] == "501")
    #expect(links.calendar?.params == ["clubId": "9"])

    var activityOnly = both
    activityOnly.topicID = nil
    let sold = ClubEventLinks.of(activityOnly, clubID: "9")
    #expect(sold.checkIn == "501")
    #expect(sold.topic == nil)
    // 我去 with only an activity id: the page that sells or registers it.
    #expect(sold.reply?.page == "activity-detail")
    #expect(sold.reply?.params == ["id": "501"])

    // Only a topic id: no check-in form and no album; 我去 goes to the topic page.
    let topicOnly = ClubEventLinks.of(topicRow("61", name: "外滩夜行"), clubID: "9")
    #expect(topicOnly.checkIn == nil)
    #expect(topicOnly.album == nil)
    #expect(topicOnly.topic?.params["id"] == "61")
    #expect(topicOnly.reply?.page == "topic-detail")

    var none = activityOnly
    none.activityID = nil
    let nothing = ClubEventLinks.of(none, clubID: "9")
    #expect(nothing.checkIn == nil)
    #expect(nothing.topic == nil)
    #expect(nothing.reply == nil)
    #expect(nothing.album == nil)
}

@MainActor @Test func clubEventLiveWithoutAClubShowsNoSampleClub() throws {
    let host = ClubEventLookup.hostLine(nil)
    #expect(host.zh.isEmpty && host.en.isEmpty)
    #expect(!host.zh.contains(L08MeetFixture.club.name.zh))
    var event = topicRow("61", name: "外滩夜行")
    event.activityID = "501"
    let links = ClubEventLinks.of(event, clubID: nil)
    let targets = [links.topic, links.reply, links.album, links.calendar].compactMap { $0 }
    #expect(!targets.isEmpty)
    for target in targets {
        #expect(!target.params.values.contains(L08MeetFixture.club.id), "sample club in \(target.page)")
        #expect(target.params["clubId"] == nil)
    }
    #expect(links.calendar == nil)
    let item = try #require(ClubDatesSessions.item(session(12), now: try now(), phone: shanghai))
    let route = ClubEventLookup.calendarRoute(item, clubID: nil, month: "2026-12")
    #expect(!route.values.contains(L08MeetFixture.club.id))
    #expect(route["clubId"] == nil)
    // With the route's club, the links carry it.
    #expect(ClubEventLinks.of(event, clubID: "9").album?.params["clubId"] == "9")
}

@MainActor @Test func clubEventActivityIdWithoutAMonthLooksThroughTheCalendarMonths() throws {
    // No month in the route: the months the calendar reads, in order.
    let months = ClubDatesSessions.readMonths(around: try now())
    #expect(months.count >= 2)
    let ask = ClubEventLookup.Ask(params: ["activityId": "12", "clubId": "9"])
    #expect(ask.month == nil)
    // Found in the second read month.
    var reads = months.map { _ in ClubDatesMonthRead.empty }
    reads[0] = .rows([session(11)])
    reads[1] = .rows([session(13, name: "苏州河"), session(12, name: "纽约夜行", place: "Brooklyn Bridge")])
    guard case .found(let hit) = ClubEventLookup.session("12", reads: reads, now: try now(), phone: shanghai) else {
        Issue.record("session 12 not found in the second month")
        return
    }
    #expect(hit.event.activityID == "12")
    #expect(hit.event.title.zh == "纽约夜行")
    #expect(hit.event.place.zh == "Brooklyn Bridge")
    // In none of the months: not found, never another row.
    #expect(ClubEventLookup.session("99", reads: reads, now: try now(), phone: shanghai) == .notFound)
    // One month not read and the session in none of the others: an error, not "not found".
    var broken = reads
    broken[2] = .failed(nil)
    #expect(ClubEventLookup.session("99", reads: broken, now: try now(), phone: shanghai) == .failed(nil))
    let gone = months.map { _ in ClubDatesMonthRead.failed(ClubDatesSessionsFail.gone) }
    #expect(ClubEventLookup.session("12", reads: gone, now: try now(), phone: shanghai) == .failed(ClubDatesSessionsFail.gone))
    // The session in a month that was read is that session, whatever another month gave.
    if case .found(let same) = ClubEventLookup.session("12", reads: broken, now: try now(), phone: shanghai) {
        #expect(same.event.activityID == "12")
    } else {
        Issue.record("session 12 lost because another month failed")
    }
}

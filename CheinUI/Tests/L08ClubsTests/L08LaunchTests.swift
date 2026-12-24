import Foundation
import Testing
import CheinDesign
@testable import L08Clubs

// A club page opened from outside the lane reads the params it was opened with (L08Launch.swift): club-event,
// club-group-code and club-notify with a number, without it, with a broken one, and the page pushed after it.

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

private func now() throws -> Date { try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai)) }

private func session(_ id: Int, topic: Int? = nil) -> ClubDatesSession {
    ClubDatesSession(activityID: id, name: "外滩夜行", startDate: "2026-12-25 19:30:00", endDate: nil, state: .published,
                     coverURL: nil, placeName: nil, myReply: nil, attended: nil, timeZone: "Asia/Shanghai", startAt: nil,
                     endAt: nil, topicID: topic)
}

private func topicRow(_ id: String) -> L08MeetEvent {
    L08MeetLive.event(L08LiveEvent(id: id, name: "苏州河胶片散步", address: "", coverURL: "", start: "2026-12-24 19:30:00",
                                   status: "recruiting", orienteering: false, signups: nil, stations: nil, kilometres: nil),
                      phone: shanghai)
}

@MainActor @Test func launchIDsArePositiveWholeNumbers() {
    #expect(L08Launch.id("12") == "12")
    #expect(L08Launch.id(" 12 ") == "12")
    #expect(L08Launch.id("007") == "7")
    for raw in ["", " ", "0", "-3", "12a", "1.5", "+4", "e-9001-1", "１２", "99999999999999999999"] {
        #expect(L08Launch.id(raw) == nil, "\(raw)")
    }
    #expect(L08Launch.id(nil) == nil)
    #expect(L08Launch.month("2026-12") == "2026-12")
    for raw in ["2026-13", "2026-1", "26-12", "2026-12-01", "abcd-ef", ""] {
        #expect(L08Launch.month(raw) == nil, "\(raw)")
    }
}

@MainActor @Test func launchRootPageReadsItsOwnParamOnly() {
    // With a number: the link's id, whatever the lane handed over before.
    #expect(L08Launch.pick("activityId", params: ["activityId": "41"], root: true, handOver: "7") == "41")
    // Without it: nothing (a hand-over left by another page never reaches a page opened by a link).
    #expect(L08Launch.pick("activityId", params: [:], root: true, handOver: "7") == nil)
    // A broken one: no id, never the hand-over.
    #expect(L08Launch.pick("activityId", params: ["activityId": "abc"], root: true, handOver: "7") == nil)
    #expect(L08Launch.pick("topicId", params: ["topicId": "0"], root: false, handOver: "7") == nil)
    #expect(L08Launch.broken(["topicId": "0"]))
    #expect(!L08Launch.broken(["topicId": "61", "clubId": "x"]))
}

@MainActor @Test func launchPushedPageKeepsTheLaneHandOver() {
    // A page pushed in the lane: its route's param wins, else the hand-over of the page that opened it.
    #expect(L08Launch.pick("topicId", params: [:], root: false, handOver: "e-9001-1") == "e-9001-1")
    #expect(L08Launch.pick("topicId", params: ["topicId": "62"], root: false, handOver: "61") == "62")
}

@MainActor @Test func launchParamNeverLeaksIntoTheNextPushedPage() {
    // The root was opened with an activity; the lane pushes club-notify and club-group-code with no params.
    let rootParams: [String: String] = ["activityId": "41", "topicId": "61", "clubId": "9001"]
    let lane = L08Session()
    lane.open("club-notify", clubID: "9001")
    lane.open("club-group-code", clubID: "9001")
    for route in lane.path {
        #expect(route.params.isEmpty)
        #expect(L08Launch.pick("activityId", params: route.params, root: false, handOver: nil) == nil)
        #expect(L08Launch.pick("topicId", params: route.params, root: false, handOver: nil) == nil)
    }
    #expect(L08Launch.pick("activityId", params: rootParams, root: true, handOver: nil) == "41")
}

@MainActor @Test func launchGroupCodeWithTopicAndNoClub() {
    // A group-code link with a topic and no club: the theme is read (the old page did the same).
    let params: [String: String] = ["topicId": "61"]
    #expect(L08Launch.pick("topicId", params: params, root: true, handOver: nil) == "61")
    #expect(L08Launch.pick("activityId", params: params, root: true, handOver: nil) == nil)
    #expect(params["id"] ?? params["clubId"] == nil)
}

@MainActor @Test func launchGroupCodeStart() {
    // A session link has no theme and no club: the code is issued at once, never 缺少路线或场次信息.
    #expect(L08GroupCodeLive.start(clubID: nil, topicID: nil, activityID: "52") == .issue)
    #expect(L08GroupCodeLive.start(clubID: "9001", topicID: nil, activityID: "52") == .issue)
    #expect(L08GroupCodeLive.start(clubID: nil, topicID: "61", activityID: "52") == .issue)
    #expect(L08GroupCodeLive.start(clubID: nil, topicID: "61", activityID: nil) == .sessions)
    #expect(L08GroupCodeLive.start(clubID: "9001", topicID: nil, activityID: nil) == .themes)
    #expect(L08GroupCodeLive.start(clubID: nil, topicID: nil, activityID: nil) == .invalid)
}

@MainActor @Test func launchEventFromALink() throws {
    let rows = [session(11), session(12, topic: 61)]
    let events = [topicRow("61")]
    // With a number: that session.
    let ask = ClubEventLookup.Ask(params: ["activityId": "12", "month": "2026-12"], strict: true)
    let hit = try #require(ClubEventLookup.find(ask, sessionRows: rows, events: events, now: try now()))
    #expect(hit.event.activityID == "12")
    // Without it: not found, never the club's next event.
    let none = ClubEventLookup.Ask(params: ["clubId": "9001"], strict: true)
    #expect(ClubEventLookup.find(none, sessionRows: rows, events: events, now: try now()) == nil)
    // A broken one: not found, also when a topic id is there too.
    for broken in [["activityId": "12x"], ["activityId": "-12", "topicId": "61"], ["topicId": "0"]] {
        let bad = ClubEventLookup.Ask(params: broken, strict: true)
        #expect(bad.broken)
        #expect(ClubEventLookup.find(bad, sessionRows: rows, events: events, now: try now()) == nil)
    }
    // A broken month is no month: the calendar's own months are read.
    #expect(ClubEventLookup.Ask(params: ["activityId": "12", "month": "12/2026"], strict: true).month == nil)
    // A session that no longer exists: not found.
    let gone = ClubEventLookup.Ask(params: ["activityId": "99", "month": "2026-12"], strict: true)
    #expect(ClubEventLookup.find(gone, sessionRows: rows, events: events, now: try now()) == nil)
    // Inside the lane the fixture's ids stay readable.
    #expect(!ClubEventLookup.Ask(params: ["topicId": "e-9001-1"]).broken)
}

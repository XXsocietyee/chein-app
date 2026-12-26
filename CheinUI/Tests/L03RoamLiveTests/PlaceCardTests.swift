import Foundation
import Testing
@testable import L03RoamLive

// ui-1 place-card: the hand-over params, what is left out, and the copy the facts and rows show.

@Test func placeCardNeedsNameAndCoordinate() {
    #expect(PlaceCardPlace(params: [:]) == nil)
    #expect(PlaceCardPlace(params: ["name": "永嘉路红砖街角"]) == nil)
    #expect(PlaceCardPlace(params: ["name": " ", "lat": "31.2", "lng": "121.4"]) == nil)
    // The mini-program's zero sentinel is not a place.
    #expect(PlaceCardPlace(params: ["name": "A", "lat": "0", "lng": "121.4"]) == nil)
    #expect(PlaceCardPlace(params: ["name": "A", "lat": "95", "lng": "121.4"]) == nil)
    #expect(PlaceCardPlace(params: ["name": "A", "lat": "31.2", "lng": "121.4"]) != nil)
}

@Test func placeCardLeavesOutWhatTheServerDidNotSend() throws {
    let place = try #require(PlaceCardPlace(params: ["name": "A", "lat": "31.2", "lng": "121.4", "addr": "  ", "phone": "", "photo": "http://x/y.jpg"]))
    #expect(place.address == nil)
    #expect(place.phone == nil)
    #expect(place.phoneURL == nil)
    #expect(place.opening == nil)
    #expect(place.meeting == nil)
    #expect(place.photo == nil) // https only
    #expect(place.poiID == nil)
    #expect(place.favourited == false)
}

@Test func placeCardParamsRoundTrip() throws {
    let place = PlaceCardPlace(
        name: "永嘉路红砖街角", subtitle: "集合点 · 上海徐汇", latitude: 31.2095, longitude: 121.4553,
        address: "永嘉路与陕西南路路口", phone: "021-6433 0000", opening: "全天",
        photo: URL(string: "https://example.com/p.jpg"), meeting: Date(timeIntervalSince1970: 1_798_351_200),
        poiID: 3, favourited: true
    )
    let back = try #require(PlaceCardPlace(params: place.params))
    #expect(back == place)
    #expect(back.phoneURL?.absoluteString == "tel:02164330000")
}

@Test func placeCardMeetingAcceptsIsoAndEpoch() {
    let iso = PlaceCardPlace.date("2026-12-27T06:00:00Z")
    let seconds = PlaceCardPlace.date("1798351200")
    let millis = PlaceCardPlace.date("1798351200000")
    #expect(iso != nil)
    #expect(iso == seconds)
    #expect(seconds == millis)
    #expect(PlaceCardPlace.date("soon") == nil)
}

@Test func placeCardCopy() throws {
    #expect(PlaceCardText.minutes(240, .zh) == "4 分钟")
    #expect(PlaceCardText.minutes(240, .en) == "4 min")
    #expect(PlaceCardText.minutes(20, .zh) == "1 分钟")
    #expect(PlaceCardText.minutes(5400, .zh) == "1 小时 30 分")
    #expect(PlaceCardText.meters(290, .zh) == "290 米")
    #expect(PlaceCardText.meters(290, .en) == "290 m")
    #expect(PlaceCardText.meters(1250, .zh) == "1.3 公里")
    #expect(PlaceCardText.meters(2000, .en) == "2 km")
    let date = try #require(PlaceCardPlace.date("2026-12-27T06:00:00Z"))
    let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
    #expect(PlaceCardText.meeting(date, .zh, timeZone: shanghai) == "12 月 27 日 14:00")
    #expect(PlaceCardText.meeting(date, .en, timeZone: shanghai) == "Dec 27, 14:00")
}

/// CheinZone rule 2: 集合 is an event time, shown in the zone the server sent for it, else the phone's, as in the
/// club calendar and on the order page.
@Test func placeCardMeetingFollowsTheEventZoneRule() throws {
    let newYork = try #require(TimeZone(identifier: "America/New_York"))
    let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
    // 2026-12-21 08:30 China time: 19:30 on the 20th in New York.
    let date = try #require(PlaceCardPlace.date("2026-12-21T00:30:00Z"))
    let bare = try #require(PlaceCardPlace(params: ["name": "A", "lat": "31.2", "lng": "121.4", "meet": "2026-12-21T00:30:00Z"]))
    #expect(bare.zoneID == nil)
    // No zone, phone in New York: the phone's time.
    #expect(bare.meetingZone(phone: newYork).identifier == "America/New_York")
    #expect(PlaceCardText.meeting(date, .zh, timeZone: bare.meetingZone(phone: newYork)) == "12 月 20 日 19:30")
    // No zone, phone in Shanghai: as before.
    #expect(PlaceCardText.meeting(date, .zh, timeZone: bare.meetingZone(phone: shanghai)) == "12 月 21 日 08:30")
    // Zone Asia/Shanghai, phone in New York: China time.
    let china = try #require(PlaceCardPlace(params: ["name": "A", "lat": "31.2", "lng": "121.4", "tz": "Asia/Shanghai"]))
    #expect(PlaceCardText.meeting(date, .zh, timeZone: china.meetingZone(phone: newYork)) == "12 月 21 日 08:30")
    // An unknown zone counts as none.
    let unknown = try #require(PlaceCardPlace(params: ["name": "A", "lat": "31.2", "lng": "121.4", "tz": "Nowhere/City"]))
    #expect(unknown.meetingZone(phone: newYork).identifier == "America/New_York")
    // A place the server puts in New York shows New York time on any phone.
    let away = try #require(PlaceCardPlace(params: ["name": "A", "lat": "40.7", "lng": "-74", "tz": "America/New_York"]))
    #expect(PlaceCardText.meeting(date, .en, timeZone: away.meetingZone(phone: shanghai)) == "Dec 20, 19:30")
    #expect(away.params["tz"] == "America/New_York")
}

@Test func placeCardAmapIsWalkingToTheGivenCoordinate() throws {
    let place = PlaceCardPlace(name: "A", latitude: 31.2, longitude: 121.4)
    let url = try #require(place.amapURL)
    #expect(url.scheme == "iosamap")
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    #expect(items.first { $0.name == "t" }?.value == "2")
    #expect(items.first { $0.name == "dev" }?.value == "0")
    #expect(items.first { $0.name == "dlat" }?.value == "31.2")
}

/// The sample's marks over the map: the middle stands in for the pin only before the first camera tick; after that a
/// missing position means no pin, and one missing point means no walking line (never a line through the rest).
@Test func placeCardSampleMarksNeverGuessAPosition() {
    let size = CGSize(width: 300, height: 160)
    let a = CGPoint(x: 10, y: 20), b = CGPoint(x: 40, y: 60), c = CGPoint(x: 90, y: 30)

    let first = PlaceCardMarks.layout(pin: nil, line: [a, b, c], cameraTick: 0, size: size)
    #expect(first.pin == CGPoint(x: 150, y: 80))
    #expect(first.line == [a, b, c])

    let moved = PlaceCardMarks.layout(pin: nil, line: [a, b, c], cameraTick: 3, size: size)
    #expect(moved.pin == nil)
    #expect(moved.line == [a, b, c])

    let projected = PlaceCardMarks.layout(pin: c, line: [a, nil, c], cameraTick: 3, size: size)
    #expect(projected.pin == c)
    #expect(projected.line.isEmpty)

    #expect(PlaceCardMarks.layout(pin: c, line: [], cameraTick: 0, size: size).line.isEmpty)
}

@Test func placeCardMovesALongNameUnderTheBar() {
    #expect(!PlaceCardTitle.wraps("永嘉路红砖街角", "集合点 · 上海徐汇"))
    #expect(!PlaceCardTitle.wraps("Riverside Coffee", nil))
    #expect(PlaceCardTitle.wraps("上海市虹口区北外滩滨江步道观景平台", nil))
    #expect(PlaceCardTitle.wraps("The Old Waterfront Warehouse Bookshop", nil))
}

import Foundation
import Testing
@testable import CheinRoute

// CheinZone: the one time-zone rule. Every case names its zone, so the machine's own zone never matters.

private let newYork = TimeZone(identifier: "America/New_York")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

@Test func serverWallTextMovesToTheNewYorkEvening() {
    // The server writes Beijing wall time: 08:40 on Dec 12 in Beijing is 19:40 on Dec 11 in New York.
    #expect(CheinZone.wallText("2026-12-12 08:40:00", in: newYork) == "2026-12-11 19:40:00")
    #expect(CheinZone.wallText("2026-12-12 08:40", in: newYork) == "2026-12-11 19:40")
    #expect(CheinZone.wallText("2026-12-12T08:40:00", in: newYork) == "2026-12-11T19:40:00")
    #expect(CheinZone.wallText("2026/12/12 08:40:00", in: newYork) == "2026/12/11 19:40:00")
}

@Test func serverWallTextInShanghaiIsUnchanged() {
    #expect(CheinZone.wallText("2026-12-12 08:40:00", in: shanghai) == "2026-12-12 08:40:00")
    #expect(CheinZone.wallText("2026-12-11 21:30", in: shanghai) == "2026-12-11 21:30")
}

@Test func serverDayWithoutATimeNeverMoves() {
    #expect(CheinZone.wallText("2026-12-12", in: newYork) == "2026-12-12")
    #expect(CheinZone.wallText("2026-12-12", in: shanghai) == "2026-12-12")
}

@Test func textWithItsOwnOffsetOrUnreadableTextIsKept() {
    #expect(CheinZone.wallText("2026-12-12T08:40:00+08:00", in: newYork) == "2026-12-12T08:40:00+08:00")
    #expect(CheinZone.wallText("12-12 08:40", in: newYork) == "12-12 08:40")
    #expect(CheinZone.wallText("", in: newYork) == "")
    #expect(CheinZone.wallText(nil, in: newYork) == nil)
}

@Test func placeZoneIsTheServersIdElseThePhones() {
    #expect(CheinZone.place("America/New_York", phone: shanghai).identifier == "America/New_York")
    #expect(CheinZone.place(" Asia/Shanghai ", phone: newYork).identifier == "Asia/Shanghai")
    #expect(CheinZone.place(nil, phone: newYork).identifier == "America/New_York")
    #expect(CheinZone.place("  ", phone: newYork).identifier == "America/New_York")
    #expect(CheinZone.place("Not/AZone", phone: newYork).identifier == "America/New_York")
    #expect(CheinZone.place(nil, phone: shanghai).identifier == "Asia/Shanghai")
    #expect(CheinZone.beijing.identifier == "Asia/Shanghai")
}

/// QA-437: an event without a zone. China market: Beijing time wherever the phone is. US market: the phone's zone.
@Test func eventWithoutAZoneFollowsTheMarket() {
    #expect(CheinZone.eventFallback(phone: newYork, market: "CN").identifier == "Asia/Shanghai")
    #expect(CheinZone.eventFallback(phone: newYork, market: "US").identifier == "America/New_York")
    #expect(CheinZone.eventFallback(phone: newYork, market: nil).identifier == "America/New_York")
    #expect(CheinZone.place(nil, phone: newYork, market: "CN").identifier == "Asia/Shanghai")
    #expect(CheinZone.place("Not/AZone", phone: newYork, market: "CN").identifier == "Asia/Shanghai")
    #expect(CheinZone.place("America/New_York", phone: shanghai, market: "CN").identifier == "America/New_York")
}

/// The server's text is China time in both markets: a US phone shows it converted, never the raw text.
@Test func eventTextIsReadAsChinaTimeInBothMarkets() {
    let sent = "2026-12-21 08:30:00"
    #expect(CheinZone.wallText(sent, in: CheinZone.eventFallback(phone: newYork, market: "US")) == "2026-12-20 19:30:00")
    #expect(CheinZone.wallText(sent, in: CheinZone.eventFallback(phone: newYork, market: "CN")) == sent)
}

@Test func playerZoneIsThePhonesZone() {
    #expect(CheinZone.player.identifier == TimeZone.current.identifier)
}

/// A post read from Beijing text, older than a week, shows its date in the phone's zone.
@Test func olderPostDateInNewYorkIsTheEveningBefore() throws {
    let now = try #require(CheinPostTime.date("2026-12-19 10:48:00"))
    let label = CheinPostTime.label("2026-12-04 08:40:00", now: now, timeZone: newYork)
    #expect(label.zh == "12月3日")
    #expect(label.en == "Dec 3")
}

@Test func olderPostDateInShanghaiIsUnchanged() throws {
    let now = try #require(CheinPostTime.date("2026-12-19 10:48:00"))
    let label = CheinPostTime.label("2026-12-04 08:40:00", now: now, timeZone: shanghai)
    #expect(label.zh == "12月4日")
    #expect(label.en == "Dec 4")
}

/// `wallText` reads through `CheinPlaceTime.chinaRead`, the one reader of the server's China text.
@Test func cheinZoneWallTextStillReadsChinaTimeThroughTheSharedReader() {
    #expect(CheinZone.wallText("2026-12-12 08:40:00", in: newYork) == "2026-12-11 19:40:00")
    #expect(CheinZone.wallText("2026-12-12", in: newYork) == "2026-12-12")
    #expect(CheinZone.wallText("2026-12-12T08:40:00+08:00", in: newYork) == "2026-12-12T08:40:00+08:00")
}

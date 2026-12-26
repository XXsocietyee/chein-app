import Foundation
import Testing
@testable import CheinRoute

// CheinPlaceTime publishing side: a clock time picked at the place, sent as the China text the server reads. Fixed
// zones and dates only; the machine's own zone never matters.

private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

private func at(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

@Test func shanghaiPlaceKeepsTheTextAsItIs() {
    #expect(CheinPlaceTime.chinaWall("2026-12-12 19:30", at: shanghai) == "2026-12-12 19:30")
    #expect(CheinPlaceTime.chinaWall("2026-12-12 19:30:00", at: shanghai) == "2026-12-12 19:30:00")
    #expect(CheinPlaceTime.pickedZoneName(wall: "2026-12-12 19:30", place: shanghai, phone: shanghai) == nil)
}

@Test func losAngelesPlaceInWinterAndSummer() {
    #expect(CheinPlaceTime.placeMoment(wall: "2026-12-11 16:40", in: losAngeles) == at(1_797_036_000))
    #expect(CheinPlaceTime.chinaWall("2026-12-11 16:40", at: losAngeles) == "2026-12-12 08:40")
    #expect(CheinPlaceTime.chinaWall("2026-12-11 19:30", at: losAngeles) == "2026-12-12 11:30")
    #expect(CheinPlaceTime.chinaWall("2026-07-03 19:00", at: losAngeles) == "2026-07-04 10:00")
}

@Test func zoneNameOnlyWhenThePhoneIsElsewhere() {
    #expect(CheinPlaceTime.pickedZoneName(wall: "2026-12-11 19:30", place: losAngeles, phone: losAngeles) == nil)
    #expect(CheinPlaceTime.pickedZoneName(wall: "2026-12-11 19:30", place: losAngeles, phone: shanghai) == "PST")
    #expect(CheinPlaceTime.pickedZoneName(wall: "2026-07-03 19:00", place: losAngeles, phone: shanghai) == "PDT")
    #expect(CheinPlaceTime.pickedZoneName(wall: "2026-12-11 19:30", place: shanghai, phone: losAngeles) == "GMT+8")
}

@Test func aTimeTheClocksSkipIsTheMomentAfterTheJump() {
    // 2026-03-08 in Los Angeles: 02:00 PST jumps to 03:00 PDT, so 02:30 does not exist.
    #expect(CheinPlaceTime.placeMoment(wall: "2026-03-08 02:30", in: losAngeles) == at(1_772_965_800))
    #expect(CheinPlaceTime.placeMoment(wall: "2026-03-08 03:30", in: losAngeles) == at(1_772_965_800))
    #expect(CheinPlaceTime.chinaWall("2026-03-08 02:30", at: losAngeles) == "2026-03-08 18:30")
    #expect(CheinPlaceTime.chinaWall("2026-03-08 01:30", at: losAngeles) == "2026-03-08 17:30")
}

@Test func aTimeThatHappensTwiceIsTheFirst() {
    // 2026-11-01 in Los Angeles: 01:30 PDT, then 01:30 PST an hour later.
    #expect(CheinPlaceTime.placeMoment(wall: "2026-11-01 01:30", in: losAngeles) == at(1_793_521_800))
    #expect(CheinPlaceTime.chinaWall("2026-11-01 01:30", at: losAngeles) == "2026-11-01 16:30")
    #expect(CheinPlaceTime.chinaWall("2026-11-01 02:30", at: losAngeles) == "2026-11-01 18:30")
    #expect(CheinPlaceTime.pickedZoneName(wall: "2026-11-01 01:30", place: losAngeles, phone: shanghai) == "PDT")
}

@Test func placeTimeRoundTripsThroughTheServersFields() {
    // Opening an event at its place and sending the same clock back gives the server's own text.
    for china in ["2026-12-12 08:40:00", "2026-07-04 10:00:00", "2026-11-01 16:30:00", "2026-11-01 17:30:00"] {
        let place = CheinPlaceTime.wallText(utc: nil, chinaText: china, timezone: "America/Los_Angeles")
        #expect(place != nil)
        let back = place.flatMap { CheinPlaceTime.chinaWall($0, at: losAngeles) }
        // 17:30 in China is the second 01:30 in Los Angeles; sent back unchanged it is not sent (the form compares texts).
        if china != "2026-11-01 17:30:00" { #expect(back == china, "\(china)") }
    }
}

@Test func unreadableTextGivesNothing() {
    for text in ["", "2026-12-11", "12-11 19:30", "tomorrow"] {
        #expect(CheinPlaceTime.chinaWall(text, at: losAngeles) == nil, "\(text)")
    }
}

@Test func nowAtThePlace() {
    #expect(CheinPlaceTime.wallNow(at(1_797_036_000), in: losAngeles) == "2026-12-11 16:40")
    #expect(CheinPlaceTime.wallNow(at(1_797_036_000), in: shanghai) == "2026-12-12 08:40")
}

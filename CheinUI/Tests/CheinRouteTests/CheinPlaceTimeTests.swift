import Foundation
import Testing
@testable import CheinRoute

// CheinPlaceTime: the time of an event, route, ticket or order at its place. Every case names its zones and dates,
// so the machine's own zone and language never matter.

private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!
private let vancouver = TimeZone(identifier: "America/Vancouver")!
private let phoenix = TimeZone(identifier: "America/Phoenix")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let la = "America/Los_Angeles"

private func at(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

// MARK: the zone

@Test func placeZoneIsAnIanaRegionName() {
    #expect(CheinPlaceTime.zone(la)?.identifier == la)
    #expect(CheinPlaceTime.zone(" America/Los_Angeles\n")?.identifier == la)
    #expect(CheinPlaceTime.zone("Asia/Shanghai")?.identifier == "Asia/Shanghai")
    #expect(CheinPlaceTime.zone("UTC") != nil)
}

@Test func missingOrUnknownZoneIsNotGuessed() {
    for value in [nil, "", "   ", "Not/AZone", "PST", "america/los_angeles", String(repeating: "A", count: 65)] as [String?] {
        #expect(CheinPlaceTime.zone(value) == nil, "\(value ?? "nil")")
    }
}

@Test func offsetsDressedAsNamesAreRefusedLikeOnTheServer() {
    for value in ["+08:00", "-07:00", "Etc/GMT+8", "Etc/GMT-8", "GMT+8", "GMT-03", "UTC+8", "utc-5", "UT+1"] {
        #expect(CheinPlaceTime.zone(value) == nil, "\(value)")
    }
}

// MARK: the moment

@Test func chinaTextIsReadAsChinaTimeNeverAsThePhones() {
    // 08:40 on Dec 12 in China is 00:40 UTC.
    #expect(CheinPlaceTime.chinaMoment("2026-12-12 08:40:00") == at(1_797_036_000))
    #expect(CheinPlaceTime.chinaMoment("2026-12-12 08:40") == at(1_797_036_000))
    #expect(CheinPlaceTime.chinaMoment("2026-12-12T08:40:00") == at(1_797_036_000))
    #expect(CheinPlaceTime.chinaMoment("2026/12/12 08:40:00") == at(1_797_036_000))
    #expect(CheinPlaceTime.chinaMoment("2026-12-12") == nil)
    #expect(CheinPlaceTime.chinaMoment("12-12 08:40") == nil)
    #expect(CheinPlaceTime.chinaMoment(nil) == nil)
}

@Test func utcFieldNeedsItsOwnOffset() {
    #expect(CheinPlaceTime.utcMoment("2026-12-12T00:40:00Z") == at(1_797_036_000))
    #expect(CheinPlaceTime.utcMoment("2026-12-12T00:40:00.000Z") == at(1_797_036_000))
    #expect(CheinPlaceTime.utcMoment("2026-12-12T08:40:00+08:00") == at(1_797_036_000))
    #expect(CheinPlaceTime.utcMoment("2026-12-12T00:40:00") == nil)
    #expect(CheinPlaceTime.utcMoment("2026-12-12 08:40:00") == nil)
    #expect(CheinPlaceTime.utcMoment("") == nil)
    #expect(CheinPlaceTime.utcMoment(nil) == nil)
}

@Test func utcFieldWinsOverTheChinaText() {
    #expect(CheinPlaceTime.moment(utc: "2026-12-11T00:40:00Z", chinaText: "2026-12-12 08:40:00") == at(1_796_949_600))
    #expect(CheinPlaceTime.moment(utc: nil, chinaText: "2026-12-12 08:40:00") == at(1_797_036_000))
    #expect(CheinPlaceTime.moment(utc: "garbage", chinaText: "2026-12-12 08:40:00") == at(1_797_036_000))
    #expect(CheinPlaceTime.moment(utc: nil, chinaText: nil) == nil)
}

// MARK: shown at the place

@Test func losAngelesWinterOnAChinaPhoneTheLocalDateIsTheDayBefore() {
    let shown = CheinPlaceTime.shown(utc: "2026-12-12T00:40:00Z", chinaText: "2026-12-12 08:40:00", timezone: la,
                                     phone: shanghai, style: .dayTime)
    #expect(shown?.zh == "12月11日 周五 16:40 PST")
    #expect(shown?.en == "Fri, Dec 11 16:40 PST")
    #expect(shown?.zoneName == "PST")
    #expect(shown?.zone.identifier == la)
}

@Test func losAngelesSummerFromTheChinaTextAlone() {
    // An answer without the UTC field: the text is China time. 10:00 Jul 4 in China is 19:00 Jul 3 PDT.
    let shown = CheinPlaceTime.shown(utc: nil, chinaText: "2026-07-04 10:00:00", timezone: la, phone: shanghai,
                                     style: .dayTime)
    #expect(shown?.zh == "7月3日 周五 19:00 PDT")
    #expect(shown?.en == "Fri, Jul 3 19:00 PDT")
}

@Test func nightTheClocksGoForwardInLosAngeles() {
    // 2026-03-08: 02:00 PST becomes 03:00 PDT (10:00 UTC).
    let before = CheinPlaceTime.shown(utc: "2026-03-08T09:30:00Z", chinaText: nil, timezone: la, phone: shanghai, style: .dayTime)
    let after = CheinPlaceTime.shown(utc: "2026-03-08T10:30:00Z", chinaText: nil, timezone: la, phone: shanghai, style: .dayTime)
    #expect(before?.en == "Sun, Mar 8 01:30 PST")
    #expect(after?.en == "Sun, Mar 8 03:30 PDT")
    // The same moments from the China texts only.
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: "2026-03-08 17:30:00", timezone: la, phone: shanghai, style: .time)?.zh == "01:30 PST")
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: "2026-03-08 18:30:00", timezone: la, phone: shanghai, style: .time)?.zh == "03:30 PDT")
}

@Test func nightTheClocksGoBackInLosAngelesBothOneThirtiesAreTold() {
    // 2026-11-01: 01:30 happens twice; the China texts (China has no clock change) tell them apart.
    let first = CheinPlaceTime.shown(utc: nil, chinaText: "2026-11-01 16:30:00", timezone: la, phone: shanghai, style: .dayTime)
    let second = CheinPlaceTime.shown(utc: nil, chinaText: "2026-11-01 17:30:00", timezone: la, phone: shanghai, style: .dayTime)
    #expect(first?.en == "Sun, Nov 1 01:30 PDT")
    #expect(second?.en == "Sun, Nov 1 01:30 PST")
    #expect(first?.zh == "11月1日 周日 01:30 PDT")
    #expect(second?.zh == "11月1日 周日 01:30 PST")
    #expect(first?.moment == at(1_793_521_800))
    #expect(second?.moment == at(1_793_525_400))
}

@Test func zoneNameOnlyWhenThePlacesOffsetDiffersFromThePhonesAtThatMoment() {
    let winter = "2026-12-12 08:40:00", summer = "2026-07-04 10:00:00"
    // Same zone, or another zone with the same offset: no name.
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: winter, timezone: la, phone: losAngeles, style: .time)?.en == "16:40")
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: winter, timezone: la, phone: vancouver, style: .time)?.zoneName == nil)
    // Phoenix keeps -7 all year: equal to Los Angeles in summer, not in winter.
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: summer, timezone: la, phone: phoenix, style: .time)?.en == "19:00")
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: winter, timezone: la, phone: phoenix, style: .time)?.en == "16:40 PST")
}

@Test func chinaEventOnAPhoneInChinaLooksAsToday() {
    let shown = CheinPlaceTime.shown(utc: "2026-12-12T00:40:00Z", chinaText: "2026-12-12 08:40:00",
                                     timezone: "Asia/Shanghai", phone: shanghai, style: .dayTime)
    #expect(shown?.zh == "12月12日 周六 08:40")
    #expect(shown?.en == "Sat, Dec 12 08:40")
    #expect(shown?.zoneName == nil)
    #expect(CheinPlaceTime.wallText(utc: nil, chinaText: "2026-12-12 08:40:00", timezone: "Asia/Shanghai") == "2026-12-12 08:40:00")
}

@Test func chinaEventOnAPhoneInLosAngelesStaysAtChinaTimeWithItsName() {
    let shown = CheinPlaceTime.shown(utc: nil, chinaText: "2026-12-12 08:40:00", timezone: "Asia/Shanghai",
                                     phone: losAngeles, style: .monthDayTime)
    #expect(shown?.zh == "12月12日 08:40 GMT+8")
    #expect(shown?.en == "Dec 12 08:40 GMT+8")
}

@Test func everyStyleWritesThePlacesFields() {
    func text(_ style: CheinPlaceTime.Style) -> CheinPlaceTime.Shown? {
        CheinPlaceTime.shown(utc: nil, chinaText: "2026-12-12 08:40:00", timezone: la, phone: losAngeles, style: style)
    }
    #expect(text(.monthDayTime)?.zh == "12月11日 16:40")
    #expect(text(.monthDayTime)?.en == "Dec 11 16:40")
    #expect(text(.day)?.zh == "12月11日")
    #expect(text(.day)?.en == "Dec 11")
    #expect(text(.time)?.zh == "16:40")
    #expect(text(.wall)?.en == "2026-12-11 16:40")
    #expect(text(.pattern(zh: "yyyy年M月d日", en: "MMMM d, yyyy"))?.zh == "2026年12月11日")
    #expect(text(.pattern(zh: "yyyy年M月d日", en: "MMMM d, yyyy"))?.en == "December 11, 2026")
}

// MARK: older servers and unknown zones keep today's output

@Test func olderServerWithoutTheFieldsGivesNothingSoThePageKeepsToday() {
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: "2026-12-12 08:40:00", timezone: nil, phone: losAngeles, style: .dayTime) == nil)
    #expect(CheinPlaceTime.wallText(utc: nil, chinaText: "2026-12-12 08:40:00", timezone: nil) == nil)
}

@Test func unknownZoneOrUnreadableTimeGivesNothing() {
    #expect(CheinPlaceTime.shown(utc: "2026-12-12T00:40:00Z", chinaText: nil, timezone: "Etc/GMT+8", phone: shanghai, style: .dayTime) == nil)
    #expect(CheinPlaceTime.shown(utc: "2026-12-12T00:40:00Z", chinaText: nil, timezone: "Mars/Olympus", phone: shanghai, style: .dayTime) == nil)
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: "2026-12-12", timezone: la, phone: shanghai, style: .dayTime) == nil)
    #expect(CheinPlaceTime.shown(utc: nil, chinaText: nil, timezone: la, phone: shanghai, style: .dayTime) == nil)
}

// MARK: the server's text, moved to the place

@Test func wallTextKeepsThePatternAndMovesToThePlace() {
    #expect(CheinPlaceTime.wallText(utc: nil, chinaText: "2026-12-12 08:40:00", timezone: la) == "2026-12-11 16:40:00")
    #expect(CheinPlaceTime.wallText(utc: nil, chinaText: "2026-12-12 08:40", timezone: la) == "2026-12-11 16:40")
    #expect(CheinPlaceTime.wallText(utc: nil, chinaText: "2026-11-01 17:30:00", timezone: la) == "2026-11-01 01:30:00")
    #expect(CheinPlaceTime.wallText(utc: "2026-12-11T00:40:00Z", chinaText: "2026-12-12 08:40:00", timezone: la) == "2026-12-10 16:40:00")
    #expect(CheinPlaceTime.wallText(utc: nil, chinaText: "2026-12-12", timezone: la) == nil)
}

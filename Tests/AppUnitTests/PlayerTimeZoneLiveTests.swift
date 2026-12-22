import Foundation
import Testing
@testable import Questify

// Live providers show things the player did in the phone's zone (CheinZone rule 1); server days stay as sent.
// Every case names its zone, so the machine's own zone never matters.

private let newYork = TimeZone(identifier: "America/New_York")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
/// 2026-12-11 19:40 in New York = 2026-12-12 08:40 in Shanghai.
private let sentInTheEvening = Date(timeIntervalSince1970: 1_797_036_000)
/// 2026-12-12 09:00 in New York = 2026-12-12 22:00 in Shanghai.
private let nextMorning = Date(timeIntervalSince1970: 1_797_084_000)

@Test func noticeTimeInNewYorkIsYesterday() {
    #expect(L02NoticeTime.text(sentInTheEvening, english: false, now: nextMorning, zone: newYork) == "昨天")
    #expect(L02NoticeTime.text(sentInTheEvening, english: true, now: nextMorning, zone: newYork) == "Yesterday")
    #expect(L02NoticeTime.text(sentInTheEvening, english: false, now: sentInTheEvening.addingTimeInterval(2 * 3600), zone: newYork) == "19:40")
}

@Test func noticeTimeInShanghaiIsUnchanged() {
    #expect(L02NoticeTime.text(sentInTheEvening, english: false, now: nextMorning, zone: shanghai) == "08:40")
    // Reading the server's text keeps Beijing time.
    #expect(L02NoticeTime.parse("2026-12-12 08:40:00") == sentInTheEvening)
}

@Test func orderTimesInNewYorkAreTheEveningBefore() {
    #expect(L13LiveMap.playerTime("2026-12-12 08:40:00", zone: newYork) == "2026-12-11 19:40:00")
    #expect(L13LiveMap.playerTime("2026-12-12 08:40:00", zone: shanghai) == "2026-12-12 08:40:00")
    #expect(L13LiveMap.playerTime(nil, zone: newYork) == nil)
}

@Test func orderValidityDayWithoutATimeNeverMoves() {
    #expect(L13LiveMap.playerTime("2026-12-12", zone: newYork) == "2026-12-12")
    #expect(L13LiveMap.playerTime("2026-12-12", zone: shanghai) == "2026-12-12")
}

/// The share text of a walk at 10:00 on Dec 11 in New York, read at 19:40 the same evening, when it is already
/// 08:40 on Dec 12 in Beijing: the phone still says 今天; Beijing would say the walk was yesterday.
@Test func shareTextOnANewYorkPhoneSaysTodayWhenBeijingIsTheNextDay() throws {
    let record = try JSONDecoder().decode(RoamHistoryRecord.self, from: Data(#"{"ts":1797001200000}"#.utf8))
    let copy = RoamShareAlbumGuideState.Copy(record: record)
    let english = Locale(identifier: "en_US"), chinese = Locale(identifier: "zh_CN")
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: english, now: sentInTheEvening, zone: newYork).hasPrefix("Today"))
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: chinese, now: sentInTheEvening, zone: newYork).hasPrefix("今天"))
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: chinese, now: sentInTheEvening, zone: shanghai).hasPrefix("12月11日"))
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: english, now: sentInTheEvening, zone: shanghai).hasPrefix("Dec 11"))
}

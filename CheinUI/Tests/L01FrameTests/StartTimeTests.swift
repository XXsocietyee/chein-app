import CheinDesign
import Foundation
import Testing
@testable import L01Frame

/// allin9-01: a server time never stands on 首页 as the server wrote it ("2026-12-20 19:30:00").
@Test func aServerTimeIsWrittenInTheLanguageOnScreen() {
    let evening = L01Live.startCopy("2026-12-20 19:30:00", thisYear: 2026)
    #expect(evening.zh == "12月20日 19:30")
    #expect(evening.en == "Dec 20, 19:30")
    #expect(L01Live.startCopy("2026/01/02T09:05", thisYear: 2026).en == "Jan 2, 09:05")
    let next = L01Live.startCopy("2027-01-02 09:05:00", thisYear: 2026)
    #expect(next.zh == "2027年1月2日 09:05")
    #expect(next.en == "Jan 2, 2027, 09:05")
    #expect(L01Live.startCopy("2026-12-20", thisYear: 2026).en == "Dec 20")
}

@Test func aTextThatIsNoServerTimeStaysAsItIs() {
    for text in ["", "3 天后开始", "12月20日 19:30", "Dec 20, 2026 at 7:30 PM", "2026-12-20T11:30:00Z", "2026-13-20 19:30:00"] {
        #expect(L01Live.startCopy(text, thisYear: 2026).en == text)
    }
}

@Test func theCardsOfHomeWriteTheirTime() {
    let card = L01LiveHomeCard(id: "1", isActivity: true, title: "夜行", time: "2020-12-20 19:30:00", place: "外滩")
    #expect(L01A1.feedParts(card, .en) == ["Dec 20, 2020, 19:30", "外滩"])
    #expect(L01A1.meta(card, .zh) == "外滩 · 2020年12月20日 19:30")
}

/// MP 即将上线: whole days, then whole hours, then 已开始.
@Test func anUpcomingEventSaysHowLongUntilItStarts() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    func opens(_ seconds: TimeInterval) -> CheinCopy { L01A1.opens(now.addingTimeInterval(seconds), now: now) }
    #expect(opens(3.5 * 86_400).zh == "3 天后开始")
    #expect(opens(3.5 * 86_400).en == "Starts in 3 days")
    #expect(opens(86_400).en == "Starts in 1 day")
    #expect(opens(5.9 * 3_600).zh == "5 小时后开始")
    #expect(opens(60).en == "Starts in 1 hour")
    #expect(opens(0).zh == "已开始")
}

/// 漫游 › 附近活动: two dates of one event are told apart by the time, before place and distance.
@Test func aNearbyEventNamesItsTimePlaceAndDistance() {
    func caption(_ start: String, _ place: String) -> CheinCopy {
        L01RoamCopy.caption(L01Fixtures.Activity(id: "81", title: CheinCopy(zh: "夜行", en: "夜行"),
                                                 when: L01Live.startCopy(start, thisYear: 2026), place: CheinCopy(zh: place, en: place)))
    }
    #expect(caption("2026-12-26 19:30:00", "外滩 · 1.1 km").zh == "12月26日 19:30 · 外滩 · 1.1 km")
    #expect(caption("2026-12-26 19:30:00", "").en == "Dec 26, 19:30")
    #expect(caption("", "外滩").en == "外滩")
}

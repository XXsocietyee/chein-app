import CheinDesign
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

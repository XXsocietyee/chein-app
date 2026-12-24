import CheinDesign
import Testing
@testable import L02Discover

// QA-389: the six category names the server sends only in Chinese have one English name across the app.

@MainActor struct L02CategoryEnglishTests {
    static let six: [(String, String)] = [
        ("城市漫步", "City stroll"), ("摄影打卡", "Photography check-in"), ("历史人文", "History and culture"),
        ("户外徒步", "Outdoor hiking"), ("解谜冒险", "Puzzle adventure"), ("亲子同行", "Family outings")
    ]

    @Test func theSixNamesInBothLanguages() {
        for (zh, en) in Self.six {
            let copy = L02Live.copy(zh)
            #expect(copy.zh == zh)
            #expect(copy.text(.zh) == zh)
            #expect(copy.text(.en) == en)
            #expect(copy.l02(.en) == en)
            #expect(copy.l02(.zh) == zh)
        }
    }

    @Test func anUnknownNameStaysAsSent() {
        let copy = L02Live.copy("滨江骑行")
        #expect(copy.text(.en) == "滨江骑行")
        #expect(copy.l02(.en) == "滨江骑行")
    }
}

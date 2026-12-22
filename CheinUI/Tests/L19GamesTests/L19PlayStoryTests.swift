import Foundation
import Testing
@testable import L19Games

/// ui-1 play-story: the narration bar exists only for an https chapter recording, and the station finds its chapter.
@Suite struct L19PlayStoryTests {
    @Test func narrationKeepsOnlyHTTPS() {
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "https://example.com/a.m4a") != nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "http://example.com/a.m4a") == nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: "  ") == nil)
        #expect(L19ChapterNarration(id: 1, title: "", rawURL: nil) == nil)
    }

    @Test func stationFindsItsChapterNarration() throws {
        let narration = try #require(L19ChapterNarration(id: 7, title: "第二章", rawURL: "https://example.com/7.m4a"))
        let inChapter = L19PlayStation(id: 1, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil, chapterID: 7)
        let elsewhere = L19PlayStation(id: 2, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil, chapterID: 8)
        let noChapter = L19PlayStation(id: 3, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil)
        let read = L19PlayRead(scope: .topic(1), title: "", summary: "", mode: .story, availability: .active,
                               stations: [inChapter, elsewhere, noChapter], doneCount: 0, activityID: nil, narrations: [narration])
        #expect(read.narration(for: inChapter) == narration)
        #expect(read.narration(for: elsewhere) == nil)
        #expect(read.narration(for: noChapter) == nil)
    }

    @Test func speedsAndClock() {
        #expect(L19NarrationPlayer.rates == [1, 1.25, 1.5])
        #expect(L19NarrationBar.rateText(1) == "1×")
        #expect(L19NarrationBar.rateText(1.25) == "1.25×")
        #expect(L19NarrationBar.clock(160) == "2:40")
        #expect(L19NarrationBar.clock(5) == "0:05")
    }
}

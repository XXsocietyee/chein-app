import XCTest
@testable import Questify

/// G8-journey sub-lane T: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyTTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JT.table, "ParityG8JourneyT")
    }

    private func topic(_ json: String) throws -> TopicDetail {
        try JSONDecoder().decode(TopicDetail.self, from: Data(json.utf8))
    }

    /// MP topic-detail-facts.js:107-108: 出发前 「N 个章节」 comes from `totalChapterCount` only.
    func testDepartNotesSkipChapterCountWithoutServerTotal() throws {
        let noTotal = try topic(#"{"id":7,"name":"猫","productType":1,"chaptersList":[{"id":1,"name":"巷口","nodes":[]},{"id":2,"name":"旧书店","nodes":[]}]}"#)
        XCTAssertEqual(TopicDepartNotes.items(for: noTotal), [.pauseResume])
        let withTotal = try topic(#"{"id":7,"name":"猫","productType":1,"totalChapterCount":2,"chaptersList":[{"id":1,"name":"巷口","nodes":[]},{"id":2,"name":"旧书店","nodes":[]}]}"#)
        XCTAssertEqual(TopicDepartNotes.items(for: withTotal), [.includes([.chapters(2)]), .pauseResume])
    }

    /// MP topic-motion.js passWindow (no pass): min(90 days, days to the topic's end day), China calendar, never negative.
    func testFreeExploreValidDaysFollowsPassWindow() throws {
        let now = try XCTUnwrap(SquareXcxTime.date("2026-12-01 10:00:00"))
        XCTAssertEqual(TopicXcxStatRules.freeExploreValidDays(endDate: nil, now: now), 90)
        XCTAssertEqual(TopicXcxStatRules.freeExploreValidDays(endDate: "2026-12-11", now: now), 10)
        XCTAssertEqual(TopicXcxStatRules.freeExploreValidDays(endDate: "2026-12-01 23:59:59", now: now), 0)
        XCTAssertEqual(TopicXcxStatRules.freeExploreValidDays(endDate: "2027-06-01 00:00:00", now: now), 90)
        XCTAssertEqual(TopicXcxStatRules.freeExploreValidDays(endDate: "2026-11-20", now: now), 0)
        XCTAssertEqual(TopicXcxStatRules.freeExploreValidDays(endDate: "not a date", now: now), 90)
    }

    /// MP index.wxml `wx:if="{{statBar.length}}"`: free exploration always has the 路线 不限 cell; a city route needs a fact.
    func testStatRowShowsForFreeExploreEvenWithoutFacts() {
        XCTAssertTrue(TopicXcxStatBar.hasCells([], productType: 2))
        XCTAssertFalse(TopicXcxStatBar.hasCells([], productType: 1))
        XCTAssertTrue(TopicXcxStatBar.hasCells([.merchants(3)], productType: 1))
    }
}

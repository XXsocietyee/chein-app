import XCTest
@testable import QuestifyCore

/// MP wave2 4bbf1363 (search2 onShow `_backFromSearch`): after a filtered search, a keyword-only search drops
/// category, dates and price.
final class GlobalSearchKeywordOnlyTests: XCTestCase {
    func testKeywordOnlyDropsNarrowingAfterFilteredSearch() {
        let narrowed = GlobalSearchQuery(keyword: " 夜游 ", categoryID: 3, startDate: "2026-12-01", endDate: "2026-12-02", minimumPrice: 10, maximumPrice: 200)
        XCTAssertTrue(narrowed.isNarrowed)
        XCTAssertEqual(narrowed.keywordOnly(), GlobalSearchQuery(keyword: "夜游"))
        XCTAssertFalse(narrowed.keywordOnly().isNarrowed)
    }
}

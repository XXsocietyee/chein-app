import XCTest
@testable import Questify

/// G8-journey sub-lane C: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyCTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JC.table, "ParityG8JourneyC")
    }

    /// MP leaderboard index.js:207-208 `MEMOJI[Math.max(index, 0) % MEMOJI.length]`; the pinned 我 row passes -1.
    func testLeaderboardMemojiRotatesByListIndex() {
        XCTAssertEqual(GrowthLeaderboardMemoji.slot(listIndex: -1), 0)
        XCTAssertEqual(GrowthLeaderboardMemoji.slot(listIndex: 0), 0)
        XCTAssertEqual(GrowthLeaderboardMemoji.slot(listIndex: 1), 1)
        XCTAssertEqual(GrowthLeaderboardMemoji.slot(listIndex: 2), 2)
        XCTAssertEqual(GrowthLeaderboardMemoji.slot(listIndex: 3), 0)
        XCTAssertEqual(GrowthLeaderboardMemoji.slot(listIndex: 7), 1)
    }

    /// MP badge-3d wxml:29 — the name under the stage is left out when it is only the 徽章 placeholder.
    func testShowroomHidesPlaceholderName() {
        XCTAssertNil(ObjectBadgeShowroomView.shownName("徽章"))
        XCTAssertNil(ObjectBadgeShowroomView.shownName("  "))
        XCTAssertEqual(ObjectBadgeShowroomView.shownName("城市漫游者"), "城市漫游者")
    }

    /// MP badge-wall wxml:41 — a locked tile without a condition reads 尚未点亮.
    func testBadgeWallNotLitCopy() {
        XCTAssertEqual(G8JC.string("g8c.badgeWall.notLit", locale: Locale(identifier: "zh-Hans")), "尚未点亮")
    }
}

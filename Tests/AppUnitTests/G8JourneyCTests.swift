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
}

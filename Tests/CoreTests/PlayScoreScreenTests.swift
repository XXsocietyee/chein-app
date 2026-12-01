import XCTest
import Foundation
@testable import QuestifyCore

/// G1 play-shell: MP `play-hud-overlays.js` `scoreScreen` → 本局成绩 screen.
final class PlayScoreScreenTests: XCTestCase {
    private func score(status: Int = 0, deadline: String? = nil, pending: Int? = nil, disputes: String = "[]") throws -> OrientSessionScore {
        var extra = deadline.map { ",\"disputeWindowDeadline\":\"\($0)\"" } ?? ""
        if let pending { extra += ",\"pendingReviewCount\":\(pending)" }
        let json = "{\"sessionId\":9,\"topicId\":3,\"activityId\":0,\"status\":\(status),\"totalCenti\":1750,"
            + "\"byDimension\":{\"TASK\":2000,\"PUZZLE\":0,\"BONUS\":0,\"PENALTY\":-250,\"ADJUSTMENT\":0},"
            + "\"timeline\":[{\"dimension\":\"TASK\"},{\"dimension\":\"TASK\"},{\"dimension\":\"PENALTY\"}],"
            + "\"settlement\":null,\"appeals\":[],\"disputes\":\(disputes)\(extra)}"
        return try JSONDecoder().decode(OrientSessionScore.self, from: Data(json.utf8))
    }

    func testRowsFollowDimensionOrderWithTaskCountAndPhotosWaiting() throws {
        let screen = PlayScoreScreen.project(score: try score(pending: 2), board: nil, done: 3, nodes: 5)
        XCTAssertEqual(screen.rows.map(\.dimension), ["TASK", "PENALTY", "wait"])
        XCTAssertEqual(screen.rows[0].count, 2)
        XCTAssertEqual(screen.rows[0].value, "+20")
        XCTAssertEqual(screen.rows[1].value, "-2.5")
        XCTAssertNil(screen.rows[2].value)
        XCTAssertEqual(screen.rows[2].count, 2)
        XCTAssertEqual(screen.total, "17.5")
        XCTAssertEqual(screen.done, 3)
        XCTAssertEqual(screen.nodes, 5)
        XCTAssertFalse(screen.final)
        XCTAssertFalse(screen.canDispute)
    }

    func testDisputeOnlyWhileTheWindowIsOpenAndNoneIsPending() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let open = PlayScoreScreen.project(score: try score(status: 1, deadline: "2099-01-01 00:00:00"), board: nil, done: nil, nodes: nil, now: now)
        XCTAssertTrue(open.canDispute)
        XCTAssertFalse(open.final)
        let pending = PlayScoreScreen.project(score: try score(status: 1, deadline: "2099-01-01 00:00:00", disputes: "[{\"id\":1,\"sessionId\":9,\"memberId\":4,\"reason\":\"r\",\"status\":0,\"idempotencyKey\":\"k\"}]"),
                                              board: nil, done: nil, nodes: nil, now: now)
        XCTAssertFalse(pending.canDispute)
        let closed = PlayScoreScreen.project(score: try score(status: 1, deadline: "2020-01-01T00:00:00Z"), board: nil, done: nil, nodes: nil, now: now)
        XCTAssertFalse(closed.canDispute)
        XCTAssertTrue(closed.final)
    }
}

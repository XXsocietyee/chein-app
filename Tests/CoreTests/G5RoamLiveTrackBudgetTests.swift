import XCTest
@testable import QuestifyCore

/// G5-journey S4 (MP 72d72eb7 `limitTrack`): the live roam track is simplified past 180 points, ends kept.
final class G5RoamLiveTrackBudgetTests: XCTestCase {
    private func point(_ lat: Double, _ lng: Double) -> RoamHistoryPoint {
        RoamHistoryPoint(coordinate: RoamCoordinate(latitude: lat, longitude: lng)!)
    }

    func testUnderBudgetIsUntouched() {
        let track = (0..<180).map { point(31 + Double($0) * 0.0001, 121) }
        XCTAssertEqual(RoamLiveTrackBudget.limit(track), track)
    }

    func testOverBudgetKeepsBothEndsAndStaysWithin180() {
        // A zig-zag: every turn deviates far more than 8 m.
        let track = (0..<400).map { point(31 + Double($0) * 0.0005, 121 + ($0 % 2 == 0 ? 0 : 0.001)) }
        let limited = RoamLiveTrackBudget.limit(track)
        XCTAssertLessThanOrEqual(limited.count, 180)
        XCTAssertEqual(limited.first, track.first)
        XCTAssertEqual(limited.last, track.last, "the newest fix is the tail and is always kept")
    }

    func testStraightWalkCollapsesToItsEnds() {
        let track = (0..<200).map { point(31 + Double($0) * 0.0001, 121) }
        XCTAssertEqual(RoamLiveTrackBudget.limit(track), [track.first!, track.last!])
    }
}

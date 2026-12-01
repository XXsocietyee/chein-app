import XCTest
@testable import Questify

/// G6-perf: the roam / play Live Activity reaches ActivityKit only when something visible changes.
final class QuestLiveActivityUpdateBudgetTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func walking(_ meters: Int, since: Date, elapsed: Int) -> QuestLiveActivityContent {
        QuestLiveActivityContent(status: .active, elapsedSeconds: elapsed, runningSince: since, distanceMeters: meters, placesRevealed: 1)
    }

    func testTimerReanchorJitterAloneDoesNotUpdate() {
        let sent = walking(400, since: now, elapsed: 60)
        let next = walking(400, since: now.addingTimeInterval(0.7), elapsed: 61)
        XCTAssertFalse(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: next))
    }

    func testTimerDriftBeyondSlackUpdates() {
        let sent = walking(400, since: now, elapsed: 60)
        let next = walking(400, since: now.addingTimeInterval(5), elapsed: 60)
        XCTAssertTrue(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: next))
    }

    func testSmallStepsWaitUntilTenMetresFromTheSentValue() {
        let sent = walking(400, since: now, elapsed: 60)
        XCTAssertFalse(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: walking(409, since: now, elapsed: 60)))
        XCTAssertTrue(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: walking(410, since: now, elapsed: 60)))
    }

    func testStatusPlacesAndArrivalAlwaysUpdate() {
        let sent = walking(400, since: now, elapsed: 60)
        var paused = sent; paused.status = .paused; paused.runningSince = nil
        XCTAssertTrue(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: paused))
        var places = sent; places.placesRevealed = 2
        XCTAssertTrue(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: places))
        var arrived = sent; arrived.arrived = true
        XCTAssertTrue(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: arrived))
    }

    func testIdenticalContentDoesNotUpdate() {
        let sent = walking(400, since: now, elapsed: 60)
        XCTAssertFalse(QuestLiveActivityMapping.needsSystemUpdate(from: sent, to: sent))
    }

    /// A 30-minute walk at 1.3 m/s with one publish per second and one per accepted 3 m fix.
    /// Recorded in docs/parity-g6/perf.md: about 2,400 publishes, at most 240 reach ActivityKit.
    func testThirtyMinuteWalkStaysInsideTheUpdateBudget() {
        let start = now
        var sent: QuestLiveActivityContent?
        var publishes = 0, systemUpdates = 0
        var walked = 0.0, lastFix = 0.0
        for second in 0..<1800 {
            walked += 1.3
            let jitter = Double(second % 10) / 10 // sub-second re-anchor noise
            let ticks = walked - lastFix >= 3 ? 2 : 1
            if ticks == 2 { lastFix = walked }
            for _ in 0..<ticks {
                publishes += 1
                let content = walking(Int(walked.rounded()), since: start.addingTimeInterval(jitter * 0.9), elapsed: second)
                if let previous = sent {
                    if QuestLiveActivityMapping.needsSystemUpdate(from: previous, to: content) { systemUpdates += 1; sent = content }
                } else { systemUpdates += 1; sent = content }
            }
        }
        XCTAssertGreaterThan(publishes, 2000)
        XCTAssertLessThanOrEqual(systemUpdates, 240)
        XCTAssertGreaterThanOrEqual(systemUpdates, 200) // still follows the walk every ~10 m
    }
}

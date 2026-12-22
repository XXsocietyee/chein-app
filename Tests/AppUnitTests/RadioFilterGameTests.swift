import XCTest
@testable import Questify

final class RadioFilterGameTests: XCTestCase {
    func testBothEdgesAndCenterCountOnlyOnce() {
        for value in [45.0, 50, 55] {
            var round = RadioFilterRound()
            XCTAssertTrue(round.confirm(sample: value))
            XCTAssertEqual(round.mode, .solved)
            XCTAssertFalse(round.confirm(sample: 50))
            round.setManual(true)
            round.step(right: true)
            XCTAssertEqual(round.mode, .solved)
            XCTAssertEqual(round.position, value)
        }
    }

    func testMissFreezesSampleUntilRetryAndNoAttemptLimitApplies() {
        var round = RadioFilterRound()
        for attempt in 0..<100 {
            let miss = attempt.isMultiple(of: 2) ? 44.999 : 55.001
            XCTAssertFalse(round.confirm(sample: miss))
            XCTAssertEqual(round.mode, .stopped)
            XCTAssertEqual(round.position, miss)
            XCTAssertFalse(round.confirm(sample: 50))
            round.setManual(false)
        }
        XCTAssertTrue(round.confirm(sample: 49))
    }

    func testManualModeIsUntimedAndAnOldSweepCannotCompleteIt() {
        var round = RadioFilterRound()
        round.setManual(true)
        XCTAssertEqual(round.position, 20)
        XCTAssertFalse(round.confirm(sample: 50))
        XCTAssertFalse(round.confirm())
        for _ in 0..<3 { round.step(right: true) }
        XCTAssertEqual(round.position, 50)
        XCTAssertEqual(round.mode, .manual)
        XCTAssertTrue(round.confirm())
        XCTAssertFalse(round.confirm())
    }

    func testManualBoundsAndModeSwitchDoNotSubmit() {
        var round = RadioFilterRound()
        round.setManual(true)
        for _ in 0..<15 { round.step(right: false) }
        XCTAssertEqual(round.position, 0)
        for _ in 0..<15 { round.step(right: true) }
        XCTAssertEqual(round.position, 100)
        XCTAssertFalse(round.confirm())
        round.setManual(false)
        XCTAssertEqual(round.mode, .sweeping)
        XCTAssertFalse(round.confirm())
        XCTAssertFalse(round.confirm(sample: .nan))
        XCTAssertFalse(round.confirm(sample: .infinity))
        XCTAssertEqual(round.mode, .sweeping)
    }
}

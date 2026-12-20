import XCTest
import simd
@testable import Questify

final class RadioSpatialGameTests: XCTestCase {
    func testOnlyChronologicalSequenceRestoresWithinThreeTaps() {
        let signals = RadioBeaconPuzzle.Signal.allCases
        for first in signals {
            for second in signals {
                for third in signals {
                    var puzzle = RadioBeaconPuzzle()
                    let attempt = [first, second, third]
                    let events = attempt.map { puzzle.tap($0) }
                    let correct = attempt == [.bridge, .rain, .lamp]
                    XCTAssertEqual(puzzle.solved, correct, "\(attempt)")
                    XCTAssertEqual(events.filter { $0 == .restored }.count, correct ? 1 : 0)
                }
            }
        }
    }

    func testSwitchingSurfacesAfterAMistakeKeepsTheAcceptedPrefix() {
        var puzzle = RadioBeaconPuzzle()
        XCTAssertEqual(puzzle.tap(.lamp), .wrong)
        XCTAssertTrue(puzzle.lit.isEmpty)
        XCTAssertEqual(puzzle.tap(.bridge), .lit)
        XCTAssertEqual(puzzle.tap(.bridge), .repeated)
        XCTAssertEqual(puzzle.tap(.lamp), .wrong)
        XCTAssertEqual(puzzle.lit, [.bridge])
        // The flat controls submit to this same puzzle when the camera stops.
        XCTAssertEqual(puzzle.tap(.rain), .lit)
        XCTAssertEqual(puzzle.tap(.bridge), .repeated)
        XCTAssertFalse(puzzle.solved)
        XCTAssertEqual(puzzle.tap(.lamp), .restored)
        XCTAssertTrue(puzzle.solved)
    }

    func testTrailingTapsCannotEmitAnotherCompletion() {
        var puzzle = RadioBeaconPuzzle()
        for signal in [RadioBeaconPuzzle.Signal.bridge, .rain, .lamp] { _ = puzzle.tap(signal) }
        for signal in RadioBeaconPuzzle.Signal.allCases {
            XCTAssertEqual(puzzle.tap(signal), .finished)
        }
        XCTAssertEqual(puzzle.lit, [.bridge, .rain, .lamp])
    }

    func testLaunchRejectsDownwardAndTinyDragsAndCapsPower() throws {
        XCTAssertNil(RadioTuningShot(dragX: 0, dragY: 20))
        XCTAssertNil(RadioTuningShot(dragX: 500, dragY: -11))
        XCTAssertNil(RadioTuningShot(dragX: .nan, dragY: -100))
        XCTAssertNil(RadioTuningShot(dragX: 0, dragY: -.infinity))
        let short = try XCTUnwrap(RadioTuningShot(dragX: 0, dragY: -12))
        let full = try XCTUnwrap(RadioTuningShot(dragX: 0, dragY: -120))
        let long = try XCTUnwrap(RadioTuningShot(dragX: 0, dragY: -10_000))
        XCTAssertLessThan(simd_length(short.velocity), simd_length(full.velocity))
        XCTAssertEqual(long.velocity, full.velocity)
        for x: Float in [-10_000, -60, 0, 60, 10_000] {
            let shot = try XCTUnwrap(RadioTuningShot(dragX: x, dragY: -120))
            XCTAssertLessThanOrEqual(simd_length(shot.velocity), RadioTuningShot.speedLimit)
            XCTAssertLessThan(shot.velocity.z, 0)
        }
    }

    func testAimingGuideHasMirroredArcsAndSettlesAtBallRadius() throws {
        let left = try XCTUnwrap(RadioTuningShot(dragX: -58, dragY: -100))
        let right = try XCTUnwrap(RadioTuningShot(dragX: 58, dragY: -100))
        let high = right.guidePoint(at: 0.07)
        XCTAssertGreaterThan(high.y, RadioTuningShot.origin.y)
        XCTAssertLessThan(high.z, RadioTuningShot.origin.z)
        XCTAssertEqual(high.x, -left.guidePoint(at: 0.07).x, accuracy: 0.00001)
        XCTAssertEqual(right.guidePoint(at: 0.20).y, RadioTuningShot.radius)
    }

    func testFirstContactOnlyAndReturnOnRestOrTimeout() {
        var flight = RadioTuningFlight()
        XCTAssertTrue(flight.registerHit())
        XCTAssertFalse(flight.registerHit())
        XCTAssertFalse(flight.shouldReturn(delta: 0.4, speed: 0))
        XCTAssertTrue(flight.shouldReturn(delta: 0.3, speed: 0.01))
        var miss = RadioTuningFlight()
        XCTAssertFalse(miss.shouldReturn(delta: 2.9, speed: 0.1))
        XCTAssertTrue(miss.shouldReturn(delta: 0.2, speed: 0.1))
        XCTAssertFalse(miss.contacted)
    }
}

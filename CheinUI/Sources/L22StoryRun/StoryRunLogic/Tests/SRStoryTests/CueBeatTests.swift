import XCTest
import SRCore
@testable import SRStory

final class CueBeatTests: XCTestCase {
    private let lead = StoryCueBeat.lead, rest = StoryCueBeat.rest
    private func started(_ kind: StoryCueKind = .tap, reduced: Bool = false) -> StoryCueBeat {
        var beat = StoryCueBeat(kind: kind, reduced: reduced)
        beat.appear(at: 100)
        return beat
    }

    func testShowsOnceThenAgainAfterFiveQuietSeconds() {
        for kind in StoryCueKind.allCases {
            var beat = started(kind)
            XCTAssertEqual(beat.look, .resting)
            let first = 100 + lead
            beat.advance(to: first + 0.01); XCTAssertTrue(beat.isMoving)
            beat.advance(to: first + beat.length + 0.01); XCTAssertEqual(beat.look, .resting)
            beat.advance(to: first + beat.length + rest - 0.05); XCTAssertEqual(beat.look, .resting, "不到五秒不动")
            beat.advance(to: first + beat.length + rest + 0.05); XCTAssertTrue(beat.isMoving, "五秒再示范")
        }
    }

    func testTouchStopsAtOnceAndCountsFromLift() {
        var beat = started()
        beat.advance(to: 100 + lead + 0.2); XCTAssertTrue(beat.isMoving)
        beat.touch(at: 100 + lead + 0.3)
        XCTAssertEqual(beat.look, .resting); XCTAssertNil(beat.nextChange)
        beat.advance(to: 130); XCTAssertEqual(beat.look, .resting, "手还在就不示范")
        beat.release(at: 130)
        beat.advance(to: 134.95); XCTAssertEqual(beat.look, .resting)
        beat.advance(to: 135.05); XCTAssertTrue(beat.isMoving)
    }

    func testTouchWhileRestingRestartsTheFiveSeconds() {
        var beat = started()
        let quiet = 100 + lead + beat.length
        beat.touch(at: quiet + 4); beat.release(at: quiet + 4.1)
        beat.advance(to: quiet + rest + 1); XCTAssertEqual(beat.look, .resting)
        beat.advance(to: quiet + 4.1 + rest + 0.05); XCTAssertTrue(beat.isMoving)
    }

    func testPauseKeepsRemainingTimeAndNeedsEveryReasonGone() {
        var beat = started()
        let quiet = 100 + lead + beat.length
        beat.pause(.covered, at: quiet + 3)
        XCTAssertEqual(beat.look, .plain); XCTAssertNil(beat.nextChange)
        beat.pause(.hidden, at: quiet + 10)
        beat.resume(.covered, at: quiet + 20)
        beat.advance(to: quiet + 60); XCTAssertEqual(beat.look, .plain)
        beat.resume(.hidden, at: quiet + 100)
        XCTAssertEqual(beat.look, .resting)
        XCTAssertEqual(beat.nextChange ?? -1, 2, accuracy: 0.001)
        beat.advance(to: quiet + 101.9); XCTAssertEqual(beat.look, .resting)
        beat.advance(to: quiet + 102.1); XCTAssertTrue(beat.isMoving)
    }

    func testDemoCutByPausePlaysAgain() {
        var beat = started()
        beat.pause(.covered, at: 100 + lead + 0.3)
        beat.resume(.covered, at: 200)
        beat.advance(to: 200 + lead + 0.05); XCTAssertTrue(beat.isMoving)
    }

    func testPauseReleasesAHeldFinger() {
        var beat = started()
        beat.touch(at: 101); beat.pause(.covered, at: 102)
        beat.touch(at: 103); beat.resume(.covered, at: 110); beat.release(at: 110.5)
        beat.advance(to: 110 + rest + 0.05); XCTAssertTrue(beat.isMoving, "弹层抢走的手不能让示范永远停着")
    }

    func testPausedBeforeAppearing() {
        var beat = StoryCueBeat(kind: .drag)
        beat.pause(.covered, at: 100); beat.appear(at: 100)
        beat.advance(to: 150); XCTAssertEqual(beat.look, .plain)
        beat.resume(.covered, at: 150)
        beat.advance(to: 150 + lead + 0.05); XCTAssertTrue(beat.isMoving)
    }

    func testFinishedNeverMovesAgain() {
        var beat = started()
        beat.advance(to: 100 + lead + 0.1)
        beat.finish()
        for t in stride(from: 101.0, to: 200, by: 0.5) { beat.advance(to: t); XCTAssertEqual(beat.look, .plain) }
        beat.touch(at: 200); beat.release(at: 201); beat.pause(.hidden, at: 202); beat.resume(.hidden, at: 203); beat.appear(at: 204)
        beat.advance(to: 300); XCTAssertEqual(beat.look, .plain); XCTAssertNil(beat.nextChange)
    }

    func testReducedMotionStaysStill() {
        var beat = started(reduced: true)
        XCTAssertNil(beat.nextChange)
        for t in stride(from: 100.0, to: 130, by: 0.25) { beat.advance(to: t); XCTAssertEqual(beat.look, .still) }
        beat.pause(.covered, at: 130); XCTAssertEqual(beat.look, .plain)
        beat.resume(.covered, at: 131); XCTAssertEqual(beat.look, .still)
        beat.setReduced(false, at: 132); XCTAssertEqual(beat.look, .resting)
        beat.advance(to: 132 + lead + 0.05); XCTAssertTrue(beat.isMoving)
        beat.setReduced(true, at: 133); XCTAssertEqual(beat.look, .still)
    }

    func testNextChangeWalksTheSameSchedule() {
        var beat = started(), t = 100.0, starts: [Double] = []
        for _ in 0..<8 {
            guard let wait = beat.nextChange else { return XCTFail("还在示范就该有下一次") }
            t += wait + 0.0001; beat.advance(to: t)
            if beat.isMoving { starts.append(t) }
        }
        XCTAssertEqual(starts.count, 4)
        for (a, b) in zip(starts, starts.dropFirst()) { XCTAssertEqual(b - a, rest + beat.length, accuracy: 0.01) }
    }

    func testClockGoingBackOrJumpingFar() {
        var beat = started()
        beat.advance(to: 50); XCTAssertEqual(beat.look, .resting)
        beat.advance(to: 1_000_000_000)
        XCTAssertNotNil(beat.nextChange)
    }

    func testPosesStartAndEndAtRestAndStaySmall() {
        for kind in StoryCueKind.allCases {
            XCTAssertEqual(StoryCuePose.at(0, kind: kind), .rest); XCTAssertEqual(StoryCuePose.at(1, kind: kind), .rest)
            XCTAssertEqual(StoryCuePose.at(-0.5, kind: kind), .rest)
            for aim in StoryCueAim.allCases {
                var moved = false, before = StoryCuePose.rest
                for step in 1..<200 {
                    let pose = StoryCuePose.at(Double(step) / 200, kind: kind, aim: aim)
                    XCTAssertLessThanOrEqual(abs(pose.dx) + abs(pose.dy), StoryCuePose.maxShift + 0.001)
                    XCTAssertTrue((0.94...1.06).contains(pose.scale)); XCTAssertTrue((0...1).contains(pose.light))
                    XCTAssertTrue((0...StoryCuePose.maxReach).contains(pose.reach))
                    XCTAssertLessThan(abs(pose.dx - before.dx) + abs(pose.dy - before.dy), 1.5, "不跳")
                    if abs(pose.dx) + abs(pose.dy) + pose.reach > 4 || abs(pose.scale - 1) > 0.02 { moved = true }
                    before = pose
                }
                XCTAssertTrue(moved, "\(kind) 看得出在动")
            }
        }
    }

    func testStillLooksAreAllDifferent() {
        let all = StoryCueKind.allCases.map { StoryCueStill.of($0) }
        for (i, a) in all.enumerated() { for b in all.dropFirst(i + 1) { XCTAssertTrue(a.width != b.width && a.span != b.span) } }
    }
}

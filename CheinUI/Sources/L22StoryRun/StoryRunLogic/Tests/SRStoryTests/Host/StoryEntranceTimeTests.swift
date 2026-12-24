import SRStory
import XCTest

/// 进场走到第几毫秒：卡住、切后台、底下没备好，都不能让它跳、退、提前露底。
final class StoryEntranceTimeTests: XCTestCase {
    /// 一次最多走这么多毫秒，卡多久都一样。
    private let frame = 50.0
    private func clock(length: Double = 2000, hold: Double = 1000) -> StoryEntranceTime { StoryEntranceTime(length: length, hold: hold) }
    /// 从头按每次 50 毫秒走 n 次。
    private func walked(_ n: Int, length: Double = 2000, hold: Double = 1000, canReveal: Bool) -> StoryEntranceTime {
        var time = clock(length: length, hold: hold)
        for _ in 0..<n { time.pass(0.05, canReveal: canReveal) }
        return time
    }

    func testStartsAtTheFirstFrame() {
        let time = clock()
        XCTAssertEqual(time.ms, 0); XCTAssertFalse(time.isHeld); XCTAssertFalse(time.isDone)
    }

    func testOrdinaryFramesAddUp() {
        var time = clock()
        for _ in 0..<60 { time.pass(1.0 / 60, canReveal: true) }
        XCTAssertEqual(time.ms, 1000, accuracy: 0.001)
    }

    /// 卡 0.3 秒、后台待了一小时，回来都只多走一帧。
    func testAStallOrTheBackgroundCountsAsOneFrame() {
        for gap in [0.051, 0.3, 5, 3600, 1e12, Double.greatestFiniteMagnitude, .infinity] {
            for canReveal in [true, false] {
                var time = clock()
                time.pass(0.016, canReveal: canReveal); time.pass(gap, canReveal: canReveal)
                XCTAssertEqual(time.ms, 16 + frame, accuracy: 0.001, "隔了 \(gap) 秒")
                time.pass(0.016, canReveal: canReveal)
                XCTAssertEqual(time.ms, 32 + frame, accuracy: 0.001, "后面照常走")
            }
        }
    }

    func testZeroAndNegativeStandStill() {
        for gap in [0, -0.016, -1, -3600, -Double.greatestFiniteMagnitude, -Double.infinity] {
            for canReveal in [true, false] {
                var fresh = clock(); fresh.pass(gap, canReveal: canReveal); XCTAssertEqual(fresh.ms, 0, "\(gap)")
                var early = walked(3, canReveal: true); early.pass(gap, canReveal: canReveal); XCTAssertEqual(early.ms, 150, "\(gap)")
                var late = walked(25, canReveal: true); late.pass(gap, canReveal: canReveal); XCTAssertEqual(late.ms, 1250, "\(gap)")
            }
        }
    }

    /// 底下没备好：到 `hold` 就停住，等多久都不往下露；备好了从那里接着走。
    func testWaitsAtTheHoldUntilTheScreenIsReady() {
        var time = walked(19, canReveal: false)
        XCTAssertEqual(time.ms, 950); XCTAssertFalse(time.isHeld)
        time.pass(0.04, canReveal: false); XCTAssertEqual(time.ms, 990, accuracy: 0.001); XCTAssertFalse(time.isHeld)
        for _ in 0..<200 { time.pass(0.05, canReveal: false); XCTAssertEqual(time.ms, 1000, "这一帧越过了也收回到 hold") }
        XCTAssertTrue(time.isHeld); XCTAssertFalse(time.isDone)
        time.pass(0.016, canReveal: true); XCTAssertEqual(time.ms, 1016, accuracy: 0.001, "等的那段不补")
    }

    /// 早就备好了：路过 `hold` 不停。
    func testDoesNotStopWhenTheScreenIsAlreadyReady() {
        var time = walked(19, canReveal: true)
        time.pass(0.04, canReveal: true); time.pass(0.04, canReveal: true)
        XCTAssertEqual(time.ms, 1030, accuracy: 0.001); XCTAssertTrue(time.isHeld)
    }

    /// 过了 `hold` 底下又说没备好（状态重读）：已经露出来了，接着走完，不退回去。
    func testNeverGoesBackPastTheHold() {
        var time = walked(20, canReveal: false)
        time.pass(0.001, canReveal: true); XCTAssertEqual(time.ms, 1001, accuracy: 0.001)
        var last = time.ms
        for _ in 0..<19 { time.pass(0.05, canReveal: false); XCTAssertGreaterThan(time.ms, last); last = time.ms }
        XCTAssertEqual(time.ms, 1951, accuracy: 0.001); XCTAssertFalse(time.isDone)
        time.pass(0.05, canReveal: false); XCTAssertEqual(time.ms, 2000); XCTAssertTrue(time.isDone)
    }

    func testStopsExactlyAtTheEnd() {
        for canReveal in [true, false] {
            var time = walked(39, canReveal: true)
            XCTAssertEqual(time.ms, 1950); XCTAssertFalse(time.isDone)
            time.pass(0.04, canReveal: canReveal); XCTAssertFalse(time.isDone)
            time.pass(0.04, canReveal: canReveal); XCTAssertEqual(time.ms, 2000); XCTAssertTrue(time.isDone)
            for gap in [0.05, 3600, 0, -1] { time.pass(gap, canReveal: canReveal); XCTAssertEqual(time.ms, 2000, "走完了不再动") }
        }
    }

    /// 减弱动态那一版：长 200、`hold` 是 0，没备好时停在第一帧。
    func testTheReducedOneWaitsOnTheFirstFrame() {
        var time = clock(length: 200, hold: 0)
        XCTAssertTrue(time.isHeld)
        for _ in 0..<50 { time.pass(0.05, canReveal: false) }
        XCTAssertEqual(time.ms, 0); XCTAssertFalse(time.isDone)
        for _ in 0..<4 { time.pass(0.05, canReveal: true) }
        XCTAssertEqual(time.ms, 200); XCTAssertTrue(time.isDone)
    }
}

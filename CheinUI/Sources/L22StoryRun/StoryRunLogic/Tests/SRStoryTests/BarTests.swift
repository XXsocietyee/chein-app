import XCTest
import SRCore
import SRSkins
@testable import SRStory

private let roll = DieResult(shown: 15, need: 11, ok: true, lucky: false)
private func v(_ hp: Int, _ sta: Int, _ luck: Int) -> RunStats { RunStats(hp: hp, sta: sta, luck: luck) }

final class BarEdgeLockTests: XCTestCase {
    func testNestedDragsUnlockOnlyWhenAllLetGo() {
        var lock = StoryEdgeLock()
        let a = lock.grab(), b = lock.grab()
        XCTAssertTrue(lock.isLocked)
        XCTAssertTrue(lock.release(a)); XCTAssertTrue(lock.isLocked)
        XCTAssertTrue(lock.release(b)); XCTAssertFalse(lock.isLocked)
    }

    func testReleasingTwiceNeverFreesSomeoneElse() {
        var lock = StoryEdgeLock()
        let a = lock.grab()
        lock.release(a)
        let b = lock.grab()
        XCTAssertFalse(lock.release(a)); XCTAssertFalse(lock.release(nil))
        XCTAssertTrue(lock.isLocked)
        lock.release(b)
        XCTAssertFalse(lock.isLocked)
    }

    func testPageGoneThenLateRelease() {
        var lock = StoryEdgeLock()
        let old = lock.grab(); _ = lock.grab()
        lock.releaseAll(); XCTAssertFalse(lock.isLocked)
        let new = lock.grab()
        lock.release(old); XCTAssertTrue(lock.isLocked)
        lock.release(new); XCTAssertFalse(lock.isLocked)
    }

    func testGripRepeatsAreOneToken() {
        var lock = StoryEdgeLock(), grip = StoryEdgeGrip()
        for _ in 0..<5 { grip.update(active: true, alive: true, lock: &lock) }
        XCTAssertEqual(lock.count, 1)
        for _ in 0..<3 { grip.update(active: false, alive: true, lock: &lock) }
        XCTAssertFalse(lock.isLocked)
    }

    /// 来电话：手势还报着 active，也要放开；回到前台不能自己又锁上；松手再拖才重新锁。
    func testInterruptedDragLetsGoAndStaysLetGo() {
        var lock = StoryEdgeLock(), grip = StoryEdgeGrip()
        grip.update(active: true, alive: true, lock: &lock)
        grip.update(active: true, alive: false, lock: &lock); XCTAssertFalse(lock.isLocked)
        grip.update(active: true, alive: true, lock: &lock); XCTAssertFalse(lock.isLocked)
        grip.update(active: false, alive: true, lock: &lock)
        grip.update(active: true, alive: true, lock: &lock); XCTAssertTrue(lock.isLocked)
    }

    /// 随便打断、消失、重复，最后都松手，一定是开的。
    func testAnyOrderEndsUnlocked() {
        var random = SystemRandomNumberGenerator()
        for _ in 0..<300 {
            var lock = StoryEdgeLock(), grips = [StoryEdgeGrip(), StoryEdgeGrip(), StoryEdgeGrip()]
            for _ in 0..<30 {
                let i = Int.random(in: 0..<3, using: &random)
                grips[i].update(active: .random(), alive: .random(), lock: &lock)
                if Int.random(in: 0..<10) == 0 { lock.releaseAll() }
                XCTAssertLessThanOrEqual(lock.count, 3)
            }
            for i in grips.indices { grips[i].update(active: false, alive: true, lock: &lock) }
            XCTAssertFalse(lock.isLocked)
        }
    }
}

final class BarLeaveTests: XCTestCase {
    func testWhenToAsk() {
        XCTAssertFalse(StoryLeave.asks(StoryRunSnapshot(vitals: nil, phase: .start)), "没开始")
        XCTAssertTrue(StoryLeave.asks(StoryRunSnapshot(vitals: nil, start: roll, phase: .points)), "掷了开局、还没分点，也算开始了")
        XCTAssertTrue(StoryLeave.asks(StoryRunSnapshot(vitals: v(5, 8, 2), start: roll)), "进行中")
        XCTAssertFalse(StoryLeave.asks(StoryRunSnapshot(vitals: v(3, 2, 2), start: roll, mid: roll, end: roll, finished: true)), "已结束")
        XCTAssertTrue(StoryLeave.asks(StoryRunSnapshot(vitals: nil)), "无掷骰，没结束")
        XCTAssertFalse(StoryLeave.asks(StoryRunSnapshot(vitals: nil, finished: true)), "无掷骰，已结束")
    }

    func testEdge() {
        let running = StoryRunSnapshot(vitals: v(5, 8, 2), start: roll), done = StoryRunSnapshot(vitals: nil, finished: true)
        XCTAssertEqual(StoryLeave.edge(running, dragging: true), .off)
        XCTAssertEqual(StoryLeave.edge(done, dragging: true), .off)
        XCTAssertEqual(StoryLeave.edge(running, dragging: false), .ask)
        XCTAssertEqual(StoryLeave.edge(done, dragging: false), .leave)
    }

    func testSwipeDistance() {
        XCTAssertTrue(StoryLeave.swipeCommits(x: 220, y: 10, velocity: 0, width: 393))
        XCTAssertTrue(StoryLeave.swipeCommits(x: 80, y: 10, velocity: 900, width: 393))
        XCTAssertFalse(StoryLeave.swipeCommits(x: 80, y: 10, velocity: 0, width: 393))
        XCTAssertFalse(StoryLeave.swipeCommits(x: 220, y: 10, velocity: -900, width: 393), "往回甩")
        XCTAssertFalse(StoryLeave.swipeCommits(x: 200, y: 260, velocity: 900, width: 393), "竖着滑")
    }
}

final class BarVitalsTests: XCTestCase {
    func testDifferences() {
        XCTAssertEqual(StoryVitalChange.between(v(5, 8, 2), v(4, 8, 3)),
                       [StoryVitalChange(vital: .hp, from: 5, to: 4), StoryVitalChange(vital: .luck, from: 2, to: 3)])
        XCTAssertEqual(StoryVitalChange.between(v(5, 8, 2), v(5, 8, 2)), [])
        XCTAssertEqual(StoryVitalChange.between(nil, v(5, 8, 2)), [])
        XCTAssertEqual(StoryVitalChange.between(v(5, 8, 2), nil), [])
    }

    func testMannerAndLabel() {
        let table: [(Int, Int, StoryVitalChange.Manner, String)] = [(5, 4, .lost, "\u{2212}1"), (4, 0, .emptied, "\u{2212}4"), (2, 3, .gained, "+1"), (0, 2, .refilled, "+2")]
        for (from, to, manner, label) in table {
            let change = StoryVitalChange(vital: .luck, from: from, to: to)
            XCTAssertEqual(change.manner, manner); XCTAssertEqual(change.label, label)
        }
    }

    func testFlashMergesAndOldTimerDoesNotCloseNewOne() {
        var flash = StoryVitalsFlash()
        flash.take(StoryVitalChange.between(v(5, 8, 2), v(4, 8, 2)))
        let first = flash[.hp]!.serial
        flash.take(StoryVitalChange.between(v(4, 8, 2), v(3, 8, 2)))
        XCTAssertEqual(flash[.hp]?.change.label, "\u{2212}2")
        flash.expire(.hp, serial: first); XCTAssertNotNil(flash[.hp])
        flash.expire(.hp, serial: flash[.hp]!.serial); XCTAssertTrue(flash.isEmpty)
        flash.take(StoryVitalChange.between(v(3, 8, 2), v(2, 8, 2)))
        flash.take(StoryVitalChange.between(v(2, 8, 2), v(3, 8, 2)))
        XCTAssertTrue(flash.isEmpty, "加减抵消")
    }

    func testSpeech() {
        XCTAssertEqual(StoryVitalsSpeech.whole(v(3, 8, 2), english: false), "HP 3，体力 8，幸运 2")
        XCTAssertEqual(StoryVitalsSpeech.whole(v(3, 8, 2), english: true), "HP 3, stamina 8, luck 2")
        XCTAssertEqual(StoryVitalsSpeech.changes(StoryVitalChange.between(v(3, 8, 2), v(2, 8, 3)), english: false), "HP 减 1，剩 2；幸运加 1，共 3")
        XCTAssertEqual(StoryVitalsSpeech.whole(v(3, 8, 2), english: false, hp: "体温"), "体温 3，体力 8，幸运 2")
        XCTAssertEqual(StoryVitalsSpeech.changes(StoryVitalChange.between(v(3, 8, 2), v(2, 8, 2)), english: false, hp: "体温"), "体温减 1，剩 2")
    }

    func testOnlyFiveIsGold() {
        for look in Look.allCases {
            let skin = Skin.of(look, .standard)
            for n in 1...4 { XCTAssertNotEqual(skin.glow.luckyFace(n), StoryVitalsTint.gold(skin)); XCTAssertFalse(StoryVitalsTint.isGold(n)) }
            XCTAssertEqual(skin.glow.luckyFace(5), StoryVitalsTint.gold(skin)); XCTAssertTrue(StoryVitalsTint.isGold(5))
        }
    }

    func testLastHeartAndLow() {
        XCTAssertTrue(StoryVitalsTint.lastHeart(v(1, 8, 2)))
        XCTAssertFalse(StoryVitalsTint.lastHeart(v(2, 8, 2))); XCTAssertFalse(StoryVitalsTint.lastHeart(v(0, 8, 2)))
        XCTAssertTrue(StoryVitalsTint.low(.sta, v(5, 2, 2))); XCTAssertFalse(StoryVitalsTint.low(.sta, v(5, 3, 2)))
        XCTAssertEqual(StoryVitalsTint.share(.sta, v(5, 5, 2)), 0.5)
    }
}

final class BarLayoutTests: XCTestCase {
    /// 网页：返回 16 到 58，标题从 64 起。返回点得到的那一格两边各多 1。
    func testFirstRow() {
        let plan = StoryBarLayout(scale: 1).plan(width: 390)
        XCTAssertEqual(plan.back.x + 1, 16); XCTAssertEqual(plan.back.end - 1, 58)
        XCTAssertEqual(plan.title.x, 64); XCTAssertEqual(plan.title.end, 374)
        for width in [320.0, 375, 402, 440] {
            let plan = StoryBarLayout(scale: 3.1).plan(width: width)
            XCTAssertGreaterThanOrEqual(plan.title.x, plan.back.end); XCTAssertEqual(plan.title.end, width - 16)
            XCTAssertGreaterThanOrEqual(plan.back.width, 44)
        }
        XCTAssertEqual(StoryBarLayout(scale: 3.1).titleSize, 14.5 * 1.4, accuracy: 1e-9)
    }
}

final class BarMenuTests: XCTestCase {
    func testReportCannotGoMissing() {
        XCTAssertEqual(StoryMenuNeeds.missing(in: [.share, .audio, .pause]), [.report])
        XCTAssertEqual(StoryMenuNeeds.missing(in: Set(StoryMenuNeeds.allCases)), [])
        XCTAssertEqual(StoryMenuNeeds.allCases.filter { $0.atHandover == .add }, [.share, .report])
    }
}

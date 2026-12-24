import XCTest
@testable import L22StoryRun

/// 一颗会动的图形配数字。大小、时刻由 node/Meter.mjs 和小程序逐项对，这里验规则。
final class SRFeelMeterTests: XCTestCase {
    private func hp(_ from: Int, _ to: Int) -> SRFeelEvent { SRFeelEvent(stat: .hp, from: from, to: to) }
    private func luck(_ from: Int, _ to: Int) -> SRFeelEvent { SRFeelEvent(stat: .luck, from: from, to: to) }
    /// 一毫秒一格走，记下每件事在哪一刻。
    private func run(_ row: inout SRFeelRow, from: Double = 0, to end: Double) -> [(cue: SRFeelRow.Cue, at: Double)] {
        var out: [(cue: SRFeelRow.Cue, at: Double)] = []
        for i in 0...Int(((end - from) * 1000).rounded()) { let now = from + Double(i) / 1000; out += row.step(now).map { (cue: $0, at: now) } }
        return out
    }

    /// 五种事件的时刻表：扣、最后一点、加、回来、得幸运。
    func testTimetable() {
        let root = 2.0.squareRoot()
        let table: [(SRFeelEvent, steps: [Double], n: [Int], duration: Double, hold: Double, last: Bool)] = [
            (hp(4, 3), [0.12], [3], 1.02, 0.9, false), (hp(2, 1), [0.12], [1], 1.02, 0.9, true), (hp(2, 3), [0.12], [3], 0.82, 1.5, false),
            (hp(0, 2), [0.12, 0.12 + 0.7 / root], [1, 2], 0.12 + 1.4 / root, 1.5, false), (luck(2, 3), [0.12], [3], 0.82, 1.5, false), (luck(5, 5), [0.12], [5], 0.82, 1.5, false)]
        for (event, steps, n, duration, hold, last) in table {
            let plan = SRFeelPlan(event)
            XCTAssertEqual(plan.steps.map(\.n), n); XCTAssertEqual(plan.hold, hold); XCTAssertEqual(plan.isLast, last); XCTAssertEqual(plan.duration, duration, accuracy: 1e-9)
            for (a, b) in zip(plan.steps.map(\.at), steps) { XCTAssertEqual(a, b, accuracy: 1e-9) }
            let still = SRFeelPlan(event, reduced: true)
            XCTAssertEqual(still.duration, 0); XCTAssertEqual(still.steps.map(\.n), n); XCTAssertTrue(still.steps.allSatisfy { $0.at == 0 })
        }
    }

    func testLosingOne() {
        var row = SRFeelRow(); row.push(hp(4, 3))
        let cues = run(&row, to: 1.1)
        XCTAssertEqual(cues.map(\.cue), [.say(hp(4, 3)), .loss, .crack]); XCTAssertEqual(cues[2].at, 0.12, accuracy: 0.0011)
        XCTAssertEqual(row.meter?.n, 3); XCTAssertEqual(row.place(now: 1.1).alpha, 1)
        _ = run(&row, from: 1.1, to: 1.95); XCTAssertNotNil(row.meter); XCTAssertLessThan(row.place(now: 2.1).alpha, 1)
        _ = run(&row, from: 1.95, to: 2.3); XCTAssertNil(row.meter, "留 0.9 秒，淡掉就收走"); XCTAssertNil(row.due(now: 2.3))
    }

    /// 扣：先放大，再缩，裂开，合上，回到平时那么大。加：胀一下、亮一下，没有裂口。
    func testShapeOfEachMove() {
        var m = SRFeelMeter(.hp, 4, most: 5, now: 0); XCTAssertEqual(m.pose(now: 0).scale, 0.59)
        m.turn(to: 3, now: 10)
        func at(_ u: Double, _ s: Double) -> SRFeelMeter.Pose { m.pose(now: 10 + u * s) }
        XCTAssertEqual(at(0.16, 0.9).scale, 1, accuracy: 1e-9); XCTAssertEqual(at(0.3, 0.9).scale, 0.86, accuracy: 1e-9)
        XCTAssertEqual(at(0.1, 0.9).gap, 0); XCTAssertEqual(at(0.4, 0.9).gap, 1, accuracy: 1e-9); XCTAssertEqual(at(0.8, 0.9).gap, 0, accuracy: 1e-9); XCTAssertEqual(at(1, 0.9).scale, 0.59, accuracy: 1e-9)
        for i in 0...100 { XCTAssertEqual(at(Double(i) / 100, 0.9).lit, 0) }
        m.turn(to: 4, now: 10)
        XCTAssertEqual(at(0.4, 0.7).scale, 1, accuracy: 1e-9); XCTAssertEqual(at(0.32, 0.7).lit, 0.85, accuracy: 1e-9); XCTAssertEqual(at(0.9, 0.7).lit, 0, accuracy: 1e-9)
        for i in 0...100 { XCTAssertEqual(at(Double(i) / 100, 0.7).gap, 0); XCTAssertEqual(at(Double(i) / 100, 0.7).degrees, 0, "心不转") }
    }

    /// 少了往下翻，多了往上翻，满了不翻。
    func testDigitsRoll() {
        var m = SRFeelMeter(.hp, 4, most: 5, now: 0); m.turn(to: 3, now: 0)
        XCTAssertEqual(m.pose(now: 0).shown, 4); XCTAssertEqual(m.pose(now: 0).roll, -22); XCTAssertEqual(m.pose(now: 0.32).roll, 0); XCTAssertEqual(m.pose(now: 0.32).shown, 3)
        let down = (0...32).map { m.pose(now: Double($0) / 100).roll }; XCTAssertEqual(down, down.sorted(), "一路往下")
        m.turn(to: 4, now: 0)
        XCTAssertEqual(m.pose(now: 0).shown, 3); XCTAssertEqual(m.pose(now: 0).roll, 0); XCTAssertEqual(m.pose(now: 0.32).roll, -22); XCTAssertEqual(m.pose(now: 0.32).shown, 4)
        let up = (0...32).map { m.pose(now: Double($0) / 100).roll }; XCTAssertEqual(up, up.sorted(by: >), "一路往上")
        m.turn(to: 4, now: 0); XCTAssertEqual(m.pose(now: 0.1).roll, 0); XCTAssertEqual(m.pose(now: 0.1).shown, 4); XCTAssertGreaterThan(m.pose(now: 0.22).scale, 0.9, "满了只胀一下")
    }

    /// 平时 1.1 秒跳一下；只剩 1 是 0.62 秒，跳得也大；做完了照平时；归零不跳。
    func testLastOneBeatsFaster() {
        func most(_ m: SRFeelMeter) -> Double { (0...2000).map { m.pose(now: Double($0) / 1000).beat }.max()! }
        func beats(_ m: SRFeelMeter) -> Int { let v = (0..<6820).map { m.pose(now: Double($0) / 1000).beat }; return (1..<v.count - 1).filter { v[$0] > 1.05 && v[$0] >= v[$0 - 1] && v[$0] > v[$0 + 1] }.count }
        let plain = SRFeelMeter(.hp, 4, most: 5, now: 0), last = SRFeelMeter(.hp, 1, most: 5, now: 0); var calm = last; calm.isCalm = true
        XCTAssertEqual(most(plain), 1.07, accuracy: 1e-4); XCTAssertEqual(most(last), 1.17, accuracy: 1e-4); XCTAssertEqual(most(calm), 1.07, accuracy: 1e-4)
        XCTAssertGreaterThan(beats(last), beats(plain) + 3); XCTAssertEqual(beats(calm), beats(plain))
        XCTAssertEqual(most(SRFeelMeter(.hp, 0, most: 5, now: 0)), 1); XCTAssertFalse(SRFeelMeter(.luck, 1, most: 5, now: 0).isLast, "只有 HP 催")
    }

    /// 得幸运：同一颗的写法，换成星，转半圈。
    func testLuckTurnsHalfRound() {
        var m = SRFeelMeter(.luck, 2, most: 5, now: 0); m.turn(to: 3, now: 0)
        XCTAssertEqual(m.pose(now: 0).degrees, -180); XCTAssertEqual(m.pose(now: 0.42).degrees, 0, accuracy: 1e-9); XCTAssertEqual(m.pose(now: 0.7).degrees, 0, accuracy: 1e-9)
        XCTAssertEqual(m.pose(now: 0.7 + 1.44).degrees, 16, accuracy: 1e-9); XCTAssertEqual(m.pose(now: 0.22).lit, 0.85, accuracy: 0.02); XCTAssertEqual(m.pose(now: 0).shown, 2); XCTAssertEqual(m.pose(now: 0.4).shown, 3)
    }

    /// 减弱动态：一进来就是最后的样子，一点不动；念的、震的一样不少。
    func testReducedMotion() {
        var still = SRFeelRow(); still.reduced = true; still.push(hp(3, 2))
        let cues = still.step(0); XCTAssertEqual(cues, [.say(hp(3, 2)), .loss, .crack]); XCTAssertEqual(still.meter?.n, 2); XCTAssertEqual(still.place(now: 0).alpha, 1); XCTAssertEqual(still.place(now: 0).rise, 0)
        let end = still.meter!.pose(now: 0, reduced: true)
        XCTAssertEqual(end.shown, 2); for i in 0...300 { XCTAssertEqual(still.meter!.pose(now: Double(i) / 100, reduced: true), end) }
        XCTAssertEqual([end.scale, end.beat, end.gap, end.lit, end.degrees, end.roll], [0.59, 1, 0, 0, 0, 0])
        still.push(hp(2, 1)); XCTAssertEqual(still.step(0.1), [], "两件事隔 0.3 秒"); XCTAssertEqual(still.step(0.31), [.say(hp(2, 1)), .loss, .crack, .last]); XCTAssertTrue(still.isLast)
        var half = SRFeelRow(); half.push(hp(3, 2)); _ = half.step(0); half.reduced = true; _ = half.step(0.05); XCTAssertEqual(half.meter?.n, 2, "演到一半开了减弱动态，直接到结果")
    }

    /// 切到后台停在那一刻，回来接着走，不补演。
    func testBackgroundStops() {
        var clock = SRFeelClock(), row = SRFeelRow(); row.push(hp(4, 3))
        _ = row.step(clock.now(100)); _ = row.step(clock.now(100.3)); let before = row.meter!.pose(now: clock.now(100.3))
        clock.stop(100.3); XCTAssertTrue(clock.isStopped)
        for raw in [100.4, 130, 500] { XCTAssertEqual(clock.now(raw), clock.now(100.3), accuracy: 1e-9); XCTAssertEqual(row.step(clock.now(raw)), []); XCTAssertEqual(row.meter!.pose(now: clock.now(raw)), before) }
        clock.stop(400); clock.go(500); XCTAssertFalse(clock.isStopped); XCTAssertEqual(clock.now(500.2), 100.5, accuracy: 1e-9)
        _ = row.step(clock.now(500.8)); XCTAssertEqual(row.place(now: clock.now(500.8)).alpha, 1, "离开的那一阵不算进去"); clock.go(900); XCTAssertEqual(clock.now(900), 500.3, accuracy: 1e-9)
    }

    /// 接连来的排队，一件一件演；只剩 1 的留着跳，做完了才走。
    func testQueueAndLast() {
        var row = SRFeelRow(); row.push(hp(3, 2)); row.push(hp(2, 1)); row.push(luck(2, 3))
        let cues = run(&row, to: 4)
        XCTAssertEqual(cues.map(\.cue), [.say(hp(3, 2)), .loss, .crack, .say(hp(2, 1)), .loss, .crack, .last, .say(luck(2, 3)), .gain])
        XCTAssertEqual(row.meter?.stat, .luck)
        var last = SRFeelRow(); last.push(hp(2, 1)); _ = run(&last, to: 1.1); XCTAssertTrue(last.isLast); XCTAssertNil(last.due(now: 1.1)); _ = last.step(90); XCTAssertEqual(last.place(now: 90).alpha, 1); XCTAssertTrue(last.meter!.isLast)
        last.finish(now: 100); XCTAssertFalse(last.isLast); XCTAssertFalse(last.meter!.isLast); XCTAssertEqual(last.place(now: 100.1).alpha, 1); _ = last.step(100.6); XCTAssertNil(last.meter)
        XCTAssertEqual(last.open(hp: 1, now: 200), [.last]); XCTAssertTrue(last.meter!.isLast, "再打开一道题，还是 1"); last.close(); XCTAssertNil(last.meter); XCTAssertEqual(last.open(hp: 3, now: 0), []); XCTAssertNil(last.meter); XCTAssertEqual(last.open(hp: nil, now: 0), [], "没开掷骰的没有这个数")
        last.finish(now: 0); last.push(hp(2, 1)); _ = run(&last, to: 1.1); XCTAssertFalse(last.isLast, "不在题里不留着")
    }

    /// 数只照服务器的两份，一点不少；上限照给的。
    func testNumbersFollowTheServer() {
        for stat in DGStat.allCases { for a in 0...stat.cap { for b in 0...stat.cap {
            var row = SRFeelRow(); let e = SRFeelEvent(stat: stat, from: a, to: b); row.push(e)
            _ = row.step(0); XCTAssertEqual(row.meter?.n, a); let end = SRFeelPlan(e).duration, cues = run(&row, to: end + 0.01)
            XCTAssertEqual(row.meter?.n, b); XCTAssertEqual(cues.filter { $0.cue == .crack || $0.cue == .gain }.count, max(1, abs(a - b)))
        } } }
        var row = SRFeelRow(); row.caps = [.hp: 8]; row.push(hp(8, 7)); _ = row.step(0); XCTAssertEqual(row.meter?.most, 8); XCTAssertEqual(row.meter?.n, 8)
    }

    /// 右边对着原来那一排的右边，名字再长也不碰返回。
    func testFitsBesideTheBar() {
        for name in ["HP", "保温储备", "二十个字的名字也只露前面这几个字而已啊"] {
            let at = SRFeelMeterSize.origin(name, most: 5), wide = SRFeelMeterSize.width(name, most: 5)
            XCTAssertEqual(at.x + wide, 284); XCTAssertGreaterThan(at.x, 60, name); XCTAssertLessThanOrEqual(SRFeelMeterSize.wide(SRFeelMeterSize.short(name)), 6 * 17 + 1e-9)
        }
        XCTAssertLessThan(SRFeelMeterSize.width("HP", most: 5), 110); XCTAssertEqual(SRFeelMeterSize.short("保温储备"), "保温储备"); XCTAssertEqual(SRFeelMeterSize.short("一二三四五六七"), "一二三四五…")
    }

    /// 动作只有放大缩小和星的转：没有左右挪的量，胀缩、转完都回到平时。
    func testNothingShakesSideways() {
        XCTAssertEqual(Mirror(reflecting: SRFeelMeter.Pose()).children.compactMap(\.label), ["scale", "beat", "degrees", "alpha", "gap", "lit", "roll", "upper", "lower"])
        for track in [SRFeelBeat.lose, SRFeelBeat.gain] { XCTAssertEqual(track.value(9), SRFeelBeat.rest) }
        for track in [SRFeelBeat.turn, SRFeelBeat.spin] { XCTAssertEqual(track.value(9), 0) }
    }
}

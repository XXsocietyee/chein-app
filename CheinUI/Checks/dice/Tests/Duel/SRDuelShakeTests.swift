import XCTest
@testable import L22StoryRun

/// 晃手机算不算一掷。同一批条目也在 node/DuelShake.mjs 里跑，那边逐格和网页对；这里抄几条关键的。
final class SRDuelShakeTests: XCTestCase {
    private typealias Rule = SRDuelShakeRule
    /// 每秒 60 次把一段晃动喂进去，单位是系统报的 g。返回第几次读数掷了、往哪掷。
    private func play(_ seconds: Double, listening: (Double) -> Bool = { _ in true }, _ wave: (Double) -> (Double, Double, Double)) -> [(at: Double, x: Double, y: Double)] {
        var rule = Rule(), out: [(at: Double, x: Double, y: Double)] = []
        for k in 0...Int(seconds * 60) {
            let t = Double(k) / 60, v = wave(t)
            if let s = rule.hear(Rule.push(gX: v.0, gY: v.1, gZ: v.2), at: t, listening: listening(t)).toss { out.append((t, s.x, s.y)) }
        }
        return out
    }
    private func pulse(_ t: Double, at: Double, _ size: Double) -> Double { let u = (t - at) / 0.1; return u > 0 && u < 1 ? size * sin(u * .pi) : 0 }

    /// 系统报的单位是 g、方向和手推的相反。
    func testSystemReadingIsTurnedAround() {
        let v = Rule.push(gX: 1, gY: -0.5, gZ: 0)
        XCTAssertEqual(v.x, -9.81, accuracy: 1e-9); XCTAssertEqual(v.y, 4.905, accuracy: 1e-9)
        let up = play(0.6) { t in let k = self.pulse(t, at: 0.1, 3); return (-0.8 * k, -0.6 * k, 0) }
        XCTAssertEqual(up.count, 1)
        XCTAssertGreaterThan(up[0].x, 0); XCTAssertLessThan(up[0].y, -0.75)
    }

    func testGentleShakeOnlyRocksTheLamp() {
        var rule = Rule()
        let still = rule.hear((1, 0, 0), at: 0, listening: true), rocked = rule.hear((4, -2, 0), at: 0.02, listening: true)
        XCTAssertNil(still.slosh); XCTAssertNil(rocked.toss)
        XCTAssertEqual(rocked.slosh!.x, -0.2, accuracy: 1e-9); XCTAssertEqual(rocked.slosh!.y, 0.1, accuracy: 1e-9)
        XCTAssertTrue(play(1) { t in (0.9 * sin(t * 19), 0, 0) }.isEmpty)
    }

    /// 往回甩得更重也不换方向；同方向更重的那一下才算数。
    func testFirstDirectionWins() {
        var rule = Rule()
        _ = rule.hear((13, 0, 0), at: 0, listening: true)
        _ = rule.hear((-40, 0, 0), at: 0.02, listening: true)
        _ = rule.hear((22, 0, 0), at: 0.04, listening: true)
        let v = rule.hear((0, 0, 0), at: 0.0601, listening: true).toss
        XCTAssertEqual(v, Rule.toss(x: 22, y: 0, force: 22))
        XCTAssertEqual(v!.x, 1.025, accuracy: 1e-9); XCTAssertEqual(v!.y, -1.625, accuracy: 1e-9)
    }

    func testOneShakeOneThrow() {
        XCTAssertEqual(play(1.4) { t in (self.pulse(t, at: 0.1, -3) + self.pulse(t, at: 0.5, 3), 0, 0) }.count, 1)
        XCTAssertEqual(play(1.8) { t in (self.pulse(t, at: 0.1, -3) + self.pulse(t, at: 1.1, 3), 0, 0) }.count, 2)
    }

    /// 拎着、在滚、在分点数：都不听；已经过了门槛又被拎起来，也作废。
    func testDeafWhenNotWaiting() {
        XCTAssertTrue(play(0.6, listening: { _ in false }) { t in (self.pulse(t, at: 0.1, -3), 0, 0) }.isEmpty)
        XCTAssertTrue(play(0.6, listening: { $0 < 0.14 }) { t in (self.pulse(t, at: 0.1, -3), 0, 0) }.isEmpty)
    }

    func testTossStaysWithinAFling() {
        for force in [12.0, 20, 34, 200] { for k in 0..<16 {
            let a = Double(k) * .pi / 8, v = Rule.toss(x: cos(a) * force, y: sin(a) * force, force: force)
            XCTAssertLessThanOrEqual(abs(v.x), 1.7 + 1e-9); XCTAssertTrue((-2.5 - 1e-9)...(-0.96 + 1e-9) ~= v.y)
        } }
        let flat = Rule.toss(x: 0, y: 0, force: 15)
        XCTAssertEqual(flat.x, 0); XCTAssertLessThan(flat.y, 0)
    }
}

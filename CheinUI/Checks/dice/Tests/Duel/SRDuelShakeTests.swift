import XCTest
@testable import L22StoryRun

/// 摇手机算不算一掷。同一批动作也在 node/DuelShake.mjs 里跑，那边逐格和小程序的 shake.js 对。
/// 这里的读数是造出来的：带重力和杂音，每 20 毫秒上下一次。
final class SRDuelShakeTests: XCTestCase {
    private typealias Rule = SRDuelShakeRule
    private static let g = 9.80665
    private var seed = 7

    override func setUp() { seed = 7 }
    private func noise() -> Double { seed = seed * 16807 % 2147483647; return Double(seed) / 2147483647 - 0.5 }
    /// 拿在手里：屏幕朝人仰着 tilt 度。up 是身子往上的加速度，x、y 是手另外给的，米/秒²。
    private func held(_ tilt: Double, up: Double = 0, x: Double = 0, y: Double = 0) -> Rule.Push {
        let c = cos(tilt * .pi / 180), s = sin(tilt * .pi / 180), v = Self.g + up
        return (x / Self.g + noise() * 0.06, (-v * s + y) / Self.g + noise() * 0.06, -v * c / Self.g + noise() * 0.06)
    }
    private func wave(_ hz: Double, _ t: Double, _ size: Double) -> Double { size * sin(2 * .pi * hz * t) }
    private func bump(_ t: Double, at: Double, _ width: Double, _ size: Double) -> Double { abs(t - at) < width ? size * cos((t - at) / width * .pi / 2) : 0 }

    /// 先拿稳半秒，动 seconds 秒，再拿稳 1.2 秒。返回每一次听出来的和它在动作开始以后第几秒。
    private func play(_ seconds: Double, _ move: (Double) -> Rule.Push) -> [(at: Double, heard: Rule.Heard)] {
        var rule = Rule(), out: [(at: Double, heard: Rule.Heard)] = [], ms = 0.0
        while ms < seconds * 1000 + 1700 {
            let t = ms / 1000 - 0.5
            if let heard = rule.feed(t < 0 || t > seconds ? held(50) : move(t), at: ms) { out.append((t, heard)) }
            ms += 20 + noise() * 8
        }
        return out
    }
    private func tosses(_ all: [(at: Double, heard: Rule.Heard)]) -> [(at: Double, v: Rule.Speed)] {
        all.compactMap { if case .toss(let v) = $0.heard { ($0.at, v) } else { nil } }
    }

    // MARK: 不许掷

    func testWalkingNeverThrows() {
        XCTAssertTrue(tosses(play(12) { t in held(50, up: wave(1.9, t, 3.5) + wave(3.8, t, 1.2), x: wave(0.95, t, 1.5)) }).isEmpty)
    }
    func testStairsNeverThrow() {
        XCTAssertTrue(tosses(play(12) { t in held(45, up: wave(1.7, t, 6.5) + bump(t.truncatingRemainder(dividingBy: 0.59), at: 0.1, 0.05, 6), x: wave(0.85, t, 2)) }).isEmpty)
    }
    func testPocketNeverThrows() {
        XCTAssertTrue(tosses(play(2) { t in held(50 + 130 * min(1, t / 0.6), up: bump(t, at: 0.25, 0.12, 9) + bump(t, at: 0.75, 0.06, -14), x: bump(t, at: 0.45, 0.1, 13)) }).isEmpty)
    }
    func testGentleOrSingleShakeNeverThrows() {
        XCTAssertTrue(tosses(play(3.4) { t in held(50, x: t < 3.2 ? wave(2.5, t, 7) : 0) }).isEmpty, "轻轻晃好几次")
        let once = play(1) { t in held(50, x: t < 1 / 3.0 ? wave(3, t, 26) : 0) }
        XCTAssertTrue(tosses(once).isEmpty, "使劲晃一次")
        if !once.isEmpty { XCTAssertEqual(once.last?.heard, .end, "拎起来了就要放回去") }
    }

    // MARK: 该掷

    func testBackAndForthThrowsOnceAfterStopping() {
        for (hz, size) in [(2.0, 17.0), (3.5, 22), (6, 34)] { for (ax, ay) in [(1.0, 0.0), (0, 1), (1, 1)] {
            let end = 4 / hz, all = play(end) { t in held(50, x: ax * wave(hz, t, size), y: ay * wave(hz, t, size)) }, got = tosses(all), name = "\(hz) \(ax) \(ay)"
            XCTAssertEqual(got.count, 1, name)
            guard let one = got.first else { continue }
            XCTAssertTrue((0.08...0.4).contains(one.at - end), "\(name) 停手后 \(one.at - end) 秒")
            XCTAssertLessThan(one.v.y, -0.3, "总往前滚 \(name)"); XCTAssertLessThanOrEqual(abs(one.v.x), 2.2 * 0.8 + 1e-9, name)
            if case .begin? = all.first?.heard {} else { XCTFail("先拎起来 \(name)") }
        } }
    }

    /// 没停手不掷。
    func testNoThrowWhileStillShaking() {
        let got = tosses(play(3) { t in held(50, x: wave(3.5, t, 22)) })
        XCTAssertEqual(got.count, 1)
        XCTAssertGreaterThan(got.first?.at ?? 0, 3.08)
    }

    /// 掷出去以后再摇，规则自己会当成新的一次；不掷第二次靠导演：掷出去就关监听，回到「轮到你」才再听。
    func testDeafAfterThrow() {
        var rule = Rule(), listening = true, thrown = 0, ms = 0.0
        while ms < 5000 {
            let t = ms / 1000 - 0.5, shaking = t > 0 && t < 1 || t > 2 && t < 3, a = held(50, x: shaking ? wave(3, t, 22) : 0)
            if !listening { rule.reset() } else if case .toss? = rule.feed(a, at: ms) { thrown += 1; listening = false }
            ms += 20
        }
        XCTAssertEqual(thrown, 1)
        XCTAssertEqual(tosses(play(3) { t in held(50, x: t < 1 || t > 2 ? wave(3, t, 22) : 0) }).count, 2, "又轮到你时还能摇")
    }

    func testStrongestHitDecidesTheSide() {
        let right = tosses(play(1) { t in held(50, x: wave(3, t, 18) + bump(t, at: 0.75, 0.08, 20)) }), left = tosses(play(1) { t in held(50, x: wave(3, t, 18) - bump(t, at: 0.58, 0.08, 20)) })
        XCTAssertGreaterThan(right.first?.v.x ?? 0, 0); XCTAssertLessThan(left.first?.v.x ?? 0, 0)
    }

    // MARK: 零件

    /// 系统报的方向和手推的相反；单位还是 g。
    func testSystemReadingIsTurnedAround() {
        let v = Rule.push(gX: 1, gY: -0.5, gZ: 0)
        XCTAssertEqual(v.x, -1); XCTAssertEqual(v.y, 0.5)
    }

    func testNumbersMatchTheMiniProgram() {
        XCTAssertEqual([Rule.hit, Rule.flip, Rule.near, Rule.far, Rule.calm, Rule.rest, Rule.long], [13, -0.4, 45, 420, 4.5, 180, 520])
        XCTAssertEqual([Rule.on, Rule.need], [2, 4])
        let soft = Rule.toss(x: 13, y: 0, force: 13), hard = Rule.toss(x: 0, y: 60, force: 60)
        XCTAssertEqual(soft.x, 13.0 / 14 * 0.8, accuracy: 1e-9); XCTAssertEqual(soft.y, -0.5 * 13 / 14, accuracy: 1e-9)
        XCTAssertEqual(hard.x, 0, accuracy: 1e-9); XCTAssertEqual(hard.y, -2.2, accuracy: 1e-9)
    }

    /// 骰子跟着晃：小幅、有头，手停了就回到拎着的地方。
    func testDieSwaysAndSettles() {
        let at = Rule.swayed(x: 0, y: 0, from: (195, 600)), far = Rule.swayed(x: 100, y: -100, from: (195, 600)), some = Rule.swayed(x: 5, y: 5, from: (195, 600))
        XCTAssertEqual(at.x, 195); XCTAssertEqual(at.y, 600)
        XCTAssertEqual(far.x, 135); XCTAssertEqual(far.y, 540)
        XCTAssertEqual(some.x, 175); XCTAssertEqual(some.y, 620)
    }

    func testLampRocksBeforeTheThrow() {
        XCTAssertNil(Rule.rocked((0.1, 0, 0)))
        let v = Rule.rocked((0.4, -0.2, 0))
        XCTAssertEqual(v?.x ?? 0, -0.1962, accuracy: 1e-9); XCTAssertEqual(v?.y ?? 0, 0.0981, accuracy: 1e-9)
    }
}

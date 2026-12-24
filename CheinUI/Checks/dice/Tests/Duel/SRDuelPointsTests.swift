import XCTest
@testable import L22StoryRun

/// 分点那一屏只算数的那一层。逐帧的数由 node/Points.mjs 和小程序对，这里是同一批规则。
final class SRDuelPointsTests: XCTestCase {
    private let frame = 1.0 / 120

    private func make(_ points: Int, width: Double = 390, stats: DGStats? = nil) -> SRDuelGrains {
        let bar = SRDuelBar(points: points, available: width - 48)
        var g = SRDuelGrains(bar: bar, stats: stats ?? SRDeal.initial(points: points), look: .stardust, isLight: false, seed: 5)
        g.origin = (x: (width - bar.width) / 2, y: 640)
        return g
    }
    private func run(_ g: inout SRDuelGrains, _ seconds: Double) { for _ in 0..<Int((seconds / frame).rounded()) { _ = g.step(frame) } }
    private func live(_ points: Int, stats: DGStats? = nil) -> SRDuelGrains {
        var g = make(points, stats: stats)
        g.burst(x: 195, y: 560, radius: 66)
        while !g.isLive { _ = g.step(frame) }
        return g
    }
    /// 每样东西横着站在哪、条多宽、飘多高。
    private func places(_ g: SRDuelGrains) -> [Double] {
        var out: [Double] = [g.handleX(0), g.handleX(1), g.sway, g.lift]
        for j in g.heads.indices { out.append(g.figure(j).x) }
        for i in g.cells.indices { let b = g.block(i); out.append(b.left); out.append(b.width) }
        return out
    }

    /// 先后：三颗一个接一个，数跟着上去，条从左往右长；1 秒左右能拖，连示范 1.6 秒内完，停稳后散点为 0。
    func testTimeline() {
        for points in 6...20 {
            var g = make(points), t = SRDuelDealTime.crack, popped = 0, first = [Double](repeating: 0, count: 3), total = 0, grown = 0.0, most = 0
            XCTAssertEqual(g.step(0.1), 0, "没碎以前不动")
            g.burst(x: 195, y: 560, radius: 66)
            while !g.isLive, t < 3 {
                popped += g.step(frame); t += frame
                most = max(most, g.grains.count)
                for j in 0..<3 where g.heads[j].isOn && first[j] == 0 { first[j] = t }
                let now = g.counted.hp + g.counted.stamina + g.counted.luck, wide = g.cells.indices.map { g.block($0).width }
                XCTAssertGreaterThanOrEqual(now, total); total = now
                XCTAssertGreaterThanOrEqual(wide.reduce(0, +), grown - 1e-9); grown = wide.reduce(0, +)
                for i in 1..<points { XCTAssertLessThanOrEqual(wide[i], wide[i - 1] + 1e-9, "从左往右") }
                if grown > 0 { XCTAssertGreaterThan(first[0], 0, "条不能先出来") }
            }
            XCTAssertLessThan(first[0], first[1]); XCTAssertLessThan(first[1], first[2])
            XCTAssertGreaterThan(most, 60); XCTAssertEqual(popped, 3); XCTAssertEqual(total, points); XCTAssertEqual(g.counted, g.stats)
            XCTAssertLessThanOrEqual(t, 1.04); XCTAssertTrue(g.grains.isEmpty)
            XCTAssertLessThanOrEqual(t + SRDuelDealTime.sway, 1.6)
        }
    }

    /// 拨一格：交界那格换样，涨的胀一下，少的缩一下，不冲过头；以后一个点都不动。
    func testOneStep() {
        var g = live(14)
        XCTAssertEqual(g.stats, DGStats(hp: 4, stamina: 6, luck: 4))
        g.touch(); g.deal(SRDeal.move(handle: 0, to: 5, stats: g.stats, points: 14))
        XCTAssertEqual(g.cells.map(\.stat), Array(repeating: .hp, count: 5) + Array(repeating: .stamina, count: 5) + Array(repeating: .luck, count: 4))
        XCTAssertEqual(g.counted, g.stats)
        var up = 1.0, down = 1.0, last = Double.infinity
        for _ in 0..<42 {
            _ = g.step(frame)
            up = max(up, g.figure(0).scale); down = min(down, g.figure(1).scale)
            XCTAssertLessThanOrEqual(g.block(4).left, last + 1e-9); last = g.block(4).left
        }
        XCTAssertGreaterThan(up, 1.1); XCTAssertLessThan(down, 0.9)
        let still = places(g)
        for _ in 0..<360 { _ = g.step(frame); XCTAssertEqual(places(g), still) }
        // 交出去等着，也不动。
        g.send()
        for _ in 0..<600 { _ = g.step(frame); XCTAssertEqual(places(g), still) }
        g.fail(); XCTAssertTrue(g.hasFailed); XCTAssertFalse(g.isSent); XCTAssertEqual(places(g), still)
        g.leave(); run(&g, 0.3); XCTAssertEqual(g.gone, 1)
    }

    /// 拨到头：把手只让出 4，那一段原地压一下，那边动不了；松手滑回格上。
    func testWall() {
        var g = live(14)
        let next = SRDeal.move(handle: 0, to: 9, stats: g.stats, points: 14), k = g.bar.handles(next).first
        XCTAssertEqual(next.hp, 5)
        g.deal(next); g.hold(0, at: k + 200)
        XCTAssertEqual(g.handleX(0), k + 4, accuracy: 1e-9)
        XCTAssertFalse(g.bar.canMove(0, by: 1, next)); XCTAssertTrue(g.bar.canMove(0, by: -1, next))
        var low = 1.0
        for _ in 0..<40 { _ = g.step(frame); low = min(low, g.block(0).tall); XCTAssertEqual(g.block(8).tall, 1) }
        XCTAssertLessThan(low, 0.9); XCTAssertEqual(g.block(0).tall, 1)
        g.letGo(); run(&g, 0.2); XCTAssertEqual(g.handleX(0), k, accuracy: 1e-9)
        // 没到头的，最多偏开大半格。
        g.hold(0, at: k - 200); XCTAssertEqual(g.handleX(0), k - g.bar.unit * 0.62, accuracy: 1e-9)
    }

    /// 示范最多两次；碰过就不再出；二十点两根都动不了，不晃。
    func testHintAtMostTwice() {
        func swings(_ start: SRDuelGrains) -> Int {
            var g = start, n = 0, rest = 9.0
            for _ in 0..<2400 { _ = g.step(frame); if g.sway != 0 { if rest > 1 { n += 1 }; rest = 0 } else { rest += frame } }
            return n
        }
        var touched = live(14); touched.touch()
        XCTAssertEqual(swings(live(14)), 2); XCTAssertEqual(swings(touched), 0); XCTAssertEqual(swings(live(20)), 0)
        XCTAssertTrue(live(20).bar.isStuck(SRDeal.initial(points: 20)))
        XCTAssertEqual(SRDuelBar.sway(0), 0); XCTAssertGreaterThan(SRDuelBar.sway(0.56 * 0.3), 4); XCTAssertEqual(SRDuelBar.sway(2), 0); XCTAssertEqual(SRDuelBar.sway(10), 0)
    }

    /// 自己轻轻动，都不挪地方；一点都没有的暗着不动；减弱动态全不动。
    func testIdle() {
        var g = live(14, stats: DGStats(hp: 4, stamina: 10, luck: 0)), heart = 1.0, flash = 0.0
        g.touch(); run(&g, 1)
        let still = places(g)
        for _ in 0..<960 {
            _ = g.step(frame)
            heart = max(heart, g.figure(0).scale); flash = max(flash, g.figure(1).flash)
            XCTAssertEqual(g.figure(2).radians, 0); XCTAssertEqual(g.figure(2).opacity, 0.45); XCTAssertEqual(places(g), still)
        }
        XCTAssertGreaterThan(heart, 1.05); XCTAssertLessThan(heart, 1.08); XCTAssertGreaterThan(flash, 0.4)
        var calm = make(14)
        calm.isStill = true; calm.settle()
        for _ in 0..<960 { _ = calm.step(frame); for j in 0..<3 { XCTAssertEqual(calm.figure(j).scale, 1); XCTAssertEqual(calm.figure(j).radians, 0); XCTAssertEqual(calm.figure(j).flash, 0) } }
        XCTAssertFalse(calm.isBusy); XCTAssertEqual(calm.sway, 0); XCTAssertTrue(calm.grains.isEmpty)
    }

    /// 宠物的脚不伸进数字那一行，320 宽的小屏也一样。
    func testPetStandsAboveNumbers() {
        for (w, h) in [(320.0, 568.0), (360, 640), (375, 667), (375, 812), (390, 844), (430, 932)] {
            var camera = DGCamera(width: w, height: h)
            let spot = SRDuelBar.stand(home: SRDuelLayout.home(camera), camera: camera, foot: 34)
            camera.push = SRDuelBar.push
            XCTAssertLessThanOrEqual(camera.project(spot).y, h - 34 - SRDuelBar.under - SRDuelBar.rise - 6)
        }
    }

    func testWords() {
        XCTAssertEqual(DGPet.allCases.map { SRDuelDealWords.line($0) }, ["挑你的开局点数吧！", "挑你的开局点数吧，我帮你看着！", "挑你的开局点数吧，我给你打灯！", "挑你的开局点数吧，随你分！", "挑你的开局点数吧，慢慢挑！"])
        XCTAssertEqual(SRDuelDealWords.retry, "再试一次")
    }
}

import XCTest
@testable import L22StoryRun

final class SRFeelTests: XCTestCase {
    /// 网页里每一处震动归到哪个名字。文件名和那一处的意思。
    static let web: [(String, DGFeel)] = [
        ("dice 按钮", .tap), ("dice 结尾它坐下来", .petHop), ("dice 骰子落进来", .dieBounce), ("dice 拎起来", .dieGrab), ("dice 拎着抖", .dieShake), ("dice 停在 20", .crit), ("dice 停住", .dieSettle), ("dice 加一颗", .bonusIn), ("dice 加到过线", .bonusLeap), ("dice 花一颗星重掷", .luckBurn),
        ("win 输赢那一下", .win), ("win 它跳", .petHop), ("win 光退回去", .lose), ("win 翻盘", .winLucky), ("win 二十", .crit), ("win 光走过一格", .dieShake), ("win 碰上", .tap),
        ("open 收下", .tap), ("open 给", .petHop), ("open 按扁", .petHop), ("open 分一颗", .bonusIn), ("open 拨一格", .dieShake),
        ("ball 踢", .healKick), ("ball 撞到", .healHit), ("ball 撞满", .healFull), ("ball 飞进去", .gain), ("ball 碰墙", .dieBounce), ("ball 点一下推它", .tap),
        ("feel 掉一颗", .heartLost), ("feel 只剩一颗", .lastHeart), ("feel 得到", .gain), ("run 支线", .tap), ("run 支线做完", .healDone), ("echo 翻篇", .tap), ("stage 收场", .petHop), ("题 答对", .answerRight), ("题 答错", .answerWrong), ("dice 扔出去", .dieThrow)]

    func testEveryNameHasAFeel() {
        XCTAssertEqual(Set(Self.web.map(\.1)), Set(DGFeel.allCases), "每个名字网页里都有出处")
        for name in DGFeel.allCases { for k in [-1, 0, 0.5, 1, 9, Double.nan] {
            let p = SRFeelTable.pattern(name, strength: k)
            XCTAssertFalse(p.beats.isEmpty); XCTAssertLessThanOrEqual(p.length, 0.6, "\(name)")
            for b in p.beats { XCTAssertTrue((0...1).contains(b.intensity) && (0...1).contains(b.sharpness) && b.time >= 0 && b.duration >= 0, "\(name)") }
            XCTAssertEqual(p.beats.map(\.time), p.beats.map(\.time).sorted())
        } }
    }

    func testOrder() {
        func w(_ n: DGFeel, _ k: Double = 1) -> Double { SRFeelTable.pattern(n, strength: k).weight }
        XCTAssertLessThan(w(.dieShake), w(.dieBounce)); XCTAssertLessThan(w(.dieBounce), w(.dieSettle)); XCTAssertLessThan(w(.dieSettle), w(.crit))
        XCTAssertLessThan(w(.dieBounce, 0.1), w(.dieBounce, 0.9))
        XCTAssertEqual(DGFeel.allCases.max { SRFeelTable.pattern($0).length < SRFeelTable.pattern($1).length }, .crit, "二十最长")
        let burn = SRFeelTable.pattern(.luckBurn).beats; XCTAssertEqual(burn.count, 2); XCTAssertEqual(burn[1].time, 0.042, accuracy: 1e-9); XCTAssertLessThan(burn[0].intensity, burn[1].intensity, "先轻后重，照网页 12-30-24")
        XCTAssertLessThan(SRFeelTable.pattern(.heartLost).beats[0].sharpness, 0.3); XCTAssertGreaterThan(SRFeelTable.pattern(.gain).beats[0].sharpness, 0.7)
    }

    /// 毫秒照网页抄；node/Feel.mjs 拿网页源码逐处核对过同一张表。
    func testWebMilliseconds() {
        let want: [SRFeelBuzz: [Int]] = [.winPlain: [45], .winEdge: [70, 40, 40], .winTwenty: [50, 40, 40, 40, 110], .winLucky: [30, 30, 60, 30, 90], .settle: [26], .settleTwenty: [40, 40, 40, 40, 90],
                                         .lose: [16], .luckBurn: [12, 30, 24], .bonusLeap: [46], .heartHit: [30, 30, 60], .heartBreak: [40], .gain: [16], .healKick: [14], .healHit: [16], .healFull: [20, 30, 40], .secondTwenty: [30], .secondLucky: [26]]
        for (buzz, ms) in want { XCTAssertEqual(buzz.milliseconds, ms, "\(buzz)") }
        for buzz in SRFeelBuzz.allCases {
            let ms = buzz.milliseconds, p = buzz.pattern
            XCTAssertEqual(ms.count % 2, 1, "最后一个数是震，不是停 \(buzz)"); XCTAssertEqual(p.beats.count, (ms.count + 1) / 2, "\(buzz)")
            XCTAssertLessThanOrEqual(p.length, 0.3)
            for b in p.beats { XCTAssertTrue((0...1).contains(b.intensity) && (0...1).contains(b.sharpness)) }
        }
        let edge = SRFeelBuzz.winEdge.pattern.beats   // 震 70、停 40、震 40
        XCTAssertEqual(edge.map(\.time), [0, 0.11]); XCTAssertEqual(edge.map(\.duration), [0.07, 0.04])
        let twenty = SRFeelBuzz.settleTwenty.pattern.beats
        XCTAssertEqual(twenty.map(\.time), [0, 0.08, 0.16]); XCTAssertEqual(twenty.map(\.duration), [0.04, 0.04, 0.09])
        XCTAssertGreaterThan(SRFeelBuzz.winEdge.pattern.weight, SRFeelBuzz.winPlain.pattern.weight, "险胜比平常赢重")
        var g = SRFeelGate()
        XCTAssertTrue(g.allow(.settleTwenty, at: 1, enabled: true)); XCTAssertFalse(g.allow(.step, at: 1.1, enabled: true), "二十那三下没震完，格子不插进来"); XCTAssertTrue(g.allow(.step, at: 1.3, enabled: true))
        XCTAssertFalse(g.allow(.winTwenty, at: 9, enabled: false))
    }

    func testGate() {
        var g = SRFeelGate()
        for n in DGFeel.allCases { XCTAssertFalse(g.allow(n, at: 1, enabled: false)) }
        var n = 0
        for i in 0..<100 where g.allow(.dieBounce, at: 2 + Double(i) * 0.01, enabled: true) { n += 1 }
        XCTAssertTrue((15...21).contains(n), "一秒一百下磕碰只剩 \(n) 下")
        XCTAssertTrue(g.allow(.heartLost, at: 4, enabled: true)); XCTAssertFalse(g.allow(.dieBounce, at: 4.05, enabled: true), "轻的不插进来")
        XCTAssertTrue(g.allow(.crit, at: 4.05, enabled: true)); XCTAssertTrue(g.allow(.dieBounce, at: 5, enabled: true)); XCTAssertTrue(g.allow(.dieSettle, at: 5.01, enabled: true), "落定不会被磕碰挤掉")
    }

    func testShapes() {
        for s in DGStat.allCases {
            let f = SRFeelShape.make(s)
            XCTAssertEqual(f.line.count, 121); XCTAssertEqual(f.grains.count, 240)
            XCTAssertEqual(f.line[0].x, f.line[120].x, accuracy: 1e-6); XCTAssertEqual(f.line[0].y, f.line[120].y, accuracy: 1e-6)
            for p in f.line { XCTAssertTrue(abs(p.x) < 10 && abs(p.y) < 11, "\(s) \(p)") }
            for g in f.grains { XCTAssertTrue(SRFeelShape.contains(f.line, SRFeelPoint(x: g.x, y: g.y))) }
        }
        let heart = SRFeelShape.make(.hp).line   // 左右一样宽，尖在下面
        XCTAssertEqual(heart.map(\.x).min()!, -heart.map(\.x).max()!, accuracy: 0.2); XCTAssertEqual(heart.map(\.y).max()!, 20.5 - 13.4, accuracy: 0.05)
    }

    /// 掷出 20 的二十道光还在：0.9 秒，减弱动态不画。
    func testNova() {
        for look in DGLook.allCases {
            let scene = SRFeelScene(look: look, center: SRFeelPoint(x: 195, y: 400))
            XCTAssertEqual(scene.duration, 0.9); XCTAssertEqual(scene.marks(at: 0.3).count, look == .stardust ? 100 : 20); XCTAssertEqual(scene.marks(at: 0.9), []); XCTAssertEqual(scene.marks(at: -1), [])
            XCTAssertTrue(scene.marks(at: 0.5).allSatisfy { (0...1).contains($0.alpha) })
            XCTAssertEqual(SRFeelScene(look: look, center: SRFeelPoint(x: 0, y: 0), reduced: true).marks(at: 0), [])
        }
        XCTAssertEqual(SRFeelEase.out(0.5), 0.6846, accuracy: 0.0005); XCTAssertEqual(SRFeelEase.out(-1), 0); XCTAssertEqual(SRFeelEase.out(2), 1); XCTAssertEqual(SRFeelEase.out(.nan), 0)
    }
}

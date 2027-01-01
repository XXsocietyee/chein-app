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

    /// 和 vectors/Feel.json 同一批数：浏览器里跑 feel.js 记下来的。
    func testMaterialsMatchTheWeb() {
        func strokes(_ look: DGLook, _ t: Double) -> [(points: [SRFeelPoint], width: Double, paint: SRFeelMark.Paint)] {
            var out: [(points: [SRFeelPoint], width: Double, paint: SRFeelMark.Paint)] = []
            for m in SRFeelScene.material(look, .hp, t: t, at: SRFeelScene.center) { if case .stroke(let l, let w) = m.shape { out.append((points: l, width: w, paint: m.paint)) } }
            return out
        }
        func near(_ p: SRFeelPoint, _ x: Double, _ y: Double, _ off: Double, _ name: String) { XCTAssertEqual(p.x, x, accuracy: off, name); XCTAssertEqual(p.y, y, accuracy: off, name) }
        let line = strokes(.survival, 0.45)[0]
        XCTAssertEqual(line.width, 2.432, accuracy: 0.001); near(line.points[0], 4.6, 142.71, 0.05, "心跳线左头"); near(line.points[60], 195.7, 115.7244, 1, "心跳线正中"); near(line.points[120], 386.8, 142.71, 0.05, "心跳线右头")
        let tube = strokes(.cyber, 0.55)
        XCTAssertEqual(tube.count, 3, "灭了以后只剩三截空管"); XCTAssertTrue(tube.allSatisfy { $0.paint == .tube })
        near(tube[0].points[0], 229.3231, 193.9506, 0.5, "第一截"); near(tube[1].points[0], 197.5457, 133.0574, 0.5, "第二截")
        XCTAssertEqual(SRFeelScene.material(.paper, .hp, t: 0.45, at: SRFeelScene.center).map(\.paint), [.back, .back], "这一刻两半都翻到背面")
        XCTAssertEqual(DGLook.allCases.map(SRFeelScene.breaking), [1.15, 1.5, 1.5, 1.4])
        XCTAssertEqual(SRFeelEase.out(0.5), 0.6846, accuracy: 0.0005); XCTAssertEqual(SRFeelEase.out(-1), 0); XCTAssertEqual(SRFeelEase.out(2), 1); XCTAssertEqual(SRFeelEase.out(.nan), 0)
    }

    func testStripComesInAndPops() {
        var s = SRFeelStrip()
        let gain = SRFeelScene(kind: .gain(.luck, from: 2, to: 3), look: .paper, slot: SRFeelPoint(x: 0, y: 0)), at = gain.duration
        s.show(gain, now: 0)
        XCTAssertEqual(s.entrance(now: 0), 0); XCTAssertEqual(s.entrance(now: 0.2), 1); XCTAssertEqual(s.popScale(now: at - 0.01), 1)
        XCTAssertEqual(s.popScale(now: at), 1.7, accuracy: 0.001); XCTAssertLessThan(s.popScale(now: at + 0.17), 1); XCTAssertEqual(s.popScale(now: at + 0.34), 1)
        s.show(SRFeelScene(kind: .gain(.luck, from: 2, to: 3), look: .paper, slot: SRFeelPoint(x: 0, y: 0), reduced: true), now: 5)
        XCTAssertEqual(s.entrance(now: 5), 1, "减弱动态直接站好"); XCTAssertEqual(s.popScale(now: 5), 1)
        XCTAssertEqual(SRFeelScene(kind: .lose(from: 3, to: 2), look: .paper, slot: SRFeelPoint(x: 0, y: 0)).breaksAt!, 0.59, accuracy: 1e-9)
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

    private func points(_ m: [SRFeelMark]) -> [SRFeelPoint] { m.filter { $0.alpha > 0.01 }.flatMap { m -> [SRFeelPoint] in switch m.shape { case .dot(let p, _), .square(let p, _): [p]; case .fill(let l), .stroke(let l, _): l } } }

    func testScenes() {
        let slot = SRFeelPoint(x: 180, y: 70)
        for look in DGLook.allCases { for stat in DGStat.allCases {
            let gain = SRFeelScene(kind: .gain(stat, from: 1, to: 2), look: look, slot: slot), lose = SRFeelScene(kind: .lose(from: 3, to: 2), look: look, slot: slot)
            for scene in [gain, lose, SRFeelScene(kind: .critical(at: SRFeelPoint(x: 195, y: 400)), look: look, slot: slot)] {
                XCTAssertLessThan(scene.duration, 2.2)
                for i in 0...240 {
                    let m = scene.marks(at: Double(i) / 240 * scene.duration)
                    XCTAssertLessThanOrEqual(m.count, 256)
                    for k in m { XCTAssertTrue((-1e-9...1.0001).contains(k.alpha), "\(look) \(k.alpha)"); XCTAssertTrue(k.shape.isFinite) }
                }
                XCTAssertEqual(scene.marks(at: scene.duration), []); XCTAssertEqual(scene.marks(at: -1), [])
            }
            // 倒着放：拼好的那一刻和完整的一样，刚开始时几乎什么都没有。
            let whole = points(SRFeelScene.material(look, stat, t: 0, at: SRFeelScene.center)), box = SRFeelShape.make(stat).line
            XCTAssertFalse(whole.isEmpty)
            for p in whole { XCTAssertTrue(p.x >= 230 + box.map(\.x).min()! * 5 - 1 && p.x <= 230 + box.map(\.x).max()! * 5 + 1 && p.y >= 142 + box.map(\.y).min()! * 5 - 1 && p.y <= 142 + box.map(\.y).max()! * 5 + 1, "\(look) \(stat) \(p)") }
            for p in points(SRFeelScene.material(look, stat, t: 1, at: SRFeelScene.center)) { XCTAssertGreaterThan(p.y, 142 + 200, "\(look) 该掉出去或者淡掉了") }
        } }
        XCTAssertEqual(SRFeelScene(kind: .lose(from: 2, to: 1), look: .paper, slot: slot, reduced: true).duration, 0)
        XCTAssertEqual(SRFeelScene(kind: .gain(.luck, from: 5, to: 5), look: .paper, slot: slot).duration, 0, "满了不假装加")
    }

    func testStrip() {
        let slot = SRFeelPoint(x: 0, y: 0)
        var s = SRFeelStrip(); XCTAssertEqual(s.opacity(now: 0), 0)
        let two = SRFeelScene(kind: .lose(from: 3, to: 2), look: .stardust, slot: slot)
        s.show(two, now: 0); XCTAssertEqual(s.opacity(now: 0.2), 1); XCTAssertEqual(s.filled, 3); _ = s.opacity(now: 0.4); XCTAssertEqual(s.filled, 2); XCTAssertEqual(s.spoken, "生命还剩 2")
        XCTAssertEqual(s.opacity(now: two.duration + 0.8), 1); XCTAssertEqual(s.opacity(now: two.duration + 1.3), 0)
        s.show(SRFeelScene(kind: .lose(from: 2, to: 1), look: .stardust, slot: slot), now: 10)
        XCTAssertEqual(s.opacity(now: 90), 1); XCTAssertTrue(s.isLast, "只剩一颗一直留着")
        s.finished(now: 100); XCTAssertEqual(s.opacity(now: 100.1), 1); XCTAssertFalse(s.isLast); XCTAssertEqual(s.opacity(now: 100.6), 0)
        s.show(SRFeelScene(kind: .gain(.luck, from: 2, to: 3), look: .cyber, slot: slot), now: 200); XCTAssertEqual(s.spoken, "幸运 3"); XCTAssertEqual(s.slot, 2); XCTAssertEqual(s.opacity(now: 204), 0)
    }
}
private extension SRFeelMark.Shape { var isFinite: Bool { let l: [SRFeelPoint] = switch self { case .dot(let p, let r), .square(let p, let r): r > 0 ? [p] : []; case .fill(let l), .stroke(let l, _): l }; return !l.isEmpty && l.allSatisfy { $0.x.isFinite && $0.y.isFinite } } }

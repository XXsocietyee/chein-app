import XCTest
import SRCore
import SRSkins
@testable import SRStory

/// 纪念卡的纯逻辑。对照数据在 CardReference.swift，由 node 跑原型原函数生成。
final class StoryCardTests: XCTestCase {
    private struct Reference: Decodable {
        struct Place: Decodable { let r: [[Int]], p: [[Double]], m: Int }
        struct Fit: Decodable { let t: String, W: Double, H: Double, hi: Double, lo: Double, f: Double, seg: [Int], l: [[Int]] }
        struct Split: Decodable { let text: String, parts: [String]
            init(from d: Decoder) throws { var c = try d.unkeyedContainer(); text = try c.decode(String.self); parts = try c.decode([String].self) } }
        struct Tint: Decodable { let look: String, pal: String, ok: Bool, mark: String, edge: String
            init(from d: Decoder) throws { var c = try d.unkeyedContainer(); look = try c.decode(String.self); pal = try c.decode(String.self)
                ok = try c.decode(Bool.self); mark = try c.decode(String.self); edge = try c.decode(String.self) } }
        let places: [Place], fits: [Fit], splits: [Split], tints: [Tint]
    }
    private static let ref = try! JSONDecoder().decode(Reference.self, from: Data(CardReference.json.utf8))
    private func roll(_ v: Int, _ need: Int) -> DieResult { DieResult(shown: v, need: need, ok: v >= need, lucky: false) }
    private func ending(_ text: String...) -> StoryEnding {
        StoryEnding(id: "e", name: "结局 · 她自己来拿", blocks: text.enumerated().map { StoryBlock(id: "\($0)", kind: .text($1)) }, perfect: true)
    }

    // MARK: 骰子

    func testPlaceMatchesPrototypeToTheLastBit() {
        XCTAssertGreaterThan(Self.ref.places.count, 400)
        for c in Self.ref.places {
            let got = StoryCardDice.place(c.r.map { roll($0[0], $0[1]) })
            XCTAssertEqual(got.map { [$0.x, $0.y, $0.turn] }, c.p, "\(c.r)")
            XCTAssertEqual(got.firstIndex { $0.top } ?? -1, c.m, "\(c.r)")
            XCTAssertLessThanOrEqual(got.filter(\.top).count, 1)
        }
    }
    func testZeroToThreeDiceAndNoInvention() {
        XCTAssertEqual(StoryCardDice.place([]), [])
        XCTAssertEqual(StoryCardDice.rolls(of: StoryRunSnapshot(vitals: nil)), [])
        let a = roll(12, 11), c = roll(21, 22)
        XCTAssertEqual(StoryCardDice.rolls(of: StoryRunSnapshot(vitals: nil, start: a, end: c)), [a, c])
        XCTAssertEqual(StoryCardDice.place([a, c]).map(\.roll), [a, c])
    }
    func testSameNumbers() {
        let d = StoryCardDice.place([roll(16, 11), roll(16, 16), roll(16, 22)])
        XCTAssertEqual(d.map(\.top), [false, true, false])
        XCTAssertEqual(Set(d.map(\.x)).count, 3)
        XCTAssertEqual(StoryCardDice.nearest([roll(10, 11), roll(17, 16)]), 0, "一样近取先掷的")
    }
    func testDiceStayOnTheRowAndHugeNumbersDoNotCrash() {
        for v in [0, 7, 99, 100, Int.max, Int.min, -3] {
            for d in StoryCardDice.place([roll(v, 11), roll(v, 16), roll(v, 22)]) {
                XCTAssertTrue((44...240).contains(d.x) && (34...48).contains(d.y) && abs(d.turn) <= 24)
            }
        }
    }
    private func hex(_ c: RGBA) -> String { "#" + [c.r, c.g, c.b].map { String(format: "%02x", Int(($0 * 255).rounded())) }.joined() }
    private func contrast(_ a: RGBA, _ b: RGBA) -> Double {
        func light(_ c: RGBA) -> Double { zip([c.r, c.g, c.b], [0.2126, 0.7152, 0.0722]).reduce(0) { $0 + ($1.0 <= 0.04 ? $1.0 / 12.92 : pow(($1.0 + 0.055) / 1.055, 2.4)) * $1.1 } }
        return (max(light(a), light(b)) + 0.05) / (min(light(a), light(b)) + 0.05)
    }
    func testTintsMatchPrototype() {
        XCTAssertEqual(Self.ref.tints.count, 40)
        for t in Self.ref.tints {
            let got = StoryCardTint(look: Look(rawValue: t.look)!, pal: Palette(rawValue: t.pal)!, ok: t.ok, lucky: false)
            XCTAssertEqual(hex(got.edge), t.edge, "\(t.look) \(t.pal) \(t.ok)")
        }
        for look in Look.allCases { for pal in Palette.allCases { for (ok, lucky) in [(true, false), (false, false), (true, true)] {
            let t = StoryCardTint(look: look, pal: pal, ok: ok, lucky: lucky)
            XCTAssertGreaterThan(contrast(t.number, t.inner), 4.5, "数字看得清 \(look) \(pal) \(ok) \(lucky)")
        } } }
    }

    // MARK: 字

    func testFitAndWrapMatchPrototype() {
        for c in Self.ref.fits {
            let got = StoryCardWords.fit(c.t, width: c.W, height: c.H, max: c.hi, min: c.lo, wordStarts: Set(c.seg))
            let a = Array(c.t)
            XCTAssertEqual(got.size, c.f, c.t)
            XCTAssertEqual(got.lines, c.l.map { String(a[$0[0]..<$0[1]]) }, c.t)
        }
    }
    func testSizeEdges() {
        func size(_ n: Int) -> StoryCardLines { StoryCardWords.fit(String(repeating: "字", count: n), width: 254, height: 122, max: 46, min: 18) }
        XCTAssertEqual(size(1).size, 46)
        XCTAssertEqual(size(5).size, 46)
        XCTAssertEqual(size(56).size, 18); XCTAssertEqual(size(56).scale, 1); XCTAssertEqual(size(56).lines.count, 4)
        let over = size(57)
        XCTAssertEqual(over.size, 18); XCTAssertLessThan(over.scale, 1)
        var last = 47.0
        for n in 1...60 { XCTAssertLessThanOrEqual(size(n).size, last); last = size(n).size }
    }
    func testLongestLineIsWholeAndInside() {
        let text = String(repeating: "把门留着，等她自己来拿。", count: 20)
        let l = StoryCardWords.front(.said(StorySaid(text: text)), dice: true)
        XCTAssertEqual(l.lines.joined(), text)
        XCTAssertLessThanOrEqual(l.height * l.scale, 122.0001)
    }
    func testNoDiceGivesTheSentenceMoreRoom() {
        let h = StoryCardWords.Hero.said(StorySaid(text: "我想在天亮以前把这一屋子的东西擦干净"))
        XCTAssertGreaterThan(StoryCardWords.front(h, dice: false).size, StoryCardWords.front(h, dice: true).size)
    }
    func testOwnLineBreaksOnlyWhenSizeAndRoomMatch() {
        let said = StorySaid(text: "我带它回去", fontSize: 46, lines: ["我带", "它回去"])
        XCTAssertEqual(StoryCardWords.front(.said(said), dice: true).lines, ["我带它回去"], "两行 46 号高过 122，不能用")
        XCTAssertEqual(StoryCardWords.front(.said(said), dice: false).lines, ["我带", "它回去"])
        var other = said; other.fontSize = 26
        XCTAssertEqual(StoryCardWords.front(.said(other), dice: false).lines, ["我带它回去"])
        var wrong = said; wrong.lines = ["别的", "话"]
        XCTAssertEqual(StoryCardWords.front(.said(wrong), dice: false).lines, ["我带它回去"])
    }
    func testSplitMatchesPrototype() { for s in Self.ref.splits { XCTAssertEqual(StoryCardWords.split(s.text), s.parts) } }
    func testHero() {
        let e = ending("第一段。", "灯灭了。——\n\n——门还开着。")
        XCTAssertEqual(StoryCardWords.hero(said: StorySaid(text: "我带它回去"), ending: e)?.text, "我带它回去")
        XCTAssertEqual(StoryCardWords.hero(said: nil, ending: e), .ending("门还开着。"))
        XCTAssertEqual(StoryCardWords.hero(said: StorySaid(text: " \n"), ending: e), .ending("门还开着。"))
        XCTAssertNil(StoryCardWords.hero(said: nil, ending: ending()))
        let long = String(repeating: "长", count: 45)
        XCTAssertEqual(StoryCardWords.lastSentence(of: ending("短的一句。\(long)。")), "短的一句。")
        XCTAssertEqual(StoryCardWords.lastSentence(of: ending("\(long)。")), long + "。")
    }
    func testEndingName() {
        XCTAssertEqual(StoryCardWords.endingName("结局 · 她自己来拿"), "她自己来拿")
        XCTAssertEqual(StoryCardWords.endingName("结局二·留灯"), "留灯")
        XCTAssertEqual(StoryCardWords.endingName("结局之外 · 留灯"), "结局之外 · 留灯")
        XCTAssertEqual(StoryCardWords.endingName("留灯"), "留灯")
    }
    func testSpoken() {
        let rolls = [roll(12, 11), roll(20, 16)]
        let s = StoryCardWords.spokenFront(title: "最后一件失物", hero: .said(StorySaid(text: "把门留着")), ending: "她自己来拿", rolls: rolls, pet: .mian, english: false)
        XCTAssertEqual(s, "你写的：把门留着。结局：她自己来拿。掷出 12。掷出 20。最后一件失物。绵绵")
        let none = StoryCardWords.spokenFront(title: "最后一件失物", hero: nil, ending: "", rolls: [], pet: .peng, english: true)
        XCTAssertEqual(none, "最后一件失物. 阿蓬")
        XCTAssertEqual(StoryCardWords.spokenBack(title: "最后一件失物", chapters: ["一 开门"], side: nil, english: false), "最后一件失物。一 开门")
        XCTAssertEqual((0..<11).map { StoryCardWords.chapterNumber($0, english: false) }.suffix(2), ["十", "11"])
    }

    // MARK: 转动

    private func run(_ s: inout StoryCardSpin, _ seconds: Double, fps: Double = 60) { for _ in 0..<Int(seconds * fps) { s.step(1 / fps) } }

    func testEntranceEndsOnFront() {
        var s = StoryCardSpin(entering: true)
        XCTAssertEqual(s.angle, -540)
        run(&s, 2.5); XCTAssertEqual(s.angle, 0); XCTAssertTrue(s.resting()); XCTAssertFalse(s.restsOnBack)
    }
    func testTapFlipsThereAndBack() {
        var s = StoryCardSpin()
        for back in [true, false, true] {
            s.touch(x: 100, at: 0); s.drag(x: 103, at: 0.02, fx: 0.4, fy: 0.5, still: false)
            XCTAssertEqual(s.release(at: 0.05, still: false), .flipped)
            run(&s, 2.5); XCTAssertEqual(s.restsOnBack, back); XCTAssertEqual(StoryCardSpin.isBack(s.angle), back)
        }
    }
    func testDragFollowsThenSettlesOnNearestFace() {
        var s = StoryCardSpin()
        s.touch(x: 0, at: 0); s.drag(x: 50, at: 0.5, fx: 0.7, fy: 0.2, still: false)
        XCTAssertEqual(s.angle, 30, accuracy: 1e-9)
        XCTAssertEqual(s.release(at: 1, still: false), .settled); XCTAssertEqual(s.target, 0)
        s = StoryCardSpin(); s.touch(x: 0, at: 0); s.drag(x: 30, at: 0.05, fx: 0.7, fy: 0.2, still: false)
        XCTAssertEqual(s.release(at: 0.06, still: false), .flipped); XCTAssertTrue(s.restsOnBack)
        run(&s, 3); XCTAssertTrue(s.resting())
        s = StoryCardSpin(); s.touch(x: 0, at: 0); s.drag(x: 60, at: 0.05, fx: 0.7, fy: 0.2, still: false)
        XCTAssertEqual(s.release(at: 0.06, still: false), .settled, "甩得够快会整圈转回正面，和原型一样"); XCTAssertEqual(s.target, 360)
        XCTAssertEqual(s.release(at: 5, still: false), .none, "没按着时松手不算")
    }
    func testReduceMotionSwapsWithoutTurning() {
        var s = StoryCardSpin()
        s.touch(x: 0, at: 0); s.drag(x: 80, at: 0.1, fx: 1, fy: 1, still: true)
        XCTAssertEqual(s.angle, 0); XCTAssertEqual(s.release(at: 0.2, still: true), .none); XCTAssertEqual(s.angle, 0)
        s.touch(x: 0, at: 0); XCTAssertEqual(s.release(at: 0.1, still: true), .flipped)
        XCTAssertEqual(s.angle, 180); XCTAssertTrue(s.resting())
    }
    func testCancelledDragReturns() {
        var s = StoryCardSpin(); s.touch(x: 0, at: 0); s.drag(x: 100, at: 0.1, fx: 1, fy: 1, still: false); s.cancel()
        run(&s, 3); XCTAssertEqual(s.angle, 0); XCTAssertTrue(s.resting())
    }

    // MARK: 示范

    /// 返回每次示范开始的时刻。
    private func demos(_ h: inout StoryCardHint, _ seconds: Double, settled: Bool = true) -> [Double] {
        var out: [Double] = [], was = false
        for i in 1...Int(seconds * 60) { _ = h.tick(1 / 60, settled: settled); if h.playing && !was { out.append(Double(i) / 60) }; was = h.playing }
        return out
    }
    func testDemoTwiceThenQuiet() {
        var h = StoryCardHint(); let at = demos(&h, 30)
        XCTAssertEqual(at.count, 2); XCTAssertEqual(at[0], 0.6, accuracy: 0.05); XCTAssertEqual(at[1], 6.6, accuracy: 0.1); XCTAssertTrue(h.over)
    }
    func testTouchOrReduceMotionStopsDemo() {
        var h = StoryCardHint(); XCTAssertEqual(demos(&h, 3).count, 1); h.touched(); XCTAssertEqual(demos(&h, 30), [])
        var still = StoryCardHint(still: true); XCTAssertEqual(demos(&still, 30), [])
        var busy = StoryCardHint(); XCTAssertEqual(demos(&busy, 30, settled: false), [], "还没停稳不示范")
    }
    func testDemoMovesTheCardButNeverFlipsIt() {
        var h = StoryCardHint(), s = StoryCardSpin(), most = 0.0, lean = 0.0
        for _ in 0..<(60 * 12) { lean = h.tick(1 / 60, settled: s.resting(lean: lean)); s.step(1 / 60, hint: lean); most = max(most, abs(s.angle)); XCTAssertFalse(s.restsOnBack) }
        XCTAssertGreaterThan(most, 20); XCTAssertLessThan(most, 60); XCTAssertTrue(h.over); XCTAssertTrue(s.resting())
    }

    // MARK: 一屏

    func testEverythingFitsOneScreen() {
        // 屏幕宽高和上下安全区
        let phones: [(Double, Double, Double)] = [(375, 667, 20), (375, 812, 84), (390, 844, 81), (393, 852, 93), (402, 874, 96), (430, 932, 93), (440, 956, 96)]
        for (w, h, safe) in phones { for scale in [0.82, 1, 1.35, 1.65] { for heading in [4.0, 8, 13, 26] { for more in [[], [5.0], [5, 7], [12, 14]] as [[Double]] {
            let l = StoryCardLayout(width: w, height: h - safe, textScale: scale, headingUnits: heading, secondaryUnits: more), tag = "\(w)x\(h) ×\(scale) \(heading) \(more)"
            XCTAssertLessThanOrEqual(l.total, h - safe + 0.001, tag)
            XCTAssertLessThanOrEqual(300 * l.scale, w - 48 + 0.001, tag)
            XCTAssertGreaterThanOrEqual(l.button, 44, tag)
            XCTAssertLessThanOrEqual(l.top, 8, tag)
            XCTAssertGreaterThanOrEqual(l.scale, scale <= 1 ? 0.9 : 0.6, tag)
        } } } }
    }
    func testSmallScreenPairsTheSecondaryButtons() {
        XCTAssertTrue(StoryCardLayout(width: 375, height: 647, headingUnits: 13, secondaryUnits: [5, 7]).paired)
        XCTAssertFalse(StoryCardLayout(width: 440, height: 860, headingUnits: 13, secondaryUnits: [5, 7]).paired)
    }
}

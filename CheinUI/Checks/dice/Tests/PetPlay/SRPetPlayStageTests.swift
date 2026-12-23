import XCTest
@testable import L22StoryRun

final class SRPetPlayStageTests: XCTestCase {
    // MARK: 骰子

    func testCubeStopsOnTheGivenFace() {
        for from in 1...6 { for face in 1...6 {
            let d = SRPetPlayDie(sides: 6, from: from, face: face)
            let top = d.shape.max { d.turn(1.7).rotate($0.normal).y < d.turn(1.7).rotate($1.normal).y }
            XCTAssertEqual(top?.number, face)
            var last = d.turn(0)
            for i in 1...210 { let q = d.turn(Double(i) / 120); XCTAssertLessThan(2 * acos(min(1, abs(q.dot(last)))), 0.35, "\(from) \(face) \(i)"); last = q }
        } }
    }
    func testIcosahedronShowsTheGivenFaceToThePlayer() {
        for face in 1...20 {
            let d = SRPetPlayDie(sides: 20, from: 20, face: face), eye = SRDieMath.unit(DGVec3(0, 0.25, 1))
            XCTAssertEqual(SRDieGeometry.facing(d.turn(1.7), eye: eye).first, face)
        }
        XCTAssertEqual(SRPetPlayDie.ico.count, 20); XCTAssertEqual(Set(SRPetPlayDie.ico.map(\.number)), Set(1...20))
    }
    func testCubeIsARealDie() {
        for a in SRPetPlayDie.cube {
            let b = SRPetPlayDie.cube.first { SRDieMath.dot($0.normal, a.normal) < -0.9 }
            XCTAssertEqual(a.number + (b?.number ?? 0), 7)
            // 四个角从外面看是逆时针。
            let n = SRDieMath.cross(SRDieMath.sub(a.corners[1], a.corners[0]), SRDieMath.sub(a.corners[2], a.corners[1]))
            XCTAssertGreaterThan(SRDieMath.dot(n, a.normal), 0)
        }
    }
    func testDropNeverGoesUnderground() {
        XCTAssertEqual(SRPetPlayDie.drop(0), 15); XCTAssertEqual(SRPetPlayDie.drop(3.5), 0)
        for i in 0..<240 { XCTAssertGreaterThanOrEqual(SRPetPlayDie.drop(Double(i) / 60), 0) }
    }

    // MARK: 输赢冒出来的

    private func play(_ game: SRPetModeGame, thing: String = "mailbox", seed: UInt64 = 3, seconds: Double = 60, _ act: (inout any SRPetModeRound, Double) -> Void) throws -> (effects: [SRPetPlayEffect], win: Bool?) {
        let stop = SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: true, object: thing, part: nil, game: game.rawValue), count: 7)
        var r = try XCTUnwrap(SRPetModeRounds.make(stop, camera: DGCamera(width: 393, height: 852), level: 0, seed: seed)), out: [SRPetPlayEffect] = [], at = r.start
        r.base.pet = r.start; r.begin()
        for i in 0..<Int(seconds * 60) {
            let old = r
            act(&r, Double(i) / 60); r.base.pet = at; r.step(1 / 60.0)
            out += SRPetPlayEffect.between(old, r)
            for s in r.base.drain() {
                switch s { case .walk(let to, _): at = to; case .put(let to): at = to; case .end(let win): return (out, win); default: break }
            }
        }
        return (out, nil)
    }
    func testEveryHitShakesOnce() throws {
        var next = 0.0
        let strike = try play(.strike) { r, t in if t > next { next = t + 1.3; r.assist() } }
        XCTAssertEqual(strike.win, true); XCTAssertEqual(strike.effects.filter { $0 == .shock }.count, 3)
        next = 0
        let toss = try play(.toss) { r, t in if t > next { next = t + 0.3; r.assist() } }
        XCTAssertEqual(toss.win, true); XCTAssertEqual(toss.effects.filter { $0 == .bump }.count, 4)
        next = 0
        let fit = try play(.fit) { r, t in if t > next { next = t + 0.3; r.assist() } }
        XCTAssertEqual(fit.effects.filter { $0 == .shock }.count, 3)
        let d20 = try play(.d20) { r, t in if t > 1 { r.press() } }
        XCTAssertEqual(d20.effects.filter { $0 == .shock }.count, 1)
        XCTAssertEqual(d20.effects.count, 4)   // 一震，加上落地磕三下
    }
    func testWaterSplashes() throws {
        for seed in 1...6 {
            let out = try play(.catch, seed: UInt64(seed)) { _, _ in }
            for e in out.effects { guard case .puff(_, let height, let count, let dust) = e else { return XCTFail() }; XCTAssertEqual(dust, .water); XCTAssertEqual(count, height > 1 ? 4 : 2) }
        }
    }
    func testPuffsFade() {
        var random = DGRandom(seed: 4)
        var all = SRPetPlayPuff.make(.puff(DGGround(distance: 20, x: 0), height: 0.3, count: 3, dust: .ground), using: &random)
        XCTAssertEqual(all.count, 3)
        for i in all.indices { for _ in 0..<40 { all[i].step(1 / 60.0); XCTAssertGreaterThanOrEqual(all[i].height, 0.2) } }
        XCTAssertTrue(all.allSatisfy(\.isOver)); XCTAssertTrue(SRPetPlayPuff.make(.shock, using: &random).isEmpty)
    }

    // MARK: 大字、长短条、盖章

    func testWordsStandAndFall() {
        var w = SRPetPlayWords()
        let item = SRPetModeItem(.word("5"), DGGround(distance: 30, x: 0), scale: 9)
        for _ in 0..<60 { w.sync([item], push: -5); w.step(1 / 60.0, still: false) }
        XCTAssertEqual(w.all.count, 1); XCTAssertGreaterThan(w.all[0].tall, 0.98)
        w.sync([], push: -5); for _ in 0..<45 { w.step(1 / 60.0, still: false) }
        XCTAssertTrue(w.all.isEmpty)
        w.sync([item], push: -5); w.step(1 / 60.0, still: true); XCTAssertEqual(w.all[0].tall, 1)
        w.sync([], push: -5); w.step(1 / 60.0, still: true); XCTAssertTrue(w.all.isEmpty)
    }
    func testDashesSwellWhenLit() {
        var d = SRPetPlayDashes()
        d.step(1 / 60.0, glow: [0, 0]); XCTAssertEqual(d.size, [1, 1])
        d.step(1 / 60.0, glow: [0.5, 0]); XCTAssertEqual(d.size[0], 1.35)
        for _ in 0..<90 { d.step(1 / 60.0, glow: [0.5, 0]) }
        XCTAssertEqual(d.size[0], 1, accuracy: 0.01); d.step(1 / 60.0, glow: [0, 0, 0]); XCTAssertEqual(d.size.count, 3)
    }
    func testStampTiming() {
        XCTAssertEqual(SRPetPlayStamp.hit, 0.85); XCTAssertFalse(SRPetPlayStamp.pose(0.84).isMarked); XCTAssertTrue(SRPetPlayStamp.pose(0.85).isMarked)
        XCTAssertEqual(SRPetPlayStamp.pose(0).distance, 12, accuracy: 1e-9); XCTAssertEqual(SRPetPlayStamp.pose(0.55).scale, 2.3, accuracy: 1e-9)
        for (w, h) in [(375.0, 667.0), (393, 852), (402, 874), (440, 956)] {
            let c = DGCamera(width: w, height: h), fit = SRPetPlayStamp.fit(width: 1.95, camera: c), s = SRPetPlayStamp.pose(0.55)
            XCTAssertLessThanOrEqual(c.scale(at: s.distance) * s.scale * 1.95 * fit, w - 39)
        }
    }

    // MARK: 问、连着玩

    private let person = SRPetPlayPerson(name: "套娃", way: .ask, facts: [
        SRPetPlayFact(id: "a", ask: "甲？", say: "甲。", back: [SRPetPlayReply(text: "嗯", say: "好。", flag: "f")]), SRPetPlayFact(id: "b", ask: "乙？", say: "乙。"),
        SRPetPlayFact(id: "c", ask: "丙？", say: "丙。", need: "f"), SRPetPlayFact(id: "d", ask: nil, say: "丁。", need: "key")
    ], things: [SRPetPlayThingShown(id: "key", name: "钥匙", part: "key"), SRPetPlayThingShown(id: "x", name: "围巾", part: nil)], roads: [SRPetPlayRoad(need: "d", text: "后门")])
    func testAskingAllTheWay() {
        var a = SRPetPlayAsk(person)
        XCTAssertEqual(a.begin(), "想问什么就问。"); XCTAssertEqual(a.questions.map(\.id), ["a", "b"]); XCTAssertNil(a.ask("c"))
        XCTAssertEqual(a.ask("a"), 0.45); XCTAssertNil(a.ask("b")); XCTAssertEqual(a.answer()?.say, "甲。"); XCTAssertNil(a.answer())
        XCTAssertNil(a.ask("b")); XCTAssertFalse(a.finish()); XCTAssertEqual(a.reply(0), 0.42); XCTAssertEqual(a.answer()?.say, "好。")
        XCTAssertEqual(a.questions.map(\.id), ["b", "c"])
        _ = a.ask("b"); XCTAssertNil(a.answer()?.nag); _ = a.ask("c"); XCTAssertEqual(a.answer()?.nag, SRPetPlayWay.ask.more)
        XCTAssertTrue(a.canFinish); _ = a.show("x"); XCTAssertEqual(a.answer()?.say, SRPetPlayWay.ask.none)
        _ = a.show("key"); let said = a.answer(); XCTAssertEqual(said?.say, "丁。"); XCTAssertEqual(said?.roads, ["后门"])
        _ = a.show("key"); XCTAssertEqual(a.answer()?.isNew, false)
        XCTAssertTrue(a.finish()); XCTAssertFalse(a.finish())
    }
    func testAskStageFitsEveryScreen() {
        for (w, h) in [(375.0, 667.0), (393, 852), (402, 874), (440, 956)] { for thing in SRPetModeThing.allCases {
            let c = DGCamera(width: w, height: h), s = SRPetPlayAsk.stage(c, thing: thing.size), p = c.project(s.prop), half = thing.size.width * s.scale * p.scale / 2
            XCTAssertLessThanOrEqual(p.x + half, w + 1, thing.rawValue); XCTAssertGreaterThanOrEqual(p.x - half, 0); XCTAssertGreaterThan(p.y - thing.size.height * s.scale * p.scale, 60)
        } }
    }
    func testChain() {
        var c = SRPetPlayChain(count: 2)
        XCTAssertTrue(c.solved()); XCTAssertFalse(c.solved()); c.next(); c.next(); XCTAssertEqual(c.at, 1)
        XCTAssertFalse(c.solved()); XCTAssertTrue(c.isOver); XCTAssertTrue(SRPetPlayChain(count: 0).isOver)
    }
}

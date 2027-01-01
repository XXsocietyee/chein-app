import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

private struct SpellBars: QZSpellInk {
    /// 每个字都画成一个十字，大小跟格子走。
    func ink(_ char: String, width: Int, height: Int, stretch: Bool) -> [Float] {
        var a = [Float](repeating: 0, count: width * height)
        for y in 0..<height { for x in 0..<width {
            let across = abs(y - height / 2) < height / 14 && x > width / 6 && x < width * 5 / 6, down = abs(x - width / 2) < width / 14 && y > height / 6 && y < height * 5 / 6
            if across || down { a[y * width + x] = 1 }
        } }
        return a
    }
}

final class SpellDeskTests: XCTestCase {
    private struct Cases: Decodable {
        struct Tube: Decodable { var char: String, bars: [[Int]], sum: Double, on: Int, at: [[Double]] }
        struct Ink: Decodable { var look: Look, ground: String, plate: String }
        struct Pet: Decodable { var ok: [String], ok2: [String], bad: [String], wait: [Double] }
        var grain: [[Int]], side: Int, tube: [Tube], fit: [[Double]], blur: [Double], ink: [Ink], pet: Pet
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(SpellCases.json.utf8)) }
    private func rgba(_ s: String) -> RGBA { RGBA(UInt32(s.dropFirst(), radix: 16) ?? 0) }

    // MARK: 和原型同一份考题

    func testGrainMatchesPrototype() throws {
        let g = QZSpellGrain.shared
        for c in try cases().grain {
            let i = c[1] * 512 + c[0]
            XCTAssertEqual(Double(g.cloud[i] * 255), Double(c[2]) + 0.5, accuracy: 0.51); XCTAssertEqual(Double(g.speck[i] * 255), Double(c[3]) + 0.5, accuracy: 0.51)
        }
    }
    func testTubeMatchesPrototype() throws {
        let all = try cases()
        for t in all.tube {
            var a = [Float](repeating: 0, count: all.side * all.side)
            for b in t.bars { for y in b[1]..<b[1] + b[3] { for x in b[0]..<b[0] + b[2] { a[y * all.side + x] = 1 } } }
            let o = QZSpellTubes.tube(a, width: all.side, height: all.side)
            XCTAssertEqual(o.reduce(0.0) { $0 + Double($1) }, t.sum, accuracy: 0.5, t.char); XCTAssertEqual(o.filter { $0 > 0.12 }.count, t.on, t.char)
            for p in t.at { XCTAssertEqual(Double(o[Int(p[1]) * all.side + Int(p[0])]), p[2], accuracy: 0.001, t.char) }
        }
    }
    func testFitBlurInkAndPetMatchPrototype() throws {
        let all = try cases()
        for f in all.fit {
            XCTAssertEqual(QZSpellFit.scale(inkWidth: f[0], inkHeight: f[1], width: f[2], height: f[3], stretch: false).x, f[4], accuracy: 0.0001)
            let s = QZSpellFit.scale(inkWidth: f[0], inkHeight: f[1], width: f[2], height: f[3], stretch: true)
            XCTAssertEqual(s.x, f[5], accuracy: 0.0001); XCTAssertEqual(s.y, f[6], accuracy: 0.0001)
        }
        var one = [Float](repeating: 0, count: 15 * 9); one[4 * 15 + 2] = 1
        for (a, b) in zip(QZSpellPlate.blur(one, 15, 9, radius: 2, times: 2), all.blur) { XCTAssertEqual(Double(a), b, accuracy: 0.0002) }
        for c in all.ink {
            var skin = Skin.of(c.look, .standard); skin.ground = rgba(c.ground)
            skin.isLight = skin.ground.r * 0.3 + skin.ground.g * 0.59 + skin.ground.b * 0.11 > 0.5
            let got = QZSpellTint(skin).plate, want = rgba(c.plate)
            XCTAssertEqual(got.r, want.r, accuracy: 0.003); XCTAssertEqual(got.g, want.g, accuracy: 0.003); XCTAssertEqual(got.b, want.b, accuracy: 0.003)
        }
        XCTAssertEqual(QZSpellPet.cue, QZPetCue(right: all.pet.ok, rightAfterMiss: all.pet.ok2, wrong: all.pet.bad, waitRight: all.pet.wait[0], waitWrong: all.pet.wait[1]))
    }

    // MARK: 和外壳走一整轮

    private func desk(_ look: Look, reduced: Bool = false, question: QZQuestion = QZSamples.short(.spell)) throws -> QZSpellDesk { try XCTUnwrap(QZSpellDesk(question: question, context: QZContext(look: look, reduced: reduced))) }
    @discardableResult private func run(_ d: inout QZSpellDesk, _ seconds: Double) -> [QZEvent] { var e: [QZEvent] = []; for _ in 0..<Int(seconds * 60) { e += d.tick(1 / 60) }; return e }
    /// 一直走到交出去那一刻就停：再走下去，外壳没接，匾会自己松开。
    private func asked(_ d: inout QZSpellDesk) -> [QZPayload] { for _ in 0..<300 { let p = payloads(d.tick(1 / 60)); if !p.isEmpty { return p } }; return [] }
    private func payloads(_ e: [QZEvent]) -> [QZPayload] { e.compactMap { if case let .submit(p) = $0 { p } else { nil } } }
    private func session(_ q: QZQuestion = QZSamples.short(.spell)) -> QZSession { var s = QZSession(question: q); s.entered(); return s }

    func testWholeRoundWithTheSession() throws {
        for look in Look.allCases { for reduced in [false, true] {
            let tag = "\(look) \(reduced)"
            var d = try desk(look, reduced: reduced), s = session(), plate = QZSpellPlate(layout: d.layout, look: look)
            d.rewire(plate.write(d.letters, SpellBars()), plate: plate)
            run(&d, 2.5)
            // 选、撤、再选
            XCTAssertEqual(d.choose(tile: 1, phase: s.phase), [.feel(.drop)], tag); XCTAssertEqual(d.choose(tile: 1, phase: s.phase), [.feel(.tick)], tag); XCTAssertTrue(d.placed.isEmpty, tag)
            _ = d.choose(tile: 1, phase: s.phase); d.rewire(plate.write(d.letters, SpellBars()), plate: plate); XCTAssertEqual(plate.letters, d.letters)
            _ = d.rubAll(phase: s.phase)
            let first = asked(&d); XCTAssertEqual(first, [.slots([2: "奖"])], tag)
            // 没送到，重交同一份
            let r1 = try XCTUnwrap(s.submit(first[0], now: 0, id: "一"), tag); XCTAssertEqual(d.sync(phase: s.phase, refusals: 0), []); run(&d, 0.6); XCTAssertGreaterThan(d.pulse, 0, tag)
            s.offline(r1.id); _ = d.sync(phase: s.phase, refusals: 0); XCTAssertTrue(d.isUnsent, tag); XCTAssertEqual(d.placed, [2: "奖"], tag)
            XCTAssertEqual(s.resend(), r1); _ = d.sync(phase: s.phase, refusals: 0); XCTAssertFalse(d.isUnsent, tag)
            // 错：字留着，错开的是那一格
            s.receive(QZVerdict(.wrong, wrongIDs: ["2"]), for: r1.id, now: 0); XCTAssertEqual(d.sync(phase: s.phase, refusals: 0), [.feel(.wrong)], tag); run(&d, 1.2)
            XCTAssertEqual(d.placed, [2: "奖"], tag); if look != .cyber { XCTAssertEqual(d.bad(2), 1, accuracy: 0.05, tag) } else { XCTAssertEqual(d.bad(2), 0) }
            // 再来：一动手就告诉外壳
            let again = d.choose(tile: 0, cell: 2, phase: s.phase); XCTAssertEqual(again.first, .touched, tag); s.touched(); _ = d.sync(phase: s.phase, refusals: 0)
            _ = d.rubAll(phase: s.phase); let second = asked(&d); XCTAssertEqual(second, [.slots([2: "将"])], tag)
            let r2 = try XCTUnwrap(s.submit(second[0], now: 1, id: "二"), tag); _ = d.sync(phase: s.phase, refusals: 0)
            s.receive(QZVerdict(.right), for: r2.id, now: 1); XCTAssertEqual(d.sync(phase: s.phase, refusals: 0), [.feel(.right)], tag)
            XCTAssertEqual(run(&d, 3).filter { $0 == .settled }.count, 1, tag); XCTAssertEqual(d.board.heal, 1)
        } }
    }
    func testWaitingLooksTheSameForEveryAnswer() throws {
        // 等回执时画面只跟放了哪块字有关，别处一样：不同的字，匾的数全一样
        var seen: [[Float]] = []
        for tile in 0..<4 {
            var d = try desk(.paper); let plate = QZSpellPlate(layout: d.layout, look: .paper)
            run(&d, 2.5); _ = d.choose(tile: tile, phase: .playing); _ = d.rubAll(phase: .playing); XCTAssertEqual(asked(&d).count, 1); _ = d.sync(phase: .sending, refusals: 0); run(&d, 1)
            seen.append(plate.uniforms(d, isLight: true))
        }
        for u in seen { XCTAssertEqual(u, seen[0]) }
    }
    func testRefusedAndNeverAccepted() throws {
        var d = try desk(.survival); run(&d, 2.5); _ = d.choose(tile: 0, phase: .playing); _ = d.rubAll(phase: .playing); XCTAssertEqual(asked(&d).count, 1)
        run(&d, 1); XCTAssertFalse(d.board.isWaiting, "外壳没接，自己松开"); XCTAssertEqual(d.placed, [2: "将"])
        _ = d.rubAll(phase: .playing); XCTAssertEqual(asked(&d).count, 1); _ = d.sync(phase: .sending, refusals: 0); _ = d.sync(phase: .playing, refusals: 1); XCTAssertFalse(d.board.isWaiting)
    }
    func testReopenedWhenAlreadyRight() throws {
        var q = QZSamples.short(.spell); q.confirmed = .slots([2: "将"])
        var d = try desk(.cyber, question: q); XCTAssertEqual(d.letters, ["振", "威", "将", "军", "第"]); XCTAssertEqual(d.sync(phase: .right(QZVerdict(.right)), refusals: 0), [.settled]); XCTAssertEqual(d.sync(phase: .right(QZVerdict(.right)), refusals: 0), [])
    }
    func testKeepsWordsWhenLaidOutAgain() throws {
        let d = try XCTUnwrap(QZSpellDesk(question: QZSamples.short(.spell), context: QZContext(look: .paper, top: 190), letters: [2: "酱"])); XCTAssertEqual(d.placed, [2: "酱"]); XCTAssertFalse(d.isUntouched)
    }

    // MARK: 灯管

    func testWrongTurnsOffOnlyTheNamedCells() throws {
        var q = QZSamples.short(.spell); q.body = .spell(slots: (0..<3).map { QZSlot(index: $0, kind: .blank) }, pool: ["甲", "乙", "丙"])
        var d = try desk(.cyber, question: q), plate = QZSpellPlate(layout: d.layout, look: .cyber); run(&d, 2.5)
        for k in 0..<3 { _ = d.choose(tile: k, phase: .playing) }
        d.rewire(plate.write(d.letters, SpellBars()), plate: plate); _ = d.rubAll(phase: .playing); XCTAssertEqual(asked(&d).count, 1)
        _ = d.sync(phase: .sending, refusals: 0); _ = d.sync(phase: .wrong(QZVerdict(.wrong, wrongIDs: ["1"])), refusals: 0); run(&d, 1.5)
        let on = try XCTUnwrap(d.tubes).cells.map { !$0.isEmpty && $0.allSatisfy(\.isOn) }; XCTAssertEqual(on, [true, false, true])
    }
    /// 灯管碰到一点整段都亮：字全亮了就交，不用再擦满面积。
    func testOneTouchLightsTheWholeTubeAndAsks() throws {
        var d = try desk(.cyber), plate = QZSpellPlate(layout: d.layout, look: .cyber); run(&d, 2.5)
        _ = d.choose(tile: 0, phase: .playing); d.rewire(plate.write(d.letters, SpellBars()), plate: plate)
        XCTAssertEqual(d.tubes?.lit(2), 0); XCTAssertEqual(asked(&d).count, 0, "一下没碰，不交")
        let c = d.layout.cells[2].frame, x = c.x + c.width / 2, y = c.y + c.height / 2
        _ = d.down(x: x - 6, y: y, phase: .playing); for k in 0...12 { _ = d.move(x: x - 6 + Double(k), y: y); run(&d, 1.0 / 60) }; _ = d.up(x: x + 6, y: y)
        XCTAssertEqual(d.tubes?.lit(2), 1); XCTAssertEqual(asked(&d).count, 1)
    }
    func testFrameHasTheSizeTheShaderReads() throws {
        for look in Look.allCases { for q in [QZSamples.short(.spell), QZSamples.longest(.spell)] {
            var d = try desk(look, question: q), plate = QZSpellPlate(layout: d.layout, look: look); d.rewire(plate.write(d.letters, SpellBars()), plate: plate); run(&d, 1.5)
            let u = plate.uniforms(d, isLight: false), n = Int(u[28]) * Int(u[29]) * 2
            XCTAssertEqual(d.frame().count, look == .cyber ? n + Int(u[22]) / 2 * (Int(u[23]) / 2) : n, "\(look)"); XCTAssertEqual(u.count, QZSpellPlate.uniformCount); XCTAssertEqual(plate.gray.count, plate.width * plate.height)
            XCTAssertLessThanOrEqual(plate.height, 4096)
        } }
    }

    // MARK: 旁白、示范、宠物

    func testVoicesNeverSayRightOrWrongBeforeTheServer() throws {
        var d = try desk(.paper); run(&d, 2.5)
        for k in 0..<4 { _ = d.choose(tile: k, cell: 2, phase: .playing); XCTAssertFalse(d.voices.contains { $0.value.contains("对") || $0.value.contains("没接上") }) }
        XCTAssertEqual(d.voices.filter { if case .tile = $0.part { true } else { false } }.count, 4); XCTAssertEqual(Set(d.voices.map(\.id)).count, d.voices.count)
    }
    func testReducedShowsAStillHintUntilTouched() throws {
        var d = try desk(.survival, reduced: true); run(&d, 1); XCTAssertNotNil(d.hand); XCTAssertGreaterThan(d.frame().max() ?? 0, 60)
        _ = d.down(x: 200, y: d.layout.board.y + 20, phase: .playing); XCTAssertNil(d.hand); XCTAssertEqual(d.frame().max() ?? 0, 0)
    }
    func testPetStandsOnTheTrayAndKeepsakeFits() throws {
        for w in [375.0, 393, 402, 440] { for look in Look.allCases {
            let l = try XCTUnwrap(QZSpellDesk.layout(QZSamples.short(.spell), QZContext(look: look, width: w))), p = QZSpellPet.petSpot(l, width: w, height: 844)
            XCTAssertEqual(844 - p.bottom, l.tiles[0].y + 1, accuracy: 1); XCTAssertGreaterThanOrEqual(p.right, 0)
            let c = try XCTUnwrap(QZSpellDesk(question: QZSamples.short(.spell), context: QZContext(look: look, width: w))).crop
            XCTAssertGreaterThanOrEqual(c.x, 0); XCTAssertLessThanOrEqual(c.x + c.width, w + 0.01); XCTAssertGreaterThanOrEqual(c.y, 0); XCTAssertLessThanOrEqual(c.y + c.height, l.canvas.height + 0.01)
        } }
    }
}

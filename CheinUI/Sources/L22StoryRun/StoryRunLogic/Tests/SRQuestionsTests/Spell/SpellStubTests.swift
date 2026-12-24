import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 假的写字：整格涂满，好看出缺口里外是谁的。
private struct SpellBlock: QZSpellInk {
    func ink(_ char: String, width: Int, height: Int, stretch: Bool) -> [Float] { [Float](repeating: 1, count: width * height) }
}
/// 假的写字：中间一条横杠，从左到右。
private struct SpellBeam: QZSpellInk {
    func ink(_ char: String, width: Int, height: Int, stretch: Bool) -> [Float] {
        var a = [Float](repeating: 0, count: width * height)
        for y in height / 2 - 12..<height / 2 + 12 { for x in width / 10..<width * 9 / 10 { a[y * width + x] = 1 } }
        return a
    }
}

final class SpellStubTests: XCTestCase {
    private struct Cases: Decodable {
        struct Rest: Decodable { var slots: [Stub], gapAt: Spot, gap: [[Double]], shapes: [Drawn] }
        struct Stub: Decodable { var box: [Double], o: [Double], d: [[Double]] }
        struct Spot: Decodable { var x: Int, y: Int, w: Int, h: Int }
        struct Drawn: Decodable { var i: Int, w: Int, h: Int, stretch: Bool, sum: Double, at: [[Double]] }
        var rest: Rest
    }
    private func cases() throws -> Cases.Rest { try JSONDecoder().decode(Cases.self, from: Data(SpellCases.json.utf8)).rest }
    private func stubs() throws -> [QZStub] { try cases().slots.map { try XCTUnwrap(QZStub(box: $0.box, o: $0.o, d: $0.d)) } }
    private let pool = ["渡", "口", "山", "上", "桥", "头", "车", "站"]
    private func question(stubbed: Bool = true) throws -> QZQuestion {
        let all = try stubs()
        return QZQuestion(id: "渡", title: "捡到的地方：□□，末班船，靠窗的座位。", body: .spell(slots: all.enumerated().map { QZSlot(index: $0.offset, kind: .blank, stub: stubbed ? $0.element : nil) }, pool: pool))
    }
    private func desk(_ look: Look, stubbed: Bool = true, reduced: Bool = false) throws -> QZSpellDesk { try XCTUnwrap(QZSpellDesk(question: try question(stubbed: stubbed), context: QZContext(look: look, reduced: reduced))) }
    @discardableResult private func run(_ d: inout QZSpellDesk, _ seconds: Double) -> [QZEvent] { var e: [QZEvent] = []; for _ in 0..<Int(seconds * 60) { e += d.tick(1 / 60) }; return e }
    private func asked(_ d: inout QZSpellDesk) -> Bool {
        for _ in 0..<300 { for e in d.tick(1 / 60) { if case .submit = e { return true } } }
        return false
    }
    private func fill(_ d: inout QZSpellDesk, _ tiles: [Int]) { for (cell, tile) in tiles.enumerated() { _ = d.choose(tile: tile, cell: cell, phase: .playing) } }
    private func json(_ s: String) throws -> JSONValue { try JSONDecoder().decode(JSONValue.self, from: Data(s.utf8)) }
    private func parsed(_ slot: String) throws -> QZSlot? {
        let kit = QZKit("hangman", config: try json(#"{"inputMode":"pool","pool":["渡","口"],"slots":[\#(slot)]}"#), id: "1")
        guard case let .spell(slots, _)? = kit?.question.body else { return nil }
        return slots.first
    }

    // MARK: 从服务器读进来

    func testReadsTheStubTheServerSends() throws {
        let slot = try XCTUnwrap(try parsed(#"{"i":0,"kind":"BLANK","stub":{"box":[20,-801,981,94],"o":[-0.08,-0.1],"d":[[786,-660,789,-669,800,-600]]}}"#))
        XCTAssertEqual(slot.stub, QZStub(box: [20, -801, 981, 94], o: [-0.08, -0.1], d: [[786, -660, 789, -669, 800, -600]])); XCTAssertNotNil(slot.stub)
        XCTAssertEqual(slot.char, "", "只有轮廓，没有字")
    }
    func testBrokenStubsCountAsNone() throws {
        let ring = "[1,2,3,4,5,6]"
        let broken = [
            #"{"box":[20,-801,981],"o":[0,0],"d":[\#(ring)]}"#, #"{"box":[20,-801,981,94,1],"o":[0,0],"d":[\#(ring)]}"#, #"{"box":[981,-801,20,94],"o":[0,0],"d":[\#(ring)]}"#,
            #"{"box":[20,"-801",981,94],"o":[0,0],"d":[\#(ring)]}"#, #"{"box":[20,-801,981,94],"o":[0],"d":[\#(ring)]}"#, #"{"box":[20,-801,981,94],"o":[0,null],"d":[\#(ring)]}"#,
            #"{"box":[20,-801,981,94],"o":[0,0],"d":[[1,2,3,4,5]]}"#, #"{"box":[20,-801,981,94],"o":[0,0],"d":[[1,2,3,4,5,"6"]]}"#, #"{"box":[20,-801,981,94],"o":[0,0],"d":[7]}"#,
            #"{"box":[20,-801,981,94],"o":[0,0]}"#, #"{"o":[0,0],"d":[\#(ring)]}"#, "null", "[]", "3",
        ]
        for s in broken { let slot = try XCTUnwrap(try parsed(#"{"i":0,"kind":"BLANK","stub":\#(s)}"#), s); XCTAssertNil(slot.stub, s); XCTAssertEqual(slot.kind, .blank, s) }
        XCTAssertNil(try XCTUnwrap(try parsed(#"{"i":0,"kind":"BLANK"}"#)).stub)
        XCTAssertNil(QZStub(box: [0, 0, .infinity, 1], o: [0, 0], d: [])); XCTAssertNil(QZStub(box: [0, 0, 1, 1], o: [.nan, 0], d: []))
        XCTAssertNil(try XCTUnwrap(try parsed(#"{"i":0,"kind":"FILLED","ch":"渡","stub":{"box":[20,-801,981,94],"o":[0,0],"d":[\#(ring)]}}"#)).stub, "填上的不带")
    }

    // MARK: 和 node 同一份考题

    func testGapMatchesPrototype() throws {
        let c = try cases(), l = try desk(.paper).layout
        var gap = QZSpellGap(l, 0)
        for g in c.gap {
            let i = Int(g[0]), o = c.slots[i].o
            gap = QZSpellGap(x: c.gapAt.x + i * c.gapAt.w, y: c.gapAt.y, width: c.gapAt.w, height: c.gapAt.h, order: i, shiftX: o[0], shiftY: o[1])
            XCTAssertEqual(gap.far(gap.x + Int(g[1]), gap.y + Int(g[2])), g[3], accuracy: 0.001, "\(g)")
        }
    }
    func testInkMatchesTheSlowWay() throws {
        let c = try cases(), all = try stubs()
        for s in c.shapes {
            let a = all[s.i].ink(width: s.w, height: s.h, stretch: s.stretch), sum = a.reduce(0.0) { $0 + Double($1) }
            XCTAssertEqual(a.count, s.w * s.h); XCTAssertEqual(sum, s.sum, accuracy: s.sum * 0.005)
            for p in s.at { XCTAssertEqual(Double(a[Int(p[1]) * s.w + Int(p[0])]), p[2], accuracy: 0.15, "\(s.i) \(p)") }
        }
    }

    // MARK: 拼成一块匾

    func testStubShowsOutsideAndTheLetterOnlyInside() throws {
        for look in Look.allCases {
            let l = try desk(look).layout
            var plate = QZSpellPlate(layout: l, look: look)
            let first = plate.write([nil, nil], SpellBlock())
            XCTAssertEqual(Set(first.keys), [0, 1], "\(look) 一打开就要画残字")
            let inside = try XCTUnwrap(plate.inside(0)), empty = plate.ink(of: 0)
            XCTAssertTrue(zip(empty, inside).allSatisfy { !$0.1 || $0.0 == 0 }, "\(look) 缺口里抹干净"); XCTAssertGreaterThan(empty.reduce(0, +), 100, "\(look) 外面露着几笔")
            XCTAssertTrue(plate.write([nil, nil], SpellBlock()).isEmpty, "没变就不重画")
            if look != .cyber {
                _ = plate.write(["山", nil], SpellBlock()); let full = plate.ink(of: 0)
                XCTAssertTrue(zip(full, inside).allSatisfy { !$0.1 || $0.0 == 1 }, "\(look) 缺口里是放上去的字")
                XCTAssertTrue(zip(full, empty).allSatisfy { $0.0 >= $0.1 }); XCTAssertTrue(zip(full, inside).contains { !$0.1 && $0.0 == 0 }, "\(look) 外面不归它")
                _ = plate.write([nil, nil], SpellBlock()); XCTAssertEqual(plate.ink(of: 0), empty, "\(look) 拿走以后和原来一样")
                // 判对：整格换成完整的字
                _ = plate.write(["山", "上"], SpellBlock(), joined: true); XCTAssertTrue(plate.ink(of: 0).allSatisfy { $0 == 1 }); XCTAssertTrue(plate.isJoined)
            }
        }
    }
    /// 示范的手走墨最多的那一行，走格子正中就从缺口里穿过去，什么也擦不出来。
    func testTheHandRubsWhereTheInkIs() throws {
        for look in Look.allCases {
            var d = try desk(look), plate = QZSpellPlate(layout: d.layout, look: look)
            XCTAssertNil(plate.handRow, "还没写残字")
            d.rewire(plate.write([nil, nil], SpellBlock()), plate: plate)
            let row = try XCTUnwrap(plate.handRow), b = d.layout.board
            XCTAssertGreaterThanOrEqual(row, b.y + 23); XCTAssertLessThanOrEqual(row, b.y + b.height - 23)
            XCTAssertLessThan(row, b.y + b.height / 2 - 20, "\(look) 残字露在上半截")
            var still = try desk(look, reduced: true); still.rewire([:], plate: plate)
            XCTAssertEqual(try XCTUnwrap(still.hand).y, row, accuracy: 12.5, "\(look) 减弱动态也走这一行")
            run(&d, 1.32)
            let hand = try XCTUnwrap(d.board.hint)
            XCTAssertEqual(hand.y, row, accuracy: 12.5, "\(look) 手绕着这一行摆")
        }
    }
    func testWithoutAStubTheGapIsEmpty() throws {
        for look in Look.allCases {
            let d = try desk(look, stubbed: false)
            var plate = QZSpellPlate(layout: d.layout, look: look)
            XCTAssertTrue(plate.write([nil, nil], SpellBlock()).isEmpty); XCTAssertNil(plate.inside(0)); XCTAssertEqual(plate.ink(of: 0).reduce(0, +), 0)
            XCTAssertEqual(Array(plate.uniforms(d, isLight: true)[160...161]), [0, 0])
        }
    }
    func testUniformsTellTheShader() throws {
        let d = try desk(.cyber), plate = QZSpellPlate(layout: d.layout, look: .cyber), u = plate.uniforms(d, isLight: false), all = try stubs()
        XCTAssertEqual(u.count, QZSpellPlate.uniformCount); XCTAssertEqual(Array(u[160...162]), [1, 1, 0])
        for i in 0..<2 { XCTAssertEqual(Double(u[66 + i * 8]), all[i].o[0], accuracy: 1e-6); XCTAssertEqual(Double(u[67 + i * 8]), all[i].o[1], accuracy: 1e-6) }
        XCTAssertGreaterThanOrEqual(Int(u[31]), Int(u[24]) + Int(u[23])); XCTAssertLessThanOrEqual(Int(u[31]) + Int(u[23]), plate.height)
    }
    func testLatinPlatesAreTall() {
        let latin = QZSpellLayout(slots: [QZSlot(index: 0, kind: .blank), QZSlot(index: 1, kind: .prefilled, char: "8")], pool: ["A", "B"], context: QZContext(look: .survival, top: 100))
        XCTAssertGreaterThan(latin.cells[0].frame.height, latin.cells[0].frame.width); XCTAssertLessThanOrEqual(latin.board.y + latin.board.height, latin.tiles[0].y)
        let mixed = QZSpellLayout(slots: [QZSlot(index: 0, kind: .blank), QZSlot(index: 1, kind: .prefilled, char: "八")], pool: ["A"], context: QZContext(look: .survival, top: 100))
        XCTAssertEqual(mixed.cells[0].frame.height, mixed.cells[0].frame.width)
    }

    // MARK: 摸、放、判

    func testChangingALetterKeepsTheStubRubbedOut() throws {
        var d = try desk(.survival); run(&d, 2.5); _ = d.rubAll(phase: .playing)
        let f = d.board.rub, gap = QZSpellGap(d.layout, 0); _ = d.choose(tile: 2, cell: 0, phase: .playing); let after = d.board.rub
        var kept = 0, wiped = 0
        for y in 0..<f.rows { for x in 0..<f.columns {
            let i = y * f.columns + x, px = x * 4 + 2, py = y * 4 + 2
            guard px >= gap.x, py >= gap.y, px < gap.x + gap.width, py < gap.y + gap.height, f.shown[i] > 0 else { continue }
            if gap.contains(px, py) { XCTAssertEqual(after.shown[i], 0); wiped += 1 } else { XCTAssertEqual(after.shown[i], f.shown[i]); kept += 1 }
        } }
        XCTAssertGreaterThan(kept, 100); XCTAssertGreaterThan(wiped, 100)
    }
    func testWholeRoundWithStubs() throws {
        for look in Look.allCases { for reduced in [false, true] {
            let tag = "\(look) \(reduced)"
            var d = try desk(look, reduced: reduced), plate = QZSpellPlate(layout: d.layout, look: look)
            d.rewire(plate.write(d.letters, SpellBeam()), plate: plate); run(&d, 2.5)
            fill(&d, [0, 1]); d.rewire(plate.write(d.letters, SpellBeam()), plate: plate); _ = d.rubAll(phase: .playing); XCTAssertTrue(asked(&d), tag)
            XCTAssertFalse(d.isJoined, tag + " 等回执时不合上")
            _ = d.sync(phase: .sending, refusals: 0); XCTAssertEqual(d.sync(phase: .right(QZVerdict(.right)), refusals: 0), [.feel(.right)], tag); XCTAssertTrue(d.isJoined, tag)
            d.rewire(plate.write(d.letters, SpellBeam(), joined: d.isJoined), plate: plate)
            XCTAssertEqual(run(&d, 3).filter { $0 == .settled }.count, 1, tag)
            if let tubes = d.tubes { XCTAssertTrue(tubes.cells.allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isOn) }, tag) }
        } }
    }
    func testTubesCutByTheEmptyGapDieAndComeBackOnceFilled() throws {
        var d = try desk(.cyber), plate = QZSpellPlate(layout: d.layout, look: .cyber)
        d.rewire(plate.write(d.letters, SpellBeam()), plate: plate); run(&d, 2.5); _ = d.rubAll(phase: .playing)
        let open = try XCTUnwrap(d.tubes).cells[1].filter(\.isOpen); XCTAssertFalse(open.isEmpty); XCTAssertTrue(open.allSatisfy(\.isOn), "先亮一下")
        run(&d, 2.5); let after = try XCTUnwrap(d.tubes).cells[1]; XCTAssertTrue(after.filter(\.isOpen).allSatisfy { !$0.isOn }, "断着的灭掉"); XCTAssertTrue(after.filter { !$0.isOpen }.allSatisfy(\.isOn))
        fill(&d, [0, 1]); d.rewire(plate.write(d.letters, SpellBeam()), plate: plate); XCTAssertFalse(try XCTUnwrap(d.tubes).cells[1].contains(where: \.isOpen))
        _ = d.rubAll(phase: .playing); run(&d, 0.5); XCTAssertTrue(try XCTUnwrap(d.tubes).cells[1].allSatisfy(\.isOn))
    }

    // MARK: 没做对就结束

    func testEndedPlaysTheWrongLookThenStops() throws {
        for look in Look.allCases { for reduced in [false, true] {
            let tag = "\(look) \(reduced)"
            var d = try desk(look, reduced: reduced), plate = QZSpellPlate(layout: d.layout, look: look); d.rewire(plate.write(d.letters, SpellBeam()), plate: plate); run(&d, 2.5)
            fill(&d, [2, 3]); _ = d.rubAll(phase: .playing); XCTAssertTrue(asked(&d), tag); _ = d.sync(phase: .sending, refusals: 0)
            let over = QZSession.Phase.ended(QZVerdict(.ended)); XCTAssertEqual(d.sync(phase: over, refusals: 0), [.feel(.wrong)], tag); XCTAssertEqual(d.board.stage, .refused); XCTAssertFalse(d.isSettled)
            XCTAssertEqual(d.sync(phase: over, refusals: 0), [], tag); XCTAssertEqual(run(&d, 2), [.settled], tag); XCTAssertTrue(d.isSettled, tag); XCTAssertFalse(d.isJoined)
            XCTAssertEqual(d.board.stage, .refused, "停在错的样子"); if look != .cyber { XCTAssertEqual(d.bad(0), 1, accuracy: 0.05, tag) }
            XCTAssertEqual(d.down(x: 200, y: d.layout.board.y + 20, phase: over), []); XCTAssertEqual(d.sync(phase: over, refusals: 0), []); XCTAssertEqual(run(&d, 1), [], tag); XCTAssertFalse(d.voices.contains(where: \.isButton), tag)
            XCTAssertEqual(d.placed, [0: "山", 1: "上"], tag)
        } }
    }
    func testOpenedAfterItEnded() throws {
        var d = try desk(.paper); let over = QZSession.Phase.ended(QZVerdict(.ended))
        XCTAssertEqual(d.sync(phase: over, refusals: 0), [.settled]); XCTAssertEqual(d.sync(phase: over, refusals: 0), []); XCTAssertEqual(run(&d, 7), []); XCTAssertNil(d.hand); XCTAssertEqual(d.board.stage, .refused)
    }

    // MARK: 不露答案、示范

    func testNothingSaysWhatTheStubIs() throws {
        for look in Look.allCases {
            let d = try desk(look), gaps = d.voices.filter { if case .cell = $0.part { true } else { false } }
            XCTAssertEqual(gaps.map(\.value), ["缺，还空着", "缺，还空着"]); for v in gaps { XCTAssertFalse(v.label.contains("渡") || v.label.contains("口")) }
            XCTAssertEqual(d.letters, [nil, nil]); XCTAssertTrue(d.placed.isEmpty)
        }
    }
    func testTheHandComesInWhenThePrototypeDoes() throws {
        var d = try desk(.paper); run(&d, 0.73); XCTAssertNil(d.hand)
        run(&d, 0.06); XCTAssertNotNil(d.hand); XCTAssertLessThan(d.handShown, 0.5, "淡着出来"); run(&d, 0.2); XCTAssertEqual(d.handShown, 1)
        // 0.97 那一刻开始淡出，0.16 秒淡完
        run(&d, 1.0); XCTAssertLessThan(d.handShown, 1); run(&d, 0.2); XCTAssertNil(d.hand)
        XCTAssertEqual(QZSpellBoard.ease(0), 0); XCTAssertEqual(QZSpellBoard.ease(0.5), 0.8024, accuracy: 0.001); XCTAssertEqual(QZSpellBoard.ease(1), 1)
    }
}

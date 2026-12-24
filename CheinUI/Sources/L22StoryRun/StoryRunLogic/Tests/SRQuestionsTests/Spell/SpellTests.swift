import SRCore
import XCTest
@testable import SRQuestions

final class SpellTests: XCTestCase {
    private func parts(_ q: QZQuestion) -> ([QZSlot], [String]) { if case let .spell(s, p) = q.body { (s, p) } else { ([], []) } }
    private func board(_ look: Look = .paper, reduced: Bool = false, slots: [QZSlot]? = nil, confirmed: [Int: String]? = nil) -> QZSpellBoard {
        let (s, p) = parts(QZSamples.short(.spell)), all = slots ?? s
        return QZSpellBoard(slots: all, pool: p, confirmed: confirmed, layout: QZSpellLayout(slots: all, pool: p, context: QZContext(look: look)), look: look, reduced: reduced)
    }
    @discardableResult private func run(_ b: inout QZSpellBoard, _ s: Double) -> [QZSpellBoard.Cue] { var c: [QZSpellBoard.Cue] = []; for _ in 0..<Int(s * 60) { b.step(1 / 60); c += b.takeCues() }; return c }
    private func tap(_ b: inout QZSpellBoard, _ f: QZRect) { let x = f.x + f.width / 2, y = f.y + f.height / 2; b.down(x: x, y: y); b.up(x: x, y: y) }
    /// 手在这一格里来回摸。
    @discardableResult private func rub(_ b: inout QZSpellBoard, _ f: QZRect, passes: Int = 3) -> [QZSpellBoard.Cue] {
        var c: [QZSpellBoard.Cue] = []; b.down(x: f.x + 1, y: f.y + 4)
        for _ in 0..<passes { for i in 0..<8 { let y = f.y + 4 + f.height * Double(i) / 8; for k in 0...6 { let t = Double(i % 2 == 0 ? k : 6 - k) / 6; b.move(x: f.x + f.width * t * 0.98 + 0.5, y: y); b.step(1 / 60); c += b.takeCues() } } }
        b.up(x: f.x + 5, y: f.y + f.height - 5); return c
    }
    private func submits(_ c: [QZSpellBoard.Cue]) -> [[Int: String]] { c.compactMap { if case let .submit(a) = $0 { a } else { nil } } }
    private func gap(_ b: QZSpellBoard) -> QZRect { b.layout.cells.first { $0.isGap }!.frame }
    private func apart(_ a: QZRect, _ b: QZRect) -> Bool { a.x + a.width <= b.x + 0.01 || b.x + b.width <= a.x + 0.01 || a.y + a.height <= b.y + 0.01 || b.y + b.height <= a.y + 0.01 }

    func testEverythingFitsAndNothingOverlaps() {
        for q in [QZSamples.short(.spell), QZSamples.longest(.spell)] { for look in Look.allCases { for w in [375.0, 393, 402, 440] { for bottom in [580.0, 680, 800] { for rtl in [false, true] {
            let (s, p) = parts(q), l = QZSpellLayout(slots: s, pool: p, rightToLeft: rtl, context: QZContext(look: look, width: w, bottom: bottom)), all = l.cells.map(\.frame) + l.tiles, tag = "\(look) \(w) \(bottom)"
            XCTAssertEqual(l.cells.map(\.index), s.map(\.index)); XCTAssertEqual(l.tiles.count, p.count)
            for (i, a) in all.enumerated() { XCTAssertGreaterThanOrEqual(a.x, 0, tag); XCTAssertLessThanOrEqual(a.x + a.width, w, tag); XCTAssertLessThanOrEqual(a.y + a.height, bottom + 0.01, tag); for b in all[(i + 1)...] { XCTAssertTrue(apart(a, b), tag) } }
            for t in l.tiles { XCTAssertGreaterThanOrEqual(t.width, 44, tag) }
            for f in l.cells.map(\.frame) { XCTAssertGreaterThanOrEqual(f.y, l.canvas.y, tag); XCTAssertGreaterThanOrEqual(f.width, 40, tag) }
            XCTAssertTrue(apart(l.sheet, l.tiles[0]), tag + " 衬纸压到字块")
        } } } } }
    }
    /// 开了掷骰的灯牌：第一个字左边、最后一个字右边都留得出起笔的地方，碰不到系统从左边划回去的 20 点；四种宽、左右两个念法都一样，字也还够大。
    func testTheLampKeepsClearOfTheSystemBackSwipe() {
        for q in [QZSamples.short(.spell), QZSamples.longest(.spell)] { for w in [320.0, 375, 390, 430] { for bottom in [580.0, 680, 800] { for rtl in [false, true] {
            let (s, p) = parts(q); var c = QZContext(look: .cyber, width: w, bottom: bottom); c.isDice = true
            let l = QZSpellLayout(slots: s, pool: p, rightToLeft: rtl, context: c), tag = "\(w) \(bottom)", first = l.cells.map(\.frame.x).min()!, last = l.cells.map { $0.frame.x + $0.frame.width }.max()!
            XCTAssertGreaterThanOrEqual(first, 44 - 0.5, tag); XCTAssertLessThanOrEqual(last, w - 44 + 0.5, tag); XCTAssertGreaterThan(l.board.x, 24, tag + " 牌子的边也在返回那一条外面")
            for f in l.cells.map(\.frame) { XCTAssertGreaterThanOrEqual(f.width, 40, tag) }
        } } } }
    }
    /// 没开掷骰的主题、不是灯牌的三套，排版一个点都不变。
    func testOnlyTheLampOfADiceRunMoves() {
        for q in [QZSamples.short(.spell), QZSamples.longest(.spell)] { for look in Look.allCases { for w in [320.0, 375, 390, 430] {
            let (s, p) = parts(q); var c = QZContext(look: look, width: w); let plain = QZSpellLayout(slots: s, pool: p, context: c); c.isDice = true; let dice = QZSpellLayout(slots: s, pool: p, context: c)
            if look != .cyber { XCTAssertEqual(plain, dice, "\(look) \(w)") }
            let n = max(1, s.filter { $0.kind != .separator }.count), co = n <= 5 ? n : (n + 1) / 2, pad = look == .paper || look == .stardust ? 58.0 : 36
            XCTAssertLessThanOrEqual(plain.cells[0].frame.width, min(168, ((w - 28 - pad) / Double(co)).rounded(.down))); if look == .cyber { XCTAssertGreaterThanOrEqual(plain.cells[0].frame.width, dice.cells[0].frame.width) }
        } } }
    }
    /// 灯牌的示范和另外三套走同一条规则：字填满以后停着不描，几套同一刻示范（或者同样不示范），手一碰都收。
    func testTheLampDemonstratesByTheSameRuleAsTheOthers() {
        func starts(_ look: Look) -> [Double] {
            var b = board(look); run(&b, 3); for k in b.pool.indices where b.layout.cells.indices.contains(where: { b.layout.cells[$0].isGap && b.text($0) == nil }) { b.put(k) }
            var out: [Double] = [], was = b.hint != nil; let from = b.time
            for _ in 0..<720 { b.step(1 / 60); if b.hint != nil, !was { out.append(((b.time - from) * 10).rounded() / 10) }; was = b.hint != nil }
            return out
        }
        let lamp = starts(.cyber); for look in [Look.paper, .survival, .stardust] { XCTAssertEqual(starts(look), lamp, "\(look)") }
    }
    func testSeparatorsTakeNoPlaceAndRightToLeft() {
        let s = [QZSlot(index: 0, kind: .prefilled, char: "甲"), QZSlot(index: 1, kind: .separator, char: "·"), QZSlot(index: 2, kind: .blank)]
        let a = QZSpellLayout(slots: s, pool: ["乙"], context: QZContext(look: .paper)), b = QZSpellLayout(slots: s, pool: ["乙"], rightToLeft: true, context: QZContext(look: .paper))
        XCTAssertEqual(a.cells.map(\.index), [0, 2]); XCTAssertLessThan(a.cells[0].frame.x, a.cells[1].frame.x); XCTAssertGreaterThan(b.cells[0].frame.x, b.cells[1].frame.x)
    }
    func testPutRubThenAskOnce() {
        for look in Look.allCases {
            var b = board(look); run(&b, 2.2); XCTAssertEqual(b.stage, .play, "\(look)"); tap(&b, b.layout.tiles[1]); XCTAssertEqual(b.text(2), "奖")
            XCTAssertEqual(submits(run(&b, 2)), [], "没摸过不交"); let c = rub(&b, gap(b)) + run(&b, 4)
            XCTAssertEqual(submits(c), [[2: "奖"]], "\(look)"); XCTAssertTrue(b.isWaiting); XCTAssertEqual(b.heal, 0, "等回执时看不出对错")
            tap(&b, b.layout.tiles[0]); XCTAssertEqual(b.text(2), "奖", "交了不能换")
        }
    }
    func testDoesNotAskWhileTheFingerIsDown() {
        var b = board(.survival); run(&b, 2.2); b.put(0); let f = gap(b); b.down(x: f.x + 1, y: f.y + 4)
        for _ in 0..<5 { for i in 0..<12 { b.move(x: i % 2 == 0 ? f.x + f.width : f.x, y: f.y + f.height * Double(i) / 12) } }
        XCTAssertEqual(submits(run(&b, 2)), []); b.up(x: f.x, y: f.y); XCTAssertEqual(submits(run(&b, 1)).count, 1)
    }
    /// 抓在边角上，字块不往手指上跳，只抬 26 点。
    func testTheTileStaysWhereItWasGrabbed() {
        var b = board(); run(&b, 2.2); let t = b.layout.tiles[2]
        b.down(x: t.x + 3, y: t.y + 5); b.move(x: t.x + 13, y: t.y - 15)
        XCTAssertEqual(b.drag?.tile, 2); XCTAssertEqual(b.drag?.x ?? 0, t.x + t.width / 2 + 10, accuracy: 0.001); XCTAssertEqual(b.drag?.y ?? 0, t.y + t.height / 2 - 20 - 26, accuracy: 0.001)
    }
    func testDragDropSwapAndTakeBack() {
        var b = board(); run(&b, 2.2); let t = b.layout.tiles[2], g = gap(b)
        b.down(x: t.x + 10, y: t.y + 10); b.move(x: t.x, y: t.y - 60); XCTAssertEqual(b.drag?.tile, 2); XCTAssertTrue(b.isUsed(2)); b.up(x: 5, y: b.layout.canvas.y + 2); XCTAssertNil(b.drag); XCTAssertNil(b.text(2), "没放准就回去")
        b.down(x: t.x + 10, y: t.y + 10); b.move(x: g.x + 20, y: g.y + 60); b.up(x: g.x + 20, y: g.y + 60); XCTAssertEqual(b.text(2), "酱")
        b.down(x: t.x + 10, y: t.y + 10); b.up(x: t.x, y: t.y, cancelled: true); XCTAssertEqual(b.text(2), "酱", "被系统收走不算点")
        tap(&b, b.layout.tiles[0]); XCTAssertEqual(b.text(2), "将"); XCTAssertFalse(b.isUsed(2)); tap(&b, g); XCTAssertNil(b.text(2)); tap(&b, b.layout.tiles[3]); tap(&b, b.layout.tiles[3]); XCTAssertNil(b.text(2), "再点一下退回")
        tap(&b, b.layout.cells[0].frame); XCTAssertTrue(b.filled.isEmpty, "原来的字动不了")
    }
    func testChangingAWordWipesWhatWasRubbed() { var b = board(.survival); run(&b, 2.2); rub(&b, gap(b)); let f = QZRect(x: gap(b).x - b.layout.canvas.x, y: gap(b).y - b.layout.canvas.y, width: gap(b).width, height: gap(b).height); XCTAssertGreaterThan(b.rub.cover(f), 0.55); b.put(0); XCTAssertEqual(b.rub.cover(f), 0) }
    func testWrongKeepsTheWordAndNeverSendsItTwice() {
        for look in Look.allCases {
            var b = board(look); run(&b, 2.2); b.put(1); rub(&b, gap(b)); run(&b, 4); b.receive(QZVerdict(.wrong, wrongIDs: ["2"])); XCTAssertEqual(b.stage, .refused); XCTAssertEqual(b.wrongCells, [2]); XCTAssertEqual(b.text(2), "奖")
            let again = rub(&b, gap(b)) + run(&b, 3); XCTAssertEqual(submits(again), [], "同一份错的 \(look)"); XCTAssertEqual(b.wrongCells, [])
            b.put(0); XCTAssertEqual(submits(rub(&b, gap(b)) + run(&b, 4)), [[2: "将"]])
        }
    }
    func testWrongWithoutNamesBlamesEveryGap() {
        var b = board(slots: "振威将军".enumerated().map { QZSlot(index: $0.offset, kind: $0.offset < 2 ? .blank : .prefilled, char: $0.offset < 2 ? "" : String($0.element)) })
        run(&b, 2.2); b.put(0); b.put(1); XCTAssertEqual(b.filled.count, 2); b.rubAll(); XCTAssertEqual(submits(run(&b, 4)), [[0: "将", 1: "奖"]]); b.receive(QZVerdict(.wrong)); XCTAssertEqual(b.wrongCells, [0, 1])
    }
    func testRightHealsThenSettles() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = board(look, reduced: reduced); run(&b, 2.2); b.put(0); b.rubAll(); XCTAssertEqual(submits(run(&b, 4)).count, 1, "\(look) \(reduced)"); b.receive(QZVerdict(.right)); let c = run(&b, 3)
            XCTAssertEqual(b.stage, .settled); XCTAssertEqual(b.heal, 1); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertFalse(b.step(1 / 60))
        } }
    }
    func testOfflineAndRefused() {
        var b = board(); run(&b, 2.2); b.put(0); b.rubAll(); run(&b, 3); b.setUnsent(true); XCTAssertTrue(b.isWaiting); XCTAssertEqual(b.text(2), "将"); b.release(); XCTAssertEqual(submits(run(&b, 3)), [], "不自己重交")
        XCTAssertEqual(submits(rub(&b, gap(b)) + run(&b, 2)), [[2: "将"]])
    }
    func testReopening() {
        let done = board(confirmed: [2: "将"]); XCTAssertEqual(done.stage, .settled); XCTAssertEqual(done.text(2), "将"); XCTAssertEqual(done.heal, 1)
        let half = board(slots: [QZSlot(index: 0, kind: .prefilled, char: "大"), QZSlot(index: 1, kind: .filled, char: "奖"), QZSlot(index: 2, kind: .blank)]); XCTAssertEqual(half.text(1), "奖"); XCTAssertNil(half.text(2))
    }
    func testDemonstratesAgainAfterFiveSecondsButNotOverAHand() {
        var b = board(); run(&b, 1.2); XCTAssertNotNil(b.hint); run(&b, 1.2); XCTAssertNil(b.hint); run(&b, 5.2); XCTAssertEqual(b.stage, .show); b.down(x: 200, y: b.layout.board.y + 5); XCTAssertEqual(b.stage, .play); XCTAssertNil(b.hint); b.up(x: 200, y: 200)
        var r = board(reduced: true); run(&r, 8); XCTAssertEqual(r.stage, .play); XCTAssertNil(r.hint)
    }
    func testWaterSpreadsAndDries() {
        var f = QZRubField(width: 100, height: 100, look: .paper); f.line(QZPoint(20, 50), QZPoint(80, 50)); let c = QZRect(x: 20, y: 40, width: 60, height: 20), before = f.cover(c); for _ in 0..<40 { f.step(1 / 60) }
        XCTAssertGreaterThan(f.cover(c), before); for _ in 0..<900 { f.step(1 / 60) }; XCTAssertFalse(f.isMoving); f.clear(c); XCTAssertEqual(f.cover(c), 0)
        var edge = QZRubField(width: 100, height: 100, look: .paper); edge.line(QZPoint(0, 0), QZPoint(100, 100)); for _ in 0..<1000 { edge.step(1 / 60) }
        XCTAssertFalse(edge.isMoving, "擦到边上也要干"); XCTAssertLessThan(edge.wet.max() ?? 1, 0.03)
    }
}

import SRCore
import XCTest
@testable import SRQuestions

final class MatchTests: XCTestCase {
    private let measure: QZMatchLayout.Measure = { t, s in t.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * s } }
    private func parts(_ q: QZQuestion) -> ([QZItem], [QZItem]) { if case let .match(l, r) = q.body { (l, r) } else { ([], []) } }
    private func layout(_ q: QZQuestion, _ c: QZContext) -> QZMatchLayout { let (l, r) = parts(q); return QZMatchLayout(left: l.map(\.text), right: r.map(\.text), context: c, measure: measure) }
    private func board(_ look: Look = .paper, reduced: Bool = false, confirmed: [QZPair] = []) -> QZMatchBoard {
        let q = QZSamples.short(.match), (l, r) = parts(q)
        return QZMatchBoard(left: l, right: r, confirmed: confirmed, layout: layout(q, QZContext(look: look)), look: look, reduced: reduced)
    }
    @discardableResult private func run(_ b: inout QZMatchBoard, _ s: Double, _ each: (QZMatchBoard) -> Void = { _ in }) -> [QZMatchBoard.Cue] {
        var c: [QZMatchBoard.Cue] = []; for _ in 0..<Int(s * 60) { b.step(1 / 60); c += b.takeCues(); each(b) }; return c
    }
    private func ready(_ look: Look = .paper, reduced: Bool = false) -> QZMatchBoard { var b = board(look, reduced: reduced); run(&b, 1.8); return b }
    /// 真的用手：按住那条，挪到那一行，往左推到底。
    @discardableResult private func push(_ b: inout QZMatchBoard, _ i: Int, to k: Int, hold: Double = 0.4, release: Bool = true) -> [QZMatchBoard.Cue] {
        let h = b.layout.row, y0 = b.strips[i].y + h / 2, x = b.layout.seam + 100; var c: [QZMatchBoard.Cue] = []
        b.down(x: x, y: y0)
        for n in 1...20 { b.move(x: x, y: y0 + (Double(k) * h + h / 2 - y0) * Double(n) / 20); c += run(&b, 1 / 60) }
        for n in 1...15 { b.move(x: x - 34 * Double(n) / 15, y: Double(k) * h + h / 2); c += run(&b, 1 / 60) }
        c += run(&b, hold); if release { b.up() }
        return c + b.takeCues()
    }
    private func submits(_ c: [QZMatchBoard.Cue]) -> [QZPair] { c.compactMap { if case let .submit(p) = $0 { p } else { nil } } }

    func testRowsFitAndNothingIsCut() {
        for q in [QZSamples.short(.match), QZSamples.longest(.match)] { for look in Look.allCases { for w in [375.0, 390, 430] { for bottom in [560.0, 680, 800] {
            let c = QZContext(look: look, width: w, bottom: bottom), l = layout(q, c), (left, right) = parts(q)
            XCTAssertGreaterThanOrEqual(l.top, c.top); XCTAssertLessThanOrEqual(l.top + l.row * Double(right.count), bottom)
            XCTAssertEqual((l.leftCells + l.rightCells).map { $0.lines.joined() }, (left + right).map(\.text))
            for cell in l.leftCells + l.rightCells { XCTAssertLessThanOrEqual(Double(cell.lines.count) * l.lineHeight, l.row, "\(look) \(w) \(bottom)") }
            XCTAssertLessThanOrEqual(l.left + l.sheet + QZMatchLayout.loose, w)
        } } } }
    }
    /// 小屏、题面四行、左六右八每条二十六字：字不小于 11，一个字不切；放得下的题，题面底下照样空 46 点。
    func testTheLongestQuestionOnTheSmallestPhoneIsReadable() {
        let long = QZSamples.longest(.match), (left, right) = parts(long)
        for look in Look.allCases {
            let l = layout(long, QZContext(look: look, width: 375, top: 225, bottom: 659)), cells = l.leftCells + l.rightCells
            XCTAssertGreaterThanOrEqual(l.fontSize, QZMatchLayout.leastFont, "\(look)"); XCTAssertGreaterThanOrEqual(l.row, 44); XCTAssertLessThanOrEqual(l.top + l.row * 8, 659)
            XCTAssertEqual(cells.map { $0.lines.joined() }, (left + right).map(\.text))
            for cell in cells { XCTAssertLessThanOrEqual(Double(cell.lines.count) * l.lineHeight, l.row - 2, "\(look)") }
            XCTAssertGreaterThanOrEqual(layout(QZSamples.short(.match), QZContext(look: look, width: 375, top: 225, bottom: 659)).top, 225 + 46, "放得下的不往上收")
        }
    }
    func testLineBreaking() {
        func w(_ s: String) -> Double { Double(s.count) }
        XCTAssertEqual(QZText.wrap("一二三四，五", 4, w), ["一二三四，", "五"]); XCTAssertEqual(QZText.wrap("一二三「四", 4, w), ["一二三", "「四"])
    }

    func testPushingBitesAndAsksOnceAboutThatPair() {
        for look in Look.allCases { for i in 0..<4 {
            var b = ready(look); let c = push(&b, i, to: 1) + run(&b, 5)
            XCTAssertEqual(submits(c), [QZPair(left: "l2", right: "r\(i + 1)")], "\(look) \(i)"); XCTAssertEqual(b.rows[1].bond, .waiting)
        } }
    }
    func testWaitingLooksTheSameWhateverTheAnswer() {
        for look in Look.allCases {
            var a = ready(look), b = ready(look); push(&a, 0, to: 0); push(&b, 2, to: 0); run(&a, 1); run(&b, 1)
            XCTAssertEqual(a.mark(0).mode, 0); XCTAssertEqual(a.mark(0).bad, 0); XCTAssertEqual(a.mark(0).text, 0); XCTAssertEqual(a.mark(0).lamp, 1)
            XCTAssertEqual(a.mark(0).near, b.mark(0).near)
        }
    }
    func testRightPairLocks() {
        for look in Look.allCases {
            var b = ready(look); push(&b, 2, to: 0); b.receive(QZVerdict(.step)); let c = run(&b, 2)
            XCTAssertTrue(c.contains(.held(0))); XCTAssertTrue(b.strips[2].done); XCTAssertEqual(b.strips[2].x, 0, accuracy: 0.2); XCTAssertEqual(b.mark(0).text, 1)
            push(&b, 2, to: 1); XCTAssertEqual(b.strips[2].slot, 0, "咬住的拿不动")
            push(&b, 1, to: 0); XCTAssertNotEqual(b.strips[1].slot, 0, "也挤不走")
        }
    }
    func testWrongPairSpringsBackAndCanBeTriedAgain() {
        for look in Look.allCases {
            var b = ready(look); push(&b, 0, to: 0); b.receive(QZVerdict(.wrong, wrongIDs: ["l1", "r1"])); let c = run(&b, 4)
            XCTAssertTrue(c.contains(.refused(0)) && c.contains(.sprang(0))); XCTAssertEqual(b.rows[0].bond, .open); XCTAssertFalse(b.strips[0].done)
            XCTAssertGreaterThan(b.strips[0].x, 10); XCTAssertEqual(submits(push(&b, 0, to: 2) + run(&b, 1)).count, 1)
        }
    }
    func testOnlyOneQuestionAtATime() {
        var b = ready(); let first = push(&b, 0, to: 0), second = push(&b, 3, to: 1) + run(&b, 1)
        XCTAssertEqual(submits(first).count, 1); XCTAssertEqual(submits(second).count, 0, "前一对没回来，后一对排队"); XCTAssertEqual(b.rows[1].bond, .waiting)
        b.receive(QZVerdict(.step)); XCTAssertEqual(submits(b.takeCues()), [QZPair(left: "l2", right: "r4")])
        b.receive(QZVerdict(.wrong)); run(&b, 1); XCTAssertEqual(b.rows[0].bond, .right); XCTAssertNotEqual(b.rows[1].bond, .right)
    }
    func testAllPairsEndTheQuestionOnce() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = ready(look, reduced: reduced); var c: [QZMatchBoard.Cue] = []
            for (n, i) in [2, 3, 1].enumerated() { c += push(&b, i, to: n); b.receive(QZVerdict(n == 2 ? .right : .step)); c += run(&b, 1) }
            c += run(&b, 4); XCTAssertTrue(b.isSettled, "\(look) \(reduced)"); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertEqual(submits(c).count, 3)
            XCTAssertEqual(b.strips[0].alpha, 0, "多出来的那条淡掉"); XCTAssertFalse(b.step(1 / 60))
        } }
    }
    func testTapTapWorksLikeDragging() {
        var b = ready(); b.down(x: b.layout.seam + 90, y: b.layout.row * 3.5); b.up(); XCTAssertEqual(b.selected, 3)
        b.down(x: 60, y: b.layout.row * 0.5); b.up(); let c = run(&b, 1); XCTAssertEqual(submits(c), [QZPair(left: "l1", right: "r4")]); XCTAssertNil(b.selected)
        b.choose(row: 2); XCTAssertEqual(submits(run(&b, 1)), [])
    }
    func testACancelledDragNeverSubmits() { var b = ready(); let h = b.layout.row; b.down(x: 300, y: h * 0.5); b.move(x: 290, y: h * 0.5); b.up(cancelled: true); XCTAssertEqual(submits(run(&b, 2)), []); XCTAssertFalse(b.isDragging) }
    func testRefusedLetsGoOfEverythingWithoutAMark() { var b = ready(); push(&b, 0, to: 0); push(&b, 1, to: 1); b.release(); run(&b, 2); for k in 0..<2 { XCTAssertEqual(b.rows[k].bond, .open); XCTAssertEqual(b.mark(k).bad, 0) } }
    func testOfflineStaysStuckAndTakesTheLateAnswer() { var b = ready(); push(&b, 0, to: 0); b.setUnsent(true); run(&b, 10); XCTAssertEqual(b.rows[0].bond, .waiting); b.receive(QZVerdict(.step)); run(&b, 1); XCTAssertEqual(b.rows[0].bond, .right) }

    func testReopeningPutsConfirmedPairsBack() {
        var b = board(confirmed: [.init(left: "l2", right: "r4")]); XCTAssertEqual(b.rows[1].bond, .right); XCTAssertEqual(b.strips[3].slot, 1); XCTAssertEqual(Set(b.strips.map(\.slot)).count, 4)
        run(&b, 3); XCTAssertEqual(b.strips[3].x, 0); XCTAssertFalse(b.isSettled)
        XCTAssertTrue(board(confirmed: [.init(left: "l1", right: "r1"), .init(left: "l2", right: "r2"), .init(left: "l3", right: "r3")]).isSettled)
    }
    func testDemonstratesThenAgainAfterFiveSeconds() {
        var b = board(); var lows: [Double] = []
        run(&b, 12) { if $0.time > 2, $0.strips[0].x < 12, $0.time > (lows.last ?? 0) + 1 { lows.append($0.time) } }
        XCTAssertGreaterThanOrEqual(lows.count, 2, "\(lows)")
        var still = board(reduced: true); run(&still, 12) { XCTAssertGreaterThan($0.strips[0].x, 12) }
    }
    func testSlotsStayAPermutationUnderRandomHands() {
        var seed: UInt64 = 7; func rnd(_ n: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % UInt64(n)) }
        for look in Look.allCases {
            var b = ready(look); var asked = 0, answered = 0
            for _ in 0..<60 {
                asked += submits(push(&b, rnd(4), to: rnd(4), hold: Double(rnd(4)) * 0.1)).count
                if asked > answered, rnd(2) == 0 { b.receive(QZVerdict(.wrong)); answered += 1; asked += submits(b.takeCues()).count }
                XCTAssertEqual(Set(b.strips.map(\.slot)).count, 4); XCTAssertLessThanOrEqual(asked - answered, 1)
                for s in b.strips { XCTAssertTrue(s.x.isFinite && s.y.isFinite) }
            }
        }
    }
}

import SRCore
import XCTest
@testable import SRQuestions

final class OrderTests: XCTestCase {
    private let measure: QZOrderLayout.Measure = { t, s in t.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * s } }
    private func parts(_ q: QZQuestion) -> ([QZItem], String?) { if case let .order(o, w) = q.body { (o, w) } else { ([], nil) } }
    private func board(_ look: Look = .paper, reduced: Bool = false, confirmed: [String]? = nil) -> QZOrderBoard {
        let (o, w) = parts(QZSamples.short(.order)), c = QZContext(look: look, reduced: reduced)
        return QZOrderBoard(items: o, confirmed: confirmed, layout: QZOrderLayout(texts: o.map(\.text), word: w, context: c, measure: measure), look: look, reduced: reduced)
    }
    @discardableResult private func run(_ b: inout QZOrderBoard, _ s: Double, _ each: (QZOrderBoard) -> Void = { _ in }) -> [QZOrderBoard.Cue] {
        var c: [QZOrderBoard.Cue] = []; for _ in 0..<Int(s * 60) { b.step(1 / 60); c += b.takeCues(); each(b) }; return c
    }
    private func ready(_ look: Look = .paper, reduced: Bool = false) -> QZOrderBoard { var b = board(look, reduced: reduced); run(&b, 2.6); return b }
    @discardableResult private func wipe(_ b: inout QZOrderBoard, to y: Double? = nil, seconds: Double = 0.8) -> [QZOrderBoard.Cue] {
        let x = b.toolX, y0 = b.toolY, y1 = y ?? b.layout.top + b.layout.height + 40; var c: [QZOrderBoard.Cue] = []; let n = Int(seconds * 60)
        b.down(x: x, y: y0); for i in 1...n { b.move(x: x, y: y0 + (y1 - y0) * Double(i) / Double(n)); c += run(&b, 1 / 60) }; c += run(&b, 0.4); b.up(); return c + b.takeCues()
    }
    private func drag(_ b: inout QZOrderBoard, _ i: Int, to k: Int) {
        let y = b.strips[i].y + b.layout.row / 2, t = b.layout.top + (Double(k) + 0.5) * b.layout.row; b.down(x: 60, y: y)
        for n in 1...20 { b.move(x: 60, y: y + (t - y) * Double(n) / 20); b.step(1 / 60) }; b.up(); run(&b, 1.5)
    }
    private func submits(_ c: [QZOrderBoard.Cue]) -> [[String]] { c.compactMap { if case let .submit(o) = $0 { o } else { nil } } }

    func testLayoutFitsAndNothingIsCut() {
        for q in [QZSamples.short(.order), QZSamples.longest(.order)] { for look in Look.allCases { for w in [375.0, 390, 430] { for bottom in [580.0, 680, 800] {
            let (o, word) = parts(q), l = QZOrderLayout(texts: o.map(\.text), word: word, context: QZContext(look: look, width: w, bottom: bottom), measure: measure)
            XCTAssertEqual(l.lines.map { $0.joined() }, o.map(\.text)); XCTAssertLessThanOrEqual(l.top + l.height, bottom)
            for x in l.lines { XCTAssertLessThanOrEqual(Double(x.count) * l.lineHeight, l.row, "\(look) \(w) \(bottom)"); for s in x { XCTAssertLessThan(l.textX + measure(s, l.fontSize), l.columnX - l.column / 2 + 14 + l.fontSize) } }
        } } } }
    }
    /// 小程序做到 8 条，App 也要放得下、排得动。
    func testSevenAndEightStrips() {
        let line = "这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉"
        for n in [7, 8] { for long in [false, true] { for look in Look.allCases { for w in [375.0, 440] { for bottom in [637.0, 804] {
            let o = (1...n).map { QZItem(id: "s\($0)", text: long ? "\($0)" + line : "第 \($0) 件事") }, l = QZOrderLayout(texts: o.map(\.text), word: "一路平安", context: QZContext(look: look, width: w, bottom: bottom), measure: measure)
            XCTAssertEqual(l.lines.map { $0.joined() }, o.map(\.text)); XCTAssertLessThanOrEqual(l.top + l.height, bottom); XCTAssertGreaterThanOrEqual(l.row, 44); for x in l.lines { XCTAssertLessThanOrEqual(Double(x.count) * l.lineHeight, l.row, "\(n) \(look) \(bottom)") }
            var b = QZOrderBoard(items: o, layout: l, look: look, reduced: false); run(&b, 4); drag(&b, 0, to: n - 1); XCTAssertEqual(b.order.last, "s1"); b.wipeAll(); XCTAssertEqual(submits(run(&b, 4)).first?.count, n)
        } } } } }
    }
    func testTheBigWordRidesTheSeams() {
        let (o, _) = parts(QZSamples.short(.order))
        for word in ["门", "开门", "回家吧", "一路平安"] {
            let l = QZOrderLayout(texts: o.map(\.text), word: word, context: QZContext(look: .paper), measure: measure), cells = l.cells(word, look: .paper)
            XCTAssertEqual(cells.count, word.count); XCTAssertGreaterThanOrEqual(cells[0].lowerBound, 0); XCTAssertLessThanOrEqual(cells.last!.upperBound, l.height)
            if word.count == 2 { for k in 1..<4 { let y = Double(k) * l.row; XCTAssertTrue(cells.contains { $0.contains(y) }, "\(word) 第 \(k) 条缝") } }
        }
        XCTAssertEqual(QZOrderLayout(texts: ["一", "二"], word: nil, context: QZContext(look: .paper), measure: measure).cells("", look: .paper), [])
    }
    func testDraggingReordersAndNeverLosesAStrip() {
        for look in Look.allCases {
            var b = ready(look); XCTAssertEqual(b.order, ["s1", "s2", "s3", "s4"]); drag(&b, 0, to: 3); XCTAssertEqual(b.order, ["s2", "s3", "s4", "s1"]); drag(&b, 2, to: 0); XCTAssertEqual(b.order, ["s3", "s2", "s4", "s1"])
            for s in b.strips { XCTAssertEqual(s.y, b.layout.top + Double(s.slot) * b.layout.row, accuracy: 0.6, "\(look)") }
        }
    }
    func testWipingAsksOnceAndWaitsBeforeTheFirstSeam() {
        for look in Look.allCases {
            var b = ready(look); let c = wipe(&b) + run(&b, 10)
            XCTAssertEqual(submits(c), [["s1", "s2", "s3", "s4"]], "\(look)"); XCTAssertTrue(b.isWaiting); XCTAssertLessThan(b.front, b.layout.top + b.layout.row); XCTAssertTrue(b.cracks.isEmpty)
            b.down(x: 60, y: b.strips[0].y + 5); XCTAssertFalse(b.isDragging, "交了就不能再挪"); XCTAssertEqual(b.stage, .play)
        }
    }
    func testAShortTouchOfTheToolDoesNotSubmit() { var b = ready(); XCTAssertEqual(submits(wipe(&b, to: b.layout.top + b.layout.row * 0.4)), []); XCTAssertEqual(submits(run(&b, 3)), []) }
    func testRightFinishesAndFuses() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = ready(look, reduced: reduced); wipe(&b); b.receive(QZVerdict(.right)); let c = run(&b, 7)
            XCTAssertEqual(b.stage, .settled, "\(look) \(reduced)"); XCTAssertEqual(b.fused, 1); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertTrue(b.cracks.isEmpty); XCTAssertFalse(b.step(1 / 60))
        } }
    }
    func testWrongCracksExactlyTheSeamsTheServerNamed() {
        for look in Look.allCases {
            var b = ready(look); wipe(&b); b.receive(QZVerdict(.wrong, wrongIDs: ["s2", "s4"])); let c = run(&b, 4)
            XCTAssertEqual(c.compactMap { if case let .cracked(k) = $0 { k } else { nil } }, [1, 3], "\(look)"); XCTAssertEqual(b.stage, .fallen); XCTAssertEqual(c.filter { $0 == .refused }.count, 1)
            XCTAssertGreaterThan(b.strips[3].dropY, b.strips[1].dropY); XCTAssertEqual(b.strips[0].dropY, 0); XCTAssertGreaterThan(b.toolY, b.layout.top + b.layout.height)
            b.down(x: b.toolX, y: b.toolY); run(&b, 1.5); XCTAssertEqual(b.stage, .play); XCTAssertTrue(b.cracks.isEmpty); XCTAssertEqual(b.toolY, b.layout.top + 30, accuracy: 1)
            drag(&b, 0, to: 1); XCTAssertEqual(submits(wipe(&b)), [["s2", "s1", "s3", "s4"]])
        }
    }
    func testWrongWithoutNamesCracksNothing() { var b = ready(); wipe(&b); b.receive(QZVerdict(.wrong)); let c = run(&b, 3); XCTAssertEqual(b.stage, .fallen); XCTAssertTrue(b.cracks.isEmpty); XCTAssertTrue(c.contains(.refused)) }
    func testFallenToolComesBackByItself() { var b = ready(); wipe(&b); b.receive(QZVerdict(.wrong, wrongIDs: ["s2"])); run(&b, 4); XCTAssertEqual(b.stage, .fallen); run(&b, 6); XCTAssertNotEqual(b.stage, .fallen); XCTAssertTrue(b.cracks.isEmpty) }
    func testRefusedAndOffline() {
        var b = ready(); wipe(&b); b.setUnsent(true); run(&b, 8); XCTAssertTrue(b.isWaiting); b.release(); run(&b, 1); XCTAssertEqual(b.stage, .play); XCTAssertLessThan(b.front, b.layout.top); XCTAssertEqual(submits(wipe(&b)).count, 1)
    }
    func testVoiceOverPath() { var b = ready(); b.place(3, at: 0); XCTAssertEqual(b.order, ["s4", "s1", "s2", "s3"]); run(&b, 1); b.wipeAll(); XCTAssertEqual(submits(run(&b, 2)), [["s4", "s1", "s2", "s3"]]); b.receive(QZVerdict(.right)); run(&b, 7); XCTAssertEqual(b.stage, .settled) }
    func testReopeningAfterSolved() { let b = board(confirmed: ["s3", "s1", "s2", "s4"]); XCTAssertEqual(b.stage, .settled); XCTAssertEqual(b.order, ["s3", "s1", "s2", "s4"]); XCTAssertEqual(b.fused, 1) }
    func testDemonstratesAgainAfterFiveSeconds() {
        var b = board(); var shows = 0, was = false; run(&b, 9) { if $0.stage == .show, !was { shows += 1 }; was = $0.stage == .show }; XCTAssertEqual(shows, 2)
        var r = board(reduced: true); run(&r, 9) { XCTAssertEqual($0.stage, .play) }; XCTAssertEqual(r.order.count, 4)
    }
}

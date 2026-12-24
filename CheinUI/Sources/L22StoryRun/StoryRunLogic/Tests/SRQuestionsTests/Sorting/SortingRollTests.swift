import SRCore
import XCTest
@testable import SRQuestions

/// A5-19：一屏放不下的分类题，线往下划，纸跟着往上走。和 node/Sorting 的 board.mjs 是同一套考题。
final class SortingRollTests: XCTestCase {
    private let measure: QZSortingLayout.Measure = { t, s, _ in t.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * s } }
    private let frame = 1.0 / 60

    /// SE、题面缩小以后的真尺寸。
    private func board(_ q: QZQuestion = QZSamples.longest(.sorting), look: Look = .paper, reduced: Bool = false, top: Double = 191, bottom: Double = 653) -> QZSortingBoard {
        guard case let .sorting(bins, items) = q.body else { fatalError("不是分类") }
        let context = QZContext(look: look, reduced: reduced, width: 375, top: top, bottom: bottom).sortingDesk
        return QZSortingBoard(bins: bins, items: items, context: context, measure: measure)
    }
    private func wait(_ b: inout QZSortingBoard, _ seconds: Double) { for _ in 0..<Int((seconds * 60).rounded()) { b.step(frame) } }
    private func isShown(_ b: QZSortingBoard, _ i: Int) -> Bool {
        let top = b.rows[i].top - b.roll.y, bottom = b.rows[i].bottom - b.roll.y
        return top >= b.sheet.top - 0.5 && bottom <= b.sheet.view + 0.5
    }
    /// 按住线头一直划到底，句子一左一右绕着走。返回线头最多出去了多少。
    @discardableResult private func drawAll(_ b: inout QZSortingBoard, file: StaticString = #filePath, line: UInt = #line) -> Double {
        let l = b.sheet
        var out = 0.0
        for _ in 0..<30 where b.stage == .draw {
            var x = b.tip.x, y = min(l.view - 2, b.tip.y - b.roll.y)
            b.down(x: x, y: y)
            for n in 0..<720 {
                let next = b.rows.firstIndex { $0.side == 0 || $0.bottom + 5 > b.tip.y } ?? 0
                let goal = next % 2 == 0 ? l.left + 30 : l.right - 30
                x += max(-12, min(12, goal - x)); y = min(l.view - 8, y + 2.5)
                b.move(x: x, y: y + (n % 2 == 0 ? 0 : 0.6)); b.step(frame)
                let head = min(b.tip.y, l.bottom) - b.roll.y
                out = max(out, l.top - head, head - l.view)
                if b.isDragging, b.roll.y > l.over - 0.5, b.tip.y > l.bottom - 1 { break }
            }
            b.up(); wait(&b, 1)
        }
        XCTAssertEqual(b.stage, .pull, "划得到底", file: file, line: line)
        return out
    }
    private func drag(_ b: inout QZSortingBoard, _ from: (x: Double, y: Double), _ to: (x: Double, y: Double)) {
        b.down(x: from.x, y: from.y)
        for i in 1...20 { let t = Double(i) / 20; b.move(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t); b.step(frame) }
        b.up()
    }

    func testTheLongestQuestionIsReadableOnTheSmallestPhone() {
        for look in Look.allCases {
            let b = board(look: look), l = b.sheet
            XCTAssertGreaterThan(l.over, 0); XCTAssertEqual(l.view, 653); XCTAssertEqual(l.fontSize, 18); XCTAssertEqual(l.headFont, QZSortingLayout.headSize)
            for r in l.rows { XCTAssertGreaterThanOrEqual(r.bottom - r.top, QZSortingLayout.leastTap) }
            // 外壳看到的是纸走到底的样子，下沿不超出去
            XCTAssertEqual(b.layout.bottom, 653); XCTAssertLessThanOrEqual(b.layout.rows.last?.bottom ?? 999, 653); XCTAssertTrue(QZShellType.isTooFull(l)); XCTAssertTrue(QZShellType.isTooFull(b.layout))
        }
    }
    func testThePaperFollowsTheLineToTheLastSentence() {
        for reduced in [false, true] {
            var b = board(reduced: reduced); wait(&b, 0.6)
            XCTAssertEqual(b.roll.y, 0)
            XCTAssertLessThanOrEqual(drawAll(&b), 2, "线头一直在屏上")
            XCTAssertEqual(b.roll.y, b.sheet.over, accuracy: 0.5, "划完停在底"); XCTAssertTrue(isShown(b, b.rows.count - 1)); XCTAssertFalse(b.rows.contains { $0.side == 0 })
            wait(&b, 2); XCTAssertEqual(b.roll.y, b.sheet.over, accuracy: 0.5)
        }
    }
    func testDraggingDownLooksBackAndPullingSidewaysTears() {
        var b = board(); wait(&b, 0.6); drawAll(&b); _ = b.takeCues()
        let top = b.sheet.top, middle = (top + b.sheet.view) / 2, sides = b.rows.map(\.side)
        for _ in 0..<9 where b.roll.y > 0 { drag(&b, (80, top + 60), (90, b.sheet.view - 20)) }
        wait(&b, 1)
        XCTAssertEqual(b.roll.y, 0, "停手不弹回去"); XCTAssertTrue(isShown(b, 0)); XCTAssertEqual(b.takeCues(), [], "看纸不算交"); XCTAssertEqual(b.rows.map(\.side), sides)
        drag(&b, (80, middle), (-160, middle + 6))
        XCTAssertTrue(b.isWaiting, "横着拉就是交")
        // 错在第七句：裂口走到那儿，纸也走到那儿；线退回去以后线头还在屏上
        b.receive(QZVerdict(.wrong, wrongIDs: [b.rows[6].id])); b.pullApart()
        for _ in 0..<240 where b.stage != .held { b.step(frame) }
        XCTAssertEqual(b.stage, .held); wait(&b, 0.15); XCTAssertTrue(isShown(b, 6), "纸最多晚到 0.15 秒")
        wait(&b, 2.4); XCTAssertEqual(b.stage, .draw)
        XCTAssertGreaterThan(b.tip.y - b.roll.y, top); XCTAssertLessThan(b.tip.y - b.roll.y, b.sheet.view)
    }
    func testVoiceFocusBringsEverySentenceIntoView() {
        for reduced in [false, true] {
            var b = board(reduced: reduced); wait(&b, 0.6)
            for i in b.rows.indices { b.reveal(i); wait(&b, 1.5); XCTAssertTrue(isShown(b, i), "\(i)"); b.flip(i); XCTAssertNotEqual(b.rows[i].side, 0); wait(&b, 0.5); XCTAssertTrue(isShown(b, i), "换了边，纸不走开") }
            b.reveal(nil); wait(&b, 1.5); XCTAssertEqual(b.roll.y, 0)
        }
    }
    func testAQuestionThatFitsNeverMoves() {
        for q in [QZSamples.short(.sorting), QZSamples.longest(.sorting)] {
            var b = board(q, top: 150, bottom: 800)
            XCTAssertEqual(b.sheet.over, 0); XCTAssertEqual(b.layout, b.sheet); wait(&b, 0.6)
            for i in b.rows.indices { b.reveal(i); b.flip(i); b.step(frame); XCTAssertEqual(b.roll.y, 0) }
            drag(&b, (80, b.sheet.top + 40), (90, b.sheet.top + 240)); XCTAssertEqual(b.roll.y, 0)
        }
    }
}

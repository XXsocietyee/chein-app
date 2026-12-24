import SRCore
import XCTest
@testable import SRQuestions

/// 选满了没擦：等 2 秒示范一下怎么擦，一局这道题只有这一次，手一碰就收。
final class SpellTipTests: XCTestCase {
    private func board(_ look: Look = .paper, reduced: Bool = false, width: Double = 390, tips: Bool = true) -> QZSpellBoard {
        guard case let .spell(s, p) = QZSamples.short(.spell).body else { fatalError() }
        var b = QZSpellBoard(slots: s, pool: p, layout: QZSpellLayout(slots: s, pool: p, context: QZContext(look: look, width: width)), look: look, reduced: reduced)
        b.tips = tips
        return b
    }
    private func run(_ b: inout QZSpellBoard, _ s: Double) { for _ in 0..<Int((s * 60).rounded()) { b.step(1 / 60) } }

    func testShowsOnceTwoSecondsAfterTheLastWord() {
        for look in Look.allCases { for width in [320.0, 375, 390, 430] {
            var b = board(look, width: width); run(&b, 2.5); b.put(0)
            let before = b.rub, tag = "\(look) \(width)"
            run(&b, 1.9); XCTAssertNil(b.tip, tag)
            run(&b, 0.6); let tip = b.tip, f = b.layout.cells[2].frame
            XCTAssertEqual(tip?.cell, 2, tag); XCTAssertGreaterThan(tip?.open ?? 0, 0.5, tag); XCTAssertNotNil(b.tipHand, tag)
            if let hand = b.tipHand { XCTAssertTrue(hand.x > f.x && hand.x < f.x + f.width && hand.y > f.y && hand.y < f.y + f.height, "手在要擦的那一格里 " + tag) }
            XCTAssertEqual(b.rub.shown, before.shown, "示范不算玩家擦的 " + tag); XCTAssertEqual(b.text(2), "将"); XCTAssertEqual(b.stage, .play)
            run(&b, 1.2); XCTAssertNil(b.tip, tag); XCTAssertTrue(b.isTipped)
            // 换一个字也不再来
            b.put(1); run(&b, 8); XCTAssertNil(b.tip, tag); XCTAssertFalse(b.isWaiting, "没擦就不交")
        } }
    }
    func testTheTwoOpeningDemosAreCountedApart() {
        // 开场示范用满两次以后，这一次还在
        var b = board(); run(&b, 12); XCTAssertEqual(b.stage, .play); XCTAssertFalse(b.isTipped); b.put(0); run(&b, 2.4); XCTAssertNotNil(b.tip)
    }
    func testAHandClosesItAtOnce() {
        var b = board(); run(&b, 2.5); b.put(0); run(&b, 2.5); XCTAssertNotNil(b.tipHand); let was = b.tip?.open ?? 0
        b.down(x: 200, y: b.layout.board.y + 5); XCTAssertNil(b.tipHand, "手的印子当场收")
        run(&b, 0.1); XCTAssertLessThan(b.tip?.open ?? 0, was); run(&b, 0.2); XCTAssertNil(b.tip)
        b.up(x: 200, y: b.layout.board.y + 5); run(&b, 6); XCTAssertNil(b.tip)
    }
    func testNotWhenRubbedNotFullOrNoDice() {
        var rubbed = board(.survival); run(&rubbed, 2.5); rubbed.put(0); let f = rubbed.layout.cells[2].frame
        rubbed.down(x: f.x + 4, y: f.y + 8); for i in 1...4 { rubbed.move(x: f.x + 4 + Double(i) * 6, y: f.y + 8) }; rubbed.up(x: f.x + 28, y: f.y + 8)
        run(&rubbed, 5); XCTAssertNil(rubbed.tip); XCTAssertFalse(rubbed.isTipped)
        var empty = board(); run(&empty, 2.5); empty.put(0); empty.take(2); run(&empty, 5); XCTAssertFalse(empty.isTipped, "还没选满")
        var plain = board(tips: false); run(&plain, 2.5); plain.put(0); run(&plain, 5); XCTAssertFalse(plain.isTipped, "没开掷骰的主题照旧")
        // 选字以前擦过残字的不算擦过
        var early = board(.survival); run(&early, 2.5); early.rubAll(); early.put(0); run(&early, 2.4); XCTAssertTrue(early.isTipped)
    }
    func testReducedOnlyLightsTheCellAndKeepsTheMemoryWhenLaidOutAgain() throws {
        for width in [320.0, 375, 390, 430] {
            let context = QZContext(look: .paper, reduced: true, width: width)
            var d = try XCTUnwrap(QZSpellDesk(question: QZSamples.short(.spell), context: context))
            _ = d.choose(tile: 0, phase: .playing); for _ in 0..<150 { _ = d.tick(1 / 60) }
            XCTAssertNil(d.hand, "不演手"); let glow = try XCTUnwrap(d.tipGlow); XCTAssertEqual(glow.frame, d.layout.cells[2].frame); XCTAssertGreaterThan(glow.shown, 0.5)
            XCTAssertEqual(d.frame().max(), 0, "不擦开"); _ = d.down(x: 160, y: d.layout.board.y + 20, phase: .playing); XCTAssertNil(d.tipGlow)
            var again = try XCTUnwrap(QZSpellDesk(question: QZSamples.short(.spell), context: context, letters: d.placed, isTipped: d.board.isTipped))
            for _ in 0..<300 { _ = again.tick(1 / 60) }; XCTAssertNil(again.tipGlow)
        }
    }
    func testOpensACornerInTheFrame() throws {
        var d = try XCTUnwrap(QZSpellDesk(question: QZSamples.short(.spell), context: QZContext(look: .paper)))
        _ = d.choose(tile: 0, phase: .playing); for _ in 0..<115 { _ = d.tick(1 / 60) }; let calm = d.frame().filter { $0 > 100 }.count
        for _ in 0..<36 { _ = d.tick(1 / 60) }; XCTAssertGreaterThan(d.frame().filter { $0 > 100 }.count, calm)
    }
}

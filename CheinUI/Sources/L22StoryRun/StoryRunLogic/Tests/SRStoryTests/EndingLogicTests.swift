import XCTest
import SRCore
@testable import SRStory

final class StoryEndingTests: XCTestCase {
    private typealias T = StoryEndingText
    func testSplit() {
        XCTAssertEqual(T.split("她来了。灯还亮着！走吧？"), ["她来了。", "灯还亮着！", "走吧？"])
        XCTAssertEqual(T.split("她说：「放这儿吧。我每天都擦一遍。」你点点头。"), ["她说：「放这儿吧。我每天都擦一遍。」", "你点点头。"])
        XCTAssertEqual(T.split("等一下……还没完。真的！！！好？！"), ["等一下……", "还没完。", "真的！！！", "好？！"])
        XCTAssertEqual(T.split("他管它叫「带子」的时候，笑了。"), ["他管它叫「带子」的时候，笑了。"])
        XCTAssertEqual(T.split("没有句号"), ["没有句号"]); XCTAssertEqual(T.split("  "), [])
        XCTAssertEqual(T.split("（她没说完。）走了。"), ["（她没说完。）走了。"], "照原型：右圆括号后面不断")
        XCTAssertEqual(T.split("「没关上。"), ["「没关上。"])
    }
    func testTailKeepsAtMostFourAndLosesNothing() {
        let six = (1...6).map { "这是第\($0)句。" }.joined(), t = T.tail(six)
        XCTAssertEqual(t.rows.count, 4); XCTAssertEqual(t.head + t.rows.joined(), six); XCTAssertFalse(t.isLong)
    }
    func testLongestEnding() {
        let one = String(repeating: "长", count: 49) + "。", all = String(repeating: one, count: 12), t = T.tail(all)
        XCTAssertEqual(t.rows.count, 1); XCTAssertEqual(t.head + t.rows.joined(), all)
        let huge = String(repeating: "没有标点", count: 500), h = T.tail(huge)
        XCTAssertEqual(h.rows, [huge]); XCTAssertTrue(h.isLong)
        XCTAssertEqual(T.tail("").rows, [])
    }
    func testShapeFollowsServerOnly() {
        let t = T.tail("一。二。三。四。"), won = StoryEndingShape(perfect: true, tail: t), lost = StoryEndingShape(perfect: false, tail: t)
        XCTAssertTrue(won.centered); XCTAssertFalse(lost.centered); XCTAssertEqual(StoryEndingShape(perfect: nil, tail: t), won)
        XCTAssertEqual((0..<4).map(won.gap), [34, 34, 86, 0]); XCTAssertEqual((0..<4).map(lost.gap), [30, 60, 130, 0])
        XCTAssertEqual(won.size(3), 27); XCTAssertEqual(lost.size(3), 21)
        XCTAssertEqual(StoryEndingShape(perfect: false, tail: T.tail("一句。")).gap(after: 0), 0)
    }
    func testCarryRunsByItself() {
        var c = StoryEndingCarry(hasSaid: true, still: false)
        XCTAssertNil(c.offset(at: 0, current: 0, target: 600)); c.beginWriting(); XCTAssertFalse(c.isWritten)
        c.wrote(at: 4); XCTAssertNil(c.offset(at: 6.3, current: 0, target: 600), "先停一下")
        XCTAssertEqual(c.offset(at: 6.4, current: 0, target: 600), 0)
        XCTAssertEqual(c.offset(at: 7.7, current: 10, target: 600)!, 300, accuracy: 0.001)
        XCTAssertEqual(c.offset(at: 9.1, current: 500, target: 600), 600); XCTAssertEqual(c.phase, .over)
        XCTAssertNil(c.offset(at: 10, current: 600, target: 600))
    }
    func testTouchStopsCarryAnyTime() {
        var rest = StoryEndingCarry(hasSaid: true, still: false); rest.beginWriting(); rest.wrote(at: 1); rest.touch()
        XCTAssertNil(rest.offset(at: 99, current: 0, target: 600))
        var mid = StoryEndingCarry(hasSaid: true, still: false); mid.beginWriting(); mid.wrote(at: 1)
        _ = mid.offset(at: 3.4, current: 0, target: 600); mid.touch(); XCTAssertNil(mid.offset(at: 4, current: 100, target: 600))
        var early = StoryEndingCarry(hasSaid: true, still: false); early.beginWriting(); early.touch(); XCTAssertFalse(early.hurry, "滑动不催写")
        early.wrote(at: 3); XCTAssertNil(early.offset(at: 99, current: 0, target: 600))
    }
    func testTapFinishesWriting() {
        var c = StoryEndingCarry(hasSaid: true, still: false); c.beginWriting(); c.tap()
        XCTAssertTrue(c.hurry); XCTAssertTrue(c.isWritten); c.wrote(at: 2); XCTAssertNil(c.offset(at: 99, current: 0, target: 600))
    }
    func testScrolledAwayOrStill() {
        var c = StoryEndingCarry(hasSaid: true, still: false); c.beginWriting(); c.scrolled(to: 300); XCTAssertFalse(c.hurry); c.scrolled(to: 361); XCTAssertTrue(c.hurry)
        var moved = StoryEndingCarry(hasSaid: true, still: false); moved.beginWriting(); moved.wrote(at: 0); XCTAssertNil(moved.offset(at: 3, current: 80, target: 600))
        var still = StoryEndingCarry(hasSaid: true, still: true); XCTAssertTrue(still.isWritten); XCTAssertTrue(still.hurry); XCTAssertNil(still.offset(at: 99, current: 0, target: 600))
        XCTAssertTrue(StoryEndingCarry(hasSaid: false, still: false).isWritten)
    }
    func testGateNeedsASecondPull() {
        var g = StoryEndingGate()
        g.press(at: 0); XCTAssertFalse(g.moved(below: 0, dragging: true, at: 1)); XCTAssertFalse(g.moved(below: -60, dragging: true, at: 1.1), "一口气滑到底不走")
        g.press(at: 1.3); XCTAssertFalse(g.moved(below: -60, dragging: true, at: 1.4), "没停稳")
        g.press(at: 2); XCTAssertFalse(g.moved(below: -10, dragging: true, at: 2.1)); XCTAssertFalse(g.moved(below: -60, dragging: false, at: 2.1))
        XCTAssertTrue(g.moved(below: -30, dragging: true, at: 2.2)); XCTAssertFalse(g.moved(below: -60, dragging: true, at: 2.3), "只走一次"); XCTAssertFalse(g.open())
        var tap = StoryEndingGate(); XCTAssertTrue(tap.open()); XCTAssertFalse(tap.open())
    }
}

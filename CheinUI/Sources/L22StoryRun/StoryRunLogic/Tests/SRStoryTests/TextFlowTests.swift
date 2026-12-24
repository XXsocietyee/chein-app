import XCTest
import SRCore
@testable import SRStory

final class TextFlowTests: XCTestCase {
    /// 按规则贪心断行，和界面同一个判断。
    private func wrap(_ s: String, _ per: Int) -> [String] {
        let c = Array(s); var out: [String] = [], a = 0
        while a < c.count {
            var b = min(c.count, a + per)
            while b < c.count, b > a + 1, !StoryTextFlow.mayBreak(before: b, in: c) { b -= 1 }
            out.append(String(c[a..<b])); a = b
        }
        return out
    }

    func testNoPunctuationAtLineStart() {
        let s = "她问：“你找到了吗？”没有人回答……灯，灭了。（门还开着）——他说，《最后一件失物》还在柜台上！"
        for per in 5...22 {
            let rows = wrap(s, per)
            XCTAssertEqual(rows.joined(), s, "一字不改")
            for r in rows.dropFirst() { XCTAssertFalse(StoryTextFlow.notFirst.contains(r.first!), "\(per): \(r)") }
            for r in rows.dropLast() { XCTAssertFalse(StoryTextFlow.notLast.contains(r.last!), "\(per): \(r)") }
            for r in rows.dropFirst() where r.first == "—" { XCTAssertTrue(r.hasPrefix("——")) }
        }
    }

    /// 不留一个字单独成行，也不把词拆开。
    func testNoLonelyLastCharacter() {
        func tail(_ s: String, _ heads: [Int]) -> String? { StoryTextFlow.lastBreak(lines: heads, in: Array(s)).map { String(Array(s)[$0...]) } }
        XCTAssertEqual(tail("你只要做一件事：天亮以前，把架子上的东西送走。", [0, 21]), "东西送走。")
        XCTAssertNil(tail("你只要做一件事：天亮以前，把架子上的东西送走。", [0, 18]), "本来就够长，不动")
        XCTAssertNil(tail("今晚是失物招领处的最后一夜。", [0]), "一行的不动")
        XCTAssertNil(tail("走。", [0, 1]), "太短，没处挪")
        let die = "架子顶上轻轻响了一声\u{FFFC}"
        XCTAssertEqual(tail(die, [0, 9])?.count, 4, "骰子跟着三个字一起下来")
    }

    func testWallOfPunctuationStillBreaks() {
        let c = Array(String(repeating: "！", count: 30))
        XCTAssertFalse(StoryTextFlow.mayBreak(before: 3, in: c)); XCTAssertTrue(StoryTextFlow.mayBreak(before: 12, in: c))
        XCTAssertEqual(StoryTextFlow.squeezes(Array("一声：「听得见。」")), [2, 7]); XCTAssertEqual(StoryTextFlow.squeezes(Array("好。它走，「《灯》」")), [4, 5, 8]); XCTAssertEqual(StoryTextFlow.squeezes([]), [])
        XCTAssertTrue(StoryTextFlow.mayBreak(before: 0, in: c)); XCTAssertTrue(StoryTextFlow.mayBreak(before: 0, in: []))
    }

    func testOnlyTheDieLineLosesItsStop() {
        XCTAssertEqual(StoryTextFlow.beforeDie("他把手伸进箱子里。"), "他把手伸进箱子里")
        XCTAssertEqual(StoryTextFlow.beforeDie("他把手伸进箱子里。 \n"), "他把手伸进箱子里")
        XCTAssertFalse(StoryTextFlow.mayBreak(before: 3, in: Array("箱子里") + [StoryTextFlow.slot]), "骰子不会单独掉到下一行")
        for s in ["还在吗？", "“走吧。”", "", "等等……"] { XCTAssertEqual(StoryTextFlow.beforeDie(s), s) }
    }

    func testMetricsMatchPrototype() {
        for look in Look.allCases { for pal in Palette.allCases {
            let m = StoryTextMetrics(look: look, pal: pal)
            XCTAssertEqual(m.lineHeight(scale: 1), look == .paper ? 35.1 : 30.4, accuracy: 1e-9)
            XCTAssertEqual(m.gap, look == .paper && pal == .red ? 0 : 22)
            XCTAssertEqual(m.height(lines: 3, scale: 1), m.lineHeight(scale: 1) * (m.ruled ? 4 : 3), accuracy: 1e-9)
            XCTAssertEqual(m.height(lines: 9, scale: 53.0 / 17), 3 * m.height(lines: 9, scale: 53.0 / 51), accuracy: 1e-6)
        } }
        XCTAssertEqual(StoryTextMetrics(look: .paper, pal: .red).height(lines: 0, scale: 1), 0)
    }

    func testDepth() {
        let read = StoryTextFlow.depth(top: 330, height: 60, viewport: 800)
        XCTAssertEqual(read.opacity, 1); XCTAssertEqual(read.shift, 0); XCTAssertEqual(read.scale, 1)
        let low = StoryTextFlow.depth(top: 706, height: 60, viewport: 800)
        XCTAssertEqual(low.opacity, 0, accuracy: 1e-9); XCTAssertEqual(low.shift, 34, accuracy: 1e-9); XCTAssertEqual(low.scale, 0.9, accuracy: 1e-9)
        XCTAssertEqual(StoryTextFlow.depth(top: -30, height: 60, viewport: 800).opacity, 0.08, accuracy: 1e-9)
        // 最大字号：一段比屏幕还高，从头读到尾都是亮的
        for top in stride(from: 300.0, through: -1700, by: -50) { XCTAssertEqual(StoryTextFlow.depth(top: top, height: 2400, viewport: 800).opacity, 1, accuracy: 1e-9) }
    }

    func testAppears() {
        XCTAssertFalse(StoryTextFlow.appears(top: 780, height: 100, viewport: 800)); XCTAssertTrue(StoryTextFlow.appears(top: 760, height: 100, viewport: 800))
        XCTAssertTrue(StoryTextFlow.appears(top: 400, height: 5000, viewport: 800), "比屏幕高的段落也要出来")
        XCTAssertFalse(StoryTextFlow.appears(top: -200, height: 100, viewport: 800)); XCTAssertFalse(StoryTextFlow.appears(top: 900, height: 100, viewport: 800))
    }

    func testFindsGlyphs() {
        let p = TextTimelineTests.plan("雨停了，雨又下", per: 4)
        XCTAssertEqual(p.box(at: 5), .init(x: 16, y: 30, width: 16, height: 30))
        XCTAssertNil(p.box(at: 7)); XCTAssertNil(p.box(at: -1))
        XCTAssertEqual(p.boxes(of: "雨", nth: 1).first?.y, 30); XCTAssertEqual(p.boxes(of: "雨", nth: 2), [])
        XCTAssertEqual(p.boxes(of: "，雨").map(\.y), [0, 30], "跨行也找得到"); XCTAssertEqual(p.boxes(of: ""), []); XCTAssertEqual(p.boxes(of: "雨停了，雨又下雨"), [])
    }
}

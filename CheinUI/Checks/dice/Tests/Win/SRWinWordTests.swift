import XCTest
@testable import L22StoryRun

/// 输赢大字：写什么、什么时候来、停多久、放哪。数从 vectors/WinWord.json 抄几条关键的，全部在 node/WinWord.mjs 里对。
final class SRWinWordTests: XCTestCase {
    private func card(_ n: Int, _ total: Int, _ passed: Bool, lucky: Bool = false) -> DGReceipt {
        DGReceipt(natural: n, total: total, passed: passed, lucky: lucky, critical: n == 20, rerolled: false, after: DGStats(hp: 3, stamina: 5, luck: 0))
    }

    func testWhatItSays() {
        let win = SRWinWord(receipt: card(12, 12, true), need: 11), lose = SRWinWord(receipt: card(4, 10, false), need: 16)
        XCTAssertEqual([win.text, win.note, win.spoken], ["你赢了！", "12 比 11", "你赢了，12 比 11"])
        XCTAssertEqual([lose.text, lose.note, lose.spoken], ["你输了", "10 比 16", "你输了，10 比 16"])
        XCTAssertEqual(SRWinWord(receipt: card(20, 20, true), need: 22).note, "掷出 20")
        let lucky = SRWinWord(receipt: card(2, 2, true, lucky: true), need: 16)
        XCTAssertEqual([lucky.text, lucky.note, lucky.spoken], ["你赢了！", "", "你赢了"], "幸运赢不写比分")
    }

    /// 照 SRRunVerdict 那一圈走一遍。ends：光演完；返回什么时候开始退、什么时候放行。
    private func walk(ends: Double, hurried: Bool = false, passed: Bool = true) -> (left: Double, free: Double) {
        let own = SRWinWord.enter + SRWinWord.rest
        var leaving: Double? = ends > own ? own : nil, now = ends   // 光演得久，它停够了自己先退
        while true {
            let w = SRWinWord.wait(now: now, shown: 0, leaving: leaving, hurried: hurried, passed: passed)
            if w.hides { leaving = now } else if w.seconds <= 0 { return (leaving ?? now, now) }
            now += 0.004
        }
    }

    /// 至少停 1.2 秒；按钮、纸条、它的下一句都等它退干净。
    func testStaysLongEnoughAndLeavesFirst() {
        for passed in [true, false] { for ends in [0.0, 0.9, 1.5, 1.6, 2.8] {
            let w = walk(ends: ends, passed: passed)
            XCTAssertGreaterThanOrEqual(w.left - SRWinWord.enter, 1.2 - 1e-9); XCTAssertGreaterThanOrEqual(w.free - w.left, SRWinWord.leave - 1e-9)
            XCTAssertLessThan(w.free, max(ends, SRWinWord.least) + 0.02, "不白等")
        } }
        XCTAssertEqual(walk(ends: 0.95, hurried: true).left, 0.95, accuracy: 0.01, "赢了点一下可以少停")
        XCTAssertGreaterThanOrEqual(walk(ends: 0.95, hurried: true, passed: false).left, 1.54 - 1e-9, "输了它正说着话，照样让人读完")
        XCTAssertEqual([SRWinWord.talk, SRWinWord.enter, SRWinWord.rest, SRWinWord.fast, SRWinWord.leave], [0.42, 0.34, 1.2, 0.6, 0.2])
    }

    /// 四种屏：不压骰子、不出屏；地方小字就小，最小 32。
    func testPlaceClearsTheDie() {
        for (height, bottom) in [(568.0, 0.0), (667, 0), (844, 34), (932, 34)] { for tier in SRWinTier.allCases { for y in [0.62, 0.68, 0.74] {
            let die = (x: 195.0, y: height * y, radius: 60.0), p = SRWinWord.place(tier: tier, die: die, rival: (x: 280, y: height * 0.45, radius: 48), height: height, bottom: bottom)
            XCTAssertGreaterThanOrEqual(p.y, die.y + die.radius + 11, "\(height) \(tier)"); XCTAssertTrue((32...60).contains(p.size))
            if p.size > 32 { XCTAssertLessThanOrEqual(p.y + p.height, height - bottom - 25) }
        } } }
        for tier in SRWinTier.allCases where tier != .crit && tier != .lucky {
            let plan = SRWinPlan.make(tier: tier, kind: .mid, total: tier.passed ? 16 : 12, need: 16, elapsed: 0.3, canReroll: false, reduced: false)
            XCTAssertEqual(SRWinLight.zoom(0, plan, full: false), tier.zoom)
        }
    }

    /// 输了不用红字；二十格都看得出赢和输用的是主题自己的墨色。
    func testNeverRed() {
        for look in DGLook.allCases { for palette in DGPalette.allCases { for passed in [true, false] {
            let c = SRGroundRGB(hex: SRWinWord.ink(look: look, palette: palette, passed: passed).color)
            XCTAssertLessThan(c.r - max(c.g, c.b), 40, "\(look) \(palette)")
        } } }
    }

    func testEntranceEndsInPlace() {
        for passed in [true, false] {
            let a = SRWinWord.pose(at: 0, passed: passed), b = SRWinWord.pose(at: .infinity, passed: passed)
            XCTAssertEqual(a.word.opacity, 0); XCTAssertEqual(a.note.opacity, 0)
            XCTAssertEqual([b.word.opacity, b.word.scale, b.word.y, b.note.opacity, b.note.y], [1, 1, 0, 1, 0])
            for i in 0...40 { XCTAssertLessThanOrEqual(SRWinWord.pose(at: Double(i) / 40 * 0.5, passed: passed).word.scale, 1 + 1e-9, "不过头") }
        }
        XCTAssertEqual(SRWinWord.pose(at: 0.25, passed: true).word.opacity, 1, "0.25 秒内看得见")
    }
}

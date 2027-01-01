import XCTest
import SRCore
import SRSkins
@testable import SRStory

/// 结局、纪念卡和网页对数。右边的数都是浏览器里量出来的（390 × 844）。
final class EndingCardWebTests: XCTestCase {
    private func near(_ c: RGBA, _ r: Double, _ g: Double, _ b: Double, within: Double = 1.01, _ tag: String = "", line: UInt = #line) {
        for (x, y) in [(c.r, r), (c.g, g), (c.b, b)] { XCTAssertEqual(x * 255, y, accuracy: within, tag, line: line) }
    }

    // MARK: 卡面

    func testFacesMatchTheWeb() {
        let star = StoryCardLook(.of(.stardust, .standard)), paper = StoryCardLook(.of(.paper, .standard)), cyber = StoryCardLook(.of(.cyber, .standard))
        XCTAssertEqual(star.fill, .glow(top: RGBA(0x1D1F26), edge: RGBA(0x08080A)))
        XCTAssertEqual(StoryCardLook(.of(.stardust, .red)).fill, star.fill)
        XCTAssertEqual(StoryCardLook(.of(.stardust, .white)).fill, .glow(top: RGBA(0xFFFFFF), edge: RGBA(0xE4E7ED)))
        guard case .flat(let sheet) = paper.fill, case .slope(let neon, let degrees) = cyber.fill else { return XCTFail() }
        near(sheet, 50.7, 48.9, 47.1)
        near(neon[0].color, 16, 53.6, 58.4); near(neon[1].color, 11, 11, 15); XCTAssertEqual(degrees, 160)
        XCTAssertEqual([star, paper, cyber, StoryCardLook(.of(.survival, .standard))].map(\.corner), [22, 6, 14, 22])
    }
    func testSurvivalGlassShowsTheSkyOnScreenAndTheGroundWhenShared() {
        let skin = Skin.of(.survival, .standard)
        guard case .slope(let sky, _) = StoryCardLook(skin).fill, case .flat(let shared) = StoryCardLook(skin, shared: true).fill else { return XCTFail() }
        near(sky[0].color, 67, 76, 96, within: 6, "卡顶"); near(sky[sky.count - 1].color, 52, 58, 71, within: 4, "卡底")
        near(shared, 54, 58, 61, within: 1.6)
        XCTAssertEqual(sky.map(\.at), sky.map(\.at).sorted()); XCTAssertEqual(sky.first?.at, 0); XCTAssertEqual(sky.last?.at, 1)
        XCTAssertEqual(StoryCardLook(skin).ink, RGBA(0xF2F5F4)); XCTAssertEqual(StoryCardLook(skin).mute.a, 0.7)
    }
    func testGradientLineRunsLikeCSS() {
        let l = StoryCardLook.line(degrees: 160, width: 300, height: 420)
        XCTAssertEqual(l.x0, 0.2165, accuracy: 0.001); XCTAssertEqual(l.y0, -0.0563, accuracy: 0.001)
        XCTAssertEqual(l.x1, 0.7835, accuracy: 0.001); XCTAssertEqual(l.y1, 1.0563, accuracy: 0.001)
        let down = StoryCardLook.line(degrees: 180, width: 300, height: 420)
        XCTAssertEqual(down.x0, 0.5, accuracy: 1e-9); XCTAssertEqual(down.y0, 0, accuracy: 1e-9); XCTAssertEqual(down.y1, 1, accuracy: 1e-9)
    }
    func testGlareFollowsTheTurn() {
        let rest = StoryCardGlare.place(angle: 0, lightX: 0.5, lightY: 0.5, width: 300, height: 420)
        XCTAssertEqual(rest.x, 0.5); XCTAssertEqual(rest.radius, 116.1, accuracy: 0.1)
        let back = StoryCardGlare.place(angle: 180, lightX: 0.5, lightY: 0.5, width: 300, height: 420)
        XCTAssertEqual(back.x, 0, accuracy: 1e-9, "背面的光在它自己的右边"); XCTAssertEqual(back.radius, 164.7, accuracy: 0.1)
        XCTAssertEqual(StoryCardGlare.place(angle: -540, lightX: 0.5, lightY: 0.5, width: 300, height: 420).x, 0, accuracy: 1e-9)
    }

    // MARK: 没写过话的那一句

    func testQuoteSizes() {
        XCTAssertEqual([(20, true), (21, true), (20, false), (21, false)].map { StoryCardWords.quoteSize(count: $0.0, dice: $0.1) }, [25, 19, 30, 24])
        for n in 1...44 { for dice in [true, false] {
            let l = StoryCardWords.quote(String(repeating: "字", count: n), dice: dice)
            XCTAssertEqual(l.scale, 1, "\(n) \(dice)"); XCTAssertEqual(l.lines.joined().count, n); XCTAssertEqual(l.lineHeight, l.size * 1.5)
        } }
        let long = StoryCardWords.quote(String(repeating: "字", count: 120), dice: true)
        XCTAssertLessThan(long.scale, 1); XCTAssertLessThanOrEqual(long.height * long.scale, 134.0001)
    }

    // MARK: 纪念卡一屏

    func testCardScreenMatchesTheWebWhenThereIsRoom() {
        // 390 × 844，上下安全区 47、34；加上 47 就是网页里的位置
        let l = StoryCardLayout(width: 390, height: 763, headingUnits: 7, secondaryUnits: [5, 7])
        XCTAssertEqual(l.scale, 1); XCTAssertEqual(l.button, 50); XCTAssertFalse(l.paired)
        XCTAssertEqual(47 + l.top + l.heading - l.headingText, 104, accuracy: 0.5, "通关")
        XCTAssertEqual(47 + l.top + l.heading + l.above, 190, accuracy: 0.5, "卡顶")
        XCTAssertEqual(l.total, 763, accuracy: 0.001)
        XCTAssertEqual(47 + 763 - StoryCardLayout.edge - l.buttons, 632, accuracy: 0.001, "第一颗按钮：离安全区底多留 8")
    }

    // MARK: 结局

    func testEndingBlocksMatchTheWeb() {
        let l = StoryEndingLayout(height: 844)
        XCTAssertEqual(l.solo(still: false), 844); XCTAssertEqual(l.solo(still: true), 640); XCTAssertEqual(l.ink, 330)
        // 滑到底：一屏里从上到下是最后几行和「收下纪念」
        let keep = 844 - l.keepBelow - StoryEndingLayout.keepHeight
        XCTAssertEqual(keep, 588); XCTAssertEqual(l.progress(top: keep), 1); XCTAssertEqual(l.progress(top: 804), 0)
        XCTAssertEqual(l.progress(top: 696), 0.5); XCTAssertEqual(StoryEndingLayout.opacity(0), 0.1); XCTAssertEqual(StoryEndingLayout.opacity(1), 1)
        XCTAssertEqual(l.tailAbove + l.tail + l.tailBelow + StoryEndingLayout.keepHeight + l.keepBelow, 844 + 78, accuracy: 0.001)
        let small = StoryEndingLayout(height: 647)
        XCTAssertEqual(small.progress(top: 647 - small.keepBelow - 44), 1, accuracy: 1e-9)
    }
    func testTailLeads() {
        let t = StoryEndingText.tail("一。二。三。"), won = StoryEndingShape(perfect: true, tail: t), lost = StoryEndingShape(perfect: false, tail: t)
        XCTAssertEqual((0..<3).map(won.lead), [1.75, 1.75, 1.6]); XCTAssertEqual(won.under, 34); XCTAssertEqual(lost.under, 0)
    }
    func testTailRowsBecomeAPlanForTheReveal() {
        let p = StoryEndingLine.plan(rows: ["灯还", "亮着。"], tracking: 0.5, lineHeight: 40) { _ in 20 }
        XCTAssertEqual(p.chars, Array("灯还亮着。")); XCTAssertEqual(p.lines.map(\.range), [0..<2, 2..<5]); XCTAssertEqual(p.lines[1].edges, [0, 20.5, 41, 61.5])
        for look in Look.allCases { XCTAssertGreaterThan(StoryTextTimeline(look: look, plan: p, speed: StoryTextPace.reading.speed(look: look, count: 5)).total, 0) }
    }
}

import SRCore
import SRSkins
import XCTest
@testable import SRStory

/// 故事页各处和网页对齐的数：手写、支线、站卡、恢复球、背包。数是在网页里量的，见 Checks/story/WEB-A2-i.md。
final class WebPartsTests: XCTestCase {
    private func skin(_ look: Look, _ pal: Palette = .standard) -> Skin { Skin.of(look, pal) }
    private func hex(_ c: RGBA) -> [Int] { [c.r, c.g, c.b].map { Int(($0 * 255).rounded()) } }

    // MARK: 手写
    func testInkIsNotTheThemeAccent() {
        XCTAssertEqual(hex(StoryInkPaint(skin(.cyber)).neon), [0xFF, 0x4A, 0x63])
        XCTAssertEqual(Set(Palette.allCases.map { hex(StoryInkPaint(skin(.cyber, $0)).neon) }).count, 5, "五种配色五种灯管")
        XCTAssertEqual(hex(StoryInkPaint(skin(.survival)).vein), [0xED, 0xBB, 0x5C])
        XCTAssertEqual(hex(StoryInkPaint(skin(.paper, .white)).vein), [0xB8, 0x84, 0x2B])
    }
    func testInkLeansToWhiteOnDarkAndBlackOnLight() {
        // 0xF2F2F0 往白里兑四分之一
        XCTAssertEqual(hex(StoryInkPaint(skin(.stardust)).ink), [245, 245, 244])
        let light = skin(.paper, .white); XCTAssertLessThan(StoryInkPaint(light).ink.r, light.ink.r)
    }
    func testMarkSitsOnTheFirstLine() {
        XCTAssertEqual(StoryEchoMetrics.markX + StoryEchoMetrics.markSize / 2, -14)
        XCTAssertEqual(StoryEchoMetrics.markY(scale: 1), 8.9, accuracy: 0.001)
        // 单独一行答案的中线在 15.2，记号中线差不到 1
        XCTAssertEqual(StoryEchoMetrics.markY(scale: 1) + 7, StoryEchoMetrics.answerLine / 2, accuracy: 1)
    }

    // MARK: 支线
    func testArrowRestsThenReachesFiveThenReturns() {
        for t in [0, 0.5, 1.42] { XCTAssertEqual(StorySideLook.arrow(at: t), 0) }
        XCTAssertEqual(StorySideLook.arrow(at: 2.6 * 0.72), 5, accuracy: 0.001)
        XCTAssertEqual(StorySideLook.arrow(at: 2.5999), 0, accuracy: 0.02)
        XCTAssertEqual(StorySideLook.arrow(at: 2.6 * 3 + 2), StorySideLook.arrow(at: 2), accuracy: 0.0001)
        for i in 0..<600 { XCTAssertTrue((0...5).contains(StorySideLook.arrow(at: Double(i) / 100))) }
        XCTAssertEqual(StorySideLook.arrow(at: .nan), 0)
    }
    func testCurveMatchesTheBrowser() {
        XCTAssertEqual(StoryCurve.ease(0.5), 0.8024, accuracy: 0.001)
        XCTAssertEqual(StoryCurve.ease(0.25), 0.4085, accuracy: 0.001)
        XCTAssertEqual(StoryCurve.ease(-1), 0); XCTAssertEqual(StoryCurve.ease(2), 1)
    }
    func testThreadColours() {
        for pal in Palette.allCases { XCTAssertEqual(hex(StorySideLook.thread(skin(.paper, pal))), [0xC0, 0x49, 0x2F]) }
        XCTAssertEqual(StorySideLook.thread(skin(.survival)), RGBA(0xFFFFFF))
        XCTAssertEqual(StorySideLook.thread(skin(.cyber)), skin(.cyber).accent)
        XCTAssertGreaterThanOrEqual(StorySideLook.line + StorySideLook.inset * 2, 44)
    }

    // MARK: 下一站
    func testStopCardAddsUpToTheWebHeight() {
        // 有地图、有地址：小地图露出 124 + 2 + 小字 16.8 + 6 + 站名 25.6 + 4 + 地址 18.8 + 8 + 点按区 44 + 14
        let all = StoryStopLayout(width: 358, scale: 1, hasMap: true).bodyTop + 2 + 16.8 + 6 + 25.6 + 4 + 18.8 + 8 + 44 + 14
        XCTAssertEqual(all, 263.2, accuracy: 0.1)
        XCTAssertEqual(StoryStopLayout(width: 358, scale: 1, hasMap: true).outset, 14)
        XCTAssertLessThan(StoryStopLayout(width: 358, scale: 3.12, hasMap: true).outset, 20, "字很大时页边只有 20，不能出屏")
    }
    func testActionsFitBesideTheObject() {
        let w = StoryStopLayout(width: 343 - (StoryStopLayout.textClear - StoryStopLayout.inset), scale: 1, hasMap: true)
        XCTAssertFalse(w.stacks(action: "我已到达", aside: "怎么走"))
    }
    func testStopCardColours() {
        XCTAssertEqual(StoryStopPaint(skin(.stardust)).fill, skin(.stardust).card)
        XCTAssertEqual(StoryStopPaint(skin(.survival)).fill, RGBA(0x161E28, 0.72))
        XCTAssertEqual(StoryStopPaint(skin(.survival, .white)).fill, RGBA(0xFFFFFF, 0.82))
        for pal in Palette.allCases { XCTAssertEqual(StoryStopPaint(skin(.cyber, pal)).fill, RGBA(0x0C0E1E, 0.82)) }
        XCTAssertNil(StoryStopPaint(skin(.paper)).hairline); XCTAssertNotNil(StoryStopPaint(skin(.paper, .red)).hairline)
        for look in [Look.stardust, .survival, .cyber] { XCTAssertNil(StoryStopPaint(skin(look)).shadow) }
    }
    func testCardWaitsUntilAFifthShows() {
        XCTAssertFalse(StoryStopEntry.begins(top: 800, height: 263, viewport: 844)); XCTAssertTrue(StoryStopEntry.begins(top: 780, height: 263, viewport: 844))
        XCTAssertFalse(StoryStopEntry.begins(top: 2000, height: 263, viewport: 844)); XCTAssertTrue(StoryStopEntry.begins(top: 0, height: 3000, viewport: 844))
    }

    // MARK: 恢复球
    func testBallWaitsForTheRightMoment() {
        XCTAssertNil(StoryHealSpot.cause([])); XCTAssertNil(StoryHealSpot.cause([.luck])); XCTAssertEqual(StoryHealSpot.cause([.sta, .hp]), .hp)
        XCTAssertEqual(StoryHealSpot.delay(.hp, inQuestion: true, reduced: false), 1.9)
        XCTAssertEqual(StoryHealSpot.delay(.hp, inQuestion: true, reduced: true), 0.5)
        XCTAssertEqual(StoryHealSpot.delay(.sta, inQuestion: false, reduced: false), 1.7)
        XCTAssertFalse(StoryHealSpot.opens(.hp, waited: 0.4, delay: 0.5, busy: false)); XCTAssertTrue(StoryHealSpot.opens(.hp, waited: 0.5, delay: 0.5, busy: true))
        XCTAssertFalse(StoryHealSpot.opens(.sta, waited: 30, delay: 1.7, busy: true)); XCTAssertTrue(StoryHealSpot.opens(.sta, waited: 60, delay: 1.7, busy: true))
        XCTAssertTrue(StoryHealSpot.opens(.sta, waited: 1.7, delay: 1.7, busy: false))
    }
    func testBallStartsInsideEveryPhone() {
        for w in [375.0, 390, 440] { let p = StoryHealSpot.start(width: w); XCTAssertGreaterThan(p.x, 15); XCTAssertLessThan(p.x, w - 15); XCTAssertEqual(p.y, 190) }
        XCTAssertEqual(StoryHealSpot.start(width: 390).x, 230)
    }

    // MARK: 背包
    func testButtonsPerTheme() {
        XCTAssertNil(StoryToolsFace(skin(.stardust)).keyRadius); XCTAssertEqual(StoryToolsFace(skin(.paper)).keyRadius, 2); XCTAssertEqual(StoryToolsFace(skin(.cyber)).keyRadius, 10)
        XCTAssertEqual(StoryToolsFace(skin(.paper)).primary.fill, skin(.paper).accent); XCTAssertEqual(StoryToolsFace(skin(.cyber)).primary.fill, skin(.cyber).accent)
        XCTAssertEqual([0, 6, 12, 13].map(StoryToolsFace.pips), [0, 6, 12, 0])
    }
    func testStampFlight() {
        let first = StoryStampFlight.pose(at: 0, dx: 150, dy: -380)
        XCTAssertEqual(first.opacity, 0); XCTAssertEqual(first.y, -60); XCTAssertEqual(first.scale, 1.35)
        let rest = StoryStampFlight.pose(at: 1.94, dx: 150, dy: -380)
        XCTAssertEqual(rest.scale, 1, accuracy: 0.01); XCTAssertEqual(rest.y, 0, accuracy: 0.1); XCTAssertEqual(rest.turn, -3, accuracy: 0.01)
        let away = StoryStampFlight.pose(at: StoryStampFlight.end, dx: 150, dy: -380)
        XCTAssertEqual(away.x, 150, accuracy: 1); XCTAssertEqual(away.y, -380, accuracy: 2); XCTAssertEqual(away.opacity, 0, accuracy: 0.02)
    }
    func testOnlyNewlyDoneStopsFly() {
        func read(_ done: Int, scope: String = "a") -> StoryToolsRead {
            StoryToolsRead(scope: scope, topic: "最后一件失物", stops: (1...3).map { StoryToolsStop(id: $0, name: "第\($0)站", done: $0 <= done) })
        }
        var g = StoryStampGains()
        g.take(read(1)); XCTAssertNil(g.showing, "第一次读到不发")
        g.take(read(2)); XCTAssertEqual(g.showing?.id, 2); g.take(read(2)); XCTAssertEqual(g.queue.count, 1)
        g.next(); g.take(read(2)); XCTAssertNil(g.showing)
        g.take(read(3, scope: "b")); XCTAssertNil(g.showing, "换了一局只记住")
    }
}

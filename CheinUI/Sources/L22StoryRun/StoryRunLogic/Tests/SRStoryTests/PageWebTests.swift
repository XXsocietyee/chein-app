import XCTest
import SRCore
import SRSkins
@testable import SRStory

/// 数字都从网页量来，见 `CheinUI/Checks/story/WEB-A2-L.md`。
final class PageWebTests: XCTestCase {
    private let page = StoryPageLayout(width: 390, height: 844, safeTop: 47, safeBottom: 34)

    // MARK: 顶栏后面的淡影

    /// 二十种里只有末世的三种要压；网页量出来是 .40、.12、.48；这里用配色表里天的第一格，黄配色算得 .08，差两步。
    func testShadeMatchesTheWeb() {
        let want: [Palette: Double] = [.red: 0.4, .yellow: 0.12, .blue: 0.48]
        for look in Look.allCases { for pal in Palette.allCases {
            let shade = StoryPageShade(Skin.of(look, pal))
            XCTAssertEqual(shade.amount, look == .survival ? want[pal] ?? 0 : 0, accuracy: 0.041, "\(look) \(pal)")
        } }
    }
    func testShadeStopsAtEnoughOrAtMost() {
        let ink = RGBA(0xF3E3E0), top = RGBA(0x99A6B4), shade = StoryPageShade(top: top, ink: ink)
        XCTAssertEqual(shade.amount, 0.4, accuracy: 1e-9); XCTAssertTrue(shade.isBlack)
        XCTAssertEqual(StoryPageShade(top: RGBA(0x808080), ink: RGBA(0x7F7F7F)).amount, 0.6, accuracy: 0.021, "怎么压都不够，到 .6 为止")
        XCTAssertFalse(StoryPageShade(top: RGBA(0x333333), ink: RGBA(0x111111)).isBlack)
    }
    func testShadeFade() {
        let shade = StoryPageShade(top: RGBA(0x99A6B4), ink: RGBA(0xF3E3E0))
        XCTAssertEqual(shade.opacity(at: 0), shade.amount); XCTAssertEqual(shade.opacity(at: 96), shade.amount)
        XCTAssertEqual(shade.opacity(at: 143), shade.amount / 2, accuracy: 1e-9)
        XCTAssertEqual(shade.opacity(at: 190), 0); XCTAssertEqual(shade.opacity(at: 400), 0)
    }

    // MARK: 章名

    func testTitleTop() {
        XCTAssertEqual(page.titleTop, 226.2, accuracy: 1e-9)
        for size in [(375.0, 667.0, 20.0), (393, 852, 59), (440, 956, 62), (852, 393, 0)] {
            for sealed in [false, true] {
                let l = StoryPageLayout(width: size.0, height: size.1, safeTop: size.2, safeBottom: 34, sealed: sealed)
                XCTAssertGreaterThan(l.titleTop, l.fadeTop, "不压顶栏")
            }
        }
    }
    /// 名字高 53.2，按钮 64：居中差 5.4。走的起点加终点正好接上，不跳。
    func testCarryStartsWhereTheNameWas() {
        let row = page.height - page.nextBottom - 64
        let name = StoryCarry.nameTop(rowTop: row, rowHeight: 64, nameHeight: 53.2)
        XCTAssertEqual(row, 388, accuracy: 1e-9); XCTAssertEqual(name, 393.4, accuracy: 1e-9)
        let rest = page.titleTop + 122
        XCTAssertEqual(rest + StoryCarry.start(from: name, to: rest, height: 844, reduced: false), name, accuracy: 1e-9)
        XCTAssertEqual(StoryCarry.nameTop(rowTop: 100, rowHeight: 80, nameHeight: 80), 100, "名字换行后撑满")
    }

    // MARK: 一章打开

    /// 章名第一帧就在最后的位置：没有上一章可走时，一格都不挪。
    func testTitleStandsWhereItEnds() {
        XCTAssertEqual(StoryCarry.start(from: nil, to: page.titleTop, height: 844, reduced: false), 0)
        for look in Look.allCases { XCTAssertEqual(StoryPageOpening.dim(look), look == .paper ? 1 : 0.45, "天气只压暗，不关") }
        // 距离那行字晚一点才来，标题也不许被顶下去
        for (w, h, top) in [(320.0, 568.0, 20.0), (375, 667, 20), (375, 812, 50), (390, 844, 47), (393, 852, 59), (402, 874, 62), (440, 956, 62)] {
            let tops = [false, true].map { StoryPageLayout(width: w, height: h, safeTop: top, safeBottom: 34, hud: StoryHudLayout(scale: 1).height(hasLabel: $0)).titleTop }
            XCTAssertEqual(tops[0], tops[1], accuracy: 0.5, "\(w)")
        }
    }
    /// 封面 27 号居中，标题 24 号靠左：起点和封面那行正中对正中，大小一样。
    func testTitleWalksFromTheGate() {
        let step = StoryTitleStep(from: (195, 755, 108), to: (30, 254, 96, 31.2))
        XCTAssertEqual(step.scale, 1.125, accuracy: 1e-9)
        XCTAssertEqual(step.x + 96 * step.scale / 2, 195, accuracy: 1e-9); XCTAssertEqual(step.y + 31.2 * step.scale / 2, 755, accuracy: 1e-9)
        XCTAssertEqual(StoryTitleStep(from: (195, 755, 330), to: (30, 254, 60, 62)).scale, 1.4, "换行不一样时不撑破屏幕")
    }
    func testOpeningTimes() {
        XCTAssertEqual(StoryPageOpening.hold(isLight: false, writing: 5), 1.4, accuracy: 1e-9)
        XCTAssertEqual(StoryPageOpening.hold(isLight: true, writing: 0.5), 1.06, accuracy: 1e-9)
        XCTAssertEqual(StoryPageOpening.restDelay(0), 0.16, accuracy: 1e-9)
        XCTAssertEqual(StoryPageOpening.restDelay(8), 0.48, accuracy: 1e-9); XCTAssertEqual(StoryPageOpening.restDelay(30), 0.48, accuracy: 1e-9)
    }

    // MARK: 停在哪

    /// 没做完的那张卡就是底：网页上它的下沿离屏幕底 187～192。
    func testChapterEndsAtTheUnfinishedStop() {
        var l = page; l.dock = StoryPageLayout.petDock
        XCTAssertEqual(l.endSpace(after: 0), 194, accuracy: 1e-9); XCTAssertEqual(l.endSpace(after: 40), 154, accuracy: 1e-9)
        for dock in [0.0, StoryPageLayout.listenDock, StoryPageLayout.petDock] {
            l.dock = dock
            XCTAssertGreaterThanOrEqual(l.endSpace(after: 0), l.fadeBottom, "最后一样东西滑到底要看得清")
            XCTAssertGreaterThanOrEqual(l.endSpace(after: 500), 0)
        }
    }
    func testBackAndToldRest() {
        XCTAssertEqual(page.toldBottom, 520, accuracy: 1e-9)
        XCTAssertGreaterThan(StoryPageLayout.backTop, page.fadeTop)
    }

    // MARK: 行

    func testDoneStops() {
        func stop(_ id: Int, _ state: StoryStop.State) -> StoryBlock { StoryBlock(id: "s\(id)", kind: .stop(StoryStop(id: id, name: "旧物柜台", state: state))) }
        XCTAssertEqual(StoryPageFlow.doneStops([stop(1, .done(.none)), stop(2, .arrived), stop(3, .done(.text("伞")))]), [1, 3])
    }
    func testFoldAfterEveryFourthLine() {
        var blocks = (1...9).map { StoryBlock(id: "\($0)", kind: .text("第\($0)句")) }
        blocks.insert(StoryBlock(id: "i", kind: .image(nil, alt: "收音机", aspect: 4 / 3)), at: 2)
        XCTAssertEqual(StoryPageFold.rows(StoryPageFlow.rows(blocks)), ["4", "8"])
        XCTAssertEqual(StoryPageFold.rows(StoryPageFlow.rows(Array(blocks.prefix(3)))), [])
    }
    func testPaperCurl() {
        var curl = StoryPaperCurl(), y = 0.0, t = 0.0
        curl.step(offset: 0, at: 0); XCTAssertTrue(curl.isFlat)
        for _ in 0..<30 { y += 40; t += 1.0 / 60; curl.step(offset: y, at: t) }
        XCTAssertGreaterThan(curl.bottom, 0.9); XCTAssertLessThan(curl.top, 0.01); XCTAssertLessThanOrEqual(curl.lift, 0.9)
        for _ in 0..<120 { t += 1.0 / 60; curl.step(offset: y, at: t) }
        XCTAssertTrue(curl.isFlat, "停下来就平了")
        for _ in 0..<30 { y -= 40; t += 1.0 / 60; curl.step(offset: y, at: t) }
        XCTAssertGreaterThan(curl.top, 0.9)
    }
}

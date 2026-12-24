import SRCore
import SRSamples
import SRSkins
import XCTest
@testable import SRStory

/// 弹层外形、收藏那一枚、我的状态：和网页量出来的数对。
final class ToolsWebTests: XCTestCase {
    private func face(_ look: Look, _ pal: Palette = .standard) -> StorySheetFace { StorySheetFace(Skin.of(look, pal)) }

    // MARK: 弹层
    func testFourShapes() {
        XCTAssertEqual(Look.allCases.map { face($0).radius }, [34, 0, 34, 22])
        XCTAssertEqual(face(.stardust).fill, [RGBA(0x0C0D14, 0.46)]); XCTAssertEqual(face(.stardust, .white).fill, [RGBA(0x0C0D14, 0.68)])
        XCTAssertEqual(face(.survival).fill, [RGBA(0x1E2630, 0.62)]); XCTAssertEqual(face(.cyber).fill, [RGBA(0x1C1D22), RGBA(0x131418)])
        XCTAssertEqual(face(.cyber).material, .card(stripe: 5)); XCTAssertEqual(face(.paper).grab, .init(width: 46, height: 2, radius: 0)); XCTAssertEqual(face(.cyber).closeRadius, 10)
        guard case .paper = face(.paper).material else { return XCTFail() }
    }
    func testInkInTheSheetIsNotThePages() {
        for pal in Palette.allCases { XCTAssertEqual(StorySheetFace.dress(Skin.of(.stardust, pal)).ink, RGBA(0xFFFFFF), "浅色星尘的弹层也是白字") }
        let storm = StorySheetFace.dress(Skin.of(.survival, .standard)), haze = StorySheetFace.dress(Skin.of(.survival, .white)), paper = StorySheetFace.dress(Skin.of(.paper, .standard))
        XCTAssertEqual(storm.primary.fill, RGBA(0xFFFFFF)); XCTAssertEqual(storm.primary.ink, RGBA(0x14202B)); XCTAssertEqual(haze.primary.fill, RGBA(0x1B1F24)); XCTAssertTrue(haze.isLight)
        XCTAssertEqual(paper.ink, Skin.of(.paper, .standard).ink); XCTAssertEqual(StoryToolsFace(paper).primary.fill, Skin.of(.paper, .standard).accent)
        XCTAssertEqual(StoryToolsFace(storm).tab, RGBA(0xF2F5F4)); XCTAssertEqual(StoryToolsFace(StorySheetFace.dress(Skin.of(.stardust, .standard))).tabInk, RGBA(0x0B0B10))
    }
    func testHeightFollowsTheContent() {
        // 网页的线索卡：整块 478.5，底下再留 8；系统自己会加上安全区 34。
        XCTAssertEqual(StorySheetFace.height(content: 465.5, grab: face(.stardust).grab, safeBottom: 34), 452.5, accuracy: 0.001)
        XCTAssertEqual(StorySheetFace.height(content: 0, grab: face(.paper).grab, safeBottom: 34), 120)
    }
    func testTornEdgeStaysInsideAndDoesNotJump() {
        for h in [300, 478.5, 702, 900] {
            let edge = StoryTornEdge.path(width: 374, height: h)
            for p in edge { let d = min(p.x, p.y, 374 - p.x, h - p.y); XCTAssertGreaterThanOrEqual(d, 0.39); XCTAssertLessThanOrEqual(d, 3.01) }
            for (a, b) in zip(edge, edge.dropFirst()) { XCTAssertLessThan(((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot(), 6.5) }
        }
        XCTAssertEqual(Array(StoryTornEdge.path(width: 374, height: 400).prefix(120)), Array(StoryTornEdge.path(width: 374, height: 700).prefix(120)), "拉高的时候上边不变")
        XCTAssertEqual(StoryTornEdge.path(width: 8, height: 8).count, 4); XCTAssertEqual(StoryTornEdge.rough(width: 330, height: 50).count, 28)
    }

    // MARK: 收藏
    func testStampSizes() {
        XCTAssertEqual(StoryStampSize(.paper, big: true).unit * 9, 135); XCTAssertEqual(StoryStampSize(.paper, big: true).unit * 11, 165); XCTAssertEqual(StoryStampSize(.paper, big: false).unit * 9, 72)
        XCTAssertEqual(StoryStampSize(.stardust, big: false).unit * 136, 68); XCTAssertEqual(StoryStampSize(.survival, big: false).unit * 124, 64.48, accuracy: 0.001); XCTAssertEqual(StoryStampSize(.cyber, big: false).unit * 204, 93.84, accuracy: 0.001)
        XCTAssertEqual(StoryPinSky(.standard), .storm); XCTAssertEqual(StoryPinSky(.yellow), .clear)
    }
    /// 数是网页 `tokEl` 原来那几行在 node 里跑出来的。
    func testStarsAreTheWebsStars() {
        let c = StoryStarChart(index: 0, name: "失物柜台")
        let want = [(74.47, 39.12, 2.1), (72.95, 58.72, 1.464), (51.82, 67.79, 1.168), (21.39, 59.25, 1.113), (40.34, 43.52, 1.607)]
        XCTAssertEqual(c.stars.count, want.count)
        for (s, w) in zip(c.stars, want) { XCTAssertEqual(s.x, w.0, accuracy: 0.006); XCTAssertEqual(s.y, w.1, accuracy: 0.006); XCTAssertEqual(s.r, w.2, accuracy: 0.0006) }
        XCTAssertEqual(c.branch[1].x, 55.13, accuracy: 0.006); XCTAssertEqual(c.branch[1].y, 47.65, accuracy: 0.006); XCTAssertEqual(c.dust.count, 14)
    }
    func testMarkAndBump() {
        XCTAssertEqual(StoryToolsFace.press(0.5), 1.0794, accuracy: 0.001); XCTAssertEqual(StoryToolsFace.pop(0.5), 1.1407, accuracy: 0.001); XCTAssertEqual(StoryToolsFace.draw(0.5), 0.9222, accuracy: 0.001)
        XCTAssertEqual(StoryToolsFace.press(0), 0); XCTAssertEqual(StoryToolsFace.press(1), 1)
        for (t, v) in [(0, 1.25), (0.05, 1.1833), (0.1, 1.0499), (0.2, 0.8998), (0.4, 1.0401), (1.2, 1.001)] { XCTAssertEqual(StoryStampFlight.bump(at: t), v, accuracy: 0.001) }
        XCTAssertEqual(StoryStampFlight.part(0.4, delay: 0.15, over: 1), 0.25, accuracy: 0.0001); XCTAssertEqual(StoryStampFlight.part(9, over: 1), 1)
    }
    func testTicketsCountChapters() {
        func stop(_ id: Int, _ chapter: String) -> StoryToolsStop { StoryToolsStop(id: id, name: "站", chapterID: chapter, done: true) }
        XCTAssertEqual(StoryStamp.all(StoryToolsRead(scope: "a", topic: "b", stops: [stop(1, "x"), stop(2, "x"), stop(3, "y")])).map(\.chapter), [1, 1, 2])
        let cover = URL(string: "file:///y.jpg")!, all = StoryStamp.all(StoryToolsRead(scope: "a", topic: "b", stops: [stop(1, "x"), stop(3, "y")], covers: ["y": cover]))
        XCTAssertEqual(all.map(\.cover), [nil, cover]); XCTAssertEqual(all.map(\.photo), [nil, nil], "配图不算拍过的照片")
    }

    // MARK: 我的状态、人物表、设置
    func testStatusOnlySaysWhatTheServerSaid() {
        var run = Samples.run("走故事"); run.stat = RunStats(hp: 5, sta: 5, luck: 1); run.tally.first = 1
        run.log = [RunLog(k: .sta, n: -1, why: "stop", text: "走到 -1"), RunLog(k: .hp, n: -1, why: "x"), RunLog(k: .hp, n: 1, why: "x", text: " ")]
        let stops = (1...4).map { StoryToolsStop(id: $0, name: "站", done: $0 < 3) }
        let read = StoryToolsRead(scope: "a", topic: "b", stops: stops, run: run), v = StoryStatusView(read)
        XCTAssertEqual(v?.bars.map(\.value), [5, 5, 1]); XCTAssertEqual(v?.changes, ["走到 -1"]); XCTAssertEqual(v?.done, 2)
        XCTAssertEqual(v?.radar[3] ?? 0, 0.5, accuracy: 0.001); XCTAssertEqual(v?.radar[4] ?? 0, 0.65, accuracy: 0.001); XCTAssertTrue(read.offers(.status))
        XCTAssertNil(StoryStatusView(StoryToolsRead(scope: "a", topic: "b", stops: stops)), "没有掷骰就没有这一张")
        let top = StoryStatusView.corner(0, 1), low = StoryStatusView.corner(3, 1.22)
        XCTAssertEqual(top.x, 50, accuracy: 0.001); XCTAssertEqual(top.y, 12, accuracy: 0.001); XCTAssertEqual(low.x, 22.75, accuracy: 0.001); XCTAssertEqual(low.y, 87.506, accuracy: 0.001)
    }
    func testCastAndSettingsOnlyWhenGiven() {
        var read = StoryToolsRead(scope: "a", topic: "b", stops: []); XCTAssertFalse(read.offers(.cast)); XCTAssertFalse(read.offers(.settings)); XCTAssertFalse(read.offers(.status))
        read.people = [.init(id: "1", name: "船长")]; read.settings = [.init(.motion, isOn: true)]; XCTAssertTrue(read.offers(.cast)); XCTAssertTrue(read.offers(.settings))
        XCTAssertNil(StoryToolsAct.set(.motion, false).run, "开关不进这一局")
    }
}

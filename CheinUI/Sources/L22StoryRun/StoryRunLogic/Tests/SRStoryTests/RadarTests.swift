import XCTest
@testable import SRStory

/// 小雷达。数字从网页量来，见 `CheinUI/Checks/story/WEB-A2-V.md`。坐标都是编的。
final class RadarTests: XCTestCase {
    private let here = StoryGeo(latitude: 40, longitude: -74)
    /// 离 `here` 往北、往东各几米。
    private func off(north: Double, east: Double) -> StoryGeo {
        let degree = 6_378_137 * Double.pi / 180
        return StoryGeo(latitude: 40 + north / degree, longitude: -74 + east / degree / cos(40 * Double.pi / 180))
    }
    /// 界面上转过以后落在哪：顺时针转 `turn` 度。
    private func shown(_ p: StoryRadarPoint, _ scene: StoryRadarScene) -> StoryRadarPoint {
        let a = scene.turn * .pi / 180
        return StoryRadarPoint(x: p.x * cos(a) - p.y * sin(a), y: p.x * sin(a) + p.y * cos(a))
    }
    private func scene(_ stop: StoryGeo, _ route: [StoryGeo] = [], heading: Double? = nil) throws -> StoryRadarScene {
        try XCTUnwrap(StoryRadarScene(StoryRadarSpot(player: here, stop: stop, route: route, heading: heading)))
    }

    // MARK: 出不出

    func testTap() {
        let ready = StoryRadarSpot(player: here, stop: here)
        XCTAssertEqual(StoryRadarRule.tap(isOpen: false, spot: ready), .grow)
        XCTAssertEqual(StoryRadarRule.tap(isOpen: true, spot: ready), .map)
        for spot in [nil, StoryRadarSpot(), StoryRadarSpot(player: here), StoryRadarSpot(stop: here), StoryRadarSpot(player: here, stop: StoryGeo(latitude: .nan, longitude: 0)),
                     StoryRadarSpot(player: StoryGeo(latitude: 91, longitude: 0), stop: here)] {
            XCTAssertEqual(StoryRadarRule.tap(isOpen: false, spot: spot), .map)
            XCTAssertEqual(StoryRadarRule.tap(isOpen: true, spot: spot), .map)
            XCTAssertNil(spot.flatMap { StoryRadarScene($0) })
        }
    }

    // MARK: 落在哪

    func testPlaces() throws {
        let north = try scene(off(north: 160, east: 0)).stop, east = try scene(off(north: 0, east: 160)).stop
        XCTAssertEqual(north.x, 0, accuracy: 1e-6); XCTAssertEqual(north.y, -55, accuracy: 1e-6)
        XCTAssertEqual(east.x, 55, accuracy: 1e-6); XCTAssertEqual(east.y, 0, accuracy: 1e-6)
        XCTAssertTrue(try scene(off(north: 300, east: 0)).isStopNear); XCTAssertFalse(try scene(off(north: 320, east: 0)).isStopNear)
    }
    func testAcrossTheDateLine() {
        let p = StoryRadarScene.place(StoryGeo(latitude: 0, longitude: -179.9995), around: StoryGeo(latitude: 0, longitude: 179.9995))
        XCTAssertEqual(p.x, 111.32 * StoryRadarLayout.pointsPerMetre, accuracy: 0.1)
    }

    // MARK: 哪边朝上

    func testHeadingIsUp() throws {
        let s = try scene(off(north: 0, east: 160), [here, off(north: 100, east: 0)], heading: 90)
        XCTAssertEqual(s.facing, 90, "手机的朝向比路的方向先用")
        let stop = shown(s.stop, s), n = shown(StoryRadarPoint(x: 0, y: -55), s)
        XCTAssertEqual(stop.x, 0, accuracy: 1e-6); XCTAssertEqual(stop.y, -55, accuracy: 1e-6)
        XCTAssertEqual(n.x, -55, accuracy: 1e-6, "朝东时北在左边"); XCTAssertEqual(n.y, 0, accuracy: 1e-6)
        XCTAssertEqual(try scene(here, heading: -90).facing, 270); XCTAssertEqual(try scene(here, heading: 725).facing, 5)
    }
    func testRouteIsUpWithoutHeading() throws {
        let ways: [(Double, Double, Double)] = [(100, 0, 0), (0, 100, 90), (-100, 0, 180), (0, -100, 270)]
        for (north, east, facing) in ways {
            let s = try scene(off(north: north, east: east), [here, off(north: north, east: east)], heading: .nan)
            XCTAssertEqual(try XCTUnwrap(s.facing), facing, accuracy: 1e-6)
        }
    }
    func testNorthIsUpWithoutEither() throws {
        let s = try scene(off(north: 0, east: 100))
        XCTAssertNil(s.facing); XCTAssertEqual(s.turn, 0); XCTAssertEqual(s.line, [], "没有路就不画线")
        XCTAssertEqual(try scene(here, [here, here]).line, [])
    }

    // MARK: 线从脚下开始

    func testLineStartsAtThePlayer() {
        func p(_ x: Double, _ y: Double) -> StoryRadarPoint { StoryRadarPoint(x: x, y: y) }
        let middle = StoryRadarScene.ahead([p(-40, 3), p(40, 3), p(40, 60)])
        XCTAssertEqual(middle.line, [p(0, 3), p(40, 3), p(40, 60)]); XCTAssertEqual(middle.facing, 90)
        let corner = StoryRadarScene.ahead([p(-40, 0), p(0, 0), p(0, -40)])
        XCTAssertEqual(corner.line, [p(0, 0), p(0, -40)]); XCTAssertEqual(corner.facing, 0, "正好在拐角上，算下一截的")
        XCTAssertEqual(StoryRadarScene.ahead([p(10, 0), p(50, 0)]).line, [p(10, 0), p(50, 0)], "还没走到路上")
        XCTAssertEqual(StoryRadarScene.ahead([p(-50, 0), p(-10, 0)]).facing, 90, "走过头了，方向还是最后一截的")
        let back = StoryRadarScene.ahead([p(-40, 0), p(40, 0), p(-40, 0)])
        XCTAssertEqual(back.line, [p(0, 0), p(40, 0), p(-40, 0)], "来回走同一条路，不跳到回来的那一截")
    }

    // MARK: 网页的数

    func testWebNumbers() {
        XCTAssertEqual(StoryRadarLayout.size * StoryRadarLayout.from, StoryHudLayout.compass, accuracy: 0.3, "从罗盘的大小长出来")
        XCTAssertEqual(StoryRadarLayout.line, 8.1, accuracy: 1e-9); XCTAssertEqual(StoryRadarLayout.casing, 9.75, accuracy: 1e-9)
        XCTAssertEqual(StoryRadarLayout.foldX, 124); XCTAssertEqual(StoryRadarLayout.foldY, 121)
        XCTAssertGreaterThanOrEqual(StoryRadarLayout.ground, StoryRadarLayout.size * 2.0.squareRoot())
        XCTAssertEqual(StoryRadarLayout.pulse(at: 0).radius, 10); XCTAssertEqual(StoryRadarLayout.pulse(at: 0.65).radius, 21, accuracy: 1e-9)
        XCTAssertEqual(StoryRadarLayout.pulse(at: 0.65).alpha, 0.5, accuracy: 1e-9)
    }
    /// 雷达开着，标准字号四种宽度右边还是一行；字最大时进度才挪下去。
    func testRowBesideTheRadar() {
        let progress = StoryHudProgress(done: 3, total: 8)
        for width in [375.0, 393, 402, 440] { XCTAssertFalse(StoryHudLayout(scale: 1).stacks(width: width, label: "140 米", progress: progress, buttons: 3, isRadar: true)) }
        XCTAssertTrue(StoryHudLayout(scale: 1.4).stacks(width: 375, label: "140 米", progress: StoryHudProgress(done: 10, total: 12), buttons: 3, isRadar: true))
    }
    func testSpoken() {
        XCTAssertEqual(StoryRadarRule.spoken(.metres(140), english: false), "地图，离下一站 140 米")
        XCTAssertEqual(StoryRadarRule.spoken(.metres(140), english: true), "Map, 140 metres to the next stop")
        XCTAssertEqual(StoryRadarRule.spoken(nil, english: false), "地图")
    }
}

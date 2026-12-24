import XCTest
@testable import SRStory

/// 点小雷达打开的导航卡。数字从网页量来，见 `CheinUI/Checks/story/WEB-A2-W.md`。坐标都是编的。
final class NavTests: XCTestCase {
    private let here = StoryGeo(latitude: 40, longitude: -74)
    private let width = 330.0, height = 440.0
    private func off(north: Double, east: Double) -> StoryGeo {
        let degree = 6_378_137 * Double.pi / 180
        return StoryGeo(latitude: 40 + north / degree, longitude: -74 + east / degree / cos(40 * Double.pi / 180))
    }
    private func words(_ guide: StoryNavGuide) -> StoryNavWords { StoryNavWords(guide, english: false) }
    private func frame(_ stop: StoryGeo, _ mode: StoryNavMode) throws -> StoryNavFrame { try frame(stop, [], mode) }
    private func frame(_ stop: StoryGeo, _ route: [StoryGeo] = [], heading: Double? = nil, _ mode: StoryNavMode) throws -> StoryNavFrame {
        try XCTUnwrap(StoryNavFrame(StoryRadarSpot(player: here, stop: stop, route: route, heading: heading), mode: mode, width: width, height: height))
    }

    // MARK: 写什么字

    func testTurnWithStreet() {
        let w = words(StoryNavGuide(turn: StoryNavTurn(.left, metres: 80, street: "某路"), metres: 140, minutes: 2, name: "旧物柜台"))
        XCTAssertEqual(w.way, .left); XCTAssertEqual(w.title, "80 米后左转"); XCTAssertEqual(w.detail, "进入 某路")
        XCTAssertEqual(w.left, "140 米"); XCTAssertEqual(w.rest, "约 2 分钟 · 旧物柜台")
        XCTAssertEqual(words(StoryNavGuide(turn: StoryNavTurn(.right, metres: 5))).title, "5 米后右转")
        XCTAssertEqual(words(StoryNavGuide(turn: StoryNavTurn(.straight, metres: 5))).title, "5 米后直行")
    }
    func testTurnWithoutStreetSaysTheStop() {
        for street in [nil, "", "  "] {
            XCTAssertEqual(words(StoryNavGuide(turn: StoryNavTurn(.right, metres: 80, street: street), metres: 140, name: "旧物柜台")).detail, "旧物柜台")
        }
    }
    func testNoTurnSaysArrive() {
        let w = words(StoryNavGuide(metres: 140, name: "旧物柜台"))
        XCTAssertEqual(w.way, .arrive); XCTAssertEqual(w.title, "140 米后到达"); XCTAssertEqual(w.detail, "旧物柜台")
        XCTAssertEqual(w.left, "140 米"); XCTAssertEqual(w.rest, "旧物柜台", "没有分钟就不写分钟")
        let last = words(StoryNavGuide(turn: StoryNavTurn(.arrive, metres: 30, street: "某路"), name: "旧物柜台"))
        XCTAssertEqual(last.title, "30 米后到达"); XCTAssertEqual(last.detail, "旧物柜台"); XCTAssertEqual(last.left, "30 米")
    }
    func testNothingKnown() {
        let w = words(StoryNavGuide(minutes: 2, name: "旧物柜台"))
        XCTAssertEqual(w.title, "前往下一站"); XCTAssertEqual(w.detail, "旧物柜台")
        XCTAssertNil(w.left); XCTAssertNil(w.rest, "没有距离，分钟也不写")
        XCTAssertNil(words(StoryNavGuide()).detail)
    }
    func testTurnButNoDistanceLeft() {
        let w = words(StoryNavGuide(turn: StoryNavTurn(.left, metres: 80), name: "旧物柜台"))
        XCTAssertEqual(w.title, "80 米后左转"); XCTAssertNil(w.left, "80 米是到拐角的，不当成剩余的写"); XCTAssertEqual(w.rest, "旧物柜台")
    }
    func testNumbersStayInRange() {
        let w = words(StoryNavGuide(metres: -3, minutes: 0))
        XCTAssertEqual(w.title, "0 米后到达"); XCTAssertEqual(w.rest, "约 1 分钟")
    }
    func testFilled() {
        let g = StoryNavGuide(metres: 120).filled(metres: 140, name: "旧物柜台")
        XCTAssertEqual(g.metres, 120); XCTAssertEqual(g.name, "旧物柜台"); XCTAssertEqual(StoryNavGuide().filled(metres: 140, name: nil).metres, 140)
    }

    // MARK: 出哪一张

    func testTap() {
        let ready = StoryRadarSpot(player: here, stop: here)
        XCTAssertEqual(StoryRadarRule.tap(isOpen: false, spot: ready, hasSheet: true), .grow)
        XCTAssertEqual(StoryRadarRule.tap(isOpen: true, spot: ready, hasSheet: true), .sheet)
        XCTAssertEqual(StoryRadarRule.tap(isOpen: true, spot: ready), .map)
        let blind: [StoryRadarSpot?] = [nil, StoryRadarSpot(), StoryRadarSpot(stop: ready.stop), StoryRadarSpot(player: ready.player)]
        for spot in blind {
            for isOpen in [false, true] { XCTAssertEqual(StoryRadarRule.tap(isOpen: isOpen, spot: spot, hasSheet: true), .sheet, "没有坐标也出卡，故事还在") }
        }
        XCTAssertTrue(StoryRadarSpot(stop: ready.stop).hasStop, "只差玩家在哪儿，照样能导航过去")
        XCTAssertFalse(StoryRadarSpot(player: ready.player).hasStop)
    }

    // MARK: 跟随

    func testFollowTurnsTheMap() throws {
        for heading in [0.0, 90, 180, 270, 33] {
            let a = heading * .pi / 180
            let f = try frame(off(north: 100 * cos(a), east: 100 * sin(a)), heading: heading, .follow)
            XCTAssertEqual(f.heading, heading, accuracy: 1e-9); XCTAssertEqual(f.facing, 0)
            XCTAssertEqual(f.player.x, 0, accuracy: 1e-6); XCTAssertEqual(f.player.y, 73.5, accuracy: 1e-6, "人在正中下面 70 格乘 1.05")
            XCTAssertEqual(f.stop.x, 0, accuracy: 1e-3, "正前方的站在人的正上面"); XCTAssertEqual(f.stop.y, 73.5 - 65.625, accuracy: 1e-3)
        }
    }
    func testFollowCentreIsAhead() throws {
        let f = try frame(here, heading: 90, .follow), ahead = off(north: 0, east: 112)
        XCTAssertEqual(f.centre.latitude, ahead.latitude, accuracy: 1e-9); XCTAssertEqual(f.centre.longitude, ahead.longitude, accuracy: 1e-9)
        XCTAssertEqual(f.scale, 0.65625, accuracy: 1e-9)
    }
    func testFollowWithoutFacing() throws {
        let f = try frame(off(north: 0, east: 50), .follow)
        XCTAssertEqual(f.heading, 0); XCTAssertNil(f.facing); XCTAssertEqual(f.line, [])
    }

    // MARK: 全段

    func testWholeIsNorthUp() throws {
        let f = try frame(off(north: 160, east: 0), [off(north: -160, east: 0), here, off(north: 160, east: 0)], heading: 90, .whole)
        XCTAssertEqual(f.heading, 0); XCTAssertEqual(try XCTUnwrap(f.facing), 90, accuracy: 1e-9)
        XCTAssertEqual(f.player.y, 0, accuracy: 1e-6, "取的是整段的正中")
        XCTAssertEqual(f.scale, min(width / 240, height / 440) / 1.6, accuracy: 1e-6)
        XCTAssertLessThan(f.stop.y, 0)
    }
    func testWholeShowsBothEnds() throws {
        for (north, east) in [(5.0, 5.0), (300, -900), (-4000, 200), (9000, 9000), (0, 3000)] {
            let start = off(north: -north / 2, east: -east), stop = off(north: north, east: east)
            let f = try frame(stop, [start, here, stop], .whole)
            let first = StoryRadarScene.place(start, around: here), k = f.scale / StoryRadarLayout.pointsPerMetre
            let begin = StoryRadarPoint(x: f.player.x + first.x * k, y: f.player.y + first.y * k)
            for p in [f.stop, f.player, begin] {
                XCTAssertLessThanOrEqual(abs(p.x), width / 2 - 44 + 1e-6); XCTAssertLessThanOrEqual(abs(p.y), height / 2 - 76 + 1e-6)
            }
            XCTAssertTrue(f.showsStop(width: width, height: height)); XCTAssertLessThanOrEqual(f.scale, 1 + 1e-9)
        }
    }
    func testTagStaysInside() throws {
        let f = try frame(off(north: 0, east: 3000), .whole)
        XCTAssertEqual(f.tagX(120, width: width), width / 2 - 6 - 60, accuracy: 1e-6)
        XCTAssertEqual(f.tagX(900, width: width), 0, "名字比图还宽，摆正中")
    }
    func testNoFrameWithoutPlaces() {
        XCTAssertNil(StoryNavFrame(StoryRadarSpot(player: here), mode: .follow, width: width, height: height))
        XCTAssertNil(StoryNavFrame(StoryRadarSpot(player: here, stop: here), mode: .whole, width: 0, height: height))
    }

    // MARK: 网页的数

    func testPen() {
        let follow = StoryRadarPen(zoom: 1.05)
        XCTAssertEqual(follow.line, 8.1, accuracy: 1e-9); XCTAssertEqual(follow.casing, 11.25, accuracy: 1e-9)
        XCTAssertEqual(StoryRadarPen(zoom: 1.6).line, 10.08, accuracy: 1e-9)
        XCTAssertEqual(StoryRadarPen(zoom: 0.1, least: 4).line, 4)
    }
    func testPace() {
        XCTAssertEqual(StoryNavPace.wait(ago: nil), 0); XCTAssertEqual(StoryNavPace.wait(ago: 0.1), 0.2, accuracy: 1e-9)
        XCTAssertEqual(StoryNavPace.wait(ago: 5), 0); XCTAssertEqual(StoryNavPace.wait(ago: -9), 0.3, "表往回拨也不会一直等")
    }
    func testDrag() {
        XCTAssertEqual(StoryNavDrag.pull(90), 90); XCTAssertEqual(StoryNavDrag.pull(0), 0); XCTAssertEqual(StoryNavDrag.pull(-100), -pow(100, 0.7), accuracy: 1e-9)
        XCTAssertTrue(StoryNavDrag.closes(pull: 141, speed: 0)); XCTAssertTrue(StoryNavDrag.closes(pull: 20, speed: 701)); XCTAssertFalse(StoryNavDrag.closes(pull: 140, speed: 700))
        XCTAssertEqual(StoryNavDrag.shade(pull: 200), 0.5); XCTAssertEqual(StoryNavDrag.shade(pull: -10), 1); XCTAssertEqual(StoryNavDrag.shade(pull: 900), 0)
    }
}

import XCTest
import SRCore
import SRSkins
@testable import SRStory

/// 纪念卡背面的路线图。坐标都是编的；网页的位置是浏览器里量出来的。
final class CardRouteTests: XCTestCase {
    private func stop(_ n: Int, _ lat: Double, _ lng: Double) -> StoryCardStop { StoryCardStop(number: n, latitude: lat, longitude: lng) }
    private func nearest(_ p: [StoryCardRoute.Point]) -> Double {
        var least = Double.infinity
        for i in p.indices { for j in p.indices where j > i { least = min(least, hypot(p[i].x - p[j].x, p[i].y - p[j].y)) } }
        return least
    }

    func testNeedsTwoUsableStops() {
        XCTAssertNil(StoryCardRoute([]))
        XCTAssertNil(StoryCardRoute([stop(1, 31.23, 121.47)]))
        XCTAssertNil(StoryCardRoute([stop(1, 31.23, 121.47), stop(2, 0, 0), stop(3, .nan, 121), stop(4, 31, 200), stop(5, 95, 121)]))
        XCTAssertEqual(StoryCardRoute([stop(1, 31.23, 121.47), stop(2, 0, 0), stop(3, 31.24, 121.48)])?.stops.map(\.number), [1, 3])
    }

    func testLineFollowsStopNumbers() {
        let route = StoryCardRoute([stop(3, 31.24, 121.49), stop(1, 31.23, 121.47), stop(2, 31.235, 121.48)])
        XCTAssertEqual(route?.stops.map(\.number), [1, 2, 3])
        XCTAssertEqual(route?.path.map(\.x), route?.path.map(\.x).sorted())
    }

    /// 和 node 按同样的数算出来的一致。
    func testFitsAllStopsWithTheWebMargin() throws {
        let wide = try XCTUnwrap(StoryCardRoute([stop(1, 31.23, 121.47), stop(2, 31.24, 121.49)]))
        XCTAssertEqual(wide.path[0].x, 17.4, accuracy: 0.001); XCTAssertEqual(wide.path[0].y, 163.1833, accuracy: 0.001)
        XCTAssertEqual(wide.path[1].x, 250.6, accuracy: 0.001); XCTAssertEqual(wide.path[1].y, 26.8167, accuracy: 0.001)
        let tall = try XCTUnwrap(StoryCardRoute([stop(1, 31.20, 121.47), stop(2, 31.24, 121.471)]))
        XCTAssertEqual(tall.path[0].y, 172.6, accuracy: 0.001); XCTAssertEqual(tall.path[1].y, 17.4, accuracy: 0.001)
        XCTAssertEqual(tall.path[1].x, 135.6591, accuracy: 0.001)
    }

    func testAreaIsTheSameShapeAsThePicture() throws {
        let route = try XCTUnwrap(StoryCardRoute([stop(1, 31.23, 121.47), stop(2, 31.24, 121.49)]))
        XCTAssertEqual(route.area.width / route.area.height, 268.0 / 190, accuracy: 1e-9)
        // 站在世界上的位置，换到图里就是画线的位置。
        let first = StoryCardRoute.world(route.stops[0])
        XCTAssertEqual((first.x - route.area.x) / route.area.width * 268, route.path[0].x, accuracy: 1e-4)
        XCTAssertEqual((first.y - route.area.y) / route.area.height * 190, route.path[0].y, accuracy: 1e-4)
        XCTAssertEqual(StoryCardRoute.latitude(first.y), 31.23, accuracy: 1e-9)
    }

    func testCloseStopsDoNotZoomInTooFar() throws {
        let route = try XCTUnwrap(StoryCardRoute([stop(1, 31.23, 121.47), stop(2, 31.2301, 121.4701), stop(3, 31.2301, 121.4701)]))
        XCTAssertEqual(route.area.width * 40_075_016.686 * cos(31.23005 * .pi / 180) / 268, 1.5, accuracy: 0.001)
        XCTAssertEqual(route.path[0].x, 130.827, accuracy: 0.01); XCTAssertEqual(route.path[1].x, 137.173, accuracy: 0.01)
        XCTAssertEqual(route.path[1], route.path[2], "线画在真的位置上")
        XCTAssertGreaterThanOrEqual(nearest(route.dots), 22)
    }

    func testTheWebsOwnEightStopsStayPut() {
        let web = [(76.13, 154.54), (95.68, 130.75), (99.65, 108.69), (125.02, 82.16), (147.38, 62.29), (165.18, 36.29), (192.49, 35.99), (215.19, 17.44)].map { StoryCardRoute.Point($0.0, $0.1) }
        XCTAssertEqual(StoryCardRoute.spread(web, gap: 22), web)
    }

    func testDotsNeverCoverEachOther() throws {
        var seed: UInt64 = 7
        func random() -> Double { seed = seed * 16807 % 2_147_483_647; return Double(seed) / 2_147_483_647 }
        for count in [2, 3, 8, 12, 20, 41, 60] {
            for kind in 0..<4 {
                let stops = (0..<count).map { i -> StoryCardStop in
                    switch kind {
                    case 0: stop(i + 1, 31.23, 121.47)
                    case 1: stop(i + 1, 31.23, 121.47 + Double(i) * 0.001)
                    case 2: stop(i + 1, 31.23 + random() * 0.0002, 121.47 + random() * 0.0002)
                    default: stop(i + 1, 31.23 + random() * 0.02, 121.47 + random() * 0.02)
                    }
                }
                let route = try XCTUnwrap(StoryCardRoute(stops))
                XCTAssertGreaterThanOrEqual(nearest(route.dots), 22 * route.dotScale, "\(count) 站，第 \(kind) 种")
                XCTAssertTrue(route.dots.allSatisfy { (13...255).contains($0.x) && (13...177).contains($0.y) })
                XCTAssertEqual(StoryCardRoute(stops), route, "每次都一样")
            }
        }
    }

    func testDotsOnlyShrinkWhenThereAreTooMany() {
        XCTAssertEqual(StoryCardRoute.dotScale(count: 8), 1); XCTAssertEqual(StoryCardRoute.dotScale(count: 41), 1)
        XCTAssertEqual(StoryCardRoute.dotScale(count: 60), 0.8266, accuracy: 0.001)
    }

    func testPaperComesFromTheTheme() {
        for look in Look.allCases {
            let skin = Skin.of(look, .standard), paper = StoryCardRoute.paper(skin)
            XCTAssertEqual(paper.r, skin.ground.r * 0.9 + skin.ink.r * 0.1, accuracy: 1e-9)
            XCTAssertNotEqual(paper, skin.ground)
        }
    }
}

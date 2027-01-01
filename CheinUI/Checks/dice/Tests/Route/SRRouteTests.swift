import XCTest
@testable import L22StoryRun

/// 坐标都是编的，在海中间。
final class SRRouteTests: XCTestCase {
    private static let screens = [(320.0, 568.0), (375, 667), (390, 844), (440, 956)]
    private static let names = ["没有签的那一件", "渡口", "末班船", "收音机", "旧信箱", "写着名字的课本", "对岸的灯", "失物柜台"]

    private func stop(_ i: Int, _ at: (Double, Double)?) -> SRRouteStop {
        SRRouteStop(id: i + 1, name: Self.names[i % Self.names.count], latitude: at?.0, longitude: at?.1, isDone: true, hasRoll: false)
    }
    /// 拐来拐去往一头走的一条路。
    private func walk(_ n: Int, seed: UInt64) -> [SRRouteStop] {
        var s = seed, at = (0.0, 0.0)
        func next() -> Double { s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Double(s >> 33) / Double(1 << 31) }
        return (0..<n).map { i in at.0 += (next() - 0.3) * 0.004; at.1 += (next() - 0.4) * 0.004; return stop(i, at) }
    }

    /// 每站都有名字，只出现一次；不压线、不压站、互不压、不出屏、不碰按钮。
    private func check(_ stops: [SRRouteStop], _ width: Double, _ height: Double, line: UInt = #line) -> SRRouteMap {
        let map = SRRouteMap(stops: stops, width: width, height: height, top: 152), all = map.names + map.listed
        XCTAssertEqual(all.map(\.stop).sorted(), Array(stops.indices), line: line)
        for (i, a) in all.enumerated() {
            XCTAssertTrue(a.box.left >= 0 && a.box.right <= width && a.box.top >= 151 && a.box.bottom <= height - 99, "\(stops.count) 站，\(width)", line: line)
            XCTAssertFalse(all[..<i].contains { $0.box.touches(a.box) }, "\(stops.count) 站，\(width)", line: line)
            XCTAssertFalse(map.path.contains { a.box.distance($0) < 5.9 }, "\(stops.count) 站，\(width)", line: line)
            XCTAssertFalse(map.spots.contains { $0.map { a.box.distance($0) < 10.9 } ?? false }, line: line)
        }
        return map
    }

    func testOneToTwentyStopsFit() {
        for (w, h) in Self.screens { for n in 1...20 { for seed in 1...3 { _ = check(walk(n, seed: UInt64(seed)), w, h) } } }
    }

    func testLongitudeNarrowsWithLatitude() {
        // 北纬 60 度，经度差一倍才和纬度一样远
        let p = SRRouteMap.spread([(60, 10), (60, 10.02), (60.01, 10)], in: SRRouteBox(left: 0, top: 0, right: 400, bottom: 400))
        XCTAssertEqual(p[0].distance(p[1]) / p[0].distance(p[2]), 1, accuracy: 0.02)
        XCTAssertGreaterThan(p[1].x, p[0].x)
        XCTAssertLessThan(p[2].y, p[0].y, "北在上")
    }

    func testStopsOnTheSameSpotArePushedApart() {
        let map = check((0..<6).map { stop($0, (0.001, 0.001)) }, 390, 844), spots = map.spots.compactMap { $0 }
        XCTAssertEqual(spots.count, 6)
        for i in spots.indices { for j in 0..<i { XCTAssertGreaterThan(spots[i].distance(spots[j]), 25) } }
    }

    func testLineRunsThroughEveryPlacedStop() {
        let map = check(walk(8, seed: 5), 390, 844), clock = SRRouteClock(map: map, isEnd: false, width: 390, height: 844)
        for (i, stop) in map.order.enumerated() { XCTAssertLessThan(clock.point(map.stopAt[i]).distance(map.spots[stop]!), 0.01) }
        XCTAssertFalse(zip(map.path, map.path.dropFirst()).contains { $0.distance($1) > 2.7 })
    }

    func testStopWithoutPlaceIsOnlyListed() {
        var stops = walk(5, seed: 2)
        stops[2].latitude = nil
        let map = check(stops, 390, 844)
        XCTAssertNil(map.spots[2])
        XCTAssertEqual(map.order, [0, 1, 3, 4])
        XCTAssertTrue(map.listed.contains { $0.stop == 2 })
    }

    func testNoPlacesAtAllStillListsNames() {
        for n in [0, 1, 20] {
            let map = check((0..<n).map { stop($0, nil) }, 320, 568)
            XCTAssertTrue(map.path.isEmpty && map.names.isEmpty)
            XCTAssertEqual(SRRouteClock(map: map, isEnd: true, width: 320, height: 568).total, 0)
        }
    }

    func testClockReachesStopsInOrder() {
        for n in [1, 2, 8, 20] { for isEnd in [false, true] {
            let map = SRRouteMap(stops: walk(n, seed: 9), width: 390, height: 844, top: 152), clock = SRRouteClock(map: map, isEnd: isEnd, width: 390, height: 844)
            XCTAssertEqual(clock.total, isEnd ? 4620 : 4000)
            XCTAssertEqual(clock.arrive.first!, 420); XCTAssertEqual(clock.arrive.last!, n == 1 ? 420 : 3040, accuracy: 1e-6)
            for (i, t) in clock.arrive.enumerated() { XCTAssertEqual(clock.reach(t), map.stopAt[i], accuracy: 1e-9) }
            var last = 0.0
            for t in stride(from: 0.0, through: 4000, by: 10) { let now = clock.reach(t); XCTAssertGreaterThanOrEqual(now, last - 1e-9); last = now }
        } }
    }

    /// 镜头不看到图外面，不跳，最后停在全景。
    func testCameraIsSmoothAndEndsOnTheWholeRoute() {
        for isEnd in [false, true] {
            let clock = SRRouteClock(map: SRRouteMap(stops: walk(8, seed: 3), width: 390, height: 844, top: 152), isEnd: isEnd, width: 390, height: 844)
            var last = clock.eye(0)
            XCTAssertEqual(last.zoom, isEnd ? 6 : 1, accuracy: 1e-9)
            for t in stride(from: 0, through: clock.total, by: 10) {
                let e = clock.eye(t)
                XCTAssertTrue(e.x >= 195 / e.zoom - 0.01 && e.x <= 390 - 195 / e.zoom + 0.01 && e.y >= 422 / e.zoom - 0.01 && e.y <= 844 - 422 / e.zoom + 0.01, "\(t)")
                XCTAssertLessThan(abs(e.zoom / last.zoom - 1), 0.08, "\(t)")
                last = e
            }
            XCTAssertEqual(last.zoom, 1, accuracy: 1e-9); XCTAssertEqual(last.x, 195, accuracy: 1e-6); XCTAssertEqual(last.y, 422, accuracy: 1e-6)
        }
    }
}

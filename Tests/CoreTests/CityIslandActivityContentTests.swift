import Foundation
import XCTest
@testable import QuestifyCore

/// cloud-1205 monopoly-island: the island's priority order, numbers and payload follow prototype v26 (`mono17.js`).
final class CityIslandActivityContentTests: XCTestCase {
    func testPriorityIsAlertsThenGuidedStepsThenNavigationThenTips() {
        XCTAssertEqual(CityIslandMode.resolve(alert: true, guide: true, navigating: true, tip: false), .alert)
        XCTAssertEqual(CityIslandMode.resolve(alert: false, guide: true, navigating: true, tip: false), .guide)
        XCTAssertEqual(CityIslandMode.resolve(alert: false, guide: false, navigating: true, tip: true), .nav)
        XCTAssertEqual(CityIslandMode.resolve(alert: false, guide: false, navigating: false, tip: true), .tip)
        XCTAssertNil(CityIslandMode.resolve(alert: false, guide: false, navigating: false, tip: false))
    }

    private func nav(_ meters: Int?, total: Int = 800) -> CityIslandNav {
        CityIslandNav(shopName: "巷子面馆", type: .restaurant, owner: .other, ownerName: "小周", visitPrice: 7,
                      distanceMeters: meters, totalMeters: total)
    }

    func testMinutesFlapAndArrival() {
        XCTAssertEqual(nav(640).minutes, 8)            // walkMin: round(640 / 80)
        XCTAssertEqual(nav(20).minutes, 1)             // never below 1
        XCTAssertEqual(nav(640).flapDigits, "08")
        XCTAssertEqual(nav(20_000).flapDigits, "99")   // capped at two digits
        XCTAssertEqual(nav(nil).flapDigits, "--")      // unknown is a dash, never 00
        XCTAssertNil(nav(nil).minutes)
        XCTAssertTrue(nav(40).arrived)                 // AT = 40 m
        XCTAssertFalse(nav(41).arrived)
        XCTAssertFalse(nav(nil).arrived)
    }

    func testProgressSegments() {
        let half = nav(400, total: 800)
        XCTAssertEqual(half.progress, 0.5, accuracy: 0.0001)
        XCTAssertEqual(half.segmentFill(0), 1, accuracy: 0.0001)
        XCTAssertEqual(half.segmentFill(1), 0.5, accuracy: 0.0001)
        XCTAssertEqual(half.segmentFill(2), 0, accuracy: 0.0001)
        XCTAssertEqual(nav(10, total: 10).totalMeters, CityIslandNav.arrivalMeters) // navTotal = max(40, d)
    }

    func testDistanceFormatMatchesPrototype() {
        XCTAssertEqual(CityIslandText.distance(2), "5 m")
        XCTAssertEqual(CityIslandText.distance(643), "645 m")
        XCTAssertEqual(CityIslandText.distance(1260), "1.3 km")
        XCTAssertEqual(CityIslandText.distance(nil), "—")
    }

    func testTypeColoursAndInk() {
        XCTAssertEqual(CityIslandShopType(prototypeName: "餐厅"), .restaurant)
        XCTAssertEqual(CityIslandShopType.restaurant.hex, 0xFF9F0A)
        XCTAssertTrue(CityIslandStyle.inkIsDark(CityIslandShopType.chance.hex))   // yellow takes black ink
        XCTAssertFalse(CityIslandStyle.inkIsDark(CityIslandShopType.bookstore.hex))
    }

    func testProjectionFitsTheBoxAndThinsTheRoute() {
        let path = (0..<100).map { (x: Double($0) * 8, y: 0.0) }
        let projection = CityIslandMapGeometry.project(path: path, me: (x: 400, y: 0), shop: (x: 792, y: 0))
        XCTAssertLessThanOrEqual(projection.route.count, CityIslandMapGeometry.maxPoints + 1)
        XCTAssertEqual(projection.route.first?.x ?? 0, 45 / 353, accuracy: 0.001)
        for point in projection.route { XCTAssertTrue((0...1).contains(point.x) && (0...1).contains(point.y)) }
        XCTAssertGreaterThan(projection.walkedIndex, 0)
        XCTAssertLessThan(projection.walkedIndex, projection.route.count - 1)
    }

    func testThrottleIgnoresInvisibleChangesAndPayloadStaysSmall() throws {
        let path = (0..<300).map { (x: Double($0) * 3, y: Double($0 % 7)) }
        let projection = CityIslandMapGeometry.project(path: path, me: (x: 0, y: 0), shop: (x: 897, y: 6))
        var a = nav(644)
        a.route = projection.route; a.destination = projection.destination; a.me = projection.me
        var b = a
        b.distanceMeters = 646                                     // both read "645 m", 8 min
        XCTAssertTrue(CityIslandContent(mode: .nav, nav: a).showsSame(as: CityIslandContent(mode: .nav, nav: b)))
        b.walking = true
        XCTAssertFalse(CityIslandContent(mode: .nav, nav: a).showsSame(as: CityIslandContent(mode: .nav, nav: b)))
        let full = CityIslandContent(mode: .alert, nav: a,
                                     guide: CityIslandGuide(step: "1/3", title: "走到「巷子面馆」门口", subtitle: "离你 320 m · 走进 40 m 就能打卡", primary: .takeMe),
                                     alert: CityIslandAlert(id: 1, title: "小周 在你的 巷子面馆 打卡", subtitle: "去点店上的金币气泡收租", amount: "+7", hex: 0xF97316, mark: "周"))
        let bytes = try JSONEncoder().encode(full).count
        XCTAssertLessThan(bytes, 4096, "ActivityKit content must stay under 4 KB")
    }
}

import XCTest
@testable import QuestifyCore

/// c1-IMPROVE-4: same path rule as MP pages/play/utils/remaining-route.js.
final class PlayRemainingRouteTests: XCTestCase {
    func testFromLastDoneThroughRemainingStops() throws {
        let stops = [
            PlayRemainingRoute.Stop(latitude: 31.23, longitude: 121.47, done: true),
            .init(latitude: 31.24, longitude: 121.47, done: false),
            .init(latitude: 31.25, longitude: 121.48, done: false),
        ]
        let meters = try XCTUnwrap(PlayRemainingRoute.meters(stops))
        XCTAssertEqual(meters / 1000, 2.6, accuracy: 0.1)   // MP: 还剩约 … · 2.6 公里
    }

    func testNothingLeftOrNoCoordinates() {
        XCTAssertNil(PlayRemainingRoute.meters([.init(latitude: 31, longitude: 121, done: true)]))
        XCTAssertNil(PlayRemainingRoute.meters([.init(latitude: nil, longitude: nil, done: false), .init(latitude: nil, longitude: nil, done: false)]))
        XCTAssertNil(PlayRemainingRoute.meters([]))
    }
}

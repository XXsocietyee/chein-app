import XCTest
@testable import QuestifyCore

/// QA-241: one map, one display datum. Inside mainland China MapKit draws GCJ-02 (the system user location is already
/// in that datum); the server's places and teams are GCJ-02. A device fix (WGS-84) is converted exactly once before it
/// is drawn or sent; converting an already GCJ-02 point again moves it about 480 m east at the Bund, into the Huangpu.
final class MapDisplayDatumBundTests: XCTestCase {
    /// The Bund promenade by Chen Yi Square: the WGS-84 device fix and the GCJ-02 point the server stores for it.
    private let bundWGS84 = RoamCoordinate(latitude: 31.2400, longitude: 121.4855)!
    private let bundServerGCJ02 = RoamCoordinate(latitude: 31.238029, longitude: 121.489984)!

    func testDeviceFixConvertedOnceLandsOnTheServerPoint() throws {
        let now = Date()
        let fix = try RoamDeviceFix(coordinate: bundWGS84, accuracyMeters: 10, measuredAt: now, datum: .wgs84)
        let shown = try RuntimeLocationProjection.gcj02(fix, now: now)
        XCTAssertEqual(shown.datum, .gcj02)
        XCTAssertLessThan(meters(shown.coordinate, bundServerGCJ02), 5)
        // The raw fix drawn on the GCJ-02 map would sit about 480 m west of the promenade.
        XCTAssertGreaterThan(meters(bundWGS84, bundServerGCJ02), 400)
    }

    func testAnAlreadyGCJ02FixIsNotConvertedAgain() throws {
        let now = Date()
        let fix = try RoamDeviceFix(coordinate: bundServerGCJ02, accuracyMeters: 10, measuredAt: now, datum: .gcj02)
        XCTAssertEqual(try RuntimeLocationProjection.gcj02(fix, now: now).coordinate, bundServerGCJ02)
        // A GCJ-02 map centre is not a new WGS-84 input.
        XCTAssertThrowsError(try RuntimeLocationProjection.gcj02MapCenter(.init(coordinate: bundServerGCJ02, datum: .gcj02)))
    }

    func testDoubleConversionPutsTheBundInTheRiver() throws {
        let once = try RuntimeLocationProjection.gcj02MapCenter(.init(coordinate: bundWGS84, datum: .wgs84))
        let twice = try RuntimeLocationProjection.gcj02MapCenter(.init(coordinate: once.coordinate, datum: .wgs84))
        // About 480 m further east: past the promenade, mid-river (the Huangpu runs east of longitude 121.492 here).
        XCTAssertGreaterThan(meters(twice.coordinate, bundServerGCJ02), 400)
        XCTAssertGreaterThan(twice.coordinate.longitude, 121.492)
        XCTAssertLessThan(once.coordinate.longitude, 121.492)
    }

    private func meters(_ a: RoamCoordinate, _ b: RoamCoordinate) -> Double {
        let lat = (a.latitude + b.latitude) / 2 * Double.pi / 180
        return hypot((a.latitude - b.latitude) * 111_320, (a.longitude - b.longitude) * 111_320 * cos(lat))
    }
}

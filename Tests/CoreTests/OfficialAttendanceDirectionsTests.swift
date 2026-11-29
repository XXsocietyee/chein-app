import XCTest
@testable import QuestifyCore

/// MP `pages/activity/components/event-attendance/index.js` `navigate()`: WGS-84 meeting point → GCJ-02 → map.
final class OfficialAttendanceDirectionsTests: XCTestCase {
    func testMeetingPointInChinaIsConvertedToGCJ02Once() throws {
        let snapshot = OfficialAttendanceSnapshot(meetingName: "断桥", latitude: 30.2590, longitude: 120.1300)
        let point = try XCTUnwrap(OfficialAttendanceDirections.coordinate(snapshot))
        XCTAssertEqual(point.latitude, 30.256708299537063, accuracy: 0.000001)
        XCTAssertEqual(point.longitude, 120.13475875574993, accuracy: 0.000001)
    }

    func testMeetingPointOutsideChinaIsUnchanged() throws {
        let snapshot = OfficialAttendanceSnapshot(meetingName: "Pier 39", latitude: 37.8087, longitude: -122.4098)
        let point = try XCTUnwrap(OfficialAttendanceDirections.coordinate(snapshot))
        XCTAssertEqual(point.latitude, 37.8087, accuracy: 0.000001)
        XCTAssertEqual(point.longitude, -122.4098, accuracy: 0.000001)
    }

    func testMapsURLCarriesTheConvertedPointAndTheMeetingLabel() throws {
        let snapshot = OfficialAttendanceSnapshot(meetingName: "", meetingAddress: "西湖区北山街", latitude: 30.2590, longitude: 120.1300)
        let url = try XCTUnwrap(OfficialAttendanceDirections.mapsURL(snapshot))
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(url.scheme, "maps")
        let ll = try XCTUnwrap(items.first(where: { $0.name == "ll" })?.value)
        XCTAssertFalse(ll.hasPrefix("30.259,"))
        XCTAssertTrue(ll.hasPrefix("30.2567"))
        XCTAssertEqual(items.first(where: { $0.name == "q" })?.value, "西湖区北山街")
        XCTAssertEqual(items.first(where: { $0.name == "z" })?.value, "16")
    }

    func testNoCoordinatesGivesNoURL() {
        let snapshot = OfficialAttendanceSnapshot(meetingName: "断桥")
        XCTAssertNil(OfficialAttendanceDirections.mapsURL(snapshot))
    }
}

import XCTest
@testable import QuestifyCore

/// METRICKIT.md and the p50/p95 report read these exact names from `signpostMetrics`.
final class JourneySignpostsTests: XCTestCase {
    func testCatalogNamesAreFrozen() {
        XCTAssertEqual(JourneySignpost.allCases.map(\.rawValue), ["launch.coldStart", "play.enter", "play.submitAction"])
        XCTAssertEqual(JourneySignposts.subsystem, "Questify.Journey")
        XCTAssertEqual(JourneySignposts.metricCategory, "journey")
        for point in JourneySignpost.allCases {
            XCTAssertEqual(point.signpostName.description, point.rawValue)
        }
    }

    func testIntervalEndIsIdempotent() {
        for enabled in [true, false] {
            let interval = JourneySignposts.begin(.enterPlay, enabled: enabled)
            XCTAssertEqual(interval.isOpen, enabled)
            interval.end(); XCTAssertFalse(interval.isOpen)
            interval.end(); XCTAssertFalse(interval.isOpen)
        }
    }

    func testMeasureReturnsAndRethrows() async {
        struct Failure: Error {}
        let value = await JourneySignposts.measure(.submitAction) { 42 }
        XCTAssertEqual(value, 42)
        do {
            _ = try await JourneySignposts.measure(.submitAction) { () async throws -> Int in throw Failure() }
            XCTFail("expected rethrow")
        } catch {
            XCTAssertTrue(error is Failure)
        }
    }
}

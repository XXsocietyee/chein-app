import XCTest
@testable import Questify

/// G8-journey sub-lane C: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyCTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JC.table, "ParityG8JourneyC")
    }
}

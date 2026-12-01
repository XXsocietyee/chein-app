import XCTest
@testable import Questify

/// G8-journey sub-lane T: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyTTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JT.table, "ParityG8JourneyT")
    }
}

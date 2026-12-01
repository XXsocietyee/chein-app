import XCTest
@testable import Questify

/// G8-journey sub-lane S: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneySTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JS.table, "ParityG8JourneyS")
    }
}

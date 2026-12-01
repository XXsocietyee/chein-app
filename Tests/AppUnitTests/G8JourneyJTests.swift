import XCTest
@testable import Questify

/// G8-journey sub-lane J: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyJTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JJ.table, "ParityG8JourneyJ")
    }
}

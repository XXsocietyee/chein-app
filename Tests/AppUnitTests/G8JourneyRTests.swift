import XCTest
@testable import Questify

/// G8-journey sub-lane R: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyRTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JR.table, "ParityG8JourneyR")
    }
}

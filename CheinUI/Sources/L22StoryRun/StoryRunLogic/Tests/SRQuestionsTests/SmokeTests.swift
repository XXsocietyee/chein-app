import SRSamples
import XCTest
@testable import SRQuestions

final class SRQuestionsSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertFalse(Samples.all.isEmpty) }
}

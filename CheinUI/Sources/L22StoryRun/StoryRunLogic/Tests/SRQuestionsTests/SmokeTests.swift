import SRSamples
import XCTest
@testable import SRQuestions

final class SRQuestionsSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertEqual(Samples.all.count, 21) }
}

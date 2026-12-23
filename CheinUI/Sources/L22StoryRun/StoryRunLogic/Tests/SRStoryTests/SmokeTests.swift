import SRSamples
import XCTest
@testable import SRStory

final class SRStorySmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertEqual(Samples.all.count, 21) }
}

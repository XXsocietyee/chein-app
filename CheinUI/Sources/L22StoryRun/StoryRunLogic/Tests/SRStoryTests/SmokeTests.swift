import SRSamples
import XCTest
@testable import SRStory

final class SRStorySmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertFalse(Samples.all.isEmpty) }
}

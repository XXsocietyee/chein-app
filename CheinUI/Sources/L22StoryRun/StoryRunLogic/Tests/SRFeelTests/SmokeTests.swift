import SRSamples
import XCTest
@testable import SRFeel

final class SRFeelSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertFalse(Samples.all.isEmpty) }
}

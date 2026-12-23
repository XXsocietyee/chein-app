import SRSamples
import XCTest
@testable import SRFeel

final class SRFeelSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertEqual(Samples.all.count, 21) }
}

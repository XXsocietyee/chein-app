import SRSamples
import XCTest
@testable import SRCard

final class SRCardSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertFalse(Samples.all.isEmpty) }
}

import SRSamples
import XCTest
@testable import SRCard

final class SRCardSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertEqual(Samples.all.count, 21) }
}

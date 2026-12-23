import SRSamples
import XCTest
@testable import SRHeal

final class SRHealSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertFalse(Samples.all.isEmpty) }
}

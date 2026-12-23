import SRSamples
import XCTest
@testable import SRHeal

final class SRHealSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertEqual(Samples.all.count, 21) }
}

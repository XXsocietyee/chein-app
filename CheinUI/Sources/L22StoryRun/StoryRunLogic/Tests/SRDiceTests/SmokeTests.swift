import SRSamples
import XCTest
@testable import SRDice

final class SRDiceSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertFalse(Samples.all.isEmpty) }
}

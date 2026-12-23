import SRSamples
import XCTest
@testable import SRDice

final class SRDiceSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertEqual(Samples.all.count, 21) }
}

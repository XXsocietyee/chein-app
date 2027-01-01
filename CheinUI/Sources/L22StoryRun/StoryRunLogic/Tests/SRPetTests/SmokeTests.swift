import SRSamples
import XCTest
@testable import SRPet

final class SRPetSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertFalse(Samples.all.isEmpty) }
}

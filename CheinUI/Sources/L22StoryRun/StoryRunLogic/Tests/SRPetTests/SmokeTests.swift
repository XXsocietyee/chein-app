import SRSamples
import XCTest
@testable import SRPet

final class SRPetSmokeTests: XCTestCase {
    func testSamplesLoad() { XCTAssertEqual(Samples.all.count, 21) }
}

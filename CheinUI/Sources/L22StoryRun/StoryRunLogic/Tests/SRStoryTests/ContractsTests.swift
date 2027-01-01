import XCTest
import SRCore
@testable import SRStory

final class StoryContractsTests: XCTestCase {
    func testNoDiceThemeHasNoVitals() { XCTAssertNil(StoryRunSnapshot(vitals: nil).vitals) }
    func testSaidSurvivesStorage() throws {
        let said = StorySaid(text: "我带它回去", after: "门开了", fontSize: 26, lines: ["我带它", "回去"], dwell: [0, 3, 9])
        XCTAssertEqual(try JSONDecoder().decode(StorySaid.self, from: JSONEncoder().encode(said)), said)
    }
}

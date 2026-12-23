import XCTest
@testable import StoryLogic

/// 验收组：共用类型里业主定死的几条，谁改了都要红。
final class AcceptContractsTests: XCTestCase {
    func testVitalCaps() {
        XCTAssertEqual(StoryVitals.maxHP, 5)
        XCTAssertEqual(StoryVitals.maxStamina, 10)
        XCTAssertEqual(StoryVitals.maxLuck, 5)
    }

    func testFivePetsAndNames() {
        XCTAssertEqual(StoryPet.allCases.map(\.rawValue), ["peng", "douya", "gudu", "mashu", "mian"])
        XCTAssertEqual(StoryPet.allCases.map(\.name), ["阿蓬", "豆芽", "咕嘟", "麻薯", "绵绵"])
        XCTAssertEqual(StoryRunSnapshot(vitals: nil).pet, .peng)
    }

    func testFourLooksFivePalettes() {
        XCTAssertEqual(StoryLook.allCases.map(\.rawValue), ["stardust", "paper", "survival", "cyber"])
        XCTAssertEqual(StoryPal.allCases.map(\.rawValue), ["default", "red", "yellow", "blue", "white"])
    }

    func testEndingWithoutDiceHasNoVersion() {
        XCTAssertNil(StoryEnding(id: "e", name: "她自己来拿", blocks: [], perfect: nil).perfect)
    }
}

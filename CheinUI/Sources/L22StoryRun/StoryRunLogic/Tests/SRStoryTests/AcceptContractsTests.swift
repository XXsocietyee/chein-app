import XCTest
import SRCore
@testable import SRStory

/// 验收组：共用类型里业主定死的几条，谁改了都要红。
final class AcceptContractsTests: XCTestCase {
    func testVitalCaps() {
        XCTAssertEqual(RunRules.caps.hp, 5)
        XCTAssertEqual(RunRules.caps.sta, 10)
        XCTAssertEqual(RunRules.caps.luck, 5)
    }

    func testFivePetsAndNames() {
        XCTAssertEqual(Pet.allCases.map(\.rawValue), ["peng", "douya", "gudu", "mashu", "mian"])
        XCTAssertEqual(Pet.allCases.map(\.name), ["阿蓬", "豆芽", "咕嘟", "麻薯", "绵绵"])
        XCTAssertEqual(StoryRunSnapshot(vitals: nil).pet, .peng)
    }

    func testFourLooksFivePalettes() {
        XCTAssertEqual(Look.allCases.map(\.rawValue), ["stardust", "paper", "survival", "cyber"])
        XCTAssertEqual(Palette.allCases.map(\.rawValue), ["default", "red", "yellow", "blue", "white"])
    }

    func testEndingWithoutDiceHasNoVersion() {
        XCTAssertNil(StoryEnding(id: "e", name: "她自己来拿", blocks: [], perfect: nil).perfect)
    }
}

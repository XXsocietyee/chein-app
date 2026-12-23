import XCTest
@testable import L22StoryRun

final class SRPetModeOwnLinesTests: XCTestCase {
    /// 业主定的稿，一字不差。列的次序：阿蓬、豆芽、咕嘟、麻薯、绵绵。
    private let sheet: [[String]] = [
        ["快到了，我的角在发痒。", "快到了，我三只眼睛都看见了。", "快到了，我头上的灯在晃。", "快到了，我的耳朵竖起来了。", "快到了，我的毛都立起来了。"],
        ["别戳，刚梳好的毛。", "别戳，条纹要歪了。", "别戳，我一肚子水。", "别戳，会留下手指印。", "别戳，刚晒蓬的毛。"],
        ["再戳我就掉毛了。", "再戳我就缩起来了。", "再戳我就冒泡了。", "再戳我就扁了。", "再戳我就掉毛了。"],
        ["嘿，别压角。", "嘿，别碰眼睛。", "嘿，别拽我的灯。", "嘿，别揪耳朵。", "嘿，别压角。"],
        ["头发乱了！", "三只眼都花了！", "灯要灭了！", "耳朵打结了！", "卷毛乱了！"],
        ["等等，我头发乱不乱？", "等等，我该看哪边？", "等等，我擦擦脸。", "等等，我耳朵歪没歪？", "等等，我是不是太蓬了？"],
    ]
    private let order: [DGPet] = [.peng, .douya, .gudu, .mashu, .mian]

    func testEachPetSaysItsOwnSixLines() {
        XCTAssertEqual(SRPetWords.own.count, 6)
        for row in sheet { for (pet, words) in zip(order, row) { XCTAssertEqual(SRPetModeLines.own(row[0], pet: pet), words) } }
    }
    func testTheyReallyComeUpInTalk() {
        for (i, pet) in order.enumerated() {
            func heard(_ topic: SRPetModeTopic) -> Set<String> { Set((0..<6).map { SRPetModeLines.next(topic, count: $0, pet: pet) }) }
            XCTAssertTrue(heard(.near).contains(sheet[0][i])); XCTAssertTrue(heard(.poke).contains(sheet[1][i])); XCTAssertTrue(heard(.again).contains(sheet[2][i]))
            XCTAssertEqual(heard(.head), [sheet[3][i], sheet[4][i]])
            XCTAssertEqual(SRPetModeLines.near(object: "camera", pet: pet), sheet[5][i])
        }
    }
    func testEverythingElseIsTheSameForAllFive() {
        let mine = Set(sheet.map { $0[0] })
        for topic in SRPetModeTopic.allCases { for line in SRPetModeLines.lines(topic) where !mine.contains(line) { for pet in order { XCTAssertEqual(SRPetModeLines.own(line, pet: pet), pet.fill(line)) } } }
    }
}

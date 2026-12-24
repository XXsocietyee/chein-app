import XCTest
@testable import L22StoryRun

/// 宠物那一面左上角的「故事」：在哪一步点都是一次就回去，不先停在半路。
final class SRPetModeStoryTests: XCTestCase {
    func testOneTapGoesBackFromEveryStep() {
        let ways: [(String, [SRPetModeEvent])] = [("刚进来", []), ("刨到东西", [.distance(160)]), ("叼着走", [.distance(160), .tapPet]), ("到了", [.arrive]), ("正在玩", [.arrive, .pick]), ("玩成了", [.arrive, .pick, .gameSolved])]
        for (name, way) in ways {
            var m = SRPetModeMachine(leg: SRPetModeLeg(hasGame: true, object: "radio", part: "knob", game: "turn", metersLeft: 300, metersTotal: 300), readingAnchor: "p-3")
            _ = m.send(.open); for event in way { _ = m.send(event) }
            XCTAssertTrue(m.isInside, name)
            let out = m.send(.close)
            XCTAssertTrue(out.contains(.exit), name); XCTAssertEqual(out.last, .restoreReading("p-3"), name); XCTAssertFalse(m.isInside, name)
        }
    }
    /// 点得到的范围不小于 44：高写死 44，宽是两个字加左右各 16。
    func testTheTargetIsBigEnough() throws {
        guard let root = ProcessInfo.processInfo.environment["DICE_SRC"] else { throw XCTSkip("要从 check.sh 跑") }
        let text = try String(contentsOfFile: root + "/Pet/Mode/SRPetModeView.swift", encoding: .utf8)
        XCTAssertTrue(text.contains("Text(\"故事\")")); XCTAssertTrue(text.contains(".padding(.horizontal, 16).frame(minHeight: 44)")); XCTAssertTrue(text.contains("contentShape(Rectangle())"))
    }
}

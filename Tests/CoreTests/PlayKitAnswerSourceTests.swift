import XCTest
@testable import QuestifyCore

/// r17-L19: the per-station 现场观察 / 知识题 / 线索推理 label. Same reading rules as the mini program's pickPlayKit:
/// segment first, then the run's playKit root; only the three server literals; nothing for missing or unknown values.
final class PlayKitAnswerSourceTests: XCTestCase {
    private func wire(_ json: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) }

    func testReadsPlayKitRootAndSegmentWithSegmentFirst() throws {
        let playKit = try wire(#"{"answerSource":"onsite","qa":{"mode":"PICK","title":"府号"}}"#)
        XCTAssertEqual(PlayKitAnswerSource.resolve(segment: playKit["qa"], playKit: playKit), .onsite)
        let both = try wire(#"{"answerSource":"onsite","qa":{"answerSource":"story"}}"#)
        XCTAssertEqual(PlayKitAnswerSource.resolve(segment: both["qa"], playKit: both), .story)
    }

    func testMissingOrUnknownShowsNothing() throws {
        let plain = try wire(#"{"qa":{"mode":"PICK"}}"#)
        XCTAssertNil(PlayKitAnswerSource.resolve(segment: plain["qa"], playKit: plain))
        let bad = try wire(#"{"answerSource":"ONSITE","sort":{"answerSource":1}}"#)
        XCTAssertNil(PlayKitAnswerSource.resolve(segment: bad["sort"], playKit: bad), "the server sends lowercase literals only")
        XCTAssertNil(PlayKitAnswerSource.resolve(segment: .null, playKit: .null))
    }

    func testWordsMatchTheMiniProgram() {
        W8Text.languageOverride = "zh-Hans"
        defer { W8Text.languageOverride = nil }
        XCTAssertEqual(PlayKitAnswerSource.allCases.map(\.title), ["现场观察", "知识题", "线索推理"])
        XCTAssertEqual(Set(PlayKitAnswerSource.allCases.map(\.systemImage)).count, 3)
    }
}

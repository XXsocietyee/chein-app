#if DEBUG
import XCTest
@testable import Questify

final class StudioChannelProjectionTests: XCTestCase {
    private func view(_ game: String, field: String = "", clue: String = "",
                      cards: [String] = [], a: String = "", b: String = "") throws -> StudioChannelState {
        let payload: [String: Any] = [
            "roomId": UUID().uuidString, "revision": 1, "scene": 2, "game": game,
            "prompt": "题目", "options": cards, "waiting": false, "finished": false,
            "feedback": "上一步", "field": field, "clue": clue, "directorA": a, "directorB": b
        ]
        return try JSONDecoder().decode(StudioChannelState.self, from: JSONSerialization.data(withJSONObject: payload))
    }

    func testCardPositionsArePreservedAndTruncatedBoardIsRejected() throws {
        let cards = ["甲", "丙", "乙", "甲", "丁", "乙", "丁", "丙", "戊"]
        let board = try view("find", cards: cards)
        XCTAssertTrue(board.valid)
        XCTAssertEqual(board.options, cards)
        XCTAssertFalse(try view("find", cards: ["甲", "乙", "丙", "丁", "戊"]).valid)
        XCTAssertFalse(try view("find", cards: Array(repeating: "甲", count: 9)).valid)
        XCTAssertFalse(try view("quiz", cards: ["甲", "甲"]).valid)
    }

    func testEveryAllowedFindSizeHasOnlyOneUnpairedTarget() throws {
        for size in 2...8 {
            let items = (1...size).map(String.init)
            let scene = StudioStory.Scene(game: .find, prompt: "找单张", items: items.joined(separator: "\n"), payoff: "找到了")
            let board = scene.findBoard
            XCTAssertTrue(try view("find", cards: board).valid)
            XCTAssertEqual(Set(board), Set(items))
            XCTAssertEqual(board.filter { $0 == items[0] }.count, 1)
        }
        XCTAssertFalse(try view("find", cards: ["甲","乙","乙","丙","丙","丁","丁","戊","己"]).valid)
    }

    func testDirectorAdaptsOnlyItsTwoTextsAndOtherFieldsDoNotReceiveThem() throws {
        let state = try view("field", field: "director", a: "人物线", b: "实物线")
        XCTAssertTrue(state.valid)
        let scene = try XCTUnwrap(state.interaction)
        XCTAssertEqual(scene.clueA, "人物线")
        XCTAssertEqual(scene.clueB, "实物线")
        XCTAssertFalse(try view("field", field: "director", a: "人物线").valid)
        XCTAssertFalse(try view("field", field: "sound", b: "实物线").valid)
        for key in StudioField.keys where key != "director" && key != "site" {
            let stage = try view("field", field: key)
            XCTAssertTrue(stage.valid)
            XCTAssertEqual(stage.interaction?.items, key)
            XCTAssertNil(stage.site)
        }
    }

    func testOnlyRedactedSiteEvidenceIsAcceptedAndNeverAdaptedAsLocalPuzzle() throws {
        let site = try view("field", field: "site", clue: "上海 公共地标\n档案一\n档案二")
        XCTAssertTrue(site.valid)
        XCTAssertEqual(site.site?.landmark, "上海 公共地标")
        XCTAssertEqual(site.site?.evidence, "档案一\n档案二")
        XCTAssertNil(site.interaction)
        XCTAssertFalse(try view("field", field: "site", clue: "上海 公共地标").valid)
        XCTAssertFalse(try view("field", field: "site", clue: "地标\n档案\n 答案：甲").valid)
        XCTAssertFalse(try view("field", field: "site", clue: "地标\n档案", a: "其他").valid)
    }

    func testPrivateClueIsSeparateFromDirectorAndScratchNeedsRevealText() throws {
        XCTAssertFalse(try view("partners", clue: "甲的依据", cards: ["同意", "拒绝"], b: "乙的依据").valid)
        XCTAssertTrue(try view("scratch", clue: "暗号").valid)
        XCTAssertFalse(try view("scratch").valid)
        XCTAssertTrue(try view("shake").valid)
        XCTAssertFalse(try view("field", field: "unknown").valid)
    }
}
#endif

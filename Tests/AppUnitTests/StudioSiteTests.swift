import XCTest
@testable import Questify

final class StudioSiteTests: XCTestCase {
    private func sample() -> StudioStory.Scene {
        .init(game: .field, prompt: "从门前的示意图里只数相连的站点，一共几座？",
              items: "site", payoff: "你找到了信上画的那条线。", hint: "没有连线的点不算。",
              clueA: "  示例城 · 虚构渡口  ",
              clueB: "虚构档案\r\n甲连乙，乙连丙。丁在另一岸，没有连线。\r\n答案：3|三|三座\r\n")
    }

    func testEvidenceExcludesTheAnswerLineAndRequiresAChosenRoute() throws {
        let scene = sample()
        XCTAssertNil(scene.issue)
        let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
        XCTAssertEqual(puzzle.landmark, "示例城 · 虚构渡口")
        XCTAssertEqual(puzzle.evidence, "虚构档案\n甲连乙，乙连丙。丁在另一岸，没有连线。")
        XCTAssertFalse(puzzle.accepts("3", via: nil))
        for route in [StudioSitePuzzle.Route.field, .archive] {
            for value in ["四", "三座以上", "1 2", "13", "", " ", "三|三座"] {
                XCTAssertFalse(puzzle.accepts(value, via: route))
            }
            for value in [" 3 ", "３", "三", "三座\n"] {
                XCTAssertTrue(puzzle.accepts(value, via: route))
            }
        }
    }

    func testArchiveOnlyAndFictionalSitesNeverOfferNavigation() throws {
        for title in ["虚构车站", " 仅查档 · 旧地图"] {
            var scene = sample()
            scene.clueA = title
            let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
            XCTAssertFalse(StudioSitePuzzle.allowsVisit(title))
            XCTAssertFalse(puzzle.accepts("3", via: .field))
            XCTAssertTrue(puzzle.accepts("3", via: .archive))
        }
        XCTAssertTrue(StudioSitePuzzle.allowsVisit("上海 外白渡桥"))
    }

    func testMalformedArchiveCannotRevealKeysOrFreeze() {
        var scene = sample()
        for bad in ["", "答案：三", "档案", "旧图\n答案：", "旧图\n答案：3||三", "旧图\n答案：3|",
                    "旧图\n答案:3\n答案：三", "旧图\n答案：三\n附注"] {
            scene.clueB = bad
            XCTAssertNil(StudioSitePuzzle(scene: scene))
            XCTAssertNotNil(scene.issue)
            var project = StudioProject(draft: .init(title: "排练", style: .paper, scenes: [scene]))
            XCTAssertThrowsError(try project.freeze())
        }
    }

    func testSearchTermMustBeOneSeparateNonEmptyLine() {
        var scene = sample()
        for name in [" ", "街口\n档案", "\r\n"] {
            scene.clueA = name
            XCTAssertNil(StudioSitePuzzle(scene: scene))
            XCTAssertNotNil(scene.issue)
        }
        scene = sample()
        scene.items = "dial"
        XCTAssertNil(StudioSitePuzzle(scene: scene))
    }

    func testAliasesSurviveEditionRoundTripAndReplayUsesFrozenKey() throws {
        var scene = sample()
        scene.clueB = "虚构档案\n字母在 Z 前一位，编号排第二。\n答案: Y2｜Y-2"
        var project = StudioProject(draft: .init(title: "排练", style: .paper, scenes: [scene]))
        try project.freeze()
        project.draft.scenes[0].clueB = "新版\n答案：3"
        let saved = try JSONDecoder().decode(StudioProject.self, from: JSONEncoder().encode(project))
        let edition = try XCTUnwrap(saved.editions.first)
        let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: edition.story.scenes[0]))
        XCTAssertTrue(puzzle.accepts("ｙ２", via: .field))
        XCTAssertTrue(puzzle.accepts("y-2", via: .archive))
        XCTAssertFalse(puzzle.accepts("3", via: .archive))
        var run = edition.run
        XCTAssertFalse(run.submit(.field, for: UUID(), in: edition.story))
        XCTAssertTrue(run.submit(.field, for: scene.id, in: edition.story))
        XCTAssertFalse(run.submit(.field, for: scene.id, in: edition.story))
    }
}

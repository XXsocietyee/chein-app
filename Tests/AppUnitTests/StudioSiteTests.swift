import XCTest
@testable import Questify

final class StudioSiteTests: XCTestCase {
    private func sample() -> StudioStory.Scene {
        .init(game: .field, prompt: "从门前的示意图里只数相连的站点，一共几座？",
              items: "site", payoff: "你找到了信上画的那条线。", hint: "没有连线的点不算。",
              clueA: "  上海 外白渡桥  ",
              clueB: "虚构档案\r\n甲连乙，乙连丙。丁在另一岸，没有连线。\r\n答案：3|三|三座\r\n")
    }

    func testEvidenceExcludesTheAnswerLineAndRequiresAChosenRoute() throws {
        let scene = sample()
        XCTAssertNil(scene.issue)
        let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
        XCTAssertEqual(puzzle.landmark, "上海 外白渡桥")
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
        for title in ["虚构车站", " 仅查档 · 旧地图", "示例城 · 虚构渡口", "示例城",
                      "某区站台（仅查档）", "某城 · 虚 构车站", "公园 · 待绑定", "站台（未核验）",
                      "站台（占位）", "某城 · 虚\u{200B}构地点", "Station (FICTIONAL)", "Archive only · Pier"] {
            var scene = sample()
            scene.clueA = title
            let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
            XCTAssertFalse(StudioSitePuzzle.allowsVisit(title))
            XCTAssertFalse(puzzle.accepts("3", via: .field))
            XCTAssertTrue(puzzle.accepts("3", via: .archive))
        }
        XCTAssertTrue(StudioSitePuzzle.allowsVisit("上海 外白渡桥"))
        XCTAssertFalse(StudioSitePuzzle.allowsVisit("   "))
        XCTAssertFalse(StudioSitePuzzle.allowsVisit("　ＰＬＡＣＥＨＯＬＤＥＲ　"))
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

final class StudioRehearsalPlanTests: XCTestCase {
    private func scene(_ game: StudioStory.Game, _ items: String = "", _ route: StudioStory.Route = .both,
                       place: String = "") -> StudioStory.Scene {
        .init(game: game, prompt: "核对", items: items, payoff: "收下", route: route,
              clueA: game == .partners ? "甲" : place, clueB: game == .partners ? "乙" : "档案记录\n答案：三")
    }

    private func plan(_ scenes: [StudioStory.Scene]) -> [StudioRehearsalPlan.Path] {
        StudioRehearsalPlan(story: .init(title: "排练", style: .paper, scenes: scenes)).routes
    }

    func testOriginalNumbersRemainStableAcrossBranchesAndRejoin() {
        let routes = plan([
            scene(.field, "duet"), scene(.fork, " 人物线 \n物证线"),
            scene(.partners, "甲\n乙", .first), scene(.field, "site", .second, place: "示例城 · 虚构渡口"),
            scene(.field, "site", .first, place: "上海 外白渡桥"), scene(.field, "beacon", .second),
            scene(.field, "site", place: "仅查档 · 旧地图")
        ])
        XCTAssertEqual(routes, [
            .init(id: .first, name: "人物线", numbers: [1, 2, 3, 5, 7], cooperative: [1, 3],
                  fieldCandidates: [5], archiveOnly: [7]),
            .init(id: .second, name: "物证线", numbers: [1, 2, 4, 6, 7], cooperative: [1],
                  archiveOnly: [4, 7], spatial: [6])
        ])
    }

    func testOnlyRegisteredFieldKeysAffectLinearRehearsal() {
        let routes = plan([scene(.scratch, "site"), scene(.scratch, "beacon"), scene(.scratch, "duet"),
                           scene(.field, "walk"), scene(.field, "beacon"), scene(.field, "site", place: "待绑定")])
        XCTAssertEqual(routes, [.init(id: .both, name: "主线", numbers: [1, 2, 3, 4, 5, 6],
                                      archiveOnly: [6], spatial: [5])])
    }

    func testUnfinishedDraftNeverInventsAnEarlyBranch() {
        XCTAssertEqual(plan([]), [.init(id: .both, name: "主线")])
        let routes = plan([scene(.field, "duet", .second), scene(.fork, "东\n"),
                           scene(.shake, "", .first), scene(.field, "beacon")])
        XCTAssertEqual(routes.map(\.name), ["东", "第二条路线"])
        XCTAssertEqual(routes.map(\.numbers), [[2, 3, 4], [2, 4]])
        XCTAssertTrue(routes.allSatisfy { $0.cooperative.isEmpty && $0.spatial == [4] })
    }
}

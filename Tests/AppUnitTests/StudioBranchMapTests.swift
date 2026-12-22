import XCTest
@testable import Questify

final class StudioBranchMapTests: XCTestCase {
    private typealias Scene = StudioStory.Scene
    private typealias Route = StudioStory.Route

    private func scene(_ route: Route = .both, game: StudioStory.Game = .quiz) -> Scene {
        Scene(game: game, prompt: "剧情", items: "甲\n乙", payoff: "回应", route: route)
    }

    private func story(_ scenes: [Scene]) -> StudioStory {
        StudioStory(title: "路线排演", style: .paper, scenes: scenes)
    }

    private var twoForks: StudioStory {
        story([
            scene(game: .fork), scene(.first), scene(.second),
            scene(), scene(.first), scene(.second),
            scene(game: .fork), scene(.first), scene(.second), scene()
        ])
    }

    func testTwoActualChoicesProduceFourPathsWithoutLosingFirstChoice() throws {
        let draft = twoForks
        XCTAssertNil(draft.issue)
        let model = StudioBranchMapModel(draft)
        XCTAssertTrue(model.issues.isEmpty)
        XCTAssertEqual(model.paths.count, 4)

        let expected: [StudioRouteKey: [Int]] = [
            StudioRouteKey([.first, .first]): [1, 2, 4, 5, 7, 8, 10],
            StudioRouteKey([.first, .second]): [1, 2, 4, 5, 7, 9, 10],
            StudioRouteKey([.second, .first]): [1, 3, 4, 6, 7, 8, 10],
            StudioRouteKey([.second, .second]): [1, 3, 4, 6, 7, 9, 10]
        ]
        for (key, numbers) in expected {
            let path = try XCTUnwrap(model.paths.first { $0.id == key })
            XCTAssertEqual(path.numbers, numbers)
        }
        XCTAssertEqual(model.paths.map(\.numbers),
                       StudioRehearsalPlan(story: draft).routes.map(\.numbers))
    }

    func testSharedSceneMergesAndSplitsWithoutInventingEdges() throws {
        let model = StudioBranchMapModel(twoForks)
        let first = try XCTUnwrap(model.links[1])
        XCTAssertTrue(first.incoming.isEmpty)
        XCTAssertEqual(first.outgoing, Set([2, 3]))
        XCTAssertTrue(first.isSplit)

        let shared = try XCTUnwrap(model.links[4])
        XCTAssertEqual(shared.incoming, Set([2, 3]))
        XCTAssertEqual(shared.outgoing, Set([5, 6]))
        XCTAssertTrue(shared.isMerge)
        XCTAssertTrue(shared.isSplit)

        XCTAssertEqual(model.links[7]?.incoming, Set([5, 6]))
        XCTAssertEqual(model.links[7]?.outgoing, Set([8, 9]))
        XCTAssertEqual(model.links[10]?.incoming, Set([8, 9]))
        XCTAssertEqual(model.links[10]?.endsHere, true)
        XCTAssertFalse(try XCTUnwrap(model.links[2]).outgoing.contains(3))
    }

    func testFilteredPathPreservesOriginalNumbersAndActualEdges() throws {
        let model = StudioBranchMapModel(twoForks)
        let path = try XCTUnwrap(model.paths.first {
            $0.id == StudioRouteKey([.second, .first])
        })
        let links = StudioBranchMapModel.connect([path])
        XCTAssertEqual(links[4]?.incoming, Set([3]))
        XCTAssertEqual(links[4]?.outgoing, Set([6]))
        XCTAssertEqual(links[7]?.outgoing, Set([8]))
        XCTAssertNil(links[2])
        XCTAssertNil(links[5])
        XCTAssertNil(links[9])
        XCTAssertEqual(model.estimate(path).skipped, [2, 5, 9])
    }

    func testOneSceneAndConditionalEnding() throws {
        let single = StudioBranchMapModel(story([scene()]))
        let only = try XCTUnwrap(single.links[1])
        XCTAssertTrue(only.incoming.isEmpty)
        XCTAssertTrue(only.outgoing.isEmpty)
        XCTAssertTrue(only.endsHere)
        XCTAssertFalse(only.isSplit)

        let model = StudioBranchMapModel(story([
            scene(game: .fork), scene(.first), scene(.second), scene(), scene(.first)
        ]))
        let shared = try XCTUnwrap(model.links[4])
        XCTAssertTrue(shared.endsHere)
        XCTAssertEqual(shared.outgoing, Set([5]))
        XCTAssertTrue(shared.isSplit)
    }

    func testMissingPrerequisiteWrongForkAndUnreachableScenes() {
        let draft = story([scene(.first), scene(.second, game: .fork), scene()])
        let model = StudioBranchMapModel(draft)
        XCTAssertTrue(model.issues.contains { $0.contains("缺少前置") })
        XCTAssertTrue(model.issues.contains { $0.contains("错支") })
        XCTAssertTrue(model.issues.contains { $0.contains("第 1 场") && $0.contains("不可达") })
        XCTAssertTrue(model.issues.contains { $0.contains("第 2 场") && $0.contains("不可达") })
        XCTAssertNil(model.links[1])
        XCTAssertNil(model.links[2])
        XCTAssertNotNil(model.links[3])
    }

    func testDuplicateIdentifiersRemainSeparateNumberedNodes() {
        var draft = twoForks
        draft.scenes[2].id = draft.scenes[1].id
        let model = StudioBranchMapModel(draft)
        XCTAssertTrue(model.issues.contains {
            $0.contains("第 3 场") && $0.contains("第 2 场") && $0.contains("编号重复")
        })
        XCTAssertNotNil(model.links[2])
        XCTAssertNotNil(model.links[3])
        XCTAssertThrowsError(try StudioBranchMapEdit(draft, number: 2, to: .both))
    }

    func testMissingExclusiveBranchProducesCanonicalConflict() throws {
        let draft = story([scene(game: .fork), scene(.first), scene()])
        let issue = try XCTUnwrap(draft.routeIssue)
        let model = StudioBranchMapModel(draft)
        XCTAssertTrue(model.issues.contains { $0.contains(issue) })

        let repair = try StudioBranchMapEdit(draft, number: 3, to: .second)
        XCTAssertNil(repair.after.routeIssue)
        XCTAssertTrue(StudioBranchMapModel(repair.after).issues.isEmpty)
        XCTAssertEqual(try repair.undo(in: repair.after), draft)
    }

    func testMissingCluesAndSkippedEvidenceAreDistinguished() throws {
        var partner = scene(.first, game: .partners)
        partner.clueA = "人物线索"
        partner.clueB = "  "
        let draft = story([scene(game: .fork), partner, scene(.second), scene()])
        let model = StudioBranchMapModel(draft)
        XCTAssertTrue(model.issues.contains {
            $0.contains("第 2 场") && $0.contains("漏证风险")
        })
        let first = try XCTUnwrap(model.paths.first { $0.id == .first })
        let second = try XCTUnwrap(model.paths.first { $0.id == .second })
        XCTAssertEqual(model.estimate(first).skipped, [3])
        XCTAssertEqual(model.estimate(second).skipped, [2])
        XCTAssertEqual(first.cooperative, [2])
        XCTAssertTrue(second.cooperative.isEmpty)
    }

    func testEditChangesOnlyRequestedRouteAndUndoRestoresExactDraft() throws {
        var draft = twoForks
        draft.scenes[4].hint = "保留提示"
        draft.scenes[4].clueA = "保留线索"
        let edit = try StudioBranchMapEdit(draft, number: 5, to: .second)
        var expected = draft
        expected.scenes[4].route = .second
        XCTAssertEqual(edit.before, draft)
        XCTAssertEqual(edit.after, expected)
        XCTAssertEqual(edit.after.scenes.map(\.id), draft.scenes.map(\.id))
        XCTAssertNil(edit.after.routeIssue)

        let updated = StudioBranchMapModel(edit.after)
        XCTAssertEqual(updated.links[4]?.outgoing, Set([5, 7]))
        XCTAssertEqual(updated.links[5]?.outgoing, Set([6]))
        let restored = try edit.undo(in: edit.after)
        XCTAssertEqual(restored, draft)
        XCTAssertThrowsError(try edit.undo(in: restored))
    }

    func testStaleUndoCannotOverwriteBodyRouteOrOrderChanges() throws {
        let edit = try StudioBranchMapEdit(twoForks, number: 5, to: .both)
        var changed = edit.after
        changed.scenes[0].prompt = "其他编辑"
        XCTAssertThrowsError(try edit.undo(in: changed))

        changed = edit.after
        changed.scenes[4].route = .second
        XCTAssertThrowsError(try edit.undo(in: changed))

        changed = edit.after
        changed.scenes.swapAt(1, 2)
        XCTAssertThrowsError(try edit.undo(in: changed))
    }

    func testInvalidEditDoesNotMutateDraftOrInvalidatePreviousUndo() throws {
        let original = twoForks
        let edit = try StudioBranchMapEdit(original, number: 5, to: .both)
        let draft = edit.after
        XCTAssertThrowsError(try StudioBranchMapEdit(draft, number: 2, to: .both)) { error in
            XCTAssertTrue(error.localizedDescription.contains("独有剧情"))
        }
        XCTAssertThrowsError(try StudioBranchMapEdit(draft, number: 1, to: .first))
        XCTAssertThrowsError(try StudioBranchMapEdit(draft, number: 5, to: .both))
        XCTAssertEqual(try edit.undo(in: draft), original)
    }

    func testInvalidNumbersAndEmptyStoryAreSafe() {
        let draft = twoForks
        for number in [Int.min, -1, 0, draft.scenes.count + 1, Int.max] {
            XCTAssertThrowsError(try StudioBranchMapEdit(draft, number: number, to: .both))
        }
        let empty = story([])
        let model = StudioBranchMapModel(empty)
        XCTAssertTrue(model.links.isEmpty)
        XCTAssertTrue(model.issues.contains { $0.contains("添加一个场景") })
        XCTAssertThrowsError(try StudioBranchMapEdit(empty, number: 1, to: .first))
        XCTAssertThrowsError(try StudioBranchMapEdit(story([scene()]), number: 1, to: .first))
    }

    func testInvalidForkChoicesAreReportedWithoutIndexingMissingLabels() {
        var fork = scene(game: .fork)
        fork.items = "唯一选项"
        let model = StudioBranchMapModel(story([fork, scene(.first), scene(.second)]))
        XCTAssertTrue(model.issues.contains { $0.contains("两行选项") })
        XCTAssertEqual(model.paths.count, 2)
        XCTAssertEqual(model.links[1]?.outgoing, Set([2, 3]))
    }

    func testEstimateUsesVisitedScenesAndConsecutivePathOrder() throws {
        var partner = scene(.first, game: .partners)
        partner.clueA = "甲线索"
        partner.clueB = "乙线索"
        let draft = story([
            scene(game: .fork), partner, scene(.second),
            scene(.first, game: .order), scene(game: .shake),
            scene(), scene(game: .scratch)
        ])
        let model = StudioBranchMapModel(draft)
        let first = try XCTUnwrap(model.paths.first { $0.id == .first })
        let estimate = model.estimate(first)
        XCTAssertEqual(estimate.tasks, 6)
        XCTAssertEqual(estimate.characters, 24)
        XCTAssertEqual(try XCTUnwrap(estimate.density), 250, accuracy: 0.001)
        XCTAssertEqual(estimate.longestLoad, [2, 4, 5])
        XCTAssertEqual(estimate.gestures, [5, 7])
        XCTAssertEqual(first.cooperative, [2])

        let second = try XCTUnwrap(model.paths.first { $0.id == .second })
        XCTAssertTrue(model.estimate(second).longestLoad.isEmpty)
        XCTAssertEqual(model.estimate(second).characters, 20)
    }

    func testZeroReadingLengthAvoidsInvalidDensity() throws {
        var blank = scene()
        blank.prompt = ""
        blank.payoff = ""
        let model = StudioBranchMapModel(story([blank]))
        let estimate = model.estimate(try XCTUnwrap(model.paths.first))
        XCTAssertEqual(estimate.characters, 0)
        XCTAssertNil(estimate.density)
        XCTAssertFalse(model.issues.isEmpty)
    }

    func testMaximumSupportedForksAnd128Scenes() throws {
        var scenes = [Scene]()
        for _ in 0..<StudioStory.maximumForks {
            scenes += [scene(game: .fork), scene(.first), scene(.second)]
        }
        while scenes.count < 128 { scenes.append(scene()) }
        let draft = story(scenes)
        let model = StudioBranchMapModel(draft)
        XCTAssertTrue(model.issues.isEmpty)
        XCTAssertEqual(model.paths.count, 1 << StudioStory.maximumForks)
        XCTAssertEqual(Set(model.paths.map(\.id)).count, model.paths.count)
        XCTAssertEqual(model.links.count, 128)
        XCTAssertEqual(model.links[128]?.endsHere, true)
        for path in model.paths {
            XCTAssertEqual(path.numbers.count, 128 - StudioStory.maximumForks)
            XCTAssertEqual(model.estimate(path).skipped.count, StudioStory.maximumForks)
        }
        XCTAssertEqual(StudioBranchMapModel(draft).links, model.links)
    }

    func testExcessForksDoNotFabricateUnreachableResults() {
        var scenes = [Scene]()
        for _ in 0...StudioStory.maximumForks {
            scenes += [scene(game: .fork), scene(.first), scene(.second)]
        }
        let model = StudioBranchMapModel(story(scenes))
        XCTAssertTrue(model.paths.isEmpty)
        XCTAssertTrue(model.links.isEmpty)
        XCTAssertTrue(model.issues.contains { $0.contains("超过上限") })
        XCTAssertFalse(model.issues.contains { $0.contains("所有路径均不可达") })
    }
}

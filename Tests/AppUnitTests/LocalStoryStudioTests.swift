import XCTest
@testable import Questify

final class LocalStoryStudioTests: XCTestCase {
    func testDiffUsesStableSceneIDsWithinOneProjectAndIgnoresInsertedOffsets() {
        let old = StudioStory.ferry()
        var next = old
        next.scenes.insert(.init(game: .shake, prompt: "新场", payoff: "回应"), at: 0)
        let inserted = StudioRevisionDiff(old: old, new: next)
        XCTAssertEqual(inserted.added, 1)
        XCTAssertEqual(inserted.moved, 0)
        next.scenes[1].payoff += "新线索"
        next.scenes.swapAt(1, 2)
        next.title += "新稿"
        next.style = .cyber
        let changed = StudioRevisionDiff(old: old, new: next)
        XCTAssertEqual(changed.moved, 2)
        XCTAssertEqual(changed.modified, 1)
        XCTAssertTrue(changed.titleChanged && changed.styleChanged)
        next.scenes.append(next.scenes[1])
        XCTAssertEqual(StudioRevisionDiff(old: next, new: old).removed, 2)
    }

    func testNewSubjectKeepsTheMechanicsAndDropsEveryAuthoredField() throws {
        let reference = try XCTUnwrap(StudioStory.examples.first { $0.scenes.count == 14 })
        var draft = reference.emptyAdaptation()
        XCTAssertTrue(draft.title.isEmpty)
        XCTAssertNotNil(draft.issue)
        XCTAssertTrue(Set(draft.scenes.map(\.id)).isDisjoint(with: reference.scenes.map(\.id)))
        XCTAssertTrue(draft.scenes.allSatisfy {
            $0.prompt.isEmpty && $0.payoff.isEmpty && $0.hint.isEmpty && ($0.clueA.isEmpty || $0.suggestsRoute) &&
                $0.clueB.isEmpty && ($0.game == .field ? StudioField.keys.contains($0.items) :
                    ($0.game == .kit ? StudioKitRules.kinds.contains($0.items) : $0.items.isEmpty))
        })
        XCTAssertEqual(draft.differentSteps(from: reference), [])
        draft.scenes[0].game = .partners
        draft.scenes.removeLast()
        XCTAssertEqual(draft.differentSteps(from: reference), [1, 14])
    }

    func testBothOriginalThemesHaveDistinctPlayableBranches() throws {
        let ferry = StudioStory.ferry(), greenhouse = StudioStory.greenhouse()
        XCTAssertNotEqual(ferry.style, greenhouse.style)
        for story in [ferry, greenhouse] {
            XCTAssertFalse(story.scenes.contains { $0.game == .field })
        }
        let files = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: "StudioStories") ?? []
        XCTAssertEqual(StudioStory.examples.count, files.count)
        XCTAssertGreaterThanOrEqual(StudioStory.examples.filter { $0.scenes.count == 24 }.count, 2)
        XCTAssertTrue(StudioStory.examples.contains { $0.scenes.count == 14 })
        var completedOriginals = 0
        for story in [ferry, greenhouse] + StudioStory.examples {
            XCTAssertEqual(try StudioStory.decodeDocument(story.encodedFile()), story)
            XCTAssertNil(story.issue)
            let paths = StudioRehearsalPlan(story: story).routes
            XCTAssertEqual(paths.count, 1 << story.scenes.filter { $0.game == .fork }.count)
            var completed = Set<[Int]>()
            for path in paths {
                var run = StudioRun()
                var visited: [Int] = []
                while story.scenes.indices.contains(run.index) {
                    let scene = story.scenes[run.index]
                    guard !visited.contains(run.index + 1) else { return XCTFail("Unexpected loop") }
                    visited.append(run.index + 1)
                    run.prepareKit(in: story)
                    let before = run
                    run.advance(from: scene.id, in: story)
                    XCTAssertEqual(before, run)
                    let answer: StudioRun.Answer
                    switch scene.game {
                    case .scratch: answer = .reveal
                    case .quiz, .find:
                        XCTAssertFalse(run.submit(.pick(scene.choices[1]), for: scene.id, in: story))
                        answer = .pick(scene.choices[0])
                    case .partners:
                        XCTAssertFalse(run.submit(.partners(scene.choices[0], read: [1]), for: scene.id, in: story))
                        answer = .partners(scene.choices[0], read: [1, 2])
                    case .order:
                        XCTAssertFalse(run.submit(.order(Array(scene.choices.reversed())), for: scene.id, in: story))
                        answer = .order(scene.choices)
                    case .fork:
                        guard path.id.choices.indices.contains(run.routeHistory.count) else { return XCTFail("Unexpected fork") }
                        XCTAssertFalse(run.submit(.pick(""), for: scene.id, in: story))
                        let route = path.id.choices[run.routeHistory.count]
                        answer = .pick(scene.choices[route == .first ? 0 : 1])
                    case .kit:
                        let board = try XCTUnwrap(run.kit)
                        answer = try studioFixtureAnswer(scene, board)
                        if board.kind == "trueFalse", case let .kit(id, values) = answer {
                            let wrong = values == ["0"] ? ["1"] : ["0"]
                            XCTAssertFalse(run.submit(.kit(id, wrong), for: scene.id, in: story))
                        }
                    case .shake: answer = .pulses(3)
                    case .field:
                        if scene.items == "site" {
                            // The host receives .field only after the actual archive gate accepts the answer.
                            let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
                            let key = try XCTUnwrap(scene.clueB.split(whereSeparator: \.isNewline).last)
                            let alias = try XCTUnwrap(key.split { "：:|｜".contains($0) }.dropFirst().first)
                            XCTAssertFalse(puzzle.accepts("", via: .archive))
                            guard puzzle.accepts(String(alias), via: .archive) else {
                                return XCTFail("Archive route blocked at scene \(run.index + 1)")
                            }
                        }
                        answer = .field
                    }
                    XCTAssertEqual(run, before)
                    guard run.submit(answer, for: scene.id, in: story) else { return XCTFail("Unplayable scene") }
                    XCTAssertFalse(run.submit(answer, for: scene.id, in: story))
                    run.advance(from: scene.id, in: story)
                    run = try JSONDecoder().decode(StudioRun.self, from: JSONEncoder().encode(run))
                    XCTAssertTrue(run.valid(in: story))
                }
                XCTAssertEqual(run.index, story.scenes.count)
                XCTAssertFalse(run.solved)
                XCTAssertTrue(completed.insert(visited).inserted)
                XCTAssertEqual(visited, path.numbers)
                XCTAssertEqual(run.routeHistory, path.id.choices)
                XCTAssertEqual(run.route, path.id.choices.last ?? .both)
                // These original itineraries must still visit the authored scenes even if both
                // the planner and the run accidentally start interpreting the graph identically.
                let choices = path.id.choices
                let first = choices.first == .first
                if story == ferry {
                    XCTAssertEqual(visited, [1, 2, 3, first ? 4 : 5, 6])
                } else if story == greenhouse {
                    XCTAssertEqual(visited, [1, 2, first ? 3 : 4, 5])
                } else if story.scenes.count == 14 {
                    XCTAssertEqual(visited, Array(1...10) + (first ? [11, 12] : [13, 14]))
                } else if story.scenes.count == 24 {
                    XCTAssertEqual(choices.count, 2)
                    var expected = Array(1...9)
                    expected += first ? [10, 11] : [12, 13]
                    expected += Array(14...19)
                    expected += choices.last == .first ? [20, 21] : [22, 23]
                    expected.append(24)
                    XCTAssertEqual(visited, expected)
                }
            }
            XCTAssertEqual(completed.count, paths.count)
            completedOriginals += completed.count
        }
        XCTAssertGreaterThanOrEqual(completedOriginals, 14)
    }

    func testChangingLookPreservesTheCompleteSceneGraph() throws {
        XCTAssertEqual(Set(StudioStory.Style.allCases.map { $0.rawValue.uppercased() }), Set(CYThemeLook.Style.allCases.map { $0.rawValue }))
        let original = StudioStory.greenhouse()
        for style in StudioStory.Style.allCases {
            var next = original
            next.style = style
            let copy = try StudioStory.decodeDocument(next.encodedFile())
            XCTAssertEqual(copy.style, style)
            XCTAssertEqual(copy.scenes, original.scenes)
        }
    }

    func testWrongGuessesPartialTeamAndStaleCallbacksCannotPass() {
        for kind in [StudioStory.Game.quiz, .find, .partners, .order, .shake, .scratch] {
            let scene = StudioStory.Scene(game: kind, prompt: "判断", items: "甲\n乙", payoff: "完成", clueA: "一", clueB: "二")
            let story = StudioStory(title: "验题", style: .paper, scenes: [scene])
            var run = StudioRun()
            XCTAssertNil(story.issue)
            for wrong in [StudioRun.Answer.pick("乙"), .partners("甲", read: [1]), .order(["乙", "甲"]), .pulses(2), .field] {
                XCTAssertFalse(run.submit(wrong, for: scene.id, in: story))
            }
            XCTAssertFalse(run.submit(.reveal, for: UUID(), in: story))
            XCTAssertEqual(run, StudioRun())
        }
    }

    func testDraftCanChangeWhileFrozenVersionsAndTheirBookmarksSurviveReloadAndRollback() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("library.json")
        var project = StudioProject(draft: .ferry())
        let original = project.draft
        try project.freeze()
        var run = StudioRun()
        XCTAssertTrue(run.submit(.reveal, for: original.scenes[0].id, in: original))
        run.advance(from: original.scenes[0].id, in: original)
        project.draft.title = "重写"
        project.draft.scenes[0].game = .shake
        try project.freeze()
        try project.freeze()
        try project.bookmark(run, version: 1)
        XCTAssertEqual(project.current, 2)
        XCTAssertEqual(project.editions.count, 2)
        XCTAssertEqual(project.editions[1].run, StudioRun())
        let archive = StudioArchive(projects: [project])
        try archive.save(to: file)
        let copies = try StudioArchive.frozenCopies(from: file)
        XCTAssertEqual(copies.map(\.version), [2, 1])
        XCTAssertEqual(copies.last?.story, original)
        var restored = try XCTUnwrap(StudioArchive.read(from: file).projects.first)
        XCTAssertEqual(restored, project)
        restored.restore(1)
        XCTAssertEqual(restored.current, 1)
        XCTAssertEqual(restored.draft, original)
        XCTAssertEqual(restored.editions[0].run.index, 1)
        XCTAssertEqual(restored.editions[1].story.title, "重写")
        XCTAssertThrowsError(try restored.bookmark(run, version: 3))
        try Data("{}".utf8).write(to: file)
        XCTAssertThrowsError(try StudioArchive.read(from: file))
    }

    func testBrokenDraftCannotBecomeEditionOrOverwriteHistory() throws {
        var project = StudioProject(draft: .ferry())
        try project.freeze()
        let saved = project.editions
        project.draft.scenes.removeAll { $0.route == .first }
        XCTAssertThrowsError(try project.freeze())
        project.draft = .greenhouse()
        project.draft.scenes[0].clueB = " "
        XCTAssertThrowsError(try project.freeze())
        project.draft = .ferry()
        project.draft.scenes[0].route = .second
        XCTAssertThrowsError(try project.freeze())
        project.draft = .ferry()
        project.draft.scenes[1].items = "鹤\n鹤"
        XCTAssertThrowsError(try project.freeze())
        project.draft = .greenhouse()
        project.draft.scenes.append(project.draft.scenes[0])
        XCTAssertThrowsError(try project.freeze())
        XCTAssertEqual(project.editions, saved)
    }

    func testTransferIncludesOnlyContentAndGetsFreshLocalIdentity() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: file) }
        var project = StudioProject(draft: .ferry())
        try project.freeze()
        project.draft.title = "尚未冻结的草稿"
        let bytes = try project.editions[0].story.encodedFile()
        let envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(Set(envelope.keys), ["format", "story"])
        let content = try XCTUnwrap(envelope["story"] as? [String: Any])
        XCTAssertEqual(Set(content.keys), ["title", "style", "scenes"])
        try bytes.write(to: file)
        let imported = try StudioStory.readFile(file)
        XCTAssertNotEqual(imported.title, project.draft.title)
        XCTAssertTrue(Set(imported.scenes.map(\.id)).isDisjoint(with: project.draft.scenes.map(\.id)))
        XCTAssertEqual(imported.scenes.map(\.prompt), project.draft.scenes.map(\.prompt))
        XCTAssertNil(imported.issue)
    }

    func testFieldKeyIsBoundAndOnlyFieldResultAdvancesIt() {
        var scene = StudioStory.Scene(game: .field, prompt: "调频", items: "unknown-plugin", payoff: "调谐完成")
        XCTAssertNotNil(scene.issue)
        scene.items = "director"
        XCTAssertNotNil(scene.issue)
        scene.clueA = "人物线"; scene.clueB = "物证线"
        XCTAssertNil(scene.issue)
        scene.items = "site"
        XCTAssertNotNil(scene.issue)
        scene.clueA = "演练城 · 纸桥"
        scene.clueB = "档案里画有三座桥。\n答案：3|三|三座"
        XCTAssertNil(scene.issue)
        let evidence = StudioSitePuzzle(scene: scene)
        XCTAssertEqual(evidence?.evidence, "档案里画有三座桥。")
        XCTAssertEqual(evidence?.accepts("三座", via: .archive), true)
        scene.items = "dial"
        let story = StudioStory(title: "调频实验", style: .cyber, scenes: [scene])
        XCTAssertNil(story.issue)
        var run = StudioRun()
        XCTAssertFalse(run.submit(.pick("dial"), for: scene.id, in: story))
        XCTAssertFalse(run.submit(.reveal, for: scene.id, in: story))
        XCTAssertTrue(run.submit(.field, for: scene.id, in: story))
    }
}

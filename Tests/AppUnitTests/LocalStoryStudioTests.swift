import CryptoKit
import XCTest
@testable import Questify

final class LocalStoryStudioTests: XCTestCase {
    private func echoStory() -> StudioStory {
        var scenes: [StudioStory.Scene] = []
        for prompt in ["保管信件", "选择路口", "确定归程"] {
            scenes.append(.init(game: .fork, prompt: prompt, items: "甲\n乙", payoff: "已选"))
            scenes.append(.init(game: .shake, prompt: "左", payoff: "经过", route: .first))
            scenes.append(.init(game: .shake, prompt: "右", payoff: "经过", route: .second))
        }
        let first = scenes[0].id
        scenes.append(.init(game: .shake, prompt: "抵达", payoff: "信已送出",
                            echo: .init(source: first, first: "信封完好", second: "另附一封回信")))
        return StudioStory(title: "回邮", style: .paper, scenes: scenes)
    }

    func testEchoUsesTheChosenEarlierForkOnlyAfterSolvingAndSurvivesResume() throws {
        let story = echoStory()
        XCTAssertNil(story.issue)
        let routes = StudioRehearsalPlan(story: story).routes
        XCTAssertEqual(routes.count, 8)
        for path in routes {
            var run = StudioRun()
            for number in path.numbers {
                let scene = story.scenes[number - 1]
                XCTAssertEqual(run.index, number - 1)
                XCTAssertNil(run.echoText(in: story))
                let answer: StudioRun.Answer
                if scene.game == .fork {
                    answer = .pick(path.id.choices[run.routeHistory.count] == .first ? "甲" : "乙")
                } else {
                    XCTAssertFalse(run.submit(.pulses(1), for: scene.id, in: story))
                    XCTAssertNil(run.echoText(in: story))
                    answer = .pulses(3)
                }
                XCTAssertTrue(run.submit(answer, for: scene.id, in: story))
                run = try JSONDecoder().decode(StudioRun.self, from: JSONEncoder().encode(run))
                let expected = path.id.choices[0] == .first ? "信封完好" : "另附一封回信"
                XCTAssertEqual(run.echoText(in: story), number == 10 ? expected : nil)
                if number == 10 {
                    var changed = story
                    changed.scenes[9].echo?.first = "改稿后"
                    XCTAssertNil(run.echoText(in: changed))
                    XCTAssertFalse(run.valid(in: changed))
                }
                run.advance(from: scene.id, in: story)
            }
            XCTAssertEqual(run.index, 10)
            XCTAssertNil(run.echoText(in: story))
        }
    }

    func testEchoRequiresAnEarlierSharedForkAndReservesCombinedFeedbackSpace() throws {
        let original = echoStory()
        let echo = try XCTUnwrap(original.scenes[9].echo)
        var missing = original
        missing.scenes.removeFirst(3)
        XCTAssertNotNil(missing.routeIssue)
        var reordered = original
        let target = reordered.scenes.removeLast()
        reordered.scenes.insert(target, at: 0)
        XCTAssertNotNil(reordered.routeIssue)
        for index in [1, 2, 3] {
            var invalid = original
            invalid.scenes[index].echo = echo
            XCTAssertNotNil(invalid.issue)
        }
        var selfReference = original
        selfReference.scenes[9].echo?.source = original.scenes[9].id
        XCTAssertNotNil(selfReference.issue)
        var scene = original.scenes[9]
        for text in [" ", " 另附一封回信 ", "甲\n乙", "甲\u{2028}乙", "甲\u{0001}乙",
                     "https://example.test", "ｗｗｗ.example.test", String(repeating: "风", count: 301)] {
            scene.echo?.first = text
            XCTAssertNotNil(scene.issue)
        }
        scene.echo?.first = String(repeating: "风", count: 300)
        scene.payoff = String(repeating: "岸", count: 4096 - 301)
        XCTAssertNil(scene.issue)
        scene.payoff += "岸"
        XCTAssertNotNil(scene.issue)
        scene.game = .kit
        scene.items = "branch"
        scene.clueA = "签收\n代收"
        scene.clueB = "本人\n家人"
        scene.payoff = String(repeating: "岸", count: 4096 - 301 - 301)
        XCTAssertNil(scene.issue)
        scene.payoff += "岸"
        XCTAssertNotNil(scene.issue)
    }

    func testV1CanonicalBytesAndLegacyBookmarkCannotRevealV2Echo() throws {
        let canonical = #"{"format":"chein.studio/1","story":{"scenes":[{"clueA":"","clueB":"","game":"shake","hint":"","id":"F95C1DF9-4E47-4D86-9F4B-D23C05543BF3","items":"","payoff":"完成","prompt":"摇动","route":"both"}],"style":"paper","title":"旧稿"}}"#
        let bytes = Data(canonical.utf8)
        XCTAssertEqual(try StudioStory.decodeDocument(bytes).encodedFile(), bytes)
        var draft = echoStory()
        draft.scenes.removeSubrange(3..<9)
        XCTAssertNil(draft.issue)
        let raw = Data(#"{"index":3,"route":"second","solved":true}"#.utf8)
        let legacy = try JSONDecoder().decode(StudioRun.self, from: raw)
        XCTAssertFalse(legacy.valid(in: draft))
        XCTAssertNil(legacy.echoText(in: draft))
        draft.scenes[3].echo = nil
        XCTAssertTrue(legacy.valid(in: draft))
    }

    func testEchoDocumentsRejectMixedVersionsNullAndDuplicateOrUnexpectedKeys() throws {
        let story = echoStory()
        let bytes = try story.encodedFile()
        let v2 = String(decoding: bytes, as: UTF8.self)
        XCTAssertTrue(v2.contains(#""format":"chein.studio/2""#))
        XCTAssertEqual(try StudioStory.decodeDocument(bytes), story)
        var plain = story
        plain.scenes[9].echo = nil
        let v1 = String(decoding: try plain.encodedFile(), as: UTF8.self)
        XCTAssertTrue(v1.contains(#""format":"chein.studio/1""#))
        XCTAssertFalse(v1.contains(#""echo":"#))
        XCTAssertEqual(try StudioStory.decodeDocument(Data(v1.utf8)), plain)
        func reject(_ original: String, _ key: String, _ replacement: String) {
            let invalid = original.replacingOccurrences(of: key, with: replacement)
            XCTAssertNotEqual(original, invalid)
            XCTAssertThrowsError(try StudioStory.decodeDocument(Data(invalid.utf8)))
        }
        reject(v1, "chein.studio/1", "chein.studio/2")
        reject(v2, "chein.studio/2", "chein.studio/1")
        reject(v1, #""game":"#, #""echo":null,"game":"#)
        reject(v2, #""game":"#, #""unexpected":false,"game":"#)
        reject(v2, #""first":"#, #""unknown":true,"first":"#)
        reject(v2, #""first":"#, #""\u0066irst":"重复","first":"#)
        reject(v2, #""first":"#, #""wrong":"#)
        reject(v2, #""first":"信封完好""#, #""first":null"#)
        reject(v2, #""echo":{"#, #""echo":null,"echo":{"#)
        reject(v2, #""echo":{"#, #""echo":["#)
    }

    func testEchoImportAndAdaptationRemapReferencesAndCompareOrdinals() throws {
        let original = echoStory()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: file) }
        let data = try original.encodedFile()
        try data.write(to: file)
        var imported = try StudioStory.readFile(file)
        func check(_ copy: StudioStory) {
            XCTAssertTrue(Set(copy.scenes.map(\.id)).isDisjoint(with: original.scenes.map(\.id)))
            XCTAssertEqual(copy.scenes[9].echo?.source, copy.scenes[0].id)
            XCTAssertTrue(copy.differentSteps(from: original).isEmpty)
        }
        check(imported)
        XCTAssertNil(imported.issue)
        imported.reidentify()
        check(imported)
        XCTAssertEqual(imported.scenes[9].echo?.first, "信封完好")
        let other = imported.scenes[3].id
        imported.scenes[9].echo?.source = other
        XCTAssertNil(imported.issue)
        XCTAssertEqual(imported.differentSteps(from: original), [10])
        let template = original.emptyAdaptation()
        check(template)
        XCTAssertEqual(template.scenes[9].echo?.first, "")
        XCTAssertEqual(template.scenes[9].echo?.second, "")
        XCTAssertNotNil(template.issue)
        #if DEBUG
        let document = String(decoding: data, as: UTF8.self)
        let project = StudioVaultIndex.Project(projectId: UUID(), revision: 1, currentVersion: 1,
                                               latestVersion: 1, deleted: false, title: original.title)
        let copy = StudioVaultIndex.Copy(projectId: project.id, version: 1, document: document)
        check(try copy.localDraft(from: project, version: 1).draft)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let manuscript = StudioManuscript(submissionId: UUID(), vaultId: UUID(), projectId: project.id,
                                          version: 1, digest: digest, document: document)
        let raw: [String: Any] = ["id": 1, "submissionId": manuscript.submissionId.uuidString,
                                  "vaultId": manuscript.vaultId.uuidString, "projectId": project.id.uuidString,
                                  "version": 1, "status": "APPROVED", "title": original.title, "digest": digest]
        let item = try JSONDecoder().decode(StudioReviewHistory.Item.self, from: JSONSerialization.data(withJSONObject: raw))
        check(try manuscript.recover(item).draft)
        #endif
    }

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

    func testWritingQueueVisitsBothBranchesOfAnEmpty24SceneAdaptationInManuscriptOrder() throws {
        let reference = try XCTUnwrap(StudioStory.examples.first { $0.scenes.count == 24 })
        var draft = reference.emptyAdaptation()
        let ids = draft.scenes.map(\.id)
        XCTAssertEqual(draft.issue, "请填写主题名称")
        XCTAssertEqual(draft.writingIssues.map(\.number), Array(1...24))
        XCTAssertEqual(draft.writingIssues.map(\.id), ids)
        XCTAssertEqual(draft.writingIssues.first?.reason, "请填写剧情和完成后的回应")
        draft.title = "改编稿"
        for (index, original) in reference.scenes.enumerated() {
            let next = try XCTUnwrap(draft.writingIssues.first)
            XCTAssertEqual(next.id, ids[index])
            XCTAssertEqual(next.number, index + 1)
            var edited = original
            edited.id = next.id
            if let source = draft.scenes[index].echo?.source { edited.echo?.source = source }
            draft[editing: next.id] = edited
            // The open editor can still edit the same scene after its last required field is filled.
            draft[editing: next.id]?.hint = "补充提示"
            XCTAssertEqual(draft.scenes[index].hint, "补充提示")
        }
        XCTAssertTrue(draft.writingIssues.isEmpty)
        XCTAssertNil(draft.issue)
        XCTAssertEqual(draft.differentSteps(from: reference), [])
    }

    func testWritingTargetSurvivesMovesAndRejectsDeletedOrAmbiguousIDs() throws {
        var draft = StudioStory(title: "试写", style: .paper, scenes: [
            .init(game: .shake, prompt: "", payoff: "收到"),
            .init(game: .partners, prompt: "核对", items: "甲\n乙", payoff: "")
        ])
        let target = try XCTUnwrap(draft.writingIssues.first)
        XCTAssertEqual(target.reason, "请填写剧情")
        draft.scenes.swapAt(0, 1)
        XCTAssertEqual(draft.writingIssues.first?.reason, "请填写完成后的回应")
        XCTAssertEqual(draft.writingIssues.last?.number, 2)
        draft[editing: target.id]?.prompt = "敲门"
        XCTAssertEqual(draft.scenes.map(\.prompt), ["核对", "敲门"])
        draft.scenes[0].payoff = "已核对"
        XCTAssertEqual(draft.writingIssues.map(\.reason), ["两位玩家各需要一份线索"])

        let deleted = draft.scenes.removeLast()
        let remaining = draft.scenes[0]
        draft[editing: target.id] = deleted
        draft[editing: remaining.id] = deleted
        XCTAssertNil(draft[editing: target.id])
        XCTAssertEqual(draft.scenes, [remaining])
        draft.scenes.append(remaining)
        XCTAssertTrue(draft.writingIssues.isEmpty)
        XCTAssertNil(draft[editing: remaining.id])
        XCTAssertEqual(draft.issue, "场景编号重复")
    }

    func testWritingIssuesUseWholeStoryReceiptsAndLeaveRouteValidationIntact() {
        let receipt = String(repeating: "b", count: 64)
        var draft = StudioStory(title: "试写", style: .paper, scenes: [
            .init(game: .shake, prompt: receipt, payoff: "完成"),
            .init(game: .field, prompt: "倾听", items: "clip", payoff: "完成",
                  clueA: "audio:7:1:" + receipt, clueB: "文字线索")
        ])
        XCTAssertNil(draft.scenes[0].issue)
        XCTAssertEqual(draft.writingIssues.map(\.number), [1])
        XCTAssertEqual(draft.writingIssues.first?.reason, "请从正文和标题移除音视频引用或回执")
        draft.scenes[0].prompt = "摇动"
        draft.scenes[0].route = .second
        XCTAssertTrue(draft.writingIssues.isEmpty)
        XCTAssertEqual(draft.issue, "第 1 场 · 要先放置分支选择")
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

    // Use the source markers and the two requested choices, independently of planner and run.
    private func expectedLongRoute(_ story: StudioStory, choices: [StudioStory.Route]) throws -> [Int] {
        let forks = story.scenes.indices.filter { story.scenes[$0].game == .fork }
        guard forks.count == 2, choices.count == 2 else {
            XCTFail("A 24-scene manuscript requires two forks and two choices")
            return []
        }
        return try story.scenes.indices.compactMap { index in
            let marker = story.scenes[index].route
            if marker == .both { return index + 1 }
            let segment = try XCTUnwrap(forks.lastIndex { $0 < index })
            return marker == choices[segment] ? index + 1 : nil
        }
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
        let golden: Set<String> = ["zz-kite.json", "zz-lowtide.json", "zz-shadowstage.json", "zz-wintergarden.json"]
        // StudioStory.examples reads the same files in filename order and gives each copy fresh scene IDs.
        let names = files.map(\.lastPathComponent).sorted()
        XCTAssertTrue(golden.isSubset(of: Set(names)))
        let examples = Array(zip(names, StudioStory.examples))
        var completedOriginals = 0
        for (name, story) in [("", ferry), ("", greenhouse)] + examples {
            if golden.contains(name) {
                XCTAssertEqual(story.scenes.count, 24, name)
                let forks = story.scenes.indices.filter { story.scenes[$0].game == .fork }.map { $0 + 1 }
                XCTAssertEqual(forks, [9, name == "zz-kite.json" ? 17 : 19], name)
            }
            XCTAssertEqual(try StudioStory.decodeDocument(story.encodedFile()), story)
            XCTAssertNil(story.issue)
            let paths = StudioRehearsalPlan(story: story).routes
            XCTAssertEqual(paths.count, 1 << story.scenes.filter { $0.game == .fork }.count)
            let combinations: [[StudioStory.Route]]
            if story.scenes.count == 24 {
                combinations = [[.first, .first], [.first, .second], [.second, .first], [.second, .second]]
                XCTAssertEqual(paths.map(\.id.choices), combinations, name)
            } else {
                combinations = paths.map(\.id.choices)
            }
            var completed = Set<[Int]>()
            for choices in combinations {
                let path = try XCTUnwrap(paths.first { $0.id.choices == choices }, name)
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
                        guard choices.indices.contains(run.routeHistory.count) else { return XCTFail("Unexpected fork") }
                        XCTAssertFalse(run.submit(.pick(""), for: scene.id, in: story))
                        let route = choices[run.routeHistory.count]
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
                    XCTAssertNil(run.echoText(in: story))
                    guard run.submit(answer, for: scene.id, in: story) else { return XCTFail("Unplayable scene") }
                    if let echo = scene.echo {
                        let forks = story.scenes.filter { $0.game == .fork }
                        let at = try XCTUnwrap(forks.firstIndex { $0.id == echo.source })
                        let expected = choices[at] == .first ? echo.first : echo.second
                        XCTAssertEqual(run.echoText(in: story), expected)
                        let resumed = try JSONDecoder().decode(StudioRun.self, from: JSONEncoder().encode(run))
                        XCTAssertEqual(resumed.echoText(in: story), expected)
                    }
                    XCTAssertFalse(run.submit(answer, for: scene.id, in: story))
                    run.advance(from: scene.id, in: story)
                    run = try JSONDecoder().decode(StudioRun.self, from: JSONEncoder().encode(run))
                    XCTAssertTrue(run.valid(in: story))
                }
                XCTAssertEqual(run.index, story.scenes.count)
                XCTAssertFalse(run.solved)
                XCTAssertTrue(completed.insert(visited).inserted)
                XCTAssertEqual(visited, path.numbers)
                XCTAssertEqual(run.routeHistory, choices)
                XCTAssertEqual(run.route, choices.last ?? .both)
                // These original itineraries must still visit the authored scenes even if both
                // the planner and the run accidentally start interpreting the graph identically.
                let first = choices.first == .first
                if story == ferry {
                    XCTAssertEqual(visited, [1, 2, 3, first ? 4 : 5, 6])
                } else if story == greenhouse {
                    XCTAssertEqual(visited, [1, 2, first ? 3 : 4, 5])
                } else if story.scenes.count == 14 {
                    XCTAssertEqual(visited, Array(1...10) + (first ? [11, 12] : [13, 14]))
                } else if story.scenes.count == 24 {
                    let expected = try expectedLongRoute(story, choices: choices)
                    XCTAssertEqual(expected.count, 20, name)
                    XCTAssertEqual(visited, expected, name)
                    let partners = expected.filter { story.scenes[$0 - 1].game == .partners }
                    XCTAssertEqual(partners.count, 2, name)
                    // A duet is an extra cooperative field interaction, never a substitute for a partner puzzle.
                    XCTAssertEqual(path.cooperative, expected.filter { number in
                        let scene = story.scenes[number - 1]
                        return scene.game == .partners || (scene.game == .field && scene.items == "duet")
                    }, name)
                    let recap = try XCTUnwrap(run.recap(in: story), name)
                    XCTAssertEqual(recap.stages, 20, name)
                    XCTAssertEqual(recap.partners, partners, name)
                    XCTAssertEqual(recap.decisions.map(\.scene), expected.filter { story.scenes[$0 - 1].game == .fork }, name)
                    XCTAssertEqual(recap.decisions.map(\.route), choices, name)

                    if golden.contains(name) {
                        var fixed = Array(1...9)
                        fixed += first ? [10, 11] : [12, 13]
                        if name == "zz-kite.json" {
                            fixed += Array(14...18)
                            fixed += choices.last == .first ? [19, 20] : [21, 22]
                            fixed += [23, 24]
                        } else {
                            fixed += Array(14...19)
                            fixed += choices.last == .first ? [20, 21] : [22, 23]
                            fixed.append(24)
                        }
                        XCTAssertEqual(visited, fixed, name)
                    }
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

    private func kitScene(_ prompt: String) -> StudioStory.Scene {
        .init(game: .kit, prompt: prompt, items: "trueFalse", payoff: "已核对", clueA: "甲\n乙", clueB: "乙")
    }

    func testKitPromptPreflightMatchesThePlayerBeforeFreeze() throws {
        let limit = String(repeating: "风", count: 4096)
        let invalid = ["甲\t乙", "厨师👨‍🍳", "甲\u{2028}乙", "甲\u{200B}乙", limit + "雨"]
        for prompt in invalid + ["甲\n乙", "甲\r\n乙", "风筝🪁", limit] {
            let scene = kitScene(prompt)
            let story = StudioStory(title: "试写", style: .paper, scenes: [scene])
            let board = try XCTUnwrap(StudioKitRules.open(scene.items, scene.clueA, scene.clueB,
                                                        prompt: prompt, challengeId: UUID(), now: Date()))
            let allowed = !invalid.contains(prompt)
            XCTAssertEqual(StudioKitProjection.valid(board, prompt: prompt), allowed)
            var project = StudioProject(draft: story)
            var run = StudioRun()
            run.prepareKit(in: story)
            if allowed {
                XCTAssertTrue(story.writingIssues.isEmpty)
                XCTAssertNil(story.issue)
                try project.freeze()
                XCTAssertNotNil(run.kit)
                try project.bookmark(run, version: 1)
                XCTAssertEqual(try StudioStory.decodeDocument(story.encodedFile()), story)
            } else {
                let issue = try XCTUnwrap(scene.issue)
                XCTAssertEqual(story.issue, "第 1 场 · " + issue)
                XCTAssertEqual(story.writingIssues.first?.reason, issue)
                XCTAssertTrue(issue.contains(prompt == limit + "雨" ? "4096" : "不可见字符"))
                XCTAssertNil(run.kit)
                XCTAssertThrowsError(try project.freeze())
                XCTAssertTrue(project.editions.isEmpty)
                XCTAssertThrowsError(try story.encodedFile())
            }
        }
    }

    func testLegacyKitEditionRemainsEditableWithOriginalBookmarkAndOtherProjects() throws {
        struct Legacy: Encodable {
            let id = UUID()
            let current = 1
            let draft: StudioStory
            let editions: [StudioProject.Edition]
        }
        let old = StudioStory(title: "旧稿", style: .paper, scenes: [
            .init(game: .scratch, prompt: "开封", items: "回信", payoff: "拆开"), kitScene("甲\t乙")
        ])
        var run = StudioRun()
        XCTAssertTrue(run.submit(.reveal, for: old.scenes[0].id, in: old))
        run.advance(from: old.scenes[0].id, in: old)
        XCTAssertEqual(run.index, 1)
        let legacy = Legacy(draft: old, editions: [.init(id: 1, story: old, run: run)])
        let saved = try JSONDecoder().decode(StudioProject.self, from: JSONEncoder().encode(legacy))
        var ordinary = StudioProject(draft: .greenhouse())
        try ordinary.freeze()
        let bytes = try JSONEncoder().encode(PriorLibrary(projects: [saved, ordinary]))
        var library = try JSONDecoder().decode(StudioArchive.self, from: bytes)
        XCTAssertEqual(library.isolatedCount, 0)
        XCTAssertEqual(library.projects, [saved, ordinary])
        XCTAssertEqual(library.frozenEditions.map(\.story), [ordinary.draft])
        library.projects[0].restore(1)
        XCTAssertThrowsError(try library.projects[0].freeze())
        let target = try XCTUnwrap(library.projects[0].draft.writingIssues.first)
        XCTAssertEqual(target.number, 2)
        library.projects[0].draft[editing: target.id]?.prompt = "甲 乙"
        try library.projects[0].freeze()
        let reloaded = try JSONDecoder().decode(StudioArchive.self, from: JSONEncoder().encode(library))
        XCTAssertEqual(reloaded.projects[0].current, 2)
        XCTAssertEqual(reloaded.projects[0].editions.first, saved.editions.first)
        XCTAssertEqual(reloaded.projects[1], ordinary)
        XCTAssertEqual(reloaded.frozenEditions.map(\.version), [2, 1])
    }

    func testLegacyKitFileCanBeRepairedLocallyWithoutRelaxingRemoteOrPrivacyChecks() throws {
        struct Export: Encodable {
            let format = "chein.studio/1"
            let story: StudioStory
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: file) }
        var old = StudioStory(title: "修复", style: .paper, scenes: [kitScene("厨师👨‍🍳")])
        let bytes = try JSONEncoder().encode(Export(story: old))
        XCTAssertThrowsError(try StudioStory.decodeDocument(bytes))
        try bytes.write(to: file)
        var draft = try StudioStory.readFile(file)
        XCTAssertEqual(draft.scenes[0].prompt, old.scenes[0].prompt)
        XCTAssertNotNil(draft.issue)
        draft.scenes[0].prompt = "厨师"
        XCTAssertEqual(try StudioStory.decodeDocument(draft.encodedFile()), draft)
        old.scenes[0].hint = "audio:7:1:" + String(repeating: "a", count: 64)
        try JSONEncoder().encode(Export(story: old)).write(to: file)
        XCTAssertThrowsError(try StudioStory.readFile(file))
    }

    private struct PriorLibrary: Codable {
        let projects: [StudioProject]
    }

    // Reproduce the previous on-disk format without allowing a new freeze of the unsafe scene.
    private func priorProject() throws -> StudioProject {
        struct PriorProject: Encodable {
            let id = UUID()
            let draft: StudioStory
            let current = 2
            let editions: [StudioProject.Edition]
        }
        let original = StudioStory.ferry()
        var old = original
        old.scenes[1] = .init(game: .field, prompt: "听钟声", items: "director", payoff: "回信",
                              clueA: "audio:7:0:" + String(repeating: "ba", count: 32), clueB: "两次")
        var run = StudioRun()
        XCTAssertTrue(run.submit(.reveal, for: old.scenes[0].id, in: old))
        run.advance(from: old.scenes[0].id, in: old)
        let disk = PriorProject(draft: old, editions: [
            .init(id: 1, story: original), .init(id: 2, story: old, run: run)
        ])
        return try JSONDecoder().decode(StudioProject.self, from: JSONEncoder().encode(disk))
    }

    func testIsolatesOnlyOldClipExposureAndPreservesEveryEditionAndBookmarkOnSave() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let isolated = try priorProject()
        var ordinary = StudioProject(draft: .greenhouse())
        try ordinary.freeze()
        let oldBytes = try JSONEncoder().encode(PriorLibrary(projects: [isolated, ordinary]))
        try oldBytes.write(to: file)
        var library = try StudioArchive.read(from: file)
        XCTAssertEqual(library.isolatedCount, 1)
        XCTAssertEqual(library.projects, [ordinary])
        XCTAssertEqual(library.frozenEditions.map(\.story), [ordinary.draft])
        XCTAssertEqual(try StudioArchive.frozenCopies(from: file).map(\.story), [ordinary.draft])
        XCTAssertEqual(try Data(contentsOf: file), oldBytes)
        XCTAssertThrowsError(try library.isolatedStructure(at: -1))
        XCTAssertThrowsError(try library.isolatedStructure(at: 1))
        let fresh = try library.isolatedStructure(at: 0)
        XCTAssertNotEqual(fresh.id, isolated.id)
        XCTAssertNil(fresh.current)
        XCTAssertTrue(fresh.editions.isEmpty && fresh.draft.title.isEmpty)
        XCTAssertTrue(fresh.draft.differentSteps(from: isolated.draft).isEmpty)
        XCTAssertTrue(Set(fresh.draft.scenes.map(\.id)).isDisjoint(with: isolated.draft.scenes.map(\.id)))
        XCTAssertEqual(fresh.draft.scenes[1].items, "director")
        XCTAssertTrue(fresh.draft.scenes.allSatisfy {
            $0.prompt.isEmpty && $0.hint.isEmpty && $0.clueA.isEmpty && $0.clueB.isEmpty && $0.payoff.isEmpty
        })
        XCTAssertThrowsError(try fresh.draft.encodedFile())
        library.projects.append(fresh)
        library.projects[0].draft.title = "可编辑的另一份草稿"
        try library.save(to: file)
        let stored = try JSONDecoder().decode(PriorLibrary.self, from: Data(contentsOf: file))
        XCTAssertEqual(stored.projects.count, 3)
        let retained = try XCTUnwrap(stored.projects.first { $0.id == isolated.id })
        XCTAssertEqual(retained, isolated)
        XCTAssertEqual(retained.editions[1].run.index, 1)
        XCTAssertEqual(try StudioArchive.read(from: file), library)
        XCTAssertEqual(try StudioArchive.frozenCopies(from: file).map(\.story), [ordinary.draft])
    }

    func testLegacyIsolationRejectsDuplicateIDsUnrelatedErrorsInvalidBookmarksAndNewWrites() throws {
        let prior = try priorProject()
        let encoder = JSONEncoder(), decoder = JSONDecoder()
        let validBytes = try encoder.encode(PriorLibrary(projects: [prior]))
        let twin = try decoder.decode(StudioProject.self, from: encoder.encode(prior))
        XCTAssertThrowsError(try decoder.decode(StudioArchive.self,
            from: encoder.encode(PriorLibrary(projects: [prior, twin]))))
        var damaged = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(prior)) as? [String: Any])
        let editions = try XCTUnwrap(damaged["editions"] as? [[String: Any]])
        var stale = editions
        stale[1]["run"] = ["index": 99, "route": "both", "solved": false]
        var unrelated = editions
        var badStory = prior.draft
        badStory.scenes[1].clueB = ""
        unrelated[1]["story"] = try JSONSerialization.jsonObject(with: encoder.encode(badStory))
        unrelated[1]["run"] = try JSONSerialization.jsonObject(with: encoder.encode(StudioRun()))
        for malformed in [stale, unrelated] {
            damaged["editions"] = malformed
            let bytes = try JSONSerialization.data(withJSONObject: ["projects": [damaged]])
            XCTAssertThrowsError(try decoder.decode(StudioArchive.self, from: bytes))
        }
        var fresh = StudioProject(draft: prior.draft)
        XCTAssertThrowsError(try fresh.freeze())
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try validBytes.write(to: file)
        XCTAssertThrowsError(try StudioArchive(projects: [prior]).save(to: file))
        var restored = try StudioArchive.read(from: file)
        var duplicate = damaged
        duplicate["editions"] = [editions[0]]
        duplicate["current"] = 1
        duplicate["draft"] = editions[0]["story"]
        let active = try decoder.decode(StudioProject.self, from: JSONSerialization.data(withJSONObject: duplicate))
        XCTAssertNoThrow(try encoder.encode(StudioArchive(projects: [active])))
        restored.projects.append(active)
        XCTAssertThrowsError(try restored.save(to: file))
        XCTAssertEqual(try Data(contentsOf: file), validBytes)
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

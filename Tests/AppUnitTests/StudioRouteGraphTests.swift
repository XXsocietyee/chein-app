import XCTest
@testable import Questify

/// Exercise authored answers against the actual shuffled board. Only linked into the XCTest target.
/// Device games take the archive/manual route; these checks do not claim camera or sensor coverage.
func studioFixtureAnswer(_ scene: StudioStory.Scene, _ board: StudioKitBoard) throws -> StudioRun.Answer {
    func normalize(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "\u{A0}", with: " ")
            .replacingOccurrences(of: "\u{2007}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    func parts(_ text: String) -> [String] { text.components(separatedBy: "|").map(normalize) }
    func index(_ label: String) throws -> Int { try XCTUnwrap(board.cards.firstIndex(of: label), board.kind) }
    let rows = scene.clueA.components(separatedBy: .newlines).map(normalize).filter { !$0.isEmpty }
    let key = normalize(scene.clueB)
    let pair = parts(key)
    let values: [String]
    switch try XCTUnwrap(StudioKitEditorKind(rawValue: board.kind)) {
    case .qa, .predict, .blindTaste, .musicCorner, .trueFalse, .imageGuess, .hiddenObject:
        values = [String(try index(key))]
    case .branch, .profile: values = ["0"]
    case .estimate: values = [try XCTUnwrap(pair.first)]
    case .typeIn, .hangman: values = [key]
    case .note: values = ["sealed"]
    case .diyName: values = ["named"]
    case .sort, .silentOrder: values = try rows.map { String(try index($0)) }
    case .match: values = try rows.map { String(try index(XCTUnwrap(parts($0).last))) }
    case .classify: values = rows.map { parts($0).last == "甲" ? "0" : "1" }
    case .compare, .pricePair: values = try pair.map(index).sorted().map(String.init)
    case .barter: values = try pair.map { String(try index($0)) }
    case .coinFlip, .diceRoll, .random: values = [String(board.number)]
    case .reaction, .countdown, .stopwatch: values = ["accessible", "4"]
    case .ballShake: values = ["tap", String(board.number)]
    case .quietHold: values = ["hold", String(board.number)]
    case .jigsaw: values = (0..<9).map(String.init)
    case .scratchCard: values = ["scratch", "60"]
    case .bingo: values = ["0", "4", "8"]
    case .mixer: values = pair
    case .shout: values = ["tap", "4"]
    case .slowTask: values = ["seconds", String(board.number)]
    case .dailySign: values = ["day", try XCTUnwrap(board.cards.first)]
    case .timeWindow: values = ["archive", String(try index(key))]
    case .steps, .walk, .photoCheck, .scan, .compass:
        values = ["archive", String(try index(XCTUnwrap(pair.last)))]
    }
    XCTAssertNotNil(StudioKitProjection.answer(board, values: values), board.kind)
    return .kit(board.challengeId, values)
}

final class StudioRouteGraphTests: XCTestCase {
    private func story(_ count: Int) -> StudioStory {
        var scenes: [StudioStory.Scene] = [.init(game: .shake, prompt: "出发", payoff: "开门")]
        for i in 1..<(count + 1) {
            scenes += [
                .init(game: .fork, prompt: "第 \(i) 站", items: "东\(i)\n西\(i)", payoff: "选择",
                      clueA: StudioStory.Scene.directedFork),
                .init(game: .shake, prompt: "东", payoff: "回应", route: .first),
                .init(game: .shake, prompt: "汇合", payoff: "回应"),
                .init(game: .shake, prompt: "西", payoff: "回应", route: .second)
            ]
        }
        return .init(title: "四座桥", style: .paper, scenes: scenes)
    }

    private func restored(_ run: StudioRun) throws -> StudioRun {
        try JSONDecoder().decode(StudioRun.self, from: JSONEncoder().encode(run))
    }

    func testEverySegmentHasItsOwnExclusiveScenesAndUsesOnlyCommonForks() throws {
        for count in 0...4 {
            let draft = story(count)
            XCTAssertNil(draft.issue)
            XCTAssertEqual(try StudioStory.decodeDocument(draft.encodedFile()), draft)
            XCTAssertEqual(StudioRehearsalPlan(story: draft).routes.count, 1 << count)
        }
        let tooMany = story(5)
        XCTAssertNotNil(tooMany.issue)
        XCTAssertTrue(StudioRehearsalPlan(story: tooMany).routes.isEmpty)
        XCTAssertThrowsError(try tooMany.encodedFile())
        for index in [0, 1, 2, 4, 5, 6, 8] {
            var draft = story(2)
            draft.scenes[index].route = draft.scenes[index].route == .both ? .first : .both
            XCTAssertNotNil(draft.issue, "index \(index)")
        }
    }

    func testFourIndependentChoicesInProductOrderWithOriginalSceneNumbers() throws {
        let draft = story(4)
        let routes = StudioRehearsalPlan(story: draft).routes
        XCTAssertEqual(routes.count, 16)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("library.json")
        var completed = Set<[Int]>()
        for (i, path) in routes.enumerated() {
            let steps: [StudioStory.Route] = (0..<4).map { i & (8 >> $0) == 0 ? .first : .second }
            XCTAssertEqual(path.id.rawValue, steps.map(\.rawValue).joined(separator: "/"))
            // Fixture ordinals, independent of both the planner and the scene route flags.
            var expected = [1]
            expected += steps[0] == .first ? [2, 3, 4] : [2, 4, 5]
            expected += steps[1] == .first ? [6, 7, 8] : [6, 8, 9]
            expected += steps[2] == .first ? [10, 11, 12] : [10, 12, 13]
            expected += steps[3] == .first ? [14, 15, 16] : [14, 16, 17]
            var project = StudioProject(draft: draft)
            try project.freeze()
            var run = StudioRun()
            var visited: [Int] = []
            for number in expected {
                guard run.index == number - 1, draft.scenes.indices.contains(run.index) else {
                    return XCTFail("Unexpected stop before scene \(number) on \(path.id.rawValue)")
                }
                let scene = draft.scenes[run.index]
                let before = run
                let wrong: StudioRun.Answer = scene.game == .fork ? .pick("北") : .pulses(2)
                XCTAssertFalse(run.submit(wrong, for: scene.id, in: draft))
                run.advance(from: scene.id, in: draft)
                XCTAssertEqual(run, before)
                let answer: StudioRun.Answer
                if scene.game == .fork {
                    let segment = (number - 2) / 4
                    let side = steps[segment] == .first ? "东" : "西"
                    answer = .pick("\(side)\(segment + 1)")
                } else {
                    answer = .pulses(3)
                }
                guard run.submit(answer, for: scene.id, in: draft) else {
                    return XCTFail("Blocked at scene \(number) on \(path.id.rawValue)")
                }
                visited.append(run.index + 1)
                run = try restored(run)
                XCTAssertTrue(run.valid(in: draft))
                XCTAssertFalse(run.submit(answer, for: scene.id, in: draft))
                run.advance(from: scene.id, in: draft)
                if number == 6 {
                    // Restart on the first playable scene following the second fork.
                    try project.bookmark(run, version: 1)
                    try StudioArchive(projects: [project]).save(to: file)
                    let loaded = try XCTUnwrap(StudioArchive.read(from: file).projects.first?.editions.first)
                    XCTAssertEqual(loaded.story, draft)
                    XCTAssertEqual(loaded.run, run)
                    run = loaded.run
                    XCTAssertEqual(run.routeHistory, Array(steps.prefix(2)))
                } else {
                    run = try restored(run)
                }
                XCTAssertTrue(run.valid(in: draft))
            }
            XCTAssertEqual(run.routeHistory, steps)
            XCTAssertEqual(run.index, draft.scenes.count)
            XCTAssertEqual(visited, expected)
            XCTAssertTrue(completed.insert(visited).inserted)
            XCTAssertEqual(path.numbers, visited)
        }
        XCTAssertEqual(completed.count, 16)
    }

    func testLegacySelectionSurvivesAndCannotInferAdditionalChoices() throws {
        let old = Data(#"{"index":1,"route":"second","solved":true}"#.utf8)
        var run = try JSONDecoder().decode(StudioRun.self, from: old)
        let draft = story(1)
        XCTAssertTrue(run.valid(in: draft))
        XCTAssertFalse(run.valid(in: story(2)))
        XCTAssertEqual(run.routeHistory, [.second])
        run.advance(from: draft.scenes[1].id, in: draft)
        XCTAssertEqual(run.index, 3)
        XCTAssertTrue(try restored(run).valid(in: draft))
        let invalid = [
            #"{"index":2,"route":"second","solved":false}"#,
            #"{"index":3,"route":"both","solved":false}"#,
            #"{"index":1,"route":"first","solved":false}"#,
            #"{"index":5,"route":"second","solved":true}"#
        ]
        for raw in invalid {
            XCTAssertFalse(try JSONDecoder().decode(StudioRun.self, from: Data(raw.utf8)).valid(in: draft))
        }
    }

    func testEditedQuestionAndCorruptEarlierChoiceCannotReuseCheckpoint() throws {
        var project = StudioProject(draft: story(2))
        try project.freeze()
        let original = project.draft
        var run = StudioRun()
        for index in 0...5 {
            let scene = original.scenes[index]
            if scene.route == .second { continue }
            let answer: StudioRun.Answer = scene.game == .fork ? .pick(scene.choices[0]) : .pulses(3)
            XCTAssertTrue(run.submit(answer, for: scene.id, in: original))
            run.advance(from: scene.id, in: original)
        }
        XCTAssertEqual(run.routeHistory, [.first, .first])
        XCTAssertFalse(run.submit(.pulses(3), for: original.scenes[2].id, in: original))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(run)) as? [String: Any])
        for invalid in [["second", "first"], ["first"], ["both", "first"], ["first", "second"]] {
            object["selections"] = invalid
            let corrupted = try JSONDecoder().decode(StudioRun.self, from: JSONSerialization.data(withJSONObject: object))
            XCTAssertThrowsError(try project.bookmark(corrupted, version: 1))
        }
        try project.bookmark(run, version: 1)
        project.draft.scenes[run.index].prompt = "同编号的新题"
        try project.freeze()
        XCTAssertThrowsError(try project.bookmark(run, version: 2))
        XCTAssertFalse(run.submit(.pulses(3), for: original.scenes[run.index].id, in: project.draft))
        XCTAssertEqual(project.editions[0].run, run)
        XCTAssertEqual(project.editions[1].run, StudioRun())
    }

    func testAllEditorExamplesCanPlayViaTheirActualBoardAndRejectEarlierChallenge() throws {
        for kind in StudioKitEditorKind.allCases {
            let value = kind.definition.example
            let scene = StudioStory.Scene(game: .kit, prompt: "操作", items: value.kind, payoff: "继续",
                                          clueA: value.a, clueB: value.b)
            let draft = StudioStory(title: "试玩", style: .cyber, scenes: [scene])
            XCTAssertNil(draft.issue, kind.rawValue)
            var previous = StudioRun()
            previous.prepareKit(in: draft)
            let old = try XCTUnwrap(previous.kit, kind.rawValue)
            var run = StudioRun()
            run.prepareKit(in: draft)
            run = try restored(run)
            let board = try XCTUnwrap(run.kit, kind.rawValue)
            XCTAssertFalse(run.submit(try studioFixtureAnswer(scene, old), for: scene.id, in: draft))
            XCTAssertTrue(run.submit(try studioFixtureAnswer(scene, board), for: scene.id, in: draft), kind.rawValue)
        }
    }

    #if DEBUG
    func testReportRequiresOrderedPathNamesAndOriginalSceneOrdinals() throws {
        let draft = story(2)
        let paths = [
            #"{"route":"first/first","scenes":[1,2,3,4,6,7,8]}"#,
            #"{"route":"first/second","scenes":[1,2,3,4,6,8,9]}"#,
            #"{"route":"second/first","scenes":[1,2,4,5,6,7,8]}"#,
            #"{"route":"second/second","scenes":[1,2,4,5,6,8,9]}"#
        ]
        func matches(_ entries: [String]) throws -> Bool {
            let data = Data(("{\"playable\":true,\"issues\":[],\"paths\":[" + entries.joined(separator: ",") + "]}").utf8)
            return try JSONDecoder().decode(StudioRemoteReport.self, from: data).matches(draft)
        }
        XCTAssertTrue(try matches(paths))
        XCTAssertFalse(try matches(Array(paths.reversed())))
        XCTAssertFalse(try matches(Array(paths.dropLast())))
        var altered = paths
        altered[1] = paths[1].replacingOccurrences(of: "first/second", with: "second/first")
        XCTAssertFalse(try matches(altered))
        altered[1] = paths[1].replacingOccurrences(of: "8,9", with: "9,8")
        XCTAssertFalse(try matches(altered))
        for malformed in ["both/first", "first//second", "first/second/", "first/second/first/second/first"] {
            altered[1] = paths[1].replacingOccurrences(of: "first/second", with: malformed)
            XCTAssertThrowsError(try matches(altered))
        }
    }
    #endif
}

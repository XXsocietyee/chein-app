import CheinRoute
import Foundation
import Testing
@testable import L20Play

private func text(_ s: String) -> Studio2Block { .text(Studio2Paragraph(runs: [Studio2Run(s)])) }

private func place(_ name: String, _ lat: Double, _ lon: Double, radius: Int = 50) -> Studio2Place {
    Studio2Place(name: name, latitude: lat, longitude: lon, radius: radius)
}

/// Four chapters as in the spec: three play through, chapter 4 has no place and no text.
private func story(clean: Bool = false) -> Studio2Draft {
    Studio2Draft(id: "d1", title: "外滩的信", chapters: [
        Studio2Chapter(id: "c1", title: "外滩源", place: place("外滩源 33 号", 31.2428, 121.4893), blocks: [
            .placeGate, text("雨停的时候，你捡到一封信。"),
            .game(Studio2GameRef(templateID: 1, title: "钟声几下", players: "1–4", minutes: 10))
        ]),
        Studio2Chapter(id: "c2", title: "钟楼下", place: place("海关大楼", 31.2377, 121.4906), blocks: [
            .placeGate, text("一张旧船票。"), .clue(title: "旧船票", body: "中山东一路 13 号"),
            .game(Studio2GameRef(templateID: 2, title: "数钟面", status: .review))
        ]),
        Studio2Chapter(id: "c3", title: "靠窗的位子", place: place("和平饭店", 31.2406, 121.4904), blocks: [
            text("一杯还温着的茶。"), .dialogue(speaker: "服务生", line: "他说你会来的。")
        ]),
        clean
            ? Studio2Chapter(id: "c4", title: "外白渡桥", place: place("外白渡桥", 31.2449, 121.4904), blocks: [text("谢谢你走完这一路。")])
            : Studio2Chapter(id: "c4", title: "外白渡桥", blocks: [text("  ")])
    ])
}

// MARK: Run

@Test func aFullRunGatesWalksPlaysAndReports() {
    var run = Studio2TestEngine(draft: story())
    #expect(run.phase == .gate)
    #expect(run.distance == Studio2TestEngine.startMetres)

    run.startWalk()
    #expect(run.phase == .walking)
    run.walk(progress: 0.5)
    #expect(run.distance == Studio2TestEngine.startMetres / 2)
    #expect(run.phase == .walking)
    run.walk(progress: 1)
    #expect(run.phase == .story)
    #expect(run.distance == 0)

    // The template's card: 开始, then 完成 or 跳过. Nothing is answered or judged here.
    #expect(run.game?.templateID == 1)
    run.advance()
    #expect(run.phase == .story)
    run.startGame()
    #expect(run.phase == .playing)
    run.completeGame()
    #expect(run.phase == .solved)
    #expect(run.skipped == false)

    run.advance()
    #expect(run.index == 1)
    #expect(run.phase == .gate)
    #expect(run.distance == Int(story().chapters[0].place!.metres(to: story().chapters[1].place!).rounded()))
    run.arrive()
    #expect(run.clues == [Studio2TestClue(title: "旧船票", body: "中山东一路 13 号")])
    run.skipGame()
    #expect(run.phase == .solved)
    run.advance()

    run.arrive()
    #expect(run.game == nil)
    run.advance()
    // Chapter 4 has no text: the run ends at the report.
    #expect(run.phase == .finished)

    let report = run.report
    #expect(report.passed == 3)
    #expect(report.total == 4)
    #expect(report.problems == [Studio2TestProblem(index: 3, chapterID: "c4", issues: [.noPlace, .noText])])
    #expect(report.passages.map { $0.hadGame } == [true, true, false])
    #expect(report.passages.map { $0.skipped } == [false, true, false])
    #expect(report.completed == 1)
    #expect(report.skipped == 1)
    // The route starts at chapter 1's place: the simulated start is not part of it.
    #expect(report.routeMetres == report.passages[1].walkMetres + report.passages[2].walkMetres)
    // The countdown stays on the straight line; the route follows the street grid and is never shorter.
    #expect(report.passages[1].legMetres == story().chapters[0].place!.metres(to: story().chapters[1].place!))
    #expect(report.passages[1].walkMetres == story().chapters[0].place!.walkMetres(to: story().chapters[1].place!))
    #expect(report.passages[1].walkMetres >= report.passages[1].legMetres)
    #expect(report.routeMetres > 0)
    // No story leg left out: the one studio2 route length.
    #expect(report.routeMetres == Studio2Place.routeMetres(story().chapters.prefix(3).compactMap(\.place)))
    #expect(report.minutes == report.passages.reduce(0) { $0 + $1.minutes })
}

@Test func aCleanDraftHasNothingToFix() {
    var run = Studio2TestEngine(draft: story(clean: true))
    while run.phase != .finished {
        if run.phase == .gate { run.arrive() }
        if run.game != nil {
            run.startGame()
            run.completeGame()
        }
        run.advance()
    }
    #expect(run.report.problems.isEmpty)
    #expect(run.report.passed == 4)
    #expect(run.report.routeMetres == Studio2Place.routeMetres(story(clean: true).chapters.compactMap(\.place)))
}

@Test func skippingWorksBeforeOrAfterStart() {
    var run = Studio2TestEngine(draft: story(), startAt: "c2")
    run.arrive()
    run.completeGame()
    #expect(run.phase == .story) // 完成 only after 开始
    run.skipGame()
    #expect(run.phase == .solved)
    #expect(run.skipped)
    run.startGame()
    #expect(run.phase == .solved)
}

@Test func jumpingStartsTheWalkAtThePreviousPlace() {
    var run = Studio2TestEngine(draft: story())
    run.jump(to: 2)
    #expect(run.index == 2)
    #expect(run.phase == .gate)
    #expect(run.walkFrom == story().chapters[1].place)
    #expect(run.leg == story().chapters[1].place!.metres(to: story().chapters[2].place!))
    run.jump(to: 9)
    #expect(run.index == 2)
}

@Test func startsAtTheChapterBeingEdited() {
    let run = Studio2TestEngine(draft: story(), startAt: "c3")
    #expect(run.index == 2)
    let unknown = Studio2TestEngine(draft: story(), startAt: "nope")
    #expect(unknown.index == 0)
}

@Test func restartGoesBackToChapterOne() {
    var run = Studio2TestEngine(draft: story(), startAt: "c2")
    run.arrive()
    let before = run.entry
    run.restart()
    #expect(run.index == 0)
    #expect(run.phase == .gate)
    #expect(run.passages.isEmpty)
    #expect(run.distance == Studio2TestEngine.startMetres)
    // A new entry, so a gate or walk from before the restart is stale.
    #expect(run.entry > before)
}

@Test func everyEntryIsNewEvenForTheSameChapter() {
    var run = Studio2TestEngine(draft: story())
    let first = run.entry
    run.jump(to: 0)
    #expect(run.entry == first + 1)
    run.jump(to: 2)
    #expect(run.entry == first + 2)
}

/// Only 模拟到达 moves the avatar: a stale walk cannot open a chapter that is still at its gate.
@Test func walkingOnlyMovesWhileWalking() {
    var run = Studio2TestEngine(draft: story())
    run.walk(progress: 1)
    #expect(run.phase == .gate)
    #expect(run.distance == Studio2TestEngine.startMetres)
    run.startWalk()
    run.jump(to: 1)
    #expect(run.phase == .gate)
    run.walk(progress: 1)
    #expect(run.phase == .gate)
}

/// Replaying chapter 1 moves its passage to the end: the route still leaves out only the simulated start.
@Test func routeLeavesOutOnlyTheSimulatedStart() {
    let draft = story()
    var run = Studio2TestEngine(draft: draft)
    run.arrive()
    run.skipGame()
    run.advance()
    run.arrive()
    run.skipGame()
    run.advance()
    run.jump(to: 0)
    #expect(run.distance == Studio2TestEngine.startMetres)
    run.arrive()
    run.skipGame()
    run.advance()
    let report = run.report
    #expect(report.passages.map(\.chapterID) == ["c2", "c1"])
    #expect(report.passages.map(\.fromSimulatedStart) == [false, true])
    #expect(report.routeMetres == draft.chapters[0].place!.walkMetres(to: draft.chapters[1].place!))
}

@Test func forksGoWhereTheChoiceSays() {
    let draft = Studio2Draft(id: "f", chapters: [
        Studio2Chapter(id: "a", title: "路口", blocks: [text("往哪走？"), .fork([Studio2Choice(label: "左", chapterID: "c"), Studio2Choice(label: "右", chapterID: "b")])]),
        Studio2Chapter(id: "b", title: "右边", blocks: [text("右。")]),
        Studio2Chapter(id: "c", title: "左边", blocks: [text("左。")])
    ])
    var run = Studio2TestEngine(draft: draft)
    #expect(run.phase == .story) // no place: no gate
    run.advance()
    #expect(run.phase == .choosing)
    run.choose(0)
    #expect(run.index == 2)
    #expect(run.report.passages.map(\.chapterID) == ["a"])
}

/// A puzzle saved before 22 Dec reads as its question and is not a problem; nothing judges it.
@Test func anOldPuzzleIsReadAsText() {
    let draft = Studio2Draft(id: "p", chapters: [
        Studio2Chapter(id: "a", title: "旧稿", place: place("门口", 31.24, 121.49), blocks: [
            .puzzle(Studio2Puzzle(kind: .photo, question: "和门牌合影"))
        ])
    ])
    var run = Studio2TestEngine(draft: draft)
    run.arrive()
    #expect(run.game == nil)
    #expect(run.phase == .story)
    run.advance()
    #expect(run.phase == .finished)
    #expect(run.report.problems.isEmpty)
    #expect(run.report.passages.first?.hadGame == false)
}

@Test func anEmptyDraftHasNoRun() {
    let run = Studio2TestEngine(draft: Studio2Draft(id: "e"))
    #expect(run.isEmpty)
    #expect(run.phase == .finished)
    #expect(run.report.total == 0)
}

// MARK: Problems

@Test func findsOnlyProblemsTheSystemCanDetect() {
    let draft = Studio2Draft(id: "x", chapters: [
        Studio2Chapter(id: "a", title: "一", place: place("甲", 31.24, 121.49), blocks: [
            text("开始。"), .game(Studio2GameRef(templateID: 5, title: "")),
            .fork([Studio2Choice(label: "去乙", chapterID: "b"), Studio2Choice(label: "去哪", chapterID: nil), Studio2Choice(label: "旧的", chapterID: "gone")])
        ]),
        Studio2Chapter(id: "b", title: "二", place: place("乙", 31.25, 121.49), blocks: [text("到了。")]),
        Studio2Chapter(id: "c", title: "三", place: place("丙", 31.26, 121.49), blocks: [text("没人来。")])
    ])
    // Chapters run in order: b has no fork, so it leads on to c and c is reached.
    let problems = Studio2TestEngine.problems(in: draft)
    #expect(problems == [Studio2TestProblem(index: 0, chapterID: "a", issues: [.forkNowhere])])
    // A chapter the run cannot play ends the run when it is reached.
    let run = Studio2TestEngine(draft: draft)
    #expect(run.phase == .finished)
}

@Test func aChapterNoPathLeadsToIsUnreachable() {
    let draft = Studio2Draft(id: "u", chapters: [
        Studio2Chapter(id: "a", title: "一", place: place("甲", 31.24, 121.49), blocks: [text("开始。")]),
        Studio2Chapter(id: "b", title: "二", place: place("乙", 31.25, 121.49), blocks: [
            text("到了。"), .fork([Studio2Choice(label: "回甲", chapterID: "a")])
        ]),
        Studio2Chapter(id: "c", title: "三", place: place("丙", 31.26, 121.49), blocks: [text("没人来。")])
    ])
    #expect(Studio2TestEngine.problems(in: draft) == [Studio2TestProblem(index: 2, chapterID: "c", issues: [.unreachable])])
}

@Test func aChapterWithoutAPlaceIsPlayedWithoutTheWalk() {
    let draft = Studio2Draft(id: "n", chapters: [Studio2Chapter(id: "a", title: "无地点", blocks: [text("在哪都行。")])])
    let run = Studio2TestEngine(draft: draft)
    #expect(run.phase == .story)
    #expect(run.report.problems == [Studio2TestProblem(index: 0, chapterID: "a", issues: [.noPlace])])
}

@Test func minutesAreAnEstimate() {
    let chapter = Studio2Chapter(id: "a", blocks: [text(String(repeating: "字", count: 300)), .game(Studio2GameRef(templateID: 1, title: "x", minutes: 20))])
    // 800 m at 80 m/min + 300 characters at 300/min + the template's 20 minutes.
    #expect(Studio2TestEngine.minutes(chapter, leg: 800) == 31)
    // A template without a known length counts `gameMinutes`.
    let unknown = Studio2Chapter(id: "c", blocks: [.game(Studio2GameRef(templateID: 2, title: "y"))])
    #expect(Studio2TestEngine.minutes(unknown, leg: 0) == Studio2TestEngine.gameMinutes)
    #expect(Studio2TestEngine.minutes(Studio2Chapter(id: "b"), leg: 0) == 1)
}

// MARK: Stays on the device

/// The engine takes a draft and nothing else, and its source names no network, data provider or location API.
@Test func theEngineHasNoNetworkOrLocationDependency() throws {
    let make: (Studio2Draft, String?) -> Studio2TestEngine = Studio2TestEngine.init(draft:startAt:)
    _ = make(story(), nil)

    let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L20Play")
    let engine = try String(contentsOf: folder.appendingPathComponent("Studio2TestEngine.swift"), encoding: .utf8)
    let imports = engine.components(separatedBy: "\n").filter { $0.hasPrefix("import ") }
    #expect(imports == ["import CheinRoute", "import Foundation"])
    for banned in ["URLSession", "URLRequest", "CoreLocation", "CLLocation", "CheinData", "L20PlayData", "UserDefaults", "Task {", "async"] {
        #expect(!engine.contains(banned), "Studio2TestEngine.swift mentions \(banned)")
    }

    // The page around it: no location manager, no network, and no play write (check-in, scan, POI submit, upload).
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("Studio2Test") && $0.hasSuffix(".swift") }
    #expect(names.count >= 3)
    for name in names {
        let source = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
        for banned in ["CLLocationManager", "requestWhenInUseAuthorization", "URLSession", "L20PlayData", "l20PoiSubmit", "l20PlayScan", "l20PoiUploadPhoto", "CheinData.register"] {
            #expect(!source.contains(banned), "\(name) mentions \(banned)")
        }
    }
}

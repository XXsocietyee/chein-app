import L22StoryRun
import CheinRoute
import SRCore
import SRQuestions
import SRSamples
import SRStory
import SwiftUI
import XCTest
@testable import L19Games

/// 真主机：什么时候换成掷骰的那一页、站号和正文怎么摆、断网重发、换账号换局、距离和方位。样例只用《最后一件失物》。
@MainActor
final class StoryRunHostTests: XCTestCase {
    override func setUp() async throws {
        let box = QZMemoryOutbox()
        L19QuestionDesk.makeOutbox = { box }
        forget()
    }

    /// 记着的「开没开过」不带到下一条测试。
    private func forget() { for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("l19.dice.") { UserDefaults.standard.removeObject(forKey: key) } }

    override func tearDown() async throws {
        forget()
        L19QuestionDesk.makeOutbox = { QZFileOutbox.standard() }
        CheinData.reset()
    }

    #if os(iOS)
    func testWalletReadsOnceBeforeHandoffAndInvalidatesOnAccountChange() async throws {
        let game = Game(read([station(9001, done: true), station(9002)]))
        _ = session(game)
        game.state = { Data(#"{"code":200,"msg":"ok","data":{"v":1,"enabled":false}}"#.utf8) }
        let result = try await L19GamesRoot.ticketStory(["topicId": "7"])
        let entry = try XCTUnwrap(result)
        XCTAssertTrue(entry.valid())
        XCTAssertEqual(game.plays, 1)
        XCTAssertEqual(game.states, 1)
        XCTAssertTrue(game.sent.isEmpty)
        game.account = "b"
        XCTAssertFalse(entry.valid())
    }

    func testUnscopedTicketDoesNotReadOrOpenStory() async throws {
        let game = Game(read([station(9001)]))
        _ = session(game)
        let result = try await L19GamesRoot.ticketStory([:])
        XCTAssertNil(result)
        XCTAssertEqual(game.plays + game.states, 0)
    }
    #endif

    // MARK: 没开掷骰，一处都不变

    func testOffMissingAndUnreadableStayOnTheOldPage() async {
        let bodies: [String: Data?] = [
            "没开": Data(#"{"code":200,"msg":"ok","data":{"v":1,"enabled":false}}"#.utf8),
            "404": Data(#"{"code":404,"msg":"没有"}"#.utf8),
            "不是 JSON": Data("<html>404</html>".utf8),
            "没送到": nil,
        ]
        for (name, body) in bodies {
            let game = Game(read([station(9001), station(9002)]))
            let model = session(game)
            await model.loadLivePlay()
            let before = model.livePlay
            game.state = { body }
            let host = await enter(model)
            XCTAssertNil(host, name)
            XCTAssertEqual(model.livePlay, before, name)
            XCTAssertEqual(model.livePlay, game.read, name)
            XCTAssertTrue(model.liveRun, name)
            XCTAssertNil(model.liveStop, name)
            XCTAssertEqual(game.plays, 1, "\(name)：不为掷骰多读一次走站")
            XCTAssertEqual(game.sent, [], name)
        }
    }

    // MARK: 骰子来得慢，不先露正文

    func testConfirmedPlainStoryUsesTheStoryReaderWithoutDice() {
        typealias Fork = L19StoryRunFork
        XCTAssertTrue(Fork.plainStory(.off, mode: .story))
        XCTAssertFalse(Fork.plainStory(.off, mode: .free))
        XCTAssertFalse(Fork.plainStory(.off, mode: .unknown))
        XCTAssertFalse(Fork.plainStory(.off, mode: nil))
        XCTAssertFalse(Fork.plainStory(nil, mode: .story))
        XCTAssertFalse(Fork.plainStory(.on(Samples.run("还没掷开局")), mode: .story))
    }

    func testTheOldStoryWaitsForTheAnswer() {
        typealias Fork = L19StoryRunFork
        let table: [(String, L19StoryRunHost.Answer?, Bool?, Fork.Shows)] = [
            ("第一次进，还没答复", nil, nil, .waiting), ("上次开过，不等答复", nil, true, .dice), ("上次没开，不等答复", nil, false, .plain),
            ("第一次进，一直没问到", .unknown, nil, .failed), ("上次开过，断网", .unknown, true, .dice), ("上次没开，断网", .unknown, false, .plain),
            ("开了", .dice, nil, .dice), ("没开", .plain, nil, .plain), ("上次开过，这次关了", .plain, true, .plain),
        ]
        for (name, answer, remembered, want) in table { XCTAssertEqual(Fork.shows(answer, remembered: remembered, liveRun: true), want, name) }
        XCTAssertEqual(Fork.shows(nil, remembered: nil, liveRun: false), .plain, "老页面自己在读取，不拦")
        XCTAssertEqual(Fork.shows(.unknown, remembered: nil, liveRun: false), .plain)
    }

    func testOnlyAClearAnswerCounts() async {
        let on = Game.reply(Samples.run("还没掷开局")), off = Data(#"{"code":200,"msg":"ok","data":{"v":1,"enabled":false}}"#.utf8), broken = Data(#"{"code":502,"msg":""}"#.utf8)
        let game = Game(read([station(9001)])), model = session(game)
        func ask(_ replies: [Data?]) async -> (L19StoryRunHost.Answer, Int) {
            var left = replies; game.states = 0
            game.state = { left.isEmpty ? nil : left.removeFirst() }
            let host = L19StoryRunHost(scope: .topic(7), account: "a", model: model)
            return (await host.ask(pauses: [0, 0]), game.states)
        }
        var got = await ask([nil, broken, on]); XCTAssertEqual(got.0, .dice, "慢了、坏了接着问"); XCTAssertEqual(got.1, 3)
        got = await ask([broken, broken, broken]); XCTAssertEqual(got.0, .unknown, "坏了不等于没开")
        got = await ask([Data("<html>".utf8)]); XCTAssertEqual(got.0, .unknown, "上次开过，回来的看不懂也不算没开")
        XCTAssertEqual(L19StoryRunHost.Memory.read("a|topic|7"), true)
        got = await ask([off]); XCTAssertEqual(got.0, .plain); XCTAssertEqual(L19StoryRunHost.Memory.read("a|topic|7"), false)
        got = await ask([Data(#"{"code":404,"msg":""}"#.utf8)]); XCTAssertEqual(got.0, .plain); XCTAssertEqual(got.1, 1)
    }

    func testDefaultsAreNothing() async {
        let bare = Bare(), request = RunRequest.state(RunScope(topicId: "7"))
        let state = await bare.l19RunState(scope: .topic(7), request: request), sent = await bare.l19RunSend(scope: .topic(7), request: request)
        XCTAssertNil(state)
        XCTAssertNil(sent)
        XCTAssertNil(bare.l19StopFinder(scope: .topic(7)))
    }

    func testOnlyARunningOrFinishedPlayShowsTheStory() async throws {
        let game = Game(read([station(9001)]))
        let model = session(game)
        let entered = await enter(model)
        let host = try XCTUnwrap(entered)
        XCTAssertTrue(host.shows(model), "走站还没读到，先飞着，不露老页面")
        await model.loadLivePlay()
        XCTAssertTrue(host.shows(model))
        await host.refresh()
        XCTAssertEqual(game.plays, 1, "刚进来用手上那份")
        game.read = read([station(9001, done: true)], availability: .completed)
        await host.refresh()
        XCTAssertTrue(host.shows(model), "走完了还有结尾那一掷")
        XCTAssertTrue(host.page.isFinished)
        game.read = read([], availability: .registrationRequired)
        await model.loadLivePlay()
        XCTAssertFalse(host.shows(model))
    }

    // MARK: 站号和正文

    func testNumbersFollowTheServerPastHiddenStations() {
        var run = Samples.run("路上可以掷")
        run.answers = [RunState.Answer(stop: 1, nodeId: "9001", kind: "choice", payload: .null), RunState.Answer(stop: 3, nodeId: "9003", kind: "choice", payload: .null)]
        // 第 2 站看不见
        let seen = [station(9001, done: true), station(9003, done: true), station(9004), station(9005)]
        XCTAssertEqual(L19StoryRunHost.numbers(seen, run: run), [9001: 1, 9003: 3, 9004: 4, 9005: 5])
        XCTAssertEqual(L19StoryRunHost.numbers(seen, run: nil), [9001: 1, 9003: 2, 9004: 3, 9005: 4])
    }

    func testPageComesFromThePlay() async throws {
        let chapters = [L19PlayChapter(id: 701, number: 1, title: "柜台", text: "灯亮着。\n没有人。", pictureURL: nil, narration: nil, open: true),
                        L19PlayChapter(id: 702, number: 2, title: "阁楼", text: "不该看见", pictureURL: nil, narration: nil, open: false),
                        L19PlayChapter(id: 703, number: 3, title: "没走的那条", text: nil, pictureURL: nil, narration: nil, open: false)]
        let game = Game(read([station(9001, done: true, chapter: 701, story: "柜台后面有一把伞。", passed: "伞收好了。"), station(9002, chapter: 702, story: "楼梯响了一声。", locked: true)], chapters: chapters))
        let host = try await started(game)
        let page = host.page
        XCTAssertEqual(page.chapters.map(\.name), ["柜台", "阁楼"], "没有站、也没开的那一章不放进来")
        XCTAssertEqual(page.chapters[0].blocks.map(\.id), ["701/p0", "701/p1", "701/9001.stop", "701/9001.story", "701/9001.passed"])
        XCTAssertEqual(page.chapters[1].blocks.count, 1, "没到的站不先说它自己的话")
        guard case .stop(let stop) = page.chapters[1].blocks[0].kind, case .locked = stop.state else { return XCTFail("应当锁着") }
        XCTAssertEqual(host.stopExtra(stop).lines, ["楼梯响了一声。"])
        XCTAssertNil(page.ending)
    }

    func testTheChapterWithoutStationsIsTheEnding() async throws {
        let chapters = [L19PlayChapter(id: 701, number: 1, title: "柜台", text: nil, pictureURL: nil, narration: nil, open: true),
                        L19PlayChapter(id: 709, number: 2, title: "物归原主", text: "楼下没有人。", pictureURL: nil, narration: nil, open: true)]
        let host = try await started(Game(read([station(9001, done: true, chapter: 701)], chapters: chapters, availability: .completed)))
        XCTAssertEqual(host.page.chapters.map(\.id), ["701"])
        XCTAssertEqual(host.page.ending?.name, "物归原主")
        XCTAssertEqual(host.page.ending?.blocks.map(\.id), ["709/p0"])
    }

    // MARK: 到站和答题

    func testArriveThenQuestion() async throws {
        let game = Game(read([station(9001, arrival: true)]))
        let host = try await started(game)
        XCTAssertNil(host.question(1))
        game.arrival = .rejected(.tooFar(meters: 80), read: nil)
        await host.arrive(1)
        XCTAssertNil(host.question(1), "没到，不开题")
        XCTAssertEqual(state(host, 1), .open)
        game.arrival = .confirmed(read([station(9001, arrival: true, arrived: true)]))
        await host.arrive(1)
        XCTAssertEqual(state(host, 1), .arrived)
        XCTAssertEqual(host.question(1)?.question.body.kind, .choice)
        XCTAssertEqual(host.question(1)?.node, "9001")
    }

    func testPendingArrivalIsReplayedNotSentAgain() async throws {
        let game = Game(read([station(9001, arrival: true)]))
        let host = try await started(game)
        game.arrival = .pending(read([station(9001, arrival: true)], submission: .pending(stationID: 9001), retry: true))
        await host.arrive(1)
        XCTAssertEqual(state(host, 1), .open, "没做成，留在原地")
        game.read = read([station(9001, arrival: true)], submission: .pending(stationID: 9001), retry: true)
        game.retry = .confirmed(read([station(9001, arrival: true, arrived: true)]))
        await host.arrive(1)
        XCTAssertEqual(game.arrivals, 1)
        XCTAssertEqual(game.retries, 1)
        XCTAssertEqual(state(host, 1), .arrived)
    }

    func testScanStationOpensTheOldSheet() async throws {
        let game = Game(read([station(9001, arrival: true)]))
        let model = session(game)
        let host = try await started(game, model)
        game.arrival = .unavailable(.scanRequired)
        await host.arrive(1)
        XCTAssertEqual(model.liveStop?.id, 9001)
    }

    func testOfflineAnswerResendsTheSameNumber() async throws {
        let game = Game(read([station(9001, kit: "sort")]))
        game.question = L19QuestionRead(kit: "sort", config: Data(#"{"prompt":"他先去了哪儿？","items":[{"id":"a","label":"站台"},{"id":"b","label":"失物招领处"}]}"#.utf8))
        let host = try await started(game)
        await host.arrive(1)
        let ask = try XCTUnwrap(host.question(1))
        let request = QZSession.Request(id: "第一次", questionID: ask.question.id, payload: .order(["a", "b"]))
        game.replies = [.unknown, .config(Data(#"{"passed":true,"attempts":1}"#.utf8))]
        let first = await host.submit(1, request)
        XCTAssertEqual(first, .offline)
        await host.refresh()
        let again = await host.submit(1, request)
        XCTAssertEqual(again, .verdict(QZVerdict(.right)))
        XCTAssertEqual(game.sends.map(\.requestID), ["第一次", "第一次"])
        XCTAssertEqual(game.sends[0], game.sends[1])
    }

    func testRefusedAnswerTakesTheQuestionAgain() async throws {
        let game = Game(read([station(9001, kit: "sort")]))
        func config(_ last: String) -> Data { Data(#"{"prompt":"他先去了哪儿？","items":[{"id":"a","label":"站台"},{"id":"b","label":"\#(last)"}]}"#.utf8) }
        game.question = L19QuestionRead(kit: "sort", config: config("失物招领处"))
        let model = session(game)
        let host = try await started(game, model)
        await host.arrive(1)
        let ask = try XCTUnwrap(host.question(1))
        game.question = L19QuestionRead(kit: "sort", config: config("阁楼"))
        game.replies = [.refused("这一局变了"), .refused("这一局变了")]
        let first = await host.submit(1, QZSession.Request(id: "一", questionID: ask.question.id, payload: .order(["a", "b"])))
        XCTAssertEqual(first, .refused(retryAt: 0))
        XCTAssertNotEqual(host.question(1)?.question, ask.question)
        XCTAssertNil(model.liveStop)
        _ = await host.submit(1, QZSession.Request(id: "二", questionID: ask.question.id, payload: .order(["a", "b"])))
        XCTAssertEqual(model.liveStop?.id, 9001, "连着两次没收，换现有的画面")
    }

    /// 有掷骰的局，`l19Question` 说连线不能逐项判；照样开新画面，整份走现有接口。
    func testMatchOpensInADiceRun() async throws {
        let game = Game(read([station(9001, kit: "match")]))
        game.question = L19QuestionRead(kit: "match", config: Data(#"{"prompt":"哪件是谁的？","left":[{"id":"a","label":"伞"},{"id":"b","label":"鞋"}],"right":[{"id":"1","label":"雨天"},{"id":"2","label":"晴天"}]}"#.utf8))
        let host = try await started(game)
        await host.arrive(1)
        XCTAssertEqual(host.question(1)?.question.body.kind, .match)
        game.replies = [.config(Data(#"{"passed":true,"attempts":1}"#.utf8))]
        let ask = try XCTUnwrap(host.question(1))
        let all = QZPayload.pairs([QZPair(left: "a", right: "1"), QZPair(left: "b", right: "2")])
        let result = await host.submit(1, QZSession.Request(id: "整份", questionID: ask.question.id, payload: all))
        XCTAssertEqual(result, .verdict(QZVerdict(.right)))
        guard case .whole(let action, _)? = game.sends.first?.way else { return XCTFail("应当交整份") }
        XCTAssertEqual(action, "SUBMIT_MATCH")
    }

    func testOtherPlaysOpenTheOldPage() async throws {
        let game = Game(read([station(9001, kit: "photoCheck")]))
        let model = session(game)
        let host = try await started(game, model)
        await host.arrive(1)
        XCTAssertNil(host.question(1))
        XCTAssertEqual(model.liveStop?.id, 9001)
    }

    // MARK: 掷骰接口

    func testUnsentRollCanBeSentAgainUnchanged() async throws {
        let game = Game(read([station(9001)]))
        let host = try await started(game, state: "路上可以掷")
        await host.store.send(.roll(.mid))
        XCTAssertEqual(host.store.failure, .offline, "被拦下或断网都是没做成")
        XCTAssertNil(host.store.busy)
        await host.store.send(.roll(.mid))
        XCTAssertEqual(game.sent.count, 2)
        XCTAssertEqual(game.sent[0], game.sent[1])
        XCTAssertEqual(game.sent[0].path, "/api/play/check/run/roll")
        XCTAssertEqual(game.sent[0].form["sessionId"], "9000001")
    }

    func testBackToTheForegroundReadsAgain() async throws {
        let game = Game(read([station(9001)]))
        let model = session(game)
        let host = try await started(game, model)
        let plays = game.plays
        game.read = read([station(9001, done: true), station(9002)])
        model.didEnterBackground()
        // 等游玩页自己读的那一次，不另外读
        let story = Task { await host.refresh() }
        try await Task.sleep(for: .milliseconds(120))
        XCTAssertEqual(game.plays, plays)
        await model.didBecomeActive()
        await story.value
        XCTAssertEqual(game.plays, plays + 1)
        guard case .done? = state(host, 1) else { return XCTFail("应当是服务器说的做完") }
    }

    func testAnotherAccountSendsNothingForTheOldRun() async throws {
        let game = Game(read([station(9001)]))
        let model = session(game)
        let old = try await started(game, model)
        let states = game.states
        game.account = "b"
        await old.store.reload()
        await old.store.send(.start(pet: .peng))
        XCTAssertEqual(game.states, states)
        XCTAssertEqual(game.sent, [])
        await old.arrive(1)
        XCTAssertEqual(game.arrivals, 0)
        XCTAssertFalse(old.shows(model))
        let next = L19StoryRunHost(scope: .topic(7), account: "b", model: model)
        XCTAssertNotEqual(next.key, old.key)
        XCTAssertFalse(next.store === old.store)
        XCTAssertNil(next.store.snapshot)
    }

    func testAnotherRunIsAnotherStore() {
        let model = session(Game(read([])))
        let one = L19StoryRunHost(scope: .topic(7), account: "a", model: model), two = L19StoryRunHost(scope: .activity(7), account: "a", model: model)
        XCTAssertNotEqual(one.key, two.key)
        XCTAssertFalse(one.store === two.store)
    }

    // MARK: 距离和方位

    func testDistanceAndBearing() async throws {
        let game = Game(read([station(9001), station(9002), station(9003), station(9004)]))
        game.spots = [9001: L19StopSpot(meters: 140, bearing: 45, latitude: 1, longitude: 1, player: .init(latitude: 1, longitude: 0.999), heading: 45), 9002: L19StopSpot(meters: 90, bearing: nil, latitude: 1, longitude: 1),
                      9003: L19StopSpot(meters: nil, bearing: nil, latitude: 1, longitude: 1)]
        let host = try await started(game)
        XCTAssertEqual(host.metersLeft(1), 140)
        XCTAssertEqual(host.bearing(1), 45)
        XCTAssertEqual(host.metersLeft(2), 90)
        XCTAssertNil(host.bearing(2), "没有朝向")
        XCTAssertNil(host.metersLeft(3), "没有定位")
        XCTAssertNil(host.bearing(3))
        XCTAssertNil(host.metersLeft(4), "站没有坐标")
        XCTAssertNil(host.bearing(4))
        XCTAssertNil(host.metersLeft(9), "没有这一站")
        XCTAssertEqual(host.radar(1), StoryRadarSpot(player: StoryGeo(latitude: 1, longitude: 0.999), stop: StoryGeo(latitude: 1, longitude: 1), heading: 45))
        XCTAssertEqual(host.radar(3)?.isReady, false, "没有定位，点罗盘直接开地图")
        XCTAssertNil(host.radar(4))
    }

    // MARK: 样例

    private func station(_ id: Int, done: Bool = false, chapter: Int? = nil, story: String = "", passed: String = "", locked: Bool = false,
                         arrival: Bool = false, arrived: Bool = false, kit: String? = nil) -> L19PlayStation {
        L19PlayStation(id: id, name: "失物柜台", address: "", story: story, passed: passed, done: done, locked: locked, lockReason: nil, task: .answer,
                       question: "最里头那一件是什么？", options: [L19PlayOption(id: "a", text: "一把伞"), L19PlayOption(id: "b", text: "一只鞋")],
                       needsArrival: arrival, arrived: arrived, kit: kit != nil, chapterID: chapter, questionKit: kit)
    }

    private func read(_ stations: [L19PlayStation], chapters: [L19PlayChapter] = [], availability: L19PlayAvailability = .active,
                      submission: L19Submission? = nil, retry: Bool = false) -> L19PlayRead {
        L19PlayRead(scope: .topic(7), title: "最后一件失物", summary: "", mode: .story, availability: availability, stations: stations,
                    doneCount: stations.filter(\.done).count, activityID: nil, canSubmit: true, submission: submission, retryAllowed: retry, chapters: chapters)
    }

    private func session(_ game: Game) -> L19Session {
        CheinData.reset()
        CheinData.register(L19GamesData.self, game)
        return L19Session(pageID: "play-session", state: "normal", params: ["topicId": "7"])
    }

    private func enter(_ model: L19Session) async -> L19StoryRunHost? {
        let host = L19StoryRunHost(scope: .topic(7), account: "a", model: model)
        return await host.ask(pauses: []) == .dice ? host : nil
    }

    /// 进了掷骰的一局，走站和掷骰都读过一次。
    private func started(_ game: Game, _ given: L19Session? = nil, state name: String = "还没掷开局") async throws -> L19StoryRunHost {
        let model = given ?? session(game)
        models.append(model)
        let run = Samples.run(name)
        game.state = { Game.reply(run) }
        await model.loadLivePlay()
        let entered = await enter(model)
        let host = try XCTUnwrap(entered)
        await host.refresh()
        return host
    }
    /// 主机只弱引用它。
    private var models: [L19Session] = []

    private func state(_ host: L19StoryRunHost, _ stop: Int) -> StoryStop.State? {
        host.page.chapters.flatMap(\.blocks).compactMap { if case .stop(let one) = $0.kind, one.id == stop { one.state } else { nil } }.first
    }
}

@MainActor
private class Bare: L19GamesData {
    var l19SignedIn: Bool { true }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
}

@MainActor
private final class Game: L19GamesData {
    var read: L19PlayRead
    var account = "a"
    var state: () -> Data? = { Game.reply(Samples.run("还没掷开局")) }
    var question: L19QuestionRead?
    var replies: [L19QuestionReply] = [], sends: [L19QuestionSend] = []
    var arrival = L19CommandOutcome.pending(nil), retry = L19CommandOutcome.pending(nil)
    var spots: [Int: L19StopSpot] = [:]
    var plays = 0, states = 0, arrivals = 0, retries = 0
    var sent: [RunRequest] = []

    init(_ read: L19PlayRead) { self.read = read }

    static func reply(_ run: RunState) -> Data {
        guard var data = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(run))) as? [String: Any] else { return Data() }
        data["enabled"] = true
        return (try? JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])) ?? Data()
    }

    var l19SignedIn: Bool { true }
    var l19AccountKey: String? { account }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { plays += 1; return .loaded(read) }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { arrivals += 1; return arrival }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .pending(nil) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .pending(nil) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { retries += 1; return retry }
    func l19Question(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19QuestionRead> { question.map { .loaded($0) } ?? .empty }
    func l19SubmitQuestion(scope: L19PlayScope, stationID: Int, send: L19QuestionSend) async -> L19QuestionReply {
        sends.append(send)
        return replies.isEmpty ? .unknown : replies.removeFirst()
    }
    func l19RunState(scope: L19PlayScope, request: L19RunRequest) async -> Data? { states += 1; return state() }
    func l19RunSend(scope: L19PlayScope, request: L19RunRequest) async -> Data? { sent.append(request); return nil }
    func l19StopFinder(scope: L19PlayScope) -> L19StopFinder? { L19StopFinder(start: {}, stop: {}, read: { [weak self] in self?.spots[$0] }) }
}

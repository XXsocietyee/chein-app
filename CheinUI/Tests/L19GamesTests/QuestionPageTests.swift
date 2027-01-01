import L22StoryRun
import CheinRoute
import SRCore
import SRQuestions
import SRSkins
import SwiftUI
import XCTest
@testable import L19Games

/// 七种题走新画面：分流、服务器回话的翻译、重发同一个编号、做完和离开。题面只用《最后一件失物》。
@MainActor
final class QuestionPageTests: XCTestCase {
    private let scope = L19PlayScope.activity(7)
    private let box = QZMemoryOutbox()

    override func setUp() async throws {
        let box = box
        L19QuestionDesk.makeOutbox = { box }
    }

    override func tearDown() async throws {
        L19QuestionDesk.makeOutbox = { QZFileOutbox.standard() }
        CheinData.reset()
    }

    // MARK: 分流

    func testSevenKindsRoute() {
        let all = Set(QZKind.allCases)
        for name in ["qa", "hangman", "sort", "match", "classify", "branch"] {
            XCTAssertEqual(L19QuestionRoute.of(kitStation(name), canSubmit: true, ready: all), .question(.kit), name)
            // 做完、锁着、打烊、只能看：都走原来的
            XCTAssertEqual(L19QuestionRoute.of(kitStation(name, done: true), canSubmit: true, ready: all), .old, name)
            XCTAssertEqual(L19QuestionRoute.of(kitStation(name, locked: true), canSubmit: true, ready: all), .old, name)
            XCTAssertEqual(L19QuestionRoute.of(kitStation(name, closed: true), canSubmit: true, ready: all), .old, name)
            XCTAssertEqual(L19QuestionRoute.of(kitStation(name), canSubmit: false, ready: all), .old, name)
        }
        for name in ["photoCheck", "ballShake", "dice", nil] {
            XCTAssertEqual(L19QuestionRoute.of(kitStation(name), canSubmit: true, ready: all), .old, name ?? "没有")
        }
    }

    func testBaseQuestionWaitsForArrival() {
        XCTAssertEqual(L19QuestionRoute.of(choice(), canSubmit: true), .question(.base))
        XCTAssertEqual(L19QuestionRoute.of(choice(needsArrival: true), canSubmit: true), .arrive)
        XCTAssertEqual(L19QuestionRoute.of(choice(needsArrival: true, arrived: true), canSubmit: true), .question(.base))
        XCTAssertEqual(L19QuestionRoute.of(choice(done: true), canSubmit: true), .old)
        // 打字作答、选项太多：不认得
        XCTAssertEqual(L19QuestionRoute.of(choice(options: 0), canSubmit: true), .old)
        XCTAssertEqual(L19QuestionRoute.of(choice(options: 7), canSubmit: true), .old)
        XCTAssertEqual(L19QuestionRoute.of(choice(options: 7, needsArrival: true), canSubmit: true), .old)
    }

    func testStoryWaitsForItsPicture() {
        let fork = L19PlayStation(id: 1, name: "", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil, kit: true, fork: true)
        XCTAssertEqual(L19QuestionRoute.of(fork, canSubmit: true, ready: [.choice]), .old)
        XCTAssertEqual(L19QuestionRoute.of(fork, canSubmit: true, ready: [.choice, .story]), .question(.fork))
        XCTAssertEqual(L19QuestionRoute.of(kitStation("branch"), canSubmit: true, ready: [.choice]), .old)
    }

    func testBaseQuestionFollowsTheKit() {
        XCTAssertEqual(L19QuestionRoute.of(kitStation("sort", options: 3), canSubmit: true, kitPlayed: true), .question(.base))
        XCTAssertEqual(L19QuestionRoute.of(kitStation("sort"), canSubmit: true, kitPlayed: true), .old)
    }

    // MARK: 回话

    func testReplies() {
        let body = QZBody.choice([QZItem(id: "a", text: "一把伞"), QZItem(id: "b", text: "一只鞋")])
        func say(_ reply: L19QuestionReply, kit: String = "qa", afterSteps: Bool = false) -> L19QuestionAnswer {
            L19QuestionWords.answer(reply, kit: kit, body: body, afterSteps: afterSteps, now: 100)
        }
        XCTAssertEqual(say(.config(Data(#"{"passed":true,"attempts":1,"lastFeedback":"灯又亮了。"}"#.utf8))), L19QuestionAnswer(.verdict(QZVerdict(.right, reply: "灯又亮了。"))))
        XCTAssertEqual(say(.config(Data(#"{"passed":false,"attempts":2,"lastFeedback":"再看看。","mistakeCooldownSec":5}"#.utf8))),
                       L19QuestionAnswer(.verdict(QZVerdict(.wrong, reply: "再看看。", cooldown: 5))))
        // 次数用完
        XCTAssertEqual(say(.config(Data(#"{"passed":false,"finished":true,"attempts":3}"#.utf8))), L19QuestionAnswer(.verdict(QZVerdict(.ended))))
        XCTAssertEqual(say(.over("这一局已经结束")), L19QuestionAnswer(.verdict(QZVerdict(.ended, reply: "这一局已经结束"))))
        XCTAssertEqual(say(.wait(seconds: 8)), L19QuestionAnswer(.refused(retryAt: 108)))
        XCTAssertEqual(say(.refused("还没轮到")), L19QuestionAnswer(.refused(retryAt: 0)))
        // 没送到、看不出对错：都不当成答错
        for reply in [L19QuestionReply.unknown, .config(Data("{}".utf8)), .config(Data("坏的".utf8)), .judge(Data("{}".utf8))] {
            XCTAssertEqual(say(reply), L19QuestionAnswer(.offline))
        }
        XCTAssertNotNil(say(.unavailable).trouble)
        XCTAssertNotNil(say(.config(Data(#"{"attempts":1}"#.utf8)), afterSteps: true).trouble)
    }

    func testStepReplyKeepsWhatTheServerConfirmed() {
        let body = QZBody.match(left: [QZItem(id: "a", text: "伞"), QZItem(id: "b", text: "鞋")], right: [QZItem(id: "1", text: "雨天"), QZItem(id: "2", text: "晴天")])
        let data = Data(#"{"nodeId":"9004","kind":"match","seq":2,"result":"wrong","bad":["b","1"],"done":{"pairs":[["a","1"]]},"left":2}"#.utf8)
        guard case .verdict(let verdict) = L19QuestionWords.answer(.judge(data), kit: "match", body: body, now: 0).result else { return XCTFail("没有回执") }
        XCTAssertEqual(verdict.outcome, .wrong)
        XCTAssertEqual(verdict.seq, 2)
        XCTAssertEqual(verdict.wrongIDs, ["b", "1"])
        XCTAssertEqual(verdict.confirmed, .pairs([QZPair(left: "a", right: "1")]))
    }

    func testLastAttemptAndOrderPeek() {
        let items = ["a", "b", "c"].map { QZItem(id: $0, text: $0) }
        let body = QZBody.order(items, word: nil)
        let reply = Data(#"{"kind":"order","seq":1,"result":"wrong","left":0,"bad":["a"],"peek":{"text":"失物","at":{"b":1,"a":0}}}"#.utf8)
        let answer = L19QuestionWords.answer(.judge(reply), kit: "sort", body: body, tried: ["b", "c", "a"], now: 0)
        guard case let .verdict(v) = answer.result else { return XCTFail("缺少回执") }
        XCTAssertEqual(v.outcome, .ended)
        XCTAssertEqual(v.wrongIDs, ["a"])
        XCTAssertEqual(v.peek?.at["c"], 2)
    }

    func testBaseReplies() {
        func say(_ outcome: L19CommandOutcome) -> QZSubmitResult { L19QuestionWords.answer(outcome, stationID: 1).result }
        XCTAssertEqual(say(.confirmed(read([choice(done: true, passed: "楼下没有人。")]))), .verdict(QZVerdict(.right, reply: "楼下没有人。")))
        XCTAssertEqual(say(.confirmed(read([choice()]))), .refused(retryAt: 0))
        XCTAssertEqual(say(.rejected(.server("再看看。"), read: nil)), .verdict(QZVerdict(.wrong, reply: "再看看。")))
        XCTAssertEqual(say(.pending(nil)), .offline)
        XCTAssertNotNil(L19QuestionWords.answer(.unavailable(.notOpen), stationID: 1).trouble)
        XCTAssertNotNil(L19QuestionWords.answer(.rejected(.tooFar(meters: 80), read: nil), stationID: 1).trouble)
    }

    // MARK: 重发

    func testKitResendsTheSameNumber() async throws {
        let fake = FakeGame(read([kitStation("sort")]))
        fake.question = L19QuestionRead(kit: "sort", config: sortConfig)
        let model = session(fake)
        await model.loadLivePlay()
        await model.openQuestion(1)
        let open = try XCTUnwrap(model.liveQuestion)
        var shell = QZSession(question: open.kit.question)
        shell.entered()
        let request = try XCTUnwrap(shell.submit(.order(["a", "b"]), now: 0, id: "第一次"))
        fake.replies = [.unknown, .config(Data(#"{"passed":true,"attempts":1}"#.utf8))]
        let first = await open.desk.submit(request)
        XCTAssertEqual(first.result, .offline)
        shell.offline(request.id)
        let again = await open.desk.submit(try XCTUnwrap(shell.resend()))
        XCTAssertEqual(again.result, .verdict(QZVerdict(.right)))
        XCTAssertEqual(fake.sends.map(\.requestID), ["第一次", "第一次"])
        XCTAssertEqual(fake.sends[0], fake.sends[1])
        XCTAssertEqual(fake.sends[0].way, .whole(action: "SUBMIT_SORT", payload: Data(#"{"order":["a","b"]}"#.utf8)))
        // 外壳还会补交整份：已经判对过，不再问一遍
        XCTAssertTrue(shell.receive(QZVerdict(.right), for: "第一次", now: 0))
        let final = await open.desk.submit(try XCTUnwrap(shell.final))
        XCTAssertEqual(final.result, .verdict(QZVerdict(.right)))
        XCTAssertEqual(fake.sends.count, 2)
    }

    func testBaseResendReplaysTheJournal() async throws {
        let fake = FakeGame(read([choice()]))
        let model = session(fake)
        await model.loadLivePlay()
        await model.openQuestion(1)
        let open = try XCTUnwrap(model.liveQuestion)
        let request = try pick(open)
        fake.answerOutcome = .pending(nil)
        let first = await open.desk.submit(request)
        XCTAssertEqual(first.result, .offline)
        fake.read = read([choice()], submission: .pending(stationID: 1), retry: true)
        fake.retryOutcome = .confirmed(read([choice(done: true)]))
        let again = await open.desk.submit(request)
        XCTAssertEqual(again.result, .verdict(QZVerdict(.right)))
        XCTAssertEqual(fake.answers, 1, "同一次作答只交一次")
        XCTAssertEqual(fake.retries, 1)
    }

    func testKilledAppReplaysInsteadOfSendingAgain() async throws {
        let fake = FakeGame(read([choice()]))
        let model = session(fake)
        await model.loadLivePlay()
        await model.openQuestion(1)
        let open = try XCTUnwrap(model.liveQuestion)
        let request = try pick(open)
        box.save(QZSavedRequest(request, scope: open.scope, stepID: nil))
        // 重新打开：答案其实已经到了
        fake.read = read([choice()])
        let next = session(fake)
        await next.loadLivePlay()
        await next.openQuestion(1)
        let reopened = try XCTUnwrap(next.liveQuestion)
        XCTAssertEqual(reopened.desk.outbox.load(scope: reopened.scope, questionID: reopened.kit.question.id)?.requestID, request.id)
        fake.read = read([choice(done: true)])
        let result = await reopened.desk.submit(request)
        XCTAssertEqual(result.result, .verdict(QZVerdict(.right)))
        XCTAssertEqual(fake.answers, 0)
    }

    // MARK: 开、做完、离开、退回

    func testDoneStationShowsAfterContinue() async throws {
        let fake = FakeGame(read([choice(), choice(id: 2)]))
        let model = session(fake)
        await model.loadLivePlay()
        await model.openQuestion(1)
        let open = try XCTUnwrap(model.liveQuestion)
        XCTAssertNil(model.liveStop)
        fake.answerOutcome = .confirmed(read([choice(done: true), choice(id: 2)]))
        _ = await open.desk.submit(try pick(open))
        XCTAssertEqual(model.livePlay?.doneCount, 0, "回应还没看完，不翻页")
        XCTAssertNotNil(model.liveQuestion)
        model.questionFinished(open)
        await model.questionClosed()
        XCTAssertEqual(model.livePlay?.doneCount, 1)
        XCTAssertNil(model.liveQuestion)
        XCTAssertNil(model.liveStop)
    }

    func testLeavingKeepsTheQuestion() async throws {
        let model = session(FakeGame(read([choice()])))
        await model.loadLivePlay()
        await model.openQuestion(1)
        model.leaveQuestion()
        await model.questionClosed()
        XCTAssertNil(model.liveQuestion)
        XCTAssertNil(model.liveStop)
        await model.openQuestion(1)
        XCTAssertNotNil(model.liveQuestion)
    }

    func testArrivalGoesStraightIn() async {
        let fake = FakeGame(read([choice(needsArrival: true)]))
        let model = session(fake)
        await model.loadLivePlay()
        model.openLiveStop(1)
        XCTAssertEqual(model.liveStop?.id, 1)
        XCTAssertNil(model.liveQuestion)
        fake.arriveOutcome = .confirmed(read([choice(needsArrival: true, arrived: true)]))
        await model.liveArrive(1)
        XCTAssertNil(model.liveStop, "弹层先收")
        XCTAssertEqual(model.liveNext, L19NextStop(id: 1, old: false))
        XCTAssertTrue(model.stopSheetClosed())
        XCTAssertEqual(model.liveOpening, 1)
    }

    func testUnknownQuestionFallsBack() async {
        let fake = FakeGame(read([kitStation("sort"), kitStation("match", id: 2)]))
        let model = session(fake)
        await model.loadLivePlay()
        // 主机没有给题
        await model.openQuestion(1)
        XCTAssertNil(model.liveQuestion)
        XCTAssertEqual(model.liveStop?.id, 1)
        model.liveStop = nil
        // 连线没有逐项判的接口
        fake.question = L19QuestionRead(kit: "match", config: matchConfig)
        await model.openQuestion(2)
        XCTAssertEqual(model.liveQuestion?.kind, .match)
        XCTAssertEqual(model.liveQuestion?.question.checkSteps, false)
        XCTAssertNil(model.liveStop)
        model.liveQuestion = nil
        fake.question = L19QuestionRead(kit: "match", config: matchConfig, stepwise: true)
        await model.openQuestion(2)
        XCTAssertEqual(model.liveQuestion?.kind, .match)
        XCTAssertEqual(model.liveQuestion?.question.checkSteps, true)
    }

    func testTroubleOpensTheOldPage() async throws {
        let fake = FakeGame(read([choice()]))
        let model = session(fake)
        await model.loadLivePlay()
        await model.openQuestion(1)
        let open = try XCTUnwrap(model.liveQuestion)
        fake.answerOutcome = .unavailable(.notOpen)
        let answer = await open.desk.submit(try pick(open))
        XCTAssertNotNil(answer.trouble)
        model.questionFellBack(open)
        await model.questionClosed()
        XCTAssertEqual(model.liveStop?.id, 1)
        XCTAssertNotNil(model.liveNotice)
    }

    func testStaleProgressNeverHidesAFinishedKit() async throws {
        let fake = FakeGame(read([kitStation("sort"), choice(id: 2)]))
        fake.question = L19QuestionRead(kit: "sort", config: sortConfig)
        let model = session(fake)
        await model.loadLivePlay()
        await model.openQuestion(1)
        let open = try XCTUnwrap(model.liveQuestion)
        // 题开着时切出去又回来：读了一次，题还在
        await model.loadLivePlay()
        XCTAssertEqual(model.liveQuestion?.id, open.id)
        fake.read = read([kitStation("sort", done: true), choice(id: 2)])
        model.questionFinished(open)
        await model.questionClosed()
        XCTAssertEqual(model.livePlay?.doneCount, 1)
        XCTAssertNil(model.liveOpening)
    }

    func testBackButtonFollowsTheTheme() {
        XCTAssertEqual(L19QuestionBack(look: .paper, palette: .standard).tint, RGBA(0x3E3933, 0.82))
        XCTAssertEqual(L19QuestionBack(look: .paper, palette: .white).tint, RGBA(0xFFFCF4, 0.7))
        XCTAssertEqual(L19QuestionBack(look: .cyber, palette: .red).tint, RGBA(0x19F0FF, 0.1))
        XCTAssertEqual(L19QuestionBack(look: .stardust, palette: .standard).tint, RGBA(0xF2F2F0, 0.08))
    }

    func testLooks() {
        for look in Look.allCases {
            XCTAssertEqual(L19QuestionLook.look(look.rawValue), look)
            for palette in Palette.allCases { XCTAssertEqual(L19QuestionLook.palette(palette.rawValue, look: look), palette) }
        }
        XCTAssertEqual(L19QuestionLook.palette("xmas", look: .stardust), .standard)
        XCTAssertEqual(L19QuestionLook.palette("", look: .survival), .yellow)
        XCTAssertEqual(L19QuestionLook.look("没有"), .stardust)
    }

    // MARK: 样例

    private let sortConfig = Data(#"{"prompt":"他先去了哪儿？","items":[{"id":"a","label":"站台"},{"id":"b","label":"失物招领处"}]}"#.utf8)
    private let matchConfig = Data(#"{"prompt":"哪件是谁的？","left":[{"id":"a","label":"伞"},{"id":"b","label":"鞋"}],"right":[{"id":"1","label":"雨天"},{"id":"2","label":"晴天"}]}"#.utf8)

    private func pick(_ open: L19OpenQuestion) throws -> QZSession.Request {
        var shell = QZSession(question: open.kit.question)
        shell.entered()
        return try XCTUnwrap(shell.submit(.pick(index: 0, optionID: "o0"), now: 0, id: "一次"))
    }

    private func options(_ count: Int) -> [L19PlayOption] { (0..<count).map { L19PlayOption(id: "o\($0)", text: "架子\($0)") } }

    private func choice(id: Int = 1, options count: Int = 3, done: Bool = false, passed: String = "", needsArrival: Bool = false, arrived: Bool = false) -> L19PlayStation {
        L19PlayStation(id: id, name: "", address: "", story: "", passed: passed, done: done, locked: false, lockReason: nil, task: .answer,
                       question: "最里头那一件是什么？", options: options(count), needsArrival: needsArrival, arrived: arrived)
    }

    private func kitStation(_ name: String?, id: Int = 1, options count: Int = 0, done: Bool = false, locked: Bool = false, closed: Bool = false) -> L19PlayStation {
        L19PlayStation(id: id, name: "", address: "", story: "", passed: "", done: done, locked: locked, lockReason: nil, task: .answer,
                       question: "最里头那一件是什么？", options: options(count), kit: true, closed: closed, questionKit: name)
    }

    private func read(_ stations: [L19PlayStation], submission: L19Submission? = nil, retry: Bool = false) -> L19PlayRead {
        L19PlayRead(scope: scope, title: "最后一件失物", summary: "", mode: .story, availability: .active, stations: stations,
                    doneCount: stations.filter(\.done).count, activityID: 7, canSubmit: true, submission: submission, retryAllowed: retry)
    }

    private func session(_ fake: FakeGame) -> L19Session {
        CheinData.reset()
        CheinData.register(L19GamesData.self, fake)
        return L19Session(pageID: "play-session", state: "normal", params: ["activityId": "7"])
    }
}

@MainActor
private final class FakeGame: L19GamesData {
    var read: L19PlayRead
    var question: L19QuestionRead?
    var replies: [L19QuestionReply] = []
    var sends: [L19QuestionSend] = []
    var answers = 0, retries = 0
    var arriveOutcome: L19CommandOutcome = .pending(nil), answerOutcome: L19CommandOutcome = .pending(nil), retryOutcome: L19CommandOutcome = .pending(nil)

    init(_ read: L19PlayRead) { self.read = read }

    var l19SignedIn: Bool { true }
    var l19AccountKey: String? { "account-a" }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .loaded(read) }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { arriveOutcome }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { answers += 1; return answerOutcome }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .pending(nil) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { retries += 1; return retryOutcome }
    func l19Question(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19QuestionRead> { question.map { .loaded($0) } ?? .empty }
    func l19SubmitQuestion(scope: L19PlayScope, stationID: Int, send: L19QuestionSend) async -> L19QuestionReply {
        sends.append(send)
        return replies.isEmpty ? .unknown : replies.removeFirst()
    }
}

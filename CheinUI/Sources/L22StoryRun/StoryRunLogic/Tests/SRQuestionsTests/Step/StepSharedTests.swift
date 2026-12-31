import SRCore
import SRSamples
import XCTest
@testable import SRQuestions

/// 共用文件里补的几处。前三条的复现从 PR #994 的 `AcceptStateGapTests` 搬来，改成该有的样子；
/// 那边「没做对就结束」还查各题画面有没有绷着，那是各题自己的事，这里只查状态。
final class StepSharedTests: XCTestCase {
    private func strings(_ a: [String]) -> JSONValue { .array(a.map { JSONValue.string($0) }) }

    func testRunningOutOfTriesCountsAsAMiss() {
        for kind in QZKind.allCases {
            var s = QZShell(question: QZSamples.short(kind), scope: "局", entrance: false)
            _ = s.handle(.submit(StepSharedTests.first(kind)), now: 0, id: "a")
            _ = s.receive(.verdict(QZVerdict(.ended, reply: "他早走了。")), for: "a", now: 0)
            let after = s.handle(.settled, now: 1, id: "")
            XCTAssertTrue(s.phase.isOver, "\(kind)"); XCTAssertEqual(s.session.misses, kind == .story ? 0 : 1, "\(kind)")
            XCTAssertFalse(after.contains(.star), "\(kind) 没做对却得了星"); XCTAssertFalse(after.contains(.petRight(first: true)), "\(kind) 当成一次答对")
        }
    }
    private static func first(_ kind: QZKind) -> QZPayload {
        switch kind {
        case .match: return .pairs([QZPair(left: "l1", right: "r1")])
        case .sorting: return .round(bin: "b1", rows: ["i1", "i2", "i3", "i4"], inside: ["i1"])
        default: return QZSamples.answer(QZSamples.short(kind).body)
        }
    }

    func testAMissBeforeBeingKilledStillCounts() {
        let done: [(QZKind, String, JSONValue)] = [
            (.match, "step", .object(["pairs": .array([strings(["l1", "r1"])])])), (.order, "solved", .object(["order": strings(["s1", "s2", "s3", "s4"])])),
            (.spell, "solved", .object(["text": .string("振威将军第")])),
            (.sorting, "solved", .object(["placement": .object(["i1": .string("b1"), "i2": .string("b2"), "i3": .string("b1"), "i4": .string("b2")])])),
        ]
        for (kind, result, value) in done {
            for (seq, isFirst) in [(1, true), (2, false)] {
                var s = QZSession(question: QZSamples.short(kind))
                s.restore(QZJudge(kind: kind, seq: seq, result: result, done: value))
                XCTAssertEqual(s.firstTry, isFirst, "\(kind) 判了 \(seq) 次，认下 1 步"); XCTAssertEqual(s.seq, seq)
            }
        }
    }

    func testNextOnlyBelongsToStories() {
        for kind in QZKind.allCases where kind != .story {
            var s = QZSession(question: QZSamples.short(kind))
            s.entered()
            _ = s.submit(StepSharedTests.first(kind), now: 0, id: "a")
            s.receive(QZVerdict(.next(QZStoryStep(id: "s2", text: "", options: []))), for: "a", now: 0)
            XCTAssertEqual(s.question.body.kind, kind); XCTAssertEqual(s.phase, .playing, "\(kind) 放开，还能再交"); XCTAssertEqual(s.misses, 0)
        }
    }

    func testJudgeTextAndLeftWithoutAStop() throws {
        let raw = #"{"nodeId":"9004","kind":"match","seq":2,"result":"wrong","bad":["l1","r2"],"done":{"pairs":[]},"left":2,"text":"[手写] 再看看"}"#
        let j = try JSONDecoder().decode(QZJudge.self, from: Data(raw.utf8)), body = QZSamples.short(.match).body
        XCTAssertNil(j.stop); XCTAssertEqual(j.left, 2); XCTAssertEqual(j.verdict(for: body)?.reply, "再看看")
        let old = QZJudge(stop: 4, kind: .match, seq: 1, result: "wrong")
        XCTAssertEqual(old.stop, 4); XCTAssertNil(old.left); XCTAssertEqual(old.verdict(for: body)?.reply, "")
    }

    func testPeekCountsDownFromWhatWasTried() {
        let peek: JSONValue = .object(["text": .string("开门"), "at": .object(["s3": .number(2), "s1": .number(0)])])
        let j = QZJudge(kind: .order, seq: 1, result: "wrong", bad: [.string("s1")], peek: peek), body = QZSamples.short(.order).body
        XCTAssertEqual(j.verdict(for: body, tried: ["s3", "s4", "s1", "s2"])?.peek, QZPeek(text: "开门", at: ["s1": 0, "s2": 1, "s3": 2, "s4": 3]))
        XCTAssertNil(j.verdict(for: body)?.peek, "不知道当时交的是哪一份，就不露"); XCTAssertNil(j.verdict(for: body, tried: ["s2", "s3", "s4", "s1"])?.peek, "数不全就不露")
    }

    func testAWholeJudgedWrongIsNotAWin() {
        var s = QZSession(question: QZSamples.short(.order))
        s.restore(QZJudge(kind: .order, seq: 1, result: "solved", done: .object(["order": strings(["s1", "s2", "s3", "s4"])])), id: "z")
        s.finalRejected("别的", QZVerdict(.wrong), now: 0)
        XCTAssertTrue(s.phase.isOver)
        s.finalRejected("z", QZVerdict(.wrong, reply: "不对。"), now: 0)
        XCTAssertEqual(s.phase, .wrong(QZVerdict(.wrong, reply: "不对。"))); XCTAssertNil(s.final); XCTAssertNil(s.question.confirmed); XCTAssertFalse(s.firstTry); XCTAssertFalse(s.canContinue)
    }

    func testHangmanSolvedReadsOnlyItsOwnFeedback() {
        func v(_ more: [String: JSONValue]) -> QZVerdict? { QZKit.verdict(.object(["solved": .bool(true), "lastFeedback": .string("船从哪儿开？")].merging(more) { _, new in new })) }
        XCTAssertEqual(v(["feedback": .string("渡口。")])?.reply, "渡口。"); XCTAssertEqual(v([:])?.reply, "", "没写就是空，不拿上次答错的那句顶")
    }

    func testDiceRunWordsReachTheVerdict() {
        var run = Samples.run("路上险胜")
        run.judges["6"] = RunJudge(stop: 6, kind: .order, seq: 1, result: .solved, bad: [], done: .object(["order": strings(["s1", "s2", "s3", "s4"])]))
        run.words = [RunState.Word(stop: 5, text: "灯"), RunState.Word(stop: 6, text: "开门")]
        let body = QZSamples.short(.order).body
        XCTAssertEqual(run.verdict(stop: 6, for: body)?.word, "开门"); XCTAssertNil(run.verdict(stop: 7, for: body))
    }
}

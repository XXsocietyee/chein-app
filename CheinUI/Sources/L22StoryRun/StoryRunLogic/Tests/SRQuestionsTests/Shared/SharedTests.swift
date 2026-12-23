import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

final class QuestionSharedTests: XCTestCase {
    private func open(_ kind: QZKind) -> QZSession { var s = QZSession(question: QZSamples.short(kind)); s.entered(); return s }

    func testEveryKindRightWrongAgain() {
        for kind in QZKind.allCases {
            var s = open(kind); let answer = QZSamples.answer(s.question.body)
            let first = s.submit(answer, now: 0, id: "a"); XCTAssertNotNil(first, "\(kind)")
            XCTAssertNil(s.submit(answer, now: 0, id: "b"), "等回执时不能再交")
            XCTAssertTrue(s.receive(.init(.wrong, cooldown: 2), for: "a", now: 0)); XCTAssertEqual(s.misses, 1)
            XCTAssertFalse(s.receive(.init(.right), for: "a", now: 0), "同一张回执只认一次")
            s.touched(); XCTAssertEqual(s.phase, .playing)
            XCTAssertNil(s.submit(answer, now: 1, id: "c"), "冷却没完")
            XCTAssertNotNil(s.submit(answer, now: 2, id: "c"))
            XCTAssertTrue(s.receive(.init(.right), for: "c", now: 2)); XCTAssertTrue(s.phase.isOver); XCTAssertFalse(s.firstTry)
            XCTAssertNil(s.submit(answer, now: 9, id: "d"), "过了就不能再交")
        }
    }

    func testOfflineKeepsAnswerAndResendsTheSameOne() {
        for kind in QZKind.allCases {
            var s = open(kind); let first = s.submit(QZSamples.answer(s.question.body), now: 0, id: "a")
            s.offline("a"); XCTAssertEqual(s.phase, .unsent); XCTAssertEqual(s.pending, first)
            XCTAssertNil(s.submit(QZSamples.answer(s.question.body), now: 1, id: "b"), "没送到时不能另交一份")
            XCTAssertEqual(s.resend(), first); XCTAssertNil(s.resend())
            XCTAssertFalse(s.receive(.init(.right), for: "zzz", now: 1)); XCTAssertTrue(s.receive(.init(.right), for: "a", now: 1))
            XCTAssertTrue(s.firstTry, "断网不算答错")
        }
    }

    func testRefusedIsNotAMiss() {
        var s = open(.choice); _ = s.submit(.pick(index: 1, optionID: "o2"), now: 0, id: "a")
        s.refused("a", retryAt: 5); XCTAssertEqual(s.misses, 0); XCTAssertEqual(s.phase, .playing)
        XCTAssertNil(s.submit(.pick(index: 1, optionID: "o2"), now: 4, id: "b")); XCTAssertNotNil(s.submit(.pick(index: 1, optionID: "o2"), now: 5, id: "b"))
    }

    func testStoryWalksStepsFromServer() {
        var s = open(.story); _ = s.submit(.branch(index: 0, optionID: "o1"), now: 0, id: "a")
        let next = QZStoryStep(id: "s2", text: "灯亮了", options: [QZItem(id: "x", text: "走进去")])
        XCTAssertTrue(s.receive(.init(.next(next)), for: "a", now: 0)); XCTAssertEqual(s.phase, .playing); XCTAssertEqual(s.question.body, .story(next))
        XCTAssertNil(s.submit(.branch(index: 0, optionID: "o1"), now: 0, id: "b"), "上一段的选项不能再交")
        _ = s.submit(.branch(index: 0, optionID: "x"), now: 0, id: "c")
        XCTAssertTrue(s.receive(.init(.ended), for: "c", now: 0)); XCTAssertTrue(s.phase.isOver)
    }

    func testBadPayloadsAreNotSent() {
        for kind in QZKind.allCases { for other in QZKind.allCases where other != kind {
            if Set([kind, other]) == [.choice, .image] { continue }
            var s = open(kind); XCTAssertNil(s.submit(QZSamples.answer(QZSamples.short(other).body), now: 0), "\(kind) 收了 \(other)")
        } }
        var s = open(.order); XCTAssertNil(s.submit(.order(["s1", "s1", "s2", "s3"]), now: 0))
        var m = open(.match); XCTAssertNil(m.submit(.pairs([.init(left: "l1", right: "r1"), .init(left: "l2", right: "r1")]), now: 0))
        var c = open(.sorting); XCTAssertNil(c.submit(.placement([:]), now: 0)); XCTAssertNil(c.submit(.placement(["i1": "zz"]), now: 0))
    }

    func testMatchIsJudgedPairByPair() {
        var s = open(.match); let one = QZPair(left: "l1", right: "r2"), two = QZPair(left: "l2", right: "r1")
        _ = s.submit(.pairs([one]), now: 0, id: "a"); XCTAssertTrue(s.receive(.init(.step), for: "a", now: 0))
        XCTAssertEqual(s.phase, .playing); XCTAssertEqual(s.question.confirmed, .pairs([one]))
        XCTAssertNil(s.submit(.pairs([.init(left: "l2", right: "r2")]), now: 0), "已经咬住的不能再用")
        _ = s.submit(.pairs([two]), now: 0, id: "b"); XCTAssertTrue(s.receive(.init(.wrong, wrongIDs: ["r1"]), for: "b", now: 0))
        XCTAssertEqual(s.question.confirmed, .pairs([one]), "错的那对不算，前面咬住的还在"); XCTAssertEqual(s.misses, 1)
        s.touched(); _ = s.submit(.pairs([.init(left: "l2", right: "r4")]), now: 0, id: "c"); XCTAssertTrue(s.receive(.init(.right), for: "c", now: 0))
        XCTAssertEqual(s.question.confirmed, .pairs([one, .init(left: "l2", right: "r4")])); XCTAssertTrue(s.phase.isOver)
    }

    func testSortingIsJudgedRoundByRound() {
        var s = open(.sorting)
        _ = s.submit(.placement(["i1": "b1"]), now: 0, id: "a"); XCTAssertTrue(s.receive(.init(.step), for: "a", now: 0))
        XCTAssertNil(s.submit(.placement(["i1": "b2"]), now: 0))
        _ = s.submit(.placement(["i2": "b2", "i3": "b2"]), now: 0, id: "b"); XCTAssertTrue(s.receive(.init(.wrong, wrongIDs: ["i3"]), for: "b", now: 0))
        guard case let .wrong(v) = s.phase else { return XCTFail() }; XCTAssertEqual(v.wrongIDs, ["i3"]); XCTAssertEqual(s.question.confirmed, .placement(["i1": "b1"]))
    }

    func testPayloadShapesMatchExistingKits() throws {
        func text(_ p: QZPayload) throws -> String { String(data: try JSONSerialization.data(withJSONObject: p.json, options: .sortedKeys), encoding: .utf8)! }
        XCTAssertEqual(try text(.pick(index: 1, optionID: "b")), #"{"index":1,"mode":"pick","optionId":"b"}"#)
        XCTAssertEqual(try text(.slots([2: "将"])), #"{"slots":{"2":"将"}}"#)
        XCTAssertEqual(try text(.order(["b", "a"])), #"{"order":["b","a"]}"#)
        XCTAssertEqual(try text(.pairs([.init(left: "l1", right: "r2")])), #"{"pairs":[["l1","r2"]]}"#)
        XCTAssertEqual(try text(.placement(["i1": "b1"])), #"{"placement":{"i1":"b1"}}"#)
        XCTAssertEqual(try text(.branch(index: 0, optionID: "a")), #"{"index":0,"optionId":"a"}"#)
    }

    func testChoiceStyleFollowsTheme() {
        XCTAssertEqual(Look.allCases.map(\.choiceStyle), [.dot, .bamboo, .dot, .bamboo])
        for kind in QZKind.allCases { XCTAssertEqual(QZSamples.short(kind).body.kind, kind); XCTAssertEqual(QZSamples.longest(kind).body.kind, kind) }
    }
}

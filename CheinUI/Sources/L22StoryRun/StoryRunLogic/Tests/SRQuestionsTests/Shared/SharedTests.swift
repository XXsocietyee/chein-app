import SRCore
import SRSamples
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

    // MARK: 逐项判（合同第 9 节）

    private func judge(_ json: String) throws -> QZJudge { try JSONDecoder().decode(QZJudge.self, from: Data(json.utf8)) }

    func testMatchOverTheContract() throws {
        var s = open(.match), body = s.question.body
        let a = s.submit(.pairs([.init(left: "l1", right: "r2")]), now: 0, id: "a"); XCTAssertEqual(a?.seq, 0)
        XCTAssertEqual(a?.payload.check(for: body), .object(["pair": .array([.string("l1"), .string("r2")])]))
        s.receive(try XCTUnwrap(judge(#"{"stop":1,"kind":"match","seq":1,"result":"step","bad":[],"done":{"pairs":[["l1","r2"]]}}"#).verdict(for: body)), for: "a", now: 0)
        XCTAssertEqual(s.submit(.pairs([.init(left: "l2", right: "r3")]), now: 0, id: "b")?.seq, 1)
        s.offline("b"); XCTAssertEqual(s.resend()?.seq, 1, "重交还是同一次，不多扣心")
        s.receive(try XCTUnwrap(judge(#"{"stop":1,"kind":"match","seq":2,"result":"wrong","bad":["l2","r3"],"done":{"pairs":[["l1","r2"]]}}"#).verdict(for: body)), for: "b", now: 0)
        XCTAssertEqual(s.question.confirmed, .pairs([.init(left: "l1", right: "r2")])); body = s.question.body
        s.touched(); _ = s.submit(.pairs([.init(left: "l2", right: "r1")]), now: 0, id: "c")
        s.receive(try XCTUnwrap(judge(#"{"stop":1,"kind":"match","seq":3,"result":"solved","bad":[],"done":{"pairs":[["l1","r2"],["l2","r1"]]}}"#).verdict(for: body)), for: "c", now: 0)
        XCTAssertTrue(s.phase.isOver); XCTAssertFalse(s.canContinue, "整份还没交成，不能继续")
        let final = try XCTUnwrap(s.final); XCTAssertNil(final.seq); XCTAssertEqual(final.payload, .pairs([.init(left: "l1", right: "r2"), .init(left: "l2", right: "r1")]))
        s.finalAccepted("zzz"); XCTAssertFalse(s.canContinue); s.finalAccepted(final.id); XCTAssertTrue(s.canContinue)
    }

    func testSortingTakesTheServersWholeAnswerBecauseTheLastTwoBinsEndTogether() throws {
        var s = open(.sorting); let body = s.question.body
        let r = s.submit(.round(bin: "b1", rows: ["i1", "i2", "i3", "i4"], inside: ["i1", "i3"]), now: 0, id: "a")
        XCTAssertEqual(r?.payload.check(for: body), .object(["cat": .string("b1"), "rows": .array(["i1", "i2", "i3", "i4"].map(JSONValue.string)), "in": .array([.string("i1"), .string("i3")])]))
        s.receive(try XCTUnwrap(judge(#"{"stop":1,"kind":"sorting","seq":1,"result":"solved","bad":[],"done":{"placement":{"i1":"b1","i3":"b1","i2":"b2","i4":"b2"}}}"#).verdict(for: body)), for: "a", now: 0)
        XCTAssertEqual(s.final?.payload, .placement(["i1": "b1", "i3": "b1", "i2": "b2", "i4": "b2"]))
        var t = open(.sorting); XCTAssertNil(t.submit(.round(bin: "b1", rows: ["i1"], inside: ["i2"]), now: 0)); XCTAssertNotNil(t.submit(.round(bin: "b1", rows: ["i1", "i2"], inside: []), now: 0), "一条都没划过去也能交")
    }

    func testSpellSendsTheWholeWordAndGetsSlotNumbersBack() throws {
        let slots = [QZSlot(index: 0, kind: .prefilled, char: "振"), QZSlot(index: 1, kind: .separator, char: "·"), QZSlot(index: 2, kind: .blank), QZSlot(index: 3, kind: .blank)]
        let q = QZQuestion(id: "q", title: "", body: .spell(slots: slots, pool: ["将", "军", "奖"])); var s = QZSession(question: q); s.entered()
        let r = s.submit(.slots([2: "奖", 3: "军"]), now: 0, id: "a"); XCTAssertEqual(r?.payload.check(for: q.body), .object(["text": .string("振·奖军")]))
        let v = try XCTUnwrap(judge(#"{"stop":1,"kind":"spell","seq":1,"result":"wrong","bad":[2],"done":{"text":""}}"#).verdict(for: q.body))
        XCTAssertEqual(v.wrongIDs, ["2"]); XCTAssertNil(v.confirmed)
        s.receive(v, for: "a", now: 0); s.touched(); _ = s.submit(.slots([2: "将", 3: "军"]), now: 0, id: "b")
        s.receive(try XCTUnwrap(judge(#"{"stop":1,"kind":"spell","seq":2,"result":"solved","bad":[],"done":{"text":"振·将军"}}"#).verdict(for: q.body)), for: "b", now: 0)
        XCTAssertEqual(s.final?.payload, .slots([2: "将", 3: "军"]))
    }

    func testReopeningPicksUpWhereTheServerIs() throws {
        var s = QZSession(question: QZSamples.short(.match))
        s.restore(try judge(#"{"stop":1,"kind":"match","seq":4,"result":"wrong","bad":["l2","r3"],"done":{"pairs":[["l1","r2"]]}}"#)); s.entered()
        XCTAssertEqual(s.question.confirmed, .pairs([.init(left: "l1", right: "r2")])); XCTAssertFalse(s.firstTry)
        XCTAssertEqual(s.submit(.pairs([.init(left: "l2", right: "r1")]), now: 0)?.seq, 4)
        var t = QZSession(question: QZSamples.short(.order))
        t.restore(try judge(#"{"stop":1,"kind":"order","seq":1,"result":"solved","bad":[],"done":{"order":["s1","s2","s3","s4"]}}"#), id: "z")
        XCTAssertEqual(t.final?.payload, .order(["s1", "s2", "s3", "s4"])); XCTAssertFalse(t.canContinue, "全对了但没交整份就被杀掉，重进要补交")
        var u = QZSession(question: QZSamples.short(.order)); u.restore(try judge(#"{"stop":1,"kind":"match","seq":1,"result":"step","bad":[],"done":{"pairs":[]}}"#)); XCTAssertEqual(u.seq, 0, "别的题的记录不认")
    }

    func testOneShotKindsUseTheExistingEndpoint() {
        for kind in [QZKind.choice, .image, .story] {
            var s = open(kind); let r = s.submit(QZSamples.answer(s.question.body), now: 0, id: "a"); XCTAssertNil(r?.seq); XCTAssertNil(r?.payload.check(for: s.question.body))
            s.receive(.init(.right), for: "a", now: 0); XCTAssertNil(s.final); XCTAssertTrue(s.canContinue)
        }
    }

    /// 分类做完一轮退出再进：服务器只给 `placement`，轮数从它推。
    func testSortingRoundsComeFromPlacement() throws {
        let bins = ["b1", "b2", "b3"].map { QZItem(id: $0, text: $0) }, items = ["i1", "i2", "i3"].map { QZItem(id: $0, text: $0) }
        let body = QZBody.sorting(bins: bins, items: items)
        func v(_ placement: String, _ result: String = "step") throws -> QZVerdict {
            let text = #"{"stop":1,"kind":"sorting","seq":1,"result":"\#(result)","bad":[],"done":{"placement":\#(placement)}}"#
            return try XCTUnwrap(try JSONDecoder().decode(QZJudge.self, from: Data(text.utf8)).verdict(for: body))
        }
        XCTAssertEqual(try v(#"{"i1":"b1"}"#).rounds, 1)
        XCTAssertEqual(try v(#"{"i1":"b1","i2":"b2"}"#).rounds, 2)
        XCTAssertNil(try v("{}", "wrong").rounds)
        // 第二类是空的：表里看不出做过，手里这一局照样往下走
        var s = QZSession(question: QZQuestion(id: "q", title: "", body: body)); s.entered()
        _ = s.submit(.round(bin: "b1", rows: ["i1", "i2", "i3"], inside: ["i1"]), now: 0, id: "a")
        XCTAssertTrue(s.receive(try v(#"{"i1":"b1"}"#), for: "a", now: 0)); XCTAssertEqual(s.question.rounds, 1)
        _ = s.submit(.round(bin: "b2", rows: ["i2", "i3"], inside: []), now: 1, id: "b")
        XCTAssertTrue(s.receive(try v(#"{"i1":"b1"}"#), for: "b", now: 1)); XCTAssertEqual(s.question.rounds, 2)
    }
}

import Foundation
import SRCore
import XCTest
@testable import SRQuestions

final class QuestionShellCoreTests: XCTestCase {
    private func live(_ kind: QZKind, missed: Bool = false) -> QZShell {
        var s = QZShell(question: QZSamples.short(kind), scope: "局1", missedBefore: missed); s.entered(); return s
    }
    private func sent(_ effects: [QZShell.Effect]) -> QZSession.Request? {
        for case let .send(r) in effects { return r }
        return nil
    }
    private func saved(_ effects: [QZShell.Effect]) -> QZSavedRequest? {
        for case let .save(r) in effects { return r }
        return nil
    }
    private func finish(_ effects: [QZShell.Effect]) -> QZFinished? {
        for case let .finished(f) in effects { return f }
        return nil
    }

    func testEveryKindFromOpenToBackInTheStory() throws {
        for kind in QZKind.allCases {
            var s = QZShell(question: QZSamples.short(kind), scope: "局1")
            let answer = QZSamples.answer(s.question.body), tag = "\(kind)"
            XCTAssertTrue(s.handle(.submit(answer), now: 0, id: "早").isEmpty, tag + " 进场时不能交")
            s.entered(); XCTAssertTrue(s.canTouch(0), tag)
            XCTAssertEqual(s.handle(.dragging(true), now: 0, id: ""), [.lockBack(true)], tag)
            XCTAssertTrue(s.handle(.dragging(true), now: 0, id: "").isEmpty, tag)

            let first = s.handle(.submit(answer), now: 1, id: "a")
            XCTAssertEqual(first.first, .lockBack(false), tag + " 交上去就把边缘返回还回来")
            let save = try XCTUnwrap(first.firstIndex(of: .save(try XCTUnwrap(saved(first)))))
            let send = try XCTUnwrap(first.firstIndex(of: .send(try XCTUnwrap(sent(first)))))
            XCTAssertLessThan(save, send, tag + " 先存再交")
            XCTAssertNil(sent(s.handle(.submit(answer), now: 1, id: "b")), tag + " 重复点")

            if kind != .story {
                let wrong = s.receive(.verdict(.init(.wrong, reply: "再想想", cooldown: 2)), for: "a", now: 2)
                XCTAssertTrue(wrong.contains(.erase(requestID: "a")), tag); XCTAssertTrue(wrong.contains(.missed(misses: 1)), tag)
                XCTAssertEqual(s.messageText(2.1), "", tag + " 先让人看出错，再说话"); XCTAssertEqual(s.messageText(2.01 + QZShellTime.wrongReplyDelay(kind, s.look)), "再想想", tag)
                XCTAssertFalse(s.canTouch(3), tag); XCTAssertEqual(s.coolingShare(3), 0.5, accuracy: 0.001, tag)
                XCTAssertNil(sent(s.handle(.submit(answer), now: 3, id: "c")), tag + " 冷却没完")
                XCTAssertTrue(s.canTouch(4), tag)
                _ = s.handle(.touched, now: 4, id: ""); XCTAssertEqual(s.messageText(5), "", tag)
                XCTAssertNotNil(sent(s.handle(.submit(answer), now: 5, id: "a2")), tag)
            }
            let id = kind == .story ? "a" : "a2"
            let end: QZVerdict = kind == .story ? .init(.ended, reply: "灯亮了") : .init(.right, reply: "灯亮了")
            XCTAssertTrue(s.receive(.verdict(end), for: id, now: 6).contains(.watchSettle), tag)
            XCTAssertEqual(s.stage, .live, tag + " 收尾还没演完")
            XCTAssertTrue(s.proceed().isEmpty, tag)
            let shown = s.handle(.settled, now: 7, id: "")
            XCTAssertEqual(s.stage, .reading, tag); XCTAssertTrue(shown.contains(.petRight(first: false)), tag); XCTAssertFalse(shown.contains(.star), tag)
            XCTAssertTrue(s.handle(.settled, now: 7, id: "").isEmpty, tag)
            if kind.isStepwise { finish(&s) }
            XCTAssertEqual(s.proceed(), [.feel(.tap), .land], tag); XCTAssertTrue(s.proceed().isEmpty, tag + " 连点两下「继续」")
            let done = try XCTUnwrap(finish(s.landed()), tag)
            XCTAssertEqual(done.answer, answer, tag); XCTAssertEqual(done.firstTry, kind == .story, tag); XCTAssertEqual(done.verdict, end, tag)
            XCTAssertTrue(s.landed().isEmpty, tag); XCTAssertEqual(s.stage, .closed, tag)
        }
    }

    func testFirstTryGetsAStarButStoryDoesNot() {
        for kind in QZKind.allCases {
            var s = live(kind)
            _ = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a")
            _ = s.receive(.verdict(.init(kind == .story ? .ended : .right)), for: "a", now: 1)
            XCTAssertEqual(s.handle(.settled, now: 2, id: "").contains(.star), kind != .story, "\(kind)")
        }
        var missed = live(.order, missed: true)
        _ = missed.handle(.submit(QZSamples.answer(missed.question.body)), now: 0, id: "a")
        _ = missed.receive(.verdict(.init(.right)), for: "a", now: 1)
        XCTAssertFalse(missed.handle(.settled, now: 2, id: "").contains(.star), "以前就错过")
    }

    func testOfflineThenTapSendsTheSameOne() {
        for kind in QZKind.allCases {
            var s = live(kind)
            let first = sent(s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a"))
            let off = s.receive(.offline, for: "a", now: 1)
            XCTAssertEqual(s.phase, .unsent); XCTAssertFalse(off.contains(.erase(requestID: "a")), "没送到不能删")
            XCTAssertFalse(s.isRestored, "摆好的还在题的画面里")
            XCTAssertEqual(sent(s.resend()), first); XCTAssertTrue(s.resend().isEmpty, "连点两下只交一次")
        }
    }

    func testKilledAndReopenedKeepsTheAnswer() throws {
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory()).appendingPathComponent("qz-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        for kind in QZKind.allCases {
            var s = live(kind)
            let effects = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a-\(kind)")
            XCTAssertTrue(QZFileOutbox(folder: folder).save(try XCTUnwrap(saved(effects))))

            // 杀掉，重新打开：新的外壳、新的存放对象
            let box = QZFileOutbox(folder: folder), question = QZSamples.short(kind)
            let found = try XCTUnwrap(box.load(scope: "局1", questionID: question.id))
            XCTAssertNil(box.load(scope: "局2", questionID: question.id), "换了一局读不到")
            var again = QZShell(question: question, scope: "局1", saved: found)
            XCTAssertEqual(again.phase, .unsent); XCTAssertTrue(again.isRestored); XCTAssertEqual(again.stage, .live)
            XCTAssertEqual(sent(again.resend()), sent(effects), "同一个编号，同一份答案")

            let end: QZVerdict = .init(kind == .story ? .ended : .right)
            let got = again.receive(.verdict(end), for: "a-\(kind)", now: 9)
            XCTAssertTrue(got.contains(.erase(requestID: "a-\(kind)"))); if QZShell.putsBack(kind) {
                XCTAssertTrue(got.contains(.watchSettle), "选择题自己摆回去了，照样演完"); XCTAssertEqual(again.stage, .live)
                _ = again.handle(.settled, now: 10, id: "")
            }
            XCTAssertEqual(again.stage, .reading, "没有东西可演，直接看回应")
            box.remove(scope: "局1", questionID: question.id, requestID: "别的"); XCTAssertNotNil(box.load(scope: "局1", questionID: question.id), "只删这一次的")
            box.remove(scope: "局1", questionID: question.id, requestID: "a-\(kind)"); XCTAssertNil(box.load(scope: "局1", questionID: question.id))
        }
    }

    func testLateReceiptIsUsedOnce() {
        var s = live(.choice)
        _ = s.handle(.submit(.pick(index: 0, optionID: "o1")), now: 0, id: "a")
        _ = s.receive(.offline, for: "a", now: 1)
        XCTAssertTrue(s.receive(.verdict(.init(.right)), for: "旧的", now: 2).isEmpty, "不是这一次的")
        XCTAssertTrue(s.receive(.verdict(.init(.right)), for: "a", now: 3).contains(.erase(requestID: "a")), "来晚了也认")
        XCTAssertTrue(s.receive(.verdict(.init(.wrong)), for: "a", now: 4).isEmpty, "同一张只认一次")
        XCTAssertTrue(s.receive(.offline, for: "a", now: 4).isEmpty); XCTAssertTrue(s.phase.isOver)
    }

    func testAlreadyPassedOpensOnTheReply() {
        let q = QZSamples.short(.order)
        let s = QZShell(question: q, scope: "局1", passed: .init(.right, reply: "开门"), answer: .order(["s1", "s2", "s3", "s4"]))
        XCTAssertEqual(s.stage, .reading); XCTAssertEqual(s.verdict?.reply, "开门"); XCTAssertEqual(s.answer, .order(["s1", "s2", "s3", "s4"]))
    }

    func testRefusedIsNotAMissAndErases() {
        var s = live(.image)
        _ = s.handle(.submit(.pick(index: 1, optionID: "o2")), now: 0, id: "a")
        let out = s.receive(.refused(retryAt: 6), for: "a", now: 1)
        XCTAssertTrue(out.contains(.erase(requestID: "a"))); XCTAssertEqual(s.phase, .playing); XCTAssertEqual(s.session.misses, 0)
        XCTAssertFalse(s.canTouch(5)); XCTAssertEqual(s.cooling(5), 1); XCTAssertTrue(s.canTouch(6))
    }

    func testMatchStepByStep() {
        var s = live(.match)
        guard case let .match(left, right) = s.question.body else { return XCTFail() }
        for i in left.indices {
            let pair = QZPair(left: left[i].id, right: right[i].id), end = i == left.count - 1
            XCTAssertNotNil(sent(s.handle(.submit(.pairs([pair])), now: Double(i), id: "p\(i)")))
            let out = s.receive(.verdict(.init(end ? .right : .step, reply: end ? "" : "认出来了")), for: "p\(i)", now: Double(i))
            XCTAssertEqual(out.contains(.watchSettle), end)
            if !end { XCTAssertEqual(s.messageText(Double(i)), "认出来了"); XCTAssertNil(sent(s.handle(.submit(.pairs([pair])), now: Double(i), id: "again")), "认下的不能再交") }
        }
        let all = QZPayload.pairs(left.indices.map { QZPair(left: left[$0].id, right: right[$0].id) })
        XCTAssertEqual(s.answer, all, "成品要有全部的对"); XCTAssertEqual(s.answered.confirmed, all)
    }

    func testStoryWithManySteps() throws {
        var s = live(.story)
        let second = QZStoryStep(id: "s2", text: "它点了点头", options: [QZItem(id: "o1", text: "带它回家"), QZItem(id: "o2", text: "送它到门口")])
        let one = s.handle(.submit(.branch(index: 1, optionID: "o2")), now: 0, id: "a"), old = try XCTUnwrap(saved(one))
        _ = s.receive(.verdict(.init(.next(second))), for: "a", now: 1)
        XCTAssertEqual(s.phase, .playing); XCTAssertEqual(s.question.body, .story(second)); XCTAssertEqual(s.stage, .live)
        // 上一段的那份，选项编号正好一样，也不能当成这一段的
        XCTAssertEqual(QZShell.standing(old, question: s.question, scope: "局1"), .delivered)
        XCTAssertFalse(QZShell(question: s.question, scope: "局1", saved: old).isRestored)
        _ = s.handle(.submit(.branch(index: 0, optionID: "o1")), now: 2, id: "b")
        _ = s.receive(.verdict(.init(.ended, reply: "灯又亮了")), for: "b", now: 3)
        _ = s.handle(.settled, now: 4, id: ""); _ = s.proceed()
        let done = try XCTUnwrap(finish(s.landed()))
        XCTAssertEqual(done.path.map(\.stepID), ["s1", "s2"]); XCTAssertEqual(done.path.map(\.option.id), ["o2", "o1"]); XCTAssertTrue(done.firstTry)

        // 下一段就是结局
        var t = live(.story)
        _ = t.handle(.submit(.branch(index: 0, optionID: "o1")), now: 0, id: "a")
        let last = QZStoryStep(id: "s9", text: "完", options: [], terminal: true)
        XCTAssertTrue(t.receive(.verdict(.init(.next(last))), for: "a", now: 1).contains(.watchSettle))
        XCTAssertEqual(t.answered.body, QZSamples.short(.story).body, "成品照交的那一段画")
    }

    func testSavedCopyAlreadyCounted() throws {
        var q = QZSamples.short(.match)
        let pair = QZPair(left: "l1", right: "r1")
        let old = QZSavedRequest(.init(id: "a", questionID: q.id, payload: .pairs([pair])), scope: "局1", stepID: nil)
        XCTAssertEqual(QZShell.standing(old, question: q, scope: "局1"), .waiting)
        q.confirmed = .pairs([pair]); XCTAssertEqual(QZShell.standing(old, question: q, scope: "局1"), .delivered)
        XCTAssertEqual(QZShell.standing(old, question: QZSamples.short(.order), scope: "局1"), .unknown)
        XCTAssertEqual(QZShell.standing(old, question: q, scope: "局2"), .unknown)
    }

    func testHintAsksOnceAndCounts() {
        var s = live(.order)
        XCTAssertEqual(s.handle(.hint, now: 0, id: ""), [.askHint]); XCTAssertTrue(s.handle(.hint, now: 0, id: "").isEmpty, "还没回来，不再问")
        _ = s.hinted("先看灯", now: 1); XCTAssertEqual(s.hints, 1); XCTAssertEqual(s.messageText(1), "先看灯")
        _ = s.handle(.hint, now: 2, id: ""); _ = s.hinted(nil, now: 3); XCTAssertEqual(s.hints, 1); XCTAssertTrue(s.canHint)
    }

    func testLeavingGivesBackTheEdgeAndKeepsEverything() {
        var s = live(.sorting)
        _ = s.handle(.dragging(true), now: 0, id: "")
        XCTAssertEqual(s.left(), [.lockBack(false)]); XCTAssertTrue(s.left().isEmpty); XCTAssertEqual(s.phase, .playing); XCTAssertEqual(s.stage, .live)
    }

    // MARK: 逐项判（合同第 9 节）

    private func finish(_ s: inout QZShell, reply: String = "") {
        guard let f = s.session.final else { return XCTFail("没有要补交的整份") }
        XCTAssertFalse(s.canContinue); _ = s.receive(.verdict(.init(.right, reply: reply)), for: f.id, now: 9)
    }

    func testAllStepsRightSendsTheWholeAnswerBeforeContinue() {
        for kind in QZKind.allCases where kind.isStepwise {
            var s = live(kind)
            _ = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a")
            let out = s.receive(.verdict(.init(.right, seq: 1)), for: "a", now: 1)
            let whole = sent(out); XCTAssertEqual(whole?.payload, s.question.confirmed, "\(kind)"); XCTAssertNil(whole?.seq); XCTAssertEqual(s.finalState, .sending)
            _ = s.handle(.settled, now: 2, id: ""); XCTAssertEqual(s.stage, .reading); XCTAssertTrue(s.proceed().isEmpty, "整份没交成，不能继续")
            _ = s.receive(.offline, for: whole!.id, now: 3); XCTAssertEqual(s.finalState, .unsent); XCTAssertTrue(s.proceed().isEmpty)
            XCTAssertEqual(sent(s.resend()), whole, "同一个编号重交")
            _ = s.receive(.verdict(.init(.right, reply: "灯亮了")), for: whole!.id, now: 4)
            XCTAssertEqual(s.verdict?.reply, "灯亮了"); XCTAssertTrue(s.canContinue); XCTAssertEqual(s.proceed(), [.feel(.tap), .land], "\(kind)")
        }
    }

    func testReopeningPicksUpWhereTheServerIs() {
        let q = QZSamples.short(.match), pair = JSONValue.array([.string("l1"), .string("r1")])
        let half = QZJudge(stop: 1, kind: .match, seq: 1, result: "step", done: .object(["pairs": .array([pair])]))
        var s = QZShell(question: q, scope: "局1", judge: half); s.entered()
        XCTAssertEqual(s.question.confirmed, .pairs([QZPair(left: "l1", right: "r1")])); XCTAssertEqual(sent(s.handle(.submit(.pairs([QZPair(left: "l2", right: "r2")])), now: 0, id: "b"))?.seq, 1)
        // 上次那份服务器已经判过，不再摆成没送到
        let old = QZSavedRequest(.init(id: "a", questionID: q.id, payload: .pairs([QZPair(left: "l2", right: "r1")]), seq: 0), scope: "局1", stepID: nil)
        XCTAssertFalse(QZShell(question: q, scope: "局1", judge: half, saved: old).isRestored)
        // 没判过的摆回去，连同已经认下的
        let new = QZSavedRequest(.init(id: "c", questionID: q.id, payload: .pairs([QZPair(left: "l2", right: "r2")]), seq: 1), scope: "局1", stepID: nil)
        let again = QZShell(question: q, scope: "局1", judge: half, saved: new)
        XCTAssertTrue(again.isRestored); XCTAssertEqual(again.answer, .pairs([QZPair(left: "l1", right: "r1"), QZPair(left: "l2", right: "r2")])); XCTAssertEqual(again.session.pending?.seq, 1)
    }

    func testReopeningAfterSolvedStillSendsTheWhole() {
        let q = QZSamples.short(.order), all = ["s1", "s2", "s3", "s4"]
        let done = QZJudge(stop: 1, kind: .order, seq: 3, result: "solved", done: .object(["order": .array(all.map(JSONValue.string))]))
        var s = QZShell(question: q, scope: "局1", judge: done)
        XCTAssertEqual(s.stage, .reading); XCTAssertEqual(sent(s.opened())?.payload, .order(all)); XCTAssertTrue(s.opened().isEmpty, "只交一次"); finish(&s, reply: "开门"); XCTAssertTrue(s.canContinue); XCTAssertEqual(s.verdict?.reply, "开门")
    }

    func testSortingRoundSurvivesBeingKilled() throws {
        guard case let .sorting(bins, items) = QZSamples.short(.sorting).body else { return XCTFail() }
        let ids = items.map(\.id), round = QZPayload.round(bin: bins[0].id, rows: ids, inside: [ids[0]])
        let saved = QZSavedRequest(.init(id: "a", questionID: QZSamples.short(.sorting).id, payload: round, seq: 0), scope: "局1", stepID: nil)
        let back = try JSONDecoder().decode(QZSavedRequest.self, from: JSONEncoder().encode(saved)); XCTAssertEqual(back.payload, round); XCTAssertEqual(back.seq, 0)
        XCTAssertEqual(QZShell(question: QZSamples.short(.sorting), scope: "局1", saved: back).answer, .placement([ids[0]: bins[0].id]))
    }

    /// 出错的样子演完才说话，每种题长短不一。
    func testWordsWaitForTheMistakeToShow() {
        for (kind, look, wait) in [(QZKind.match, Look.survival, 0.6), (.sorting, .paper, 0.5), (.image, .stardust, 0.85), (.spell, .paper, 0.7), (.spell, .cyber, 1.1), (.order, .cyber, 0.55), (.order, .paper, 1.35)] {
            var s = live(kind); s.look = look
            _ = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a"); _ = s.receive(.verdict(.init(.wrong, reply: "不对")), for: "a", now: 1)
            XCTAssertEqual(s.message?.showAt ?? 0, 1 + wait, accuracy: 1e-9, "\(kind) \(look)")
        }
    }

    private func timed(_ kind: QZKind, _ limit: Double = 10) -> QZShell {
        var q = QZSamples.short(kind); q.limit = limit
        var s = QZShell(question: q, scope: "局1"); s.startClock(0); XCTAssertNil(s.secondsLeft(0), "进场不走表")
        s.entered(); s.startClock(100); return s
    }

    /// 到点收题，不能再答；「继续」要等服务器也关了门才亮，不然回到故事再点开还能接着答。
    func testTimeUpClosesTheQuestionAndHoldsTheButton() {
        for kind in QZKind.allCases {
            var s = timed(kind); let tag = "\(kind)"
            XCTAssertEqual(s.secondsLeft(100.5), 10, tag); s.startClock(105); XCTAssertEqual(s.secondsLeft(105), 5, tag + " 再点开不重算")
            _ = s.handle(.dragging(true), now: 109, id: ""); XCTAssertTrue(s.tick(109.9).isEmpty, tag)
            XCTAssertEqual(s.tick(110), [.announce("时间到"), .lockBack(false)], tag)
            XCTAssertEqual(s.stage, .reading, tag); XCTAssertEqual(s.closing, "时间到", tag); XCTAssertNil(s.secondsLeft(110), tag)
            XCTAssertNil(sent(s.handle(.submit(QZSamples.answer(s.question.body)), now: 111, id: "晚")), tag)
            XCTAssertFalse(s.canContinue, tag); XCTAssertTrue(s.proceed().isEmpty, tag)
            XCTAssertTrue(s.tick(116.9).isEmpty); XCTAssertFalse(s.canContinue, tag); _ = s.tick(117); XCTAssertTrue(s.canContinue, tag)
        }
    }

    /// 赶在点上交出去的先等回执；没送到的到点作废，本机那份也删。
    func testTimeUpWaitsForTheReceipt() {
        let p = QZPayload.pairs([QZPair(left: "l1", right: "r1")])
        var s = timed(.match); _ = s.handle(.submit(p), now: 109, id: "a")
        XCTAssertTrue(s.tick(111).isEmpty); XCTAssertEqual(s.stage, .live)
        _ = s.receive(.verdict(.init(.wrong, seq: 1)), for: "a", now: 112); XCTAssertEqual(s.tick(112), [.announce("时间到")])
        var t = timed(.match); _ = t.handle(.submit(p), now: 108, id: "b"); _ = t.receive(.offline, for: "b", now: 109)
        XCTAssertEqual(t.tick(110), [.erase(requestID: "b"), .announce("时间到")]); XCTAssertTrue(t.resend().isEmpty)
        var u = timed(.choice); _ = u.handle(.submit(QZSamples.answer(u.question.body)), now: 109, id: "c")
        _ = u.receive(.verdict(.init(.right, reply: "对。")), for: "c", now: 111); XCTAssertTrue(u.tick(112).isEmpty); XCTAssertEqual(u.verdict?.outcome, .right)
        var v = live(.match); v.startClock(0); XCTAssertNil(v.secondsLeft(0)); XCTAssertTrue(v.tick(1e9).isEmpty, "不限时")
    }

    func testRefusalsTellTheBoardToLetGo() {
        var s = live(.match); let p = QZPayload.pairs([QZPair(left: "l1", right: "r1")])
        _ = s.handle(.submit(p), now: 0, id: "a"); _ = s.receive(.verdict(.init(.wrong, cooldown: 5, seq: 1)), for: "a", now: 1); XCTAssertEqual(s.refusals, 0)
        XCTAssertNil(sent(s.handle(.submit(p), now: 2, id: "b"))); XCTAssertEqual(s.refusals, 1, "冷却没完")
        _ = s.handle(.submit(p), now: 7, id: "c"); _ = s.receive(.refused(retryAt: 0), for: "c", now: 8); XCTAssertEqual(s.refusals, 2)
    }
}

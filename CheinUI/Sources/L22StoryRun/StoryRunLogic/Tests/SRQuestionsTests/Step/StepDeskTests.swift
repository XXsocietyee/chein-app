import SRCore
import XCTest
@testable import SRQuestions

private func pair(_ l: String, _ r: String) -> QZPayload { .pairs([QZPair(left: l, right: r)]) }

/// 真的外壳（`QZShell`）＋ 中间层 ＋ 假的网络，从打开走到「继续」。
final class StepDeskTests: XCTestCase {
    private struct Plan {
        var kit: String, answer: StepFakeWire.Answer, wrong: QZPayload, right: [QZPayload], final: QZPayload
    }
    private let plans: [Plan] = [
        Plan(kit: "match", answer: .match(["a": "1", "b": "2", "c": "3", "d": "4"]), wrong: pair("a", "2"), right: [pair("a", "1"), pair("b", "2"), pair("c", "3"), pair("d", "4")],
             final: .pairs([QZPair(left: "a", right: "1"), QZPair(left: "b", right: "2"), QZPair(left: "c", right: "3"), QZPair(left: "d", right: "4")])),
        Plan(kit: "sorting", answer: .sorting(["a": "x", "b": "y", "c": "z", "d": "x", "e": "y"]), wrong: .round(bin: "x", rows: ["a", "b", "c", "d", "e"], inside: ["b"]),
             right: [.round(bin: "x", rows: ["a", "b", "c", "d", "e"], inside: ["a", "d"]), .round(bin: "y", rows: ["b", "c", "e"], inside: ["b", "e"])],
             final: .placement(["a": "x", "b": "y", "c": "z", "d": "x", "e": "y"])),
        Plan(kit: "order", answer: .order(["a", "b", "c", "d"]), wrong: .order(["c", "d", "a", "b"]), right: [.order(["a", "b", "c", "d"])], final: .order(["a", "b", "c", "d"])),
        Plan(kit: "spell", answer: .spell("等她来"), wrong: .slots([0: "等", 1: "他", 2: "来"]), right: [.slots([0: "等", 1: "她", 2: "来"])], final: .slots([0: "等", 1: "她", 2: "来"])),
    ]
    private func makeDesk(_ name: String, _ wire: StepFakeWire, isStarted: Bool = false) throws -> QZStepDesk {
        let root = try JSONDecoder().decode(JSONValue.self, from: Data(StepCases.json.utf8))
        return QZStepDesk(kit: try XCTUnwrap(StepText.kit(root, name)), nodeId: "9004", isStarted: isStarted, wire: wire, clock: { 100 })
    }
    private func shell(_ o: QZStepOpening) -> QZShell {
        QZShell(question: o.question, scope: "局", missedBefore: o.missedBefore, passed: o.passed, answer: o.answer, judge: o.judge, entrance: false)
    }
    /// 外壳要发的都发出去，回执再交回去，直到没有要发的。
    private func run(_ effects: [QZShell.Effect], _ s: inout QZShell, _ desk: QZStepDesk) async -> [QZShell.Effect] {
        var queue = effects, all: [QZShell.Effect] = []
        while !queue.isEmpty {
            let one = queue.removeFirst()
            all.append(one)
            if case let .send(request) = one {
                let result = await desk.submit(request)
                queue += s.receive(result, for: request.id, now: 100)
            }
        }
        return all
    }

    func testAllFourKindsFromOpeningToContinue() async throws {
        for plan in plans {
            let wire = StepFakeWire(plan.answer, word: plan.kit == "order" ? "末班船" : nil), desk = try makeDesk(plan.kit, wire)
            var s = shell(await desk.open())
            XCTAssertNil(s.verdict, plan.kit)
            _ = await run(s.handle(.submit(plan.wrong), now: 100, id: "w"), &s, desk)
            guard case let .wrong(v) = s.phase else { XCTFail("\(plan.kit) 该是错：\(s.phase)"); continue }
            XCTAssertEqual(v.reply, "再看看。"); XCTAssertNotNil(v.wrongIDs)
            if plan.kit == "order" { XCTAssertEqual(s.question.peek, QZPeek(text: "末班船", at: ["a": 0, "b": 1, "c": 2, "d": 3])) }
            _ = s.handle(.touched, now: 100, id: "")
            for (i, p) in plan.right.enumerated() { _ = await run(s.handle(.submit(p), now: 100, id: "r\(i)"), &s, desk) }
            guard case .right = s.phase else { XCTFail("\(plan.kit) 该是对：\(s.phase)"); continue }
            let after = s.handle(.settled, now: 100, id: "")
            XCTAssertFalse(after.contains(.star), "\(plan.kit) 错过一步，不是一次答对"); XCTAssertTrue(s.canContinue, plan.kit)
            XCTAssertEqual(s.question.confirmed, plan.final, plan.kit); XCTAssertEqual(s.verdict?.reply, "好。", "整份交上去才有作者的回应")
            if plan.kit == "order", case let .order(_, word) = s.question.body { XCTAssertEqual(word, "末班船") }
            let log = await wire.log, isDone = await desk.run.isDone, tries = await wire.tries
            XCTAssertEqual(log, ["state", "start"] + (0...plan.right.count).map { "check \($0)" } + ["whole"], plan.kit)
            XCTAssertTrue(isDone); XCTAssertEqual(tries, 1)
        }
    }

    func testALostReceiptIsNotJudgedTwice() async throws {
        for plan in plans {
            let wire = StepFakeWire(plan.answer), desk = try makeDesk(plan.kit, wire)
            var s = shell(await desk.open())
            await wire.fail([.lost])
            _ = await run(s.handle(.submit(plan.wrong), now: 100, id: "w"), &s, desk)
            XCTAssertEqual(s.phase, .unsent, plan.kit); XCTAssertEqual(s.session.misses, 0)
            _ = await run(s.resend(), &s, desk)
            let tries = await wire.tries, log = await wire.log
            XCTAssertEqual(s.session.misses, 1); XCTAssertEqual(s.session.seq, 1); XCTAssertEqual(tries, 1); XCTAssertEqual(log, ["state", "start", "check 0", "check 0"])
        }
    }

    func testKilledAfterSolvedStillHandsInTheWhole() async throws {
        for plan in plans {
            let wire = StepFakeWire(plan.answer), first = try makeDesk(plan.kit, wire)
            var s = shell(await first.open())
            for (i, p) in plan.right.enumerated() {
                // 最后一步判对了，整份没送到
                if i == plan.right.count - 1 { await wire.fail([nil, .dropped]) }
                _ = await run(s.handle(.submit(p), now: 100, id: "r\(i)"), &s, first)
            }
            XCTAssertEqual(s.finalState, .unsent, plan.kit); XCTAssertFalse(s.canContinue)
            // 杀掉，再打开
            let second = try makeDesk(plan.kit, wire)
            var t = shell(await second.open())
            XCTAssertEqual(t.stage, .reading); XCTAssertFalse(t.canContinue)
            let sent = await run(t.opened(), &t, second)
            guard case let .save(record)? = sent.first, case let .send(final)? = sent.dropFirst().first else { XCTFail("\(plan.kit) 没补交"); continue }
            XCTAssertEqual(record.requestID, final.id); XCTAssertEqual(record.payload, plan.final)
            XCTAssertEqual(final.payload, plan.final); XCTAssertTrue(t.canContinue, plan.kit); XCTAssertTrue(t.session.firstTry)
            let starts = await wire.log.filter { $0 == "start" }.count
            XCTAssertEqual(starts, 1, "一局一题只开一次")
        }
    }

    func testCooldownAndEnding() async throws {
        let plan = plans[0], wire = StepFakeWire(plan.answer, limit: 1), desk = try makeDesk(plan.kit, wire)
        var s = shell(await desk.open())
        await wire.fail([.code("DR_WAIT")])
        _ = await run(s.handle(.submit(plan.wrong), now: 100, id: "1"), &s, desk)
        XCTAssertEqual(s.session.misses, 0, "等一下不算答错"); XCTAssertEqual(s.session.readyAt, 105)
        _ = await run(s.handle(.submit(plan.wrong), now: 105, id: "2"), &s, desk)
        XCTAssertEqual(s.session.misses, 1)
        let left = await desk.run.judge?.left
        XCTAssertEqual(left, 0)
        _ = s.handle(.touched, now: 105, id: "")
        _ = await run(s.handle(.submit(plan.right[0]), now: 105, id: "3"), &s, desk)
        guard case .ended = s.phase else { return XCTFail("该是结束：\(s.phase)") }
        XCTAssertFalse(s.handle(.settled, now: 106, id: "").contains(.star))
        // 再进来，一打开就是结束
        let again = try makeDesk(plan.kit, wire)
        let o = await again.open()
        XCTAssertEqual(o.passed?.outcome, .ended)
    }

    func testOnlyThreeErrorsFallBackToTheWhole() async throws {
        let plan = plans[2]
        let faults: [(StepFakeWire.Fault, Bool)] = [(.missing, true), (.code("DR_OFF"), true), (.code("DR_BAD_REQUEST"), true), (.code("DR_NOT_YOURS"), false), (.code("DR_CONFLICT"), false), (.dropped, false)]
        for (fault, falls) in faults {
            let wire = StepFakeWire(plan.answer), desk = try makeDesk(plan.kit, wire)
            var s = shell(await desk.open())
            await wire.fail([fault])
            _ = await run(s.handle(.submit(plan.right[0]), now: 100, id: "1"), &s, desk)
            let log = await wire.log, stepwise = await desk.run.isStepwise
            XCTAssertEqual(log.contains("whole"), falls, "\(fault)"); XCTAssertEqual(stepwise, !falls, "\(fault)")
            if falls { _ = s.handle(.settled, now: 100, id: ""); XCTAssertTrue(s.canContinue, "整份对了就完，不再交第二回"); XCTAssertEqual(log.filter { $0 == "whole" }.count, 1) }
            else { XCTAssertFalse(s.phase.isOver); XCTAssertEqual(s.session.misses, 0) }
        }
    }

    func testAForgottenRunIsStartedOnceMore() async throws {
        let plan = plans[3], wire = StepFakeWire(plan.answer), desk = try makeDesk(plan.kit, wire, isStarted: true)
        var s = shell(await desk.open())
        _ = await run(s.handle(.submit(plan.right[0]), now: 100, id: "1"), &s, desk)
        let log = await wire.log
        XCTAssertEqual(log, ["state", "check 0", "start", "check 0", "whole"]); XCTAssertEqual(s.finalState, .none)
    }

    func testStartingOver() async throws {
        let plan = plans[0], wire = StepFakeWire(plan.answer), desk = try makeDesk(plan.kit, wire)
        var s = shell(await desk.open())
        let none = await desk.again()
        XCTAssertNil(none, "还没判过，没有可清的")
        _ = await run(s.handle(.submit(plan.right[0]), now: 100, id: "1"), &s, desk)
        _ = await run(s.handle(.submit(pair("b", "3")), now: 100, id: "2"), &s, desk)
        await wire.fail([.code("DR_WAIT")])
        let held = await desk.again(), cleared = await desk.again()
        XCTAssertEqual(held, .refused(retryAt: 105))
        guard case let .cleared(judge)? = cleared else { return XCTFail("没清掉") }
        XCTAssertEqual(judge.seq, 3)
        s = shell(await desk.open())
        XCTAssertNil(s.question.confirmed); XCTAssertEqual(s.session.seq, 3); XCTAssertFalse(s.session.firstTry, "重新来过也洗不掉")
        for (i, p) in plan.right.enumerated() { _ = await run(s.handle(.submit(p), now: 100, id: "z\(i)"), &s, desk) }
        XCTAssertTrue(s.phase.isOver); XCTAssertEqual(s.finalState, .none)
    }

    func testTheSameRequestTwiceIsSentOnce() async throws {
        let plan = plans[2], wire = StepFakeWire(plan.answer, isStarted: true), desk = try makeDesk(plan.kit, wire, isStarted: true)
        let request = QZSession.Request(id: "1", questionID: "9004", payload: plan.right[0], seq: 0)
        async let one = desk.submit(request)
        async let two = desk.submit(request)
        let (a, b) = await (one, two)
        XCTAssertEqual(a, b)
        let tries = await wire.tries
        XCTAssertEqual(tries, 0)
    }
}

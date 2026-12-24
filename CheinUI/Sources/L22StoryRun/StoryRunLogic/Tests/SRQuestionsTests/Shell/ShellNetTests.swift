import SRCore
import XCTest
@testable import SRQuestions

/// 断网交答案：题留着，答案留着，网好了自己交一次。
final class QuestionShellNetTests: XCTestCase {
    private func sent(_ effects: [QZShell.Effect]) -> [QZSession.Request] { effects.compactMap { if case let .send(r) = $0 { r } else { nil } } }
    /// 交了一份、没送到。
    private func cut(_ kind: QZKind) -> (shell: QZShell, first: QZSession.Request) {
        var s = QZShell(question: QZSamples.short(kind), scope: "局1"); s.entered()
        let first = sent(s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a"))[0]
        _ = s.receive(.offline, for: "a", now: 1)
        return (s, first)
    }

    func testTheQuestionStaysAndCanBeLeft() {
        for kind in QZKind.allCases {
            var (s, first) = cut(kind)
            XCTAssertTrue(s.isUnsent, "\(kind)"); XCTAssertEqual(s.stage, .live, "还是那道题，不换屏"); XCTAssertFalse(s.canTouch(9), "只剩「再交一次」")
            XCTAssertEqual(s.answer, first.payload)
            XCTAssertTrue(s.handle(.submit(first.payload), now: 2, id: "b").allSatisfy { if case .send = $0 { false } else { true } })
            // 按返回收起来，再点开：还是没送到，还是那一份
            XCTAssertTrue(sent(s.left()).isEmpty); XCTAssertTrue(s.isUnsent); XCTAssertEqual(s.session.pending, first)
        }
    }

    func testBackOnlineSendsTheSameOneOnce() {
        for kind in QZKind.allCases {
            var (s, first) = cut(kind)
            XCTAssertEqual(sent(s.netBack()), [first], "\(kind) 原来的编号和答案")
            XCTAssertTrue(s.netBack().isEmpty, "交着的时候又通一次，不多交")
            XCTAssertTrue(s.resend().isEmpty, "玩家同时点了「再交一次」")
            let end: QZVerdict = .init(kind == .story ? .ended : .right)
            XCTAssertTrue(sent(s.receive(.verdict(end), for: "a", now: 3)).allSatisfy { $0.id != "a" }); XCTAssertTrue(sent(s.netBack()).allSatisfy { $0.id != "a" }, "收到以后网再怎么跳都不交")
        }
    }

    func testTapFirstThenBackOnlineSendsOnce() {
        for kind in QZKind.allCases {
            var (s, first) = cut(kind)
            XCTAssertEqual(sent(s.resend()), [first]); XCTAssertTrue(s.netBack().isEmpty)
            // 点的那一份断了，正好这当中网通了：再替他交一次，只一次
            XCTAssertEqual(sent(s.receive(.offline, for: "a", now: 2)), [first]); XCTAssertEqual(s.phase, .sending)
            XCTAssertTrue(sent(s.receive(.offline, for: "a", now: 3)).isEmpty); XCTAssertTrue(s.isUnsent)
        }
    }

    /// 断、通、断、通来回跳：每通一回最多交一次，编号从头到尾一个。
    func testFlappingSendsOncePerReturn() {
        for kind in QZKind.allCases {
            var (s, first) = cut(kind), all: [QZSession.Request] = []
            for i in 0..<4 { all += sent(s.netBack()); all += sent(s.receive(.offline, for: "a", now: Double(i))) }
            XCTAssertEqual(all, Array(repeating: first, count: 4), "\(kind)"); XCTAssertTrue(s.isUnsent)
        }
    }

    func testNothingToSendStaysQuiet() {
        for kind in QZKind.allCases {
            var s = QZShell(question: QZSamples.short(kind), scope: "局1")
            XCTAssertTrue(s.netBack().isEmpty); s.entered(); XCTAssertTrue(s.netBack().isEmpty); XCTAssertEqual(s.phase, .playing)
        }
    }

    /// 逐项全对以后补交的整份也一样。
    func testTheWholeAnswerGoesOutToo() throws {
        for kind in QZKind.allCases where kind.isStepwise {
            var s = QZShell(question: QZSamples.short(kind), scope: "局1"); s.entered()
            _ = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a")
            let whole = try XCTUnwrap(sent(s.receive(.verdict(.init(.right, seq: 1)), for: "a", now: 1)).first)
            _ = s.receive(.offline, for: whole.id, now: 2); XCTAssertTrue(s.isUnsent)
            XCTAssertEqual(sent(s.netBack()), [whole], "\(kind)"); XCTAssertTrue(s.netBack().isEmpty); XCTAssertTrue(s.resend().isEmpty)
        }
    }
}

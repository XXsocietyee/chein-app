import SRCore
import XCTest
@testable import SRQuestions

/// 查出来的毛病，一条一个复现。写的都是「该是什么样」，所以修好以前这里会红，修好就绿。
final class AcceptStateGapTests: XCTestCase {
    /// 毛病一：错过、又做对一步，再杀掉重进，`firstTry` 又成了 true，多给一颗星。
    /// QuestionSession.swift 的 restore 只看最后一次是不是 wrong；小程序 machine.js 的 slips() 拿 seq 减认下的步数。
    func testAMissBeforeBeingKilledStillCounts() {
        let done: [(QZKind, String, JSONValue)] = [
            (.match, "step", .object(["pairs": .array([.array([.string("l1"), .string("r1")])])])), (.order, "solved", .object(["order": .array(["s1", "s2", "s3", "s4"].map(JSONValue.string))])),
            (.spell, "solved", .object(["text": .string("振威将军第")])), (.sorting, "solved", .object(["placement": .object(["i1": .string("b1"), "i2": .string("b2"), "i3": .string("b1"), "i4": .string("b2")]), "cats": .object(["b1": .number(1)])])),
        ]
        for (kind, result, value) in done {
            for (seq, isFirst) in [(1, true), (2, false)] {
                var s = QZSession(question: QZSamples.short(kind)); s.restore(QZJudge(stop: 1, kind: kind, seq: seq, result: result, done: value))
                XCTAssertEqual(s.firstTry, isFirst, "\(kind) 判了 \(seq) 次，认下 1 步")
            }
        }
    }
    /// 毛病二：这题结束了、没做对（次数用完：finished 而没 passed，`QZKit.verdict` 给 `.ended`；普通主题的 DR_ENDED 也打算给 `.ended`）。
    /// 外壳给了星，选图、句号演成对了，别的五种一直绷着。
    func testRunningOutOfTriesIsNotAWin() {
        for (name, kind, look, make) in AcceptStateDeskTests.all where kind != .story {
            var h = AcceptHost(name, QZSamples.short(kind), QZContext(look: look, top: look == .stardust ? 122 : 150), make)
            h.act(right: false); h.answer(.verdict(QZVerdict(.ended, reply: "他早走了。"))); h.wait(7)
            XCTAssertEqual(h.times(.feel(.right)), 0, name + "：没做对却演成对了"); XCTAssertFalse(h.effects.contains(.star), name + "：没做对却得了星")
            XCTAssertFalse(h.effects.contains(.petRight(first: true)), name + "：宠物当成一次答对"); XCTAssertFalse(h.rig.isWaiting, name + "：回执到了还绷着"); XCTAssertEqual(h.times(.settled), 1, name + "：没报收尾，要等外壳 8 秒兜底")
        }
    }
    /// 毛病三：`.next` 发给不是剧情的题，题面会被换成剧情题。
    func testNextOnlyBelongsToStories() {
        var s = QZSession(question: QZSamples.short(.choice)); s.entered(); _ = s.submit(.pick(index: 0, optionID: "o1"), now: 0, id: "a")
        s.receive(QZVerdict(.next(QZStoryStep(id: "s2", text: "", options: []))), for: "a", now: 0); XCTAssertEqual(s.question.body.kind, .choice)
    }
}

import SRCore
import XCTest
@testable import SRQuestions

/// 以前查出来的三个毛病，都修好了（A5-11、A5-12，各题的收尾 A5-13～A5-16）。留着看它们别再回来，红了就是又坏了。
final class AcceptStateGapTests: XCTestCase {
    /// 错过、又做对一步，再杀掉重进，还算错过，不多给星。`QZJudge.slips` 拿 seq 减认下的步数，和小程序 machine.js 的 slips() 一样。
    func testAMissBeforeBeingKilledStillCounts() {
        let done: [(QZKind, String, JSONValue)] = [
            (.match, "step", .object(["pairs": .array([.array([.string("l1"), .string("r1")])])])), (.order, "solved", .object(["order": .array(["s1", "s2", "s3", "s4"].map(JSONValue.string))])),
            (.spell, "solved", .object(["text": .string("振威将军第")])), (.sorting, "solved", .object(["placement": .object(["i1": .string("b1"), "i2": .string("b2"), "i3": .string("b1"), "i4": .string("b2")]), "cats": .object(["b1": .number(1)])])),
        ]
        for (kind, result, value) in done {
            for (seq, isFirst) in [(1, true), (2, false)] {
                var s = QZSession(question: QZSamples.short(kind)); s.restore(QZJudge(stop: 1, kind: kind, seq: seq, result: result, done: value))
                XCTAssertEqual(s.firstTry, isFirst, "\(kind) 判了 \(seq) 次，认下 1 步"); XCTAssertEqual(s.missedBefore, !isFirst, "\(kind)")
            }
        }
    }
    /// 这题结束了、没做对（次数用完：finished 而没 passed，`QZKit.verdict` 给 `.ended`；普通主题的 DR_ENDED 也给 `.ended`）：
    /// 不发星、宠物不来，画面照答错演完再报收尾，回应照样写出来。
    func testRunningOutOfTriesIsNotAWin() {
        for (name, kind, look, make) in AcceptStateDeskTests.all where kind != .story {
            var h = AcceptHost(name, QZSamples.short(kind), QZContext(look: look, top: look == .stardust ? 122 : 150), make)
            h.act(right: false); h.answer(.verdict(QZVerdict(.ended, reply: "他早走了。"))); h.wait(7)
            XCTAssertEqual(h.times(.feel(.right)), 0, name + "：没做对却演成对了"); XCTAssertFalse(h.effects.contains(.star), name + "：没做对却得了星")
            XCTAssertFalse(h.effects.contains(.petRight(first: true)) || h.effects.contains(.petRight(first: false)), name + "：没做对，宠物却来夸"); XCTAssertTrue(h.shell.isLost, name); XCTAssertEqual(h.shell.closing, "他早走了。", name); XCTAssertFalse(h.rig.isWaiting, name + "：回执到了还绷着"); XCTAssertEqual(h.times(.settled), 1, name + "：没报收尾，要等外壳 8 秒兜底")
        }
    }
    /// `.next` 发给不是剧情的题：题面不动，放开让玩家再交。
    func testNextOnlyBelongsToStories() {
        var s = QZSession(question: QZSamples.short(.choice)); s.entered(); _ = s.submit(.pick(index: 0, optionID: "o1"), now: 0, id: "a")
        s.receive(QZVerdict(.next(QZStoryStep(id: "s2", text: "", options: []))), for: "a", now: 0); XCTAssertEqual(s.question.body.kind, .choice); XCTAssertEqual(s.phase, .playing)
    }
}

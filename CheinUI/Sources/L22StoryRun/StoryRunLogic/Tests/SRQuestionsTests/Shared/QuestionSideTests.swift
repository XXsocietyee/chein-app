import SRCore
import SRSamples
import XCTest
@testable import SRQuestions

final class QuestionSideTests: XCTestCase {
    func testSideStoryFromTheServerToTheEnd() throws {
        var side = try XCTUnwrap(Samples.run("路上险胜").side)
        let q = try XCTUnwrap(QZQuestion(side: XCTUnwrap(side.question), id: "side"))
        guard case let .story(step) = q.body else { return XCTFail("不是剧情选择") }
        XCTAssertEqual(step.id, "s1"); XCTAssertEqual(step.options.map(\.id), ["a", "b"]); XCTAssertFalse(step.text.isEmpty); XCTAssertFalse(step.terminal)
        XCTAssertEqual(QZVerdict(side: side, kind: .story).outcome, .next(step), "没走完就是下一步，不算错")
        XCTAssertEqual(QZVerdict(side: side, kind: .choice).outcome, .wrong)
        side.done = true; side.reply = "它坐得端端正正。"
        XCTAssertEqual(QZVerdict(side: side, kind: .story), QZVerdict(.ended, reply: "它坐得端端正正。"))
        XCTAssertEqual(QZVerdict(side: side, kind: .match).outcome, .right)
    }

    func testOtherKindsAreLeftToTheHost() {
        XCTAssertNil(QZQuestion(side: SideQuestion(kind: .match, kit: "match", config: .object([:])), id: "side"))
        XCTAssertNil(QZQuestion(side: SideQuestion(kind: .story, kit: "branch", config: .object(["steps": .array([])])), id: "side"))
    }

    func testPayloads() {
        XCTAssertEqual(QZPayload.branch(index: 1, optionID: "b").side, .object(["optionId": .string("b")]))
        XCTAssertEqual(QZPayload.slots([2: "将"]).side, .object(["slots": .object(["2": .string("将")])]))
        XCTAssertEqual(QZPayload.pairs([QZPair(left: "l1", right: "r2")]).side, .object(["pairs": .array([.array([.string("l1"), .string("r2")])])]))
    }

    func testJudgeKeepsEverything() {
        let j = QZJudge(RunJudge(stop: 4, kind: .match, seq: 2, result: .wrong, bad: [.string("l1")], done: .object([:])))
        XCTAssertEqual([j.stop, j.seq], [4, 2]); XCTAssertEqual(j.kind, .match); XCTAssertEqual(j.result, "wrong"); XCTAssertEqual(j.bad, [.string("l1")])
    }
}

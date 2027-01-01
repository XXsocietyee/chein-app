import SRCore
import XCTest
@testable import SRQuestions

/// 杀掉重进：本机那份和服务器的 `run.judge` 谁说了算。流程里别的都在 AcceptStateDeskTests。
final class AcceptStateSessionTests: XCTestCase {
    private let answers: [(QZKind, QZPayload)] = [
        (.choice, .pick(index: 0, optionID: "o1")), (.image, .pick(index: 2, optionID: "o3")), (.spell, .slots([2: "奖"])), (.order, .order(["s2", "s1", "s3", "s4"])),
        (.match, .pairs([QZPair(left: "l1", right: "r2")])), (.sorting, .round(bin: "b1", rows: ["i1", "i2", "i3", "i4"], inside: ["i2"])), (.story, .branch(index: 1, optionID: "o2")),
    ]
    private func shell(_ kind: QZKind, _ saved: QZSavedRequest? = nil, judge: QZJudge? = nil, scope: String = "局") -> QZShell { QZShell(question: QZSamples.short(kind), scope: scope, judge: judge, saved: saved, entrance: false) }
    private func save(_ kind: QZKind, _ payload: QZPayload) throws -> QZSavedRequest {
        var s = shell(kind)
        for case let .save(v) in s.handle(.submit(payload), now: 0, id: "a") { return try JSONDecoder().decode(QZSavedRequest.self, from: JSONEncoder().encode(v)) }
        throw CocoaError(.fileNoSuchFile)
    }
    private func judge(_ kind: QZKind, _ seq: Int, _ result: String, _ done: [String: JSONValue], bad: [JSONValue] = []) -> QZJudge { QZJudge(stop: 1, kind: kind, seq: seq, result: result, bad: bad, done: .object(done)) }

    func testEveryKindComesBackAfterBeingKilled() throws {
        for (kind, payload) in answers {
            let saved = try save(kind, payload); XCTAssertEqual(saved.payload, payload, "\(kind) 存了再读变了")
            var s = shell(kind, saved); XCTAssertEqual(s.phase, .unsent, "\(kind)"); XCTAssertTrue(s.isRestored); XCTAssertEqual(s.session.pending?.id, "a"); XCTAssertEqual(s.session.pending?.payload, payload)
            guard case let .send(r)? = s.resend().first else { XCTFail("\(kind)"); continue }
            XCTAssertEqual(r.id, "a"); XCTAssertEqual(r.seq, kind.isStepwise ? 0 : nil); XCTAssertNotEqual(shell(kind, saved, scope: "别的局").phase, .unsent, "\(kind) 摆出了别的局的")
        }
    }
    func testTheServerAlreadyJudgedIt() throws {
        for (kind, payload) in answers where kind.isStepwise {
            let s = shell(kind, try save(kind, payload), judge: judge(kind, 1, "wrong", [:], bad: [.string("x")]))
            XCTAssertEqual(s.phase, .playing, "\(kind) 判过的又摆成没送到"); XCTAssertEqual(s.session.seq, 1); XCTAssertFalse(s.session.firstTry)
        }
        let two = QZQuestion(id: QZSamples.short(.story).id, title: "", body: .story(QZStoryStep(id: "s2", text: "第二段", options: [QZItem(id: "o1", text: "走"), QZItem(id: "o2", text: "停")])))
        XCTAssertEqual(QZShell.standing(try save(.story, answers[6].1), question: two, scope: "局"), .delivered, "已经走到下一段，这份就是收到了")
    }
    func testTheWholeAnswerIsSentAgainOnOpening() {
        var s = shell(.order, judge: judge(.order, 1, "solved", ["order": .array(["s1", "s2", "s3", "s4"].map(JSONValue.string))]))
        XCTAssertEqual(s.stage, .reading); XCTAssertFalse(s.canContinue)
        let effects = s.opened()
        guard case let .save(record)? = effects.first, case let .send(f)? = effects.last else { return XCTFail("打开没补交") }
        XCTAssertEqual(record.requestID, f.id); XCTAssertEqual(record.payload, f.payload)
        XCTAssertEqual(f.payload, .order(["s1", "s2", "s3", "s4"])); XCTAssertNil(f.seq)
        _ = s.receive(.offline, for: f.id, now: 0); XCTAssertEqual(s.finalState, .unsent); let retry = s.resend()
        XCTAssertEqual(retry.first, .save(record))
        guard case let .send(g)? = retry.dropFirst().first else { return XCTFail() }
        XCTAssertEqual(g, f); _ = s.receive(.verdict(QZVerdict(.right, reply: "好。")), for: f.id, now: 0); XCTAssertTrue(s.canContinue); XCTAssertEqual(s.verdict?.reply, "好。")
    }
}

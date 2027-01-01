import XCTest
import SRSamples
@testable import SRCore

final class A4RequestTests: XCTestCase {
    func testDecisionScope() throws {
        var run = Samples.run("走故事")
        var roll = DieResult(kind: .mid, n: 6, need: 10, total: 8, ok: false, canReroll: true, final: false)
        roll.rerolls = 2
        roll.nudges = 1
        roll.canNudge = true
        run.mid = roll
        run.phase = .ask
        let scope = RunScope(topicId: "1")
        for (act, name, values): (RunAct, String, [String: String]) in [
            (.reroll(.mid, seq: 2), "reroll", ["seq": "2"]),
            (.nudge(.mid, seq: 1, rerolls: 2), "nudge", ["seq": "1", "rerolls": "2"]),
            (.accept(.mid, rerolls: 2), "accept", ["rerolls": "2"])
        ] {
            XCTAssertTrue(RunRules.allows(act, in: run))
            let request = RunRequest.send(act, scope)
            XCTAssertEqual(request.path, "/api/play/check/run/" + name)
            XCTAssertEqual(request.form, values.merging(["at": "mid", "topicId": "1"]) { a, _ in a })
            XCTAssertEqual(request, RunRequest.send(act, scope))
        }
        XCTAssertFalse(RunRules.allows(.nudge(.mid, seq: 0, rerolls: 2), in: run))
        XCTAssertFalse(RunRules.allows(.accept(.mid, rerolls: 1), in: run))
        XCTAssertFalse(RunRules.allows(.reroll(.mid, seq: 1), in: run))
        run.mid?.canReroll = false
        XCTAssertTrue(RunRules.allows(.accept(.mid, rerolls: 2), in: run))
        XCTAssertTrue(RunRules.allows(.nudge(.mid, seq: 1, rerolls: 2), in: run))
        XCTAssertEqual(RunRequest.send(.heal(what: "sta", seq: 3, ball: 1), scope).form,
                       ["what": "sta", "seq": "3", "ball": "1", "topicId": "1"])
        XCTAssertEqual(try JSONDecoder().decode(RunState.self, from: JSONEncoder().encode(run)), run)
    }
}

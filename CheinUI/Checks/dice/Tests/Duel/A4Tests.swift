import XCTest
import SRCore
@testable import L22StoryRun

final class A4Tests: XCTestCase {
    struct Vectors: Decodable {
        var deals, verdicts: [[Int]]
        var heals: [[String]]
        var lines: [String]
        var motion: [Double]
    }

    func testMiniProgram() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../ref/a4.json")
        let js = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: file))
        for (i, expected) in js.deals.enumerated() {
            let deal = SRDeal.initial(points: RunRules.base(i + 1))
            XCTAssertEqual([deal.hp, deal.stamina, deal.luck], expected)
        }
        for v in js.verdicts {
            let r = RunRules.judge(n: v[0], need: 16, plus: 3, luck: v[1])
            XCTAssertEqual([r.total, r.ok ? 1 : 0, r.crit ? 1 : 0, r.lucky ? 1 : 0], Array(v.dropFirst(2)))
        }
        for (i, expected) in js.heals.enumerated() {
            let j = try XCTUnwrap(SRBallJob(hp: true, sta: true, preferStamina: i % 2 == 1,
                                             healsHP: 2, healsSta: 3, waitSeconds: i < 2 ? 12 : nil))
            XCTAssertEqual([j.what, String(j.seq), String(Int(j.wait * 1000))], expected)
        }
        let lines = [false, true, true, true].enumerated().map { i, won in
            SRDuelMemory.line(written: "", won: won, answers: i < 2 ? [] : [.init(title: "最后一件失物", misses: i == 2 ? 2 : 0)])
        }
        XCTAssertEqual(lines, js.lines)
        var ball = SRBall(width: 360, height: 480)
        ball.tap()
        ball.advance(0.08)
        for (a,b) in zip([ball.x,ball.y,ball.vx,ball.vy], js.motion) { XCTAssertEqual(a, b, accuracy: 0.000001) }
    }

    func testNoSpoilersOrFalseFirstTry() {
        let a = SRDuelMemory.Answer(title: "最后一件失物", misses: nil)
        var skipped = a, other = a, revealed = a, story = a
        skipped.skipped = true; skipped.misses = 4
        other.teammate = true; other.misses = 3
        revealed.revealed = true; revealed.clean = true
        story.story = true; story.clean = true
        XCTAssertEqual(SRDuelMemory.line(written: "", won: nil, answers: [a, skipped, other, revealed, story]), "")
        XCTAssertEqual(SRDuelMemory.line(written: "  {pet}  ", won: false, answers: []), "{pet}")
    }

    private func receipt(_ count: Int, sta: Int = 1) -> DGReceipt {
        var d = DGReceipt(natural: 10, total: 14, passed: false, lucky: false, critical: false,
                          rerolled: count > 0, after: .init(hp: 1, stamina: sta, luck: 2),
                          canReroll: sta > 0, settled: false)
        d.rerolls = count; d.nudges = 0; d.canNudge = true
        return d
    }

    private func resume(_ d: DGReceipt, kind: DGRollKind = .mid) -> SRDuelMachine {
        var m = SRDuelMachine(input: .init(pet: .peng, kind: kind, need: 16, bonuses: [], stats: d.after,
                                          clue: "", lines: .make(kind: kind, pet: .peng, need: 16), reduced: true))
        _ = m.send(.stateFetched(d)); _ = m.send(.ready)
        return m
    }

    func testMultipleRerollsAndStaleReplies() {
        for kind in [DGRollKind.mid, .end] {
            var m = resume(receipt(0), kind: kind)
            for n in 1...3 {
                XCTAssertEqual(m.send(.reroll), [.prepareReroll])
                XCTAssertEqual(m.send(.reroll), [])
                _ = m.send(.ready)
                XCTAssertEqual(m.send(.release(vx: 0, vy: 0)), [.toss(vx: 0, vy: 0), .requestReroll])
                XCTAssertTrue(m.send(.release(vx: 0, vy: 0)).isEmpty)
                XCTAssertEqual(m.send(.receipt(receipt(n - 1))), [.refetchState])
                let next = receipt(n, sta: n == 3 ? 0 : 1)
                XCTAssertEqual(m.send(.stateFetched(next)), [.settle(next)])
                _ = m.send(.landed); _ = m.send(.bonusesDone)
                XCTAssertEqual(m.send(.verdictDone), [.ask(luck: 2)])
            }
            XCTAssertEqual(m.receipt?.needsBall, true)
            XCTAssertTrue(m.send(.reroll).isEmpty)
            XCTAssertEqual(m.send(.accept), [.acceptResult])
            XCTAssertTrue(m.send(.addPoint).isEmpty)
            var final = receipt(3, sta: 0); final.settled = true
            XCTAssertEqual(m.send(.receipt(final)), [.finish(final)])
        }
    }

    func testPointWaitsForServerEvenWhenExhausted() {
        var d = receipt(0, sta: 0)
        var m = resume(d)
        XCTAssertEqual(m.send(.addPoint), [.requestPoint])
        XCTAssertTrue(m.send(.addPoint).isEmpty)
        XCTAssertEqual(m.send(.networkFailed), [.refetchState])
        d.total = 15; d.nudges = 1; d.after.luck = 1
        XCTAssertEqual(m.send(.stateFetched(d)), [.ask(luck: 1)])
        XCTAssertEqual(m.receipt, d)
        XCTAssertEqual(m.send(.addPoint), [.requestPoint])
        d.total = 16; d.nudges = 2; d.after.luck = 0; d.passed = true; d.settled = true
        XCTAssertEqual(m.send(.receipt(d)), [.judge(d)])
        XCTAssertEqual(m.send(.verdictDone), [.finish(d)])
    }

    func testBallResumeAndCombinedReceipt() throws {
        let job = try XCTUnwrap(SRBallJob(hp: true, sta: true, preferStamina: false, healsHP: 2, healsSta: 3,
                                          waitSeconds: nil, session: "sample"))
        XCTAssertEqual(job.resumeKey, "story.ball.sample:all:5")
        XCTAssertFalse(job.healed(hp: false, sta: false, healsHP: 3, healsSta: 3))
        XCTAssertTrue(job.healed(hp: false, sta: true, healsHP: 3, healsSta: 3))
        XCTAssertEqual(SRBall(width: 360, height: 480, left: 17).left, 17)
        for n in [-1, 0, 61] { XCTAssertEqual(SRBall(width: 360, height: 480, left: n).left, 60) }
    }

    func testBallAndDock() throws {
        var ball = SRBall(width: 360, height: 480)
        for _ in 0..<600 { ball.advance(0.016) }
        XCTAssertEqual(ball.left, 60)
        for _ in 0..<2000 { ball.tap(); ball.advance(0.016) }
        XCTAssertEqual(ball.left, 0)
        XCTAssertNil(SRPetDock(width: 320, screen: 568, textBottom: 460, buttonTop: 495))
        let dock = try XCTUnwrap(SRPetDock(width: 320, screen: 568, textBottom: 388, buttonTop: 495))
        XCTAssertGreaterThan(568 - dock.bottom - dock.height, 388)
        XCTAssertLessThan(568 - dock.bottom, 495)
        var corner = SRPetModeCorner(now: 0)
        XCTAssertEqual(corner.tick(now: 22, stop: 1, metersLeft: nil, metersTotal: nil, isTucked: false, isQuiet: false)?.clip, .sleep)
        XCTAssertEqual(corner.touched(now: 23), .wake)
        XCTAssertNil(corner.touched(now: 24))
    }
}

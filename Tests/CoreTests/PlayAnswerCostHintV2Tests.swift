import XCTest
@testable import QuestifyCore

/// r17 L09 (#9 cost of answering, #10 hint ladder v2): every number and sentence is a server fact.
@MainActor final class PlayAnswerCostHintV2Tests: XCTestCase {
    private func wire(_ json: String) -> PlayWireValue { try! JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) }
    private let identity = PlayHelpIdentity(owner: "owner", runID: 9, nodeID: 3)!

    func testAnswerCostReadsServerFactsAndLine() {
        let cost = PlayAnswerCost(wire(#"{"scoreIfCorrect":85,"nextWrongCost":15,"wrongCount":1,"retryAfterSec":2,"maxTries":3,"triesLeft":2,"line":"答对 +85 · 再错 −15 · 还剩 2 次"}"#))
        XCTAssertEqual(cost?.scoreIfCorrect, 85)
        XCTAssertEqual(cost?.retryAfterSec, 2)
        XCTAssertEqual(cost?.triesLeft, 2)
        XCTAssertEqual(cost?.line, "答对 +85 · 再错 −15 · 还剩 2 次")
        XCTAssertEqual(cost?.triesExhausted, false)
        XCTAssertNil(PlayAnswerCost(wire(#"{"scoreIfCorrect":85}"#)), "missing next cost is unknown, not 0")
        XCTAssertEqual(PlayAnswerCost(wire(#"{"scoreIfCorrect":40,"nextWrongCost":0,"triesLeft":0}"#))?.triesExhausted, true)
    }

    func testCooldownAndTriesExhaustedRefusals() {
        let cooldown = PlayCommandRefusal(envelope: wire(#"{"code":500,"msg":"请 2 秒后再试","errorCode":"ANSWER_COOLDOWN","retryAfterSec":2,"retryable":true,"intentNotExecuted":true,"data":{"scoreIfCorrect":85,"nextWrongCost":15,"wrongCount":1,"retryAfterSec":2}}"#))
        XCTAssertEqual(cooldown?.answerRefusal, .cooldown(retryAfterSec: 2))
        XCTAssertEqual(cooldown?.answerCost?.wrongCount, 1)
        let out = PlayCommandRefusal(envelope: wire(#"{"code":500,"msg":"机会用完了","errorCode":"ANSWER_TRIES_EXHAUSTED","intentNotExecuted":true,"data":{"scoreIfCorrect":70,"nextWrongCost":15,"wrongCount":2,"maxTries":2,"triesLeft":0,"triesExhausted":true,"canReveal":true}}"#))
        XCTAssertEqual(out?.answerRefusal, .triesExhausted)
        XCTAssertEqual(out?.answerCost?.triesExhausted, true)
        let wrong = PlayCommandRefusal(envelope: wire(#"{"code":500,"msg":"答案不正确","data":{"answerWrong":true,"scoreIfCorrect":85,"nextWrongCost":15,"wrongCount":1,"retryAfterSec":2}}"#))
        XCTAssertNil(wrong?.answerRefusal)
        XCTAssertEqual(wrong?.answerCost?.retryAfterSec, 2)
        XCTAssertNil(PlayCommandRefusal(envelope: wire(#"{"code":500,"msg":"x"}"#))?.answerCost)
    }

    func testLadderV2RowsCarryServerTagLockAndArrivalFree() {
        let raw = #"{"runId":9,"nodeId":3,"enabled":true,"layers":[{"level":1,"type":"TEXT","usable":true,"unlocked":true,"free":true,"costPoints":0,"tag":"去哪看 · 地点"},{"level":2,"type":"TEXT","usable":true,"unlocked":false,"free":true,"costPoints":0,"freeReason":"ARRIVAL","tag":"怎么做 · 操作"},{"level":4,"type":"ANSWER","usable":true,"unlocked":false,"free":false,"costPoints":30,"locked":true,"unlockInSec":60,"lockText":"先试一次或 60 秒后","tag":"答案 · 动机"}],"hintReady":{"wrong":2,"idleSec":90,"wrongCount":0,"sinceArrivalSec":30,"ready":false,"autoOpen":false},"direction":{"available":true,"free":true}}"#
        let projection = PlayHelpProjection.project(wire(raw), identity: identity)
        XCTAssertEqual(projection.rows.map(\.state), [.review, .free, .gated])
        XCTAssertEqual(projection.rows[0].tag, "去哪看 · 地点")
        XCTAssertTrue(projection.rows[1].arrivalFree)
        XCTAssertTrue(projection.rows[2].isAnswer)
        XCTAssertEqual(projection.ready?.secondsUntilIdleReady, 60)
        XCTAssertEqual(projection.ready?.readyAfter(wrongCount: 1), false)
        XCTAssertEqual(projection.ready?.readyAfter(wrongCount: 2), true)
        XCTAssertTrue(projection.directionAvailable)
        let locked = PlayHelpProjection.project(wire(#"{"enabled":true,"layers":[{"level":1,"type":"ANSWER","usable":true,"unlocked":false,"locked":true,"lockText":"先试一次","costPoints":0}]}"#))
        XCTAssertEqual(locked.rows.first?.state, .locked)
        XCTAssertEqual(locked.rows.first?.lockText, "先试一次")
        XCTAssertEqual(locked.rows.first?.tappable, false)
    }

    func testOlderLadderHasNoV2Fields() {
        let projection = PlayHelpProjection.project(wire(#"{"enabled":true,"layers":[{"level":1,"type":"TEXT","usable":true,"unlocked":false,"free":false,"costPoints":5}]}"#))
        XCTAssertNil(projection.rows.first?.tag)
        XCTAssertEqual(projection.rows.first?.arrivalFree, false)
        XCTAssertNil(projection.ready)
        XCTAssertFalse(projection.directionAvailable)
    }

    func testWrongDeductionReceiptLineOnlyWhenSent() {
        let lines = PlayHelpReceiptLine.lines(wire(#"{"scoreState":"SCORED","baseScore":100,"helpDeduction":30,"wrongDeduction":30,"wrongCount":2,"netScore":40,"levels":[]}"#))
        XCTAssertTrue(lines?.contains(.wrongDeduction(30)) == true)
        let plain = PlayHelpReceiptLine.lines(wire(#"{"scoreState":"SCORED","baseScore":100,"netScore":100,"levels":[]}"#))
        XCTAssertFalse(plain?.contains(where: { if case .wrongDeduction = $0 { return true }; return false }) == true)
    }

    func testAnswerLevelUsesConfirmedRouteAndPulseNeverOpens() async {
        var plain = 0, confirmed = 0
        let view = #"{"runId":9,"nodeId":3,"enabled":true,"layers":[{"level":1,"type":"ANSWER","usable":true,"unlocked":false,"free":false,"costPoints":30}],"hintReady":{"wrong":2,"idleSec":90,"ready":false}}"#
        let reply = PlayHelpReply.ok(wire(#"{"level":1,"type":"ANSWER","content":"甲"}"#))
        let client = PlayHelpClient(identity: identity,
            view: { .ok(self.wire(view)) },
            use: { _, _ in plain += 1; return reply },
            skip: { _ in .unknown }, receipt: { .unknown },
            useConfirmed: { _, _ in confirmed += 1; return reply })
        let model = PlayHelpLadderModel(client: client, store: PlayHelpMemoryRequestStore(), makeRequestID: { "h1" })
        await model.load()
        XCTAssertFalse(model.pulse)
        model.noteWrong(2)
        XCTAssertTrue(model.pulse)
        XCTAssertTrue(model.row(1)?.needsConfirmation == true)
        XCTAssertEqual(model.row(1)?.confirmMessage, .answerCost(30), "a paid answer names its price before charging")
        await model.use(1)
        XCTAssertEqual(confirmed, 1)
        XCTAssertEqual(plain, 0)
        model.clearPulse()
        XCTAssertFalse(model.pulse)
    }

    func testConfirmMessageAlwaysNamesThePriceBeforeCharging() async {
        let view = #"{"runId":9,"nodeId":3,"enabled":true,"layers":[{"level":1,"type":"TEXT","usable":true,"unlocked":false,"free":true,"costPoints":0},{"level":2,"type":"TEXT","usable":true,"unlocked":true,"free":false,"costPoints":10},{"level":3,"type":"ANSWER","usable":true,"unlocked":false,"free":true,"costPoints":0}]}"#
        let paid = #"{"runId":9,"nodeId":3,"enabled":true,"layers":[{"level":1,"type":"TEXT","usable":true,"unlocked":false,"free":false,"costPoints":10}]}"#
        var plain = 0
        func model(_ body: String) -> PlayHelpLadderModel {
            let client = PlayHelpClient(identity: identity,
                view: { .ok(self.wire(body)) },
                use: { _, _ in plain += 1; return .unknown },
                skip: { _ in .unknown }, receipt: { .unknown },
                useConfirmed: { _, _ in .unknown })
            return PlayHelpLadderModel(client: client, store: PlayHelpMemoryRequestStore(), makeRequestID: { "h2" })
        }
        let free = model(view)
        await free.load()
        XCTAssertEqual(free.row(1)?.confirmMessage, .free)
        XCTAssertEqual(free.row(3)?.confirmMessage, .answer, "a free answer still says this stop scores 0")
        let charged = model(paid)
        await charged.load()
        XCTAssertEqual(charged.row(1)?.confirmMessage, .cost(10))
        XCTAssertEqual(plain, 0, "loading never charges")
    }
}

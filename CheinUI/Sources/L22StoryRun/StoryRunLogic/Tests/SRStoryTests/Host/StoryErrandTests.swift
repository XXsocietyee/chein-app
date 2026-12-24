import XCTest
@testable import SRStory

/// 手拨的钟：走到哪，到点的都醒。
@MainActor private final class HandClock {
    private(set) var now = 0.0
    private var sleepers: [(at: Double, wake: CheckedContinuation<Void, Never>)] = []
    func pause(_ seconds: Double) async {
        let at = now + seconds
        await withCheckedContinuation { sleepers.append((at, $0)) }
    }
    func settle() async { for _ in 0..<30 { await Task.yield() } }
    func go(to time: Double) async {
        await settle()
        while let next = sleepers.map(\.at).filter({ $0 <= time + 1e-9 }).min() {
            now = next
            let due = sleepers.filter { $0.at <= next }
            sleepers.removeAll { $0.at <= next }
            due.forEach { $0.wake.resume() }
            await settle()
        }
        now = time
    }
}

@MainActor private final class Desk {
    let clock = HandClock()
    let desk: StoryErrandDesk<String>
    var run = StoryRunKey(account: "样例", run: "甲"), sent = 0, looks: [StoryWaitLook?] = [], got: [String?] = []
    init() {
        let clock = clock
        desk = StoryErrandDesk(clock: { clock.now }, pause: { await clock.pause($0) })
    }
    /// 点一下。`after` 秒以后回 `value`；空字是断网。
    func tap(_ value: String = "对", after seconds: Double, key: String = "第一份") {
        Task { @MainActor in
            let result = await self.desk.run(key, place: { self.run }, keeps: { !$0.isEmpty }, look: { self.looks.append($0) }) {
                self.sent += 1
                await self.clock.pause(seconds)
                return value
            }
            self.got.append(result)
        }
    }
}

final class StoryErrandTests: XCTestCase {
    @MainActor func testAQuickReplyNeverShowsWaiting() async {
        let d = Desk()
        d.tap(after: 0.1); await d.clock.go(to: 0.2)
        XCTAssertEqual(d.got, ["对"]); XCTAssertEqual(d.looks, [.sent, nil])
        await d.clock.go(to: 20)
        XCTAssertEqual(d.looks, [.sent, nil], "回来以后钟到点了也不再变样子")
    }

    @MainActor func testThreeSecondsShowsQuietWaitingOnly() async {
        let d = Desk()
        d.tap(after: 3); await d.clock.go(to: 0.59)
        XCTAssertEqual(d.looks, [.sent])
        await d.clock.go(to: 0.61); XCTAssertEqual(d.looks, [.sent, .waiting])
        await d.clock.go(to: 3); XCTAssertEqual(d.got, ["对"]); XCTAssertEqual(d.looks, [.sent, .waiting, nil]); XCTAssertEqual(d.sent, 1)
    }

    @MainActor func testThirtySecondsOffersAgainAndNeverSendsTwice() async {
        let d = Desk()
        d.tap(after: 30); await d.clock.go(to: 8)
        XCTAssertEqual(d.got, [nil]); XCTAssertEqual(d.looks, [.sent, .waiting, .again])
        // 还在路上时点「再试一次」：接着等同一个，不多发
        await d.clock.go(to: 10); d.tap(after: 30); await d.clock.go(to: 18)
        XCTAssertEqual(d.sent, 1); XCTAssertEqual(d.got, [nil, nil]); XCTAssertEqual(d.looks.last ?? nil, .again)
        // 没人在等时回来了：收着，再点马上有
        await d.clock.go(to: 31); XCTAssertEqual(d.got.count, 2)
        d.tap(after: 30); await d.clock.go(to: 31.1)
        XCTAssertEqual(d.got, [nil, nil, "对"]); XCTAssertEqual(d.sent, 1); XCTAssertEqual(d.looks.last, .some(nil))
    }

    @MainActor func testOfflineIsToldAtOnceAndTheNextTapSendsAgain() async {
        let d = Desk()
        d.tap("", after: 0.1); await d.clock.go(to: 0.2)
        XCTAssertEqual(d.got, [""]); XCTAssertEqual(d.sent, 1, "不自动重发")
        d.tap(after: 0.1); await d.clock.go(to: 0.5)
        XCTAssertEqual(d.got, ["", "对"]); XCTAssertEqual(d.sent, 2)
        // 过了时限才知道没送到：不留着，再点是真的再发
        d.tap("", after: 9, key: "第二份"); await d.clock.go(to: 20)
        d.tap(after: 0.1, key: "第二份"); await d.clock.go(to: 21)
        XCTAssertEqual(d.sent, 4); XCTAssertEqual(d.got.last, "对")
    }

    @MainActor func testFiveTapsWhileWaitingSendOnce() async {
        let d = Desk()
        for i in 0..<5 { d.tap(after: 3); await d.clock.go(to: Double(i) * 0.4) }
        await d.clock.go(to: 3.1)
        XCTAssertEqual(d.sent, 1); XCTAssertEqual(d.got, Array(repeating: "对", count: 5))
        XCTAssertEqual(d.looks, [.sent, .waiting, nil], "再点不把等待倒回去")
    }

    @MainActor func testAReplyForAnotherRunIsDropped() async {
        let d = Desk()
        d.tap(after: 3); await d.clock.go(to: 1)
        d.run = StoryRunKey(account: "样例", run: "乙"); await d.clock.go(to: 4)
        XCTAssertEqual(d.got, [nil]); XCTAssertEqual(d.looks.last, .some(nil))
        // 离开以后回来的也不要；回来再点是新的一次
        d.tap(after: 3); await d.clock.go(to: 5); d.desk.leave(); await d.clock.settle()
        XCTAssertEqual(d.got, [nil, nil])
        await d.clock.go(to: 9); XCTAssertEqual(d.got.count, 2)
        d.tap(after: 0.1); await d.clock.go(to: 10); XCTAssertEqual(d.got, [nil, nil, "对"]); XCTAssertEqual(d.sent, 3)
    }

    func testARunThatGetsItsNumberLaterIsTheSameRun() {
        let blank = StoryRunKey(account: "样例", run: nil), one = StoryRunKey(account: "样例", run: "甲")
        XCTAssertTrue(blank.isSame(one)); XCTAssertTrue(one.isSame(one))
        XCTAssertFalse(one.isSame(StoryRunKey(account: "样例", run: "乙"))); XCTAssertFalse(one.isSame(StoryRunKey(account: "别人", run: "甲")))
    }

    func testLookFollowsTheClock() {
        var e = StoryErrands<String>()
        let run = StoryRunKey(account: nil, run: nil)
        XCTAssertNil(e.look("a", now: 0))
        guard case .send(let ticket) = e.ask("a", run: run, now: 0) else { return XCTFail("头一次要发") }
        XCTAssertEqual([0, 0.59, 0.6, 7.9, 8].map { e.look("a", now: $0) }, [.sent, .sent, .waiting, .waiting, .again])
        XCTAssertEqual(e.back(ticket, "对", run: run, isWaited: true, keeps: true), .give); XCTAssertNil(e.look("a", now: 9))
        XCTAssertEqual(e.back(ticket, "对", run: run, isWaited: true, keeps: true), .drop, "同一份回两次，第二次不算")
    }

    /// 结果不等重读；重读不两个一起跑，也不漏掉后来那次。
    @MainActor func testRereadsQueueAndMerge() async {
        let clock = HandClock(), reread = StoryReread()
        var log: [String] = []
        func read(_ name: String) { Task { @MainActor in await reread.run { log.append("始\(name)"); await clock.pause(1); log.append("终\(name)") } } }
        read("一"); await clock.settle(); read("二"); await clock.settle(); read("三")
        await clock.go(to: 5)
        XCTAssertEqual(log, ["始一", "终一", "始二", "终二"])
    }

    func testLateProgress() {
        func meet(_ old: Bool, _ news: Bool, _ touched: Bool, _ shown: Bool) -> StoryLateProgress { .meet(needsOld: old, hasNews: news, isTouched: touched, isShown: shown) }
        XCTAssertEqual(meet(true, true, true, true), .old)
        XCTAssertEqual(meet(false, false, false, true), .attach); XCTAssertEqual(meet(false, false, true, false), .attach)
        XCTAssertEqual(meet(false, true, false, true), .rebuild)
        XCTAssertEqual(meet(false, true, true, true), .keep, "不换掉玩家摆的")
        XCTAssertEqual(meet(false, true, false, false), .forget)
    }
}

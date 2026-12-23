import SRCore
import SRSamples
import XCTest
@testable import SRStory

final class ToolsTests: XCTestCase {
    private func stop(_ id: Int, _ done: Bool = true, answer: String? = nil, pass: String? = nil, photo: Bool = false, hints: [String]? = [], score: Int? = nil,
                      claimed: Bool = false, chapter: String = "a") -> StoryToolsStop {
        StoryToolsStop(id: id, name: "第\(id)站", chapterID: chapter, done: done, answer: answer, pass: pass, photo: photo ? URL(string: "file:///p\(id).jpg") : nil,
                       hints: hints, score: score, claimed: claimed)
    }
    private func read(_ stops: [StoryToolsStop], run: RunState? = nil, scope: String = "u1/r1", bag: StoryThemeBag? = nil) -> StoryToolsRead {
        StoryToolsRead(scope: scope, topic: "最后一件失物", stops: stops, run: run, bag: bag)
    }
    private func dice(_ name: String = "走故事", items: [RunItem] = [], _ edit: (inout RunState) -> Void = { _ in }) -> RunState {
        var r = Samples.run(name); r.items = items; edit(&r); return r
    }
    private func item(_ stop: Int, _ id: String = "cake", in place: RunItem.Place = .bag, stat: StatKind? = .sta, d: Int = 2) -> RunItem {
        RunItem(stop: stop, id: id, in: place, name: id, stat: stat, d: d)
    }

    // MARK: 背包
    func testDiceRunShowsOnlyTheServersThreeNumbers() {
        let old = StoryThemeBag(values: [.init(id: "hp", name: "生命", value: "9", max: "9")])
        let r = dice(), v = StoryBagView(read([stop(1)], run: r, bag: old))
        XCTAssertEqual(v.stats.map(\.kind), [.hp, .sta, .luck]); XCTAssertEqual(v.stats[0].value, "\(r.stat!.hp)"); XCTAssertEqual(v.stats[1].max, "\(r.caps.sta)")
        XCTAssertEqual(StoryBagView(read([stop(1)], run: Samples.run("还没掷开局"), bag: old)).stats, [], "还没分点，旧的数也不拿出来")
        let plain = StoryBagView(read([stop(1)], bag: old)); XCTAssertEqual(plain.stats.map(\.name), ["生命"]); XCTAssertEqual(plain.stats[0].part, 1)
    }
    func testSlotsAndWaiting() {
        let v = StoryBagView(read([stop(1), stop(2)], run: dice(items: [item(1), item(2, "ticket", stat: nil), item(3, in: .wait)])))
        XCTAssertEqual(v.capacity, 6); XCTAssertEqual(v.used, 2); XCTAssertEqual(v.slots.count, 6); XCTAssertEqual(v.slots.filter { $0 == .empty }.count, 4)
        guard case .thing(let cake) = v.slots[0], case .thing(let ticket) = v.slots[1] else { return XCTFail() }
        XCTAssertEqual(cake.effect, .stat(.sta, 2)); XCTAssertEqual(cake.from, "第1站"); XCTAssertTrue(cake.canUse); XCTAssertEqual(ticket.effect, .keepsake); XCTAssertFalse(ticket.canUse)
        XCTAssertEqual(v.waiting.map(\.source), [.run(stop: 3)]); XCTAssertFalse(v.waiting[0].canUse); XCTAssertNil(v.waiting[0].from, "站名没读到就不写")
    }
    func testThemeThingsShareTheSheetButKeepTheirOwnRoom() {
        let bag = StoryThemeBag(items: [StoryThing(source: .theme("lamp"), name: "手电", slots: 2)], used: 2, capacity: 4)
        let both = StoryBagView(read([stop(1)], run: dice(items: [item(1)]), bag: bag))
        XCTAssertEqual(both.capacity, 10); XCTAssertEqual(both.used, 3); XCTAssertEqual(both.slots.count, 2 + 7)
        XCTAssertEqual(StoryBagView(read([stop(1)], run: dice(), bag: StoryThemeBag(capacity: 4))).capacity, 6, "主题没有东西，空格子不摆出来")
        XCTAssertEqual(StoryBagView(read([stop(1)], bag: StoryThemeBag(capacity: 4))).capacity, 4)
    }
    func testBlocksBeforeAsking() {
        let full = dice(items: (1...6).map { item($0) } + [item(7, in: .wait)])
        XCTAssertEqual(StoryBagView.block(.take(.run(stop: 7)), in: read([], run: full)), .bagFull)
        XCTAssertNil(StoryBagView.block(.take(.run(stop: 7)), in: read([], run: dice(items: [item(7, in: .wait)]))))
        let topped = dice(items: [item(1)]) { $0.stat!.sta = $0.caps.sta }
        XCTAssertEqual(StoryBagView.block(.use(.run(stop: 1)), in: read([], run: topped)), .statFull(.sta)); XCTAssertNil(StoryBagView.block(.drop(.run(stop: 1)), in: read([], run: topped)))
        let theme = StoryThemeBag(pending: [StoryThing(source: .theme("x"), name: "箱子", slots: 3)], used: 2, capacity: 4)
        XCTAssertEqual(StoryBagView.block(.take(.theme("x")), in: read([], bag: theme)), .bagFull)
        // 这里放行的，公用规则也放行。
        XCTAssertTrue(RunRules.allows(StoryToolsAct.use(.run(stop: 1)).run!, in: dice(items: [item(1)]) { $0.stat!.sta = 3 }))
        XCTAssertNil(StoryToolsAct.use(.theme("x")).run)
    }
    func testTasksFollowTheServersRoad() {
        let stops = [stop(1, answer: "旧钥匙"), stop(2, false), stop(3, false), stop(9, false, chapter: "b")]
        var data = read(stops, run: dice { $0.road = .init(now: 3, over: false) }); data.chapterID = "a"
        XCTAssertEqual(StoryBagView(data).tasks.map(\.state), [.done("旧钥匙"), .ahead, .now])
        data.run!.road = .init(now: 0, over: true); XCTAssertFalse(StoryBagView(data).tasks.contains { $0.state == .now })
        data.run = nil; XCTAssertEqual(StoryBagView(data).tasks.map(\.state), [.done("旧钥匙"), .now, .ahead])
    }
    func testZeroLeadsToTheBall() { XCTAssertEqual(StoryBagView(read([], run: Samples.run("没心了"))).zero, [.hp]); XCTAssertEqual(StoryBagView(read([])).zero, []) }

    // MARK: 获得道具
    func testGainsShowOneByOneAndOnlyOnce() {
        var g = StoryItemGains()
        g.take(read([], run: dice(items: [item(1)]))); XCTAssertNil(g.showing, "刚打开，不把旧的当成新得的")
        let two = read([], run: dice(items: [item(1), item(2), item(3, in: .wait)]))
        g.take(two); g.take(two)
        XCTAssertEqual(g.queue.map(\.source), [.run(stop: 2), .run(stop: 3)]); XCTAssertTrue(g.queue[1].waiting)
        g.next(); XCTAssertEqual(g.showing?.source, .run(stop: 3)); g.next(); g.take(two); XCTAssertNil(g.showing)
        g.take(read([], run: dice(items: [item(1), item(2), item(3)]))); XCTAssertNil(g.showing, "装进背包不算新得的")
        g.take(read([], run: dice(items: []))); g.take(two); XCTAssertNil(g.showing, "用掉以后又读到旧的那份")
    }
    func testGainsCountMoreOfTheSameAndResetWithTheRun() {
        func bag(_ n: Int, _ scope: String = "u1/r1") -> StoryToolsRead { read([], scope: scope, bag: StoryThemeBag(items: [StoryThing(source: .theme("lamp"), name: "手电", count: n)])) }
        var g = StoryItemGains(); g.take(bag(1)); g.take(bag(3)); XCTAssertEqual(g.showing?.count, 2)
        g.take(bag(9, "u2/r1")); XCTAssertNil(g.showing, "换了账号，前一个人的提示不接着弹")
    }

    // MARK: 线索、提示、奖励、记录
    func testClueRows() {
        var data = read([stop(1, answer: " 旧钥匙 ", pass: "作者的话"), stop(2, pass: "作者的话"), stop(3), stop(4, false)], run: dice { $0.clue = "灯塔下面有人" })
        data.pet = .douya
        data.clues = [.init(id: "1", name: "票根", text: "七点一刻"), .init(id: "2", name: "便条"), .init(id: "3"), .init(id: "4", text: "别回头", from: "船长")]
        let rows = StoryClueRow.rows(data)
        XCTAssertEqual(rows.map(\.title), ["旧钥匙", "作者的话", nil, "灯塔下面有人", "七点一刻", "便条", "别回头"])
        XCTAssertEqual(rows.map(\.note), ["第1站", "第2站", "第3站", "豆芽", "票根", nil, "船长"]); XCTAssertEqual(Set(rows.map(\.id)).count, rows.count)
        XCTAssertEqual(StoryClueRow.rows(read([])), [])
    }
    func testHintsBelongToTheOpenStop() {
        var data = read([stop(1), stop(2, false, hints: ["看窗", "看窗", " "]), stop(3, false, hints: nil)])
        XCTAssertEqual(StoryHintsView(data)?.seen, ["看窗"]); data.openStop = 3; XCTAssertEqual(StoryHintsView(data)?.stop, "第3站"); XCTAssertEqual(StoryHintsView(data)?.seen, [])
        XCTAssertNil(StoryHintsView(read([stop(1)]))); XCTAssertFalse(read([stop(1)]).offers(.hints))
    }
    func testRewards() { XCTAssertEqual(StoryRewardRow.rows(read([stop(1, claimed: true), stop(2), stop(3, false, claimed: true)])).map(\.state), [.claimed, .got, .ahead]) }
    func testRecordLeavesOutWhatNobodyCounted() {
        var data = read([stop(1, photo: true), stop(2, false)]); XCTAssertEqual(StoryRecordRow.rows(data), [.stops(done: 1, all: 2), .photos(1)])
        data.seconds = 20; data.run = dice { $0.tally.first = 2; $0.tally.wrong = 3 }
        XCTAssertEqual(StoryRecordRow.rows(data), [.time(minutes: 1), .stops(done: 1, all: 2), .answers(first: 2, wrong: 3), .photos(1)])
    }

    // MARK: 这一趟
    func testRecapFull() {
        var data = read([stop(1, photo: true, score: 90), stop(2, score: 100)], run: dice("圆满") { $0.tally.first = 2; $0.tally.wrong = 0; $0.stat!.hp = $0.caps.hp })
        data.kilometres = "2.4"; data.seconds = 3700; data.ending = "结局 · 有人来领"; data.medals = ["夜猫子", "夜猫子", " "]
        let v = StoryRecapView(data)
        XCTAssertEqual(v.score, .init(total: 190, full: 200)); XCTAssertEqual(v.verdict, .knows); XCTAssertEqual(v.ending, "有人来领")
        XCTAssertEqual(v.facts, [.stops(done: 2, all: 2), .kilometres("2.4"), .minutes(62), .first(2)])
        XCTAssertEqual(v.dice.map(\.kind), [.start, .mid, .end]); XCTAssertEqual(v.dice.map(\.lucky), [data.run!.start!, data.run!.mid!, data.run!.end!].map(\.lucky))
        XCTAssertEqual(v.chips, [.allFirst, .noHint, .fullHeart, .photos(1), .medal("夜猫子")]); XCTAssertEqual(StoryStamp.all(data).map(\.number), [1, 2]); XCTAssertTrue(data.offers(.recap))
    }
    func testRecapWithoutDataSaysNothing() {
        let v = StoryRecapView(read([stop(1, hints: nil), stop(2, false)]))
        XCTAssertNil(v.score); XCTAssertNil(v.verdict); XCTAssertNil(v.ending); XCTAssertEqual(v.facts, [.stops(done: 1, all: 2)]); XCTAssertEqual(v.dice, []); XCTAssertEqual(v.chips, [])
        XCTAssertFalse(read([stop(1)]).offers(.recap)); XCTAssertEqual(StoryRecapView(read([])).chips, [])
        XCTAssertEqual(StoryRecapView(read([stop(1, hints: ["看窗"])])).chips, [.hints(1)])
    }
    func testVerdictSteps() { XCTAssertEqual([0, 0.39, 0.4, 0.69, 0.7, 0.89, 0.9, 1].map { StoryRecapView.Verdict($0) }, [.slow, .slow, .walked, .walked, .steady, .steady, .knows, .knows]) }

    // MARK: 读取
    func testOldReadStaysWhenOfflineButNotAcrossRuns() {
        var k = StoryToolsKeeper(scope: "u1/r1"); let one = read([stop(1)])
        k.finish(k.begin(scope: "u1/r1"), one); XCTAssertEqual(k.phase, .ready)
        k.finish(k.begin(scope: "u1/r1"), nil); XCTAssertEqual(k.phase, .failed); XCTAssertEqual(k.read, one, "断网看旧的")
        let late = k.begin(scope: "u1/r1"), next = k.begin(scope: "u2/r1"); XCTAssertNil(k.read, "换了账号当场收起来")
        k.finish(late, one); XCTAssertEqual(k.phase, .loading); XCTAssertNil(k.read)
        k.finish(next, one); XCTAssertEqual(k.phase, .failed, "回来的是别人的那份"); XCTAssertNil(k.read)
    }

    /// 同一站两件都有：点哪件就是哪件，编号不重，提示也各提示一次。
    func testAskedItemIsToldApart() {
        var gift = item(1), asked = item(1); asked.from = "ask"; asked.name = "半张船票"; asked.stat = nil; gift.name = "桂花糕"
        let view = StoryBagView(read([], run: dice(items: [gift, asked])))
        let things = view.slots.compactMap { if case .thing(let t) = $0 { t } else { nil } }
        XCTAssertEqual(things.map(\.source), [.run(stop: 1), .run(stop: 1, asked: true)])
        XCTAssertEqual(Set(things.map(\.id)).count, 2)
        XCTAssertEqual(StoryToolsAct.drop(things[1].source).run, .item(stop: 1, .drop, asked: true))
        XCTAssertEqual(StoryToolsAct.drop(things[0].source).run, .item(stop: 1, .drop))
        var gains = StoryItemGains(); gains.take(read([], run: dice(items: [gift]))); gains.take(read([], run: dice(items: [gift, asked])))
        XCTAssertEqual(gains.queue.map(\.name), ["半张船票"])
    }
}

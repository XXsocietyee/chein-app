import SRCore
import SRSamples
import XCTest
@testable import SRStory

final class StoryHostTests: XCTestCase {
    /// 三章八站，做完的站画成做完。
    private func chapters(_ run: RunState?) -> [StoryChapter] {
        let now = run?.road.over == true ? 9 : run?.road.now ?? 1
        let base = StorySample.chapters(pet: .peng, road: .hidden) { $0 < now ? .done(.none) : $0 == now ? .open : .locked("") }
        return StoryWeave.chapters(base, run: run)
    }
    private func begin(_ host: inout StoryHost, _ local: LocalRun) {
        host.landed(.on(local.run), chapters: chapters(local.run), finished: false, hasOpened: true)
    }
    private func opened(_ dice: Int, _ stats: RunStats) throws -> LocalRun {
        var local = LocalRun()
        try local.step(.start(pet: .peng)) { dice }
        try local.step(.points(stats)) { 0 }
        return local
    }

    /// 业主 12-23 定的先后：飞行 → 开局、分点 → 第一章的开场 → 故事。开场没放完，哪条路都到不了故事页。
    func testStoryComesAfterTheOpening() throws {
        var local = LocalRun(), host = StoryHost()
        func enter(_ hasOpened: Bool = false) -> StoryHost.Stage {
            host = StoryHost()
            host.landed(nil, chapters: chapters(local.run), finished: false, hasOpened: hasOpened); XCTAssertEqual(host.stage, .flight, "没读到就接着飞")
            host.landed(.on(local.run), chapters: [], finished: false, hasOpened: hasOpened); XCTAssertEqual(host.stage, .flight, "正文没到也接着飞")
            host.landed(.on(local.run), chapters: chapters(local.run), finished: false, hasOpened: hasOpened)
            return host.stage
        }
        /// 不该动的都按一遍。
        func pokes(_ stage: StoryHost.Stage) {
            for poke in [{ host.back(local.run) }, { host.changed(local.run) }, { host.closed(local.run) }, { host.openStop(1, local.run) }, { host.openRoll(local.run) },
                         { _ = host.next(local.run, chapters: self.chapters(local.run), finished: false) }] as [() -> Void] {
                poke(); XCTAssertEqual(host.stage, stage); XCTAssertNil(host.cover)
            }
        }
        XCTAssertEqual(enter(), .opening); pokes(.opening)
        host.gateOpened(); host.opened(local.run); XCTAssertEqual(host.stage, .opening, "还没掷")
        try local.step(.start(pet: .peng)) { 14 }
        host.opened(local.run); XCTAssertEqual(host.stage, .opening, "还没分点"); pokes(.opening)
        XCTAssertEqual(enter(), .opening, "掷完就退出，再进接着分点")
        try local.step(.points(local.run.suggest!)) { 0 }
        host.opened(local.run); XCTAssertEqual(host.stage, .gate); pokes(.gate)
        XCTAssertEqual(enter(), .gate, "开场一半退出，再进还是开场"); pokes(.gate)
        host.gateOpened(); XCTAssertEqual(host.stage, .story)
        XCTAssertEqual(enter(true), .story, "看完过的不重放")
        // 没开掷骰的主题
        host = StoryHost()
        host.landed(.off, chapters: StorySample.chapters(), finished: false, hasOpened: false); XCTAssertEqual(host.stage, .gate); pokes(.gate)
        host.gateOpened(); XCTAssertEqual(host.stage, .story)
        // 有真的路线地图：掷完先看地图，再封面；一半退出，再进从地图起
        func mapped(_ snapshot: RunSnapshot, _ all: [StoryChapter], _ hasOpened: Bool = false) -> StoryHost.Stage {
            host = StoryHost(); host.hasRoute = true
            host.landed(snapshot, chapters: all, finished: false, hasOpened: hasOpened)
            return host.stage
        }
        for (snapshot, all) in [(RunSnapshot.on(local.run), chapters(local.run)), (.off, StorySample.chapters())] {
            XCTAssertEqual(mapped(snapshot, all), .route); pokes(.route)
            host.gateOpened(); XCTAssertEqual(host.stage, .route, "地图没看完，封面不能开")
            host.routeSeen(); XCTAssertEqual(host.stage, .gate); pokes(.gate)
            host.routeSeen(); XCTAssertEqual(host.stage, .gate)
            host.gateOpened(); XCTAssertEqual(host.stage, .story)
            XCTAssertEqual(mapped(snapshot, all, true), .story)
        }
    }

    /// 在另一台手机上重新开了一局：回到前台先掷，不留在故事页。
    func testANewRunElsewhereGoesBackToTheRoll() throws {
        let local = try opened(14, RunStats(hp: 4, sta: 6, luck: 4)); var host = StoryHost()
        begin(&host, local); XCTAssertEqual(host.stage, .story)
        host.changed(LocalRun().run); XCTAssertEqual(host.stage, .opening); XCTAssertNil(host.cover)
    }

    /// 恢复球按返回：回到故事，不自己再出来；点那一站才接着补。补满以后点站就开题。
    func testBackFromHealWaitsForATap() throws {
        var local = try opened(14, RunStats(hp: 1, sta: 10, luck: 3)), host = StoryHost()
        begin(&host, local); XCTAssertEqual(host.stage, .story)
        try local.wrong(stop: 1, kind: "choice")
        guard !local.run.zero.isEmpty else { return XCTFail("这一步该归零") }
        host.changed(local.run); XCTAssertEqual(host.cover, .heal)
        host.back(local.run); XCTAssertNil(host.cover); XCTAssertEqual(host.stage, .story)
        host.changed(local.run); XCTAssertNil(host.cover)
        host.openStop(local.run.road.now, local.run); XCTAssertEqual(host.cover, .heal)
        try local.step(.heal(what: "all", seq: local.run.heals.hp)) { 0 }
        host.closed(local.run); XCTAssertNil(host.cover)
        host.openStop(local.run.road.now, local.run); XCTAssertEqual(host.cover, .stop(local.run.road.now))
        host.back(local.run); XCTAssertNil(host.cover); XCTAssertEqual(host.stage, .story)
    }

    /// 从飞行一直走到纪念卡，每一步都只靠服务器的状态。
    func testWalksFromFlightToCard() throws {
        for won in [true, false] {
            var local = LocalRun(), host = StoryHost(), turned = 0
            begin(&host, local); XCTAssertEqual(host.stage, .opening)
            try local.step(.start(pet: .peng)) { won ? 14 : 3 }
            var left = host; left.opened(local.run); XCTAssertEqual(left.stage, .opening, "没分点，不往下走")
            try local.step(.points(local.run.suggest!)) { 0 }
            host.opened(local.run); XCTAssertEqual(host.stage, .gate)
            host.gateOpened()
            for stop in 1...8 {
                let all = chapters(local.run)
                while !all[host.chapter].blocks.contains(where: { $0.stop?.id == stop }) { XCTAssertTrue(host.next(local.run, chapters: all, finished: false)); turned += 1 }
                host.openStop(stop); XCTAssertEqual(host.cover, .stop(stop))
                try local.arrive(stop: stop, kind: "choice", clean: true)
                host.closed(local.run)
                while host.cover == .heal { try local.step(.heal(what: "all", seq: local.run.heals.sta)) { 0 }; host.closed(local.run) }
                XCTAssertNil(host.cover)
                guard stop == 3 else { continue }
                host.openRoll(local.run); XCTAssertEqual(host.cover, .roll(.mid))
                let low = 1 + local.run.stat!.luck
                try local.step(.roll(.mid)) { won ? 19 : low }
                if local.run.phase == .ask { try local.step(.accept(.mid)) { 0 } }
                host.closed(local.run); XCTAssertNil(host.cover)
                let blocks = chapters(local.run)[0].blocks
                XCTAssertEqual(Array(blocks.map(\.id).suffix(2)), [StoryWeave.rollID, local.run.mid!.ok ? StoryWeave.sideID : StoryWeave.missID])
                if local.run.mid!.ok { host.openSide(local.run); XCTAssertEqual(host.cover, .side); host.closed(local.run) }
            }
            XCTAssertEqual(turned, 2)
            XCTAssertTrue(host.next(local.run, chapters: chapters(local.run), finished: false)); XCTAssertEqual(host.cover, .roll(.end))
            host.closed(local.run); XCTAssertEqual(host.stage, .story, "没掷就关掉，还在故事里")
            host.next(local.run, chapters: chapters(local.run), finished: false)
            let low = 1 + local.run.stat!.luck
            try local.step(.roll(.end)) { won ? 20 : low }
            if local.run.phase == .ask { try local.step(.accept(.end)) { 0 } }
            host.closed(local.run); XCTAssertEqual(host.stage, .ending)
            let ending = StoryWeave.ending(StorySample.plainEnding(), run: local.run)
            XCTAssertEqual(ending.perfect, local.run.end!.ok)
            var plain = host; plain.endingRead(); XCTAssertEqual(plain.stage, .passport, "没有真地图就直接翻护照")
            host.hasRoute = true
            host.endingRead(); XCTAssertEqual(host.stage, .road)
            host.roadSeen(); XCTAssertEqual(host.stage, .passport)
        }
    }

    /// 每一种状态杀掉重进，都落在该在的地方，而且一定有路往下走。
    func testReopensWhereItWasLeft() {
        let expected: [String: (StoryHost.Stage, StoryHost.Cover?)] = [
            "还没掷开局": (.opening, nil), "开局赢，等分点": (.opening, nil), "没心了": (.story, .heal), "没体力了": (.story, .heal),
            "路上没过，问要不要重掷": (.story, .roll(.mid)), "走故事": (.story, nil), "圆满": (.ending, nil), "遗憾": (.ending, nil),
        ]
        for (name, want) in expected {
            let run = Samples.run(name); var host = StoryHost()
            host.landed(.on(run), chapters: chapters(run), finished: false, hasOpened: true)
            XCTAssertEqual(host.stage, want.0, name); XCTAssertEqual(host.cover, want.1, name)
        }
    }

    func testBallWaitsWhereTheAuthorSaysSo() {
        var run = Samples.run("没心了"), host = StoryHost()
        run.place.noBall = [run.road.now]
        host.landed(.on(run), chapters: chapters(run), finished: false, hasOpened: true)
        XCTAssertNil(host.cover)
        run.road.now += 1; host.changed(run); XCTAssertEqual(host.cover, .heal)
        host.openStop(4); XCTAssertEqual(host.cover, .heal, "一次只盖一层")
        run.zero = []; host.changed(run); XCTAssertEqual(host.cover, .heal, "补满了也等它自己收")
        host.closed(run); XCTAssertNil(host.cover)
    }

    /// 路上那颗没掷，走到头进不了结局，带回它那一章。
    func testGoesBackForTheRollLeftBehind() throws {
        var local = try opened(14, RunStats(hp: 4, sta: 6, luck: 4))
        for stop in 1...8 { try local.arrive(stop: stop, kind: "story", clean: false); if !local.run.zero.isEmpty { try local.step(.heal(what: "all", seq: local.run.heals.sta)) { 0 } } }
        XCTAssertEqual(local.run.rollable, .mid)
        var host = StoryHost()
        begin(&host, local); XCTAssertEqual(host.chapter, 2)
        XCTAssertTrue(host.next(local.run, chapters: chapters(local.run), finished: false))
        XCTAssertEqual(host.chapter, 0); XCTAssertEqual(host.stage, .story)
    }

    /// 没开掷骰：没有骰子那几步，照样走到结局。
    func testWithoutDice() {
        var host = StoryHost()
        let fresh = StorySample.chapters()
        host.landed(.off, chapters: fresh, finished: false, hasOpened: false); XCTAssertEqual(host.stage, .gate)
        host.gateOpened(); host.changed(nil)
        host.next(nil, chapters: fresh, finished: false); host.next(nil, chapters: fresh, finished: false)
        XCTAssertFalse(host.next(nil, chapters: fresh, finished: false)); XCTAssertEqual(host.stage, .story)
        XCTAssertTrue(host.next(nil, chapters: fresh, finished: true)); XCTAssertEqual(host.stage, .ending)
        XCTAssertEqual(StoryWeave.chapters(fresh, run: nil), fresh)
        var again = StoryHost()
        let half = StorySample.chapters(pet: .peng, road: .hidden) { $0 < 5 ? .done(.none) : $0 == 5 ? .open : .locked("") }
        again.landed(.off, chapters: half, finished: false, hasOpened: false)
        XCTAssertEqual(again.stage, .story); XCTAssertEqual(again.chapter, 1)
    }

    /// 开局那颗骰子不进故事；路上收起来的那颗点得动。
    func testDieWaitsInTheText() throws {
        var local = LocalRun()
        for rolled in [false, true] {
            if rolled { try local.step(.start(pet: .peng)) { 14 } }
            XCTAssertFalse(chapters(local.run).flatMap(\.blocks).contains { if case .rollEntry = $0.kind { true } else { false } }, "开局那颗不在故事里")
        }
        let ask = Samples.run("路上没过，问要不要重掷"); var host = StoryHost()
        host.landed(.on(ask), chapters: chapters(ask), finished: false, hasOpened: false); XCTAssertEqual(host.cover, .roll(.mid))
        host.back(ask); host.changed(ask); XCTAssertNil(host.cover)
        XCTAssertTrue(StoryRunSnapshot(.on(ask), picked: nil, finished: false).canOpenDie)
        host.openRoll(ask); XCTAssertEqual(host.cover, .roll(.mid))
        XCTAssertFalse(StoryRunSnapshot(.on(Samples.run("走故事")), picked: nil, finished: false).canOpenDie)
    }

    /// 从宠物那一面回来不替玩家报到站：没到只回去接着读，到了才开题。故事里自己点的那条路照旧。
    func testComingBackFromThePetNeverArrives() throws {
        var local = try opened(14, RunStats(hp: 5, sta: 5, luck: 4)), arrives = 0, opens = 0
        func tap(_ at: [StoryChapter], fromPet: Bool) { switch StoryHost.step(1, in: at, fromPet: fromPet) { case .arrive: arrives += 1; case .open: opens += 1; case .none: break } }
        func stop(_ state: StoryStop.State) -> [StoryChapter] { StoryWeave.chapters(StorySample.chapters(pet: .peng, road: .hidden) { $0 == 1 ? state : .locked("") }, run: local.run) }
        try local.step(.deed(stop: 1)) { 0 }
        XCTAssertEqual(local.run.deeds, [1], "小游戏赢了只记一次")
        for state in [StoryStop.State.open, .locked(""), .checking, .done(.none)] { tap(stop(state), fromPet: true) }
        XCTAssertEqual(arrives, 0, "没到，回来不报到站"); XCTAssertEqual(opens, 0); XCTAssertTrue(local.run.road.now == 1)
        tap(stop(.arrived), fromPet: true); XCTAssertEqual(arrives, 0); XCTAssertEqual(opens, 1, "到了就开题")
        tap(stop(.open), fromPet: false); XCTAssertEqual(arrives, 1, "故事里自己点的才报到站")
        XCTAssertEqual(StoryHost.step(99, in: stop(.open)), .none)
    }

    func testOfflineStaysPut() {
        var host = StoryHost()
        host.landed(nil, chapters: [], finished: false, hasOpened: false); XCTAssertEqual(host.stage, .flight)
    }

    // MARK: 骰子长在哪

    func testRollGrowsWhereTheAuthorPutIt() {
        var run = Samples.run("路上可以掷"); let base = StorySample.chapters()
        func after(_ edit: (inout RunState.Place) -> Void) -> String? {
            var r = run; edit(&r.place)
            for c in StoryWeave.chapters(base, run: r) { if let i = c.blocks.firstIndex(where: { $0.id == StoryWeave.rollID }) { return c.blocks[i - 1].id } }
            return nil
        }
        XCTAssertEqual(after { _ in }, "1-f")
        XCTAssertEqual(after { $0.afterStop = 4; $0.afterLine = 9 }, "2-d", "段数不够就放最后一段，不越过下一站")
        XCTAssertEqual(after { $0.afterStop = 6 }, "stop-6", "后面没有正文就跟着那一站")
        XCTAssertEqual(after { $0.afterChapter = "c2"; $0.afterKey = "2-b" }, "2-b")
        XCTAssertEqual(after { $0.afterKey = "2-b" }, "1-f", "没写章，不到别的章去找")
        XCTAssertNil(after { $0.afterStop = 99 }, "那一站被分支绕过去了")
        run.place.afterStop = 3; run.pet = .gudu; run.say.mid = "{pet}看见了"
        XCTAssertEqual(StoryWeave.chapters(base, run: run)[0].blocks.last?.kind, .rollEntry(label: "咕嘟看见了"))
    }

    /// 作者选了那一块里的第几段：骰子前后各是一块；骰子还没出来也一样分，不然读过的字会重来。
    func testRollGrowsInsideABlock() throws {
        var run = Samples.run("路上可以掷"); let base = StorySample.chapters()
        run.place.afterChapter = "c2"; run.place.afterKey = "2-b"
        func ids(_ para: Int?) -> [String] { run.place.afterPara = para; return Array(StoryWeave.chapters(base, run: run)[1].blocks.map(\.id).prefix(4)) }
        XCTAssertEqual(ids(1), ["2-a", "2-b", StoryWeave.rollID, "2-b#2"])
        XCTAssertEqual(ids(nil), ["2-a", "2-b", StoryWeave.rollID, "2-c"])
        XCTAssertEqual(ids(2), ids(nil), "最后一段"); XCTAssertEqual(ids(9), ids(nil), "段数不够")
        run.place.afterPara = 1
        let split = StoryWeave.split(base, run.place)[1].blocks
        XCTAssertEqual(split.map(\.id).prefix(3), ["2-a", "2-b", "2-b#2"])
        XCTAssertEqual(split[1].kind, .text("登记簿里夹着一张明信片，寄给「失物招领处」。")); XCTAssertEqual(split[2].kind, .text("「我丢了一盘带子。不急，等我回来拿。」"))
    }

    /// 作者没写结尾那句，服务器就不给这个字段，不能整份读不出来。
    func testSayWithoutAnEnd() throws {
        let say = try JSONDecoder().decode(RunState.Say.self, from: Data(#"{"lead":"a","start":"b","mid":"c"}"#.utf8))
        XCTAssertEqual(say.end, ""); XCTAssertEqual(say.mid, "c")
    }

    func testSideKeepsWhatWasWritten() {
        let run = Samples.run("支线做完"), base = StorySample.chapters()
        func side(_ said: StoryAnswer) -> StorySide? {
            for case .side(let s) in StoryWeave.chapters(base, run: run).flatMap(\.blocks).map(\.kind) where said == .none { return s }
            for case .side(let s) in StoryWeave.chapters(base, run: run, sideAnswer: said).flatMap(\.blocks).map(\.kind) { return s }
            return nil
        }
        XCTAssertEqual(side(.none)?.done, true)
        if case .said(let words)? = side(.none)?.answer { XCTAssertEqual(words.first?.text, run.echo.first { $0.stop == 0 }?.text) } else { XCTFail("服务器记着的话没用上") }
        XCTAssertEqual(side(.said([StorySample.said]))?.answer, .said([StorySample.said]))
    }

    func testEndingListensToTheServer() {
        let base = StorySample.plainEnding(); var run = Samples.run("圆满")
        XCTAssertEqual(StoryWeave.ending(base, run: run).perfect, true)
        XCTAssertEqual(StoryWeave.ending(base, run: run).blocks.count, base.blocks.count + run.ending!.lines.count)
        run.ending!.replace = true; XCTAssertEqual(StoryWeave.ending(base, run: run).blocks.count, run.ending!.lines.count)
        var pictured = base; pictured.blocks.insert(StoryBlock(id: "图", kind: .image(nil, alt: "", aspect: 1)), at: 0)
        XCTAssertEqual(StoryWeave.ending(pictured, run: run).blocks.map(\.id).first, "图", "字换掉，图留着")
        XCTAssertEqual(StoryWeave.ending(pictured, run: run).blocks.count, run.ending!.lines.count + 1)
        run.ending!.version = .plain; XCTAssertNil(StoryWeave.ending(base, run: run).perfect)
        XCTAssertEqual(StoryWeave.ending(base, run: nil), base)
    }
}

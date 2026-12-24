import Foundation
import SRCore
import SRSamples
import XCTest
@testable import SRStory

/// 结局讲完以后：走过的路线 → 护照。从头走到护照、按状态重进落在哪，`StoryHostTests` 已经有了，这里只补结尾这一段。
final class StoryHostEndingTests: XCTestCase {
    private func chapters(_ run: RunState?) -> [StoryChapter] {
        let now = run?.road.over == true ? 9 : run?.road.now ?? 1
        let base = StorySample.chapters(pet: .peng, road: .hidden) { $0 < now ? .done(.none) : $0 == now ? .open : .locked("") }
        return StoryWeave.chapters(base, run: run)
    }
    private func snapshot(_ run: RunState?) -> RunSnapshot { if let run { return .on(run) } else { return .off } }
    /// 重新进来一次。`run` 是空的就是没开掷骰的主题。
    private func enter(_ run: RunState?, hasRoute: Bool, finished: Bool = false, hasOpened: Bool = true) -> StoryHost {
        var host = StoryHost(); host.hasRoute = hasRoute
        host.landed(snapshot(run), chapters: chapters(run), finished: finished, hasOpened: hasOpened)
        return host
    }
    /// 三种走完的局：圆满、遗憾、没开掷骰。
    private var ended: [(name: String, run: RunState?)] { [("圆满", Samples.run("圆满")), ("遗憾", Samples.run("遗憾")), ("没开掷骰", nil)] }

    /// 圆满、遗憾、没开掷骰，结尾都是同一条路；每一步连点两下只走一步。
    func testEveryEndingWalksOneStepPerTap() {
        for (name, run) in ended {
            var host = enter(run, hasRoute: true, finished: true); XCTAssertEqual(host.stage, .ending, name)
            for _ in 0..<2 { host.endingRead(); XCTAssertEqual(host.stage, .road, "\(name)：第二下不能跳过路线") }
            for _ in 0..<2 { host.roadSeen(); XCTAssertEqual(host.stage, .passport, name) }
            host.endingRead(); XCTAssertEqual(host.stage, .passport, "\(name)：到了护照不往回走")

            var bare = enter(run, hasRoute: false, finished: true); XCTAssertEqual(bare.stage, .ending, name)
            for _ in 0..<2 { bare.endingRead(); XCTAssertEqual(bare.stage, .passport, "\(name)：没有路线直接翻护照") }
            bare.roadSeen(); XCTAssertEqual(bare.stage, .passport, name)
        }
    }

    /// 不在那一步时叫这两个函数，整份状态一点不变。
    func testOtherStagesIgnoreBothTaps() {
        for hasRoute in [true, false] {
            var flight = StoryHost(); flight.hasRoute = hasRoute
            var card = enter(Samples.run("圆满"), hasRoute: hasRoute); card.openCard()
            var passport = enter(Samples.run("圆满"), hasRoute: hasRoute); passport.endingRead(); passport.roadSeen()
            let gate = enter(nil, hasRoute: hasRoute, hasOpened: false)
            let all: [(StoryHost.Stage, StoryHost)] = [
                (.flight, flight), (.opening, enter(Samples.run("还没掷开局"), hasRoute: hasRoute)), (hasRoute ? .route : .gate, gate),
                (.story, enter(Samples.run("走故事"), hasRoute: hasRoute)), (.story, enter(Samples.run("没心了"), hasRoute: hasRoute)),
                (.story, enter(Samples.run("结尾可以掷"), hasRoute: hasRoute)), (.passport, passport), (.card, card),
            ]
            for (stage, before) in all {
                XCTAssertEqual(before.stage, stage)
                var host = before
                host.endingRead(); XCTAssertEqual(host, before, "\(stage)：endingRead 不该动")
                host.roadSeen(); XCTAssertEqual(host, before, "\(stage)：roadSeen 不该动")
            }
            let ending = enter(Samples.run("圆满"), hasRoute: hasRoute); var host = ending
            host.roadSeen(); XCTAssertEqual(host, ending, "结局没读完，不能跳到护照")
        }
        // 路线看完了、封面还没开的那一步
        let gate: StoryHost = { var h = enter(nil, hasRoute: true, hasOpened: false); h.routeSeen(); return h }()
        XCTAssertEqual(gate.stage, .gate)
        var host = gate; host.endingRead(); host.roadSeen(); XCTAssertEqual(host, gate)
    }

    /// 回到前台会重读一次状态；故事里那几个函数在结尾这三步也不能把人带走。
    func testARefreshNeverMovesTheEnding() {
        for (name, run) in ended {
            let ending = enter(run, hasRoute: true, finished: true)
            var road = ending; road.endingRead()
            var passport = road; passport.roadSeen()
            for before in [ending, road, passport] {
                var host = before
                host.changed(run); host.closed(run); host.back(run); host.opened(run); host.openRoll(run); host.openStop(1, run); host.openSide(run); host.routeSeen(); host.gateOpened()
                XCTAssertFalse(host.next(run, chapters: chapters(run), finished: true))
                XCTAssertFalse(host.findRoll(chapters(run)))
                host.landed(snapshot(run), chapters: chapters(run), finished: true, hasOpened: true)
                XCTAssertEqual(host, before, "\(name) \(before.stage)")
            }
        }
    }

    /// 看完过的几段记在本机：再进从没看的那一步接。没开掷骰的局照旧从结局起。
    func testSeenPartsAreNotPlayedAgain() throws {
        let suite = "seen.\(UUID().uuidString)", defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let store = StorySeenDefaults(defaults), one = try XCTUnwrap(StoryPlaceScope(account: "7", run: "1")), other = try XCTUnwrap(StoryPlaceScope(account: "7", run: "2"))
        for (name, run) in ended {
            for (steps, want) in [(0, StoryHost.Stage.ending), (1, .road), (2, .passport)] {
                var host = enter(run, hasRoute: true, finished: true)
                if steps > 0 { host.endingRead() }
                if steps > 1 { host.roadSeen() }
                store.save(host.seen, one)
                XCTAssertNil(store.load(other), "换一局从头看")
                var again = StoryHost(); again.hasRoute = true
                again.landed(snapshot(run), chapters: chapters(run), finished: true, hasOpened: true, seen: store.load(one) ?? .init())
                XCTAssertEqual(again.stage, run == nil ? .ending : want, "\(name)：第 \(steps) 步退出")
            }
        }
    }
    /// 什么都没记到（换了手机、清过数据）：结局、路线、护照三步退出再进，都从结局接着。有没有路线照这一次的算。
    func testLeavingAfterTheEndingComesBackToTheEnding() {
        let left: [StoryHost.Stage] = [.ending, .road, .passport]
        for (name, run) in ended {
            for steps in 0...2 {
                var host = enter(run, hasRoute: true, finished: true)
                if steps > 0 { host.endingRead() }
                if steps > 1 { host.roadSeen() }
                XCTAssertEqual(host.stage, left[steps], name)
                var again = enter(run, hasRoute: false, finished: true)
                XCTAssertEqual(again.stage, .ending, "\(name)：第 \(steps) 步退出"); XCTAssertNil(again.cover)
                again.endingRead(); XCTAssertEqual(again.stage, .passport, "\(name)：这次没有路线")
            }
        }
    }

    /// 走到终点还没掷：退出再进还在故事里，按下去才掷。
    func testLeavingBeforeTheLastRollComesBackToTheStory() {
        for name in ["结尾可以掷", "绕过骰子那一站，直接掷结尾"] {
            let run = Samples.run(name)
            var host = enter(run, hasRoute: true)
            XCTAssertEqual(host.stage, .story, name); XCTAssertNil(host.cover, name); XCTAssertEqual(host.chapter, chapters(run).count - 1, name)
            XCTAssertTrue(host.next(run, chapters: chapters(run), finished: false)); XCTAssertEqual(host.cover, .roll(.end), name)
            let again = enter(run, hasRoute: true)
            XCTAssertEqual(again.stage, .story, name); XCTAssertNil(again.cover, "\(name)：掷骰那一层开着没掷就退出，不自己弹出来")
        }
    }

    /// 结尾掷了、没过，还没决定要不要重掷就退出：再进直接接着问。认了以后才进结局，再退再进就在结局。
    func testLeavingWhileAskedAboutTheLastReroll() throws {
        var local = LocalRun()
        try local.step(.start(pet: .peng)) { 14 }
        try local.step(.points(RunStats(hp: 4, sta: 6, luck: 4))) { 0 }
        for stop in 1...8 {
            try local.arrive(stop: stop, kind: "story", clean: false)
            if !local.run.zero.isEmpty { try local.step(.heal(what: "all", seq: local.run.heals.hp + local.run.heals.sta)) { 0 } }
            if stop == 3 { try local.step(.roll(.mid)) { 19 } }
        }
        let low = 1 + (local.run.stat?.luck ?? 0)
        try local.step(.roll(.end)) { low }
        XCTAssertEqual(local.run.phase, .ask, "这一掷该没过、还能重掷")
        var host = enter(local.run, hasRoute: true)
        XCTAssertEqual(host.stage, .story); XCTAssertEqual(host.cover, .roll(.end))
        host.endingRead(); XCTAssertEqual(host.stage, .story, "没定下来，进不了结局")
        try local.step(.accept(.end)) { 0 }
        host.closed(local.run); XCTAssertEqual(host.stage, .ending); XCTAssertNil(host.cover)
        host.endingRead(); XCTAssertEqual(host.stage, .road)
        XCTAssertEqual(enter(local.run, hasRoute: true).stage, .ending)
    }

    /// 再走一次、换了账号：从飞行重来，上一局有没有路线也不带过去。
    func testResetLeavesNothingOfTheEnding() {
        var host = enter(Samples.run("圆满"), hasRoute: true)
        host.endingRead(); host.roadSeen(); host.reset()
        XCTAssertEqual(host, StoryHost())
    }
}

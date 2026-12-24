import CheinRoute
import CoreGraphics
import Foundation
import XCTest

/// 票夹那一屏怎么等答复、怎么交给游玩页。只在 Mac 上编：Linux 没有 CGImage。
/// 等的时长只卡下限，上限放得很宽，机器慢也不会误报。
final class CheinGameLaunchTests: XCTestCase {
    private static let play = ["activityId": "7"]
    /// 远远大于任何一条用例该用的时间：真等了它，上限一定过不去。
    private static let forever = Duration.seconds(60), soon = Duration.seconds(10)

    @MainActor private func make(known: Bool?, ask: @escaping ([String: String]) async -> Bool? = { _ in nil }) -> CheinGameLaunch {
        let launch = CheinGameLaunch()
        launch.known = { _ in known }; launch.ask = ask
        return launch
    }
    @MainActor private func timed(_ launch: CheinGameLaunch, fill: Duration, patience: Duration) async -> (said: Bool, took: Duration) {
        let start = ContinuousClock.now
        let said = await launch.enters(Self.play, fill: fill, patience: patience)
        return (said, ContinuousClock.now - start)
    }
    /// 一像素的图；用 ticket 的横坐标认是哪一张。
    private func shot(_ mark: Double = 1) throws -> CheinGameLaunch.Shot {
        let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try XCTUnwrap(context.makeImage())
        return CheinGameLaunch.Shot(page: image, cover: image, ticket: CGRect(x: mark, y: 2, width: 3, height: 4), size: CGSize(width: 390, height: 844), scale: 3)
    }

    // MARK: 等答复

    @MainActor func testAKnownNoReturnsAtOnceAndNeverAsks() async {
        var asked = 0
        let launch = make(known: false) { _ in asked += 1; return true }
        let got = await timed(launch, fill: Self.forever, patience: Self.forever)
        XCTAssertFalse(got.said); XCTAssertEqual(asked, 0); XCTAssertLessThan(got.took, Self.soon)
    }

    @MainActor func testAKnownYesWaitsOnlyForTheFill() async {
        var asked = 0
        let launch = make(known: true) { _ in asked += 1; return false }
        let got = await timed(launch, fill: .milliseconds(80), patience: Self.forever)
        XCTAssertTrue(got.said); XCTAssertEqual(asked, 0)
        XCTAssertGreaterThanOrEqual(got.took, .milliseconds(80), "铺色要铺完"); XCTAssertLessThan(got.took, Self.soon)
    }

    /// 答复早到：还是把铺色铺完。
    @MainActor func testAnEarlyYesStillFinishesTheFill() async {
        var asked: [[String: String]] = []
        let launch = make(known: nil) { asked.append($0); return true }
        let got = await timed(launch, fill: .milliseconds(80), patience: Self.forever)
        XCTAssertTrue(got.said); XCTAssertEqual(asked, [Self.play], "问一次，问的就是这一局")
        XCTAssertGreaterThanOrEqual(got.took, .milliseconds(80)); XCTAssertLessThan(got.took, Self.soon)
    }

    /// 答复比铺色晚：等到它来，来了就走，不等满。
    @MainActor func testALateYesIsWaitedFor() async {
        let launch = make(known: nil) { _ in try? await Task.sleep(for: .milliseconds(150)); return true }
        let got = await timed(launch, fill: .milliseconds(20), patience: Self.forever)
        XCTAssertTrue(got.said); XCTAssertGreaterThanOrEqual(got.took, .milliseconds(150)); XCTAssertLessThan(got.took, Self.soon)
    }

    /// 问回来是没开、或者还是不知道：马上走老路，连铺色都不等。
    @MainActor func testANoOrADontKnowReturnsAtOnce() async {
        for answer in [false, nil] as [Bool?] {
            let launch = make(known: nil) { _ in answer }
            let got = await timed(launch, fill: Self.forever, patience: Self.forever)
            XCTAssertFalse(got.said); XCTAssertLessThan(got.took, Self.soon)
        }
    }

    /// 一直没答复：等满 `fill + patience` 就不等了。
    @MainActor func testGivesUpAfterFillAndPatience() async {
        let launch = make(known: nil) { _ in try? await Task.sleep(for: Self.forever); return true }
        let got = await timed(launch, fill: .milliseconds(60), patience: .milliseconds(90))
        XCTAssertFalse(got.said); XCTAssertGreaterThanOrEqual(got.took, .milliseconds(150)); XCTAssertLessThan(got.took, Self.soon)
    }

    /// 已知的毛病：问的那一头不理会取消时（`L19StoryRunEntry.ask` 等的是另一个 Task 的 value，正是这样），任务组要等它完，时限不起作用。
    /// 产品改好以后这条会因为「没有如期失败」变红，那时把 XCTExpectFailure 去掉。
    @MainActor func testGivesUpEvenWhenTheAnswerCannotBeCancelled() async {
        let launch = make(known: nil) { _ in await Task<Bool?, Never> { try? await Task.sleep(for: .seconds(3)); return true }.value }
        let got = await timed(launch, fill: .milliseconds(20), patience: .milliseconds(40))
        XCTAssertFalse(got.said, "过了时限的答复不算")
        XCTExpectFailure("CheinGameLaunch.enters：问不能取消时，等的时间超过 fill + patience") { XCTAssertLessThan(got.took, .milliseconds(1500)) }
    }

    /// 等的途中离开票夹：知道有、还在问、问的那头答了有，都算没有。
    @MainActor func testCancellingAnswersNo() async {
        for known in [true, nil] as [Bool?] {
            let launch = make(known: known) { _ in try? await Task.sleep(for: Self.forever); return true }
            let start = ContinuousClock.now
            let going = Task { await launch.enters(Self.play, fill: Self.forever, patience: Self.forever) }
            try? await Task.sleep(for: .milliseconds(50))
            going.cancel()
            let said = await going.value
            XCTAssertFalse(said); XCTAssertLessThan(ContinuousClock.now - start, Self.soon)
        }
    }

    // MARK: 交出去

    @MainActor func testTheShotIsTakenOnce() async throws {
        let launch = CheinGameLaunch()
        XCTAssertNil(launch.take(), "没拍过就没有")
        launch.hold(try shot(11), for: Self.play)
        let taken = try XCTUnwrap(launch.take())
        XCTAssertEqual(taken.shot.ticket, CGRect(x: 11, y: 2, width: 3, height: 4)); XCTAssertEqual(taken.shot.size, CGSize(width: 390, height: 844)); XCTAssertEqual(taken.shot.scale, 3)
        XCTAssertNil(launch.take(), "拿过就没了")
    }

    @MainActor func testANewShotReplacesTheOldOne() async throws {
        let launch = CheinGameLaunch()
        launch.hold(try shot(1), for: ["activityId": "7"]); launch.hold(try shot(2), for: ["activityId": "8"])
        let taken = try XCTUnwrap(launch.take())
        XCTAssertEqual(taken.shot.ticket.minX, 2); XCTAssertTrue(taken.fits(["activityId": "8"])); XCTAssertFalse(taken.fits(["activityId": "7"]))
        XCTAssertNil(launch.take())
    }

    @MainActor func testTheShotLapsesAfterFiveSeconds() async throws {
        let launch = CheinGameLaunch(), at = Date(timeIntervalSince1970: 1000)
        for (wait, isGood) in [(0.0, true), (4.5, true), (5.0, false), (3600.0, false)] {
            launch.hold(try shot(), for: Self.play, now: at)
            XCTAssertEqual(launch.take(now: at.addingTimeInterval(wait)) != nil, isGood, "\(wait) 秒")
            XCTAssertNil(launch.take(now: at), "作废的那张也扔掉了，不会再冒出来")
        }
    }

    @MainActor func testAnotherAccountGetsNothing() async throws {
        let launch = CheinGameLaunch()
        var who: String? = "a"
        launch.account = { who }
        for next in ["b", nil] as [String?] {
            who = "a"; launch.hold(try shot(), for: Self.play)
            who = next; XCTAssertNil(launch.take())
            who = "a"; XCTAssertNil(launch.take(), "换回来也没有了")
        }
        who = nil; launch.hold(try shot(), for: Self.play)
        who = "a"; XCTAssertNil(launch.take(), "没登录时拍的，登录后不算")
        launch.hold(try shot(), for: Self.play); XCTAssertNotNil(launch.take(), "同一个账号")
    }

    /// 只看 activityId、topicId；路由上多带的编号、标题不影响。
    @MainActor func testFitsOnlyTheSamePlay() async throws {
        let launch = CheinGameLaunch()
        @MainActor func taken(_ play: [String: String]) throws -> CheinGameLaunch.Taken { launch.hold(try shot(), for: play); return try XCTUnwrap(launch.take()) }
        let activity = try taken(["activityId": "7", "theme": "x"]), topic = try taken(["topicId": "7"])
        XCTAssertTrue(activity.fits(["activityId": "7"])); XCTAssertTrue(activity.fits(["activityId": "7", "id": "t1", "title": "最后一件失物"]))
        for other in [["activityId": "8"], ["topicId": "7"], ["activityId": "7", "topicId": "9"], ["id": "t1"], [:]] { XCTAssertFalse(activity.fits(other), "\(other)") }
        XCTAssertTrue(topic.fits(["topicId": "7"])); XCTAssertFalse(topic.fits(["activityId": "7"]))
    }

    // MARK: 没开掷骰的主题

    /// 照 `TicketViews` 里 `start()`、`finishLaunch()` 的先后抄的一遍，不是它本身：先看要不要走老路，不走才等、才拍。
    @MainActor private func tap(_ launch: CheinGameLaunch, fill: Duration) async throws -> (lifts: Bool, entered: Bool) {
        let lifts = launch.known(Self.play) == false
        guard !lifts, await launch.enters(Self.play, fill: fill, patience: Self.forever) else { return (lifts, false) }
        launch.hold(try shot(), for: Self.play)
        return (lifts, true)
    }

    /// 什么都没装时（预览、样例）就当没开。
    @MainActor func testNothingInstalledMeansTheOldWay() async throws {
        let launch = CheinGameLaunch(), got = try await tap(launch, fill: Self.forever)
        XCTAssertTrue(got.lifts); XCTAssertFalse(got.entered); XCTAssertNil(launch.take())
        let asked = await launch.ask(Self.play); XCTAssertEqual(asked, false)
    }

    @MainActor func testAThemeWithoutDiceKeepsTheOldWay() async throws {
        var asked = 0
        let known = make(known: false) { _ in asked += 1; return true }
        var got = try await tap(known, fill: Self.forever)
        XCTAssertTrue(got.lifts, "点下去就走老路"); XCTAssertFalse(got.entered); XCTAssertEqual(asked, 0); XCTAssertNil(known.take(), "不拿图")
        // 头一回还不知道，问回来是没开：也不拿图
        let fresh = make(known: nil) { _ in false }
        got = try await tap(fresh, fill: Self.forever)
        XCTAssertFalse(got.lifts); XCTAssertFalse(got.entered); XCTAssertNil(fresh.take())
        // 对照：开了的才有图
        let dice = make(known: true)
        got = try await tap(dice, fill: .milliseconds(10))
        XCTAssertFalse(got.lifts); XCTAssertTrue(got.entered); XCTAssertNotNil(dice.take())
    }
}

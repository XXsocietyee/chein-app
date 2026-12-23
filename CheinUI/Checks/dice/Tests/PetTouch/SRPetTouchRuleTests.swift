import XCTest
@testable import L22StoryRun

/// 和 node/PetTouch.mjs 同一批条目；数是从网页 play3d.js 跑出来的（vectors/PetTouch.json）。
final class SRPetTouchRuleTests: XCTestCase {
    private let peng = SRPetShape.of(.peng)
    private func tap(_ h: inout SRPetTouch, v: Double, u: Double = 0.1, at now: Double) -> [SRPetTouch.Act] { h.down(0, 0, now: now); return h.up(u: u, v: v, scale: 40, now: now + 0.06) }

    func testTapPartsAndCounts() {
        var h = SRPetTouch(shape: peng)
        XCTAssertEqual(tap(&h, v: 0.728, at: 0), [.tap(.head, times: 1, right: true)])
        XCTAssertEqual(tap(&h, v: 0.722, u: -0.1, at: 0.2), [.tap(.belly, times: 2, right: false)])
        XCTAssertEqual(tap(&h, v: 0.19, at: 0.4), [.tap(.foot, times: 3, right: true)])
        XCTAssertEqual(tap(&h, v: 0.5, at: 2.2), [.tap(.belly, times: 1, right: true)], "过了 1.6 秒从头数")
        XCTAssertEqual([1, 2, 3, 4, 9].map { SRPetTouch.topic(.belly, times: $0) }, [.poke, .again, .again, .lots, .lots])
        XCTAssertEqual(SRPetTouch.topic(.head, times: 7), .head); XCTAssertEqual(SRPetTouch.topic(.foot, times: 7), .foot)
    }
    /// 写死 0.74 的话，矮的两只头就点不到了。
    func testEveryPetCanBeTouchedEverywhere() {
        for pet in DGPet.allCases {
            let s = SRPetShape.of(pet)
            var h = SRPetTouch(shape: s)
            for (n, at, want) in [(0.95, 0.0, SRPetShape.Part.head), (0.5, 5, .belly), (0.08, 10, .foot)] { XCTAssertEqual(tap(&h, v: s.tall * n, at: at), [.tap(want, times: 1, right: true)], pet.rawValue) }
            XCTAssertTrue(SRPetTouch.isInside(u: 0, v: s.tall, shape: s)); XCTAssertFalse(SRPetTouch.isInside(u: s.half * 1.3, v: s.tall / 2, shape: s))
        }
        XCTAssertEqual(SRPetShape.of(.mashu).part(at: 0.6), .head)
    }
    func testRubbing() {
        var h = SRPetTouch(shape: peng), got: [SRPetTouch.Act] = []
        h.down(0, 0, now: 0)
        for i in 1..<30 { got += h.move(i % 2 == 1 ? 20 : -20, 0, inside: true, now: Double(i) * 0.02) }
        XCTAssertEqual(got, [.rubBegan, .rubbed, .rubbed, .rubbed, .rubPurr, .rubbed, .rubbed, .rubbed])
        XCTAssertEqual(h.hold(now: 5), [], "摸着就不会被拎起来")
        XCTAssertEqual(h.up(u: 0, v: 0.5, scale: 40, now: 5), [.rubEnded])
        h.down(0, 0, now: 6)
        for i in 1..<30 { XCTAssertEqual(h.move(i % 2 == 1 ? 20 : -20, 0, inside: false, now: 6 + Double(i) * 0.02), [], "手在外面不算摸") }
        XCTAssertEqual(h.up(u: 0, v: 0.5, scale: 40, now: 7), [], "挪远了松手也不算点")
    }
    func testLiftAndThrow() {
        var h = SRPetTouch(shape: peng)
        h.down(0, 0, now: 0)
        XCTAssertEqual(h.hold(now: 0.33), []); XCTAssertEqual(h.hold(now: 0.34), [.lifted]); XCTAssertEqual(h.hold(now: 1), [])
        for i in 1...6 { _ = h.move(Double(i) * 2, Double(i) * -14, inside: true, now: 1 + Double(i) * 0.016) }
        guard case .dropped(let side, let away, let up)? = h.up(u: 0, v: 0.5, scale: 603 / 14.6, now: 1.1).first else { return XCTFail() }
        XCTAssertEqual(side, 3.027, accuracy: 0.01); XCTAssertEqual(away, 19.07, accuracy: 0.02); XCTAssertEqual(up, 14.83, accuracy: 0.02)
        h.down(0, 0, now: 2); _ = h.hold(now: 3)
        for i in 1...6 { _ = h.move(Double(i) * 90, Double(i) * -90, inside: true, now: 3 + Double(i) * 0.016) }
        XCTAssertEqual(h.up(u: 0, v: 0.5, scale: 40, now: 3.1), [.dropped(side: 14, away: 26, up: 22)], "最快就这么快")
        h.down(0, 0, now: 4); _ = h.hold(now: 5); _ = h.move(0, -100, inside: true, now: 5)
        XCTAssertEqual(h.up(u: 0, v: 0.5, scale: 40, now: 6), [.dropped(side: 0, away: 0, up: 0)], "停住再松手是放下")
        h.down(0, 0, now: 7); _ = h.move(11, 0, inside: true, now: 7.1); XCTAssertEqual(h.hold(now: 8), [], "挪过了就不拎")
    }
    func testCancelAndBadNumbers() {
        var h = SRPetTouch(shape: peng)
        XCTAssertEqual(h.up(u: 0, v: 0.5, scale: 40, now: 0), []); XCTAssertEqual(h.cancel(), [])
        h.down(0, 0, now: 0); XCTAssertEqual(h.move(.nan, 0, inside: true, now: 0.1), []); XCTAssertEqual(h.point.x, 0); XCTAssertEqual(h.cancel(), []); XCTAssertFalse(h.isDown)
        h.down(0, 0, now: 1); _ = h.hold(now: 2); XCTAssertEqual(h.cancel(), [.dropped(side: 0, away: 0, up: 0)])
    }
    func testStoryPageSharesTheFinger() {
        XCTAssertEqual(SRPetClaim.of(dx: 0, dy: 30, elapsed: 0.05, place: .stage), .pet)
        XCTAssertEqual(SRPetClaim.of(dx: 0, dy: 4, elapsed: 0.1, place: .page), .waiting); XCTAssertEqual(SRPetClaim.of(dx: 0, dy: 4, elapsed: 0.4, place: .page), .pet)
        XCTAssertEqual(SRPetClaim.of(dx: 9, dy: 3, elapsed: 0.05, place: .page), .pet); XCTAssertEqual(SRPetClaim.of(dx: 2, dy: 12, elapsed: 0.05, place: .page), .page)
        XCTAssertEqual(SRPetClaim.of(dx: 2, dy: 9, elapsed: 0.3, place: .page), .pet)
        var h = SRPetTouch(shape: peng, place: .page)
        h.down(0, 0, now: 0); for i in 1...12 { XCTAssertEqual(h.move(Double(i) * 10, 0, inside: true, now: Double(i) * 0.01), []) }
        XCTAssertEqual(h.up(u: 0, v: 0.5, scale: 40, now: 0.2), [.swiped(right: true)], "一把划过去是收起，来回才是摸")
        h.down(0, 0, now: 1); var got: [SRPetTouch.Act] = []
        for i in 1..<9 { got += h.move(i % 2 == 1 ? 20 : -20, 0, inside: true, now: 1 + Double(i) * 0.02) }
        XCTAssertEqual(got, [.rubBegan, .rubbed])
    }

    /// 网页里往上甩出去那一次：从哪、多快、第几步在哪。
    func testFlightMatchesTheWeb() {
        var f = SRPetFlight(from: DGGround(distance: 14.6, x: 0), height: 5.171646, side: 0, away: 18.304478, up: 14.236816, floats: false), steps = 0
        while !f.step(1 / 240) { steps += 1; if steps == 264 { XCTAssertEqual(f.spot.distance, 34.734925, accuracy: 0.001); XCTAssertEqual(f.height, 0.184226, accuracy: 0.02) }; if steps > 2000 { return XCTFail() } }
        XCTAssertEqual(SRPetFlight.landing(peak: f.peak, fromHome: f.spot.distance - 14.6), .fly)
    }
    func testLightInStarsAndSameAtAnyFrameRate() {
        func time(_ floats: Bool, _ fps: Double) -> (Double, Double) { var f = SRPetFlight(from: DGGround(distance: 14.6, x: 0), height: 5, side: 3, away: 10, up: 9, floats: floats), t = 0.0; while !f.step(1 / fps) { t += 1 / fps; if t > 20 { break } }; return (t, f.spot.distance) }
        XCTAssertGreaterThan(time(true, 60).0, time(false, 60).0 * 1.4)
        XCTAssertEqual(time(false, 30).1, time(false, 120).1, accuracy: 0.1)
        var still = SRPetFlight(from: DGGround(distance: 14.6, x: 0), height: 0, side: 0, away: 0, up: 0, floats: true)
        XCTAssertTrue(still.step(1 / 60)); XCTAssertEqual(still.height, 0)
    }
    func testLandings() {
        XCTAssertEqual(SRPetFlight.landing(peak: 8, fromHome: 1), .drop); XCTAssertEqual(SRPetFlight.landing(peak: 8, fromHome: 9), .fly); XCTAssertEqual(SRPetFlight.landing(peak: 2, fromHome: 0), .land)
        XCTAssertEqual(SRPetFlight.show(.drop).clip, .sad); XCTAssertEqual(SRPetFlight.show(.fly).clip, .poke); XCTAssertEqual(SRPetFlight.show(.land).seconds, 0.9)
    }

    func testWandersThenComesBack() {
        let home = DGGround(distance: 14.6, x: 0)
        var random = DGRandom(seed: 3), trips = 0, waited = 0.0
        for _ in 0..<400 {
            var r = SRPetRoam(now: 0), t = 0.0, act: SRPetRoam.Act?
            while act == nil, t < 39 { t += 1 / 30; act = r.tick(now: t, dt: 1 / 30, spot: home, home: home, isWalking: false, reduced: false, using: &random) }
            guard case .walk(let to, let speed)? = act else { continue }
            trips += 1; waited += t - 5
            XCTAssertGreaterThan(t, 5); XCTAssertEqual(speed, 24); XCTAssertTrue((17.6..<29.6).contains(to.distance)); XCTAssertLessThanOrEqual(abs(to.x), 4.5)
            XCTAssertNil(r.tick(now: t, dt: 0.03, spot: to, home: home, isWalking: true, reduced: false, using: &random))
            XCTAssertEqual(r.tick(now: t, dt: 0.03, spot: to, home: home, isWalking: false, reduced: false, using: &random), .sniff(seconds: 1.3))
            XCTAssertNil(r.tick(now: t + 1.2, dt: 0.03, spot: to, home: home, isWalking: false, reduced: false, using: &random))
            guard case .walk(let back, _)? = r.tick(now: t + 1.31, dt: 0.03, spot: to, home: home, isWalking: false, reduced: false, using: &random) else { XCTFail(); continue }
            XCTAssertEqual(back, home)
        }
        XCTAssertGreaterThan(trips, 370); XCTAssertEqual(waited / Double(trips), 7.7, accuracy: 1.8)
    }
    func testFallsAsleepAndWakes() {
        let home = DGGround(distance: 14.6, x: 0)
        var r = SRPetRoam(now: 0), random = DGRandom(seed: 5), t = 0.0, slept: Double?
        while t < 60 { t += 0.1; if let act = r.tick(now: t, dt: 0.1, spot: home, home: home, isWalking: false, reduced: true, using: &random) { XCTAssertEqual(act, .sleep, "减弱动态不溜达"); slept = slept ?? t } }
        XCTAssertEqual(slept ?? 0, 40.1, accuracy: 0.15); XCTAssertTrue(r.touched(now: 61)); XCTAssertFalse(r.touched(now: 62))
    }
    func testTalkTakesTurns() {
        var talk = SRPetTouchTalk()
        XCTAssertEqual(talk.line(.head, pet: .peng, now: 0), "嘿，别压角。"); XCTAssertNil(talk.line(.foot, pet: .peng, now: 0.5)); XCTAssertEqual(talk.line(.lift, pet: .peng, now: 0.6), "飞起来了！")
        XCTAssertEqual(talk.line(.head, pet: .peng, now: 2), "头发乱了！"); XCTAssertEqual(talk.line(.head, pet: .peng, now: 3), "嘿，别压角。")
        for t in SRPetTopic.allCases { XCTAssertFalse(SRPetTouchTalk.lines(t).isEmpty); for l in SRPetTouchTalk.lines(t) { for p in DGPet.allCases { XCTAssertFalse(l.contains(p.name)) } } }
    }
    /// 点头、连戳时五只各说各的，和定稿一样。
    func testEachPetTalksAboutItself() {
        for (pet, head, lots) in [(DGPet.peng, "嘿，别压角。", "再戳我就掉毛了。"), (.douya, "嘿，别碰眼睛。", "再戳我就缩起来了。"), (.gudu, "嘿，别拽我的灯。", "再戳我就冒泡了。"), (.mashu, "嘿，别揪耳朵。", "再戳我就扁了。"), (.mian, "嘿，别压角。", "再戳我就掉毛了。")] {
            var talk = SRPetTouchTalk(); XCTAssertEqual(talk.line(.head, pet: pet, now: 0), head)
            _ = talk.line(.again, pet: pet, now: 1); XCTAssertEqual(talk.line(.again, pet: pet, now: 2), lots)
        }
    }
    /// 扔远了走回来：和网页一步步走（每秒 max(20, 离家 × 2.6)）用的时间一样。
    func testWalksHomeAsFastAsTheWeb() {
        for gap in [1.7, 5, 8, 15, 30] {
            var left = gap, t = 0.0, took = 0.0, legs = SRPetWalk(at: DGGround(distance: 30 + gap, x: 0))
            while left > 1e-3 { left -= min(left, max(20, left * 2.6) / 1000); t += 0.001 }
            legs.goHome(to: DGGround(distance: 30, x: 0))
            while legs.isWalking, took < 5 { legs.step(1 / 240.0); took += 1 / 240.0 }
            XCTAssertEqual(took, t, accuracy: 0.03, "离家 \(gap)"); XCTAssertEqual(legs.spot.distance, 30)
        }
    }
}

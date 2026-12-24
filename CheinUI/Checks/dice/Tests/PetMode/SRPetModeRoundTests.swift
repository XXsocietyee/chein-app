import XCTest
@testable import L22StoryRun

/// 时间自己走，宠物用真的 SRPetWalk 当腿。
final class SRPetModeRoundTests: XCTestCase {
    private struct Result { var win: Bool?, at = 0.0, round: any SRPetModeRound }
    private func play(_ game: SRPetModeGame, object: String = "radio", count: Int? = nil, need: Int? = nil, level: Int = 0, width: Double = 393, height: Double = 852, seed: UInt64 = 7, seconds: Double = 90,
                      drive: (inout any SRPetModeRound, Double) -> Void = { _, _ in }) throws -> Result {
        let stop = SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: true, object: object, part: "knob", game: game.rawValue), count: count, need: need)
        var r = try XCTUnwrap(SRPetModeRounds.make(stop, camera: DGCamera(width: width, height: height), level: level, seed: seed)), walk = SRPetWalk(at: r.start)
        r.base.pet = walk.spot; r.begin()
        for i in 1...Int(60 * seconds) {
            r.base.pet = walk.spot; r.step(1 / 60.0); drive(&r, Double(i) / 60)
            for s in r.base.drain() {
                switch s {
                case .walk(let to, let speed): walk.go(to: to, speed: speed)
                case .put(let at): walk.jump(to: at)
                case .end(let win): return Result(win: win, at: Double(i) / 60, round: r)
                default: break
                }
            }
            walk.step(1 / 60.0)
        }
        return Result(win: nil, round: r)
    }

    func testTurnMatchesTheWeb() throws {
        for (w, at) in [(3, 5.417), (4, 5.233), (6, 5.133), (9, 5.083), (10.5, 5.083), (12, nil)] as [(Double, Double?)] {
            let c = DGCamera(width: 393, height: 852).project(DGGround(distance: 22.5, x: 3.9), height: 2.6)
            let out = try play(.turn, seconds: 40) { r, t in let x = c.x + cos(w * t) * 60, y = c.y + sin(w * t) * 60; if t < 0.02 { r.down(x, y) } else { r.move(x, y) } }
            XCTAssertEqual(out.win, at == nil ? nil : true, "\(w)"); if let at { XCTAssertEqual(out.at, at, accuracy: 0.06) }
        }
    }
    func testStrikeMatchesTheWeb() throws {
        for (taps, hits, win) in [([1.64, 5.25, 8.87], 3, true), ([1.65, 4.2, 6.8, 9.3], 1, nil), ([1, 2.2, 3.4, 4.6], 0, false), ([1.63, 3.5, 5.4, 7.2, 9], 1, false)] as [([Double], Int, Bool?)] {
            var i = 0
            let out = try play(.strike, seconds: 20) { r, t in if i < taps.count, t >= taps[i] { i += 1; r.down(0, 0) } }
            XCTAssertEqual(out.win, win); XCTAssertEqual((out.round as? SRPetModeStrike)?.hits, hits)
        }
    }
    func testTossMatchesTheWeb() throws {
        for (vx, vy, landed) in [(0, 0.3, 0), (0, 1, 4), (0.1, 1, 4), (0.35, 1, 0), (0.9, 1, 0), (-0.35, 1.4, 0), (0, 4, 4), (0, 4.6, 0)] as [(Double, Double, Int)] {
            var ready = 0, k = 0
            let out = try play(.toss, object: "mailbox", count: 7, seconds: 40) { r, _ in
                guard let t = r as? SRPetModeToss, t.isReady, t.flight == nil else { ready = 0; k = 0; return }
                ready += 1; guard ready >= 3 else { return }
                let n = k % 7, x = 196 + vx * Double(n) * 1000 / 60, y = 700 - vy * Double(n) * 1000 / 60
                k += 1; if n == 0 { r.down(x, y) } else if n == 6 { r.up(x, y) } else { r.move(x, y) }
            }
            XCTAssertEqual(out.win, landed == 4, "\(vx) \(vy)"); XCTAssertEqual((out.round as? SRPetModeToss)?.landed, landed); XCTAssertEqual(out.at, 4.917, accuracy: 0.2)
        }
    }
    func testCodeByPressing() throws {
        var held = 0.0
        let good = try play(.code, seconds: 60) { r, t in
            guard let c = r as? SRPetModeCode, c.state == .you else { held = 0; return }
            if held == 0 { r.down(0, 0); held = t } else if t - held > (c.beats[c.at] ? 0.3 : 0.1) { r.up(0, 0); held = 0 }
        }
        XCTAssertEqual(good.win, true)
        let bad = try play(.code, seconds: 60) { r, _ in guard var c = r as? SRPetModeCode, c.state == .you else { return }; c.answer(!c.beats[c.at]); r = c }
        XCTAssertEqual(bad.win, false)
    }
    /// 旁白：不拖、不看、不卡时间，每一种都赢得了。
    func testEveryGameCanBeWonWithoutDragging() throws {
        let screens: [(Double, Double)] = [(375, 667), (393, 852), (402, 874), (440, 956)]
        for game in SRPetModeGame.allCases where !game.isKit && game != .ask {
            for level in 0..<3 {
                for (w, h) in screens {
                    var won = false, seed: UInt64 = 1
                    while !won, seed <= (game == .dice || game == .d20 ? 40 : 6) {
                        var next = 0.0
                        won = try play(game, object: "gramo", need: 8, level: level, width: w, height: h, seed: seed) { r, t in
                            guard t > next else { return }
                            if let l = r as? SRPetModeLight, l.state != .count { return }
                            next = t + (game == .catch ? 0.1 : game == .light ? 0.05 : 0.45); r.assist()
                        }.win == true
                        seed += 1
                    }
                    XCTAssertTrue(won, "\(game) \(level) \(w)")
                }
            }
        }
    }
    func testDoingNothingNeverWins() throws {
        for game in SRPetModeGame.allCases where !game.isKit && game != .ask { XCTAssertNotEqual(try play(game, count: 10, seconds: 60).win, true, "\(game)") }
        XCTAssertEqual(try play(.light) { r, _ in r.hold(true) }.win, false)
    }
    /// 台上的东西都有数，不会画到天外去；一局下来也不会越攒越多。
    func testStageStaysSane() throws {
        for game in SRPetModeGame.allCases where !game.isKit && game != .ask {
            _ = try play(game, count: 20, seconds: 20) { r, t in
                if Int(t * 60) % 30 == 0 { r.assist() }
                XCTAssertLessThanOrEqual(r.items.count, 24)
                for i in r.items { XCTAssertTrue(i.spot.x.isFinite && i.spot.distance > 1 && i.height.isFinite && i.scale.isFinite && i.alpha >= 0 && i.alpha <= 1.001) }
            }
        }
    }
    func testKitsAndUnknownGamesAreNotRounds() {
        let c = DGCamera(width: 393, height: 852)
        for g in ["unpack", "ask", "乱写"] { XCTAssertNil(SRPetModeRounds.make(SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: true, game: g)), camera: c, level: 0, seed: 1)) }
    }

    /// 手和飞的规则在宠物本体里，这几条是从这边搬过去接着过的。
    func testHand() {
        var h = SRPetTouch(shape: .of(.peng))
        h.down(0, 0, now: 0); XCTAssertEqual(h.up(u: 0.1, v: 0.9, scale: 30, now: 0.1), [.tap(.head, times: 1, right: true)])
        h.down(0, 0, now: 0.5); XCTAssertEqual(h.up(u: -0.1, v: 0.5, scale: 30, now: 0.6), [.tap(.belly, times: 2, right: false)])
        h.down(0, 0, now: 9)
        var acts: [SRPetTouch.Act] = []
        for i in 1..<80 { acts += h.move(Double(i % 2) * 20, 0, inside: true, now: 9 + Double(i) / 60) }
        XCTAssertTrue(acts.contains(.rubBegan) && acts.contains(.rubPurr)); XCTAssertEqual(h.hold(now: 20), []); XCTAssertEqual(h.up(u: 0, v: 0.5, scale: 30, now: 20), [.rubEnded])
        h.down(0, 0, now: 30); XCTAssertEqual(h.hold(now: 30.2), []); XCTAssertEqual(h.hold(now: 30.4), [.lifted]); _ = h.move(0, -90, inside: true, now: 30.5)
        guard case .dropped(_, let away, let up)? = h.up(u: 0, v: 0.5, scale: 30, now: 30.5).first else { return XCTFail("没扔出去") }
        XCTAssertGreaterThan(away, 0); XCTAssertGreaterThan(up, 0)
        XCTAssertEqual([1, 2, 3, 4].map { SRPetTouch.topic(.belly, times: $0) }, [.poke, .again, .again, .lots])
    }
    func testBallAndFlightComeDown() {
        for floats in [true, false] {
            var b = SRPetModeBall(side: 0.5, up: 1.2, floats: floats), hits = 0
            for _ in 0..<900 { if b.step(1 / 60.0) > 0 { hits += 1 } }
            XCTAssertGreaterThan(hits, 0); XCTAssertEqual(b.height, SRPetModeBall.radius, accuracy: 0.01); XCTAssertLessThanOrEqual(b.spot.distance, 90)
            var f = SRPetFlight(from: DGGround(distance: 13, x: 0), height: 5, side: 3, away: 10, up: 9, floats: floats), landed = false
            for _ in 0..<600 where !landed { landed = f.step(1 / 60.0) }
            XCTAssertTrue(landed); XCTAssertEqual(f.height, 0)
        }
        XCTAssertEqual(SRPetFlight.landing(peak: 8, fromHome: 1), .drop); XCTAssertEqual(SRPetFlight.landing(peak: 8, fromHome: 9), .fly); XCTAssertEqual(SRPetFlight.landing(peak: 2, fromHome: 1), .land)
    }
}

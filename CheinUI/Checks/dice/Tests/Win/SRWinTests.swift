import XCTest
@testable import L22StoryRun

final class SRWinTests: XCTestCase {
    private func card(_ n: Int, _ total: Int, _ passed: Bool, lucky: Bool = false) -> DGReceipt {
        DGReceipt(natural: n, total: total, passed: passed, lucky: lucky, critical: n == 20, rerolled: false, after: DGStats(hp: 3, stamina: 5, luck: 0))
    }
    private func each(_ body: (SRWinTier, DGRollKind, Int, Int, Double, Bool, SRWinPlan) -> Void) {
        for (kind, need) in [(DGRollKind.first, 11), (.mid, 16), (.end, 22)] { for tier in SRWinTier.allCases {
            let totals: [Int] = switch tier { case .edge: [need, need + 1]; case .win: [need + 2, need + 5]; case .big: [need + 6]; case .crit: [20]; case .near: [need - 1, need - 2]; case .far: [1, need - 3]; case .lucky: [1, 5] }
            for total in totals { for step in 0...20 { for reroll in tier.passed ? [false] : [false, true] { for leaped in tier == .edge || tier == .win ? [false, true] : [false] {
                let elapsed = Double(step) / 10
                body(tier, kind, total, need, elapsed, reroll, .make(tier: tier, kind: kind, total: total, need: need, elapsed: elapsed, canReroll: reroll, reduced: false, leaped: leaped))
            } } } }
        } }
    }

    func testTierBoundaries() {
        for (total, passed, want) in [(16, true, SRWinTier.edge), (17, true, .edge), (18, true, .win), (21, true, .win), (22, true, .big), (15, false, .near), (14, false, .near), (13, false, .far), (1, false, .far)] {
            XCTAssertEqual(SRWinTier.of(receipt: card(9, total, passed), need: 16), want, "\(total)")
        }
        XCTAssertEqual(SRWinTier.of(receipt: card(20, 20, true), need: 30), .crit)
        XCTAssertEqual(SRWinTier.of(receipt: card(2, 2, true, lucky: true), need: 16), .lucky)
    }

    func testNeverLongerThanTheLimit() {
        each { tier, kind, total, _, elapsed, reroll, plan in
            XCTAssertLessThanOrEqual(plan.continueAt, 3.85 + 1e-9, "\(tier) \(kind) \(total) \(elapsed)")
            XCTAssertLessThanOrEqual(elapsed + plan.duration, 3.85 + 1e-9, "\(tier) \(kind) \(total) \(elapsed)")
            XCTAssertGreaterThanOrEqual(plan.tail, 0.5 - 1e-9)
            XCTAssertLessThan(plan.release, plan.duration)
        }
        // 网页上开局的险胜和掷出 20 会超过 4 秒，这里单独钉住。
        for (tier, total) in [(SRWinTier.edge, 12), (.crit, 20)] { for step in 0...20 {
            XCTAssertLessThanOrEqual(SRWinPlan.make(tier: tier, kind: .first, total: total, need: 11, elapsed: Double(step) / 10, canReroll: false, reduced: false).continueAt, 3.85)
        } }
    }

    /// 时间够用时，和网页的时间表一个数不差（毫秒，照 win.js 手算）。
    func testMatchesTheWebWhenThereIsRoom() {
        let p = SRWinPlan.make(tier: .edge, kind: .first, total: 11, need: 11, elapsed: 0.38, canReroll: false, reduced: false)
        XCTAssertEqual(p.touch * 1000, 420 * (9.0 / 11 + 0.25) + 460, accuracy: 0.01)
        XCTAssertEqual(p.release * 1000, 420 * (9.0 / 11 + 0.25) + 460 + 260, accuracy: 0.01)
        XCTAssertEqual(p.stop, 0.09); XCTAssertEqual(p.tail, 1.625)
        let far = SRWinPlan.make(tier: .far, kind: .mid, total: 8, need: 16, elapsed: 0.72, canReroll: true, reduced: false)
        XCTAssertEqual(far.release * 1000, (380 * 0.65 + 90) * 0.74, accuracy: 0.01)
        XCTAssertEqual(far.tail, 0.95)
    }

    func testLight() {
        each { tier, _, total, need, _, reroll, plan in
            let steps = 200, values = (0...steps).map { plan.lit(at: plan.duration * Double($0) / Double(steps)) }
            XCTAssertEqual(values[0], 0, accuracy: 1e-9)
            XCTAssertTrue(values.allSatisfy { $0 >= -1e-9 && $0 <= Double(need) + 1e-9 })
            if tier.passed {
                XCTAssertEqual(values.last!, Double(need), accuracy: 1e-6, "赢了一定亮到头 \(tier) \(total)")
                XCTAssertEqual(plan.lit(at: plan.release), Double(need), accuracy: 1e-6)
                if tier != .lucky { for (a, b) in zip(values, values.dropFirst()) { XCTAssertGreaterThanOrEqual(b, a - 1e-9) } }
            } else {
                XCTAssertLessThan(values.max()!, Double(need), "输了一定不到头")
                XCTAssertEqual(plan.lit(at: plan.touch - 1e-6), Double(total), accuracy: 0.02)
                XCTAssertEqual(values.last!, Double(total), accuracy: 1e-6, "断在那儿，不退")
            }
        }
    }

    func testPathIsCountableAndOnScreen() {
        for (w, h) in [(375.0, 667.0), (390, 844), (402, 874), (440, 956)] { for need in [11, 16, 22, 30] { for push in [-6.0, 0, 0.5] { for mineX in [0.38, 0.5, 0.62] {
            var camera = DGCamera(width: w, height: h); camera.push = push
            let D = camera.distance(atScreenY: camera.line(0.93)), F = camera.distance(atScreenY: camera.line(0.4))
            func die(_ spot: DGGround, _ r: Double) -> (x: Double, y: Double, radius: Double) { let p = camera.project(spot, height: r); return (p.x, p.y, r * p.scale) }
            let mine = die(DGGround(distance: D, x: (mineX - 0.5) * w / camera.scale(at: D)), 1.8), his = die(DGGround(distance: F - 5, x: 0.25 * w * (F - 5) / camera.focal), 1.8)
            let cells = SRWinPath.make(from: mine, to: his, need: need, camera: camera, petX: w * 0.4)
            let name = "\(w) \(need) \(push) \(mineX)"
            XCTAssertEqual(cells.count, need, name)
            XCTAssertTrue(cells.allSatisfy { $0.x >= 0 && $0.x <= w && $0.y >= 0 && $0.y <= h }, name)
            let gaps = zip(cells, cells.dropFirst()).map { hypot($0.x - $1.x, $0.y - $1.y) }
            XCTAssertGreaterThan(gaps.min()!, 4, name)
            XCTAssertLessThan(gaps.max()! / gaps.min()!, 1.35, name)
            for c in cells { XCTAssertGreaterThan(hypot(c.x - mine.x, c.y - mine.y), mine.radius, name); XCTAssertGreaterThan(hypot(c.x - his.x, c.y - his.y), his.radius, name) }
        } } } }
    }

    func testGroundRoundTrip() {
        var camera = DGCamera(width: 390, height: 844); camera.push = -3; camera.pan = 1.2
        let p = camera.project(DGGround(distance: 22, x: 2)), g = SRWinPath.ground(camera, x: p.x, y: p.y)
        XCTAssertEqual(g.distance, 22, accuracy: 0.001); XCTAssertEqual(g.x, 2, accuracy: 0.001)
    }

    func testPetActsInOrderAndInTime() {
        each { tier, kind, total, _, elapsed, reroll, plan in
            let cues = SRWinPetCue.make(plan: plan, kind: kind, distance: 14), name = "\(tier) \(kind) \(total) \(elapsed)"
            XCTAssertEqual(cues.map(\.at), cues.map(\.at).sorted(), name)
            XCTAssertLessThanOrEqual(cues.last!.at, plan.duration, name)
            for cue in cues { if let f = cue.frame { XCTAssertLessThan(f, 32) } }
            if tier.passed { XCTAssertEqual(cues.last?.clip, .sad, name); XCTAssertFalse(cues.contains { $0.at >= plan.release && $0.clip == .cheer }, name) }
            else if reroll { XCTAssertFalse(cues.contains { $0.clip == .cheer }, "还能重掷，先别得意") }
            else if kind == .end { XCTAssertTrue(cues.contains { $0.clip == .cheer }, name) }
            else { XCTAssertEqual(cues.first { $0.clip == .talk }?.at, SRWinWord.talk, "张嘴和那一句同时 \(name)"); XCTAssertFalse(cues.contains { $0.clip == .cheer }, name) }
        }
    }

    func testPetNeverBlocksItsDie() {
        XCTAssertEqual(SRWinPetCue.clear(pet: DGGround(distance: 10, x: 2), die: DGGround(distance: 14, x: 3)).distance, 14.4, accuracy: 1e-9)
        XCTAssertEqual(SRWinPetCue.clear(pet: DGGround(distance: 20, x: 2), die: DGGround(distance: 14, x: 3)), DGGround(distance: 20, x: 2))
    }

    func testReducedMotionShowsTheResultLongEnough() {
        for tier in SRWinTier.allCases {
            let total = tier.passed ? tier == .lucky ? 2 : 16 : 12
            let plan = SRWinPlan.make(tier: tier, kind: .mid, total: total, need: 16, elapsed: 0.4, canReroll: false, reduced: true)
            XCTAssertEqual(plan.release, 0); XCTAssertGreaterThanOrEqual(plan.duration, 1.7)
            XCTAssertEqual(plan.lit(at: 0), tier.passed ? 16 : 12)
            XCTAssertEqual(SRWinPetCue.make(plan: plan, kind: .mid, distance: 14).map(\.clip), [tier.passed ? .sad : .talk])
        }
    }

    /// 一格图里的位置：站直的时候脚在底边上面一点，歪、压、跳、翻都跟着。
    func testPetPose() {
        let camera = DGCamera(width: 390, height: 844), spot = DGGround(distance: 28, x: -2.5)
        for pet in DGPet.allCases {
            let shape = SRPetShape.of(pet), place = SRPetPlace.make(camera: camera, spot: spot, tall: 11, body: SRPetBody(), shape: shape), pose = SRWinPetPose.make(place: place, tall: 11, scale: camera.scale(at: 28), flipped: false)
            XCTAssertEqual(pose.height, 11 * 560 / 330, accuracy: 1e-6); XCTAssertEqual(pose.width, 11 * 560 / 330, accuracy: 1e-6); XCTAssertEqual(pose.lift, 0, accuracy: 1e-6)
            let foot = pose.at(dx: 0, up: 0)
            XCTAssertEqual(foot.u, 0.5, accuracy: 1e-6); XCTAssertEqual(foot.v, 64.0 / 560, accuracy: 1e-6)
            // 图没到时顶上去的那个：在格子里，宽窄高矮各不相同。
            let stand = SRWinPetPose.stand(shape)
            XCTAssertTrue(stand.allSatisfy { $0.u - $0.ru > 0 && $0.u + $0.ru < 1 && $0.v - $0.rv > 0 && $0.v + $0.rv < 1 }, "\(pet)")
        }
        XCTAssertEqual(Set(DGPet.allCases.map { SRWinPetPose.stand(.of($0))[0].ru }).count, 5)
        var pose = SRWinPetPose(width: 16, height: 17, tall: 11)
        let right = pose.at(dx: 4, up: 3).u
        pose.flipped = true; XCTAssertEqual(pose.at(dx: 4, up: 3).u, 1 - right, accuracy: 1e-9)
        pose.flipped = false; pose.lift = 2; XCTAssertEqual(pose.at(dx: 0, up: 2).v, 64.0 / 560, accuracy: 1e-9, "跳起来，影子也离开脚下")
        pose.lift = 0; pose.scaleY = 0.5; XCTAssertEqual(pose.at(dx: 0, up: 3).v, SRWinPetPose(width: 16, height: 17, tall: 11).at(dx: 0, up: 6).v, accuracy: 1e-9)
        pose.scaleY = 1; pose.tilt = 0.3; XCTAssertLessThan(pose.at(dx: 0, up: 10).u, 0.5, "头往右歪，正中间对着的就是图的左边")
    }

    /// 宠物那几下震动和网页在同一处；欢呼那一跳不震。
    func testPetCueBuzz() {
        each { tier, kind, total, _, elapsed, reroll, plan in
            let cues = SRWinPetCue.make(plan: plan, kind: kind, distance: 14), felt = cues.compactMap(\.buzz)
            if tier.passed { XCTAssertEqual(felt.first, .startle); XCTAssertEqual(felt.contains(.petPoke), cues.contains { $0.clip == .poke }) }
            else { XCTAssertEqual(felt, kind == .end && !reroll ? [.giveWarm] : [], "\(tier) \(kind) \(total) \(elapsed)") }
            XCTAssertTrue(cues.filter { $0.hop > 0 }.allSatisfy { $0.buzz == nil })
        }
    }
}

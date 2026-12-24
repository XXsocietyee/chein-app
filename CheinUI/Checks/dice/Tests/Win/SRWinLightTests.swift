import XCTest
@testable import L22StoryRun

final class SRWinLightTests: XCTestCase {
    private struct Show { var look: DGLook, kind: DGRollKind, tier: SRWinTier, need: Int, plan: SRWinPlan, full: Bool, name: String }

    private func totals(_ tier: SRWinTier, _ need: Int) -> [Int] {
        switch tier {
        case .edge: [need, need + 1]
        case .win: [need + 2, need + 5]
        case .big: [need + 6]
        case .crit: [20]
        case .near: [need - 1, need - 2]
        case .far: [1, need - 3]
        case .lucky: [1, 5]
        }
    }

    /// 四主题 × 七档 × 三场 × 前面用掉 0～2 秒 × 还能不能重掷 × 满不满五颗。
    private func each(_ body: (Show) -> Void) {
        let kinds: [(DGRollKind, Int)] = [(.first, 11), (.mid, 16), (.end, 22)]
        for look in DGLook.allCases { for (kind, need) in kinds { for tier in SRWinTier.allCases { for total in totals(tier, need) {
            for elapsed in [0, 0.38, 2.0] { for again in tier.passed ? [false] : [false, true] { for full in tier == .lucky ? [false, true] : [false] {
                let plan = SRWinPlan.make(tier: tier, kind: kind, total: total, need: need, elapsed: elapsed, canReroll: again, reduced: false)
                body(Show(look: look, kind: kind, tier: tier, need: need, plan: plan, full: full, name: "\(look) \(kind) \(tier) \(total) \(elapsed) \(again) \(full)"))
            } } }
        } } } }
    }

    private func numbers(_ l: SRWinLight) -> [Double] {
        [l.dim, l.mineFloor, l.petFloor, l.since, l.reach, l.lit, l.spread, l.core, l.rim, l.veil, l.ring.reach, l.ring.bright, l.second.reach, l.second.bright, l.afterglow, l.gold, l.goldReach, l.goldWave,
         l.head, l.back, l.missingFrom, l.ember, l.bright, l.steps, l.dieHeat, l.rivalHeat, l.petLight, l.petWarm, l.petDim, l.petSlide, l.zoom, l.focus]
    }

    /// 没有 NaN；除了放开和冲出去那两下，一帧之内不突跳。
    func testNoNaNAndNoJumps() {
        let limits: [(String, KeyPath<SRWinLight, Double>, Double)] = [
            ("dim", \.dim, 0.09), ("mineFloor", \.mineFloor, 0.12), ("petFloor", \.petFloor, 0.12), ("core", \.core, 0.2), ("lit", \.lit, 0.1), ("petLight", \.petLight, 0.3),
            ("petWarm", \.petWarm, 0.12), ("steps", \.steps, 0.14), ("dieHeat", \.dieHeat, 0.12), ("rivalHeat", \.rivalHeat, 0.13), ("gold", \.gold, 0.1), ("ember", \.ember, 0.12),
            ("ring", \.ring.bright, 0.35), ("second", \.second.bright, 0.35), ("afterglow", \.afterglow, 0.05), ("petSlide", \.petSlide, 0.25), ("zoom", \.zoom, 0.3)]
        each { s in
            var before: SRWinLight?, bad: String?
            for i in 0...231 {   // 0～3.85 秒，一秒六十帧
                let t = Double(i) / 60, l = SRWinLight.at(t, plan: s.plan, kind: s.kind, full: s.full, distance: 14, look: s.look, pale: 0.5)
                if !numbers(l).allSatisfy(\.isFinite) { bad = "\(t) 有 NaN" }
                if l.dim < 0 || l.dim > 0.92 || l.dieHeat < 0 || l.dieHeat > 1 || l.rivalHeat > 0.5 || l.steps < 0 || l.steps > 1 { bad = "\(t) 出界" }
                let burst = s.tier.passed && [s.plan.release, s.plan.release + s.plan.stop].contains { t >= $0 && t - 1 / 60.0 <= $0 }
                if let before, !burst { for (name, path, limit) in limits where abs(l[keyPath: path] - before[keyPath: path]) > limit * 2 { bad = "\(t) \(name) \(before[keyPath: path]) → \(l[keyPath: path])" } }
                before = l
            }
            XCTAssertNil(bad, "\(s.name) \(bad ?? "")")
        }
    }

    func testWinFillsTheSceneAndLossStopsShort() {
        each { s in
            let end = SRWinLight.at(s.plan.duration, plan: s.plan, kind: s.kind, full: s.full, distance: 14, look: s.look)
            if s.tier.passed {
                XCTAssertGreaterThanOrEqual(end.reach, SRWinLight.far, "赢的铺满 \(s.name)")
                XCTAssertEqual(max(end.head, end.back), Double(s.need), accuracy: 1e-6, "正好亮满，不往上冲 \(s.name)")
                XCTAssertEqual(end.isRivalOut, s.tier != .edge, s.name); XCTAssertEqual(end.isRivalLit, s.tier == .edge, s.name); XCTAssertEqual(end.ember, 0, s.name)
            } else {
                XCTAssertEqual(end.reach, 0, s.name); XCTAssertEqual(end.lit, 0, s.name)
                XCTAssertEqual(end.head, Double(s.plan.reached), accuracy: 1e-6, "输的断在那儿 \(s.name)")
                XCTAssertEqual(end.missingFrom, Double(s.plan.reached), s.name); XCTAssertGreaterThan(end.ember, 0.99, s.name)
                XCTAssertFalse(end.isRivalOut, s.name)
            }
        }
    }

    /// 整片光换成金色只在落在幸运面、光倒流回来以后。掷出 20 是漫开两圈金的。
    func testGoldOnlyWhenLucky() {
        each { s in
            for i in 0...77 {
                let t = Double(i) / 20, l = SRWinLight.at(t, plan: s.plan, kind: s.kind, full: s.full, distance: 14, look: s.look)
                XCTAssertEqual(l.isGold, s.tier == .lucky && t >= s.plan.touch + s.plan.lose, "\(s.name) \(t)")
                if s.tier != .lucky { XCTAssertEqual(l.gold, 0); XCTAssertFalse(l.isFull) }
                if s.tier != .crit { XCTAssertEqual(l.second.bright, 0) }; if !s.tier.passed { XCTAssertEqual(l.ring.bright, 0); XCTAssertEqual(l.afterglow, 0) }
            }
        }
    }

    /// 和网页同一时刻的数。来自 vectors/Win.json（直接跑 win.js 得到），挑关键的抄在这里。
    func testMatchesTheWeb() {
        func at(_ t: Double, _ look: DGLook, _ kind: DGRollKind, _ need: Int, _ tier: SRWinTier, _ total: Int, again: Bool = false, full: Bool = false, pale: Double = 0) -> SRWinLight {
            let plan = SRWinPlan.make(tier: tier, kind: kind, total: total, need: need, elapsed: 0.3, canReroll: again, reduced: false)
            return .at(t, plan: plan, kind: kind, full: full, distance: 14, look: look, pale: pale)
        }
        let edge = at(1.594, .stardust, .first, 11, .edge, 11)
        XCTAssertEqual(edge.dim, 0.5305, accuracy: 0.002); XCTAssertEqual(edge.since, 0.3354, accuracy: 0.001); XCTAssertEqual(edge.reach, 38.8119, accuracy: 0.4)
        XCTAssertEqual(edge.lit, 0.5702, accuracy: 0.002); XCTAssertEqual(edge.core, 0.3212, accuracy: 0.004); XCTAssertEqual(edge.petLight, 0.5702, accuracy: 0.002); XCTAssertEqual(edge.petFloor, 0.55)
        XCTAssertEqual(at(0.596, .stardust, .first, 11, .edge, 11).head, 9.9425, accuracy: 0.01)

        let near = at(1.675, .survival, .end, 22, .near, 20, again: true)
        XCTAssertEqual(near.dim, 0.2885, accuracy: 0.002); XCTAssertEqual(near.head, 20); XCTAssertEqual(near.missingFrom, 20)
        XCTAssertEqual(near.ember, 1, accuracy: 0.001); XCTAssertEqual(near.petFloor, 0.9413, accuracy: 0.002); XCTAssertEqual(near.bright, 0.5556, accuracy: 0.05)
        XCTAssertEqual(at(0.447, .survival, .end, 22, .near, 20, again: true).dim, 0.399, accuracy: 0.006)

        let far = at(1.404, .paper, .first, 11, .far, 1)
        XCTAssertEqual(far.dim, 0.28, accuracy: 0.002); XCTAssertEqual(far.petWarm, 0.95, accuracy: 0.002); XCTAssertEqual(far.dieHeat, 0.14, accuracy: 0.002)

        let back = at(0.515, .survival, .mid, 16, .lucky, 1, full: true, pale: 1), gold = at(1.762, .survival, .mid, 16, .lucky, 1, full: true, pale: 1)
        XCTAssertEqual(back.back, 4.9687, accuracy: 0.06); XCTAssertEqual(back.mineFloor, 0.1925, accuracy: 0.004)
        XCTAssertEqual(gold.gold, 1.4261, accuracy: 0.004); XCTAssertEqual(gold.goldReach, 103.9581, accuracy: 0.2); XCTAssertEqual(gold.goldWave, 53.7894, accuracy: 0.3)

        let crit = at(1.726, .stardust, .first, 11, .crit, 20)
        XCTAssertEqual(crit.head, 11); XCTAssertTrue(crit.isTwenty)
        XCTAssertEqual(crit.lit, 0.2714, accuracy: 0.002)
    }

    /// 赢了一圈光贴地漫开，和小程序 timeline.js 的 ringAt 一样；掷出 20 走两圈，后一圈晚 0.42 秒。
    func testRingSpreadsAlongTheGround() {
        XCTAssertEqual(SRWinLight.ring(0, 1), SRWinLight.Ring()); XCTAssertEqual(SRWinLight.ring(0.9, 1).reach, 62, accuracy: 1e-9)
        XCTAssertEqual(SRWinLight.ring(0.3, 1).bright, 1, accuracy: 1e-9); XCTAssertEqual(SRWinLight.ring(0.3, 2).bright, 1.3, accuracy: 1e-9); XCTAssertEqual(SRWinLight.ring(1.08, 1).bright, 0, accuracy: 1e-9)
        let plan = SRWinPlan.make(tier: .crit, kind: .mid, total: 20, need: 16, elapsed: 0.3, canReroll: false, reduced: false), go = plan.release + plan.stop
        func light(_ e: Double) -> SRWinLight { .at(go + e, plan: plan, kind: .mid, full: false, distance: 14) }
        XCTAssertEqual(light(0.4).second.bright, 0); XCTAssertGreaterThan(light(0.6).second.bright, 0.5)
        XCTAssertGreaterThan(light(0.8).ring.reach, light(0.8).second.reach)
        for look in DGLook.allCases { XCTAssertNotEqual(SRWinInk.ring(look), SRWinInk.gold.base) }
    }

    func testGiftFollowsThePetCue() {
        each { s in
            let cue = SRWinPetCue.make(plan: s.plan, kind: s.kind, distance: 14).first { $0.walksOver }, gift = SRWinLight.gift(s.plan, kind: s.kind)
            XCTAssertEqual(cue == nil, gift == nil, s.name)
            if let cue, let gift { XCTAssertEqual(cue.at, gift.walks, accuracy: 1e-9, s.name); XCTAssertGreaterThan(gift.warms, gift.walks) }
        }
    }

    func testReducedMotionIsAlreadyTheResult() {
        for tier in SRWinTier.allCases {
            let total = tier.passed ? tier == .lucky ? 2 : 16 : 12
            let plan = SRWinPlan.make(tier: tier, kind: .mid, total: total, need: 16, elapsed: 0.4, canReroll: false, reduced: true)
            let a = SRWinLight.at(0, plan: plan, kind: .mid, full: true, distance: 14), b = SRWinLight.at(1.2, plan: plan, kind: .mid, full: true, distance: 14)
            XCTAssertEqual(a, b, "减弱动态不动"); XCTAssertEqual(a.zoom, 1); XCTAssertEqual(a.steps, 1)
            XCTAssertEqual(a.dim, tier.passed ? 0 : 0.45); XCTAssertEqual(a.lit > 0, tier.passed); XCTAssertEqual(a.ember, tier.passed ? 0 : 1)
            XCTAssertEqual(a.isGold, tier == .lucky)
        }
    }

    func testFadingOutLeavesNothing() {
        let plan = SRWinPlan.make(tier: .crit, kind: .end, total: 20, need: 22, elapsed: 0.3, canReroll: false, reduced: false)
        let l = SRWinLight.at(1.4, plan: plan, kind: .end, full: false, distance: 14).faded(0)
        for v in [l.dim, l.mineFloor, l.petFloor, l.lit, l.core, l.veil, l.ring.bright, l.second.bright, l.afterglow, l.gold, l.steps, l.petLight, l.petWarm, l.petDim] { XCTAssertEqual(v, 0) }
    }

    /// 镜头凑近、弹开、停回原处；拿不同的步子走，停在同一处。
    func testLensComesBack() {
        each { s in
            guard s.look == .stardust else { return }
            var a = SRWinLens(), b = SRWinLens(), low = 1.0, high = 1.0
            for i in 0..<360 { a.step(from: Double(i) / 60, to: Double(i + 1) / 60, plan: s.plan, kind: s.kind, full: s.full); low = min(low, a.zoom); high = max(high, a.zoom) }
            b.step(from: 0, to: 6, plan: s.plan, kind: s.kind, full: s.full)
            XCTAssertEqual(a.zoom, b.zoom, accuracy: 0.002, s.name); XCTAssertEqual(a.zoom, 1, accuracy: 0.01, s.name)
            XCTAssertGreaterThan(low, 0.8, s.name); XCTAssertLessThan(high, 1.32, s.name)
        }
    }

    func testInkAndPale() {
        for look in DGLook.allCases {
            XCTAssertNotEqual(SRWinInk.make(look), .gold)
            for palette in DGPalette.allCases { let p = SRWinInk.pale(.make(look: look, palette: palette)); XCTAssertTrue((0...1).contains(p)) }
        }
        XCTAssertEqual(SRWinInk.pale(.make(look: .stardust, palette: .standard)), 0, accuracy: 0.2)
        XCTAssertEqual(SRWinInk.pale(.make(look: .stardust, palette: .white)), 1, accuracy: 0.01)
        // 铺了场景图的看图上那块地：黑的地照常加亮，雪白的地改成染色
        XCTAssertEqual(SRWinInk.pale(floor: SRGroundRGB(34, 35, 37)), 0, accuracy: 0.001)
        XCTAssertEqual(SRWinInk.pale(floor: SRGroundRGB(219, 209, 186)), 1, accuracy: 0.03)
    }
}

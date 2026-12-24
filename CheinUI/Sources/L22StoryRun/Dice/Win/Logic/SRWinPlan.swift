import Foundation

/// 赢 0～1 点、2～5 点、6 点以上、掷出 20；差 1～2 点、差得更多；落在幸运面。
enum SRWinTier: String, CaseIterable, Sendable {
    case edge, win, big, crit, near, far, lucky
    var passed: Bool { self != .near && self != .far }

    static func of(receipt: DGReceipt, need: Int) -> SRWinTier {
        let gap = receipt.total - need
        guard receipt.passed else { return gap >= -2 ? .near : .far }
        if receipt.lucky { return .lucky }
        if receipt.critical || receipt.natural == 20 { return .crit }
        return gap <= 1 ? .edge : gap <= 5 ? .win : .big
    }
}

/// 分出高下的那一下，每一段走多久（秒）。时刻从这一段开始算起，前面算加成用掉的是 elapsed。
/// 顺序：光往前走 run → 最后两格 last →（幸运：灭掉 lose、倒着吸回来 pull）→ 静 still 或伸手去够 reach → 放开 release，定住 stop 或退回去 ebb → 留着看 tail。
struct SRWinPlan: Equatable, Sendable {
    /// 骰子落定到能点下一步，最多这么久。
    static let limit = 3.85
    /// 减弱动态：结果直接摆出来，留这么久。
    static let still = 1.7
    /// 结果至少留这么久，够看清差几格。
    static let shortestTail = 0.5

    /// past：冲过去几格，从它那颗头顶穿出来。
    var tier: SRWinTier, cells: Int, reached: Int, past = 0
    var run: Double, last: Double, lose = 0.0, pull = 0.0, still = 0.0, reach = 0.0, release: Double, stop = 0.0, ebb = 0.0, tail: Double
    var duration: Double, continueAt: Double
    /// 还能重掷：光退回来留一点，不灭。
    var keepsGlow: Bool, reduced: Bool

    /// 光走到头的时刻。
    var touch: Double { run + last * Double(min(2, reached)) }

    /// leaped：最后那颗加成刚刚越过门槛，已经悬过一次，光不再慢慢走。
    static func make(tier: SRWinTier, kind: DGRollKind, total: Int, need: Int, elapsed: Double, canReroll: Bool, reduced: Bool, leaped: Bool = false) -> SRWinPlan {
        let cells = max(1, need), // 掷出 20 一定赢，哪怕门槛比 20 高：赢了光就要走到头，不能停在半路。
            reached = tier == .crit ? cells : min(cells, max(0, total)), elapsed = max(0, elapsed)
        var plan = SRWinPlan(tier: tier, cells: cells, reached: reached, run: 0, last: 0, release: 0, tail: still, duration: still, continueAt: 0, keepsGlow: canReroll, reduced: reduced)
        plan.past = switch tier { case .win, .big: min(11, max(2, total - need)); case .crit: 11; default: 0 }
        if !reduced {
            let t = times[tier]!, pace = [DGRollKind.first: 1, .mid: 0.74, .end: 0.86][kind]! * (leaped ? 0.66 : 1)
            let tail = canReroll && !tier.passed ? 0.95 : tails[kind]![tier]!
            // 光走多远就用多少时间；最后两格单独算。
            let share = tier == .lucky ? 1 : t.last > 0 ? Double(reached - min(2, reached)) / Double(cells) + 0.25 : Double(reached) / Double(cells) + 0.15
            plan.run = t.run * pace * share; plan.last = t.last * pace
            plan.lose = t.lose * pace; plan.pull = t.pull * pace; plan.still = t.still * pace; plan.reach = t.reach * pace
            plan.ebb = t.ebb * pace; plan.stop = t.stop
            // 前面用掉得太多：先少留，再把动的部分一起压紧，不砍步骤。
            let budget = limit - elapsed, moving = plan.moving
            if moving + shortestTail > budget {
                let k = max(0.2, (budget - shortestTail) / moving)
                plan.run *= k; plan.last *= k; plan.lose *= k; plan.pull *= k; plan.still *= k; plan.reach *= k; plan.stop *= k; plan.ebb *= k
            }
            plan.tail = min(tail, max(shortestTail, budget - plan.moving))
            plan.release = plan.moving - (tier.passed ? plan.stop : plan.ebb)
            plan.duration = plan.moving + plan.tail
        }
        plan.continueAt = min(limit, elapsed + plan.duration)
        return plan
    }

    /// 除了最后留着看，一共动多久。
    private var moving: Double { touch + lose + pull + still + reach + stop + ebb }

    /// 此刻亮到第几格（可以是小数）。赢：走到头停住。输：走到掷出的点数，伸一下够不着，就断在那儿，前面差几点空几格。
    /// 幸运：先走自己那几格、灭掉，再从对面一格一格亮回来。
    func lit(at time: Double) -> Double {
        let full = Double(reached)
        if reduced { return tier == .lucky ? Double(cells) : full }
        let t = max(0, time)
        if tier == .lucky, t > touch {
            if t < touch + lose { return full * (1 - Self.smooth((t - touch) / max(lose, 1e-6))) }
            let f = min(1, (t - touch - lose) / max(pull, 1e-6))
            return Double(cells) * f * f * (1.6 - 0.6 * f)
        }
        if t < touch { return head(t) }
        if tier.passed { return full }
        if t < release {   // 伸手去够：最多多出半格多一点，碰不到下一格
            guard last > 0 else { return full }
            let k = (t - touch) / max(reach, 1e-6)
            return full + 0.62 * sin(min(1, k * 1.25) * .pi / 2) * (1 - Self.smooth((k - 0.8) / 0.2))
        }
        return full
    }

    private func head(_ t: Double) -> Double {
        let slow = last > 0 ? min(2, reached) : 0, fast = Double(reached - slow)
        if slow == 0 {
            let u = min(1, t / max(touch, 1e-6))
            return Double(reached) * (tier == .crit ? u * u : u)
        }
        if t < run { return fast * t / max(run, 1e-6) }
        let u = (t - run) / last, step = u.rounded(.down)
        return min(Double(reached), fast + step + Self.smooth((u - step) / 0.75))
    }

    static func smooth(_ x: Double) -> Double { let u = min(1, max(0, x)); return u * u * (3 - 2 * u) }

    private struct Times { var run: Double, last = 0.0, lose = 0.0, pull = 0.0, still = 0.0, reach = 0.0, stop = 0.0, ebb = 0.0 }
    private static let times: [SRWinTier: Times] = [
        .edge: Times(run: 0.42, last: 0.23, still: 0.26, stop: 0.09), .win: Times(run: 0.38, last: 0.09, still: 0.17, stop: 0.06),
        .big: Times(run: 0.3, still: 0.11, stop: 0.05), .crit: Times(run: 0.17, still: 0.43, stop: 0.1),
        .near: Times(run: 0.42, last: 0.23, reach: 0.46, ebb: 0.62), .far: Times(run: 0.38, reach: 0.09, ebb: 0.76),
        .lucky: Times(run: 0.28, lose: 0.26, pull: 0.32, still: 0.2, stop: 0.11)]
    private static let tails: [DGRollKind: [SRWinTier: Double]] = [
        .first: [.edge: 1.625, .win: 1.27, .big: 0.88, .crit: 2.015, .near: 1.25, .far: 1.15, .lucky: 1.7],
        .mid: [.edge: 1.38, .win: 1.15, .big: 0.96, .crit: 1.85, .near: 0.88, .far: 0.88, .lucky: 1.6],
        .end: [.edge: 2.15, .win: 1.7, .big: 1.3, .crit: 2.5, .near: 1.5, .far: 1.75, .lucky: 2]]
}

import Foundation

enum SRDuelBeat: Equatable, Sendable {
    /// 第几颗加成出发、到了（到了以后骰子上写几）。
    case send(Int), arrive(Int, total: Int)
    /// 会越过门槛的那一颗：先停一口气，再飞。
    case breath(Int), leap(Int)
    /// 落在幸运面上：宠物先得意，再全场停一口气。
    case gloat, stare
    /// 掷出 20：加成不动，收起来。
    case clear
}

/// 从落定到交给输赢，每一拍在第几秒。加成飞进去的先后按 order，不按传进来的顺序。
struct SRDuelTimeline: Sendable {
    var beats: [(at: Double, beat: SRDuelBeat)], handoffAt: Double, order: [DGBonus]
    /// 越过门槛的是 order 里第几颗；没有就是 nil。
    var leapIndex: Int?
    /// 一颗要飞多久。
    var flight: Double

    /// 差得远就快，差一两点才慢。
    static func closeness(_ gap: Int) -> Double { switch abs(gap) { case 0, 1: 1; case 2: 0.85; case 3: 0.4; default: 0 } }
    /// 最后翻得多慢，交给骰子。
    static func tense(receipt: DGReceipt, need: Int) -> Double {
        if receipt.critical || receipt.lucky { return 0.7 }
        return receipt.natural >= need ? 0.5 * closeness(receipt.natural - need) : closeness(receipt.total - need)
    }

    static func make(receipt: DGReceipt, bonuses: [DGBonus], need: Int, kind: DGRollKind, reduced: Bool) -> SRDuelTimeline {
        let order = bonuses.enumerated().sorted { ($0.element.kind.rank, $0.offset) < ($1.element.kind.rank, $1.offset) }.map(\.element)
        func pause(_ seconds: Double) -> Double { reduced ? min(seconds, 0.12) : seconds }
        func flying(_ seconds: Double) -> Double { reduced ? 0 : seconds }
        if receipt.lucky {
            let stare = pause(0.75)
            return SRDuelTimeline(beats: [(pause(0.13), .gloat), (reduced ? pause(0.13) + stare : stare, .stare)],
                                  handoffAt: (reduced ? pause(0.13) : 0) + stare + pause(0.28), order: order, leapIndex: nil, flight: 0)
        }
        let sure = receipt.natural >= need, gap = receipt.total - need
        let near = !sure && abs(gap) < 3
        let hold = pause(0.18 + 0.12 * (kind == .first ? 0 : sure ? 0.2 : tense(receipt: receipt, need: need)))
        let pour = sure ? 0.15 : near || gap >= 0 ? 0.32 : 0.22, wing = flying(sure ? 0.22 : near || gap >= 0 ? 0.25 : 0.23)
        let ending = pause(!sure && gap < 0 && near && kind != .first ? 0.16 : kind == .first ? 0 : 0.06)
        // 有加成才等它们退下去；一颗都没有就不白等。
        if receipt.critical { return SRDuelTimeline(beats: [(hold, .clear)], handoffAt: hold + (order.isEmpty ? ending : pause(0.08)), order: order, leapIndex: nil, flight: 0) }
        guard !order.isEmpty else { return SRDuelTimeline(beats: [], handoffAt: hold + ending, order: [], leapIndex: nil, flight: wing) }

        var sum = receipt.natural, leapIndex: Int?
        for (i, bonus) in order.enumerated() { sum += bonus.value; if leapIndex == nil, !sure, sum >= need { leapIndex = i } }
        var beats: [(at: Double, beat: SRDuelBeat)] = [], end = hold, landed = 0, total = receipt.natural
        func fly(_ range: Range<Int>, from start: Double, span: Double, wing: Double) {
            for (step, i) in range.enumerated() {
                let u = range.count < 2 ? 0 : 1 - pow(1 - Double(step) / Double(range.count - 1), 1.9)
                let leaves = start + pause(span * u)
                total += order[i].value; landed += 1
                beats.append((leaves, .send(i)))
                beats.append((leaves + wing, .arrive(i, total: landed == order.count ? receipt.total : total)))
                end = max(end, leaves + wing)
            }
        }
        let first = leapIndex ?? order.count
        fly(0..<first, from: hold, span: pour, wing: wing)
        if let i = leapIndex {
            let breath = first == 0 ? hold : end + pause(0.03), leaves = breath + pause(0.4), arrives = leaves + flying(0.32)
            total += order[i].value; landed += 1
            beats += [(breath, .breath(i)), (leaves, .leap(i)), (arrives, .arrive(i, total: landed == order.count ? receipt.total : total))]
            end = arrives
            fly((i + 1)..<order.count, from: arrives, span: 0.09, wing: flying(0.17))
        }
        let sorted = beats.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
        return SRDuelTimeline(beats: sorted, handoffAt: end + ending, order: order, leapIndex: leapIndex, flight: wing)
    }
}

extension DGBonus.Kind {
    /// 飞进去的先后：心、做成的事、线索、支线。
    var rank: Int { switch self { case .hp: 0; case .deed: 1; case .clue: 2; case .side: 3 } }
}

/// 加成飞过去的路线，四套主题四种走法。t 0…1，返回离起点多远、转几度。
enum SRDuelPath {
    static func offset(_ look: DGLook, t: Double, dx: Double, dy: Double) -> (x: Double, y: Double, degrees: Double) {
        let t = min(1, max(0, t))
        func ease(_ u: Double) -> Double { u * u * (3 - 2 * u) }
        switch look {
        case .stardust:
            let e = ease(t), a = sin(e * .pi) * 46 * (dx < 0 ? 1 : -1)
            return (dx * e + a * 0.9, dy * e + a * 0.35, e * 200)
        case .paper:
            let e = 1 - pow(1 - t, 1.6)
            return (dx * e + sin(t * 9) * 17 * (1 - t), dy * e - sin(t * .pi) * 34, sin(t * 9 + 1) * 34 * (1 - t))
        case .survival:
            let hop = min(3, (t * 3 + 1e-6).rounded(.down)), u = min(1, max(0, (t * 3 - hop) * 2.1)), e = min(1, (hop + ease(u)) / 3)
            return (dx * e, dy * e - sin(u * .pi) * 26, 0)
        case .cyber:
            let length = abs(dx) + abs(dy) > 0 ? abs(dx) + abs(dy) : 1, k = abs(dy) * 0.55 / length, m = k + abs(dx) / length, e = t * t * 0.4 + t * 0.6
            if e < k { return (0, dy * 0.55 * e / k, 0) }
            if e < m { return (dx * (e - k) / (m - k), dy * 0.55, 0) }
            return (dx, dy * (0.55 + 0.45 * (1 - m > 0 ? (e - m) / (1 - m) : 1)), 0)
        }
    }
}

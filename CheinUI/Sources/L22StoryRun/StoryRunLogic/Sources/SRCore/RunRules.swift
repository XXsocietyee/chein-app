/// 合同里的公式，只拿来显示（横杠能分多少、加成怎么飞过来、哪几面亮着）。真正的结果永远用服务器的。
public enum RunRules {
    public static let caps = RunStats(hp: 5, sta: 10, luck: 5)
    public static let floor = RunStats(hp: 1, sta: 1, luck: 0)

    /// 背包几格。
    public static let bag = 6

    /// 可以分的点数：不到 6 的宠物补到 6。
    public static func base(_ n: Int) -> Int { max(6, n) }

    public static func suggest(_ total: Int) -> RunStats {
        let quarter = (total + 2) / 4
        var s = RunStats(hp: quarter, sta: total - quarter * 2, luck: quarter)
        while s.sta > caps.sta {
            s.sta -= 1
            if s.hp < caps.hp { s.hp += 1 } else { s.luck += 1 }
        }
        return s
    }

    public static func pointsOk(_ s: RunStats, total: Int) -> Bool {
        StatKind.allCases.allSatisfy { floor[$0]...caps[$0] ~= s[$0] } && s.hp + s.sta + s.luck == total
    }

    /// 路上算开局赢来的线索，结尾算做完的支线；一起做成的事只算最后三件。
    public static func bonus(_ at: RollSpot, hp: Int, deeds: [Int], startOk: Bool, sideDone: Bool) -> [RunBonus] {
        var list = Array(repeating: RunBonus(k: .hp, n: 1), count: hp)
        list += deeds.sorted().suffix(3).map { RunBonus(k: .deed, n: 1, stop: $0) }
        if at == .mid, startOk { list.append(RunBonus(k: .clue, n: 2)) }
        if at == .end, sideDone { list.append(RunBonus(k: .side, n: 2)) }
        return list
    }
    public static func bonus(_ at: RollSpot, in run: RunState) -> [RunBonus] {
        bonus(at, hp: run.stat?.hp ?? 0, deeds: run.deeds, startOk: run.start?.ok ?? false, sideDone: run.side?.done ?? false)
    }

    public static func sum(_ list: [RunBonus]) -> Int { list.reduce(0) { $0 + $1.n } }

    public struct Verdict: Equatable, Sendable { public var total: Int, ok: Bool, crit: Bool, lucky: Bool }
    /// 先看 20，再看幸运面，再看加起来够不够。
    public static func judge(n: Int, need: Int, plus: Int, luck: Int) -> Verdict {
        if n == 20 { return Verdict(total: 20, ok: true, crit: true, lucky: false) }
        if n <= luck { return Verdict(total: n, ok: true, crit: false, lucky: true) }
        return Verdict(total: n + plus, ok: n + plus >= need, crit: false, lucky: false)
    }

    public static func isLucky(face: Int, luck: Int) -> Bool { 1...20 ~= face && face <= luck }

    /// 现在能不能做这件事。不能的连请求都不发。
    public static func allows(_ act: RunAct, in run: RunState) -> Bool {
        switch act {
        case .start: run.phase == .start
        case .points(let s): run.phase == .points && pointsOk(s, total: run.start?.base ?? 0)
        case .roll(let spot): run.rollable == spot
        case .reroll(let spot, let seq):
            run.die(spot).map { $0.pendingDecision && $0.canReroll && $0.rerolls == seq } ?? false
        case .accept(let spot, let count):
            run.die(spot).map { $0.pendingDecision && $0.rerolls == count } ?? false
        case .nudge(let spot, let seq, let count):
            spot != .start && (run.die(spot).map {
                $0.pendingDecision && $0.canNudge == true && $0.rerolls == count && ($0.nudges ?? 0) == seq
            } ?? false)
        case .heal(let what, let seq, _):
            switch what {
            case "hp": run.zero.contains(.hp) && run.heals.hp == seq
            case "sta": run.zero.contains(.sta) && run.heals.sta == seq
            case "all": !run.zero.isEmpty && run.healTo.ball == nil && run.heals.hp + run.heals.sta == seq
            default: false
            }
        case .takePart(let stop, let part):
            run.phase == .play && run.stat != nil && run.zero.isEmpty && !run.road.over &&
            stop > 0 && stop == run.road.now && run.leg.leg?.stop == stop && !part.isEmpty &&
            run.leg.leg?.part == part && !run.place.quiet.contains(stop) && !run.deeds.contains(stop) &&
            !run.items.contains { $0.stop == stop && $0.from == "part" }
        case .deed(let stop): run.stat != nil && !run.deeds.contains(stop) && !(run.leg.leg?.stop == stop && run.leg.leg?.rewards == false)
        case .check(let stop, _, _): run.stat != nil && (stop == 0 ? run.side?.done == false : stop == run.road.now) && run.judges["\(stop)"]?.result != .solved
        case .hint(let stop, _): stop == 0 ? run.side.map { !$0.done && $0.hintLeft > 0 } ?? false : stop == run.road.now && (run.stat?.luck ?? 0) > 0 && run.passes["\(stop)"] == nil
        case .ask(let stop, let i): run.stat != nil && i >= 0 && (run.leg.leg?.stop != stop || run.leg.leg?.ask?.items.indices.contains(i) == true)
        case .item(let stop, let what, let asked, let from):
            run.items.first { $0.stop == stop && ($0.from ?? "") == (asked ? "ask" : from ?? "") }.map { item in
                let source = item.from ?? ""
                switch what {
                case .use:
                    guard source != "part", item.in == .bag, let stat = item.stat, let now = run.stat else { return false }
                    return now[stat] < min(run.caps[stat], caps[stat])
                case .drop: return source != "part" && !source.contains("mid") && !source.contains("end")
                case .take:
                    return item.in == .wait && run.items.filter {
                        $0.in == .bag && !($0.from ?? "").contains("mid") && !($0.from ?? "").contains("end")
                    }.count < bag
                }
            } ?? false
        case .side: run.side.map { !$0.done && $0.question != nil } ?? false
        }
    }
}

import Foundation

/// 开局分点。一共几点由服务器给（6～20）；生命、体力至少 1，幸运可以 0，谁都不超上限。
enum SRDeal {
    /// 打开这一屏时先替玩家分好的样子，和合同的建议分法一样。
    static func initial(points: Int) -> DGStats {
        let quarter = Int((Double(points) * 0.25 + 0.5).rounded(.down))
        var hp = quarter, luck = quarter, stamina = points - quarter * 2
        while stamina > DGStat.stamina.cap {
            stamina -= 1
            if hp < DGStat.hp.cap { hp += 1 } else { luck += 1 }
        }
        return DGStats(hp: hp, stamina: stamina, luck: luck)
    }

    /// 两个把手：0 在生命和体力之间，1 在体力和幸运之间。to 是把手左边一共几点。拖过头就停在能停的地方，另一个把手跟着让。
    static func move(handle: Int, to: Int, stats: DGStats, points: Int) -> DGStats {
        let hpMin = DGStat.hp.floor, hpMax = DGStat.hp.cap, staMin = DGStat.stamina.floor, staMax = DGStat.stamina.cap, luckMax = DGStat.luck.cap
        var left = stats.hp, right = stats.hp + stats.stamina
        if handle == 0 {
            left = clamp(to, max(hpMin, points - luckMax - staMax), min(hpMax, points - staMin))
            right = clamp(right, max(left + staMin, points - luckMax), min(points, left + staMax))
        } else {
            right = clamp(to, max(points - luckMax, hpMin + staMin), min(points, hpMax + staMax))
            left = clamp(left, max(hpMin, right - staMax), min(hpMax, right - staMin))
        }
        return DGStats(hp: left, stamina: right - left, luck: points - right)
    }

    /// 掷得太小，宠物补几点。
    static func top(up natural: Int) -> Int { max(0, 6 - natural) }

    static func isValid(_ stats: DGStats, points: Int) -> Bool {
        DGStat.allCases.allSatisfy { ($0.floor...$0.cap).contains(stats[$0]) } && stats.hp + stats.stamina + stats.luck == points
    }

    private static func clamp(_ value: Int, _ low: Int, _ high: Int) -> Int { min(high, max(low, value)) }
}

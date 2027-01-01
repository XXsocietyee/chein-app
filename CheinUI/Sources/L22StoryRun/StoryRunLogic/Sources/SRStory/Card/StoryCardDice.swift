import Foundation
import SRCore

/// 纪念卡上一颗骰子摆在哪、转多少、是不是突出的那一颗。坐标在 280 × 82 的一条里，单位是卡面上的点。
public struct StoryCardDie: Equatable, Sendable {
    public var roll: DieResult
    public var x: Double, y: Double, turn: Double
    public var top: Bool
    /// 外框边长：突出的 88，其余 60。
    public var size: Double { top ? 88 : 60 }
}

public enum StoryCardDice {
    public static let rowWidth = 280.0, rowHeight = 82.0

    /// 开局、路上、结尾三掷里服务器给了的那几颗，顺序不变；最多三颗。
    public static func rolls(of run: StoryRunSnapshot) -> [DieResult] { [run.start, run.mid, run.end].compactMap { $0 } }

    /// 原型 echo.js `place`：位置和角度只由这一趟的点数定，同一趟永远一样。
    public static func place(_ rolls: [DieResult]) -> [StoryCardDie] {
        let kept = Array(rolls.prefix(3)), top = nearest(kept), count = Double(kept.count)
        // 只用到除以 100 的余数，边算边取余，和原式相等，数再大也不溢出。
        let sum = kept.reduce(3) { ($0 * 7 + part($1.shown)) % 100 }
        return kept.enumerated().map { i, roll in
            let v = part(roll.shown)
            let k = Double((v * 37 + sum * 11 + i * 53) % 100) / 100
            let k2 = Double((v * 71 + sum * 3 + i * 29) % 100) / 100
            let x = 280 / count * (Double(i) + 0.5) + (k - 0.5) * (kept.count > 2 ? 20 : 60)
            return StoryCardDie(roll: roll, x: min(240, max(44, x)), y: 41 + (k2 - 0.5) * 14, turn: (k * 2 - 1) * 24, top: i == top)
        }
    }

    /// 离门槛最近的一颗；一样近取先掷的；只有一颗就是它；没有就是 nil。
    public static func nearest(_ rolls: [DieResult]) -> Int? {
        let gaps = rolls.map { abs(Double($0.shown) - Double($0.need)) }
        return gaps.min().flatMap { gaps.firstIndex(of: $0) }
    }

    private static func part(_ n: Int) -> Int { let r = n % 100; return r < 0 ? r + 100 : r }
}

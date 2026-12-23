import Foundation
import SRCore

/// 纪念卡上一颗骰子摆在哪、转多少、是不是突出的那一颗。坐标在 280 × 82 的一条里，单位是卡面上的点。
public struct StoryCardDie: Equatable, Sendable {
    public var roll: DieResult
    public var x: Double, y: Double, turn: Double
    public var top: Bool
    /// 外框边长：突出的 88，其余 60。
    public var size: Double { top ? 88 : 60 }
    public var numberSize: Double { top ? 33 : 21 }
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

/// 0xRRGGBB。界面把它换成 Color。
public struct StoryCardHue: Equatable, Sendable {
    public var rgb: UInt32
    public init(_ rgb: UInt32) { self.rgb = rgb }
    public var parts: [Double] { [16, 8, 0].map { Double((rgb >> $0) & 0xFF) } }
    public var hex: String { "#" + String(format: "%06x", Int(rgb)) }

    /// skin.js `mx`：逐通道混合，四舍五入。
    public func mixed(_ other: StoryCardHue, _ t: Double) -> StoryCardHue {
        let to = other.parts
        return StoryCardHue(parts.enumerated().reduce(UInt32(0)) { sum, c in
            (sum << 8) | UInt32(min(255, max(0, (c.element + (to[c.offset] - c.element) * t + 0.5).rounded(.down))))
        })
    }
    public var luminance: Double {
        let q = parts.map { c -> Double in let v = c / 255; return v <= 0.04 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * q[0] + 0.7152 * q[1] + 0.0722 * q[2]
    }
    public func contrast(_ other: StoryCardHue) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
    fileprivate var strong: Int? {
        let p = parts, hi = p.max() ?? 0, lo = p.min() ?? 0
        return hi - lo > 40 ? p.firstIndex(of: hi) : nil
    }
}

/// 卡上骰子的颜色：过了偏绿、没过偏红，浓淡跟着主题和配色；幸运面是金的。照 skin.js 的 `res` 和 echo.css 的 `.ec-dice`。
public struct StoryCardTint: Equatable, Sendable {
    /// 棱、数字、外圈的面、中间那一面。
    public var edge: StoryCardHue, number: StoryCardHue, outer: StoryCardHue, inner: StoryCardHue
    /// skin.js 里的 --dyn / --dxn。
    public var mark: StoryCardHue

    public init(look: Look, pal: Palette, ok: Bool, lucky: Bool) {
        let white = StoryCardHue(0xFFFFFF)
        let base = Self.base(look, pal), c = StoryCardHue(ok ? 0x22B455 : 0xFF3B30)
        let same = base.strong == (ok ? 1 : 0)
        let ground = (base.contrast(c) < 2.6 && base.luminance < 0.7) || same ? StoryCardHue(0xF3F1ED) : base
        mark = ground.luminance > 0.4 ? StoryCardHue(ok ? 0x12883B : 0xE0251B) : c
        let line = ground.mixed(c, 0.55)
        if lucky {
            // 原型这里的数字是浅金压在金面上，看不清；用它给幸运骰子定过的深字 #2a1900。
            edge = StoryCardHue(0xFFE9A8); number = StoryCardHue(0x2A1900)
            outer = StoryCardHue(0xE9B949); inner = outer.mixed(white, 0.16)
        } else {
            edge = ground.luminance > 0.55 && line.luminance > 0.55 ? StoryCardHue(0x8D95A6) : line
            number = white.mixed(mark, ok ? 0.20 : 0.24)
            outer = StoryCardHue(0x191613); inner = StoryCardHue(0x2A2521)
        }
    }

    /// 骰子本来的底色，skin.js 的表 T 第一列。
    static func base(_ look: Look, _ pal: Palette) -> StoryCardHue {
        let row: [Palette: UInt32]
        switch look {
        case .stardust: row = [.standard: 0xE6E9EF, .blue: 0x1F6A5A, .red: 0xB3322B, .yellow: 0xE2AD35, .white: 0x1B1C21]
        case .paper: row = [.standard: 0x17130F, .blue: 0x27405F, .red: 0xB23A2A, .yellow: 0xF6EBCF, .white: 0x26231F]
        case .survival: row = [.standard: 0x373C43, .blue: 0x27475F, .red: 0x9A4A28, .yellow: 0xC98F45, .white: 0xA3A9AC]
        case .cyber: row = [.standard: 0x12151D, .blue: 0x16263C, .red: 0x331628, .yellow: 0x35200F, .white: 0xF4F5F8]
        }
        return StoryCardHue(row[pal] ?? 0x17130F)
    }
}

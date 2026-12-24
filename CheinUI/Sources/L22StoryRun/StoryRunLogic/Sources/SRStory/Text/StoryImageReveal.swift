import Foundation
import SRCore

/// 图片揭开的边：星尘渐显、纸本平推、末世化霜、城市百叶（原型 scroll.js 的 EDGE）。
public enum StoryRevealEdge: String, CaseIterable, Sendable {
    case soft, flat, melt, slat

    public init(look: Look) {
        switch look {
        case .stardust: self = .soft
        case .paper: self = .flat
        case .survival: self = .melt
        case .cyber: self = .slat
        }
    }
}

/// 一张图在滚动里的样子。图的位置直接跟着页面；揭开的边慢一点点追上来，见 `StoryImageReveal.follow`。
/// 长度单位随意，只要三个数是同一种；`top` 是图的上沿离滚动区上沿的距离。
public struct StoryImageSight: Equatable, Sendable {
    public var top: Double, height: Double, viewport: Double
    public init(top: Double, height: Double, viewport: Double) { self.top = top; self.height = height; self.viewport = viewport }

    /// 揭开的比例：上沿到滚动区 84% 处开始，到 48% 处揭完。
    public var progress: Double {
        guard viewport > 0 else { return 1 }
        return StoryImageReveal.unit((0.84 - top / viewport) / 0.36)
    }

    /// 图在框里的位移，占框高的比例，正数往下。框本身不动。
    public var drift: Double {
        let half = (viewport + height) / 2
        guard half > 0 else { return 0 }
        let k = min(1, max(-1, (top + height / 2 - viewport / 2) / half))
        return k * StoryImageReveal.driftShare * StoryImageReveal.pictureScale
    }

    public var onScreen: Bool { top < viewport && top + height > 0 }

    /// 页面停在这里不动了，`held` 是已经翻到的：翻开了一半的要自己翻完。
    /// 滚到底时图可能永远到不了 48% 那条线，退出再进也可能正好停在半路，都靠这一下。
    public func finishes(held: Double) -> Bool { onScreen && held > 0 && held < 1 }
}

/// 四种揭开的几何。纵向都从下往上量，0 是下沿，1 是上沿；横向从左往右。
public enum StoryImageReveal {
    /// 图比框高这么多倍，上下各多出 16%，走动时露不出边。
    public static let pictureScale = 1.32
    static let driftShare = 0.11
    /// 框一律 4:3，不管原图多长多宽，多出来的裁掉；四角 18。
    public static let frame = 4.0 / 3.0, corner = 18.0
    /// 图的下沿渐隐从 72% 处开始（从上往下量）。
    public static let bottomFade = 0.72
    public static let slats = 9
    /// 页面停多久算停住了：翻到一半的图这时自己翻完。追满要 0.36 秒，合起来不到 0.6 秒，和小程序同一组数。
    public static let rest = 0.2
    static let meltPoints = 61

    static func unit(_ v: Double) -> Double { v.isNaN ? 0 : min(1, max(0, v)) }

    /// 版式用的长宽比：没给或给错时按原型的 4:3。
    public static func aspect(_ raw: Double) -> Double { raw.isFinite && raw > 0.1 && raw < 10 ? raw : 4.0 / 3.0 }

    /// 揭开的边追手：网页每帧走剩下的五分之一，差 0.008 就算到。`t` 秒后走了多少。
    public static func follow(_ t: Double) -> Double {
        guard t > 0 else { return 0 }
        let gone = 1 - pow(0.8, t * 60)
        return gone > 0.992 ? 1 : gone
    }

    /// 渐显：`solid` 以下全实，`clear` 以上全空，中间渐变。可以小于 0 或大于 1。
    public static func soft(_ p: Double) -> (solid: Double, clear: Double) {
        let q = unit(p)
        return (q * 1.35 - 0.35, q * 1.35)
    }

    /// 平推：揭到多高。
    public static func flat(_ p: Double) -> Double { unit(p) }

    /// 化霜：从左到右 61 个点，每个点揭到多高。
    public static func melt(_ p: Double) -> [Double] {
        (0..<meltPoints).map { i in
            let x = Double(i) / Double(meltPoints - 1) * 6.283
            let wave = 0.5 + 0.3 * sin(x * 1.5 + 0.6) + 0.2 * sin(x * 3.2 + 2)
            return unit(unit(p) * 1.6 - wave * 0.6)
        }
    }

    /// 百叶：每一片从自己的下沿往上开。
    public static func slat(_ p: Double) -> [ClosedRange<Double>] {
        (0..<slats).map { i in
            let from = Double(i) / Double(slats)
            return from...(from + unit(unit(p) * 1.8 - from * 0.8) / Double(slats))
        }
    }

    /// 某一点露出多少，0 盖着，1 露着。界面用上面四个函数画，这个给测试和占位用。
    public static func shown(_ edge: StoryRevealEdge, _ p: Double, x: Double, up: Double) -> Double {
        switch edge {
        case .soft:
            let g = soft(p)
            return unit((g.clear - up) / (g.clear - g.solid))
        case .flat:
            return up < flat(p) || p >= 1 ? 1 : 0
        case .melt:
            let line = melt(p), at = unit(x) * Double(line.count - 1), i = min(line.count - 2, Int(at))
            let h = line[i] + (line[i + 1] - line[i]) * (at - Double(i))
            return up < h || p >= 1 ? 1 : 0
        case .slat:
            return p >= 1 || slat(p).contains { up >= $0.lowerBound && up < $0.upperBound } ? 1 : 0
        }
    }

    /// 露出的面积，0 到 1。
    public static func area(_ edge: StoryRevealEdge, _ p: Double) -> Double {
        let n = 60
        var sum = 0.0
        for i in 0..<n { for j in 0..<n { sum += shown(edge, p, x: (Double(i) + 0.5) / Double(n), up: (Double(j) + 0.5) / Double(n)) } }
        return sum / Double(n * n)
    }
}

/// 揭开过的不再盖回去：每张图只记到过的最大比例。
public struct StoryImageMemory: Equatable, Sendable {
    private var held: [String: Double] = [:]
    public init() {}

    public func progress(_ key: String) -> Double { held[key] ?? 0 }

    @discardableResult
    public mutating func hold(_ key: String, _ live: Double, still: Bool = false) -> Double {
        let next = still ? 1 : max(progress(key), StoryImageReveal.unit(live))
        held[key] = next
        return next
    }
}

/// 图还盖着时的箭头。网页没有，界面已经不画；只剩旧测试还用着。
public enum StoryRevealHint {
    public static let dip = 0.45, dips = 2, rest = 5.0
    /// 揭开到这里就完全看不见了。
    static let gone = 0.35
    public static func opacity(_ p: Double) -> Double { StoryImageReveal.unit(1 - p / gone) }
}

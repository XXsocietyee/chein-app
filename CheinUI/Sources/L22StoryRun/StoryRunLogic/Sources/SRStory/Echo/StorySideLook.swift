import Foundation
import SRCore
import SRSkins

/// 支线那一行的版式和一直在动的箭头，照 echo.css 的 `.ec-side`。
public enum StorySideLook {
    public static let size = 17.0, line = 27.2, inset = 9.0
    /// 上一段后面本来空 22，这一行往上收 4；自己后面空 26。
    public static let above = -4.0, below = 26.0
    /// 字和底下那道线：线这一条高 6，字往下让 5。
    public static let band = 6.0, underText = 5.0
    /// 箭头：两条 9 长、2 粗的边，转 45 度，离字 9。
    public static let arrowSide = 9.0, arrowStroke = 2.0, arrowGap = 9.0
    public static let arrowPeriod = 2.6, arrowReach = 5.0
    /// 星尘那串点 5 秒走 70。
    public static let dotStep = 7.0, dotRadius = 1.25, dotSpeed = 14.0
    /// 做完以后接的那句：等 0.31 秒，再用 0.52 秒升上来 14。
    public static let giftDelay = 0.31, giftTime = 0.52, giftRise = 14.0

    /// 箭头一直在探：前 55% 停着，到 72% 往前 5，再慢慢收回来。
    public static func arrow(at t: Double) -> Double {
        guard t.isFinite, t > 0 else { return 0 }
        let u = (t / arrowPeriod).truncatingRemainder(dividingBy: 1)
        if u < 0.55 { return 0 }
        if u < 0.72 { return arrowReach * StoryCurve.ease((u - 0.55) / 0.17) }
        return arrowReach * (1 - StoryCurve.ease((u - 0.72) / 0.28))
    }

    /// 底下那道线的颜色。纸本是一笔朱砂，哪种配色都一样；末世是白的反光，白底上看不见才换成字色。
    public static func thread(_ skin: Skin) -> RGBA {
        switch skin.look {
        case .stardust: skin.ink
        case .paper: RGBA(0xC0492F)
        case .survival: skin.isLight ? skin.ink : RGBA(0xFFFFFF)
        case .cyber: skin.accent
        }
    }
}

/// 网页样式里的缓动曲线，逐帧画的时候用。
public enum StoryCurve {
    /// 样式里不写曲线时的那一条。
    public static func ease(_ x: Double) -> Double { bezier(0.25, 0.1, 0.25, 1, x) }

    public static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ x: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        func at(_ a: Double, _ b: Double, _ t: Double) -> Double { let u = 1 - t; return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t }
        var low = 0.0, high = 1.0
        for _ in 0..<30 { let mid = (low + high) / 2; if at(x1, x2, mid) < x { low = mid } else { high = mid } }
        return at(y1, y2, (low + high) / 2)
    }
}

import Foundation
import SRCore
import SRSkins

/// 下一站的卡在四套主题里的颜色和影子，五种配色都从网页读过。
public struct StoryStopPaint: Equatable, Sendable {
    public var fill: RGBA, title: RGBA, quiet: RGBA
    /// 地图下沿化进去的颜色。
    public var fade: RGBA
    /// 纸面上再罩的一层。
    public var wash: RGBA?
    public var shadow: RGBA?, shadowY: Double, shadowRadius: Double
    public var hairline: RGBA?
    /// 还没走到时按钮的底。
    public static let far = RGBA(0x7F7F7F, 0.2)

    public init(_ skin: Skin) {
        title = skin.ink; quiet = skin.mute; fade = skin.card; fill = skin.card
        shadowY = 0; shadowRadius = 0
        switch skin.look {
        case .stardust: break
        case .paper:
            wash = skin.palette == .standard ? RGBA(0xFFF0D2, 0.05) : RGBA(0xFFFFFF, 0.22)
            // 样式里的模糊是界面里半径的两倍。
            if skin.palette == .standard { shadow = RGBA(0x000000, 0.45); shadowY = 14; shadowRadius = 17 }
            else { shadow = RGBA(0x3C2814, 0.16); shadowY = 10; shadowRadius = 14; hairline = RGBA(0x3C2814, 0.12) }
        case .survival:
            let white = skin.palette == .white
            fill = white ? RGBA(0xFFFFFF, 0.82) : RGBA(0x161E28, 0.72)
            title = white ? RGBA(0x14202B) : RGBA(0xF2F5F4); quiet = title
        case .cyber: fill = RGBA(0x0C0E1E, 0.82)
        }
    }
}

/// 卡片进场：露出两成才开始，从下面 46 翻上来。
public enum StoryStopEntry {
    public static let threshold = 0.2
    public static let angle = -18.0, rise = 46.0, scale = 0.96
    public static let duration = 0.9, fade = 0.6
    public static let curve = (0.22, 1.2, 0.36, 1.0)
    /// `top`、`height` 是卡片，`viewport` 是滚动区；卡片比屏幕还高也能开始。
    public static func begins(top: Double, height: Double, viewport: Double) -> Bool {
        let seen = min(top + height, viewport) - max(top, 0)
        return seen > 0 && seen >= threshold * min(height, viewport)
    }
}

public extension StoryStopLayout {
    /// 卡片比正文两边各宽出多少。字很大时页边只有 20，少出去一点。
    var outset: CGFloat { scale > 1.6 ? 4 : 14 }
    /// 物件图：84 见方，离右边 12，在字那一块里上下居中；字往左让 104。
    static var objectSize: CGFloat { 84 }
    static var objectInset: CGFloat { 12 }
    static var textClear: CGFloat { 104 }
}

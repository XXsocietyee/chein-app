import Foundation
import SRCore
import SRSkins

/// 正文后面的影子，数从网页 `.rd .ln` 的计算样式读来，二十种配色都量过。
/// 星尘一层黑；末世三层深蓝，白配色只有一层白；城市两层黑；纸本没有。
public struct StoryTextShade: Equatable, Sendable {
    /// 界面用的模糊半径，是网页写的那个数的一半。
    public var color: RGBA, radius: Double, y: Double

    public static func layers(look: Look, pal: Palette) -> [StoryTextShade] {
        switch look {
        case .stardust: [.init(color: RGBA(0x000000, 0.55), radius: 5, y: 1)]
        case .paper: []
        case .survival where pal == .white: [.init(color: RGBA(0xFFFFFF, 0.6), radius: 6, y: 0)]
        case .survival:
            [.init(color: RGBA(0x060C16, 0.85), radius: 1, y: 1),
             .init(color: RGBA(0x060C16, 0.75), radius: 5, y: 0),
             .init(color: RGBA(0x060C16, 0.5), radius: 12, y: 0)]
        case .cyber:
            [.init(color: RGBA(0x000000, 0.65), radius: 1.5, y: 1),
             .init(color: RGBA(0x000000, 0.45), radius: 9, y: 0)]
        }
    }

    /// 红格信笺的格线。
    public static let rule = RGBA(0xB22E24, 0.3)
}

/// 纸本刚落笔的墨（网页 `paperInkColours`）：浅色墨偏暖，深色墨更深；字边洇开一点，0.7 秒干。
public struct StoryWetInk: Equatable, Sendable {
    /// 字色每一路要乘多少，墨全湿时。
    public let r: Double, g: Double, b: Double
    /// 外面那一圈洇开的浓淡；贴着字的那一圈是 `edge`。
    public let bleed: Double
    public static let edge = 0.9, edgeRadius = 0.25, bleedRadius = 1.25

    public init(ink: RGBA) {
        let bright = (ink.r * 0.3 + ink.g * 0.59 + ink.b * 0.11) * 255 > 128
        func shift(_ v: Double, _ by: Double) -> Double { v > 0 ? min(1, max(0, v + by / 255)) / v : 1 }
        r = bright ? shift(ink.r, 14) : 0.55
        g = bright ? shift(ink.g, 6) : 0.55
        b = bright ? shift(ink.b, -30) : 0.55
        bleed = bright ? 0.35 : 0.28
    }

    /// 湿度 `wet` 时每一路乘多少。
    public func scale(_ wet: Double) -> (r: Double, g: Double, b: Double) {
        (1 + (r - 1) * wet, 1 + (g - 1) * wet, 1 + (b - 1) * wet)
    }
}

import Foundation
import SRSkins

/// 掷骰的场地铺开时，顶栏后面那一条淡影（网页 stage.js 的 shade）：
/// 顶上的底色和字的对比度不到 4.8，就往字的反方向一次压 .02，最多 .6；从顶到 96 一样深，到 190 淡完。
public struct StoryPageShade: Equatable, Sendable {
    public static let solid = 96.0, end = 190.0
    public static let contrast = 4.8, step = 0.02, most = 0.6
    public static let fadeIn = 0.36, fadeOut = 0.36

    /// 压多深；0 是不用压。
    public let amount: Double
    /// 字是亮的就往黑压，字是暗的就往白压。
    public let isBlack: Bool

    /// `top` 是顶栏背后那一条的颜色，`ink` 是字的颜色。
    public init(top: RGBA, ink: RGBA) {
        let light = Self.luminance(ink)
        isBlack = light > 0.4
        let to = isBlack ? 0.0 : 1.0
        var a = 0.0
        while a < Self.most, Self.ratio(light, Self.luminance(Self.mix(top, to, a))) < Self.contrast { a += Self.step }
        amount = (a * 100).rounded() / 100
    }

    /// 顶上那条的颜色就是 `Skin.sky` 的第一格，和网页从画面上取的平均色很近（末世黄差得最多，淡影差 .04）。
    public init(_ skin: Skin) { self.init(top: skin.sky.first ?? skin.ground, ink: skin.ink) }

    /// 离屏幕顶 `y` 的地方有多深。
    public func opacity(at y: Double) -> Double {
        y <= Self.solid ? amount : y >= Self.end ? 0 : amount * (Self.end - y) / (Self.end - Self.solid)
    }

    static func ratio(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
    static func luminance(_ c: RGBA) -> Double {
        func f(_ v: Double) -> Double { v <= 0.04 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
    }
    private static func mix(_ c: RGBA, _ to: Double, _ t: Double) -> RGBA {
        var out = c
        out.r += (to - c.r) * t; out.g += (to - c.g) * t; out.b += (to - c.b) * t
        return out
    }
}

import Foundation
import SRCore
import SRSkins

/// 章封面上，「第几章 · 几站」、章名和简介底下压的那一层。
/// 底下的图换来换去，不知道哪一粒最亮，就照最坏的算：亮字底下是纯白、深字底下是纯黑，压到每一行字都有 4.5。
/// 从头一行字上面一点起压足，一直到屏底；往上 `fade` 点化开，不留边。
public struct StoryGateVeil: Equatable, Sendable {
    public static let contrast = 4.5, step = 0.01, gap = 10.0, fade = 72.0

    /// 用什么颜色压、压多实。
    public let color: RGBA, amount: Double

    public init(_ skin: Skin) {
        let words = Self.words(skin), isPale = StoryPageShade.luminance(skin.look == .survival ? RGBA(0xffffff) : skin.ink) > 0.4
        let color = skin.look == .survival ? RGBA(0x000000) : skin.ground
        var a = 0.0
        while a < 1, words.contains(where: { Self.contrast(of: $0, on: Self.worst(isPale), color, a) < Self.contrast }) { a += Self.step }
        self.color = color; amount = min(1, (a * 100).rounded() / 100)
    }

    /// 封面上写着的几种字：末世一律白字，次要的八成；别的用主题自己的。
    public static func words(_ skin: Skin) -> [RGBA] { skin.look == .survival ? [RGBA(0xffffff), RGBA(0xffffff, 0.8)] : [skin.ink, skin.mute] }

    /// 图上最不利的那一粒。
    static func worst(_ isPale: Bool) -> RGBA { RGBA(isPale ? 0xffffff : 0x000000) }

    /// 这一粒上压了 `amount` 以后，字和它差多少。字自己半透明的先和底混好。
    static func contrast(of word: RGBA, on dot: RGBA, _ color: RGBA, _ amount: Double) -> Double {
        let under = mix(dot, color, amount), seen = mix(under, word, word.a)
        return StoryPageShade.ratio(StoryPageShade.luminance(seen), StoryPageShade.luminance(under))
    }
    private static func mix(_ a: RGBA, _ b: RGBA, _ t: Double) -> RGBA {
        var c = a
        c.r += (b.r - a.r) * t; c.g += (b.g - a.g) * t; c.b += (b.b - a.b) * t
        return c
    }

    /// 离封面顶 `y` 的地方有多实。`top` 是头一行字的上沿。
    public func opacity(at y: Double, top: Double) -> Double {
        let full = top - Self.gap, u = min(1, max(0, (y - (full - Self.fade)) / Self.fade))
        return amount * u * u * (3 - 2 * u)
    }
    /// 画成一条渐变：从 `top` 上面 `gap + fade` 起，高 `gap + fade` 的那一段，每一格多实。
    public func stops(_ count: Int = 9) -> [Double] {
        let n = max(2, count)
        return (0..<n).map { opacity(at: -Self.gap - Self.fade + Self.fade * Double($0) / Double(n - 1), top: 0) }
    }
}

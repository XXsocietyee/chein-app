import Foundation
import SRCore
import SRSkins

/// 做完的一站留在故事里的版式。390 宽的网页上量的，字号类的再乘系统字号的倍数。
public enum StoryEchoMetrics {
    /// 行首外面那颗记号：画布 14 见方，中心落在正文左边 14、往下 15.9 的地方。
    public static let markSize = 14.0, markX = -21.0
    public static func markY(scale: Double) -> Double { 15.9 * scale - markSize / 2 }

    public static let answerSize = 16.0, answerLine = 30.4
    /// 「已完成」离左边的答案 8；自己占一行时也空 8。
    public static let doneSize = 12.0, doneInset = 8.0, doneLine = 24.0
    /// 写过的话上面：「已完成」离顶 8，离字 10（网页两个外边距叠在一起，不是 10 + 6）。
    public static let doneTop = 8.0, doneBelow = 10.0
    public static let inkBelow = 22.0
    /// 最后一段正文后面 26，不是平常的 22。页面自己已经留了 `pageBelow`。
    public static let lastBelow = 26.0, pageBelow = 24.0
    public static let picture = (width: 132.0, height: 88.0)

    public static func pictureRadius(_ look: Look) -> Double { switch look { case .survival: 8; case .cyber: 0; case .stardust, .paper: 3 } }
}

/// 这一路留在记号上的样子，照 dot.js 的 `marks()`：外面一圈画到哪，边上磕掉几个口。剧情选择没有对错，不算在里面。
public struct StoryEchoMarks: Equatable, Sendable {
    /// 一次就答对的占全部题的几成。
    public var ring: Double
    /// 答错过几次，最多 9 个口。
    public var nicks: Int
    public static let none = StoryEchoMarks(ring: 0, nicks: 0)

    init(ring: Double, nicks: Int) { self.ring = ring; self.nicks = nicks }
    public init(first: Int, wrong: Int, questions: Int) {
        ring = questions > 0 ? min(1, max(0, Double(first) / Double(questions))) : 0
        nicks = min(9, max(0, wrong))
    }
}

/// 手写用的几种颜色。照 echo.js 的 `INK.color` 和 kind.js 的 `NEON`：不是主题的强调色。
public struct StoryInkPaint: Equatable, Sendable {
    /// 墨：深底往白里兑四分之一，浅底往黑里兑一半多。
    public var ink: RGBA
    /// 拓石裂缝里填的金。
    public var vein: RGBA
    /// 灯管的颜色跟配色走，没通电的管子是灰的。
    public var neon: RGBA, tube: RGBA

    public init(_ skin: Skin) {
        ink = skin.isLight ? Self.mix(skin.ink, RGBA(0x0C0A08), 0.55) : Self.mix(skin.ink, RGBA(0xFFFFFF), 0.25)
        vein = skin.isLight ? RGBA(0xB8842B) : RGBA(0xEDBB5C)
        neon = switch skin.palette {
        case .standard: RGBA(0xFF4A63)
        case .white: RGBA(0xFF5A4A)
        case .blue: RGBA(0xFF4F8B)
        case .red: RGBA(0xFFB03A)
        case .yellow: RGBA(0xFF6A3D)
        }
        tube = RGBA(0x6B7080)
    }

    static func mix(_ a: RGBA, _ b: RGBA, _ t: Double) -> RGBA {
        var c = a
        c.r += (b.r - a.r) * t; c.g += (b.g - a.g) * t; c.b += (b.b - a.b) * t
        return c
    }
}

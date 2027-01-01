import Foundation
import SRCore
import SRSkins

/// 纪念卡的卡面：底、字色、圆角。数字逐个量自网页 `.sc__face`（四套主题各自一条，有覆盖的以浏览器算出来的为准）。
public struct StoryCardLook: Equatable, Sendable {
    public enum Fill: Equatable, Sendable {
        /// 顶边正中往下暗下去的一团光：`radial-gradient(120% 80% at 50% 0%, …)`。
        case glow(top: RGBA, edge: RGBA)
        case flat(RGBA)
        /// 沿一个角度走，角度照 CSS：0 朝上，顺时针。
        case slope([Stop], degrees: Double)
    }
    public struct Stop: Equatable, Sendable {
        public var color: RGBA, at: Double
        public init(_ color: RGBA, _ at: Double) { self.color = color; self.at = at }
    }

    public var fill: Fill, ink: RGBA, mute: RGBA, accent: RGBA, corner: Double
    /// 章号圆圈里的字：页面的底色。
    public var ground: RGBA

    /// 网页一屏 844 高，卡在 190 到 610。末世那块毛玻璃后面透出来的，就是这一段天。
    static let screen = 844.0, cardTop = 190.0, cardBottom = 610.0

    /// `shared`：分享图。那里没有天，末世的玻璃垫在底色上。
    public init(_ skin: Skin, shared: Bool = false) {
        ink = skin.ink; mute = skin.mute; accent = skin.accent; ground = skin.ground
        switch skin.look {
        case .stardust:
            corner = 22
            fill = skin.palette == .white ? .glow(top: RGBA(0xFFFFFF), edge: RGBA(0xE4E7ED)) : .glow(top: RGBA(0x1D1F26), edge: RGBA(0x08080A))
        case .paper:
            corner = 6
            fill = .flat(Self.mix(skin.ground, RGBA(0xFFFFFF), 0.1))
        case .survival:
            corner = 22
            ink = RGBA(0xF2F5F4); mute = RGBA(0xF2F5F4, 0.7)
            let glass = RGBA(0xDCE4E6), sky = skin.sky
            if shared || sky.count < 2 {
                fill = .flat(Self.mix(skin.ground, glass, 0.2))
            } else {
                let from = Self.cardTop / Self.screen, to = Self.cardBottom / Self.screen
                let inside = sky.indices.map { Double($0) / Double(sky.count - 1) }.filter { $0 > from && $0 < to }
                fill = .slope(([from] + inside + [to]).map { Stop(Self.mix(Self.sky(sky, $0), glass, 0.2), ($0 - from) / (to - from)) }, degrees: 180)
            }
        case .cyber:
            corner = 14
            fill = .slope([Stop(Self.mix(skin.ground, skin.accent2, 0.2), 0), Stop(skin.ground, 1)], degrees: 160)
        }
    }

    public static func mix(_ a: RGBA, _ b: RGBA, _ t: Double) -> RGBA {
        var c = a
        c.r += (b.r - a.r) * t; c.g += (b.g - a.g) * t; c.b += (b.b - a.b) * t
        return c
    }
    private static func sky(_ all: [RGBA], _ at: Double) -> RGBA {
        let p = min(1, max(0, at)) * Double(all.count - 1), i = min(all.count - 2, Int(p))
        return mix(all[i], all[i + 1], p - Double(i))
    }

    /// CSS 渐变线的两头，按卡的宽高换成 0...1 的位置（可以在卡外面）。
    public static func line(degrees: Double, width: Double, height: Double) -> (x0: Double, y0: Double, x1: Double, y1: Double) {
        let a = degrees * .pi / 180, dx = sin(a), dy = -cos(a), half = (abs(width * dx) + abs(height * dy)) / 2
        return (0.5 - dx * half / width, 0.5 - dy * half / height, 0.5 + dx * half / width, 0.5 + dy * half / height)
    }
}

/// 反光：一团白，亮的地方跟着手指、手机和卡转到的角度走。照 `.sc__glare`。
public enum StoryCardGlare {
    public static let peak = 0.75, strength = 0.18

    /// `lightX`、`lightY` 是手指或手机倾斜的位置；返回光心（正面坐标里的比例）和半径（点）。
    public static func place(angle: Double, lightX: Double, lightY: Double, width: Double, height: Double) -> (x: Double, y: Double, radius: Double) {
        let turn = (angle.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 360, x = lightX + turn
        // 网页画到最远的角，亮的部分到它的 45% 为止。
        let far = hypot(max(abs(x), abs(1 - x)) * width, max(abs(lightY), abs(1 - lightY)) * height)
        // 背面是翻过来的，左右对调。
        return (StoryCardSpin.isBack(angle) ? 1 - x : x, lightY, far * 0.45)
    }
}

/// 没写过话时，卡上放结局的最后一句：两档字号，行高 1.5。照 `.ec-q`。
public extension StoryCardWords {
    static let quoteLead = 1.5
    static func quoteSize(count: Int, dice: Bool) -> Double { count > 20 ? (dice ? 19 : 24) : (dice ? 25 : 30) }

    static func quote(_ text: String, dice: Bool, wordStarts: Set<Int>? = nil, measure: @escaping Measure = plainWidth) -> StoryCardLines {
        let chars = Array(clean(text).map { $0.isNewline ? " " : $0 }), size = quoteSize(count: chars.count, dice: dice), room = dice ? 134.0 : 206.0
        let rows = wrap(chars, widths: chars.map { measure($0, size) }, width: 257, wordStarts: wordStarts).map { String(chars[$0]) }
        let tall = Double(rows.count) * size * quoteLead
        return StoryCardLines(size: size, lines: rows, scale: tall > room ? room / tall : 1, leading: quoteLead)
    }
}

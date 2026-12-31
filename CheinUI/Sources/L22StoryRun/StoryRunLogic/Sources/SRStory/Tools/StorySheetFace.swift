import Foundation
import SRCore
import SRSkins

/// 弹层外形：离边 8 的一块，四套各一种材料。数从网页的 `.sh` 上读出来。
public struct StorySheetFace: Equatable, Sendable {
    public static let inset = 8.0
    /// 顶上那一小条离顶多远；它下面到标题、正文左右、正文到底各留多少。
    public static let grabTop = 8.0, top = 16.0, side = 22.0, bottom = 30.0
    public static let grabAlpha = 0.18

    public enum SheetMaterial: Equatable, Sendable {
        /// 透得出后面的玻璃，一圈彩边。`dew` 是玻璃上的水珠。
        case glass(rim: Double, dew: Dew)
        /// 撕边的纸，用这一套自己的纸；`lift` 是比页面亮多少。
        case paper(lift: Double, vignette: RGBA)
        /// 交通卡：顶上一道线路色。
        case card(stripe: Double)
    }
    public enum Dew: Equatable, Sendable { case none, drops, frost, glare, mist }

    public var radius: Double
    /// 从上到下。玻璃的两格是盖在模糊上面的颜色。
    public var fill: [RGBA]
    /// 顶上那层亮光，走到 46% 就没有了。
    public var shine: RGBA?
    /// 「减弱透明」时的实底。
    public var solid: RGBA
    public var material: SheetMaterial
    public var shadow: Shadow
    public var grab: Grab
    /// 右上角的关闭：看得见的是 30，点得到的是 44。
    public var close: StoryToolsFace.Key, closeRadius: Double
    /// 弹层里的字和底，和页面上的不是同一组。
    public var ink: RGBA, mute: RGBA, ground: RGBA, accent: RGBA, isLight: Bool

    public struct Grab: Equatable, Sendable { public var width: Double, height: Double, radius: Double }
    public struct Shadow: Equatable, Sendable { public var alpha: Double, radius: Double, y: Double }

    public init(_ skin: Skin) {
        let white = RGBA(0xFFFFFF)
        grab = Grab(width: 36, height: 5, radius: 3); closeRadius = 15
        accent = skin.accent; ink = white; isLight = false
        switch skin.look {
        case .stardust:
            radius = 34; fill = [RGBA(0x0C0D14, skin.palette == .white ? 0.68 : 0.46)]; solid = RGBA(0x1E1F25)
            material = .glass(rim: 0.9, dew: .none); shadow = Shadow(alpha: 0.4, radius: 30, y: 24)
            mute = RGBA(0xEBECF5, 0.76); ground = RGBA(0x0B0B10); accent = white
            close = .init(fill: RGBA(0xFFFFFF, 0.1), ink: white)
        case .paper:
            let night = skin.palette == .standard
            radius = 0; fill = [skin.ground]; solid = skin.card
            let lift = switch skin.palette { case .white, .red: 0.45; case .yellow: 0.3; case .blue: 0.2; case .standard: 0.026 }
            material = .paper(lift: lift, vignette: night ? RGBA(0x000000, 0.22) : RGBA(0x6E4614, 0.06)); shadow = Shadow(alpha: night ? 0.6 : 0.34, radius: 16, y: 6)
            grab = Grab(width: 46, height: 2, radius: 0)
            ink = skin.ink; mute = skin.mute; ground = skin.ground; isLight = skin.isLight
            var wash = skin.ink; wash.a = 0.08; close = .init(fill: wash, ink: skin.ink)
        case .survival:
            radius = 34; ground = RGBA(0x141C24); mute = RGBA(0xFFFFFF, 0.88); solid = RGBA(0x38434E); shine = RGBA(0xFFFFFF, 0.05)
            var dew = Dew.drops
            switch skin.palette {
            case .standard: fill = [RGBA(0x1E2630, 0.62)]
            case .red: fill = [RGBA(0x263442, 0.6)]
            case .blue: fill = [RGBA(0x344862, 0.74)]; shine = RGBA(0xEBF4FF, 0.06); solid = RGBA(0x4F627B); dew = .frost
            case .yellow: fill = [RGBA(0x164C92, 0.7)]; shine = RGBA(0xFFECC8, 0.06); solid = RGBA(0x2C5F9A); dew = .glare
            case .white:
                fill = [RGBA(0xF8F2E8, 0.76)]; shine = RGBA(0xFFFAF0, 0.2); solid = RGBA(0xE8E2D8); dew = .mist
                ink = RGBA(0x1B1F24); mute = RGBA(0x454B53); ground = RGBA(0xF6F1E8); isLight = true
            }
            material = .glass(rim: 0.4, dew: dew); shadow = Shadow(alpha: 0.34, radius: 35, y: 28)
            var wash = ink; wash.a = 0.16; close = .init(fill: wash, ink: ink)
        case .cyber:
            radius = 22; fill = [RGBA(0x1C1D22), RGBA(0x131418)]; solid = RGBA(0x16171B); material = .card(stripe: 5); shadow = Shadow(alpha: 0.5, radius: 40, y: 30)
            ink = RGBA(0xF4F5F7); mute = RGBA(0xA9AEB8); ground = RGBA(0x0B0C0F)
            close = .init(fill: RGBA(0x262830), ink: ink); closeRadius = 10
        }
    }

    /// 弹层里的按钮、行、收藏都用这一套颜色。
    public static func dress(_ skin: Skin) -> Skin {
        let face = StorySheetFace(skin); var s = skin
        s.ink = face.ink; s.mute = face.mute; s.dim = face.mute; s.ground = face.ground; s.accent = face.accent; s.isLight = face.isLight
        s.primary.fill = face.ink; s.primary.ink = face.ground
        if skin.look == .survival { s.primary.fill = face.isLight ? RGBA(0x1B1F24) : RGBA(0xFFFFFF); s.primary.ink = face.isLight ? RGBA(0xFFFFFF) : RGBA(0x14202B) }
        return s
    }

    /// 这一块要多高：正文量出来多高就多高。系统算高度时不含底下的安全区，要减掉。
    public static func height(content: Double, grab: Grab, safeBottom: Double) -> Double {
        max(120, grabTop + grab.height + content + inset - safeBottom)
    }
}

/// 纸本的毛边：离边 0.4～3，慢慢起伏，加一点纤维的毛刺。同一个 `seed` 拉高拉低时，左上不会跳。
public enum StoryTornEdge {
    public struct Point: Equatable, Sendable { public var x: Double, y: Double }
    public static let step = 3.0

    public static func path(width w: Double, height h: Double, seed: Int = 7, fringe: Bool = false) -> [Point] {
        guard w > 12, h > 12 else { return [Point(x: 0, y: 0), Point(x: w, y: 0), Point(x: w, y: h), Point(x: 0, y: h)] }
        func side(_ n: Int, _ length: Double, _ map: (Double, Double) -> Point) -> [Point] {
            func r(_ k: Int) -> Double { SkinScene.chance(seed &* 7919 &+ n &* 104_729 &+ k) }
            let a = 0.35 + r(1) * 0.45, f = 0.01 + r(2) * 0.02, p = r(3) * 6.28, a2 = 0.15 + r(4) * 0.25, f2 = 0.05 + r(5) * 0.06, p2 = r(6) * 6.28
            let from = 1 + r(7) * 1.5, to = length - 1 - r(8) * 1.5, count = max(6, Int((length / step).rounded()))
            return (0...count).map { k in
                let t = min(to, from + Double(k) * step)
                let slow = a * sin(t * f + p), fast = a2 * sin(t * f2 + p2), hair = r(20 + k * 2) * 0.7
                let d = min(3, max(0.4, 1.3 + slow + fast + hair))
                return map(t, fringe ? max(0, d - 0.5 - r(21 + k * 2) * 0.9) : d)
            }
        }
        // 下边倒着走，左边也是，一圈接得上。
        var all = side(0, w) { Point(x: $0, y: $1) }
        all += side(1, h) { Point(x: w - $1, y: $0) }
        all += side(2, w) { Point(x: $0, y: h - $1) }.reversed()
        all += side(3, h) { Point(x: $1, y: $0) }.reversed()
        return all
    }

    /// 印油没有印齐的按钮边：上下各十格、左右各四格，每个点往里收 0～1.7。
    public static func rough(width w: Double, height h: Double, seed: Int = 3) -> [Point] {
        func r(_ k: Int) -> Double { SkinScene.chance(seed &* 6007 &+ k) * 1.7 }
        let top = (0...10).map { Point(x: w * Double($0) / 10, y: r($0)) }, right = (1...4).map { Point(x: w - r(20 + $0), y: h * Double($0) / 4) }
        let bottom = (1...10).map { Point(x: w * (1 - Double($0) / 10), y: h - r(40 + $0)) }, left = (1...3).map { Point(x: r(60 + $0), y: h * (1 - Double($0) / 4)) }
        return top + right + bottom + left
    }
}

import Foundation
import SRCore
import SRSkins

/// 背包、线索和提示条的版式和颜色，照网页弹层里量的数。
public struct StoryToolsFace: Equatable, Sendable {
    public struct Key: Equatable, Sendable { public var fill: RGBA, ink: RGBA }
    public var primary: Key, secondary: Key
    /// 按钮圆角；nil 是两头圆。
    public var keyRadius: Double?
    /// 字距，占字号的比例。只给中文用。
    public var keyTracking: Double
    public var keySerif: Bool
    /// 选中的那一页：底和字。
    public var tab: RGBA, tabInk: RGBA

    public init(_ skin: Skin) {
        primary = Key(fill: skin.primary.fill, ink: skin.primary.ink)
        keyTracking = 0; keySerif = false
        tab = skin.ink; tabInk = skin.ground
        switch skin.look {
        case .stardust: secondary = Key(fill: Self.alpha(skin.ink, 0.1), ink: skin.ink)
        case .paper:
            primary = Key(fill: skin.accent, ink: skin.isLight ? RGBA(0xFBF6EC) : skin.ground)
            secondary = Key(fill: Self.alpha(skin.ink, 0.09), ink: skin.ink)
            keyRadius = 2; keyTracking = 0.24; keySerif = true
        case .survival:
            secondary = Key(fill: Self.alpha(skin.ink, 0.15), ink: skin.ink)
            tab = RGBA(0xF2F5F4); tabInk = RGBA(0x14181A)
        case .cyber:
            primary = Key(fill: skin.accent, ink: RGBA(0x0B0C0F))
            secondary = Key(fill: RGBA(0x262830), ink: RGBA(0xF4F5F7))
            keyRadius = 10; keyTracking = 0.04
        }
    }

    private static func alpha(_ c: RGBA, _ a: Double) -> RGBA { var c = c; c.a = a; return c }

    /// 印油上的小白点用，同一个编号永远同一个数。
    public static func chance(_ i: Int, _ n: Int) -> Double { SkinScene.chance(i &* 31 &+ n &* 7001) }

    /// 盖章那几下的曲线：压（cubic-bezier .3 1.5 .5 1）、弹出来（.3 1.7 .5 1）、画线（.3 .7 .2 1）。
    public static func press(_ t: Double) -> Double { bezier(0.3, 1.5, 0.5, 1, t) }
    public static func pop(_ t: Double) -> Double { bezier(0.3, 1.7, 0.5, 1, t) }
    public static func draw(_ t: Double) -> Double { bezier(0.3, 0.7, 0.2, 1, t) }

    /// 和 CSS 的 cubic-bezier 一样：先找到横坐标是 `t` 的那一点，再读纵坐标。
    static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ t: Double) -> Double {
        if t <= 0 { return 0 }; if t >= 1 { return 1 }
        func at(_ a: Double, _ b: Double, _ s: Double) -> Double { let r = 1 - s; return 3 * r * r * s * a + 3 * r * s * s * b + s * s * s }
        var low = 0.0, high = 1.0
        for _ in 0..<40 { let mid = (low + high) / 2; if at(x1, x2, mid) < t { low = mid } else { high = mid } }
        return at(y1, y2, (low + high) / 2)
    }

    /// 灰底：网页一律是中灰加透明，深浅底都用同一个。
    public static func gray(_ a: Double) -> RGBA { RGBA(0x7F7F7F, a) }
    public static let tabs = gray(0.14), panel = gray(0.12), slot = gray(0.10), filled = gray(0.16), slotLine = gray(0.14)
    public static let pip = gray(0.30), track = gray(0.35), task = gray(0.20), divider = gray(0.18)
    public static let done = RGBA(0x34C759), doneInk = RGBA(0xFFFFFF)

    /// 三个数前面的小图。这里的闪电比顶栏的亮，幸运是绿的。
    public static func tint(_ kind: StatKind) -> RGBA {
        switch kind { case .hp: RGBA(0xFF453A); case .sta: RGBA(0xFFD60A); case .luck: RGBA(0x34C759) }
    }
    /// 换页：选中块滑过去、高度跟着变。
    public static let slide = (0.45, 0.0, 0.2, 1.0), slideTime = 0.5, pageShift = 26.0
    /// 格子再多就不画小点了，一行放不下。
    public static func pips(_ capacity: Int) -> Int { (1...12).contains(capacity) ? capacity : 0 }
}

/// 获得道具的那条提示：从右边滑进来。
public enum StoryNoticeMotion {
    public static let width = 260.0, trailing = 12.0
    /// 安全区往下：右边那几个按钮下面 6，网页是屏幕顶下 148。
    public static let top = 6 + StoryHudLayout.below + StoryHudLayout.disc + 6
    public static let stay = 2.6, slide = 0.6, fade = 0.3, gone = 0.5
    public static let curve = (0.2, 1.2, 0.3, 1.0)
    /// 藏着的时候往右挪自己宽度的 1.2 倍。
    public static let hidden = 1.2
}

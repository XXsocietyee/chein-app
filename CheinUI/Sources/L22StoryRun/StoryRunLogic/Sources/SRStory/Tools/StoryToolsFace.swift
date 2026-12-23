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

    public init(_ skin: Skin) {
        primary = Key(fill: skin.primary.fill, ink: skin.primary.ink)
        keyTracking = 0; keySerif = false
        switch skin.look {
        case .stardust: secondary = Key(fill: Self.alpha(skin.ink, 0.1), ink: skin.ink)
        case .paper:
            primary = Key(fill: skin.accent, ink: skin.isLight ? RGBA(0xFBF6EC) : skin.ground)
            secondary = Key(fill: Self.alpha(skin.ink, 0.09), ink: skin.ink)
            keyRadius = 2; keyTracking = 0.24; keySerif = true
        case .survival: secondary = Key(fill: Self.alpha(skin.ink, 0.15), ink: skin.ink)
        case .cyber:
            primary = Key(fill: skin.accent, ink: RGBA(0x0B0C0F))
            secondary = Key(fill: RGBA(0x262830), ink: RGBA(0xF4F5F7))
            keyRadius = 10; keyTracking = 0.04
        }
    }

    private static func alpha(_ c: RGBA, _ a: Double) -> RGBA { var c = c; c.a = a; return c }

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
    public static let width = 260.0, trailing = 12.0, top = 58.0
    public static let stay = 2.6, slide = 0.6, fade = 0.3, gone = 0.5
    public static let curve = (0.2, 1.2, 0.3, 1.0)
    /// 藏着的时候往右挪自己宽度的 1.2 倍。
    public static let hidden = 1.2
}

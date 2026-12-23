import SRCore
import SRStory
import SwiftUI

/// 本组界面用的皮肤口子。真正的四套主题 × 五种配色由 Skins/（app-base 组）提供，集成时由组长接上；
/// 各代理只读这几项，不自己写死颜色。
public struct StorySkin {
    public var look: Look, pal: Palette
    public var ground: Color, ink: Color, inkSoft: Color, accent: Color
    public var isLight: Bool
    /// 正文字体名；nil 用系统字体。字号一律跟系统字号走（relativeTo: .body）。
    public var bodyFont: String?
    /// 手写体，只给玩家写过的话和纪念卡用。
    public var handFont: String?

    public init(look: Look, pal: Palette, ground: Color, ink: Color, inkSoft: Color, accent: Color, isLight: Bool,
                bodyFont: String? = nil, handFont: String? = nil) {
        self.look = look; self.pal = pal; self.ground = ground; self.ink = ink; self.inkSoft = inkSoft; self.accent = accent
        self.isLight = isLight; self.bodyFont = bodyFont; self.handFont = handFont
    }

    public func body(_ size: CGFloat = 17) -> Font {
        bodyFont.map { .custom($0, size: size, relativeTo: .body) } ?? .system(.body)
    }

    public static let preview = StorySkin(look: .stardust, pal: .standard, ground: .black, ink: .white,
                                          inkSoft: .white.opacity(0.62), accent: .white, isLight: false)
}

private struct StorySkinKey: EnvironmentKey { static let defaultValue = StorySkin.preview }

public extension EnvironmentValues {
    var storySkin: StorySkin {
        get { self[StorySkinKey.self] }
        set { self[StorySkinKey.self] = newValue }
    }
}

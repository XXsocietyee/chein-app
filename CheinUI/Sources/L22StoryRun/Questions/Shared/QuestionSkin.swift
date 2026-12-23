import SwiftUI

/// 题目界面用的皮肤口子。真正的四套主题 × 五种配色由 Skins/（app-base 组）提供，集成时由组长接上；
/// 各代理只读这几项，不自己写死颜色。对应原型 core.js 的 theme()。
public struct QZSkin {
    public var look: QZLook, palette: QZPalette
    /// 底色、字色、最深的墨、强调色、金色、城市主题的灯管色。
    public var ground: Color, ink: Color, deep: Color, accent: Color, gold: Color, neon: Color
    public var isLight: Bool
    public var titleFont: String?, handFont: String?

    public init(look: QZLook, palette: QZPalette = .standard, ground: Color, ink: Color, deep: Color, accent: Color,
                gold: Color, neon: Color, isLight: Bool, titleFont: String? = nil, handFont: String? = nil) {
        self.look = look; self.palette = palette; self.ground = ground; self.ink = ink; self.deep = deep
        self.accent = accent; self.gold = gold; self.neon = neon; self.isLight = isLight
        self.titleFont = titleFont; self.handFont = handFont
    }

    public static let preview = QZSkin(look: .stardust, ground: Color(red: 0.04, green: 0.04, blue: 0.04),
                                       ink: Color(red: 0.95, green: 0.95, blue: 0.94), deep: .white, accent: .white,
                                       gold: Color(red: 0.93, green: 0.73, blue: 0.36),
                                       neon: Color(red: 1, green: 0.29, blue: 0.39), isLight: false)
}

private struct QZSkinKey: EnvironmentKey { static let defaultValue = QZSkin.preview }

public extension EnvironmentValues {
    var qzSkin: QZSkin {
        get { self[QZSkinKey.self] }
        set { self[QZSkinKey.self] = newValue }
    }
}

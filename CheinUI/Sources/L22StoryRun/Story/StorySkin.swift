import CoreText
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 本组界面用的颜色和字体。数值全部来自 `Skin.of(look, pal)`，这里只换成界面能用的类型。
public struct StorySkin {
    public let look: Look, pal: Palette
    public internal(set) var ground: Color, ink: Color, inkSoft: Color, accent: Color
    public internal(set) var isLight: Bool
    /// 正文字体名；nil 用系统字体。字号一律跟系统字号走（relativeTo: .body）。
    public let bodyFont: String?
    /// 手写体，只给玩家写过的话和纪念卡用。
    public let handFont: String?
    let base: Skin

    public init(_ look: Look, _ pal: Palette = .standard) {
        let base = Skin.of(look, pal), fonts = StoryFonts.shared
        self.look = look; self.pal = pal; self.base = base
        ground = Color(base.ground); ink = Color(base.ink); inkSoft = Color(base.dim); accent = Color(base.accent); isLight = base.isLight
        bodyFont = look == .paper ? fonts.kai : nil; handFont = fonts.hand
    }

    public func body(_ size: CGFloat = 17) -> Font {
        bodyFont.map { .custom($0, size: size, relativeTo: .body) } ?? .system(.body)
    }

    /// 底和字临时换成这两样，别的不变。题把整屏换了颜色时，顶栏用它。
    public func on(ground: RGBA, ink: RGBA, isLight: Bool) -> StorySkin {
        var s = self
        s.ground = Color(ground); s.ink = Color(ink); s.inkSoft = Color(ink).opacity(0.62); s.isLight = isLight
        return s
    }

    public static let preview = StorySkin(.stardust)
}

/// 不跟主题变的颜色：看大图的黑底，彩色小牌上的深字，纸章本来的纸和印油。只在这里写。
enum StoryPaint {
    static let dark = Color.black, light = Color.white
    static let caption = Color(RGBA(0xF4F3EE)), lampButton = Color(RGBA(0x333333))
    static let stampPaper = Color(RGBA(0xFAF6EC)), stampBlank = Color(RGBA(0xD9D2C2)), stampInk = Color(RGBA(0x8A2B1C))
    /// 红印的印泥。
    static let seal = Color(RGBA(0xBA261E))
    /// 得分条从左到右。
    static let score = [RGBA(0x34C759), RGBA(0x32ADE6), RGBA(0xAF52DE), RGBA(0xFF7A18)].map { Color($0) }
}

/// 字体名只认一次。`SkinFont` 负责登记字体文件；没有这个字体时系统会悄悄给别的，所以要核对名字。
private struct StoryFonts {
    static let shared = StoryFonts()
    let kai: String?, hand: String?
    init() {
        _ = (SkinFont.title(17), SkinFont.body(.paper)) // 两种字体各自登记
        func have(_ name: String) -> String? { CTFontCopyPostScriptName(CTFontCreateWithName(name as CFString, 12, nil)) as String == name ? name : nil }
        kai = have("CYWenKai-Regular") ?? have("NotoSerifSC-Regular")
        hand = have("MaShanZheng-Regular") ?? kai
    }
}

private struct StorySkinKey: EnvironmentKey { static let defaultValue = StorySkin.preview }

public extension EnvironmentValues {
    var storySkin: StorySkin {
        get { self[StorySkinKey.self] }
        set { self[StorySkinKey.self] = newValue }
    }
}

import SwiftUI

/// cloud-1209 gameplay pieces: the look tokens of the owner's app prototype (XXsocietyee/chengyin,
/// branch `design/prototype-web`, `prototype/web/src/world/palettes.css`, `palettes.js`, `world.css:17-22`,
/// `gameskin.css:11-17`). Four looks × five palettes plus the 圣诞 palette, values copied 1:1.
///
/// Read from `look_json` for ANY topic (style + palette), never from a topic id. The one exception is 圣诞
/// (`palette: "XMAS"`), which the server sends only for the 圣诞寻树 topics; the editor never offers it
/// (`CYThemeLook.Palette.allCases` does not contain it).
///
/// Behind `NativeR2Flags.gameplayPieces`: while it is off, `CYThemeLook.colors` keeps the earlier table and
/// Release paints exactly as before. The new gameplay views read `prototypeColors` / `prototype` directly.
extension CYThemeLook {
    /// The wire value of the 圣诞 palette (`look_json.palette`). Only the 圣诞寻树 topics carry it.
    static let xmasPaletteRaw = "XMAS"

    /// A code-built 圣诞 look (fixtures, previews). Product code reads it from `look_json` instead.
    static var xmas: CYThemeLook {
        var look = CYThemeLook(style: .stardust)
        look.isXmas = true
        return look
    }

    /// `--bg / --ink / --mute / --acc / --acc2 / --card / --popc / --ctl / --dim` of the prototype.
    var prototypeColors: CYThemeLookColors {
        if isXmas { return Self.xmasColors }
        var base = Self.prototypeTable(style, palette)
        // `params.neon` is the author's own choice on a cyber look: it still wins on the default palette.
        if style == .cyber, palette == .black {
            switch neon {
            case .cyanPink: base.a = CYRGB(hex: 0x2DE2E6); base.b = CYRGB(hex: 0xFF3B6B)
            case .redCyan: base.a = CYRGB(hex: 0xFF2E4C); base.b = CYRGB(hex: 0x2DE2E6)
            case .yellowCyan: break
            }
        }
        return base
    }

    /// Font, radius, cut-corner and light/dark tokens of the prototype look.
    var prototype: CYLookPrototypeTokens { CYLookPrototypeTokens(look: self) }

    /// The 配色 row order of the prototype panel (`palettes.js` PAL_ORDER). Stardust keeps the catalogue order.
    static func prototypePaletteOrder(_ style: Style) -> [Palette] {
        switch style {
        case .paper: return [.white, .red, .yellow, .blue, .black]
        case .survival: return [.yellow, .blue, .black, .red, .white]
        case .cyber: return [.white, .blue, .red, .yellow, .black]
        case .stardust: return [.black, .blue, .red, .yellow, .white]
        }
    }

    /// The prototype's own palette names (`palettes.js` PAL_LABELS: 宣纸 / 雷暴 / 黄昏 …); stardust has none and keeps
    /// the catalogue name (星尘 · 黑 …).
    var prototypePaletteTitleKey: LocalizedStringKey {
        if isXmas { return "gameplay.look.xmas" }
        guard style != .stardust else { return paletteTitleKey }
        return LocalizedStringKey("gameplay.look.palette." + style.rawValue.lowercased() + "." + palette.rawValue.lowercased())
    }

    /// 圣诞 (`palettes.css:23-24`): winter-blue night, snow white, warm gold light; no red, no green ground.
    static let xmasColors = CYThemeLookColors(bg: 0x1A2550, ink: 0xF4F6FC, mute: 0xAEB8D6, a: 0xF2E6CF, b: 0xD9545B,
                                              card: 0x131D40, pop: 0x1A2650, ctl: 0x22305C, dim: 0xC6CEE6)

    /// `palettes.css:2-21`.
    static func prototypeTable(_ style: Style, _ palette: Palette) -> CYThemeLookColors {
        switch (style, palette) {
        case (.stardust, .black): return .init(bg: 0x0A0A0A, ink: 0xF2F2F0, mute: 0x9AA0AA, a: 0xE9E2D0, b: 0x9AA0AA, card: 0x1D1D1C, pop: 0x2A2A2A, ctl: 0x343433, dim: 0xB1B1B0)
        case (.stardust, .blue): return .init(bg: 0x0E1914, ink: 0xF2F4EF, mute: 0xA6B4AB, a: 0xDCE8D2, b: 0xA6B4AB, card: 0x202B26, pop: 0x2D3732, ctl: 0x37413C, dim: 0xB5C1B9)
        case (.stardust, .red): return .init(bg: 0x2A0E12, ink: 0xFFF4F5, mute: 0xE0AAB1, a: 0xFFB8AC, b: 0xE0AAB1, card: 0x3B2024, pop: 0x482E32, ctl: 0x50373B, dim: 0xC3B4B5)
        case (.stardust, .yellow): return .init(bg: 0x2A2208, ink: 0xFFFBEF, mute: 0xDFCD9A, a: 0xF2D58A, b: 0xDFCD9A, card: 0x3B331A, pop: 0x484028, ctl: 0x504932, dim: 0xC3BEAE)
        case (.stardust, .white): return .init(bg: 0xF5F6F8, ink: 0x111318, mute: 0x575E6C, a: 0x111318, b: 0x575E6C, card: 0xE3E4E6, pop: 0xD5D6D9, ctl: 0xCCCDD0, dim: 0x515357)
        case (.paper, .black): return .init(bg: 0x1C1A18, ink: 0xEEE6D2, mute: 0xBDB299, a: 0xD9A93F, b: 0xA89C80, card: 0x2A2724, pop: 0x302C28, ctl: 0x3A3631, dim: 0xC8BFA8)
        case (.paper, .blue): return .init(bg: 0xB08C62, ink: 0x2A1E12, mute: 0x2A1E12, a: 0x8E2A1E, b: 0x2A1E12, card: 0xBC9A70, pop: 0xC2A27A, ctl: 0xA5845C, dim: 0x2A1E12)
        case (.paper, .red): return .init(bg: 0xF2EAD8, ink: 0x2A2420, mute: 0x5D524C, a: 0xB02C24, b: 0x5D524C, card: 0xF6F0E2, pop: 0xF7F1E4, ctl: 0xE4DCCB, dim: 0x5E554E)
        case (.paper, .yellow): return .init(bg: 0xE4D0A6, ink: 0x2E2416, mute: 0x47381F, a: 0x8A2B1C, b: 0x55442B, card: 0xEAD8B2, pop: 0xEDDDBA, ctl: 0xD6C196, dim: 0x55462E)
        case (.paper, .white): return .init(bg: 0xF4F0E6, ink: 0x1F1C18, mute: 0x5F5950, a: 0xB0302A, b: 0x5F5950, card: 0xF8F5EE, pop: 0xFAF7F1, ctl: 0xE6E1D6, dim: 0x5A554D)
        case (.survival, .black): return .init(bg: 0x0E1012, ink: 0xE4E7E9, mute: 0xCACED2, a: 0xFF8A3D, b: 0x8E959A, card: 0x1F2123, pop: 0x2C2E30, ctl: 0x353739, dim: 0xD2D5D7)
        case (.survival, .blue): return .init(bg: 0x111A14, ink: 0xEAF0E6, mute: 0xD1D9CD, a: 0xFFB35C, b: 0x95A392, card: 0x232B25, pop: 0x2F3831, ctl: 0x38413A, dim: 0xD6DDD2)
        case (.survival, .red): return .init(bg: 0x1C0A0A, ink: 0xF3E3E0, mute: 0xEAD9D6, a: 0x7FE6C4, b: 0xB08A86, card: 0x2D1B1B, pop: 0x3A2828, ctl: 0x433131, dim: 0xEAD9D6)
        case (.survival, .yellow): return .init(bg: 0x2A1D0C, ink: 0xFFF2DC, mute: 0xF0DFC3, a: 0x8FD3FF, b: 0xCDB38A, card: 0x3B2E1D, pop: 0x483B29, ctl: 0x504331, dim: 0xEDE0CB)
        case (.survival, .white): return .init(bg: 0xE3E9EE, ink: 0x14202B, mute: 0x3B4753, a: 0xD4561E, b: 0x475663, card: 0xD2D9DE, pop: 0xC6CDD3, ctl: 0xBEC5CB, dim: 0x4B555F)
        case (.cyber, .black): return .init(bg: 0x0B0B0F, ink: 0xECEBE4, mute: 0xBEBEBF, a: 0xF3E600, b: 0x24E0E8, card: 0x1D1D20, pop: 0x2B2A2D, ctl: 0x1D1D20, dim: 0xBEBEBF)
        case (.cyber, .blue): return .init(bg: 0x1C2128, ink: 0xEEF2F6, mute: 0xC9D0D8, a: 0x9FD0FF, b: 0x99A2AD, card: 0x262C34, pop: 0x2E353E, ctl: 0x262C34, dim: 0xC9D0D8)
        case (.cyber, .red): return .init(bg: 0x2A2442, ink: 0xFFF1EC, mute: 0xE4D2D8, a: 0xFF9E7A, b: 0x8FB8FF, card: 0x352E52, pop: 0x3F3860, ctl: 0x352E52, dim: 0xE4D2D8)
        case (.cyber, .yellow): return .init(bg: 0x2A1712, ink: 0xFFEBDD, mute: 0xE9C8B6, a: 0xFFB347, b: 0xFF6583, card: 0x3A231C, pop: 0x462C24, ctl: 0x3A231C, dim: 0xE9C8B6)
        case (.cyber, .white): return .init(bg: 0x1A2230, ink: 0xFFFFFF, mute: 0xE1E6EC, a: 0xFF3B4E, b: 0x00C2D1, card: 0x243042, pop: 0x2C384B, ctl: 0x243042, dim: 0xE1E6EC)
        }
    }
}

/// The non-colour tokens of a prototype look.
struct CYLookPrototypeTokens: Equatable {
    /// A face of the prototype (`--fd` display / `--fb` body / `--gk-face` game face). The web fonts it names
    /// (Long Cang, Ma Shan Zheng, ZCOOL QingKe HuangYou) are not bundled; each face resolves to the system design the
    /// prototype's own fallback list ends with (serif or system), which is what `CYStoryFont` does for HAND too.
    enum Face: String, Equatable {
        /// 星尘 `--fd` "Long Cang" → serif.
        case hand
        /// 纸本 `--fd` / `--fb` / `--gk-face` "Songti SC" / "Noto Serif SC".
        case song
        /// 末世 `--fd` "Ma Shan Zheng" → serif.
        case brush
        /// 城市 `--fd` "ZCOOL QingKe HuangYou" → the system face.
        case pixel
        /// `--ui`: -apple-system / PingFang SC.
        case system
        /// `--mono`: ui-monospace / SF Mono.
        case mono

        var design: Font.Design {
            switch self {
            case .hand, .song, .brush: return .serif
            case .pixel, .system: return .default
            case .mono: return .monospaced
            }
        }
    }

    /// `--light` (`palettes.js` PAL_LIGHT): the palette is a light page (paper 牛皮纸 counts as light, cyber 白天 does not).
    let isLight: Bool
    /// `--glass` alpha over the ink.
    let glassAlpha: Double
    /// `--line` alpha; 红格信笺 draws its hairlines in the accent, every other palette in the ink.
    let lineAlpha: Double
    let lineUsesAccent: Bool
    /// `--fd` (titles, chapter number), `--fb` (story body), `--gk-face` (game cards and options).
    let displayFace: Face
    let bodyFace: Face
    let gameFace: Face
    /// `--gk-r` (game card) and `--gk-tr` (game tile) radii, `gameskin.css:11-17`.
    let gameRadius: CGFloat
    let gameTileRadius: CGFloat
    /// The survival chip cut (`gameskin.css:159` `clip-path: polygon(10px 0, … , 0 10px)`); 0 = no cut.
    let cutCorner: CGFloat

    init(look: CYThemeLook) {
        let style = look.style, palette = look.palette
        if look.isXmas {
            isLight = false; glassAlpha = 0.08; lineAlpha = 0.14; lineUsesAccent = false
        } else {
            switch (style, palette) {
            case (.stardust, .white), (.survival, .white): isLight = true
            case (.paper, .blue), (.paper, .red), (.paper, .yellow), (.paper, .white): isLight = true
            default: isLight = false
            }
            switch (style, palette) {
            case (.paper, .red): glassAlpha = 0.06; lineAlpha = 0.22; lineUsesAccent = true
            case (.paper, .white): glassAlpha = 0.06; lineAlpha = 0.12; lineUsesAccent = false
            case (.paper, .blue), (.paper, .yellow): glassAlpha = 0.08; lineAlpha = 0.16; lineUsesAccent = false
            case (.cyber, .white): glassAlpha = 0.10; lineAlpha = 0.16; lineUsesAccent = false
            default: glassAlpha = 0.08; lineAlpha = 0.14; lineUsesAccent = false
            }
        }
        switch style {
        case .stardust:
            displayFace = .hand; bodyFace = .song; gameFace = .system; gameRadius = 26; gameTileRadius = 16; cutCorner = 0
        case .paper:
            displayFace = .song; bodyFace = .song; gameFace = .song; gameRadius = 5; gameTileRadius = 3; cutCorner = 0
        case .survival:
            displayFace = .brush; bodyFace = .system; gameFace = .mono; gameRadius = 10; gameTileRadius = 6; cutCorner = 10
        case .cyber:
            displayFace = .pixel; bodyFace = .system; gameFace = .system; gameRadius = 14; gameTileRadius = 10; cutCorner = 0
        }
    }

    var colorScheme: ColorScheme { isLight ? .light : .dark }

    func glass(_ colors: CYThemeLookColors) -> Color { colors.ink.swiftUIColor.opacity(glassAlpha) }
    func line(_ colors: CYThemeLookColors) -> Color { (lineUsesAccent ? colors.a : colors.ink).swiftUIColor.opacity(lineAlpha) }

    /// The game card shape of this look: the `--gk-r` corners, or the survival top-left cut.
    func cardShape(tile: Bool = false) -> CYLookCutShape {
        CYLookCutShape(radius: tile ? gameTileRadius : gameRadius, cut: cutCorner)
    }
}

/// `--gk-r` rounded rectangle, or (survival) a rectangle with the top-left corner cut off at `cut` points.
struct CYLookCutShape: InsettableShape {
    var radius: CGFloat
    var cut: CGFloat = 0
    var inset: CGFloat = 0

    func path(in full: CGRect) -> Path {
        let rect = full.insetBy(dx: inset, dy: inset)
        guard rect.width > 0, rect.height > 0 else { return Path() }
        guard cut > 0 else {
            return RoundedRectangle(cornerRadius: max(0, radius - inset), style: .continuous).path(in: rect)
        }
        let c = min(cut, rect.width / 2, rect.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> CYLookCutShape {
        var next = self
        next.inset += amount
        return next
    }
}

import SwiftUI

/// In-theme look tokens: native port of mini-program `pages/play/look-tokens.wxss` (`--lk-*`) and
/// `pages/play/utils/look-colors.js`. Four looks × five palettes, values copied 1:1.
/// Only applies inside a theme (play / story / chapter gate). Platform pages, the pass and the
/// settlement keep the regular CYNight palette (mini-program `.lk-plain`).
/// A topic with no look (or an unreadable one) renders `legacy`, exactly as before.
struct CYThemeLook: Equatable, Hashable {
    enum Style: String, CaseIterable { case stardust = "STARDUST", paper = "PAPER", survival = "SURVIVAL", cyber = "CYBER" }
    enum Palette: String, CaseIterable { case black = "DEFAULT", blue = "BLUE", red = "RED", yellow = "YELLOW", white = "WHITE", xmas = "XMAS" }
    /// Cyber only (`params.neon`). Explicit non-default palettes still win, as in the wxss order.
    enum Neon: String { case yellowCyan = "YELLOW_CYAN", cyanPink = "CYAN_PINK", redCyan = "RED_CYAN" }

    var style: Style
    var palette: Palette = .black
    /// False when the look names no palette: each chapter then keeps its own atmosphere palette
    /// (MP play-look.js `_themePalette`, look-tokens.wxss `.look--X .atmosphere--P`).
    var paletteSet = true
    var neon: Neon = .yellowCyan
    /// SURVIVAL `params.climate` / `params.volatility` (fix/1128c-ai-weather): the story weather timeline
    /// (`StoryClimate`) drawn by `PlaySceneWeather`. Nil for the other styles.
    var climate: String? = nil
    var volatility: String? = nil
    /// MP theme-look.js `resolveTransition` (chapter transition) and `storyFont` (story paragraphs).
    var transition: String = "IRIS"
    var storyFont: String = "HAND"

    /// Mirrors `theme-look.normalizeLook`: no style → nil (legacy); a present but unknown style → STARDUST
    /// (theme-look.js:101); unknown palette/neon → default.
    init?(style raw: String?, palette: String? = nil, neon: String? = nil, climate: String? = nil, volatility: String? = nil,
          transition: String? = nil, storyFont: String? = nil) {
        guard let raw, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let style = Style(rawValue: raw.uppercased()) ?? .stardust
        self.style = style
        if let transition { self.transition = transition }
        if let storyFont { self.storyFont = storyFont }
        var given = palette.flatMap { Palette(rawValue: $0.uppercased()) }
        // 圣诞 (XMAS) is STARDUST + the xmas palette only (prototype panel.js `restyle`); elsewhere it is DEFAULT.
        if given == .xmas, style != .stardust { given = .black }
        self.palette = given ?? .black
        self.paletteSet = given != nil
        self.neon = neon.flatMap { Neon(rawValue: $0.uppercased()) } ?? .yellowCyan
        if style == .survival { self.climate = climate; self.volatility = volatility }
    }

    /// The look a chapter paints with: the theme palette when the look sets one, else the chapter's atmosphere.
    func resolved(chapterPalette raw: String?) -> CYThemeLook {
        guard !paletteSet else { return self }
        var next = self
        // 圣诞 comes only from the topic look the server sends for the 圣诞寻树 topics, never from a chapter atmosphere:
        // a chapter (or a look without a palette) can never fall back to XMAS.
        let chapter = raw.flatMap { Palette(rawValue: $0) } ?? .black
        next.palette = chapter == .xmas ? .black : chapter
        return next
    }

    /// The author's story weather, or nil when this look has none.
    var storyClimate: StoryClimate? {
        StoryClimate(style: style.rawValue, climate: climate, volatility: volatility)
    }
    init(style: Style, palette: Palette = .black, neon: Neon = .yellowCyan) {
        self.style = style; self.palette = palette == .xmas && style != .stardust ? .black : palette; self.neon = neon
        // A look built in code (fixtures, previews) takes the motion signature of its style (CYThemeMotion, §6.4).
        self.transition = CYThemeMotion.transition(for: style).rawValue
    }

    /// Mini-program 外观目录 label, e.g. 星尘 · 黑.
    var styleTitleKey: LocalizedStringKey { LocalizedStringKey("mpd.look.style." + style.rawValue.lowercased()) }
    /// 纸本 names the paper, 末世 the sky, 城市 the time of day (prototype `PAL_LABELS`); 星尘 names the colour.
    var paletteTitleKey: LocalizedStringKey { LocalizedStringKey(Self.paletteTitleKeyName(style: style, palette: palette)) }
    static func paletteTitleKeyName(style: Style, palette: Palette) -> String {
        switch style {
        case .stardust: return "mpd.look.palette." + palette.rawValue.lowercased()
        case .paper, .survival, .cyber: return "mpd.look.palette." + style.rawValue.lowercased() + "." + palette.rawValue.lowercased()
        }
    }
    /// 圣诞: STARDUST + XMAS (owner decision 4). It keeps the 星尘 card system; the background, snow and gate are its own.
    var isXmas: Bool { style == .stardust && palette == .xmas }

    /// 纸本 palettes are real papers (`paper.js` PAPER).
    enum Paper: Equatable { case wujin, kraft, ruled, aged, xuan }
    var paper: Paper? {
        guard style == .paper else { return nil }
        switch palette {
        case .black, .xmas: return .wujin
        case .blue: return .kraft
        case .red: return .ruled
        case .yellow: return .aged
        case .white: return .xuan
        }
    }

    /// 末世 palettes are the sky (`PAL_LABELS.survival`): 晴 / 雪 / 雷暴 / 沙尘暴 / 雾.
    enum Sky: String, Equatable { case clear, snow, storm, sand, fog }
    var sky: Sky? {
        guard style == .survival else { return nil }
        switch palette {
        case .yellow: return .clear
        case .blue: return .snow
        case .black, .xmas: return .storm
        case .red: return .sand
        case .white: return .fog
        }
    }

    /// 城市 palettes are the time of day (`PAL_LABELS.cyber`): 白天 / 阴天 / 黎明 / 黄昏 / 夜晚.
    enum DayTime: String, Equatable { case day, overcast, dawn, dusk, night }
    var dayTime: DayTime? {
        guard style == .cyber else { return nil }
        switch palette {
        case .white: return .day
        case .blue: return .overcast
        case .red: return .dawn
        case .yellow: return .dusk
        case .black, .xmas: return .night
        }
    }

    var colors: CYThemeLookColors {
        var base = Self.table(style, palette == .xmas && style != .stardust ? .black : palette)
        if style == .cyber, palette == .black {
            switch neon {
            case .cyanPink: base.a = CYRGB(hex: 0x2DE2E6); base.b = CYRGB(hex: 0xFF3B6B)
            case .redCyan: base.a = CYRGB(hex: 0xFF2E4C); base.b = CYRGB(hex: 0x2DE2E6)
            case .yellowCyan: break
            }
        }
        return base
    }
    /// Old topics (no look): chapter-flip prototype dark with the original gold.
    static let legacyColors = CYThemeLookColors(bg: 0x1F1F21, ink: 0xF5F5F2, mute: 0x9AA0AA, a: 0xF1C94B, b: 0x9AA0AA,
                                                card: 0x2A2A2C, pop: 0x343436, ctl: 0x3B3B3D, dim: 0xB1B1B0)

    /// `--lk-r` (rpx / 2) and `--lk-rb` for buttons and chips.
    var cardRadius: CGFloat {
        switch style { case .stardust: return 18; case .paper: return 3; case .survival: return 2; case .cyber: return 0 }
    }
    var buttonRadius: CGFloat { style == .stardust ? CYRadius.pill : cardRadius }
    /// `--lk-fd` / `--lk-fw` / `--lk-ls`: serif for stardust and paper, system for survival and cyber.
    var titleDesign: Font.Design { style == .stardust || style == .paper ? .serif : .default }
    var titleWeight: Font.Weight {
        switch style { case .stardust: return .semibold; case .paper: return .black; case .survival: return .bold; case .cyber: return .heavy }
    }
    var titleTracking: CGFloat {
        // MP look-tokens.wxss:92: survival titles track .14em.
        switch style { case .stardust: return 0.5; case .paper: return 0.3; case .survival: return 2.4; case .cyber: return 1.3 }
    }
    /// `.lk-btn` letter-spacing at label size: base .04em, survival `--lk-fm` .14em, cyber primary .18em (LT:57-65).
    func buttonTracking(primary: Bool) -> CGFloat {
        switch style {
        case .survival: return 2.1
        case .cyber: return primary ? 2.7 : 0.6
        case .stardust, .paper: return 0.6
        }
    }
    /// Survival and cyber set their buttons in the mono family (`--lk-fm`).
    var buttonDesign: Font.Design {
        switch style { case .paper: return .serif; case .survival, .cyber: return .monospaced; case .stardust: return .default }
    }
    /// Light palettes (dark ink on a lighter ground, 牛皮纸 #B08C62 included) flip system controls to light.
    /// Same test as the mini-program generator's `light` (ground brighter than ink), so controls are never dark on dark.
    var colorScheme: ColorScheme { colors.bg.relativeLuminance > colors.ink.relativeLuminance ? .light : .dark }
    /// MP `utils/map-style.js:33-42` `kindForLook` (base map per look): PAPER → paper, CYBER → 2077, everything else
    /// (and a topic without a look) → black. The author's own `look.map` / `params.paper == CARD` are not in the native
    /// look facts, so PAPER always maps to paper.
    enum MapKind: Equatable { case black, paper, cyber }
    static func mapKind(for look: CYThemeLook?) -> MapKind {
        switch look?.style {
        case .paper?: return .paper
        case .cyber?: return .cyber
        default: return .black
        }
    }
    /// Stardust is the only look with glass cards (l-icons 2026-11-11).
    var usesGlass: Bool { style == .stardust }

    /// Owner decision 1 (2026-12-06): the prototype palettes (`web/src/world/palettes.css`), one row per look × palette:
    /// `--bg --ink --mute --acc --acc2 --card --popc --ctl --dim`. The keys stay (DEFAULT/BLUE/RED/YELLOW/WHITE), what they
    /// look like changed: 纸本 = five real papers, 末世 = the sky (weather), 城市 = the time of day. XMAS = the 圣诞 look.
    /// r17-L32 (outdoor reading): ink / mute / dim ≥ 4.5:1 on bg, card, pop and ctl; accents ≥ 4.5:1 on bg, card and pop.
    /// 牛皮纸 keeps `#651E15` (3.87:1 on its ground): the same accent marks the finish badge on player black and must not
    /// go below luminance 0.036. `CYThemeLookPaletteTests` and `tools/check_look_contrast.py` check the table.
    private static func table(_ style: Style, _ palette: Palette) -> CYThemeLookColors {
        switch (style, palette) {
        case (.stardust, .black): return .init(bg: 0x0A0A0A, ink: 0xF2F2F0, mute: 0x9AA0AA, a: 0xE9E2D0, b: 0x9AA0AA, card: 0x1D1D1C, pop: 0x2A2A2A, ctl: 0x343433, dim: 0xB1B1B0)
        case (.stardust, .blue): return .init(bg: 0x0E1914, ink: 0xF2F4EF, mute: 0xA6B4AB, a: 0xDCE8D2, b: 0xA6B4AB, card: 0x202B26, pop: 0x2D3732, ctl: 0x37413C, dim: 0xB5C1B9)
        case (.stardust, .red): return .init(bg: 0x2A0E12, ink: 0xFFF4F5, mute: 0xE0AAB1, a: 0xFFB8AC, b: 0xE0AAB1, card: 0x3B2024, pop: 0x482E32, ctl: 0x50373B, dim: 0xC3B4B5)
        case (.stardust, .yellow): return .init(bg: 0x2A2208, ink: 0xFFFBEF, mute: 0xDFCD9A, a: 0xF2D58A, b: 0xDFCD9A, card: 0x3B331A, pop: 0x484028, ctl: 0x504932, dim: 0xC3BEAE)
        case (.stardust, .white): return .init(bg: 0xF5F6F8, ink: 0x111318, mute: 0x515764, a: 0x111318, b: 0x565D6B, card: 0xE3E4E6, pop: 0xD5D6D9, ctl: 0xCCCDD0, dim: 0x515357)
        // 圣诞: winter-blue night, snow white, warm gold light (xmas.js; no red or green ground).
        case (.stardust, .xmas): return .init(bg: 0x1A2550, ink: 0xF4F6FC, mute: 0xAEB8D6, a: 0xF2E6CF, b: 0xDE6C72, card: 0x131D40, pop: 0x1A2650, ctl: 0x22305C, dim: 0xC6CEE6)
        // 纸本: 乌金笺 / 牛皮纸 / 红格信笺 / 旧纸 / 宣纸.
        case (.paper, .black): return .init(bg: 0x1C1A18, ink: 0xEEE6D2, mute: 0xBDB299, a: 0xD9A93F, b: 0xA89C80, card: 0x2A2724, pop: 0x302C28, ctl: 0x3A3631, dim: 0xC8BFA8)
        case (.paper, .blue): return .init(bg: 0xB08C62, ink: 0x2A1E12, mute: 0x2A1E12, a: 0x651E15, b: 0x2A1E12, card: 0xBC9A70, pop: 0xC2A27A, ctl: 0xA5845C, dim: 0x2A1E12)
        case (.paper, .red): return .init(bg: 0xF2EAD8, ink: 0x2A2420, mute: 0x5D524C, a: 0xB02C24, b: 0x5D524C, card: 0xF6F0E2, pop: 0xF7F1E4, ctl: 0xE4DCCB, dim: 0x5E554E)
        case (.paper, .yellow): return .init(bg: 0xE4D0A6, ink: 0x2E2416, mute: 0x47381F, a: 0x8A2B1C, b: 0x55442B, card: 0xEAD8B2, pop: 0xEDDDBA, ctl: 0xD6C196, dim: 0x55462E)
        case (.paper, .white): return .init(bg: 0xF4F0E6, ink: 0x1F1C18, mute: 0x5F5950, a: 0xB0302A, b: 0x5F5950, card: 0xF8F5EE, pop: 0xFAF7F1, ctl: 0xE6E1D6, dim: 0x5A554D)
        // 末世: 雷暴 / 雪 / 沙尘暴 / 晴 / 雾.
        case (.survival, .black): return .init(bg: 0x0E1012, ink: 0xE4E7E9, mute: 0xCACED2, a: 0xFF8A3D, b: 0x8F969B, card: 0x1F2123, pop: 0x2C2E30, ctl: 0x353739, dim: 0xD2D5D7)
        case (.survival, .blue): return .init(bg: 0x111A14, ink: 0xEAF0E6, mute: 0xD1D9CD, a: 0xFFB35C, b: 0x95A392, card: 0x232B25, pop: 0x2F3831, ctl: 0x38413A, dim: 0xD6DDD2)
        case (.survival, .red): return .init(bg: 0x1C0A0A, ink: 0xF3E3E0, mute: 0xEAD9D6, a: 0x7FE6C4, b: 0xB08A86, card: 0x2D1B1B, pop: 0x3A2828, ctl: 0x433131, dim: 0xEAD9D6)
        case (.survival, .yellow): return .init(bg: 0x2A1D0C, ink: 0xFFF2DC, mute: 0xF0DFC3, a: 0x8FD3FF, b: 0xCDB38A, card: 0x3B2E1D, pop: 0x483B29, ctl: 0x504331, dim: 0xEDE0CB)
        case (.survival, .white): return .init(bg: 0xE3E9EE, ink: 0x14202B, mute: 0x3B4753, a: 0x185F6D, b: 0x475663, card: 0xD2D9DE, pop: 0xC6CDD3, ctl: 0xBEC5CB, dim: 0x49525C)
        // 城市: 夜晚 / 阴天 / 黎明 / 黄昏 / 白天.
        case (.cyber, .black): return .init(bg: 0x0B0B0F, ink: 0xECEBE4, mute: 0xBEBEBF, a: 0xF3E600, b: 0x24E0E8, card: 0x1D1D20, pop: 0x2B2A2D, ctl: 0x1D1D20, dim: 0xBEBEBF)
        case (.cyber, .blue): return .init(bg: 0x1C2128, ink: 0xEEF2F6, mute: 0xC9D0D8, a: 0x9FD0FF, b: 0x99A2AD, card: 0x262C34, pop: 0x2E353E, ctl: 0x262C34, dim: 0xC9D0D8)
        case (.cyber, .red): return .init(bg: 0x2A2442, ink: 0xFFF1EC, mute: 0xE4D2D8, a: 0xFF9E7A, b: 0x8FB8FF, card: 0x352E52, pop: 0x3F3860, ctl: 0x352E52, dim: 0xE4D2D8)
        case (.cyber, .yellow): return .init(bg: 0x2A1712, ink: 0xFFEBDD, mute: 0xE9C8B6, a: 0xFFB347, b: 0xFF6583, card: 0x3A231C, pop: 0x462C24, ctl: 0x3A231C, dim: 0xE9C8B6)
        case (.cyber, .white): return .init(bg: 0x1A2230, ink: 0xFFFFFF, mute: 0xE1E6EC, a: 0xFF7481, b: 0x00C2D1, card: 0x243042, pop: 0x2C384B, ctl: 0x243042, dim: 0xE1E6EC)
        // XMAS exists for 星尘 only (panel.js restyle); `init` never builds it for another style, this is a safe fallback.
        case (_, .xmas): return table(style, .black)
        }
    }
}

/// `--lk-bg / ink / mute / a / b / card / pop / ctl / dim`. `ok` is shared (`--lk-ok`).
struct CYThemeLookColors: Equatable {
    var bg: CYRGB, ink: CYRGB, mute: CYRGB, a: CYRGB, b: CYRGB, card: CYRGB, pop: CYRGB, ctl: CYRGB, dim: CYRGB
    init(bg: UInt32, ink: UInt32, mute: UInt32, a: UInt32, b: UInt32, card: UInt32, pop: UInt32, ctl: UInt32, dim: UInt32) {
        self.bg = CYRGB(hex: bg); self.ink = CYRGB(hex: ink); self.mute = CYRGB(hex: mute); self.a = CYRGB(hex: a)
        self.b = CYRGB(hex: b); self.card = CYRGB(hex: card); self.pop = CYRGB(hex: pop); self.ctl = CYRGB(hex: ctl); self.dim = CYRGB(hex: dim)
    }
    static let ok = CYRGB(hex: 0x22C55E)
    /// The minimum contrast of any text colour on its ground (WCAG AA body text).
    static let minimumTextContrast = 4.5
    /// The accent when it reads as text on the page (prototype `ink.js`: ≥ 4.5:1), else the ink. Two papers / skies
    /// (牛皮纸 seal red, 雾 orange) have an accent that is only a mark colour, never a text colour.
    var readableAccent: CYRGB { a.contrastRatio(against: bg) >= Self.minimumTextContrast ? a : ink }
    /// MP play-help.wxss:113-114: the hint charge orb gold `rgba(229,194,122,…)`.
    static let hintOrb = CYRGB(hex: 0xE5C27A)
}

private struct CYThemeLookKey: EnvironmentKey { static let defaultValue: CYThemeLook? = nil }
extension EnvironmentValues {
    /// Nil outside a theme or for a topic without a look.
    var cyThemeLook: CYThemeLook? {
        get { self[CYThemeLookKey.self] }
        set { self[CYThemeLookKey.self] = newValue }
    }
}

extension View {
    /// Scopes a theme look to this subtree (mini-program `.play.look--<style>.look-palette--<palette>`).
    /// Nil keeps the regular CYNight palette.
    func cyThemeLook(_ look: CYThemeLook?) -> some View {
        modifier(CYThemeLookScope(look: look))
    }
    /// `.lk-card` / `.lk-pop`: card face in the look corner radius, no border (owner verdict §6.7).
    func cyLookCard(pop: Bool = false, padding: CGFloat = CYSpacing.lg) -> some View {
        modifier(CYLookCardModifier(pop: pop, padding: padding))
    }
    /// `.lk-title`: look display family, weight and tracking; cyber titles take the accent with a glow.
    func cyLookTitle() -> some View { modifier(CYLookTitleModifier()) }
}

private struct CYThemeLookScope: ViewModifier {
    let look: CYThemeLook?
    func body(content: Content) -> some View {
        if let look {
            content
                .environment(\.cyThemeLook, look)
                .foregroundStyle(look.colors.ink.swiftUIColor)
                .tint(look.colors.a.swiftUIColor)
                .environment(\.colorScheme, look.colorScheme)
        } else {
            content
        }
    }
}

private struct CYLookCardModifier: ViewModifier {
    let pop: Bool
    let padding: CGFloat
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View {
        if let look {
            let colors = look.colors
            let shape = CYLookShape(style: look.style, radius: look.cardRadius)
            content
                .padding(padding)
                .foregroundStyle(colors.ink.swiftUIColor)
                // The look's own card colour. G11 v2 (§6.7): theme play cards and pop-ups carry NO outline or stroke.
                .background((pop ? colors.pop : colors.card).swiftUIColor, in: shape)
        } else {
            content.cyCardSurface(padding: padding)
        }
    }
}

private struct CYLookTitleModifier: ViewModifier {
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View {
        if let look {
            content
                .fontDesign(look.titleDesign)
                .fontWeight(look.titleWeight)
                .tracking(look.titleTracking)
                .foregroundStyle((look.style == .cyber ? look.colors.a : look.colors.ink).swiftUIColor)
                .shadow(color: look.style == .cyber ? look.colors.a.swiftUIColor.opacity(0.4) : .clear, radius: 9)
                // MP look-tokens.wxss:92: survival titles carry a hard rust offset shadow.
                .shadow(color: look.style == .survival ? Color(red: 138 / 255, green: 74 / 255, blue: 34 / 255).opacity(0.7) : .clear,
                        radius: 0, x: 1, y: 0)
        } else {
            content
        }
    }
}

/// `.lk-btn--primary / --accent / --ghost / --text`, pre-G11 name. Outside a look it is the plain player button.
/// New code uses `CYButton` inside `cyThemePlay(_:)`.
struct CYLookButtonStyle: ButtonStyle {
    enum Kind { case primary, accent, ghost, text }
    var kind: Kind = .primary
    @Environment(\.cyThemeLook) private var look
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// G11: drawn by the one design-system button (L size), which takes the look from the environment.
    /// `accent` and `primary` are the primary kind, `ghost` the secondary kind.
    func makeBody(configuration: Configuration) -> some View {
        CYDSButtonBody(
            configuration: configuration,
            kind: dsKind,
            size: .l,
            fullWidth: true,
            isLoading: false
        )
    }

    private var dsKind: CYButtonVariant {
        switch kind {
        case .primary, .accent: return .primary
        case .ghost: return .secondary
        case .text: return .text
        }
    }
}

/// `--lk-r` corners, or the MP clip-path cuts (look-tokens.wxss:30, :36): survival chips off irregular corners,
/// cyber cuts two diagonal 12pt corners. Insettable so the hairline border follows the cut.
struct CYLookShape: InsettableShape {
    var style: CYThemeLook.Style?
    var radius: CGFloat
    var inset: CGFloat = 0

    func path(in full: CGRect) -> Path {
        let rect = full.insetBy(dx: inset, dy: inset)
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let w = rect.width, h = rect.height
        let corners: [(CGFloat, CGFloat)]
        switch style {
        case .survival?:
            corners = [(0, 3), (7, 0), (w - 16, 0), (w, 6), (w, h - 9), (w - 6, h), (11, h), (0, h - 4)]
        case .cyber?:
            corners = [(0, 0), (w - 12, 0), (w, 12), (w, h), (12, h), (0, h - 12)]
        default:
            return RoundedRectangle(cornerRadius: max(0, radius - inset), style: .continuous).path(in: rect)
        }
        var path = Path()
        path.addLines(corners.map { CGPoint(x: rect.minX + $0.0, y: rect.minY + $0.1) })
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> CYLookShape {
        var next = self
        next.inset += amount
        return next
    }
}

// MARK: - Bundled CJK faces (cloud-1209 cjk-serif)

/// The Chinese faces the app bundles (`Resources/Fonts`, SIL OFL 1.1, subset by `tools/build_cjk_font_subsets.py`,
/// registered in `UIAppFonts`). iOS ships no Chinese serif and no Chinese hand, so without them 纸本 / 星尘 Chinese
/// fell back to PingFang while their Latin was serif. Prototype `src/world/*.css`: "Noto Serif SC" for 纸本 / 星尘
/// display and body text (`--fd` / `--fb`), "CY WenKai" (an LXGW WenKai subset) for the 纸本 reading lines, chapter
/// heading and gate (`games.css:812-813`).
enum CYCJKFace {
    static let serifRegular = "NotoSerifSC-Regular"
    static let serifBold = "NotoSerifSC-Bold"
    /// LXGW WenKai subset, renamed "CY WenKai" (OFL reserved font name), the prototype's own name for its subset.
    static let wenKai = "CYWenKai-Regular"
}

extension CYThemeLook {
    /// Where Chinese text sits: a title (`--lk-fd`, `.sh h2`) or the story reading flow (`.rd .ln`, `.chh__t`, `.gate__t`).
    enum CJKRole { case title, reading }

    /// The bundled Chinese face for this look, or nil to keep the system face (末世 / 城市 stay on PingFang, the
    /// prototype's `--ui`). 星尘: Noto Serif SC throughout; 纸本: Noto Serif SC titles, CY WenKai reading.
    func cjkFace(_ role: CJKRole, bold: Bool) -> String? {
        switch style {
        case .stardust: return bold ? CYCJKFace.serifBold : CYCJKFace.serifRegular
        case .paper: return role == .reading ? CYCJKFace.wenKai : (bold ? CYCJKFace.serifBold : CYCJKFace.serifRegular)
        case .survival, .cyber: return nil
        }
    }
}

/// A font cascade for one string: Chinese runs take the look's bundled CJK face; everything else (Latin, digits, emoji)
/// keeps the font the view already sets (`.cyText` + `.fontDesign(look.titleDesign)`), so 「第 2 章 Paris」 mixes
/// Noto Serif SC with the look's Latin serif. Both halves scale with Dynamic Type: the CJK runs use
/// `Font.custom(_:size:relativeTo:)` on the same text style as `cyText`. A glyph outside the subset falls back to the
/// system face (CoreText cascade), as the prototype's font-family list does.
enum CYCJKText {
    static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x2E80...0x2FDF, 0x3000...0x303F, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFE30...0xFE4F,
             0xFF00...0xFFEF, 0x20000...0x3FFFF:
            return true
        default:
            return false
        }
    }

    /// The string cut into alternating CJK / other runs, in order.
    static func runs(_ string: String) -> [(text: String, cjk: Bool)] {
        var out: [(text: String, cjk: Bool)] = []
        for character in string {
            let cjk = character.unicodeScalars.first.map(isCJK) ?? false
            if let last = out.last, last.cjk == cjk {
                out[out.count - 1].text.append(character)
            } else {
                out.append((text: String(character), cjk: cjk))
            }
        }
        return out
    }

    /// `string` as a `Text` whose Chinese runs use the look's CJK face at `style`'s size; plain `Text(verbatim:)` when
    /// the look has no CJK face or the string has no Chinese. `bold` defaults to the style's own weight.
    static func text(_ string: String, look: CYThemeLook?, role: CYThemeLook.CJKRole, style: CYTextStyle,
                     bold: Bool? = nil) -> Text {
        let spec = style.spec
        let heavy = bold ?? !(spec.weight == .regular || spec.weight == .medium || spec.weight == .light)
        let parts = runs(string)
        guard let face = look?.cjkFace(role, bold: heavy), parts.contains(where: { $0.cjk }) else {
            return Text(verbatim: string)
        }
        let cjkFont: Font = .custom(face, size: spec.size, relativeTo: spec.textStyle)
        var attributed = AttributedString()
        for part in parts {
            var piece = AttributedString(part.text)
            if part.cjk { piece.font = cjkFont }
            attributed.append(piece)
        }
        return Text(attributed)
    }
}

// MARK: r17 #8 verdict colours on light looks

extension CYThemeLookColors {
    /// `scripts/gen-look-palettes.js` `ensure`: push `fg` toward black (light ground) or white (dark ground)
    /// in 1% steps until it reaches `minimum` against both the ground and the card.
    func ensured(_ fg: CYRGB, minimum: Double = 4.5) -> CYRGB {
        let grounds = [bg, card]
        func worst(_ c: CYRGB) -> Double { grounds.map { c.contrastRatio(against: $0) }.min() ?? 21 }
        if worst(fg) >= minimum { return fg }
        let to: Double = bg.relativeLuminance > 0.18 ? 0 : 1
        for k in 1...100 {
            let t = Double(k) / 100
            let c = CYRGB(r: fg.r + (to - fg.r) * t, g: fg.g + (to - fg.g) * t, b: fg.b + (to - fg.b) * t)
            if worst(c) >= minimum { return c }
        }
        return CYRGB(r: to, g: to, b: to)
    }
}

extension CYThemeLook {
    /// Looks on a light or mid ground (paper, kraft, snow, stardust white): the "correct" green / "wrong" red stay green
    /// and red (owner rule) but take a darker step that reads at 4.5:1 on the look's ground and card. Kraft counts too,
    /// though its system controls are dark. Nil on dark looks, where the regular colours already read.
    private var needsDarkVerdict: Bool { colors.bg.relativeLuminance > 0.18 }
    var lightVerdictSuccess: CYRGB? { needsDarkVerdict ? colors.ensured(CYRGB(hex: 0x0C7A50)) : nil }
    var lightVerdictDanger: CYRGB? { needsDarkVerdict ? colors.ensured(CYRGB(hex: 0xD2263C)) : nil }
}

extension View {
    /// Verdict text colour (答对 / 答错, 检定通过 / 未通过). Inside a light theme look it uses the legible step;
    /// elsewhere the given colours are unchanged.
    func cyVerdictStyle(_ passed: Bool, success: Color = .green, danger: Color = .red) -> some View {
        modifier(CYVerdictStyle(passed: passed, success: success, danger: danger))
    }
}

private struct CYVerdictStyle: ViewModifier {
    let passed: Bool; let success: Color; let danger: Color
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View {
        let light = passed ? look?.lightVerdictSuccess : look?.lightVerdictDanger
        content.foregroundStyle(light?.swiftUIColor ?? (passed ? success : danger))
    }
}

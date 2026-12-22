import SwiftUI

/// In-theme look tokens: native port of mini-program `pages/play/look-tokens.wxss` (`--lk-*`) and
/// `pages/play/utils/look-colors.js`. Four looks × five palettes plus 星尘 · 圣诞 (XMAS, stardust only).
/// The table is generated from the mini-program wxss: `python3 tools/check_look_palettes.py --write`;
/// the same script without `--write` fails on drift.
/// r17-L32: every text pair meets WCAG AA (ink / mute / dim ≥ 4.5:1 on bg, card, pop and ctl; accent a / b ≥ 4.5:1 on bg, card and pop).
/// Only applies inside a theme (play / story / chapter gate). Platform pages, the pass and the
/// settlement keep the regular CYNight palette (mini-program `.lk-plain`).
/// A topic with no look (or an unreadable one) renders `legacy`, exactly as before.
struct CYThemeLook: Equatable, Hashable {
    enum Style: String, CaseIterable { case stardust = "STARDUST", paper = "PAPER", survival = "SURVIVAL", cyber = "CYBER" }
    /// `xmas` exists only on stardust (`theme-look` XMAS); any other style reads it as `black`.
    enum Palette: String, CaseIterable { case black = "DEFAULT", blue = "BLUE", red = "RED", yellow = "YELLOW", white = "WHITE", xmas = "XMAS" }
    /// Cyber only (`params.neon`). Explicit non-default palettes still win, as in the wxss order.
    enum Neon: String { case yellowCyan = "YELLOW_CYAN", cyanPink = "CYAN_PINK", redCyan = "RED_CYAN" }

    var style: Style
    var palette: Palette = .black
    var neon: Neon = .yellowCyan

    /// Mirrors `theme-look.normalizeLook`: unknown style → nil (legacy), unknown palette/neon → default.
    init?(style raw: String?, palette: String? = nil, neon: String? = nil) {
        guard let raw, let style = Style(rawValue: raw.uppercased()) else { return nil }
        self.style = style
        self.palette = Self.allowed(palette.flatMap { Palette(rawValue: $0.uppercased()) } ?? .black, on: style)
        self.neon = neon.flatMap { Neon(rawValue: $0.uppercased()) } ?? .yellowCyan
    }
    init(style: Style, palette: Palette = .black, neon: Neon = .yellowCyan) {
        self.style = style; self.palette = Self.allowed(palette, on: style); self.neon = neon
    }
    private static func allowed(_ palette: Palette, on style: Style) -> Palette {
        palette == .xmas && style != .stardust ? .black : palette
    }
    /// 第五种外观「圣诞」(星尘 + XMAS): the Christmas finale card replaces the medal screen.
    var isXmas: Bool { style == .stardust && palette == .xmas }

    /// Mini-program 外观目录 label, e.g. 星尘 · 黑.
    var styleTitleKey: LocalizedStringKey { LocalizedStringKey("mpd.look.style." + style.rawValue.lowercased()) }
    var paletteTitleKey: LocalizedStringKey { LocalizedStringKey("mpd.look.palette." + palette.rawValue.lowercased()) }

    var colors: CYThemeLookColors {
        var base = Self.table(style, palette)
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
        switch style { case .stardust: return 0.5; case .paper: return 0.3; case .survival: return 2; case .cyber: return 1.3 }
    }
    /// Survival and cyber set their buttons in the mono family (`--lk-fm`).
    var buttonDesign: Font.Design {
        switch style { case .paper: return .serif; case .survival, .cyber: return .monospaced; case .stardust: return .default }
    }
    /// Light palettes (dark ink on a lighter ground, e.g. kraft paper #B08C62) flip system controls to light.
    /// Same test as the generator's `light` (bg brighter than ink), so system controls never sit dark-on-dark.
    var colorScheme: ColorScheme { colors.bg.relativeLuminance > colors.ink.relativeLuminance ? .light : .dark }
    /// Stardust is the only look with glass cards (l-icons 2026-11-11).
    var usesGlass: Bool { style == .stardust }

    private static func table(_ style: Style, _ palette: Palette) -> CYThemeLookColors {
        switch (style, palette) {
        // gen:look-palettes BEGIN (tools/check_look_palettes.py --write)
        case (.stardust, .black): return .init(bg: 0x0A0A0A, ink: 0xF2F2F0, mute: 0x9AA0AA, a: 0xE9E2D0, b: 0x9AA0AA, card: 0x1D1D1C, pop: 0x2A2A2A, ctl: 0x343433, dim: 0xB1B1B0)
        case (.stardust, .blue): return .init(bg: 0x0E1914, ink: 0xF2F4EF, mute: 0xA6B4AB, a: 0xDCE8D2, b: 0xA6B4AB, card: 0x202B26, pop: 0x2D3732, ctl: 0x37413C, dim: 0xB5C1B9)
        case (.stardust, .red): return .init(bg: 0x2A0E12, ink: 0xFFF4F5, mute: 0xE0AAB1, a: 0xFFB8AC, b: 0xE0AAB1, card: 0x3B2024, pop: 0x482E32, ctl: 0x50373B, dim: 0xC3B4B5)
        case (.stardust, .yellow): return .init(bg: 0x2A2208, ink: 0xFFFBEF, mute: 0xDFCD9A, a: 0xF2D58A, b: 0xDFCD9A, card: 0x3B331A, pop: 0x484028, ctl: 0x504932, dim: 0xC3BEAE)
        case (.stardust, .white): return .init(bg: 0xF5F6F8, ink: 0x111318, mute: 0x515764, a: 0x111318, b: 0x565D6B, card: 0xE3E4E6, pop: 0xD5D6D9, ctl: 0xCCCDD0, dim: 0x515357)
        case (.stardust, .xmas): return .init(bg: 0x1A2550, ink: 0xF4F6FC, mute: 0xAEB8D6, a: 0xF2E6CF, b: 0xDE6C72, card: 0x131D40, pop: 0x1A2650, ctl: 0x22305C, dim: 0xC6CEE6)
        case (.paper, .black): return .init(bg: 0x1C1A18, ink: 0xEEE6D2, mute: 0xBDB299, a: 0xD9A93F, b: 0xA89C80, card: 0x2A2724, pop: 0x302C28, ctl: 0x3A3631, dim: 0xC8BFA8)
        case (.paper, .blue): return .init(bg: 0xB08C62, ink: 0x2A1E12, mute: 0x2A1E12, a: 0x521811, b: 0x2A1E12, card: 0xBC9A70, pop: 0xC2A27A, ctl: 0xA5845C, dim: 0x2A1E12)
        case (.paper, .red): return .init(bg: 0xF2EAD8, ink: 0x2A2420, mute: 0x5D524C, a: 0xB02C24, b: 0x5D524C, card: 0xF6F0E2, pop: 0xF7F1E4, ctl: 0xE4DCCB, dim: 0x5E554E)
        case (.paper, .yellow): return .init(bg: 0xE4D0A6, ink: 0x2E2416, mute: 0x47381F, a: 0x8A2B1C, b: 0x55442B, card: 0xEAD8B2, pop: 0xEDDDBA, ctl: 0xD6C196, dim: 0x55462E)
        case (.paper, .white): return .init(bg: 0xF4F0E6, ink: 0x1F1C18, mute: 0x5F5950, a: 0xB0302A, b: 0x5F5950, card: 0xF8F5EE, pop: 0xFAF7F1, ctl: 0xE6E1D6, dim: 0x5A554D)
        case (.survival, .black): return .init(bg: 0x0E1012, ink: 0xE4E7E9, mute: 0xCACED2, a: 0xA99BFF, b: 0x8F969B, card: 0x1F2123, pop: 0x2C2E30, ctl: 0x353739, dim: 0xD2D5D7)
        case (.survival, .blue): return .init(bg: 0x111A14, ink: 0xEAF0E6, mute: 0xD1D9CD, a: 0xF2CF63, b: 0x95A392, card: 0x232B25, pop: 0x2F3831, ctl: 0x38413A, dim: 0xD6DDD2)
        case (.survival, .red): return .init(bg: 0x1C0A0A, ink: 0xF3E3E0, mute: 0xEAD9D6, a: 0x7FE6C4, b: 0xB08A86, card: 0x2D1B1B, pop: 0x3A2828, ctl: 0x433131, dim: 0xEAD9D6)
        case (.survival, .yellow): return .init(bg: 0x2A1D0C, ink: 0xFFF2DC, mute: 0xF0DFC3, a: 0x8FD3FF, b: 0xCDB38A, card: 0x3B2E1D, pop: 0x483B29, ctl: 0x504331, dim: 0xEDE0CB)
        case (.survival, .white): return .init(bg: 0xE3E9EE, ink: 0x14202B, mute: 0x3B4753, a: 0x185F6D, b: 0x475663, card: 0xD2D9DE, pop: 0xC6CDD3, ctl: 0xBEC5CB, dim: 0x49525C)
        case (.cyber, .black): return .init(bg: 0x0B0B0F, ink: 0xECEBE4, mute: 0xBEBEBF, a: 0xF3E600, b: 0x24E0E8, card: 0x1D1D20, pop: 0x2B2A2D, ctl: 0x1D1D20, dim: 0xBEBEBF)
        case (.cyber, .blue): return .init(bg: 0x1C2128, ink: 0xEEF2F6, mute: 0xC9D0D8, a: 0x9FD0FF, b: 0x99A2AD, card: 0x262C34, pop: 0x2E353E, ctl: 0x262C34, dim: 0xC9D0D8)
        case (.cyber, .red): return .init(bg: 0x2A2442, ink: 0xFFF1EC, mute: 0xE4D2D8, a: 0xFF9E7A, b: 0x8FB8FF, card: 0x352E52, pop: 0x3F3860, ctl: 0x352E52, dim: 0xE4D2D8)
        case (.cyber, .yellow): return .init(bg: 0x2A1712, ink: 0xFFEBDD, mute: 0xE9C8B6, a: 0xFFB347, b: 0xFF6583, card: 0x3A231C, pop: 0x462C24, ctl: 0x3A231C, dim: 0xE9C8B6)
        case (.cyber, .white): return .init(bg: 0x1A2230, ink: 0xFFFFFF, mute: 0xE1E6EC, a: 0xFF7481, b: 0x00C2D1, card: 0x243042, pop: 0x2C384B, ctl: 0x243042, dim: 0xE1E6EC)
        // gen:look-palettes END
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
    /// `.lk-card` / `.lk-pop`: card face, hairline ink border, look corner radius; stardust gets glass.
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
            let shape = RoundedRectangle(cornerRadius: look.cardRadius, style: .continuous)
            content
                .padding(padding)
                .foregroundStyle(colors.ink.swiftUIColor)
                // Native r2: no glass, gradient or shadow; the look's own card colour (creator theme content).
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
        } else {
            content
        }
    }
}

/// `.lk-btn--primary / --accent / --ghost / --text`. Falls back to CYNight capsule colours outside a look.
struct CYLookButtonStyle: ButtonStyle {
    enum Kind { case primary, accent, ghost, text }
    var kind: Kind = .primary
    @Environment(\.cyThemeLook) private var look
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let colors = look?.colors ?? CYThemeLook.legacyColors
        let radius = look?.buttonRadius ?? CYRadius.pill
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let primaryFill = look?.style == .cyber ? colors.a : colors.ink
        let fill: Color = switch kind {
        case .primary: primaryFill.swiftUIColor
        case .accent: colors.a.swiftUIColor
        case .ghost: colors.ink.swiftUIColor.opacity(0.07)
        case .text: .clear
        }
        let text: Color = switch kind {
        case .primary, .accent: colors.bg.swiftUIColor
        case .ghost: colors.ink.swiftUIColor
        case .text: colors.mute.swiftUIColor
        }
        configuration.label
            .cyText(.label)
            .fontDesign(look?.buttonDesign ?? .default)
            .tracking(look?.style == .survival || look?.style == .cyber ? 1.6 : 0)
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, CYSpacing.xl)
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(kind == .ghost ? colors.ink.swiftUIColor.opacity(0.2) : .clear, lineWidth: 0.5))
            .opacity(enabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(CYMotion.resolve(configuration.isPressed ? CYMotion.press : CYMotion.release, reduceMotion: reduceMotion), value: configuration.isPressed)
            .contentShape(shape)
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
    /// Light looks only: the "correct" green / "wrong" red stay green and red (owner rule) but take a darker
    /// step that reads at 4.5:1 on the look's paper and card (system green is about 2:1 on cream). Nil on
    /// dark looks, where the regular colours already read.
    var lightVerdictSuccess: CYRGB? { colorScheme == .light ? colors.ensured(CYRGB(hex: 0x0C7A50)) : nil }
    var lightVerdictDanger: CYRGB? { colorScheme == .light ? colors.ensured(CYRGB(hex: 0xD2263C)) : nil }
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

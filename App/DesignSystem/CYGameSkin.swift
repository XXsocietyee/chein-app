import SwiftUI

// G8-kits: mini-program kit stage skins (pages/playkit/style/play-skins.wxss), the `.g-btn`
// primary button and the `.pk-cd` cooldown colours. Creator / game content colours, copied 1:1.

/// MP `pages/playkit/style/play-skins.wxss`: every kit stage has its own face (bg / ink / sub / soft / accent / ok),
/// values copied 1:1. Inside a themed route the player page hands the look down instead
/// (`look-tokens.wxss` `--pk-embed-bg: --lk-bg; ink: --lk-ink; sub: --lk-mute; soft: ink @ .1; accent: --lk-a; ok: success`).
struct NativeGameSkin: Equatable {
    enum Name: String, CaseIterable {
        case estimate, guess, hidden, predict, bingo, draw, qa, qadark, branch, glass
        /// `.skin-none`: no skin given — the qa dark face, never transparent.
        case none
    }
    var bg: CYRGB, ink: CYRGB, sub: CYRGB, soft: CYRGB, accent: CYRGB, ok: CYRGB

    /// `--cy-color-status-danger` #E5484D (play-verdict fail word, `.st__flash`).
    static let danger = CYRGB(hex: 0xE5484D)
    /// `--cy-color-status-success` #22C55E (look `--pk-embed-ok`).
    static let success = CYRGB(hex: 0x22C55E)

    static func named(_ name: Name) -> NativeGameSkin {
        switch name {
        case .estimate: return .init(bg: .init(hex: 0xFCFCFC), ink: .init(hex: 0x111114), sub: .init(hex: 0x6C6C6C), soft: .init(hex: 0xE7E7E7), accent: .init(hex: 0xFC3F3F), ok: .init(hex: 0x12A06F))
        case .guess: return .init(bg: .init(hex: 0x0E0E0E), ink: .init(hex: 0xF0ECE5), sub: .init(hex: 0x8A857D), soft: .init(hex: 0x1B1B1A), accent: .init(hex: 0xE4DDD2), ok: .init(hex: 0x3ECF8E))
        case .hidden: return .init(bg: .init(hex: 0x0D0D10), ink: .init(hex: 0xF8F8F8), sub: .init(hex: 0x919199), soft: .init(hex: 0x1C1C1E), accent: .init(hex: 0x12B886), ok: .init(hex: 0x12B886))
        case .predict: return .init(bg: .init(hex: 0x08080A), ink: .init(hex: 0xF4F4F6), sub: .init(hex: 0x78787F), soft: .init(hex: 0x141418), accent: .init(hex: 0xFFFFFF), ok: .init(hex: 0xFFFFFF))
        case .bingo: return .init(bg: .init(hex: 0xCFE2F5), ink: .init(hex: 0x111114), sub: .init(hex: 0x4D6076), soft: .init(hex: 0xB7D2EC), accent: .init(hex: 0xFC7EBD), ok: .init(hex: 0x3FD2D2))
        case .draw: return .init(bg: .init(hex: 0xE7E7E7), ink: .init(hex: 0x111114), sub: .init(hex: 0x5A5F66), soft: .init(hex: 0xD6D6D6), accent: .init(hex: 0x00BDFC), ok: .init(hex: 0x00BDFC))
        case .qa: return .init(bg: .init(hex: 0xFCFCFC), ink: .init(hex: 0x111114), sub: .init(hex: 0x6C6C6C), soft: .init(hex: 0xECECEC), accent: .init(hex: 0xFC3F3F), ok: .init(hex: 0x12A06F))
        case .branch: return .init(bg: .init(hex: 0x12100E), ink: .init(hex: 0xF2EFE9), sub: .init(hex: 0x8B857A), soft: .init(hex: 0x211E1A), accent: .init(hex: 0xD8A05A), ok: .init(hex: 0xD8A05A))
        case .glass: return .init(bg: .init(hex: 0xF2F4F6), ink: .init(hex: 0x111111), sub: .init(hex: 0x5A5F66), soft: .init(hex: 0xCFD4D9), accent: .init(hex: 0x111111), ok: .init(hex: 0x12A06F))
        case .qadark, .none: return .init(bg: .init(hex: 0x0D0D10), ink: .init(hex: 0xF6F6F8), sub: .init(hex: 0x8A8A92), soft: .init(hex: 0x1B1B20), accent: .init(hex: 0xFF6B6B), ok: .init(hex: 0x3ECF8E))
        }
    }

    /// The skin, or — inside a themed route — the look's colours (`.play[class*="look--"]` sets `--pk-embed-*`).
    static func resolve(_ name: Name, look: CYThemeLook?) -> NativeGameSkin {
        guard let look else { return named(name) }
        let c = look.colors
        return .init(bg: c.bg, ink: c.ink, sub: c.mute, soft: CYRGB(r: c.ink.r, g: c.ink.g, b: c.ink.b, a: 0.1), accent: c.a, ok: success)
    }

    /// Light skins (estimate, bingo, draw, qa, glass; white / paper-yellow looks) put system controls in light.
    var colorScheme: ColorScheme { bg.relativeLuminance > 0.5 ? .light : .dark }

    /// MP `cy-play-stage skin="…"` per kit (playkit-*/index.wxml). Kits without a stage draw their own field and get
    /// the stage default (`skin-none`) around it, except the light-field kits (countdown #fff, diceroll warm floor,
    /// dailysign paper, album #F4F4F6) which sit on the light qa face.
    static func name(for kind: PlayKitScreenKind, qaLight: Bool = false, d20: Bool = false) -> Name {
        switch kind {
        case .qa, .trueFalse, .imageGuess: return qaLight ? .qa : .qadark
        case .estimate: return .estimate
        case .pricePair: return .guess
        case .hiddenObject: return .hidden
        case .predict: return .predict
        case .bingo: return .bingo
        case .random: return .draw
        case .branch: return .branch
        case .stopwatch: return .glass
        case .diceRoll: return d20 ? .qadark : .qa
        case .countdown, .dailySign: return .qa
        case .sort, .match, .classify, .compare, .barter, .mixer, .typeIn, .note, .profile, .photoCheck, .scan, .blindTaste:
            return .qadark
        default: return .none
        }
    }
}

// G11: the kit's one prominent action is the design-system L primary button (`.buttonStyle(.cy(.primary, .l))`);
// the MP `.g-btn` 56 pt capsule style that lived here is gone. In a route look the button takes the look's
// radius, cut and colours; on a kit skin it takes the scheme tokens of the skin's light / dark.

/// Game artwork printed on its own paper (dailysign receipt slip, bingo card, scan reply bubble): MP content
/// colours, like a photo. The paper is always light, so system styles on it resolve as ink on paper. Only for
/// artwork inside a game stage, never for a page or a pop-up surface.
enum NativeGamePaper {
    /// MP `#fff` paper (bingo card, scan reply bubble).
    static let white = CYRGB(hex: 0xFFFFFF).swiftUIColor
}

extension View {
    /// Ink-on-paper scope for game artwork that brings its own paper fill.
    func nativeGamePaperInk() -> some View {
        environment(\.colorScheme, .light)
    }

    /// Paints the artwork's paper in `shape` and scopes the ink to it.
    func nativeGamePaper<S: InsettableShape>(_ fill: Color = NativeGamePaper.white, in shape: S) -> some View {
        background(fill, in: shape).nativeGamePaperInk()
    }
}

/// A selectable answer card (qa picture option, price-pair card): the look's card shape (12 pt outside a look),
/// raised fill, and the accent fill with on-accent ink when selected. Cards are not buttons: the three button
/// sizes do not apply to them.
struct NativeGameChoiceCardStyle: ButtonStyle {
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        NativeGameChoiceCardBody(configuration: configuration, selected: selected)
    }
}

private struct NativeGameChoiceCardBody: View {
    let configuration: ButtonStyleConfiguration
    let selected: Bool

    @Environment(\.cyThemeLook) private var look
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let surface = CYDSSurface(look: look)
        let shape = CYLookShape(style: look?.style, radius: look?.cardRadius ?? CYDS.Radius.inner)
        let fill = selected ? surface.accent : surface.raised
        let ink = selected ? surface.onAccent : surface.text
        return configuration.label
            .foregroundStyle(ink)
            .padding(CYDS.Space.x3)
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(surface.hairline, lineWidth: CYDS.Size.hairline))
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.6)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// MP play-surface.wxss `.pk-cd`: pale red on dark skins, deep red #7B1212 on light skins (>= 7:1 outdoors).
enum CYGameCooldownPalette {
    static func text(light: Bool) -> Color { (light ? CYRGB(hex: 0x7B1212) : CYRGB(hex: 0xFFD2D2)).swiftUIColor }
    static func fill(light: Bool) -> Color { (light ? CYRGB(hex: 0x7B1212) : CYRGB(hex: 0xFF7676)).swiftUIColor }
    static func base(light: Bool) -> Color { (light ? CYRGB(hex: 0x7B1212) : CYRGB(hex: 0xFF5C5C)).swiftUIColor }
}

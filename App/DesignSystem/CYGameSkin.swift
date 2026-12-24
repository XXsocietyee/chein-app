import SwiftUI

// The ground of a play task (`NativeGameShell`) and the colours of the cooldown notice.

/// The task page's colours: ground, ink, secondary ink, soft fill, tint and pass ink. The approved HTML
/// (proto/pages/gameplay/kits.js) draws every task on the player's black page, so there is one palette in black,
/// white and grey (games lead 12-24). The mini-program's own stage colours (white, light blue, red tint) are gone.
/// Inside a themed route the page takes the route look instead.
struct NativeGameSkin: Equatable {
    enum Name: String, CaseIterable {
        /// The player's black page: every task.
        case page
        /// The author picked `theme: light` for a question: the same page on light paper.
        case light
    }
    var bg: CYRGB, ink: CYRGB, sub: CYRGB, soft: CYRGB, accent: CYRGB, ok: CYRGB

    /// `--cy-color-status-danger` #E5484D (play-verdict fail word, `.st__flash`).
    static let danger = CYRGB(hex: 0xE5484D)
    /// `--cy-color-status-success` #22C55E (look `--pk-embed-ok`).
    static let success = CYRGB(hex: 0x22C55E)

    static func named(_ name: Name) -> NativeGameSkin {
        switch name {
        case .page:
            // The same tokens as `CYDS.Tone` bg / text / text2 / raised / accent on the player side.
            return .init(bg: CYMP.Color.colorBgPage, ink: CYMP.Color.colorTextPrimary, sub: CYMP.Color.colorTextSecondary,
                         soft: CYMP.Color.colorBgRaised, accent: CYMP.Color.colorActionPrimaryBg, ok: CYMP.Color.colorTextPrimary)
        case .light:
            return .init(bg: .init(hex: 0xFCFCFC), ink: .init(hex: 0x111114), sub: .init(hex: 0x6C6C6C),
                         soft: .init(hex: 0xECECEC), accent: .init(hex: 0x111114), ok: .init(hex: 0x111114))
        }
    }

    /// The skin, or — inside a themed route — the look's colours (`.play[class*="look--"]` sets `--pk-embed-*`).
    static func resolve(_ name: Name, look: CYThemeLook?) -> NativeGameSkin {
        guard let look else { return named(name) }
        let c = look.colors
        return .init(bg: c.bg, ink: c.ink, sub: c.mute, soft: CYRGB(r: c.ink.r, g: c.ink.g, b: c.ink.b, a: 0.1), accent: c.a, ok: success)
    }

    /// A light ground (light paper, white / paper-yellow looks) puts system controls in light.
    var colorScheme: ColorScheme { bg.relativeLuminance > 0.5 ? .light : .dark }

    /// Only a question can be on light paper (`playkit-qa` `theme`); every other task stands on the black page.
    static func name(for kind: PlayKitScreenKind, qaLight: Bool = false) -> Name {
        switch kind {
        case .qa, .trueFalse, .imageGuess: return qaLight ? .light : .page
        default: return .page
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
            // §6.7: theme play cards carry no outline.
            .background(fill, in: shape)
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

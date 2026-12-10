import SwiftUI

// Liquid Dark (owner references 12-10, docs/cloud-1209/std-refs.md; design system v3 §11).
//
// Black OLED canvas with one soft ambient light pooled low and centre. Everything is a soft capsule or a big-radius
// card floating on it: no hairline-boxed rows, no dividers inside cards, no default iOS Form. Depth comes from blur,
// glow and springs, never from colour. Colour is only for status, links and the active theme tint.
//
// This file holds the tokens, the theme-tintable ink (`CYLiquidInk`), the canvas and the one press style. The
// components live in CYLiquidControls.swift, CYLiquidSurfaces.swift and CYLiquidPopups.swift.

extension CYDS {
    /// Liquid Dark tokens (§11). Where they differ from the v3 tokens above, these win for Liquid components.
    enum Liquid {
        // MARK: Colour (dark player values; the merchant pair keeps the light palette)

        /// Card fill: `#1C1C1E`.
        static let card = CYDS.Tone.card
        /// Field fill at rest: `#1C1C1E`.
        static let field = CYDS.Tone.card
        /// Focused field: the fill brightens to `#3A3A3C` (focus is shown by fill, never by a border).
        static let fieldFocused = CYDS.Tone.fieldFocused
        /// Error field fill: red 25 % over black, `#3B1414`.
        static let fieldError = pair(dark: 0x3B1414, light: 0xFDECEC)
        /// Error helper text and glyph: `#FF6961`.
        static let errorInk = pair(dark: 0xFF6961, light: 0xD70015)
        /// Row icon circle and pressed-row highlight: `#2C2C2E`.
        static let iconCircle = CYDS.Tone.raised
        /// Round chrome button fill: `#1C1C1E`.
        static let circleFill = CYDS.Tone.card
        /// Round chrome button and secondary capsule stroke: white 8 % (`#FFFFFF14`).
        static let stroke = CYColor.dynamic(light: CYRGB(hex: 0x000000, alpha: 0.08), dark: CYRGB(hex: 0xFFFFFF, alpha: 0.08))
        /// Disabled primary fill: `#3A3A3C`.
        static let disabledFill = pair(dark: 0x3A3A3C, light: 0xD1D1D6)
        /// Disabled primary label: white 35 % (`#FFFFFF59`).
        static let disabledLabel = CYColor.dynamic(light: CYRGB(hex: 0x000000, alpha: 0.35), dark: CYRGB(hex: 0xFFFFFF, alpha: 0.35))
        /// Inline link inside a subtitle or an info card (`1709`): `#5E8BFF`. Text-link buttons keep `Tone.link`.
        static let inlineLink = pair(dark: 0x5E8BFF, light: 0x007AFF)
        /// The ambient light pooled low on the canvas: warm grey `#2B2926`.
        static let glow = pair(dark: 0x2B2926, light: 0xE5E2DC)
        /// The page behind an inset sheet or a floating dialog dims to about 45 %.
        static let dim: Double = 0.45

        // MARK: Radius

        /// One-time-code cell.
        static let codeCellRadius: CGFloat = 16
        /// Grouped card, info card.
        static let cardRadius: CGFloat = 24
        /// Capsule action card (multi-line section, `1682`).
        static let actionCardRadius: CGFloat = 28
        /// Tile, empty-state card.
        static let tileRadius: CGFloat = 32
        /// Floating dialog.
        static let dialogRadius: CGFloat = 36
        /// Full-height search sheet.
        static let searchSheetRadius: CGFloat = 38
        /// Inset (compact) sheet.
        static let insetSheetRadius: CGFloat = 40
        /// Pressed or selected row highlight inside a grouped card.
        static let rowHighlightRadius: CGFloat = 16

        // MARK: Size

        /// Pill field height (a minimum: Dynamic Type grows it).
        static let fieldHeight: CGFloat = 58
        /// Primary / secondary capsule height (a minimum).
        static let buttonHeight: CGFloat = 56
        /// Round chrome button.
        static let circleButton: CGFloat = 48
        /// Search pill height.
        static let searchHeight: CGFloat = 48
        /// Grouped row minimum height.
        static let rowHeight: CGFloat = 64
        /// Leading icon circle in a grouped row.
        static let rowIcon: CGFloat = 44
        /// Timeline node.
        static let timelineNode: CGFloat = 40
        /// One-time-code cell height.
        static let codeCellHeight: CGFloat = 56
        /// Tile minimum height.
        static let tileHeight: CGFloat = 116

        // MARK: Space

        /// Screen edge to card, and chrome buttons from the screen edge.
        static let margin: CGFloat = 16
        /// Inner card padding.
        static let cardPadding: CGFloat = 20
        /// Gap between stacked fields.
        static let fieldGap: CGFloat = 16
        /// Gap between field groups.
        static let groupGap: CGFloat = 24
        /// Floating dialog inset from the screen edges.
        static let dialogInset: CGFloat = 20
        /// Inset sheet margin from the sides and the bottom.
        static let sheetInset: CGFloat = 16

        // MARK: Motion

        /// Focus fill brighten.
        static let focusDuration: Double = 0.2
        /// Dialog and sheet entrance: scale from, blur from.
        static let entranceScale: CGFloat = 0.92
        static let entranceBlur: CGFloat = 12

        private static func pair(dark: UInt32, light: UInt32) -> Color {
            CYColor.dynamic(light: CYRGB(hex: light), dark: CYRGB(hex: dark))
        }
    }
}

// MARK: - Theme-tintable ink

/// The colours a Liquid component draws with. Pure grayscale outside theme play; inside `cyThemePlay(_:)` the look's
/// palette tints the glow, the card fill and the ink (Trip Way 1681–1683 re-tinted, 1684–1685 untinted).
struct CYLiquidInk {
    let card: Color
    let field: Color
    let fieldFocused: Color
    let text: Color
    let text2: Color
    let text3: Color
    let glow: Color
    let accent: Color
    let onAccent: Color

    init(look: CYThemeLook?, inThemePlay: Bool) {
        guard inThemePlay, let look else {
            card = CYDS.Liquid.card
            field = CYDS.Liquid.field
            fieldFocused = CYDS.Liquid.fieldFocused
            text = CYDS.Tone.text
            text2 = CYDS.Tone.text2
            text3 = CYDS.Tone.text3
            glow = CYDS.Liquid.glow
            accent = CYDS.Tone.accent
            onAccent = CYDS.Tone.onAccent
            return
        }
        let surface = CYDSSurface(look: look)
        card = surface.card
        field = surface.card
        fieldFocused = surface.raised
        text = surface.text
        text2 = surface.text2
        text3 = surface.text2.opacity(0.8)
        glow = look.colors.a.swiftUIColor.opacity(0.35)
        accent = surface.accent
        onAccent = surface.onAccent
    }
}

/// Reads the ink for the current scope. `@CYLiquidInkReader private var ink` in a component.
@propertyWrapper
struct CYLiquidInkReader: DynamicProperty {
    @Environment(\.cyThemeLook) private var look
    @Environment(\.cyInThemePlay) private var inThemePlay

    init() {}

    var wrappedValue: CYLiquidInk { CYLiquidInk(look: look, inThemePlay: inThemePlay) }
}

// MARK: - Canvas

/// The Liquid canvas: OLED black with one soft ambient light pooled low and centre (warm grey `#2B2926` fading to
/// black over about 70 % of the height). Inside theme play the light takes the look's accent. Static, so Reduce
/// Motion needs nothing; Reduce Transparency keeps it (it is a gradient, not a material).
struct CYLiquidCanvas: View {
    @CYLiquidInkReader private var ink

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                CYDS.Tone.bg
                CYAmbientGlow(
                    color: ink.glow,
                    radius: max(proxy.size.height, proxy.size.width) * 0.7,
                    opacity: 1,
                    center: UnitPoint(x: 0.5, y: 0.92)
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Puts the Liquid canvas (black plus the low ambient light) behind this page.
    func cyLiquidCanvas() -> some View {
        background { CYLiquidCanvas() }
    }
}

// MARK: - Press

/// The one Liquid press: scale 0.97 on the press spring plus a light haptic on touch-down. Reduce Motion: a dim
/// instead of the scale. Used by every Liquid button, row and tile.
struct CYLiquidPressStyle: ButtonStyle {
    var dims: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        CYLiquidPressBody(configuration: configuration, dims: dims)
    }
}

private struct CYLiquidPressBody: View {
    let configuration: ButtonStyleConfiguration
    let dims: Bool

    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let pressed = configuration.isPressed && isEnabled
        return configuration.label
            .scaleEffect(pressed && !reduceMotion ? CYMotion.Scale.press : 1)
            .opacity(pressed && (dims || reduceMotion) ? 0.82 : 1)
            .animation(reduceMotion ? nil : CYMotion.press, value: pressed)
            .cyHaptic(.impactLight, trigger: pressed, where: CYHapticTransition.turnedOn)
    }
}

#Preview("Liquid canvas") {
    VStack(spacing: CYDS.Liquid.fieldGap) {
        Text("liquid.gallery.title")
            .cyText(.display)
            .foregroundStyle(CYDS.Tone.text)
        Button {} label: { Text("liquid.gallery.button.continue") }
            .buttonStyle(CYLiquidPressStyle())
            .foregroundStyle(CYDS.Tone.text)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .cyLiquidCanvas()
    .cyPlayerRoot()
}

import SwiftUI

// Liquid Dark (owner references 12-10, docs/cloud-1209/std-refs.md; design system v3 §11).
//
// Flat black mini-program canvas (owner 12-11: the ambient light is retired; values are the MP tokens, v3 §12). Everything is a soft capsule or a big-radius
// card floating on it: no hairline-boxed rows, no dividers inside cards, no default iOS Form. Depth comes from blur,
// glow and springs, never from colour. Colour is only for status, links and the active theme tint.
//
// This file holds the tokens, the theme-tintable ink (`CYLiquidInk`) and the one press style. The canvas is the
// contract `.cyLiquidCanvas(tint:)` in CYLiquidDark.swift. The
// components live in CYLiquidControls.swift, CYLiquidSurfaces.swift and CYLiquidPopups.swift.

extension CYDS {
    /// Liquid component tokens. Since the owner's 12-11 mini-program parity order every value is the MP token
    /// (`CYMP`, v3 §12); the names stay for the call sites.
    enum Liquid {
        // MARK: Colour (dark player values; the merchant pair keeps the light palette)

        /// Card fill: `--cy-comp-card-bg` #1C1C1E.
        static let card = CYDS.Tone.card
        /// Field fill at rest: `--cy-comp-field-idle-bg` #1C1C1E.
        static let field = pair(dark: CYMP.Color.compFieldIdleBg, light: 0xFFFFFF)
        /// Filled / focused field: `--cy-comp-field-filled-bg` #3B3B3D (the MP marks focus with a 2 pt ring).
        static let fieldFocused = CYDS.Tone.fieldFocused
        /// Error field fill: `--cy-color-status-danger-soft` rgba(229,72,77,.14).
        static let fieldError = CYDS.Tone.fieldError
        /// Error helper text and glyph: `--cy-color-status-danger` #E5484D.
        static let errorInk = CYDS.Tone.danger
        /// Row icon circle: `--cy-color-bg-raised` #2A2A2C.
        static let iconCircle = CYDS.Tone.raised
        /// Round chrome button fill: `--cy-color-bg-glass` rgba(28,28,30,.82).
        static let circleFill = CYColor.dynamic(light: CYRGB(hex: 0xFFFFFF, alpha: 0.78), dark: CYMP.Color.colorBgGlass)
        /// Round chrome button and secondary capsule stroke: `--cy-color-border-subtle` rgba(255,255,255,.08).
        static let stroke = CYColor.dynamic(light: CYRGB(hex: 0x000000, alpha: 0.08), dark: CYMP.Color.colorBorderSubtle)
        /// Disabled primary fill: `.btn--disabled` = `--cy-bg-subtle` rgba(255,255,255,.04).
        static let disabledFill = CYDS.Tone.disabledFill
        /// Disabled primary label: `--cy-text-placeholder` #9E9E9E.
        static let disabledLabel = CYDS.Tone.disabledText
        /// Inline link inside a subtitle or an info card: `--cy-color-status-info` #4C86FF.
        static let inlineLink = CYDS.Tone.link
        /// Retired ambient light (owner 12-11): the page colour, so a reader draws nothing visible.
        static let glow = CYDS.Tone.bg
        /// The page behind a sheet or a dialog dims by `--cy-comp-sheet-player-overlay` (.50).
        static var dim: Double { CYMP.Color.compSheetPlayerOverlay.a }

        // MARK: Radius

        /// One-time-code cell: `--cy-radius-md` 24 rpx.
        static var codeCellRadius: CGFloat { CYMP.Length.radiusMd }
        /// Grouped card, info card: `--cy-comp-card-radius` 32 rpx.
        static var cardRadius: CGFloat { CYLiquid.cardRadius }
        /// Action card: `--cy-comp-card-radius` 32 rpx.
        static var actionCardRadius: CGFloat { CYMP.Length.compCardRadius }
        /// Tile, empty-state card: `--cy-comp-card-radius` 32 rpx.
        static var tileRadius: CGFloat { CYMP.Length.compCardRadius }
        /// Floating dialog: `--cy-comp-result-fail-panel-radius` 28 px (the MP centred panel).
        static var dialogRadius: CGFloat { CYMP.Length.compResultFailPanelRadius }
        /// Full-height search sheet: `--cy-comp-sheet-radius` 24 px.
        static var searchSheetRadius: CGFloat { CYLiquid.sheetRadius }
        /// Inset (floating) sheet: `--cy-comp-sheet-float-radius-top` 48 rpx.
        static var insetSheetRadius: CGFloat { CYMP.Length.compSheetFloatRadiusTop }
        /// Pressed or selected row highlight inside a grouped card: `--cy-radius-md` 24 rpx.
        static var rowHighlightRadius: CGFloat { CYMP.Length.radiusMd }

        // MARK: Size

        /// Field height (a minimum: Dynamic Type grows it): `.fd__control` 88 rpx.
        static var fieldHeight: CGFloat { CYMP.Length.btnH }
        /// Primary / secondary button height (a minimum): `--cy-btn-h` 88 rpx.
        static var buttonHeight: CGFloat { CYMP.Length.btnH }
        /// Round chrome button: `--cy-comp-icon-pair-standard-circle` 88 rpx.
        static var circleButton: CGFloat { CYMP.Length.compIconPairStandardCircle }
        /// Search pill height: `--cy-btn-h` 88 rpx.
        static var searchHeight: CGFloat { CYMP.Length.btnH }
        /// Grouped row minimum height: `--cy-comp-cell-min-h` 96 rpx.
        static var rowHeight: CGFloat { CYLiquid.rowHeight }
        /// Leading icon circle in a grouped row: `--cy-comp-icon-pair-compact-circle` 64 rpx.
        static var rowIcon: CGFloat { CYMP.Length.compIconPairCompactCircle }
        /// Timeline node.
        static let timelineNode: CGFloat = 40
        /// One-time-code cell height: `--cy-btn-h` 88 rpx.
        static var codeCellHeight: CGFloat { CYMP.Length.btnH }
        /// Tile minimum height.
        static let tileHeight: CGFloat = 116

        // MARK: Space

        /// Screen edge to card, and chrome buttons from the screen edge: `--cy-page-x` 32 rpx.
        static var margin: CGFloat { CYMP.Length.pageX }
        /// Inner card padding: `--cy-comp-card-pad` 32 rpx.
        static var cardPadding: CGFloat { CYMP.Length.compCardPad }
        /// Gap between stacked fields: `--cy-space-4` 32 rpx.
        static var fieldGap: CGFloat { CYMP.Length.space4 }
        /// Gap between field groups: `--cy-space-5` 48 rpx.
        static var groupGap: CGFloat { CYMP.Length.space5 }
        /// Floating dialog inset from the screen edges: `--cy-page-x` 32 rpx.
        static var dialogInset: CGFloat { CYMP.Length.pageX }
        /// Inset sheet margin from the sides and the bottom: `--cy-comp-sheet-float-inset` 24 rpx.
        static var sheetInset: CGFloat { CYMP.Length.compSheetFloatInset }

        // MARK: Motion

        /// Focus fill change: `--cy-motion-fast` 140 ms.
        static var focusDuration: Double { CYMP.Duration.motionFast }
        /// Dialog and sheet entrance: scale from, blur from.
        static let entranceScale: CGFloat = 0.92
        static let entranceBlur: CGFloat = 12

        private static func pair(dark: CYRGB, light: UInt32) -> Color {
            CYColor.dynamic(light: CYRGB(hex: light), dark: dark)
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

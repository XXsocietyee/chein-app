import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// G11 design system, API v1 (docs/design-ref/DESIGN-SYSTEM.md, usage guide docs/design-system.md).
//
// One system, two worlds:
//   - player app: always dark (Revolut black / white / grey), root `cyPlayerRoot()`
//   - merchant side: always light, the same component shapes, root `cyMerchantRoot()`
//   - theme play (story reader, station sheet, games, HUD, in-play pop-ups): the route look only,
//     scoped with `cyThemePlay(_:)`. Nothing outside theme play reads look colours.
//
// This file holds the tokens and the scopes. Components live next to it and read `CYDSSurface`.

/// Namespace for the G11 tokens. Colours resolve from the forced scheme of the root (dark player, light merchant).
enum CYDS {

    // MARK: Colour

    /// Scheme colours. Dark = player, light = merchant. Raw values live here and nowhere else.
    enum Tone {
        /// Page background: `#000` / `#F2F2F7`.
        static let bg = pair(dark: 0x000000, light: 0xF2F2F7)
        /// Card, grouped section, sheet: `#1C1C1E` / `#FFFFFF`.
        static let card = pair(dark: 0x1C1C1E, light: 0xFFFFFF)
        /// Raised fill (secondary button, chip, field, card in card): `#2C2C2E` / `#E5E5EA`.
        static let raised = pair(dark: 0x2C2C2E, light: 0xE5E5EA)
        /// Hairline: `#38383A` / `#C6C6C8`.
        static let hairline = pair(dark: 0x38383A, light: 0xC6C6C8)
        /// Primary text: `#FFF` / `#000`.
        static let text = pair(dark: 0xFFFFFF, light: 0x000000)
        /// Secondary text: `#8E8E93` / `#6C6C70`.
        static let text2 = pair(dark: 0x8E8E93, light: 0x6C6C70)
        /// Tertiary text (decorative, never the only carrier of meaning): `#636366` / `#8E8E93`.
        static let text3 = pair(dark: 0x636366, light: 0x8E8E93)
        /// Accent: white on the player side, black on the merchant side. Colour is for photos, medals and data.
        static let accent = pair(dark: 0xFFFFFF, light: 0x000000)
        /// Text on the accent fill.
        static let onAccent = pair(dark: 0x000000, light: 0xFFFFFF)
        /// Destructive text and icons.
        static let danger = pair(dark: 0xFF453A, light: 0xD70015)
        /// Success (data only).
        static let success = pair(dark: 0x30D158, light: 0x248A3D)
        /// Scrim under a modal.
        static let scrim = Color.black.opacity(0.5)

        private static func pair(dark: UInt32, light: UInt32) -> Color {
            CYColor.dynamic(light: CYRGB(hex: light), dark: CYRGB(hex: dark))
        }
    }

    // MARK: Spacing (4 pt grid)

    enum Space {
        static let x1: CGFloat = 4
        static let x2: CGFloat = 8
        static let x3: CGFloat = 12
        static let x4: CGFloat = 16
        static let x5: CGFloat = 20
        static let x6: CGFloat = 24
        static let x8: CGFloat = 32
        /// Page side gutter.
        static let pageX: CGFloat = 16
        /// Gap between two grouped sections.
        static let section: CGFloat = 24
    }

    // MARK: Radius

    enum Radius {
        /// Card and grouped section.
        static let card: CGFloat = 16
        /// Field, thumbnail, card in card.
        static let inner: CGFloat = 12
        /// Sheet top corners and modal.
        static let sheet: CGFloat = 24
        /// Buttons, chips, toasts.
        static let pill: CGFloat = 999
    }

    // MARK: Sizes

    enum Size {
        /// The three button heights. No other button height exists.
        static let buttonL: CGFloat = 52
        static let buttonM: CGFloat = 44
        static let buttonS: CGFloat = 32
        /// Round glass icon button.
        static let glassIcon: CGFloat = 44
        /// Minimum touch target.
        static let touch: CGFloat = 44
        /// List row minimum height.
        static let row: CGFloat = 52
        /// Hairline thickness.
        static let hairline: CGFloat = 0.5
        /// Grab bar.
        static let grabWidth: CGFloat = 36
        static let grabHeight: CGFloat = 5
        /// Centred modal.
        static let modalMaxWidth: CGFloat = 320
        static let modalMaxHeightFraction: CGFloat = 0.6
    }

    // MARK: Type scale

    /// The type scale is `CYTextStyle` (use `.cyText(_:)`). These names map the spec roles onto it.
    enum TypeRole {
        /// Big left-aligned page title (34 bold).
        static let largeTitle = CYTextStyle.display
        /// Object name in content.
        static let title = CYTextStyle.pageTitle
        /// Sheet and modal title.
        static let sheetTitle = CYTextStyle.sheetTitle
        /// Card and row headline.
        static let headline = CYTextStyle.cardTitle
        /// Reading body.
        static let body = CYTextStyle.body
        /// Row value, subtitle.
        static let callout = CYTextStyle.bodyCompact
        /// Chip, segmented and field label.
        static let label = CYTextStyle.label
        /// Meta line.
        static let footnote = CYTextStyle.meta
        /// Section header (small grey caps), badge.
        static let caption = CYTextStyle.caption
    }

    // MARK: Motion (approved overlay spec, ms in / out; no bounce, one pop-up moves at a time)

    enum Motion {
        static let sheetPeek = (enter: 0.26, exit: 0.20)
        static let sheetHalf = (enter: 0.30, exit: 0.25)
        static let sheetFull = (enter: 0.34, exit: 0.28)
        static let modal = (enter: 0.22, exit: 0.14)
        static let toast = (enter: 0.22, exit: 0.15)

        /// The `enter` / `exit` tokens (the seconds are kept for callers; the token sets the time); nil under Reduce Motion.
        static func enter(_ seconds: Double, reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : CYMotion.enter
        }

        static func exit(_ seconds: Double, reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : CYMotion.exit
        }
    }
}

// MARK: - Scheme roots

extension View {
    /// The player root: forced dark, never follows the system light mode. Apply once at the player shell.
    func cyPlayerRoot() -> some View {
        roleTheme(.player)
    }

    /// The merchant root: forced light. Apply once at the merchant console.
    func cyMerchantRoot() -> some View {
        roleTheme(.merchant)
    }

    /// Page background of the current scheme (or of the look inside theme play).
    func cyPageBackground() -> some View {
        modifier(CYDSPageBackground())
    }
}

private struct CYDSPageBackground: ViewModifier {
    @Environment(\.cyThemeLook) private var look

    func body(content: Content) -> some View {
        let surface = CYDSSurface(look: look)
        return content.background(surface.bg.ignoresSafeArea())
    }
}

// MARK: - Theme play scope (look tokens)

private struct CYInThemePlayKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// True only inside `cyThemePlay(_:)`. Components use the route look only when this is set.
    var cyInThemePlay: Bool {
        get { self[CYInThemePlayKey.self] }
        set { self[CYInThemePlayKey.self] = newValue }
    }
}

extension View {
    /// Enters theme play: the story reader, station sheet, games, HUD and in-play pop-ups. Every DS component in
    /// this subtree takes the route look (colours, radius, cut, pop-up surface). A nil look keeps the legacy look.
    func cyThemePlay(_ look: CYThemeLook?) -> some View {
        environment(\.cyInThemePlay, look != nil).cyThemeLook(look)
    }

    /// Leaves theme play for a subtree shown from inside it (settlement, ranking, rating, share, passport, wallet,
    /// collection). Sheets inherit the presenter's environment, so apply this to their root: plain player black.
    func cyPlainPlayer() -> some View {
        modifier(CYDSPlainPlayerScope())
    }
}

private struct CYDSPlainPlayerScope: ViewModifier {
    func body(content: Content) -> some View {
        content
            .environment(\.cyThemeLook, nil)
            .environment(\.cyInThemePlay, false)
            .environment(\.colorScheme, .dark)
            .foregroundStyle(CYDS.Tone.text)
            .tint(CYDS.Tone.accent)
    }
}

// MARK: - Resolved surface

/// How a pop-up surface is drawn. The scheme has one; every look has its own.
enum CYDSPopSurfaceKind: Equatable {
    /// Player / merchant: solid card colour.
    case plain
    /// STARDUST: transparent jelly glass.
    case stardustGlass
    /// PAPER: paper texture.
    case paper
    /// SURVIVAL: weathered metal plate.
    case survivalPlate
    /// CYBER: cut-corner neon panel.
    case cyberPanel
}

/// The colours and shapes a component draws with: the scheme tokens, or the route look inside theme play.
/// Build it from `@Environment(\.cyThemeLook)`.
struct CYDSSurface {
    let look: CYThemeLook?
    let bg: Color
    let card: Color
    let raised: Color
    let hairline: Color
    let text: Color
    let text2: Color
    let accent: Color
    let onAccent: Color
    let danger: Color

    init(look: CYThemeLook?) {
        self.look = look
        guard let look else {
            bg = CYDS.Tone.bg
            card = CYDS.Tone.card
            raised = CYDS.Tone.raised
            hairline = CYDS.Tone.hairline
            text = CYDS.Tone.text
            text2 = CYDS.Tone.text2
            accent = CYDS.Tone.accent
            onAccent = CYDS.Tone.onAccent
            danger = CYDS.Tone.danger
            return
        }
        let colors = look.colors
        let ink = colors.ink.swiftUIColor
        bg = colors.bg.swiftUIColor
        card = colors.card.swiftUIColor
        raised = colors.ctl.swiftUIColor
        hairline = ink.opacity(0.2)
        text = ink
        text2 = colors.mute.swiftUIColor
        // look.js: the primary button is ink on every look except CYBER, which uses its neon.
        accent = look.style == .cyber ? colors.a.swiftUIColor : ink
        onAccent = colors.bg.swiftUIColor
        danger = look.colorScheme == .dark ? CYDS.Tone.danger : CYRGB(hex: 0xB00020).swiftUIColor
    }

    /// Button and chip shape: a pill, or the look's radius and cut.
    var controlShape: CYLookShape {
        CYLookShape(style: look?.style, radius: look?.buttonRadius ?? CYDS.Radius.pill)
    }

    /// Card shape: 16 pt, or the look's radius and cut.
    var cardShape: CYLookShape {
        CYLookShape(style: look?.style, radius: look?.cardRadius ?? CYDS.Radius.card)
    }

    /// Sheet and modal panel shape.
    var popShape: CYLookShape {
        CYLookShape(style: look?.style, radius: look?.cardRadius ?? CYDS.Radius.sheet)
    }

    var popKind: CYDSPopSurfaceKind {
        switch look?.style {
        case .stardust?: return .stardustGlass
        case .paper?: return .paper
        case .survival?: return .survivalPlate
        case .cyber?: return .cyberPanel
        case nil: return .plain
        }
    }
}

// MARK: - Stat numbers

/// Sizes of the NRC-style bold italic stat number.
enum CYStatSize {
    case hero, large, medium

    var style: CYTextStyle {
        switch self {
        case .hero: return .data2XL
        case .large: return .dataXL
        case .medium: return .numericTitle
        }
    }
}

extension View {
    /// Stat number: bold italic, monospaced digits (distance, time, points, rank).
    func cyStat(_ size: CYStatSize = .large) -> some View {
        cyText(size.style, weight: .heavy, monospacedDigit: true).italic()
    }

    /// Big left-aligned page title (large title 34 bold).
    func cyLargeTitle() -> some View {
        cyText(CYDS.TypeRole.largeTitle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

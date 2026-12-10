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
        /// Focused active input highlight (`IMG_1694/1696/1710`): `#3A3A3C` / `#DCDCE0`.
        static let fieldFocused = pair(dark: 0x3A3A3C, light: 0xDCDCE0)
        /// Deep-red error input fill (`IMG_1701`): `#451412` / `#FDECEC`.
        static let fieldError = pair(dark: 0x451412, light: 0xFDECEC)
        /// Disabled 52pt primary button fill (`IMG_1693/1695`): `#48484A` / `#D1D1D6`.
        static let disabledFill = pair(dark: 0x48484A, light: 0xD1D1D6)
        /// Disabled primary button text: `#1C1C1E` / `#8E8E93`.
        static let disabledText = pair(dark: 0x1C1C1E, light: 0x8E8E93)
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
        /// Destructive text and icons (`已取消` / `已驳回` / `失败`).
        static let danger = pair(dark: 0xFF453A, light: 0xD70015)
        /// Text link: system blue, no underline ("Learn more", "Download").
        static let link = pair(dark: 0x0A84FF, light: 0x007AFF)
        /// Info / completed / purchased status (`已完成` / `已购买` / `进行中`).
        static let info = pair(dark: 0x0A84FF, light: 0x007AFF)
        /// Success / approved status (`已通过` / `已核销` / `在线`).
        static let success = pair(dark: 0x30D158, light: 0x248A3D)
        /// Warning / pending / review-needed status (`未通过` / `待审核` / `即将过期`).
        static let warning = pair(dark: 0xFF9F0A, light: 0xB25000)
        /// Neutral status (`已结束` / `草稿` / `已过期`).
        static let neutral = pair(dark: 0x8E8E93, light: 0x6C6C70)
        /// Scrim under a modal.
        static let scrim = Color.black.opacity(0.5)
        /// Text and icons laid on media that stays dark in both appearances (photo, game board, map chrome, a dark
        /// look), always over `mediaScrim` / `cyMediaScrim(_:)`. On a Tone surface use `text` instead (light-mode 12-10).
        static let onMedia = pair(dark: 0xFFFFFF, light: 0xFFFFFF)
        /// Secondary text on media (82 % white; 4.5:1 over `mediaScrim` on a white photo).
        static let onMedia2 = pair(dark: 0xFFFFFF, light: 0xFFFFFF).opacity(0.82)
        /// The dark backing under `onMedia` text, the same in both appearances.
        static let mediaScrim = Color.black.opacity(0.6)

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
        /// Centred modal.
        static let sheet: CGFloat = 24
        /// Floating bottom sheet (all four corners).
        static let floatingSheet: CGFloat = 32
        /// Buttons, chips, toasts.
        static let pill: CGFloat = 999
    }

    // MARK: Sizes

    enum Size {
        /// The one button height (owner verdict 2026-12-01: every button is 52 pt).
        static let button: CGFloat = 52
        /// Chip, small grey text pill.
        static let chip: CGFloat = 32
        /// Segmented track.
        static let control: CGFloat = 44
        /// Floating bottom sheet: margin from both sides and the bottom.
        static let sheetInset: CGFloat = 10
        /// Capsule tab bar height, and the bottom space a tab root keeps free for it.
        static let tabBar: CGFloat = 56
        static let tabBarClearance: CGFloat = 72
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

    /// Creator authoring root (主题编辑 `fabu` & 玩法模板编辑 `temp`): forced light white/grey canvas matching MP `theme-topic-editor`.
    /// Resets `.tint(nil)` so native `Toggle` switches preserve Apple's system green `#34C759` instead of inheriting black merchant tint.
    func cyCreatorAuthoringRoot() -> some View {
        self
            .roleTheme(.merchant)
            .preferredColorScheme(.light)
            .environment(\.colorScheme, .light)
            .tint(nil)
    }

    /// Page background of the current scheme (or of the look inside theme play).
    func cyPageBackground() -> some View {
        modifier(CYDSPageBackground())
    }

    /// Darkens one edge of a photo, board or other media so `CYDS.Tone.onMedia` text laid there keeps WCAG AA in both
    /// appearances. Apply to the media view, under the text (docs/design/appearance-20261210.md).
    func cyMediaScrim(_ edge: VerticalEdge = .bottom, extent: CGFloat = 0.6) -> some View {
        overlay {
            LinearGradient(
                stops: [
                    .init(color: CYDS.Tone.mediaScrim, location: 0),
                    .init(color: CYDS.Tone.mediaScrim.opacity(0), location: min(max(extent, 0.1), 1))
                ],
                startPoint: edge == .bottom ? .bottom : .top,
                endPoint: edge == .bottom ? .top : .bottom
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// A screen that is dark by design (play stage, roam map, City Monopoly board, channel): forces dark for the
    /// screen, its status bar and the system controls on it, whatever the device appearance.
    func cyDarkOnlyScreen() -> some View {
        environment(\.colorScheme, .dark).preferredColorScheme(.dark)
    }

    /// Design-fixture root: shows the appearance the shipping root gives this screen (`native`; nil = follow the
    /// device), unless the launch passes `--appearance light|dark` (screenshot flows).
    func cyFixtureAppearance(_ native: ColorScheme?) -> some View {
        cyApplyColorScheme(CYAppearanceArgument.requested() ?? native)
    }
}

/// `--appearance light|dark`: the fixture / screenshot-flow override of the appearance (light-mode 12-10).
enum CYAppearanceArgument {
    static func requested(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> ColorScheme? {
        guard let index = arguments.firstIndex(of: "--appearance"), arguments.indices.contains(index + 1) else { return nil }
        switch arguments[index + 1].lowercased() {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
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
    /// this subtree takes the route look (colours, radius, cut, pop-up surface). A nil look keeps the legacy look: it also
    /// clears a look inherited from a presenter (for example the 圣诞寻树 picker), so one topic's look never paints another.
    func cyThemePlay(_ look: CYThemeLook?) -> some View {
        environment(\.cyInThemePlay, look != nil).environment(\.cyThemeLook, look).cyThemeLook(look)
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
    /// SURVIVAL: frosted weather glass, one tint per sky (prototype popskin).
    case survivalFrost
    /// CYBER (城市): a transit card, matte stock with the line colour as a stripe on the leading edge.
    case transitCard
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
    let link: Color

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
            link = CYDS.Tone.link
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
        // Inside theme play a text link takes the look's accent, not the player blue.
        link = colors.readableAccent.swiftUIColor
    }

    /// Button and chip shape: a pill, or the look's radius and cut.
    var controlShape: CYLookShape {
        CYLookShape(style: look?.style, radius: look?.buttonRadius ?? CYDS.Radius.pill)
    }

    /// Card shape: 16 pt, or the look's radius and cut.
    var cardShape: CYLookShape {
        CYLookShape(style: look?.style, radius: look?.cardRadius ?? CYDS.Radius.card)
    }

    /// Modal panel shape.
    var popShape: CYLookShape {
        CYLookShape(style: look?.style, radius: look?.cardRadius ?? CYDS.Radius.sheet)
    }

    /// Floating bottom sheet shape: all four corners rounded 32, or the look's radius and cut.
    var sheetShape: CYLookShape {
        CYLookShape(style: look?.style, radius: look?.cardRadius ?? CYDS.Radius.floatingSheet)
    }

    var popKind: CYDSPopSurfaceKind {
        switch look?.style {
        case .stardust?: return .stardustGlass
        case .paper?: return .paper
        case .survival?: return .survivalFrost
        case .cyber?: return .transitCard
        case nil: return .plain
        }
    }
}

// MARK: - Glass

extension View {
    /// Apple's native glass: `.glassEffect()` (Liquid Glass) on iOS 26, `.ultraThinMaterial` before it, a solid
    /// raised fill under Reduce Transparency. For glass icon buttons, the tab bar and STARDUST surfaces.
    /// Nothing is drawn by hand: no rim, no sheen.
    func cyGlass<S: Shape>(in shape: S) -> some View {
        modifier(CYGlassModifier(shape: shape, morphID: nil, namespace: nil))
    }

    /// Glass that takes part in a morph: inside a `CYGlassMorphContainer`, shapes with a stable `id` flow into
    /// each other on iOS 26 (`glassEffectID`). Before iOS 26 it is plain `cyGlass`.
    func cyGlass<S: Shape>(in shape: S, id: String, namespace: Namespace.ID) -> some View {
        modifier(CYGlassModifier(shape: shape, morphID: id, namespace: namespace))
    }
}

/// Groups glass shapes so they blend and morph together (`GlassEffectContainer` on iOS 26; passthrough before).
struct CYGlassMorphContainer<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: CYDS.Space.x3) {
                content
            }
        } else {
            content
        }
    }
}

private struct CYGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let morphID: String?
    let namespace: Namespace.ID?

    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(CYDSSurface(look: look).raised, in: shape)
        } else if #available(iOS 26.0, *) {
            if let morphID, let namespace {
                content.glassEffect(.regular, in: shape).glassEffectID(morphID, in: namespace)
            } else {
                content.glassEffect(.regular, in: shape)
            }
        } else {
            content.background(.ultraThinMaterial, in: shape)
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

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

    /// Scheme colours. Dark = player, light = merchant. Dark values are the mini-program tokens (owner 12-11,
    /// `CYMP.Color`, design system v3 §12); the light (merchant) values are unchanged.
    enum Tone {
        /// Page background: `--cy-color-bg-page` #000 / `#F2F2F7`.
        static let bg = pair(dark: CYMP.Color.colorBgPage, light: 0xF2F2F7)
        /// Card, grouped section: `--cy-comp-card-bg` (= `--cy-color-bg-elevated`) #1C1C1E / `#FFFFFF`.
        static let card = pair(dark: CYMP.Color.colorBgElevated, light: 0xFFFFFF)
        /// Raised fill (chip, card in card): `--cy-color-bg-raised` #2A2A2C / `#E5E5EA`.
        static let raised = pair(dark: CYMP.Color.colorBgRaised, light: 0xE5E5EA)
        /// Filled / active input: `--cy-comp-field-filled-bg` (= `--cy-color-bg-surface-strong`) #3B3B3D / `#DCDCE0`.
        static let fieldFocused = pair(dark: CYMP.Color.colorBgSurfaceStrong, light: 0xDCDCE0)
        /// Error input fill: `--cy-color-status-danger-soft` rgba(229,72,77,.14) / `#FDECEC`.
        static let fieldError = pair(dark: CYMP.Color.colorStatusDangerSoft, light: 0xFDECEC)
        /// Disabled button fill: `.btn--disabled` = `--cy-bg-subtle` rgba(255,255,255,.04) / `#D1D1D6`.
        static let disabledFill = pair(dark: CYMP.Color.bgSubtle, light: 0xD1D1D6)
        /// Disabled button text: `.btn--disabled` = `--cy-text-placeholder` #9E9E9E / `#8E8E93`.
        static let disabledText = pair(dark: CYMP.Color.colorTextPlaceholder, light: 0x8E8E93)
        /// Hairline: `--cy-color-border-subtle` rgba(255,255,255,.08) / `#C6C6C8`.
        static let hairline = pair(dark: CYMP.Color.colorBorderSubtle, light: 0xC6C6C8)
        /// Primary text: `--cy-color-text-primary` #F8F8F8 / `#000`.
        static let text = pair(dark: CYMP.Color.colorTextPrimary, light: 0x000000)
        /// Secondary text: `--cy-color-text-secondary` #C7C7C7 / `#6C6C70`.
        static let text2 = pair(dark: CYMP.Color.colorTextSecondary, light: 0x6C6C70)
        /// Tertiary text (decorative, never the only carrier of meaning): `--cy-color-text-tertiary` #A8A8A8 / `#8E8E93`.
        static let text3 = pair(dark: CYMP.Color.colorTextTertiary, light: 0x8E8E93)
        /// Accent: `--cy-color-brand` / `--cy-color-action-primary-bg` #F8F8F8 on the player side, black on the
        /// merchant side. Colour is for photos, medals and data.
        static let accent = pair(dark: CYMP.Color.colorActionPrimaryBg, light: 0x000000)
        /// Text on the accent fill: `--cy-color-action-primary-fg` #0A0A0A.
        static let onAccent = pair(dark: CYMP.Color.colorActionPrimaryFg, light: 0xFFFFFF)
        /// Destructive text and icons (`已取消` / `已驳回` / `失败`): `--cy-color-status-danger` #E5484D.
        static let danger = pair(dark: CYMP.Color.colorStatusDanger, light: 0xD70015)
        /// Text link (no underline): the MP has no link hue, so it is `--cy-color-status-info` #4C86FF.
        static let link = pair(dark: CYMP.Color.colorStatusInfo, light: 0x007AFF)
        /// Info / completed / purchased status (`已完成` / `已购买` / `进行中`): `--cy-color-status-info` #4C86FF.
        static let info = pair(dark: CYMP.Color.colorStatusInfo, light: 0x007AFF)
        /// Success / approved status (`已通过` / `已核销` / `在线`): `--cy-color-status-success` #22C55E.
        static let success = pair(dark: CYMP.Color.colorStatusSuccess, light: 0x248A3D)
        /// Warning / pending / review-needed status (`未通过` / `待审核` / `即将过期`): `--cy-color-status-warning` #D58300.
        static let warning = pair(dark: CYMP.Color.colorStatusWarning, light: 0xB25000)
        /// Neutral status (`已结束` / `草稿` / `已过期`): `--cy-color-text-tertiary` #A8A8A8 (MP `.tag--mono`).
        static let neutral = pair(dark: CYMP.Color.colorTextTertiary, light: 0x6C6C70)
        /// Scrim under a modal: `--cy-color-overlay` rgba(0,0,0,.56).
        static let scrim = CYMP.Color.colorOverlay.swiftUIColor
        /// Text and icons laid on media that stays dark in both appearances (photo, game board, map chrome, a dark
        /// look), always over `mediaScrim` / `cyMediaScrim(_:)`. On a Tone surface use `text` instead (light-mode 12-10).
        /// `--cy-comp-photo-card-fg` #FFF.
        static let onMedia = pair(dark: 0xFFFFFF, light: 0xFFFFFF)
        /// Secondary text on media: `--cy-comp-photo-card-muted` rgba(255,255,255,.82).
        static let onMedia2 = pair(dark: 0xFFFFFF, light: 0xFFFFFF).opacity(CYMP.Color.compPhotoCardMuted.a)
        /// The dark backing under `onMedia` text, the same in both appearances.
        static let mediaScrim = Color.black.opacity(0.6)

        private static func pair(dark: UInt32, light: UInt32) -> Color {
            CYColor.dynamic(light: CYRGB(hex: light), dark: CYRGB(hex: dark))
        }

        private static func pair(dark: CYRGB, light: UInt32) -> Color {
            CYColor.dynamic(light: CYRGB(hex: light), dark: dark)
        }
    }

    // MARK: Spacing (mini-program 8 rpx grid; `CYMP.Length`, rpx x screenWidth / 750)

    enum Space {
        /// `--cy-space-1` 8 rpx (4 pt on a 375 pt screen).
        static var x1: CGFloat { CYMP.Length.space1 }
        /// `--cy-space-2` 16 rpx.
        static var x2: CGFloat { CYMP.Length.space2 }
        /// `--cy-space-3` 24 rpx.
        static var x3: CGFloat { CYMP.Length.space3 }
        /// `--cy-space-4` 32 rpx.
        static var x4: CGFloat { CYMP.Length.space4 }
        /// 40 rpx: the MP has no token between `--cy-space-4` and `--cy-space-5`; the step is kept on the rpx grid.
        static var x5: CGFloat { CYMP.rpx(40) }
        /// `--cy-space-5` 48 rpx.
        static var x6: CGFloat { CYMP.Length.space5 }
        /// `--cy-space-6` 64 rpx.
        static var x8: CGFloat { CYMP.Length.space6 }
        /// Page side gutter: `--cy-page-x` 32 rpx.
        static var pageX: CGFloat { CYMP.Length.pageX }
        /// Gap between two grouped sections: `--cy-space-5` 48 rpx.
        static var section: CGFloat { CYMP.Length.space5 }
    }

    // MARK: Radius

    enum Radius {
        /// Card and grouped section: `--cy-comp-card-radius` (= `--cy-radius-lg`) 32 rpx.
        static var card: CGFloat { CYMP.Length.compCardRadius }
        /// Field, thumbnail, card in card: `--cy-radius-md` 24 rpx.
        static var inner: CGFloat { CYMP.Length.radiusMd }
        /// Centred modal and bottom sheet top corners: `--cy-comp-sheet-radius` 24 px.
        static var sheet: CGFloat { CYMP.Length.compSheetRadius }
        /// Floating bottom sheet (`--cy-comp-sheet-float-radius-top` 48 rpx; the bottom follows the screen corner).
        static var floatingSheet: CGFloat { CYMP.Length.compSheetFloatRadiusTop }
        /// In-page button: `--cy-comp-btn-radius` (= `--cy-radius-md`) 24 rpx. Bottom bars use `pill`.
        static var button: CGFloat { CYMP.Length.compBtnRadius }
        /// Anchored popover menu: `--cy-comp-popover-radius` 28 rpx.
        static var popover: CGFloat { CYMP.Length.compPopoverRadius }
        /// Buttons in a bottom bar, chips, tags, toasts (`--cy-radius-pill`, drawn as a capsule).
        static let pill: CGFloat = 999
    }

    // MARK: Sizes

    enum Size {
        /// Button height: `--cy-btn-h` 88 rpx (a minimum; Dynamic Type grows it).
        static var button: CGFloat { CYMP.Length.btnH }
        /// Chip, small grey text pill: `--cy-btn-h-sm` 64 rpx.
        static var chip: CGFloat { CYMP.Length.btnHSm }
        /// Segmented track: `--cy-btn-h` 88 rpx.
        static var control: CGFloat { CYMP.Length.btnH }
        /// Floating bottom sheet: margin from both sides and the bottom (`--cy-comp-sheet-float-inset` 24 rpx).
        static var sheetInset: CGFloat { CYMP.Length.compSheetFloatInset }
        /// Tab bar height (an item is `--cy-btn-h` 88 rpx plus `--cy-space-2` above and below), and the bottom
        /// space a tab root keeps free for it (`--cy-tabbar-h` 104 rpx + `--cy-float-gap` 24 rpx).
        static var tabBar: CGFloat { CYMP.Length.btnH + CYMP.Length.space2 }
        static var tabBarClearance: CGFloat { CYMP.rpx(104) + CYMP.Length.floatGap }
        /// Round glass icon button: `--cy-comp-icon-pair-standard-circle` 88 rpx.
        static var glassIcon: CGFloat { CYMP.Length.compIconPairStandardCircle }
        /// Minimum touch target: `--cy-comp-icon-pair-standard-hit` 88 rpx.
        static var touch: CGFloat { max(CYMP.Length.compIconPairStandardHit, 44) }
        /// List row minimum height: `--cy-comp-cell-min-h` 96 rpx.
        static var row: CGFloat { CYMP.Length.compCellMinH }
        /// Hairline thickness: 1 rpx.
        static var hairline: CGFloat { CYMP.rpx(1) }
        /// Grab bar.
        static let grabWidth: CGFloat = 36
        static let grabHeight: CGFloat = 5
        /// Centred modal: `.mo__card` 640 rpx.
        static var modalMaxWidth: CGFloat { CYMP.rpx(640) }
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
    /// The mini-program glass (owner 12-11, v3 §12): `--cy-color-bg-glass` rgba(28,28,30,.82) over a backdrop blur,
    /// the same on every iOS version (no Liquid Glass refraction), the solid elevated fill under Reduce
    /// Transparency. For glass icon buttons, the tab bar and STARDUST surfaces. No rim, no sheen.
    func cyGlass<S: Shape>(in shape: S) -> some View {
        modifier(CYGlassModifier(shape: shape, morphID: nil, namespace: nil))
    }

    /// Glass that takes part in a morph. The MP glass has no morph: the shapes keep the id for callers and animate
    /// with the surrounding layout.
    func cyGlass<S: Shape>(in shape: S, id: String, namespace: Namespace.ID) -> some View {
        modifier(CYGlassModifier(shape: shape, morphID: id, namespace: namespace))
    }
}

/// Groups glass shapes. The MP glass is a flat tint, so this is a passthrough (kept for its call sites).
struct CYGlassMorphContainer<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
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
        } else {
            content.background { CYMPGlassFill(shape: shape) }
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

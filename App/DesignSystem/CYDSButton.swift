import SwiftUI

// G11 design system: the ONE button implementation and the round glass icon button.
//
// Buttons (owner verdict 2026-12-01, DESIGN-SYSTEM.md §6.1): ONE size, 52 pt, pill, full width or an equal-width
// pair. Kinds: primary (white / black), secondary (#2C2C2E / white), destructive (red text) and the text link
// (system blue, no underline). Inside theme play: the look's radius and cut, no stroke. Small top-right text
// actions are the grey `CYTextPill`. `CYButton`, `CYPillButton` and the `CY*ButtonStyle` family all draw through
// `CYDSButtonStyle`; no other button shape or size exists.

extension CYButtonSize {
    /// Visual height: `--cy-btn-h` 88 rpx (a minimum).
    var height: CGFloat { CYDS.Size.button }

    /// `--cy-btn-pad-x` 40 rpx.
    var sidePadding: CGFloat { CYMP.Length.btnPadX }

    var textStyle: CYTextStyle { .button }
}

/// Fill and label colours of one button kind on one surface.
struct CYDSButtonColors {
    let label: Color
    let fill: Color
    let border: Color

    init(kind: CYButtonVariant, surface: CYDSSurface, isDisabled: Bool = false) {
        let inLook = surface.look != nil
        // §6.7: theme play buttons carry no outline.
        border = .clear
        // Mini-program `cy-btn` (owner 12-11): primary #F8F8F8 / #0A0A0A, secondary
        // `--cy-color-action-secondary-bg` rgba(255,255,255,.08) / `--cy-comp-btn-secondary-fg` #C7C7C7,
        // danger a solid `--cy-color-action-danger-bg` #D0323B with white text, disabled placeholder on bg-subtle.
        switch kind {
        case .primary:
            if isDisabled && !inLook {
                label = CYDS.Tone.disabledText
                fill = CYDS.Tone.disabledFill
            } else {
                label = surface.onAccent
                fill = surface.accent
            }
        case .secondary:
            label = inLook ? surface.text : CYDSButtonColors.secondaryLabel
            fill = inLook ? surface.text.opacity(0.1) : CYDSButtonColors.secondaryFill
        case .destructive:
            label = inLook ? surface.danger : CYDSButtonColors.dangerLabel
            fill = inLook ? surface.text.opacity(0.1) : CYDSButtonColors.dangerFill
        case .text:
            // Text link: system blue, no underline, no fill.
            label = surface.link
            fill = .clear
        }
    }
}

extension CYDSButtonColors {
    static let secondaryFill = CYColor.dynamic(light: CYRGB(hex: 0xE5E5EA), dark: CYMP.Color.colorActionSecondaryBg)
    static let secondaryLabel = CYColor.dynamic(light: CYRGB(hex: 0x000000), dark: CYMP.Color.compBtnSecondaryFg)
    static let dangerFill = CYColor.dynamic(light: CYMP.Color.colorActionDangerBg, dark: CYMP.Color.colorActionDangerBg)
    static let dangerLabel = CYColor.dynamic(light: CYMP.Color.colorActionDangerFg, dark: CYMP.Color.colorActionDangerFg)
    /// `.btn--primary.btn--press`: the pressed primary fill is `--cy-color-text-secondary` #C7C7C7.
    static let primaryPressedFill = CYColor.dynamic(light: CYRGB(hex: 0x33363C), dark: CYMP.Color.colorTextSecondary)
}

/// The one button style. Use `CYButton` in views; this type exists for `Button { } label: { }` call sites,
/// `NavigationLink`, `Menu` and `ShareLink` labels that must stay their own control.
struct CYDSButtonStyle: ButtonStyle {
    var kind: CYButtonVariant = .primary
    var size: CYButtonSize = .l
    var fullWidth: Bool = true
    var isLoading: Bool = false

    init(
        kind: CYButtonVariant = .primary,
        size: CYButtonSize = .l,
        fullWidth: Bool = true,
        isLoading: Bool = false
    ) {
        self.kind = kind
        self.size = size
        self.fullWidth = fullWidth
        self.isLoading = isLoading
    }

    init(
        kind: CYButtonVariant = .primary,
        size: CYButtonSize = .l,
        fullWidth: Bool = true,
        busy: Bool
    ) {
        self.kind = kind
        self.size = size
        self.fullWidth = fullWidth
        self.isLoading = busy
    }

    func makeBody(configuration: Configuration) -> some View {
        CYDSButtonBody(
            configuration: configuration,
            kind: kind,
            size: size,
            fullWidth: fullWidth,
            isLoading: isLoading
        )
    }
}

extension ButtonStyle where Self == CYDSButtonStyle {
    /// `.buttonStyle(.cy(.secondary))`. The size argument is kept for v1 call sites; there is one size.
    static func cy(
        _ kind: CYButtonVariant = .primary,
        _ size: CYButtonSize = .l,
        fullWidth: Bool = true,
        isLoading: Bool = false
    ) -> CYDSButtonStyle {
        CYDSButtonStyle(kind: kind, size: size, fullWidth: fullWidth, isLoading: isLoading)
    }

    /// `.buttonStyle(.cy(.primary, busy: isSubmitting))`. In-place centered spinner keeping exact 52pt height & fill.
    static func cy(
        _ kind: CYButtonVariant = .primary,
        _ size: CYButtonSize = .l,
        fullWidth: Bool = true,
        busy: Bool
    ) -> CYDSButtonStyle {
        CYDSButtonStyle(kind: kind, size: size, fullWidth: fullWidth, isLoading: busy)
    }
}

struct CYDSButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: CYButtonVariant
    let size: CYButtonSize
    let fullWidth: Bool
    let isLoading: Bool

    @Environment(\.cyThemeLook) private var look
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.cyMPBottomBar) private var inBottomBar
    @QuestifyReduceMotion private var reduceMotion

    /// Press response (MP `--cy-comp-pill-btn-press`): a pill in a bottom bar squashes to 1.02 wide by 0.95 tall
    /// in 80 ms and releases on the standard spring; every other button keeps the even 0.97 dip.
    private var squashes: Bool { kind == .primary && inBottomBar }

    /// MP shape: `--cy-comp-btn-radius` (24 rpx) in a page, `--cy-comp-bottom-btn-radius` (pill) in a bottom bar;
    /// the look's radius and cut inside theme play.
    private func buttonShape(for surface: CYDSSurface) -> CYLookShape {
        guard surface.look == nil else { return surface.controlShape }
        return CYLookShape(style: nil, radius: inBottomBar ? CYDS.Radius.pill : CYDS.Radius.button)
    }

    private func pressScale(_ pressed: Bool) -> CGSize {
        guard pressed && !reduceMotion else { return CGSize(width: 1, height: 1) }
        return squashes ? CGSize(width: 1.02, height: 0.95) : CGSize(width: 0.97, height: 0.97)
    }

    private func pressAnimation(_ pressed: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        guard squashes else { return CYMotion.press }
        return pressed ? CYMotion.pressIn : CYMotion.Strength.standard.animation
    }

    var body: some View {
        let surface = CYDSSurface(look: look)
        let isVisuallyDisabled = !isEnabled && !isLoading
        let colors = CYDSButtonColors(kind: kind, surface: surface, isDisabled: isVisuallyDisabled)
        let shape = buttonShape(for: surface)
        let pressed = configuration.isPressed && !isLoading && isEnabled
        let fill = (pressed && kind == .primary && surface.look == nil && !isVisuallyDisabled) ? CYDSButtonColors.primaryPressedFill : colors.fill
        let isLink = kind == .text
        let usesRevolutDisabled = kind == .primary && isVisuallyDisabled && surface.look == nil
        let disabledOpacity: Double = (isVisuallyDisabled && !usesRevolutDisabled) ? 0.4 : 1
        return label(colors: colors)
            .padding(.horizontal, isLink && !fullWidth ? 0 : size.sidePadding)
            // Large Dynamic Type wraps the label and the pill grows; the height is a minimum.
            .padding(.vertical, CYDS.Space.x1)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            // A text link is text: 44 pt touch target. Every other kind is the 52 pt pill.
            .frame(minHeight: isLink ? CYDS.Size.touch : size.height)
            .background(fill, in: shape)
            .contentShape(Rectangle())
            .opacity(disabledOpacity)
            // The squash is the primary's feedback; it dims only where it cannot move (Reduce Motion).
            .opacity(pressed && (!squashes || reduceMotion) ? 0.82 : 1)
            .scaleEffect(pressScale(pressed))
            .animation(pressAnimation(pressed), value: pressed)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: isVisuallyDisabled)
    }

    private func label(colors: CYDSButtonColors) -> some View {
        ZStack {
            configuration.label
                .cyText(size.textStyle, weight: kind == .text ? .medium : (kind == .primary ? .bold : .semibold))
                .fontDesign(look?.buttonDesign ?? .default)
                .tracking(look?.buttonTracking(primary: kind == .primary) ?? 0)
                .multilineTextAlignment(.center)
                .opacity(isLoading ? 0 : 1)
            if isLoading {
                ProgressView()
                    .tint(colors.label)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(colors.label)
    }
}

// MARK: - Round glass icon button

/// Round glass icon button (MP nav back pill: 64 rpx glass circle in an 88 rpx target) for close / more / share over photos and maps, and for the top-right actions
/// of a first-level page. Apple's native glass (`cyGlass`): Liquid Glass on iOS 26, material before it.
/// The glass back button of an overlay nav bar is `CYHeroBackButton` (same artwork, system back behaviour).
struct CYGlassIconButton: View {
    private let systemImage: String
    private let label: LocalizedStringKey
    private let action: () -> Void

    /// `label` is the VoiceOver name (the button shows only the symbol).
    init(systemImage: String, label: LocalizedStringKey, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = label
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            CYGlassIconLabel(systemImage: systemImage)
        }
        .buttonStyle(CYGlassIconPressStyle())
        .accessibilityLabel(Text(label))
    }
}

extension CYGlassIconButton {
    /// Close ✕ (full-screen flows and overlays).
    static func close(action: @escaping () -> Void) -> CYGlassIconButton {
        CYGlassIconButton(systemImage: "xmark", label: "action.close", action: action)
    }
}

/// The artwork alone, for a `NavigationLink`, `Menu` or `ShareLink` label.
struct CYGlassIconLabel: View {
    let systemImage: String

    @Environment(\.cyThemeLook) private var look

    var body: some View {
        let surface = CYDSSurface(look: look)
        return Image(systemName: systemImage)
            .cyText(.label, weight: .semibold)
            .foregroundStyle(surface.text)
            // MP `.nav__back-inner--pill`: a 64 rpx glass circle centred in the 88 rpx touch target.
            .frame(width: CYMP.Length.compNavBackSize, height: CYMP.Length.compNavBackSize)
            .cyGlass(in: Circle())
            .frame(width: CYDS.Size.glassIcon, height: CYDS.Size.glassIcon)
            .contentShape(Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - Small grey text pill

/// The small grey text pill for a top-right text action ("清除", "完成"), as in the reference app's Clear / Done.
/// 32 pt pill in a 44 pt touch target. It is not a button size: page and sheet actions are `CYButton`.
struct CYTextPill: View {
    private let title: LocalizedStringKey
    private let action: () -> Void

    @Environment(\.cyThemeLook) private var look
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        let surface = CYDSSurface(look: look)
        return Button(action: action) {
            Text(title)
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(surface.text)
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.chip)
                .background(surface.raised, in: Capsule())
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
                .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(CYGlassIconPressStyle())
    }
}

/// The same 44 pt glass circle as a style, for a control whose label another view owns (a `Button`, `Menu` or
/// `NavigationLink` with a symbol label handed in by the caller). `.buttonStyle(.cyGlassIcon)`.
struct CYGlassIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CYGlassIconStyleBody(configuration: configuration)
    }
}

extension ButtonStyle where Self == CYGlassIconButtonStyle {
    static var cyGlassIcon: CYGlassIconButtonStyle { CYGlassIconButtonStyle() }
}

private struct CYGlassIconStyleBody: View {
    let configuration: ButtonStyleConfiguration

    @Environment(\.cyThemeLook) private var look
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let surface = CYDSSurface(look: look)
        let side = CYDS.Size.glassIcon
        return configuration.label
            .labelStyle(.iconOnly)
            .cyText(.label, weight: .semibold)
            .foregroundStyle(surface.text)
            .frame(width: CYMP.Length.compNavBackSize, height: CYMP.Length.compNavBackSize)
            .cyGlass(in: Circle())
            .frame(width: side, height: side)
            .contentShape(Circle())
            .opacity(isEnabled ? 1 : 0.4)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

private struct CYGlassIconPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

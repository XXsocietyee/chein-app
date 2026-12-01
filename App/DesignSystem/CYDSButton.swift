import SwiftUI

// G11 design system: the ONE button implementation and the round glass icon button.
//
// Buttons: exactly 3 sizes (L 52 pt, M 44 pt, S 32 pt) and 4 kinds (primary, secondary, destructive, text).
// Pill-shaped; inside theme play the look's radius and cut. Full-width L for the page primary, M in sheets and
// cards, S in rows and chips. `CYButton`, `CYPillButton` and the `CY*ButtonStyle` family all draw through
// `CYDSButtonStyle`; no other button shape or size exists.

extension CYButtonSize {
    /// Visual height: 52 / 44 / 32.
    var height: CGFloat {
        switch self {
        case .l: return CYDS.Size.buttonL
        case .m: return CYDS.Size.buttonM
        case .s: return CYDS.Size.buttonS
        }
    }

    var sidePadding: CGFloat {
        switch self {
        case .l: return CYDS.Space.x6
        case .m: return CYDS.Space.x5
        case .s: return CYDS.Space.x3
        }
    }

    var textStyle: CYTextStyle {
        switch self {
        case .l: return .button
        case .m: return .label
        case .s: return .meta
        }
    }
}

/// Fill and label colours of one button kind on one surface.
struct CYDSButtonColors {
    let label: Color
    let fill: Color
    let border: Color

    init(kind: CYButtonVariant, surface: CYDSSurface) {
        let inLook = surface.look != nil
        switch kind {
        case .primary:
            label = surface.onAccent
            fill = surface.accent
            border = .clear
        case .secondary:
            label = surface.text
            fill = inLook ? surface.text.opacity(0.07) : surface.raised
            border = inLook ? surface.hairline : .clear
        case .destructive:
            label = surface.danger
            fill = inLook ? surface.text.opacity(0.07) : surface.raised
            border = inLook ? surface.hairline : .clear
        case .text:
            label = inLook ? surface.text2 : surface.text
            fill = .clear
            border = .clear
        }
    }
}

/// The one button style. Use `CYButton` in views; this type exists for `Button { } label: { }` call sites,
/// `NavigationLink`, `Menu` and `ShareLink` labels that must stay their own control.
struct CYDSButtonStyle: ButtonStyle {
    var kind: CYButtonVariant = .primary
    var size: CYButtonSize = .l
    var fullWidth: Bool = true
    var isLoading: Bool = false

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
    /// `.buttonStyle(.cy(.secondary, .m))`
    static func cy(
        _ kind: CYButtonVariant = .primary,
        _ size: CYButtonSize = .l,
        fullWidth: Bool = true,
        isLoading: Bool = false
    ) -> CYDSButtonStyle {
        CYDSButtonStyle(kind: kind, size: size, fullWidth: fullWidth, isLoading: isLoading)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let surface = CYDSSurface(look: look)
        let colors = CYDSButtonColors(kind: kind, surface: surface)
        let shape = surface.controlShape
        let pressed = configuration.isPressed && !isLoading
        return label(colors: colors)
            .padding(.horizontal, size.sidePadding)
            // Large Dynamic Type wraps the label and the pill grows; the height is a minimum.
            .padding(.vertical, CYDS.Space.x1)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(minHeight: size.height)
            .background(colors.fill, in: shape)
            .overlay(shape.strokeBorder(colors.border, lineWidth: CYDS.Size.hairline))
            // S is 32 pt tall; the touch target stays 44 pt.
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
            .opacity(pressed ? 0.7 : 1)
            .scaleEffect(pressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: pressed)
    }

    private func label(colors: CYDSButtonColors) -> some View {
        ZStack {
            configuration.label
                .cyText(size.textStyle, weight: .semibold)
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

/// 44 pt round glass icon button for close / more / share over photos and maps, and for the top-right actions
/// of a first-level page. Material background; a solid fill under Reduce Transparency.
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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let surface = CYDSSurface(look: look)
        return Image(systemName: systemImage)
            .cyText(.label, weight: .semibold)
            .foregroundStyle(surface.text)
            .frame(width: CYDS.Size.glassIcon, height: CYDS.Size.glassIcon)
            .background { fill(surface: surface) }
            .overlay(Circle().strokeBorder(surface.text.opacity(0.14), lineWidth: CYDS.Size.hairline))
            .contentShape(Circle())
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func fill(surface: CYDSSurface) -> some View {
        if reduceTransparency {
            Circle().fill(surface.raised)
        } else {
            Circle().fill(.ultraThinMaterial)
        }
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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let surface = CYDSSurface(look: look)
        let side = CYDS.Size.glassIcon
        return configuration.label
            .labelStyle(.iconOnly)
            .cyText(.label, weight: .semibold)
            .foregroundStyle(surface.text)
            .frame(width: side, height: side)
            .background { fill(surface: surface) }
            .overlay(Circle().strokeBorder(surface.text.opacity(0.14), lineWidth: CYDS.Size.hairline))
            .contentShape(Circle())
            .opacity(isEnabled ? 1 : 0.4)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }

    @ViewBuilder
    private func fill(surface: CYDSSurface) -> some View {
        if reduceTransparency {
            Circle().fill(surface.raised)
        } else {
            Circle().fill(.ultraThinMaterial)
        }
    }
}

private struct CYGlassIconPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

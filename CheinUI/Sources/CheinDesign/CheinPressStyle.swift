import SwiftUI

// Kits lane (12-17) — Apple-feel finding 4: press state on touch-down, not tap-up.
// A ButtonStyle's `isPressed` turns true the moment the finger lands, so the row / card / pill reacts at once
// (CheinMotion.press), and springs back with CheinMotion.pop when the finger lifts or slides off.

/// Press feedback for custom tappable rows, cards and pills. Wrap the content in a `Button` and apply
/// `.buttonStyle(.cheinRow)`, `.buttonStyle(.cheinCard)` or `.buttonStyle(.cheinPill)`.
public struct CheinPressStyle: ButtonStyle {
    public enum Variant: Sendable, Equatable {
        /// List rows: dim on press, no scale (rows are full width; scaling them looks wobbly).
        case row
        /// Cards: scale to 0.97 with a slight dim.
        case card
        /// Pills / chips / small capsule buttons: scale to 0.96 and a light impact on press.
        case pill
    }

    private let variant: Variant
    private let haptic: Bool

    /// - Parameters:
    ///   - variant: row (dim), card (0.97), pill (0.96 + light haptic).
    ///   - haptic: `.light` impact on touch-down. Defaults to `true` for `.pill`, `false` otherwise.
    public init(_ variant: Variant, haptic: Bool? = nil) {
        self.variant = variant
        self.haptic = haptic ?? (variant == .pill)
    }

    public func makeBody(configuration: Configuration) -> some View {
        CheinPressBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            variant: variant,
            haptic: haptic
        )
    }
}

extension ButtonStyle where Self == CheinPressStyle {
    /// Row press: dim on touch-down.
    public static var cheinRow: CheinPressStyle { CheinPressStyle(.row) }
    /// Card press: 0.97 scale on touch-down.
    public static var cheinCard: CheinPressStyle { CheinPressStyle(.card) }
    /// Pill press: 0.96 scale + light impact on touch-down.
    public static var cheinPill: CheinPressStyle { CheinPressStyle(.pill) }
}

private struct CheinPressBody: View {
    let label: ButtonStyleConfiguration.Label
    let isPressed: Bool
    let variant: CheinPressStyle.Variant
    let haptic: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var pressDowns: Int = 0

    private var pressedScale: CGFloat {
        switch variant {
        case .row: return 1
        case .card: return 0.97
        case .pill: return 0.96
        }
    }

    private var pressedOpacity: Double {
        switch variant {
        case .row: return 0.55
        case .card: return 0.9
        case .pill: return 0.85
        }
    }

    var body: some View {
        let pressed: Bool = isPressed && isEnabled
        label
            .contentShape(Rectangle())
            .opacity(pressed ? pressedOpacity : 1)
            // Reduce Motion: keep the dim (it is not motion), drop the scale.
            .scaleEffect(pressed && !reduceMotion ? pressedScale : 1)
            .animation(pressed ? CheinMotion.press : CheinMotion.pop, value: pressed)
            .onChange(of: pressed) { _, newValue in
                if newValue && haptic {
                    pressDowns += 1
                }
            }
            .cheinHaptic(.light, trigger: pressDowns)
    }
}

/// The press of the kit's capsules and circles: a small scale. Reduce Motion: a dim instead; `dims: false` where the
/// button already dims.
struct CheinPressScale: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isPressed: Bool
    let scale: CGFloat
    var dims = true

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed && !reduceMotion ? scale : 1)
            .opacity(isPressed && reduceMotion && dims ? CheinButton.pressedOpacity : 1)
            .animation(CheinMotion.press, value: isPressed)
    }
}

#Preview("Press · row") {
    VStack(spacing: 0) {
        ForEach(0..<3, id: \.self) { index in
            Button(action: {}) {
                HStack {
                    Text("Row \(index + 1)")
                        .font(.chein(.body))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(height: CheinSpace.rowHeight)
            }
            .buttonStyle(.cheinRow)
        }
    }
    .foregroundStyle(CheinColor.textPrimary)
    .frame(maxHeight: .infinity)
    .background(CheinColor.ground)
}

#Preview("Press · card") {
    Button(action: {}) {
        VStack(alignment: .leading, spacing: 6) {
            Text("Card").font(.chein(.title3, weight: .semibold))
            Text("Scales to 0.97 on touch-down").font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
        .padding(18)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
    .buttonStyle(.cheinCard)
    .foregroundStyle(CheinColor.textPrimary)
    .padding(CheinSpace.side)
    .frame(maxHeight: .infinity)
    .background(CheinColor.ground)
}

#Preview("Press · pill + disabled") {
    HStack(spacing: 10) {
        Button(action: {}) {
            Text("Follow")
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(.cheinPill)
        Button(action: {}) {
            Text("Disabled")
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(CheinColor.primaryFill.opacity(0.4), in: Capsule())
        }
        .buttonStyle(.cheinPill)
        .disabled(true)
    }
    .font(.chein(.subhead, weight: .semibold))
    .foregroundStyle(CheinColor.primaryText)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(CheinColor.ground)
}

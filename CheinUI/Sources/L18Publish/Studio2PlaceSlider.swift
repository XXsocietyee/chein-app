import CheinDesign
import SwiftUI

/// 到达范围: one solid bar with the name inside on the left and the value inside on the right (spec `.es`).
/// Drag anywhere on it; the white fill follows. Past an end it stretches a little and springs back on release
/// (not under Reduce Motion). A light haptic marks each end. VoiceOver: adjustable, 10 m per swipe.
/// Custom because the system `Slider` has no room for a label and value inside its track (listed under "Needs from the kit").
struct Studio2PlaceSlider: View {
    @Binding var value: Int
    var label: String
    var unit: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    /// `.es`: a 50 pt bar; the nearest token is the 52 pt call-to-action height, scaled with Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var minHeight: CGFloat = CheinSpace.cta
    @State private var width: CGFloat = 0
    @State private var stretch: CGFloat = 1
    @State private var shift: CGFloat = 0
    @State private var endTick = 0
    @State private var dragging = false

    private var valueText: String { "\(value) \(unit)" }

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Text(label)
            Spacer(minLength: CheinRadius.xs)
            Text(valueText)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .font(.chein(.subhead, weight: .semibold))
        .foregroundStyle(palette.textPrimary)
        .padding(.horizontal, CheinFormMetrics.fieldInset)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: minHeight)
        .background(alignment: .leading) {
            RoundedRectangle(cornerRadius: minHeight / 2, style: .continuous)
                .fill(palette.surface)
                .shadow(color: palette.textPrimary.opacity(0.08), radius: 4, y: 2)
                .overlay(RoundedRectangle(cornerRadius: minHeight / 2, style: .continuous).strokeBorder(palette.separator, lineWidth: 1))
                .frame(width: max(0, width * CGFloat(Studio2PlaceRadius.fill(value))))
        }
        .background(palette.secondaryButton, in: RoundedRectangle(cornerRadius: minHeight / 2, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: minHeight / 2, style: .continuous))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .scaleEffect(x: stretch, y: 1)
        .offset(x: shift)
        .contentShape(RoundedRectangle(cornerRadius: minHeight / 2, style: .continuous))
        .gesture(drag)
        .cheinHaptic(.light, trigger: endTick)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: set(Studio2PlaceRadius.stepped(value, up: true))
            case .decrement: set(Studio2PlaceRadius.stepped(value, up: false))
            @unknown default: break
            }
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { g in
                guard width > 0 else { return }
                dragging = true
                let f = Double(g.location.x / width)
                set(Studio2PlaceRadius.value(atBarFraction: f))
                guard !reduceMotion else { return }
                let s = Studio2PlaceRadius.stretch(overshoot: Studio2PlaceRadius.overshoot(atBarFraction: f))
                stretch = CGFloat(s.scale)
                shift = CGFloat(s.offset)
            }
            .onEnded { _ in
                dragging = false
                guard stretch != 1 || shift != 0 else { return }
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                    stretch = 1
                    shift = 0
                }
            }
    }

    private func set(_ next: Int) {
        guard next != value else { return }
        value = next
        if Studio2PlaceRadius.isAtEnd(next) { endTick += 1 }
    }
}

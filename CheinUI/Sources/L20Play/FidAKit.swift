import CheinDesign
import SwiftUI

// Worker A helpers for the kit gallery and the place challenge.
// Prototype classes: .gameplay-opt (+ .sel / .ok / .bad shake), .gameplay-verdict pop, .gameplay-rise,
// .gameplay-hint, GP.pill, busy buttons (spinner while the mock request runs).

enum FidAOptionMark {
    case idle, selected, correct, wrong
}

/// `.gameplay-opt`: 52pt row, round badge, 1.5pt border; selected = white border + filled badge,
/// correct = green, wrong = red with a shake.
struct FidAOption: View {
    @Environment(\.cheinLang) private var optionLang
    let label: String
    var labelEn: String?
    var badge: String?
    var system: String?
    var mark: FidAOptionMark = .idle
    var minHeight: CGFloat = CheinSpace.cta
    var align: Alignment = .leading
    let action: () -> Void
    @State private var shake: CGFloat = 0
    /// The disc grows with the text up to the hit size, so its letter stays inside at the largest text sizes.
    @ScaledMetric(relativeTo: .caption) private var disc: CGFloat = CheinSpace.titleToContent

    @ViewBuilder var body: some View {
        Tap(action: action, haptic: .selection) {
            HStack(spacing: CheinSpace.cardGap) {
                if badge != nil || system != nil {
                    ZStack {
                        Circle()
                            .fill(mark == .idle ? Color.clear : stroke)
                        Circle()
                            .stroke(mark == .idle ? CheinColor.textTertiary : stroke, lineWidth: CheinRadius.xs / 4)
                        if let badge {
                            Text(badge)
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(mark == .idle ? CheinColor.textSecondary : CheinColor.primaryText)
                        } else if let system {
                            Image(systemName: system)
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(mark == .idle ? CheinColor.textSecondary : CheinColor.primaryText)
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .frame(width: min(disc, CheinHit.minimum), height: min(disc, CheinHit.minimum))
                }
                Txt(label, en: labelEn)
                if align == .leading { Spacer(minLength: 0) }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: align)
            .background(fill, in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s)
                    .stroke(stroke, lineWidth: CheinRadius.xs * 0.1875)
            }
            .contentShape(CheinRadius.continuous(CheinRadius.s))
            .modifier(FidAShake(amount: shake))
        }
        .accessibilityAddTraits(mark == .selected ? .isSelected : [])
        // The answer's state in words, not a symbol.
        .accessibilityValue(Text(mark == .correct ? CheinCopy(zh: "正确", en: "Correct").text(optionLang)
                                 : (mark == .wrong ? CheinCopy(zh: "错误", en: "Wrong").text(optionLang) : "")))
        .animation(CheinMotion.glass, value: mark)
        .onChange(of: mark) { _, next in
            guard next == .wrong else { return }
            shake = 0
            withAnimation(CheinMotion.pop) { shake = 1 }
        }
    }

    private var stroke: Color {
        switch mark {
        case .idle: return CheinColor.secondaryFill
        case .selected: return CheinColor.textPrimary
        case .correct: return CheinColor.success
        case .wrong: return CheinColor.destructive
        }
    }

    private var fill: Color {
        switch mark {
        case .correct: return CheinColor.success.opacity(0.14)
        case .wrong: return CheinColor.destructive.opacity(0.12)
        default: return CheinColor.surface
        }
    }
}

/// `@keyframes gameplay-shake`: ±6pt, two swings.
struct FidAShake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let swing = amount >= 1 || amount <= 0 ? 0 : sin(amount * .pi * 4) * CheinRadius.xs * 0.75
        return ProjectionTransform(CGAffineTransform(translationX: swing, y: 0))
    }
}

/// `GP.pill` gold / green.
struct FidAPill: View {
    let text: String
    var en: String?
    var role: Ink = .warning

    @ViewBuilder var body: some View {
        Txt(text, en: en, style: .footnote, weight: .semibold, role: role)
            .padding(.horizontal, CheinSpace.cardGap)
            .frame(minHeight: CheinSpace.titleToContent + CheinRadius.xs)
            .background(role.color.opacity(0.16), in: Capsule())
    }
}

/// `.gameplay-hint`: soft yellow box.
struct FidAHint: View {
    let text: String
    var en: String?

    @ViewBuilder var body: some View {
        Txt(text, en: en, style: .footnote, role: .warning)
            .padding(CheinSpace.cardGap)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.warning.opacity(0.1), in: CheinRadius.continuous(CheinRadius.s))
            .transition(.opacity.combined(with: .move(edge: .top)))
    }
}

/// `.gameplay-rise`: 24pt up + fade with the spring. Reduce Motion fades only.
struct FidARise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduce ? 0 : CheinSpace.titleToContent)
            .onAppear {
                withAnimation(reduce ? CheinMotion.glass : CheinMotion.push) { shown = true }
            }
    }
}

/// `.gameplay-verdict` pop: scale 0.6 → 1 with the spring.
struct FidAPop: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduce ? 1 : 0.6)
            .onAppear {
                withAnimation(reduce ? CheinMotion.glass : CheinMotion.pop) { shown = true }
            }
    }
}

extension View {
    func fidARise() -> some View { modifier(FidARise()) }
    func fidAPop() -> some View { modifier(FidAPop()) }
}

/// A capsule button that shows a spinner while its mock request runs (`.btn.busy`).
struct FidABusyButton: View {
    @Environment(\.cheinLang) private var lang
    let title: String
    var en: String?
    var kind: CheinButton.Kind = .primary
    var busy: Bool
    var enabled: Bool = true
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    @ViewBuilder var body: some View {
        Button {
            guard !busy, enabled else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text((en == nil ? L20Copy.s(title) : L20Copy.both(title, en ?? title)).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            // The kit's disabled look: capsule and title dimmed as one layer (dark title on the dimmed white).
            .compositingGroup()
            .opacity(CheinButton.capsuleOpacity(isEnabled: enabled, isPressed: false))
            .contentShape(Capsule())
        }
        .buttonStyle(FidAPressStyle())
        .disabled(!enabled)
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityValue(Text(busy ? L20Copy.s("正在加载").text(lang) : ""))
    }
}

private struct FidAPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

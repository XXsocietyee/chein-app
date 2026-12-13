import SwiftUI
import CheinDesign
#if canImport(UIKit)
import UIKit
#endif

/// Shared pieces for growth, leaderboard and video-bounty (proto/pages/member/growth.js + 00-base.js).
/// Motion values that have no CheinMotion token are named here once, with the prototype source next to them.
enum L16GrowMotion {
    /// `.rise` (proto.css): 0.55s cubic-bezier(.2,.9,.3,1.15), 40ms stagger.
    static let rise = CheinMotion.pop
    static let riseStep = 0.04
    /// `member-in` (00-base.js): 0.35s spring, the leaderboard staggers rows by 50ms.
    static let memberIn = CheinMotion.push
    static let rankStep = 0.05
    /// `data-busy` (proto.js run): the button spins for 900ms, then the follow-up runs with a success haptic.
    static let busyNanos: UInt64 = 900_000_000
    /// `.sk` shimmer: 1.4s ease, infinite.
    static let shimmer = Animation.easeInOut(duration: 1.4).repeatForever(autoreverses: false)
    /// `member-fall` confetti: 1.8s ease-in, up to 0.5s random delay.
    static let fall = Animation.easeIn(duration: 1.8)
    static let fallSpread = 0.5
}

// MARK: - Entrance

/// `.rise` / `member-in`: fades up from a small offset with a slight scale.
private struct L16GrowRise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var delay: Double
    var animation: Animation
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.s)
            .scaleEffect(shown || reduceMotion ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                withAnimation(reduceMotion ? nil : animation.delay(delay)) { shown = true }
            }
    }
}

extension View {
    /// Page blocks rise in order (proto `stagger(root)`, max 10 items, 40ms apart).
    func l16GrowRise(_ index: Int) -> some View {
        modifier(L16GrowRise(delay: Double(min(index, 9)) * L16GrowMotion.riseStep, animation: L16GrowMotion.rise))
    }

    /// Rows that use `member-in` with an explicit delay.
    func l16GrowSettle(delay: Double = 0) -> some View {
        modifier(L16GrowRise(delay: delay, animation: L16GrowMotion.memberIn))
    }

    /// `.sk` skeleton shimmer.
    func l16GrowShimmer() -> some View {
        modifier(L16GrowShimmer())
    }
}

private struct L16GrowShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweep = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [Color.clear, CheinColor.secondaryFill, Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width)
                        .offset(x: sweep ? geo.size.width : -geo.size.width)
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipped()
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(L16GrowMotion.shimmer) { sweep = true }
            }
            .accessibilityLabel(Text("Loading"))
    }
}

/// A `.sk` block.
struct L16GrowBone: View {
    var height: CGFloat
    var corner: CGFloat = CheinRadius.s

    var body: some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .l16GrowShimmer()
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

/// `ui.skeleton('list')`: five rows of a 112 × 70 thumb and two text lines, shimmering.
struct L16GrowListBones: View {
    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.xs)
                        .l16GrowShimmer()
                        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L16GrowBone(height: CheinSpace.side, corner: CheinRadius.xs)
                            .padding(.trailing, CheinSpace.side + CheinRadius.xs)
                        L16GrowBone(height: CheinRadius.s, corner: CheinRadius.xs)
                            .padding(.trailing, CheinSpace.rowHeight + CheinSpace.titleToContent)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

// MARK: - Busy button

/// `data-busy`: the pill shows a spinner for 900ms, then runs `then` with a success haptic.
struct L16GrowBusyButton: View {
    let title: String
    var kind: CheinButton.Kind = .primary
    var compact = false
    let then: () -> Void
    @State private var busy = false
    @State private var taps = 0
    @State private var done = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            busy = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: L16GrowMotion.busyNanos)
                busy = false
                done += 1
                then()
            }
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(compact ? .subhead : .body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    L16GrowSpinner(tint: kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, compact ? CheinSpace.side + CheinRadius.xs : CheinSpace.side)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L16Press())
        .allowsHitTesting(!busy)
        .animation(CheinMotion.press, value: busy)
        .cheinHaptic(kind == .primary ? .medium : .selection, trigger: taps)
        .cheinHaptic(.success, trigger: done)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(busy ? "Loading" : ""))
    }
}

/// `.btn.busy::after`: 18pt ring, right quarter clear, 0.8s linear spin.
struct L16GrowSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var tint: Color = CheinColor.textPrimary

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: CheinRadius.m, height: CheinRadius.m)
                .rotationEffect(.degrees(reduceMotion ? 0 : turn * 360))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - State box

/// `stateBox` (proto.js): icon, bold title, grey detail, one pill. A busy action spins first.
struct L16GrowStateBox: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: Circle())
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                Group {
                    if busy {
                        L16GrowBusyButton(title: actionTitle.text(lang), compact: true, then: action)
                    } else {
                        L16GrowPill(title: actionTitle.text(lang), action: action)
                    }
                }
                .padding(.top, CheinRadius.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.sectionTop)
        .padding(.vertical, CheinSpace.sectionTop * 2)
        .l16GrowRise(0)
    }
}

/// A compact white pill (state boxes, empty cards).
struct L16GrowPill: View {
    let title: String
    var kind: CheinButton.Kind = .primary
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
                .frame(minHeight: CheinHit.minimum)
                .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(haptic, trigger: taps)
    }
}

// MARK: - Chips

/// `.chips button` / `.member-chipsel button`: white when on, press scales to 0.96, selection haptic.
struct L16GrowChip: View {
    let title: String
    let isOn: Bool
    var outlined = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.footnote, weight: isOn ? .semibold : .medium))
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.m - 2)
                .frame(minHeight: CheinHit.minimum)
                .background(isOn ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .overlay {
                    if outlined && !isOn {
                        Capsule().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5)
                    }
                }
                .contentShape(Capsule())
                .animation(CheinMotion.glass, value: isOn)
        }
        .buttonStyle(L16GrowChipPress())
        .accessibilityAddTraits(isOn ? .isSelected : AccessibilityTraits())
        .cheinHaptic(.selection, trigger: taps)
    }
}

private struct L16GrowChipPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

// MARK: - Confetti

/// `M.confetti()`: 36 pieces (8 × 14, radius 2) in six colours fall 900pt over 1.8s ease-in,
/// turning 540°, fading to 0.2, each with up to 0.5s delay. Removed after 2.6s.
struct L16GrowConfetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let token: Int
    @State private var falling = false
    @State private var gone = false

    private let tones: [Color] = [
        CheinColor.warning, CheinColor.success, CheinColor.accent,
        CheinColor.sealInk, CheinColor.destructive, CheinColor.textPrimary
    ]

    var body: some View {
        Group {
            if token > 0, !reduceMotion, !gone {
                GeometryReader { geo in
                    ZStack(alignment: .topLeading) {
                        ForEach(0..<36, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(tones[i % tones.count])
                                .frame(width: CheinRadius.xs, height: CheinRadius.s + 2)
                                .rotationEffect(.degrees(falling ? 540 : 0))
                                .opacity(falling ? 0.2 : 1)
                                .position(
                                    x: geo.size.width * left(i),
                                    y: falling ? geo.size.height + CheinSpace.rowHeight : -CheinRadius.s
                                )
                                .animation(L16GrowMotion.fall.delay(delay(i)), value: falling)
                        }
                    }
                }
                .allowsHitTesting(false)
                .onAppear {
                    falling = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 2_600_000_000)
                        gone = true
                    }
                }
            }
        }
        .id(token)
        .accessibilityHidden(true)
    }

    /// Stable pseudo-random spread so the same burst renders the same in previews and snapshots.
    private func left(_ i: Int) -> CGFloat { CGFloat((i * 53 + 17) % 100) / 100 }
    private func delay(_ i: Int) -> Double { Double((i * 29 + 7) % 100) / 100 * L16GrowMotion.fallSpread }
}

// MARK: - Clipboard

enum L16GrowClipboard {
    static func copy(_ text: String) {
        #if canImport(UIKit) && !os(watchOS)
        UIPasteboard.general.string = text
        #endif
    }
}

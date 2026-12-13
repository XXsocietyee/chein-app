import SwiftUI
import CheinDesign

/// Shared pieces for the `character` and `orient-score` pages (member lane, proto/pages/member/growth.js).
/// They mirror the prototype's `data-busy` buttons, `.state-box`, `.member-meter` and `.member-kv`.

/// A prototype `data-busy` button: on tap the label stays, a spinner appears after it for 0.9 s,
/// then a success haptic and `done()` run. Taps while busy are ignored.
struct L16CharBusyButton: View {
    enum Style {
        case full
        case compact
        case link
    }

    let title: String
    var systemName: String?
    var kind: CheinButton.Kind = .secondary
    var style: Style = .full
    let done: () -> Void
    @State private var busy = false
    @State private var taps = 0
    @State private var finished = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            withAnimation(CheinMotion.press) { busy = true }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                withAnimation(CheinMotion.glass) { busy = false }
                finished += 1
                done()
            }
        } label: {
            label
        }
        .buttonStyle(L16Press())
        .allowsHitTesting(!busy)
        .cheinHaptic(style == .link ? .selection : .medium, trigger: taps)
        .cheinHaptic(.success, trigger: finished)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }

    private var ink: Color {
        kind == .primary && style != .link ? CheinColor.primaryText : CheinColor.textPrimary
    }

    @ViewBuilder
    private var label: some View {
        let row = HStack(spacing: CheinRadius.xs) {
            if let systemName {
                Image(systemName: systemName)
                    .font(.chein(style == .compact ? .footnote : .body, weight: .semibold))
            }
            Text(title)
                .font(.chein(style == .compact ? .footnote : (style == .link ? .subhead : .body), weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if busy {
                ProgressView()
                    .controlSize(.small)
                    .tint(ink)
                    .transition(.opacity)
            }
        }
        .foregroundStyle(ink)
        switch style {
        case .full:
            row
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .contentShape(Capsule())
        case .compact:
            row
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
                .contentShape(Capsule())
        case .link:
            row
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
    }
}

/// The prototype `.state-box`: hairline-bordered rounded box, icon in a raised circle, bold title,
/// grey detail (hidden when blank), and an optional white primary action that can run busy first.
struct L16CharStatus: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var symbol: String = "tray"
    var spinning = false
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?
    @State private var shown = false

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            if spinning {
                L16Spin()
            } else {
                Image(systemName: symbol)
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .scaleEffect(shown || reduceMotion ? 1 : 0.6)
                    .accessibilityHidden(true)
            }
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                if busy {
                    L16CharBusyButton(title: actionTitle.text(lang), kind: .primary, done: action)
                } else {
                    CheinButton(actionTitle.text(lang), action: action)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.titleToContent + CheinRadius.s)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinSpace.sectionTop)
        .opacity(shown || reduceMotion ? 1 : 0)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { shown = true }
        }
    }
}

/// `.member-meter`: an 8 pt capsule whose fill springs to its width (CSS `transition: width .6s spring`).
/// It grows from empty when it first appears and springs again whenever the value changes.
struct L16CharMeter: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let fraction: Double
    var fill: Color = CheinColor.success
    @State private var shown: Double = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule()
                    .fill(fill)
                    .frame(width: max(0, geo.size.width * min(1, max(0, shown))))
            }
        }
        .frame(height: CheinRadius.xs)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int((fraction * 100).rounded()))%"))
        .onAppear {
            if reduceMotion {
                shown = fraction
            } else {
                withAnimation(CheinMotion.push.delay(0.08)) { shown = fraction }
            }
        }
        .onChange(of: fraction) { _, newValue in
            withAnimation(reduceMotion ? nil : CheinMotion.push) { shown = newValue }
        }
    }
}

/// `.member-kv`: a hairline above, the label on the left, a tabular semibold value on the right (15 px → subhead).
struct L16CharKV: View {
    let name: String
    let value: String
    var nameTone: Color = CheinColor.textSecondary
    var valueTone: Color = CheinColor.textPrimary
    var valueWeight: Font.Weight = .semibold

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                Text(name)
                    .font(.chein(.subhead))
                    .foregroundStyle(nameTone)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(value)
                    .font(.chein(.subhead, weight: valueWeight))
                    .monospacedDigit()
                    .foregroundStyle(valueTone)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.numericText())
            }
            .padding(.vertical, CheinRadius.xs)
        }
        .accessibilityElement(children: .combine)
    }
}

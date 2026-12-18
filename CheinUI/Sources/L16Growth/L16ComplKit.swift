import SwiftUI
import CheinDesign

// Shared pieces for the complaint, appeal and invite pages (proto/pages/member/trust.js + 00-base.js).
// Every type here is prefixed `L16Compl` so it stays unique in the module.

/// A button that behaves like the prototype's `data-busy`: it shows a spinner for 0.9 s,
/// then fires a `success` haptic and runs `done`. A second tap while busy does nothing.
struct L16ComplBusyButton: View {
    enum Look { case primary, secondary, state, link }

    let title: String
    var look: Look = .primary
    var systemName: String?
    var wait: UInt64 = 900_000_000
    let done: () -> Void

    @State private var busy = false
    @State private var taps = 0
    @State private var finished = 0

    private var ink: Color {
        switch look {
        case .primary, .state: return CheinColor.primaryText
        case .secondary, .link: return CheinColor.textPrimary
        }
    }

    private var fill: Color {
        switch look {
        case .primary, .state: return CheinColor.primaryFill
        case .secondary: return CheinColor.secondaryFill
        case .link: return Color.clear
        }
    }

    private var wide: Bool { look == .primary || look == .secondary }

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            busy = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: wait)
                busy = false
                finished += 1
                done()
            }
        } label: {
            ZStack {
                HStack(spacing: CheinRadius.xs) {
                    if let systemName {
                        Image(systemName: systemName)
                            .font(.chein(look == .link ? .subhead : .body, weight: .semibold))
                    }
                    Text(title)
                        .font(.chein(look == .link ? .subhead : .body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(ink)
                }
            }
            .foregroundStyle(ink)
            .frame(maxWidth: wide ? CGFloat.infinity : nil, minHeight: wide ? CheinSpace.cta : CheinHit.minimum)
            .padding(.horizontal, look == .state ? CheinSpace.titleToContent : (look == .link ? 0 : CheinSpace.side))
            .background(fill, in: Capsule())
            .contentShape(Capsule())
            .animation(CheinMotion.press, value: busy)
        }
        .buttonStyle(L16Press())
        .disabled(busy)
        .cheinHaptic(look == .link ? .selection : .medium, trigger: taps)
        .cheinHaptic(.success, trigger: finished)
        .accessibilityLabel(Text(title))
    }
}

/// The prototype's `.state-box`: an outlined card with an icon well, title, grey detail and an optional
/// auto-width white pill. `busy` makes the pill behave like `data-busy` (spinner, then success haptic).
struct L16ComplStateBox: View {
    @Environment(\.cheinLang) private var lang
    var symbol: String = "tray"
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                .background(CheinColor.secondaryFill, in: Circle())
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
                Group {
                    if busy {
                        L16ComplBusyButton(title: actionTitle.text(lang), look: .state, done: action)
                    } else {
                        L16ComplPill(title: actionTitle.text(lang), action: action)
                    }
                }
                .padding(.top, CheinRadius.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.titleToContent + CheinRadius.s)
        .padding(.horizontal, CheinSpace.side)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .stroke(CheinColor.secondaryFill, lineWidth: CheinRadius.xs / CheinRadius.m)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinSpace.sectionTop)
        .accessibilityElement(children: .contain)
    }
}

/// Auto-width white pill (state-box button) without the busy behaviour.
struct L16ComplPill: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.titleToContent)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.medium, trigger: taps)
    }
}

/// `member-res`: a 64 pt circle that pops in with the spring, then a bold title and grey line.
struct L16ComplResult: View {
    enum Kind { case ok, bad, wait }

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let kind: Kind
    let title: CheinCopy
    var detail: CheinCopy?
    @State private var popped = false

    private var tint: Color {
        switch kind {
        case .ok: return CheinColor.success
        case .bad: return CheinColor.destructive
        case .wait: return CheinColor.textPrimary
        }
    }

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            ZStack {
                Circle().fill(tint.opacity(kind == .wait ? 0.08 : 0.18))
                switch kind {
                case .ok:
                    Image(systemName: "checkmark")
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(tint)
                case .bad:
                    Image(systemName: "exclamationmark.triangle")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(tint)
                case .wait:
                    L16Spin()
                }
            }
            .frame(width: CheinSpace.rowHeight + CheinRadius.xs / 4, height: CheinSpace.rowHeight + CheinRadius.xs / 4)
            .scaleEffect(popped || reduceMotion ? 1 : 0.4)
            .opacity(popped || reduceMotion ? 1 : 0)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.text(lang).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinRadius.s)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { popped = true }
        }
        .accessibilityElement(children: .combine)
    }
}

/// `.sk` shimmer block.
struct L16ComplBone: View {
    var height: CGFloat
    var radius: CGFloat = CheinRadius.s
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    CheinColor.surface
                    LinearGradient(
                        colors: [Color.clear, CheinColor.textPrimary.opacity(0.06), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.6)
                    .offset(x: reduceMotion ? -geo.size.width : (CGFloat(phase) * 1.6 - 0.6) * geo.size.width)
                }
            }
        }
        .frame(height: height)
        .clipShape(CheinRadius.continuous(radius))
        .accessibilityHidden(true)
    }
}

/// `ui.skeleton('list')`: five rows of a 112 x 70 thumb and two lines; or `blocks` stacked cards.
struct L16ComplSkeleton: View {
    enum Kind { case list, blocks(Int, CGFloat) }
    var kind: Kind = .list

    var body: some View {
        Group {
            switch kind {
            case .list:
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<5, id: \.self) { _ in
                        HStack(spacing: CheinRadius.s) {
                            L16ComplBone(height: CheinSpace.rowHeight + CheinRadius.xs)
                                .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.s)
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L16ComplBone(height: CheinSpace.side, radius: CheinRadius.xs)
                                    .padding(.trailing, CheinSpace.titleToContent)
                                L16ComplBone(height: CheinRadius.s, radius: CheinRadius.xs)
                                    .padding(.trailing, CheinSpace.rowHeight + CheinSpace.titleToContent)
                            }
                        }
                    }
                }
            case .blocks(let count, let height):
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<count, id: \.self) { _ in
                        L16ComplBone(height: height)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement()
        .accessibilityLabel(Text("Loading"))
    }
}

/// `ui.seg(..., pane)` fill variant: equal-width tabs, a short 36 pt bar that travels with an overshoot spring.
struct L16ComplTabs: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int
    @Namespace private var bar
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard index != i else { return }
                    taps += 1
                    withAnimation(CheinMotion.pop) { index = i }
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: index == i ? .bold : .semibold))
                        .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinRadius.xs / 2 - CheinRadius.xs / 8)
                                    .matchedGeometryEffect(id: "bar", in: bar)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L16ComplRowPress())
                .accessibilityAddTraits(index == i ? .isSelected : [])
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: CheinRadius.xs / CheinRadius.xs)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.member-row:active`: the row lightens while pressed.
struct L16ComplRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.textPrimary.opacity(0.05) : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Hairline between grouped rows, inset 16 pt like `.member-row + .member-row::before`.
struct L16ComplDivider: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(height: CheinRadius.xs / CheinRadius.m)
            .padding(.leading, CheinSpace.side)
    }
}

/// `.member-end`
struct L16ComplEnd: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(CheinCopy(zh: "已经到底了", en: "You've reached the end").text(lang))
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(CheinSpace.side)
    }
}

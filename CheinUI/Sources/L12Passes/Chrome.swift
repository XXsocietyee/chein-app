import CheinDesign
import CheinRoute
import SwiftUI

enum L12Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }
}

enum L12OwnBack {
    /// QA-416: the lane's own back, only where no system back shows: not on a page this lane pushed (`showsBack`), not on
    /// a lane root another lane pushed (`cheinPushedPage`, 我的参与 from the games result page), and only with an exit.
    static func draws(showsBack: Bool, pushed: Bool, hasExit: Bool) -> Bool { !showsBack && !pushed && hasExit }
}

struct L12Nav<Content: View>: View {
    @EnvironmentObject private var session: L12Session
    let title: String
    let showsBack: Bool
    var clear: Bool = false
    var hidesBar: Bool = false
    var trailingSymbol: String? = nil
    var trailingLabel: String = ""
    var trailingAction: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content
    @State private var trailingTaps = 0
    @Environment(\.cheinPushedPage) private var pushed

    /// A pushed page keeps the system back (chevron, edge swipe mid-scroll, long-press history); only the lane root
    /// draws a leading back, and only when the host gave it an exit route.
    var body: some View {
        decorated
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background { L12Wash() }
    }

    @ViewBuilder
    private var decorated: some View {
        let base = content()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(hidesBar ? .hidden : .automatic, for: .navigationBar)
            .toolbar {
                if L12OwnBack.draws(showsBack: showsBack, pushed: pushed, hasExit: CheinRoute.hasExit) {
                    ToolbarItem(placement: .topBarLeading) {
                        CheinBackButton { session.back() }
                    }
                }
                if let trailingSymbol, let trailingAction {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            trailingTaps += 1
                            trailingAction()
                        } label: {
                            Image(systemName: trailingSymbol)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(CheinPaperGlassStyle(.circle))
                        .accessibilityLabel(trailingLabel)
                        .cheinHaptic(.selection, trigger: trailingTaps)
                    }
                    // The button is the approved 44 pt glass circle itself: no second disc of the bar's glass behind it.
                    .l12OwnGlass()
                }
            }
        if clear || hidesBar {
            base.toolbarBackground(.hidden, for: .navigationBar)
        } else {
            base
        }
    }
}

extension ToolbarContent {
    /// Drops the shared iOS 26 glass behind a toolbar item that draws its own circle (as `l02OwnGlass()` in L02).
    @ToolbarContentBuilder
    func l12OwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

struct L12Wash: View {
    /// The r2 paper ground: one flat token, as on every 朱印 page (the old slate / amber glow is gone).
    var body: some View {
        CheinPaper.ground
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct L12ToastBanner: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(L12Metric.tight)
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L12LargeTitle: View {
    let text: String
    var style: CheinTextStyle = .largeTitle

    var body: some View {
        Text(text)
            .font(.chein(style, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct L12Status: View {
    let symbol: String
    let title: String
    var detail: String?
    var actionTitle: String?
    var busy = false
    var compactAction = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if busy {
                L12BusyButton()
            } else if let actionTitle, let action {
                if compactAction {
                    L12CompactButton(title: actionTitle, primary: true, action: action)
                } else {
                    CheinButton(actionTitle, action: action)
                }
            }
        }
        .padding(.vertical, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .stroke(CheinColor.textPrimary.opacity(0.12))
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L12Skeleton: View {
    @Environment(\.cheinLang) private var lang
    var rows: Int = 4
    var tall: Bool = false
    var list: Bool = false

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            if list {
                ForEach(0..<5, id: \.self) { _ in
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(width: CheinSpace.rowHeight + CheinSpace.side * 3, height: CheinSpace.rowHeight + L12Metric.tight)
                        VStack(alignment: .leading, spacing: L12Metric.tight) {
                            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                .fill(CheinColor.surface)
                                .frame(height: CheinSpace.side)
                            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                .fill(CheinColor.surface)
                                .frame(width: L12Metric.thumb, height: L12Metric.tight)
                        }
                    }
                }
            } else {
                ForEach(0..<rows, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(height: tall ? L12Metric.hero : CheinSpace.rowHeight)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(L12Copy.processing.text(lang))
    }
}

/// `.seg.segmented` on the r2 skin: equal capsule segments on the card track, the selected one cream on ink.
/// System segmented behaviour: one selection, `.selection` haptic, selected trait, spring thumb (fade with
/// Reduce Motion). Kit request: a cream-thumb look on `CheinPaperSegmented`.
struct L12Segment: View {
    let titles: [String]
    @Binding var selection: Int
    @Namespace private var thumb
    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // Largest text (as the kit's `CheinPaperSegmented`): whole labels, never "…"; a sideways scroller
                // when they do not fit side by side.
                ViewThatFits(in: .horizontal) {
                    track(whole: true)
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) { track(whole: true) }
                            .onAppear { proxy.scrollTo(selection, anchor: .center) }
                            .onChange(of: selection) { _, index in
                                withAnimation(reduceMotion ? nil : CheinMotion.glass) { proxy.scrollTo(index, anchor: .center) }
                            }
                    }
                }
            } else {
                track(whole: false)
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, L12Paper.side)
        .cheinHaptic(.selection, trigger: taps)
    }

    /// `whole`: no label is shortened or scaled (largest text only).
    private func track(whole: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                let on = selection == index
                Button {
                    guard index != selection else { return }
                    taps += 1
                    if reduceMotion {
                        selection = index
                    } else {
                        withAnimation(CheinMotion.push) { selection = index }
                    }
                } label: {
                    Text(title)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinPaper.onPrimary : CheinPaper.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(whole ? 1 : 0.75)
                        .fixedSize(horizontal: whole, vertical: false)
                        .padding(.horizontal, whole ? 12 : 6)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if on {
                                Capsule()
                                    .fill(CheinPaper.primary)
                                    .matchedGeometryEffect(id: "l12.segment.thumb", in: thumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(L12TabDimStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
                .id(index)
            }
        }
        .padding(3)
        .background(CheinPaper.card, in: Capsule())
    }
}

struct L12Cell: View {
    let title: String
    var subtitle: String?
    var value: String?
    var symbol: String?
    var symbolColor: Color = CheinColor.secondaryFill
    var chevron = false
    var action: (() -> Void)?

    @ViewBuilder
    var body: some View {
        if let action {
            Button(action: action) {
                row(chevron: chevron)
            }
            .buttonStyle(L12PressStyle())
        } else {
            row(chevron: false)
        }
    }

    private func row(chevron: Bool) -> some View {
        HStack(alignment: .center, spacing: L12Metric.tight) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(symbolColor, in: Circle())
            }
            VStack(alignment: .leading, spacing: L12Metric.hair) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: CheinSpace.side)
            if let value {
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
    }
}

struct L12Group<Content: View>: View {
    var title: String?
    var radius: CGFloat = CheinRadius.card
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            if let title {
                Text(title)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
            }
            VStack(spacing: L12Metric.none) {
                content()
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(radius))
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct L12KV: View {
    let label: String
    let value: String
    var action: (() -> Void)?

    var body: some View {
        L12Cell(title: value, subtitle: label, chevron: action != nil, action: action)
    }
}

struct L12Badge: View {
    let title: String
    var tone: L12Tone = .neutral

    var body: some View {
        Text(title)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, L12Metric.tight)
            .padding(.vertical, L12Metric.hair)
            .background(CheinColor.secondaryFill, in: Capsule())
            .fixedSize(horizontal: false, vertical: true)
    }

    private var color: Color {
        switch tone {
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .neutral: CheinColor.textSecondary
        }
    }
}

struct L12Progress: View {
    let fraction: CGFloat
    var fill: Color = CheinColor.primaryFill

    var body: some View {
        Capsule()
            .fill(CheinColor.secondaryFill)
            .overlay {
                Rectangle()
                    .fill(fill)
                    .scaleEffect(x: max(0.001, min(fraction, 1)), y: 1, anchor: .leading)
            }
            .clipShape(Capsule())
            .frame(height: CheinRadius.xs)
            .accessibilityHidden(true)
    }
}

struct L12PassCard: View {
    let eyebrow: String
    let title: String
    var detail: String?
    var locked = false
    var still = false
    @State private var lifted = false
    @State private var shine = false
    /// Reduce Motion: the card stays put (no float, no shine sweep), like `still`.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var resting: Bool { still || reduceMotion }

    var body: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            Text(eyebrow)
                .font(.chein(.caption, weight: .semibold))
                .tracking(L12Metric.hair)
                .foregroundStyle(CheinColor.primaryText.opacity(0.7))
            Spacer(minLength: L12Metric.none)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CheinSpace.side)
        .frame(width: L12Metric.passWidth, height: L12Metric.passHeight, alignment: .leading)
        .background {
            // .ticketing-a-pass: 135° #F2CF63 gold → #8A6414 (55 %) → #2A1E08 dark bronze
            ZStack {
                CheinColor.ground
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.warning, location: 0),
                        .init(color: CheinColor.warning.opacity(0.5), location: 0.55),
                        .init(color: CheinColor.warning.opacity(0.14), location: 1)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.textPrimary.opacity(0.36), location: 0),
                        .init(color: CheinColor.textPrimary.opacity(0), location: 0.5)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .overlay {
            LinearGradient(
                colors: [CheinColor.primaryFill.opacity(L12Metric.none), CheinColor.primaryFill.opacity(L12Metric.dimOpacity), CheinColor.primaryFill.opacity(L12Metric.none)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .frame(width: L12Metric.passWidth / 2)
            .offset(x: resting ? 0 : (shine ? L12Metric.passWidth : -L12Metric.passWidth))
            .allowsHitTesting(false)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        // box-shadow: 0 18px 50px rgba(212,167,44,.25)
        .shadow(color: CheinColor.warning.opacity(locked ? 0 : 0.25), radius: CheinSpace.sectionTop, y: CheinSpace.side + 2)
        .saturation(locked ? 0.2 : 1)
        .brightness(locked ? -0.25 : 0)
        .offset(y: lifted && !resting ? -L12Metric.hair : 0)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .onAppear {
            guard !resting else { return }
            withAnimation(CheinMotion.sheet.repeatForever(autoreverses: true)) { lifted = true }
            withAnimation(CheinMotion.push.repeatForever(autoreverses: false)) { shine = true }
        }
    }
}

struct L12GateButton: View {
    let title: String
    let isComplete: Bool
    let missing: String
    let action: () -> Void
    @State private var note: String?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: L12Metric.tight) {
            Button {
                taps += 1
                if isComplete {
                    note = nil
                    action()
                } else {
                    note = missing
                }
            } label: {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .opacity(Double(isComplete ? CGFloat(1) : L12Metric.dimOpacity))
            }
            .buttonStyle(.plain)
            .cheinHaptic(isComplete ? .medium : .light, trigger: taps)
            if let note {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct L12SharePrimary: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: L12Metric.tight) {
                Image(systemName: "square.and.arrow.up")
                    .font(.chein(.body, weight: .semibold))
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .cheinHaptic(.medium, trigger: taps)
    }
}

struct L12BusyButton: View {
    var title: String?

    var body: some View {
        HStack(spacing: L12Metric.tight) {
            ProgressView()
                .tint(CheinColor.primaryText)
            if let title {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        .background(CheinColor.primaryFill, in: Capsule())
    }
}

struct L12CompactButton: View {
    let title: String
    var primary = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side + L12PassMetric.chipGap)
                .frame(minHeight: CheinHit.minimum)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L12LibraryPressStyle())
        .cheinHaptic(.medium, trigger: taps)
    }
}

struct L12DialogCover: View {
    let title: String
    var message: String?
    let confirm: String
    let cancel: String
    var danger = false
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        CheinAlertHost(
            title,
            message: message,
            actions: [CheinPopupAction(confirm, role: danger ? .destructive : .standard, action: onConfirm)],
            cancel: cancel,
            onClose: onCancel
        )
    }
}

struct L12DangerButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L12ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let dismiss: () -> Void
    @State private var glass = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L12Copy.share.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy; the toast-only targets stay in previews.
                CheinShareTargets(title: L12Copy.share.text(lang), text: CheinCopy(zh: "城瘾", en: "Chein").text(lang), link: L12Data.shareURL) {
                    session.report(CheinShareTargets.copied, lang: lang, haptic: .success)
                    dismiss()
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        ForEach(L12Data.shareActions) { action in
                            Button {
                                session.share(action, lang: lang)
                                dismiss()
                            } label: {
                                VStack(spacing: L12Metric.tight) {
                                    Image(systemName: action.symbol)
                                        .font(.chein(.title3))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                    Text(action.title.text(lang))
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .multilineTextAlignment(.center)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(width: CheinSpace.rowHeight + CheinSpace.side)
                                }
                                .frame(minHeight: CheinHit.minimum)
                                .opacity(glass ? 1 : 0.6)
                            }
                            .buttonStyle(L12PressStyle())
                        }
                    }
                }
                .opacity(glass ? 1 : 0.6)
            }
        }
        .padding(CheinSpace.side)
        .onAppear { withAnimation(CheinMotion.glass) { glass = true } }
    }
}

struct L12Banner: View {
    let text: String
    var symbol: String = "clock"

    var body: some View {
        HStack(alignment: .center, spacing: L12Metric.tight) {
            Image(systemName: symbol)
                .font(.chein(.footnote))
            Text(text)
                .font(.chein(.footnote))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(CheinColor.warning)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, L12Metric.tight)
        .background(CheinColor.warning.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
    }
}

struct L12PayDock<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            content()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L12Metric.tight)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea(edges: .bottom)
            Rectangle().fill(CheinColor.ground.opacity(0.86)).ignoresSafeArea(edges: .bottom)
        }
    }
}

struct L12Shake: ViewModifier {
    var token: Int
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: phase)
            .onChange(of: token) { _, value in
                guard value > 0 else {
                    phase = 0
                    return
                }
                phase = L12Metric.tight
                withAnimation(CheinMotion.pop) { phase = -L12Metric.tight }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    withAnimation(CheinMotion.pop) { phase = L12Metric.tight }
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    withAnimation(CheinMotion.glass) { phase = 0 }
                }
            }
    }
}

struct L12PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L12DragSheet<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder var content: (_ dismiss: @escaping () -> Void) -> Content

    var body: some View {
        CheinSheetHost(kind: .medium, onClose: onDismiss) {
            L12SheetCloser(content: content)
        }
    }
}


enum L12Sheet: String, Identifiable {
    case share
    case giftDone
    case giftMenu
    case privacy
    case redeemQR
    case scanVenue
    case editSignup
    case support
    case contactNote
    var id: String { rawValue }
}

extension View {
    func l12Sheet(_ full: Bool) -> some View {
        presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
    }
}

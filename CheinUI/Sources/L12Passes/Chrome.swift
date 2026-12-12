import CheinDesign
import SwiftUI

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
            .navigationBarBackButtonHidden(true)
            .toolbar(hidesBar ? .hidden : .automatic, for: .navigationBar)
            .toolbar {
                if showsBack {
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
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(trailingLabel)
                        .cheinHaptic(.selection, trigger: trailingTaps)
                    }
                }
            }
        if clear || hidesBar {
            base.toolbarBackground(.hidden, for: .navigationBar)
        } else {
            base
        }
    }
}

struct L12Wash: View {
    var body: some View {
        ZStack {
            CheinColor.ground
            RadialGradient(
                colors: [CheinColor.accent.opacity(0.30), CheinColor.ground.opacity(0)],
                center: .topLeading,
                startRadius: L12Metric.none,
                endRadius: L12Metric.wash
            )
            RadialGradient(
                colors: [CheinColor.warning.opacity(0.24), CheinColor.ground.opacity(0)],
                center: .topTrailing,
                startRadius: L12Metric.none,
                endRadius: L12Metric.washFar
            )
        }
        .ignoresSafeArea()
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
                CheinButton(actionTitle, action: action)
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

struct L12Tabs: View {
    let titles: [String]
    @Binding var selection: Int
    @State private var taps = 0

    var body: some View {
        VStack(spacing: L12Metric.none) {
            HStack(spacing: L12Metric.none) {
                ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                    Button {
                        selection = index
                        taps += 1
                    } label: {
                        Text(title)
                            .font(.chein(.subhead, weight: selection == index ? .bold : .semibold))
                            .foregroundStyle(selection == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == index ? .isSelected : [])
                }
            }
            L12TabMark(count: titles.count, selection: selection)
        }
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.push, value: selection)
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L12TabMark: View {
    let count: Int
    let selection: Int

    var body: some View {
        GeometryReader { geo in
            let count = CGFloat(max(self.count, 1))
            let slot = geo.size.width / count
            let mark = CheinSpace.side * 2 + L12Metric.hair
            Capsule()
                .fill(CheinColor.textPrimary)
                .frame(width: mark, height: L12Metric.hair)
                .offset(x: slot * CGFloat(selection) + (slot - mark) / 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(height: L12Metric.hair)
        .background(alignment: .bottom) {
            Divider()
        }
    }
}

struct L12Segment: View {
    let titles: [String]
    @Binding var selection: Int
    @State private var taps = 0

    var body: some View {
        GeometryReader { geo in
            let count = CGFloat(max(titles.count, 1))
            let slot = geo.size.width / count
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(CheinColor.primaryFill)
                    .padding(L12Metric.hair)
                    .frame(width: slot)
                    .offset(x: slot * CGFloat(selection))
                HStack(spacing: L12Metric.none) {
                    ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                        Button {
                            selection = index
                            taps += 1
                        } label: {
                            Text(title)
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(selection == index ? CheinColor.primaryText : CheinColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection == index ? .isSelected : [])
                    }
                }
            }
        }
        .frame(height: CheinHit.minimum + L12Metric.hair * 2)
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.push, value: selection)
        .cheinHaptic(.selection, trigger: taps)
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
            .buttonStyle(.plain)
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
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(fill)
                        .frame(width: geo.size.width * fraction)
                }
            }
            .frame(height: CheinRadius.xs)
    }
}

struct L12PassCard: View {
    let eyebrow: String
    let title: String
    var detail: String?
    var locked = false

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
            LinearGradient(
                colors: [CheinColor.warning, CheinColor.warning.opacity(0.45)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .overlay {
            LinearGradient(
                colors: [CheinColor.primaryFill.opacity(L12Metric.none), CheinColor.primaryFill.opacity(L12Metric.dimOpacity), CheinColor.primaryFill.opacity(L12Metric.none)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .allowsHitTesting(false)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .saturation(locked ? 0.2 : 1)
        .brightness(locked ? -0.25 : 0)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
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
            .cheinHaptic(isComplete ? .medium : .warning, trigger: taps)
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
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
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
        ZStack {
            Button(action: onCancel) {
                Rectangle().fill(CheinColor.ground.opacity(0.72))
            }
            .buttonStyle(.plain)
            .ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if danger {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.warning)
                        .frame(maxWidth: .infinity)
                }
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                if let message {
                    Text(message)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
                if danger {
                    L12DangerButton(title: confirm, action: onConfirm)
                } else {
                    CheinButton(confirm, action: onConfirm)
                }
                CheinButton(cancel, kind: .secondary, action: onCancel)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
        }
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
        .cheinHaptic(.warning, trigger: taps)
    }
}

struct L12ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L12Copy.share.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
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
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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

enum L12Sheet: String, Identifiable {
    case share
    case giftDone
    case giftMenu
    case privacy
    case redeemQR
    case scanVenue
    case editSignup
    case support
    var id: String { rawValue }
}

extension View {
    func l12Sheet(_ full: Bool) -> some View {
        presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
    }
}

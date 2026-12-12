import CheinDesign
import SwiftUI

struct L12Nav<Content: View>: View {
    @EnvironmentObject private var session: L12Session
    let title: String
    let showsBack: Bool
    var clear: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        decorated
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                Rectangle().fill(CheinColor.ground).ignoresSafeArea()
            }
    }

    @ViewBuilder
    private var decorated: some View {
        let base = content()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                if showsBack {
                    ToolbarItem(placement: .topBarLeading) {
                        CheinBackButton { session.back() }
                    }
                }
            }
        if clear {
            base.toolbarBackground(.hidden, for: .navigationBar)
        } else {
            base
        }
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
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title1))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
    }
}

struct L12Skeleton: View {
    @Environment(\.cheinLang) private var lang
    var rows: Int = 4
    var tall: Bool = false

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: tall ? L12Metric.hero : CheinSpace.rowHeight)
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
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L12Metric.tight) {
                ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                    CheinChip(title, isOn: selection == index) {
                        selection = index
                        taps += 1
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L12Cell: View {
    let title: String
    var subtitle: String?
    var value: String?
    var symbol: String?
    var symbolColor: Color = CheinColor.textSecondary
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
                    .foregroundStyle(symbolColor)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            VStack(alignment: .leading, spacing: L12Metric.hair) {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: CheinSpace.side)
            if let value {
                Text(value)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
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
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            if let title {
                Text(title)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
            }
            VStack(spacing: L12Metric.none) {
                content()
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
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
                .foregroundStyle(CheinColor.primaryText)
            Spacer(minLength: L12Metric.none)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CheinSpace.side)
        .frame(width: L12Metric.passWidth, height: L12Metric.passHeight, alignment: .leading)
        .background(CheinColor.warning, in: CheinRadius.continuous(CheinRadius.card))
        .opacity(Double(locked ? L12Metric.dimOpacity : CGFloat(1)))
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
                Rectangle().fill(CheinColor.ground)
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
            HStack {
                Text(L12Copy.share.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                CheinGlassClose(action: dismiss)
            }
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
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(CheinColor.secondaryFill, in: Circle())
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
            if let toast = session.toast {
                L12ToastBanner(text: toast)
            }
        }
        .padding(CheinSpace.side)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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

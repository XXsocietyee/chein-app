import SwiftUI
import CheinDesign
#if canImport(UIKit)
import UIKit
#endif

/// Prototype `orders.js` · `#xm-od` (scene-member-order-detail) geometry, shared by 订单详情 and 申请退款.
enum L13OD {
    /// `.xm-od-card` / `.xm-od-tl` / `.xm-od-notice`: 20 pt radius on #1C1C1E.
    static let radius: CGFloat = CheinRadius.card - 2
    /// `.xm-od-hero`: 237 pt including the 100 pt it slides under the nav bar.
    static let heroHeight: CGFloat = 237
    /// `.xm-od-row .k`, `.xm-od-tl .tm`: #C7C7C7.
    static let key = CheinColor.textPrimary.opacity(0.78)
    /// `.xm-od-notice .s`, `.xm-od-cmsg`: #A8A8A8.
    static let note = CheinColor.textPrimary.opacity(0.66)
    /// `.xm-od-pair button`, `.xm-od-revisit button`: #2A2A2C.
    static let pairFill = CheinColor.textPrimary.opacity(0.12)
    static let hairline = CheinColor.textPrimary.opacity(0.08)

    /// A tabular-digit system face at a prototype size that still scales with Dynamic Type (`relativeTo`).
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        #if canImport(UIKit)
        let uiWeight: UIFont.Weight
        switch weight {
        case .bold: uiWeight = .bold
        case .heavy: uiWeight = .heavy
        case .medium: uiWeight = .medium
        case .regular: uiWeight = .regular
        default: uiWeight = .semibold
        }
        let base = UIFont.monospacedDigitSystemFont(ofSize: size, weight: uiWeight)
        return Font(UIFontMetrics(forTextStyle: style.l13UIKit).scaledFont(for: base))
        #else
        return Font.system(style).weight(weight).monospacedDigit()
        #endif
    }
}

#if canImport(UIKit)
private extension Font.TextStyle {
    var l13UIKit: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}
#endif

/// `.xm-od-sec`: 600 17 px, margin 24 0 12.
struct L13ODSectionTitle: View {
    let copy: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinRadius.s)
    }
}

/// `.xm-od-card`: rows on #1C1C1E, 0 16 padding (`.pad`: 16 all round), 20 pt radius, 12 pt below.
struct L13ODCard<Content: View>: View {
    var padded = false
    let content: Content

    init(padded: Bool = false, @ViewBuilder content: () -> Content) {
        self.padded = padded
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            // `.xm-od-row:first-child` has no rule above it: cover the first row's hairline.
            .overlay(alignment: .top) {
                CheinColor.surface
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, padded ? CheinSpace.side : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(L13OD.radius))
            .padding(.bottom, CheinRadius.s)
    }
}

/// `.xm-od-row`: 500 12 px, key #C7C7C7 left, value right-aligned, 14 pt vertical padding, .5 px rule between rows.
/// `.total`: key 600 ink, value 600 17 px. `.link`: value #4C86FF.
struct L13ODRow: View {
    let label: String
    let value: String
    var total = false
    var valueColor: Color = CheinColor.textPrimary
    var tail: String?
    var chevron = false
    var first = false
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(L13RowPressStyle())
        } else {
            row
        }
    }

    private var row: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Text(label)
                .font(.chein(.caption, weight: total ? .semibold : .medium))
                .foregroundStyle(total ? CheinColor.textPrimary : L13OD.key)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.s)
            trailing
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.vertical, CheinSpace.side - 2)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            if !first {
                Rectangle()
                    .fill(L13OD.hairline)
                    .frame(height: 0.5)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var trailing: some View {
        let styled = Text(value).foregroundStyle(valueColor)
        let combined: Text = {
            guard let tail, !tail.isEmpty else { return styled }
            return styled + Text(" " + tail).foregroundStyle(CheinColor.accent)
        }()
        return combined
            .font(total ? .chein(.body, weight: .semibold) : .chein(.caption, weight: .medium))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `.xm-od-tl`: padded card; each `.st` is a 14 pt dot column + text, 8 pt gap, min-height 43, a 2 pt rule
/// joining the dots. Done = filled ink dot, current = ink ring, todo = 28 % ring.
struct L13ODTimeline: View {
    let steps: [L13TimelineStep]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                let last = index == steps.count - 1
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    dot(step.phase)
                        .frame(width: 14, alignment: .leading)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(step.title.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(step.phase == .todo ? CheinColor.textSecondary : CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let time = step.time {
                            Text(time.text(lang))
                                .font(.chein(.caption))
                                .monospacedDigit()
                                .foregroundStyle(L13OD.key)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 43, alignment: .top)
                .padding(.bottom, last ? 0 : CheinRadius.xs)
                .background(alignment: .topLeading) {
                    if !last {
                        Rectangle()
                            .fill(CheinColor.textPrimary.opacity(0.14))
                            .frame(width: 2)
                            .padding(.leading, 4.5)
                            .padding(.top, 14)
                            .padding(.bottom, -4)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(L13OD.radius))
        .padding(.bottom, CheinRadius.s)
    }

    private func dot(_ phase: L13TimelineStep.Phase) -> some View {
        ZStack {
            Circle().fill(phase == .done ? CheinColor.textPrimary : CheinColor.surface)
            Circle().strokeBorder(phase == .todo ? CheinColor.textPrimary.opacity(0.28) : CheinColor.textPrimary, lineWidth: 1.5)
        }
        .frame(width: 11, height: 11)
        .padding(.top, 2)
        .accessibilityHidden(true)
    }
}

/// `.xm-od-pair button` / `.xm-od-revisit button`: 32 pt, 12 pt radius, #2A2A2C, 600 12 px (44 pt hit area).
struct L13ODPairButton: View {
    let title: String
    var capsule = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(L13OD.pairFill, in: RoundedRectangle(cornerRadius: capsule ? 16 : CheinRadius.s, style: .continuous))
                .padding(.vertical, 6)
                .contentShape(Rectangle())
                .padding(.vertical, -6)
        }
        .buttonStyle(L13PressButtonStyle())
    }
}

/// `.xm-od-danger`: full width, 32 pt, 1 pt destructive outline, 12 pt radius, 600 12 px; margin 4 0 12.
struct L13ODDangerButton: View {
    let title: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 32)
                .overlay {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .strokeBorder(CheinColor.destructive, lineWidth: 1)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
                .padding(.vertical, -6)
        }
        .buttonStyle(L13PressButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .padding(.top, 4)
        .padding(.bottom, CheinRadius.s)
    }
}

import SwiftUI
import CheinDesign
#if canImport(UIKit)
import UIKit
#endif

/// Prototype `orders.js` · `#xm-od` (scene-member-order-detail) geometry, shared by 订单详情 and 申请退款.
enum L13OD {
    /// `.r2-list` / `.c7-tl.card` (R2 12-19): the card radius on the surface token.
    static let radius: CGFloat = CheinRadius.card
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

/// `.r2-sec`: 700 22 px, 30 pt above, 12 pt below.
struct L13ODSectionTitle: View {
    let copy: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.title2, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, CheinSpace.sectionTop)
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

/// `.r2-kv .r2-kvr`: ≥ 52 pt, key 400 17 ink left, value 400 17 ink2 right (tabular), .5 pt rule between rows.
/// `total`: the value in 600 ink. Rows with an action carry the chevron.
struct L13ODRow: View {
    let label: String
    let value: String
    var total = false
    var valueColor: Color = CheinColor.textSecondary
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
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.s)
            trailing
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            if !first {
                Rectangle()
                    .fill(CheinColor.separator)
                    .frame(height: 0.5)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var trailing: some View {
        let styled = Text(value).foregroundStyle(total ? CheinColor.textPrimary : valueColor)
        let combined: Text = {
            guard let tail, !tail.isEmpty else { return styled }
            return styled + Text(" " + tail).foregroundStyle(CheinColor.accent)
        }()
        return combined
            .font(.chein(.body, weight: total ? .semibold : .regular))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `c7.timeline` (affectui Workflow Run Timeline) on a card: a 30 pt mark per step — done a filled jade check,
/// run a warning ring with its dot, warn a warning mark, todo a hairline ring — joined by a 2 pt rule in the done
/// colour; title 600 17 left, time 13 ink2 right (the sub line under the title).
struct L13ODTimeline: View {
    let steps: [L13TimelineStep]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                let last = index == steps.count - 1
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    mark(step.phase)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(step.phase == .todo ? CheinColor.textSecondary : CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let sub = step.sub {
                            Text(sub.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: CheinRadius.s)
                    if let time = step.time {
                        Text(time.text(lang))
                            .font(.chein(.footnote))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textSecondary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(minHeight: 30)
                .padding(.bottom, last ? 0 : 30)
                .background(alignment: .topLeading) {
                    if !last {
                        Rectangle()
                            .fill(step.phase == .done ? CheinColor.success : CheinColor.textPrimary.opacity(0.14))
                            .frame(width: 2)
                            .padding(.leading, 14)
                            .padding(.top, 34)
                            .padding(.bottom, 4)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(L13OD.radius))
    }

    @ViewBuilder
    private func mark(_ phase: L13TimelineStep.Phase) -> some View {
        ZStack {
            switch phase {
            case .done:
                Circle().fill(CheinColor.success)
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            case .current:
                Circle().strokeBorder(CheinColor.warning, lineWidth: 2)
                Circle().fill(CheinColor.warning).frame(width: 10, height: 10)
            case .todo:
                Circle().strokeBorder(CheinColor.textPrimary.opacity(0.28), lineWidth: 1.5)
            }
        }
        .frame(width: 30, height: 30)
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

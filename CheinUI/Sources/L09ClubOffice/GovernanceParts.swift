import CheinDesign
import Foundation
import SwiftUI

// Governance-only building blocks. Shared lane chrome lives in OfficeChrome.swift and is reused, not edited.

extension View {
    /// `.clubs-b-ins`: a record row rises in on the spring (opacity 0, 8pt up, 98% scale → rest).
    func l09GovernanceRise() -> some View {
        modifier(L09GovernanceRise())
    }
}

struct L09GovernanceRise: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.98, anchor: .top)
            .offset(y: shown ? 0 : -CheinRadius.xs)
            .onAppear {
                guard !shown else { return }
                withAnimation(CheinMotion.push) { shown = true }
            }
    }
}

/// `.clubs-b-row:active` / `.clubs-b-sheet-list>button:active`: rows light up under the finger instead of shrinking.
struct L09GovernanceRowPress: ButtonStyle {
    var radius: CGFloat = 0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                CheinColor.primaryFill.opacity(configuration.isPressed ? 0.06 : 0),
                in: CheinRadius.continuous(radius)
            )
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.clubs-b-row + .clubs-b-row::before`: 0.5pt hairline inset from the leading edge.
struct L09GovernanceHairline: View {
    var body: some View {
        Divider()
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

/// `B.row` / the custom governance rows: 15pt medium title, 13pt faint sub, trailing value, chevron only when it navigates.
struct L09GovernanceRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var valueColor: Color = CheinColor.textTertiary
    var chevron: Bool = true
    /// `aria-disabled`: dimmed to 45%, still tappable so it can say why.
    var dimmed: Bool = false
    var haptic: CheinHaptic = .selection
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinSpace.xsSpace / 4) {
                    OfficeText(copy: title, style: .body, weight: .medium)
                    if let subtitle {
                        OfficeText(copy: subtitle, style: .footnote, color: CheinColor.textTertiary)
                    }
                }
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(value.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(valueColor)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(dimmed ? 0.45 : 1)
        }
        .buttonStyle(L09GovernanceRowPress())
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityAddTraits(.isButton)
    }
}

import CheinDesign
import SwiftUI

struct L01RootChrome<Actions: View>: View {
    let title: CheinCopy
    @ViewBuilder var actions: () -> Actions

    /// Prototype `.nav-large`: the large title shares one row with the right-hand glass circle buttons
    /// (same geometry as the roam header), not a toolbar row above the title.
    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            L01Text(title)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            actions()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
    }
}

struct L01InlineButton: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L01PressStyle())
        .cheinHaptic(.light, trigger: taps)
    }
}

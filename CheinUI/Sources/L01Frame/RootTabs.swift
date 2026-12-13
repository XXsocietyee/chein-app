import CheinDesign
import SwiftUI

struct L01RootChrome<Actions: View>: View {
    let title: CheinCopy
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.cardGap) {
                Spacer(minLength: 0)
                actions()
            }
            .padding(.horizontal, CheinSpace.side)
            L01Text(title)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
        }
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

import SwiftUI
import CheinDesign

/// 收件箱 / 发件箱 switch (`.seg` in proto/pages/channel/zz-messages.js): a 42 pt capsule on the raised surface with a
/// white thumb that slides under the selected title (15 pt semibold, black on the thumb, grey elsewhere).
/// Behaves as the system segmented control: one selected value, `.selection` haptic, VoiceOver reads each title as a
/// selectable button with its selected state. Grows with Dynamic Type (the capsule height is scaled, never fixed text).
@MainActor
struct L06BoxSwitch: View {
    /// Space between the large title and the switch.
    static let top: CGFloat = CheinRadius.s

    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb
    /// `.seg` 42 pt tall with a 3 pt inset → 36 pt thumb.
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 36
    private let inset: CGFloat = 3

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                segment(index, title)
            }
        }
        .padding(inset)
        .background(CheinColor.surface, in: Capsule())
        .cheinHaptic(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
    }

    private func segment(_ index: Int, _ title: CheinCopy) -> some View {
        let on = index == selection
        return Button {
            guard !on else { return }
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.push) { selection = index }
        } label: {
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: height)
                .background {
                    if on {
                        Capsule()
                            .fill(CheinColor.primaryFill)
                            .matchedGeometryEffect(id: "thumb", in: thumb)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}

#Preview("收件箱 / 发件箱") {
    @Previewable @State var box = 0
    L06BoxSwitch(titles: [CheinCopy(zh: "收件箱 10", en: "Inbox 10"), CheinCopy(zh: "发件箱", en: "Sent")], selection: $box)
        .padding()
        .background(CheinColor.ground)
        .preferredColorScheme(.dark)
}

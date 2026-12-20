import SwiftUI
import CheinDesign

/// The prototype's segmented control (`ui.seg(…, 'segmented')`, `.seg.cyt-segmented` in
/// proto/pages/channel/00-r3-kit-1219f.js): a 9 pt rounded track on the system-fill token, 2 pt inset, a raised
/// 7 pt thumb that slides under the selected title; 14 pt titles, medium, selected semibold, all in primary ink.
/// Used by 收件箱 / 发件箱 (im-list) and 帖文 / 成就 / 关于 (friend-profile).
/// Behaves as the system segmented control: one selected value, `.selection` haptic, VoiceOver reads each title as a
/// selectable button with its selected state. Grows with Dynamic Type (the thumb height is scaled, never fixed text).
@MainActor
struct L06BoxSwitch: View {
    /// Space between the large title and the switch.
    static let top: CGFloat = CheinRadius.s

    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb
    /// `.cyt-segmented button { height: 32px }`.
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 32
    private let inset: CGFloat = 2

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                segment(index, title)
            }
        }
        .padding(inset)
        .background(palette.systemFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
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
                .font(.chein(.subhead, weight: on ? .semibold : .medium))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: height)
                .background {
                    if on {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(palette.raised)
                            .shadow(color: .black.opacity(0.12), radius: 4, y: 3)
                            .matchedGeometryEffect(id: "thumb", in: thumb)
                    }
                }
                .contentShape(Rectangle())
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

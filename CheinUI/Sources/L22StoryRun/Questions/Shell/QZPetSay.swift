import SRQuestions
import SwiftUI

public extension View {
    /// 宠物在题里说话的气泡，贴在它 150 × 159 的图上。
    func qzPetSays(_ visit: QZPetVisit, speaks: Bool, reduced: Bool) -> some View {
        contentShape(Rectangle()).overlay(alignment: .bottomTrailing) { QZPetSay(visit: visit, isOn: speaks && !visit.line.isEmpty && !visit.besideHint, reduced: reduced) }
    }
}

private struct QZPetSay: View {
    let visit: QZPetVisit, isOn: Bool, reduced: Bool
    @ScaledMetric(relativeTo: .callout) private var unit = 1.0

    var body: some View {
        let b = visit.bubble, isLeft = b.left != nil, scale = min(1.3, unit)
        ZStack(alignment: isLeft ? .bottomLeading : .bottomTrailing) {
            if isOn {
                QZPetSayFold(room: b.room, isBalanced: b.isBalanced) {
                    QZShellText(text: visit.line, type: b.type, scale: scale, font: .system(size: b.type.size * scale, weight: .semibold))
                }
                .underline(visit.offersHint)
                .foregroundStyle(Color(white: 0.067))
                .padding(.horizontal, b.padX).padding(.vertical, b.padY)
                .background { shape(b).fill(.white).shadow(color: .black.opacity(0.2), radius: 12, y: 8) }
                .contentShape(Rectangle().inset(by: visit.offersHint ? -8 : 0))
                .transition(.modifier(active: QZPetSayPop(isIn: false, anchor: UnitPoint(x: isLeft ? 0.1 : 0.9, y: 1)),
                                      identity: QZPetSayPop(isIn: true, anchor: UnitPoint(x: isLeft ? 0.1 : 0.9, y: 1))))
            }
        }
        .animation(reduced ? nil : .timingCurve(0.2, 0.9, 0.3, 1.2, duration: 0.28), value: isOn)
        .fixedSize()
        .scaleEffect(b.grow, anchor: .bottomTrailing)
        .alignmentGuide(.trailing) { d in b.left.map { d[.leading] - $0 } ?? d[.trailing] + b.right }
        .alignmentGuide(.bottom) { d in d[.bottom] + b.bottom }
    }

    private func shape(_ b: QZPetBubble) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: b.round, bottomLeadingRadius: b.tip == .bottomLeft ? b.sharp : b.round,
                               bottomTrailingRadius: b.tip == .bottomRight ? b.sharp : b.round, topTrailingRadius: b.tip == .topRight ? b.sharp : b.round, style: .circular)
    }
}

private struct QZPetSayPop: ViewModifier {
    let isIn: Bool, anchor: UnitPoint
    func body(content: Content) -> some View { content.scaleEffect(isIn ? 1 : 0.94, anchor: anchor).offset(y: isIn ? 0 : 8).opacity(isIn ? 1 : 0) }
}

/// 一行放得下就包紧；放不下就撑满最宽再折。
private struct QZPetSayFold: Layout {
    let room: Double?, isBalanced: Bool

    private func height(_ text: LayoutSubview, _ width: Double) -> Double { text.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let one = text.sizeThatFits(.unspecified)
        guard let room, one.width > room else { return one }
        return CGSize(width: room, height: height(text, room))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        var width = Double(bounds.width)
        if isBalanced, text.sizeThatFits(.unspecified).width > width {
            // 行数不变，能多窄就多窄，每行就差不多长
            let tall = height(text, width) + 0.5
            while width > 28, height(text, width - 2) <= tall { width -= 2 }
        }
        text.place(at: bounds.origin, proposal: ProposedViewSize(width: width, height: bounds.height))
    }
}

/// 排序排得太满，底下放不下气泡：有线索的那句话贴在「提示」右下（proto/kinds/order/pet.css 的 .od-tip）。
struct QZPetTip: View {
    let text: String, scale: Double, onTap: () -> Void
    var body: some View {
        Button(action: onTap) {
            QZShellText(text: text, type: .hint, scale: scale, font: .system(size: QZShellType.hint.size * scale, weight: .medium)).underline()
                .foregroundStyle(Color(white: 0.067)).padding(.horizontal, 14).frame(height: 36 * scale)
                .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 18, style: .circular))
                .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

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
    @Environment(\.srPetBubble) private var tone
    @ScaledMetric(relativeTo: .callout) private var unit = 1.0

    var body: some View {
        let b = visit.bubble, isLeft = b.left != nil, plain = min(1.3, unit), scale = plain * b.lift(spot: visit.spot, scale: plain)
        // 量真的字，最多四行；放不下先放宽，再不行拆成几段先后说
        let letter = b.type.size * scale, widest = b.widest(spot: visit.spot, screen: visit.screen), most = b.room.map { min(widest, $0 * max(1, scale)) } ?? widest
        let parts = SRPetRuler.parts(visit.line, letter: letter, weight: .semibold, most: most, widest: widest, comfy: .infinity)
        ZStack(alignment: isLeft ? .bottomLeading : .bottomTrailing) {
            if isOn {
                SRPetPages(parts: parts, seconds: { _ in visit.saySeconds / Double(max(1, parts.count)) }) { words in
                    QZPetWords(text: words, type: b.type, scale: scale, font: .system(size: letter, weight: .semibold), tone: tone).fixedSize()
                }
                .underline(visit.offersHint && tone.isPlain)
                .foregroundStyle(tone.ink.color)
                .padding(.horizontal, b.padX).padding(.vertical, b.padY)
                .petBubbleArrow(tone, isOn: visit.offersHint, pad: b.padX)
                .background { SRPetBubblePlate(tone: tone, corners: corners(b), isActive: visit.offersHint, shade: .init(alpha: 0.2, radius: 12, y: 8)) }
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

    private func corners(_ b: QZPetBubble) -> SRPetBubbleCorners {
        SRPetBubbleCorners(topLeft: b.round, topRight: b.round, bottomRight: b.tip == .bottomRight ? b.sharp : b.round, bottomLeft: b.tip == .bottomLeft ? b.sharp : b.round)
    }
}

/// 题里那句话。框由 `QZShellText` 撑，和原来一样大；有数字时把上了色的盖在同一处，行高、字距照它的算法。
private struct QZPetWords: View {
    let text: String, type: QZShellType, scale: Double, font: Font, tone: SRPetBubbleTone
    @State private var probe = CGSize.zero
    var body: some View {
        let whole = QZShellText(text: text, type: type, scale: scale, font: font)
        if tone.isPlain || !SRPetBubbleTone.cut(text).contains(where: \.isNumber) { whole } else {
            let gap = type.gap(natural: Double(probe.height), scale: scale)
            whole.hidden().overlay(alignment: .topLeading) {
                tone.text(text).font(font).kerning(type.kerning(width: Double(probe.width), scale: scale)).lineSpacing(gap).padding(.vertical, gap / 2).fixedSize()
            }
            .background { Text(QZShellType.probe).font(font).kerning(1).lineLimit(1).fixedSize().hidden().accessibilityHidden(true).onGeometryChange(for: CGSize.self) { $0.size } action: { probe = $0 } }
        }
    }
}

private struct QZPetSayPop: ViewModifier {
    let isIn: Bool, anchor: UnitPoint
    func body(content: Content) -> some View { content.scaleEffect(isIn ? 1 : 0.94, anchor: anchor).offset(y: isIn ? 0 : 8).opacity(isIn ? 1 : 0) }
}

/// 排序排得太满，底下放不下气泡：有线索的那句话贴在「提示」右下（proto/kinds/order/pet.css 的 .od-tip）。
struct QZPetTip: View {
    let text: String, scale: Double, onTap: () -> Void
    @Environment(\.srPetBubble) private var tone
    var body: some View {
        Button(action: onTap) {
            QZPetWords(text: text, type: .hint, scale: scale, font: .system(size: QZShellType.hint.size * scale, weight: .medium), tone: tone).underline(tone.isPlain)
                .foregroundStyle(tone.ink.color).padding(.horizontal, 14).frame(height: 36 * scale)
                .petBubbleArrow(tone, isOn: true, pad: 14)
                .background { SRPetBubblePlate(tone: tone, corners: .init(topLeft: 5, topRight: 18, bottomRight: 18, bottomLeft: 18), isActive: true) }
                .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.storyPress)
        .fixedSize()
    }
}

#if canImport(UIKit)
import SwiftUI
import UIKit

/// 拿系统真的字体量字，再照 SRPetTalk 折行、拆句。量过的、折过的都留着：气泡跟着宠物走时每一帧都来问。
@MainActor enum SRPetRuler {
    private struct Key: Hashable { var text: String, letter: Double, weight: Double, most: Double, widest: Double, comfy: Double, rows: Int }
    private struct Glyph: Hashable { var letter: Double, weight: Double, sign: Character }
    private static var folded: [Key: [[String]]] = [:], wide: [Glyph: Double] = [:]

    static func parts(_ text: String, letter: Double, weight: UIFont.Weight, most: Double, widest: Double, comfy: Double = SRWrap.say, rows: Int = SRPetTalk.rows) -> [[String]] {
        let key = Key(text: text, letter: letter, weight: Double(weight.rawValue), most: most, widest: widest, comfy: comfy, rows: rows)
        if let old = folded[key] { return old }
        // 留一个点的余地：一个字一个字量的，和整行排出来的会差一丝。
        let out = SRPetTalk.parts(text, letter: letter, most: most, widest: widest - 1, comfy: comfy, rows: rows, measure: ems(text, letter: letter, weight: weight))
        if folded.count > 200 { folded.removeAll() }
        folded[key] = out
        return out
    }
    /// 这一行画出来几个点宽。
    static func width(_ text: String, letter: Double, weight: UIFont.Weight) -> Double { ems(text, letter: letter, weight: weight)(text) * letter }
    /// 量这句话里的字：几个字宽。
    static func ems(_ text: String, letter: Double, weight: UIFont.Weight) -> (String) -> Double {
        let font = UIFont.systemFont(ofSize: CGFloat(letter), weight: weight)
        var table: [Character: Double] = [:]
        if wide.count > 4000 { wide.removeAll() }
        for sign in Set(text) {
            let key = Glyph(letter: letter, weight: Double(weight.rawValue), sign: sign)
            let points = wide[key] ?? Double((String(sign) as NSString).size(withAttributes: [.font: font]).width)
            wide[key] = points; table[sign] = points / max(1, letter)
        }
        return { [table] words in words.reduce(0.0) { $0 + (table[$1] ?? 1) } }
    }
    /// 系统字号把这一档放大了几倍。不在界面里的时候用。
    static func grown(_ style: UIFont.TextStyle) -> Double { Double(UIFontMetrics(forTextStyle: style).scaledValue(for: 100)) / 100 }
}

/// 拆成几段的话一段一段说，停在最后一段。
struct SRPetPages<Content: View>: View {
    let parts: [[String]], seconds: ([String]) -> Double
    @ViewBuilder let content: (String) -> Content
    @State private var seen: [[String]] = []
    @State private var at = 0
    var body: some View {
        let i = seen == parts ? min(at, parts.count - 1) : 0
        content(parts.indices.contains(i) ? parts[i].joined(separator: "\n") : "")
            .task(id: parts) {
                guard parts.count > 1 else { return }
                at = 0; seen = parts
                for i in parts.indices.dropLast() {
                    try? await Task.sleep(for: .seconds(seconds(parts[i])))
                    guard !Task.isCancelled else { return }
                    at = i + 1
                }
            }
    }
}

/// 一排放不下就换行，靠左。
struct SRPetFlow: Layout {
    var gap = SRPetTalk.chipGap
    private func rows(_ width: CGFloat?, _ sizes: [CGSize]) -> [[Int]] { SRPetTalk.flow(sizes.map { Double($0.width) }, room: Double(width ?? .infinity), gap: gap) }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }, all = rows(proposal.width, sizes)
        let wide = all.map { row in row.reduce(CGFloat(0)) { $0 + sizes[$1].width } + CGFloat(gap) * CGFloat(row.count - 1) }.max() ?? 0
        let tall = all.map { row in row.map { sizes[$0].height }.max() ?? 0 }.reduce(0, +) + CGFloat(gap) * CGFloat(max(0, all.count - 1))
        return CGSize(width: wide, height: tall)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var y = bounds.minY
        // 自己的宽是量出来的那么宽，再折一次会一样；多给一点，免得差一丝又掉下去一个。
        for row in rows(bounds.width + 0.5, sizes) {
            var x = bounds.minX
            for i in row { subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sizes[i])); x += sizes[i].width + CGFloat(gap) }
            y += (row.map { sizes[$0].height }.max() ?? 0) + CGFloat(gap)
        }
    }
}

/// 里面有多高就多高，最高到 height；再高就靠里面自己滚。
struct SRPetAtMost: Layout {
    var height: Double
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let one = subviews.first else { return .zero }
        let want = one.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? want.width, height: min(want.height, CGFloat(height)))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
}
#endif

import Foundation
import SRCore

/// 分类一轮的排版：上面左右两个类名，下面一句一句居中。照 kinds/sorting/kind.js 的 wrap / layout。
public struct QZSortingLayout: Equatable, Sendable {
    public struct Row: Equatable, Sendable { public var id: String, lines: [String], width: Double, top: Double, bottom: Double }
    public var left: Double, right: Double, middle: Double
    public var top: Double, bottom: Double, headHeight: Double, headLines: [[String]], fontSize: Double, rows: [Row]
    /// 类名用多大的字：平时 15，放不下时最小 12。
    public var headFont: Double
    public static let headSize = 15.0, headLeast = 12.0
    /// 字、字号、是不是类名（粗一号）。
    public typealias Measure = @Sendable (String, Double, Bool) -> Double
    /// 线从哪开始。
    public var start: Double { top + headHeight }

    public init(heads: [String], items: [QZItem], context: QZContext, measure: Measure) {
        left = 24; right = context.width - 24; middle = context.width / 2; top = context.top + 18
        let names = heads.map { $0.replacingOccurrences(of: #"\s*·\s*"#, with: "\n", options: .regularExpression) }, half = context.width / 2 - 63
        func fold(_ size: Double) -> [[String]] { names.map { Self.wrap($0, half) { measure($0, size, true) }.lines } }
        func tall(_ lines: [[String]], _ size: Double) -> Double { Double(lines.map(\.count).max() ?? 1) * size * 1.4 + 28 }
        let n = Double(max(1, items.count)), all = context.bottom - top, gap = 21.0
        var size = items.count < 4 ? 20.0 : 18, set: [(lines: [String], width: Double)] = [], total = 0.0
        var head = Self.headSize, headRows = fold(Self.headSize), headTall = tall(headRows, Self.headSize)
        // 先用窄一点的行宽，能少折行才用宽的。放不下：句子先缩到 12（原型到这里为止），再把类名从 15 缩到 12，还不够句子接着缩。
        while true {
            total = .infinity
            for width in [context.width - 158, context.width - 149] {
                let next = items.map { Self.wrap($0.text, width) { measure($0, size, false) } }
                let sum = next.reduce(0) { $0 + Double($1.lines.count) * size * 1.4 }
                if sum < total { set = next; total = sum }
            }
            if headTall + total + (size > 12 ? gap : 12) * (n + 1) <= all { break }
            if size <= 12, head > Self.headLeast {
                head -= 0.5; headRows = fold(head); headTall = tall(headRows, head)
            } else if size <= 8 { break } else { size -= 0.5 }
        }
        fontSize = size; headFont = head; headLines = headRows; headHeight = headTall
        let room = all - headTall
        let space = max(6, min(items.count < 4 ? 44 : 32, (room - total) / (n + 0.8)))
        var y = top + headHeight + space * 0.35
        rows = zip(items, set).map { item, cell in
            let h = Double(cell.lines.count) * size * 1.4; defer { y += h + space }
            return Row(id: item.id, lines: cell.lines, width: cell.width, top: y, bottom: y + h)
        }
        // 最挤的时候纸边收窄一点，不伸到「继续」底下
        bottom = min(y - space + max(12, min(20, space * 0.7)), max(y - space + 6, context.bottom))
    }

    /// 只有两行时优先断在标点；多行时行数不变、各行收匀。
    static func wrap(_ text: String, _ width: Double, _ measure: (String) -> Double) -> (lines: [String], width: Double) {
        var lines = QZText.wrap(text, width, measure); let n = lines.count, chars = Array(text)
        if n == 2, !text.contains("\n"), chars.count > 5 {
            var best = min(width, measure(text) * 0.64), cut: [String]?
            for i in 3..<(chars.count - 2) where "，。；：！？、,;".contains(chars[i - 1]) && !QZText.neverFirst.contains(chars[i]) {
                let a = String(chars[..<i]), b = String(chars[i...]), w = max(measure(a), measure(b))
                if w <= best { best = w; cut = [a, b] }
            }
            if let cut { return (cut, best) }
        }
        var w = width - 8
        while n > 1, w > width * 0.5 { let next = QZText.wrap(text, w, measure); if next.count > n { break }; lines = next; w -= 8 }
        return (lines, min(width + 20, lines.map { measure($0.trimmingCharacters(in: .whitespaces)) }.max() ?? 0))
    }
}

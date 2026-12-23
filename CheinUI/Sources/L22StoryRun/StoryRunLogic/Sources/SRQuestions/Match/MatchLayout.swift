import Foundation
import SRCore

// 连线的排版：左边整张的一行一行，右边撕下来的几条。照 kinds/match/kind.js 的 open / wrap / even / fit。
// 字宽由外面量，这里只断行、选字号、分行高。

public struct QZMatchLayout: Equatable, Sendable {
    public struct Cell: Equatable, Sendable { public var lines: [String], width: Double }
    /// 第一行的上沿、一行多高、左边从哪开始、撕口在哪、整张多宽。
    public var top: Double, row: Double, left: Double, seam: Double, sheet: Double
    public var fontSize: Double
    public var leftCells: [Cell], rightCells: [Cell]
    public typealias Measure = (String, Double) -> Double
    public var lineHeight: Double { fontSize * 1.4 }

    /// 撕下来的条，没贴上时离撕口多远。
    public static let loose = 17.0

    public init(left texts: [String], right strips: [String], context: QZContext, measure: Measure) {
        let start = context.top + 46, room = max(1, context.bottom - start), n = Double(max(1, strips.count))
        row = (min(126, room / n)).rounded(.down)
        top = (start + max(0, room - n * row) * 0.36).rounded()
        left = 8; sheet = context.width - 34; seam = left + (sheet / 2).rounded()
        let pad: Double = switch context.look { case .paper: 25; case .cyber: 20; default: 16 }
        let width = seam - left - pad - 17, height = row - (context.look == .cyber || context.look == .stardust ? 26 : 14)
        let all = texts + strips
        var best: (size: Double, lines: [[String]], total: Int)?, last: (Double, [[String]]) = (11.5, []), firstFit = 0.0
        // 先要最大的字；小一点能少折很多行就小一点，但不小于 15.5。
        for step in 0...15 {
            let size = 19 - Double(step) * 0.5
            if best != nil, size < max(15.5, firstFit - 3) { break }
            let lines = all.map { Self.even($0, width) { measure($0, size) } }; last = (size, lines)
            let most = lines.map(\.count).max() ?? 0, total = lines.reduce(0) { $0 + $1.count }
            guard Double(most) * size * 1.4 <= height, most < 4 || size < 15.5,
                  lines.allSatisfy({ $0.allSatisfy { measure($0, size) <= width + size * 0.8 } }) else { continue }
            if best == nil { firstFit = size }
            if best == nil || total < best!.total { best = (size, lines, total) }
        }
        // 还放不下：再往下缩到放得下为止，一个字也不切。
        var pick = best.map { ($0.size, $0.lines) } ?? last
        while best == nil, pick.0 > 8, Double(pick.1.map(\.count).max() ?? 0) * pick.0 * 1.4 > row - 4 {
            let size = pick.0 - 0.5; pick = (size, all.map { Self.even($0, width) { measure($0, size) } })
        }
        let size = pick.0; fontSize = size
        let cells = pick.1.map { Cell(lines: $0, width: $0.map { measure($0, size) }.max() ?? 0) }
        leftCells = Array(cells.prefix(texts.count)); rightCells = Array(cells.dropFirst(texts.count))
    }

    private static let neverFirst = Set("，。、：；！？」』）》”’)·,.;:!?%"), neverLast = Set("「『（《“‘(")

    static func wrap(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var tokens: [String] = [], last = 0
        for c in text {
            let g = c.isASCII && (c.isLetter || c.isNumber || ".%+#&'-".contains(c)) ? 1 : c.isWhitespace ? 2 : 0
            if g != 0, g == last { tokens[tokens.count - 1].append(c) } else { tokens.append(String(c)) }
            last = g
        }
        var lines: [String] = [], s = ""
        for t in tokens {
            let clings = t.count == 1 && neverFirst.contains(t.first!)
            if !s.isEmpty, !clings, measure(s + t) > width {
                if let c = s.last, neverLast.contains(c), s.count > 1 { lines.append(String(s.dropLast())); s = String(c) + t }
                else { lines.append(s); s = t.allSatisfy(\.isWhitespace) ? "" : t }
            } else { s += t }
        }
        if !s.allSatisfy(\.isWhitespace) { lines.append(s) }
        return lines.map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// 最后一行只剩一两个字时，把各行收匀，行数不变。
    static func even(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var best = wrap(text, width, measure); let n = best.count
        var w = width
        while n > 1, w > width * 0.66, best[n - 1].count < 4 { let next = wrap(text, w, measure); if next.count > n { break }; best = next; w -= 4 }
        return best
    }
}

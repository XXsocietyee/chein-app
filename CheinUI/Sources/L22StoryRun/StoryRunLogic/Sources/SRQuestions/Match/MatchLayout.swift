import Foundation
import SRCore

// 连线的排版：左边整张的一行一行，右边撕下来的几条。照 kinds/match/kind.js 的 open / wrap / even / fit。
// 字宽由外面量，这里只断行、选字号、分行高。

public struct QZMatchLayout: Equatable, Sendable {
    public struct Cell: Equatable, Sendable { public var lines: [String], width: Double }
    /// 第一行的上沿、一行多高、左边从哪开始、撕口在哪、整张多宽。
    public var top: Double, row: Double, left: Double, seam: Double, sheet: Double
    /// 题面底边。
    public var asked: Double
    public var fontSize: Double
    public var leftCells: [Cell], rightCells: [Cell]
    public typealias Measure = (String, Double) -> Double
    public var lineHeight: Double { fontSize * 1.4 }

    /// 撕下来的条，没贴上时离撕口多远。
    public static let loose = 17.0
    /// 网页半张多宽（390 宽，XS - X0）。屏幕再宽，字也按它断行；窄的把字号按比例收一点，四套主题的断行就都和网页一样。
    static let webHalf = 178.0
    /// 字不小于这个号。平时题面底下空 46 点；只有字要小过它时，才把这一截往上收，每条高一点，最少留 22 点。
    static let leastFont = 11.0, gaps: [Double] = [40, 34, 28, 22]

    public init(left texts: [String], right strips: [String], context: QZContext, measure: Measure) {
        let start = context.top + 46, room = max(1, context.bottom - start), n = Double(max(1, strips.count))
        row = (min(126, room / n)).rounded(.down)
        top = (start + max(0, room - n * row) * 0.36).rounded()
        asked = context.top; left = 8; sheet = context.width - 34; seam = left + (sheet / 2).rounded()
        let pad: Double = switch context.look { case .paper: 25; case .cyber: 20; default: 16 }
        let web = Self.webHalf - pad - 17, width = min(seam - left - pad - 17, web), k = width / web, height = row - (context.look == .cyber || context.look == .stardust ? 26 : 14)
        let all = texts + strips
        var best: (size: Double, lines: [[String]], total: Int)?, last: (Double, [[String]]) = (11.5, []), firstFit = 0.0
        // 先要最大的字；小一点能少折很多行就小一点，但不小于 15.5。
        for step in 0...15 {
            let z = 19 - Double(step) * 0.5, size = max(11.5, z * k)
            if best != nil, z < max(15.5, firstFit - 3) { break }
            let lines = all.map { Self.even($0, width) { measure($0, size) } }; last = (size, lines)
            let most = lines.map(\.count).max() ?? 0, total = lines.reduce(0) { $0 + $1.count }
            guard Double(most) * size * 1.4 <= height, most < 4 || z < 15.5,
                  lines.allSatisfy({ $0.allSatisfy { measure($0, size) <= width + size * 0.8 } }) else { continue }
            if best == nil { firstFit = z }
            if best == nil || total < best!.total { best = (size, lines, total) }
        }
        // 还放不下：再往下缩到放得下为止，一个字也不切。
        var pick = best.map { ($0.size, $0.lines) } ?? last
        while best == nil, pick.0 > 8, Double(pick.1.map(\.count).max() ?? 0) * pick.0 * 1.4 > row - 4 {
            let size = pick.0 - 0.5; pick = (size, all.map { Self.even($0, width) { measure($0, size) } })
        }
        if pick.0 < Self.leastFont {
            search: for gap in Self.gaps {
                let space = max(1, context.bottom - context.top - gap), tall = min(126, space / n).rounded(.down)
                for size in [12.0, 11.5, Self.leastFont] {
                    let lines = all.map { Self.even($0, width) { measure($0, size) } }
                    guard Double(lines.map(\.count).max() ?? 0) * size * 1.4 <= tall - 2 else { continue }
                    pick = (size, lines); row = tall; top = (context.top + gap + max(0, space - n * tall) * 0.36).rounded()
                    break search
                }
            }
        }
        let size = pick.0; fontSize = size
        let cells = pick.1.map { Cell(lines: $0, width: $0.map { measure($0, size) }.max() ?? 0) }
        leftCells = Array(cells.prefix(texts.count)); rightCells = Array(cells.dropFirst(texts.count))
    }

    /// 最后一行只剩一两个字时，把各行收匀，行数不变。
    static func even(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var best = QZText.wrap(text, width, measure); let n = best.count
        var w = width
        while n > 1, w > width * 0.66, best[n - 1].count < 4 { let next = QZText.wrap(text, w, measure); if next.count > n { break }; best = next; w -= 4 }
        return best
    }
}

/// 一行字怎么摆：方块字一个正好一个字号宽，网页的画布就是这样；系统字自己带负字距，整行交给它会窄，断行也跟着变。
/// 英文、数字连着的一段按字体自己的宽。
public enum QZMatchType {
    public struct Run: Equatable, Sendable { public var text: String, x: Double, isWide: Bool }

    public static func isWide(_ c: Character) -> Bool {
        guard let v = c.unicodeScalars.first?.value else { return false }
        return (0x2E80...0x9FFF).contains(v) || (0xAC00...0xD7A3).contains(v) || (0xF900...0xFAFF).contains(v)
            || (0xFF01...0xFF60).contains(v) || (0xFFE0...0xFFE6).contains(v) || (0x20000...0x3FFFF).contains(v)
    }
    /// 从行首算，每一段画在哪。`natural` 量字体自己的宽。
    public static func runs(_ text: String, _ size: Double, natural: QZMatchLayout.Measure) -> [Run] {
        var out: [Run] = [], x = 0.0
        for c in text {
            let wide = isWide(c)
            if !wide, let last = out.last, !last.isWide { out[out.count - 1].text.append(c) } else { out.append(Run(text: String(c), x: x, isWide: wide)) }
            x += wide ? size : natural(String(c), size)
        }
        return out
    }
    public static func measure(natural: @escaping QZMatchLayout.Measure) -> QZMatchLayout.Measure {
        { text, size in
            var total = 0.0
            for c in text { total += isWide(c) ? size : natural(String(c), size) }
            return total
        }
    }
}

/// 题面底下有话的时候，整张往下让；让不开就缩一点。照 kinds/match/kind.js:150 的 place。
/// 缩的时候横着绕屏幕正中、竖着绕第一行的上沿。
public struct QZMatchYield: Equatable, Sendable {
    public var y: Double, scale: Double
    public init(y: Double = 0, scale: Double = 1) { self.y = y; self.scale = scale }

    /// 话下面再空 20 点；整张最低到屏幕底上面 18 点。`message` 是那句话多高，0 就是没有。
    public static func target(_ l: QZMatchLayout, message: Double, screen: Double) -> QZMatchYield {
        let need = message > 0 ? l.asked + QZShellLayout.messageGap + message + 20 : 0, y = max(0, need - l.top)
        let tall = Double(max(l.leftCells.count, l.rightCells.count)) * l.row, room = screen - 18
        guard tall > 0, l.top + y + tall > room else { return QZMatchYield(y: y) }
        return QZMatchYield(y: y, scale: max(0.7, (room - l.top - y) / tall))
    }
    /// 外壳那句话多高：最多两行。
    public static func height(_ text: String, width: Double, measure: QZMatchLayout.Measure) -> Double {
        guard !text.allSatisfy(\.isWhitespace) else { return 0 }
        let type = QZShellType.message, rows = QZText.wrap(text, width - QZShellLayout.side * 2) { measure($0, type.size) }.count
        return (Double(min(2, max(1, rows))) * type.line()).rounded()
    }
    /// 网页每帧走剩下的五分之一；减弱动态直接到。
    mutating func step(_ dt: Double, to goal: QZMatchYield, reduced: Bool) {
        let q = reduced ? 1 : 1 - pow(0.8, dt * 60)
        y += (goal.y - y) * q; scale += (goal.scale - scale) * q
        if abs(goal.y - y) < 0.3 { y = goal.y }
        if abs(goal.scale - scale) < 0.002 { scale = goal.scale }
    }
}

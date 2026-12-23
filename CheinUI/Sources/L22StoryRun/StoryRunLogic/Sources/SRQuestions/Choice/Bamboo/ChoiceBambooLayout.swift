import Foundation
import SRCore

// 竹简的排字：先找能放下的最大字号。照 kinds/choice/kind.js 的 wrap / bal / split / layout。
// 字有多宽由外面量（界面用 CoreText，测试用估算），这里只管断行和分高度。

public struct QZChoiceBambooFont: Equatable, Sendable {
    public var size: Double, big: Bool
    public init(size: Double, big: Bool) { self.size = size; self.big = big }
}

public struct QZChoiceBambooLine: Equatable, Sendable {
    public var text: String, font: QZChoiceBambooFont, width: Double, height: Double
}

public struct QZChoiceBambooSlatLayout: Equatable, Sendable {
    public var lines: [QZChoiceBambooLine], width: Double, height: Double
    /// 展开时占的上下沿。
    public var top: Double, extent: Double
}

public struct QZChoiceBambooLayout: Equatable, Sendable {
    public var slats: [QZChoiceBambooSlatLayout]
    /// 都很短就居中，否则从 44 起左对齐。
    public var centered: Bool
    public var tight: Bool

    public typealias Measure = (String, QZChoiceBambooFont) -> Double
    /// 两头的废层厚度；压扁以后剩多高。
    public static let cap = 16.0, flat = 11.0
    static let sizes: [(size: Double, big: Bool, tight: Bool)] = [
        (50, true, false), (46, true, false), (42, true, false), (38, true, false), (34, true, false), (31, true, false), (28, true, false), (25, true, false),
        (20, false, false), (18.5, false, false), (17, false, false), (16, false, false), (15, false, false), (14, false, false), (14, false, true), (13, false, true)]

    public init(texts: [String], context: QZContext, measure: Measure) {
        let column = context.width - 92, room = context.bottom - context.top - Self.cap * 2
        var chosen: [(lines: [QZChoiceBambooLine], w: Double, h: Double, need: Double)] = [], isTight = false
        for (step, s) in Self.sizes.enumerated() {
            // 回应由服务器给，提前不知道多长：先留两行的地方。
            let pad = s.tight ? 16.0 : 40.0, reply = s.tight ? 46.0 : 65.0, floor = s.tight ? 44.0 : 52.0
            var fits = true, total = 0.0; chosen = []; isTight = s.tight
            for text in texts {
                let (head, tail) = Self.split(text), font = QZChoiceBambooFont(size: s.size, big: s.big)
                let small = QZChoiceBambooFont(size: s.big ? max(15.5, s.size * 0.54) : s.size * 0.88, big: false)
                let first = Self.balance(head, column) { measure($0, font) }
                let rest = tail.isEmpty ? [] : Self.balance(tail, column) { measure($0, small) }
                let lines = first.map { Self.line($0, font, measure) } + rest.map { Self.line($0, small, measure) }
                if s.big {
                    if first.count > (s.size > 30 ? 1 : 2) || lines.count > 3 { fits = false }
                    // 一句话断在半截，而小一号能断在标点上：换小一号。
                    if s.size > 25, first.dropLast().contains(where: { !Self.stops.contains($0.last ?? " ") }) {
                        let parts = Self.clauses(head), f25 = QZChoiceBambooFont(size: 25, big: true)
                        if parts.count > 1, parts.allSatisfy({ measure($0, f25) <= column }) { fits = false }
                    }
                }
                let w = lines.map(\.width).max() ?? 0, h = lines.reduce(0) { $0 + $1.height }
                let need = max(h + pad, reply, floor); total += need
                chosen.append((lines, w, h, need))
            }
            if (fits && total <= room) || step == Self.sizes.count - 1 { break }
        }
        let sum = chosen.reduce(0) { $0 + $1.need }, squeeze = min(1, room / max(1, sum))
        let extra = max(0, min(room - sum, sum * 0.42)), height = sum * squeeze + extra
        var y = context.top + Self.cap + (room - height) * 0.55
        tight = isTight
        centered = chosen.allSatisfy { $0.lines.count < 3 && $0.w < 220 && ($0.lines.first?.font.big ?? false) }
        slats = chosen.map { c in
            let extent = c.need * squeeze + extra * c.need / max(1, sum); defer { y += extent }
            return QZChoiceBambooSlatLayout(lines: c.lines, width: c.w, height: c.h, top: y, extent: extent)
        }
    }

    // MARK: 断行

    static let stops: Set<Character> = ["，", "。", "；", "：", "→", "！", "？"]
    private static let clauseEnds: Set<Character> = ["→", "，", "；", "。", "："]
    private static let neverFirst: Set<Character> = Set("，。？！、：；」』》）”’…→%")
    private static let neverLast: Set<Character> = Set("「『《（“‘")

    private static func line(_ text: String, _ font: QZChoiceBambooFont, _ measure: Measure) -> QZChoiceBambooLine {
        QZChoiceBambooLine(text: text, font: font, width: measure(text, font), height: font.size * (font.big ? 1.16 : 1.38))
    }

    /// 英文、数字、破折号、省略号整段不断。
    static func tokens(_ text: String) -> [String] {
        func group(_ c: Character) -> Int {
            if c.isASCII, c.isLetter || c.isNumber || c == ":" || c == "." || c == "-" { return 1 }
            return c == "—" ? 2 : c == "…" ? 3 : 0
        }
        var out: [String] = [], last = 0
        for c in text {
            let g = group(c)
            if g != 0, g == last { out[out.count - 1].append(c) } else { out.append(String(c)) }
            last = g
        }
        return out
    }

    static func wrap(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var lines: [String] = [], current = ""
        for var token in tokens(text) {
            if !current.isEmpty, measure(current + token) > width, let head = token.first, !neverFirst.contains(head) {
                if let tail = current.last, neverLast.contains(tail), current.count > 1 { current.removeLast(); token = String(tail) + token }
                lines.append(current)
                current = token.allSatisfy(\.isWhitespace) ? "" : token
            } else { current += token }
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }

    static func clauses(_ text: String) -> [String] {
        var out: [String] = [], s = ""
        for c in text { s.append(c); if clauseEnds.contains(c) { out.append(s); s = "" } }
        if !s.isEmpty { out.append(s) }
        return out
    }

    /// 行数不变的前提下，优先断在标点，再把各行收得一样长。
    static func balance(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var best = wrap(text, width, measure); let count = best.count
        guard count > 1 else { return best }
        let parts = clauses(text)
        if parts.count > 1 {
            var rows: [String] = [], s = ""
            for p in parts { if !s.isEmpty, measure(s + p) > width { rows.append(s); s = p } else { s += p } }
            rows.append(s)
            if rows.count == count, rows.allSatisfy({ measure($0) <= width + 1 }) { return rows }
        }
        var w = width
        while w > width * 0.4 { let next = wrap(text, w, measure); if next.count > count { break }; best = next; w -= 6 }
        return best
    }

    /// 「名字（说明）」「名字——说明」拆成大字和小字。
    static func split(_ text: String) -> (String, String) {
        let chars = Array(text)
        guard chars.count > 2 else { return (text, "") }
        for i in 1...min(14, chars.count - 1) {
            let rest = chars[i...]
            if (rest.first == "（" && rest.last == "）" && rest.count > 2) || (rest.count > 2 && rest.starts(with: "——")) {
                return (String(chars[..<i]), String(rest))
            }
        }
        return (text, "")
    }
}

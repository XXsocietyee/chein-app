import Foundation
import SRCore

/// 手写的一句怎么断行、用多大的字、每个字歪多少。数字照原型 echo.js 的 `wrap` / `fit` 和 kind.js 的 `hand`。
public struct StoryInkLayout: Equatable, Sendable {
    public struct Glyph: Equatable, Sendable {
        public var text: String
        public var x: Double, width: Double     // 在这一行里的位置
        public var scale: Double, dy: Double, turn: Double // 手写的不齐：大小、高低（点）、斜度（弧度）
        public var center: Double { x + width / 2 }
    }
    public struct Line: Equatable, Sendable {
        public var start: Double                // 整句里走到这一行开头的长度
        public var width: Double, glyphs: [Glyph]
        public var text: String { glyphs.map(\.text).joined() }
    }

    public static let lineRatio = 1.42
    /// 中文之外的字有多宽（以字号 1 为单位）由外面量好传进来。
    public typealias Measure = (Character, Double) -> Double

    public var fontSize: Double, lines: [Line]
    public var lineHeight: Double { fontSize * Self.lineRatio }
    public var width: Double { lines.map(\.width).max() ?? 0 }
    public var height: Double { Double(lines.count) * lineHeight }
    public var length: Double { lines.reduce(0) { $0 + $1.width } }

    /// 记下来的断行还能放进这个宽度就照旧，放不下才重新断。
    public init(text: String, fontSize: Double, width: Double, keep: [String]? = nil, measure: Measure = StoryInkLayout.plainMeasure) {
        self.fontSize = fontSize
        var rows: [[(Character, Double)]] = []
        if let keep, !keep.isEmpty, keep.joined() == text {
            rows = keep.map { Self.cells($0, fontSize, measure) }
            if rows.contains(where: { $0.reduce(0) { $0 + $1.1 } > width + 0.5 }) { rows = [] }
        }
        if rows.isEmpty {
            let cells = Self.cells(text, fontSize, measure)
            rows = Self.wrap(cells, width: width).map { Array(cells[$0]) }
        }
        var hand = Hand(text), at = 0.0
        lines = rows.map { row in
            var x = 0.0
            let glyphs = row.map { cell -> Glyph in
                let turn = hand.next(isMark: Self.isMark(cell.0))
                defer { x += cell.1 }
                return Glyph(text: String(cell.0), x: x, width: cell.1, scale: turn.scale, dy: turn.dy, turn: turn.turn)
            }
            defer { at += x }
            return Line(start: at, width: x, glyphs: glyphs)
        }
    }

    /// 放得下的最大字号，一点一点往下试。
    public static func fit(_ text: String, width: Double, height: Double, from high: Double, to low: Double,
                           measure: Measure = StoryInkLayout.plainMeasure) -> Double {
        var size = high
        while size > low {
            let made = StoryInkLayout(text: text, fontSize: size, width: width, measure: measure)
            if made.height <= height, made.width <= width + 0.5 { return size }
            size -= 1
        }
        return min(high, low)
    }

    /// 正文里要自己断行的一句（支线那一行、结局最后几行）：末尾给箭头或骰子留出 `trailing`，它不会单独掉到下一行。
    public static func rows(_ text: String, fontSize: Double, width: Double, trailing: Double = 0,
                            measure: Measure = StoryInkLayout.plainMeasure) -> [String] {
        let made = StoryInkLayout(text: text, fontSize: fontSize, width: width, measure: measure)
        guard trailing > 0, let last = made.lines.last, last.width + trailing > width else { return made.lines.map(\.text) }
        return StoryInkLayout(text: text, fontSize: fontSize, width: max(fontSize, width - trailing), measure: measure).lines.map(\.text)
    }

    /// 墨不够了：写到大约四分之三就停，停在两个字中间，不停在标点上。
    public var cutAt: Double {
        let count = lines.reduce(0) { $0 + $1.glyphs.count }
        let want = length * (count < 5 ? 0.62 : 0.74)
        let edges = lines.flatMap { line in line.glyphs.filter { !"，。、；：！？…—".contains($0.text) }.map { line.start + $0.x } }.dropFirst()
        return edges.min { abs($0 - want) < abs($1 - want) } ?? want
    }

    public static func plainMeasure(_ c: Character, _ size: Double) -> Double {
        isWide(c) ? size : size * (c == " " ? 0.28 : 0.56)
    }

    static func isWide(_ c: Character) -> Bool { (c.unicodeScalars.first?.value ?? 0) > 0x2e7f }
    private static func cells(_ text: String, _ size: Double, _ measure: Measure) -> [(Character, Double)] {
        text.filter { !$0.isNewline }.map { ($0, isWide($0) ? size : measure($0, size)) }
    }

    // MARK: 断行

    static let noHead: Set<Character> = Set("，。、；：！？）」』》】…—·,.;:!?)%")
    static let noTail: Set<Character> = Set("（「『《【(")
    private static let pause: Set<Character> = Set("，。：；！？—、")
    static func isMark(_ c: Character) -> Bool { noHead.contains(c) || noTail.contains(c) }
    private static func isWord(_ c: Character) -> Bool { c.isASCII && (c.isLetter || c.isNumber || c == "_") }

    /// 行数最少，尽量断在标点后面，长短差不多，最后不剩一个字；标点不到行首。
    static func wrap(_ cells: [(Character, Double)], width: Double) -> [Range<Int>] {
        let n = cells.count
        guard n > 0, width > 0 else { return n > 0 ? [0..<n] : [] }
        var sum = [0.0]
        for cell in cells { sum.append(sum[sum.count - 1] + cell.1) }
        let words = wordStarts(cells.map(\.0))
        var best = [0.0] + Array(repeating: Double.infinity, count: n), from = Array(repeating: 0, count: n + 1)
        for i in 1...n {
            for j in stride(from: i - 1, through: 0, by: -1) {
                let w = sum[i] - sum[j]
                if w > width + 0.5, j < i - 1 { break } // 一个字就比整行宽：自己占一行
                let slack = max(0, width - w) / width
                var cost = best[j] + 1.1 + slack * slack * 0.9
                if i < n {
                    let next = cells[i].0, last = cells[i - 1].0
                    if !words.contains(i) { cost += 0.55 }
                    if noHead.contains(next) || noTail.contains(last) || (isWord(next) && isWord(last)) { cost += 6 }
                    if i - j > 1, "，。：；！？".contains(cells[i - 2].0) { cost += 0.6 }
                    if pause.contains(last) { cost -= 0.7 }
                } else if j > 0, i - j < 3 { cost += 0.8 }
                if cost < best[i] { best[i] = cost; from[i] = j }
            }
        }
        var out: [Range<Int>] = [], i = n
        while i > 0 { out.insert(from[i]..<i, at: 0); i = from[i] }
        return out
    }

    private static func wordStarts(_ chars: [Character]) -> Set<Int> {
        #if canImport(Darwin)
        let text = String(chars)
        var starts: Set<Int> = []
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, range, _, _ in
            starts.insert(text.distance(from: text.startIndex, to: range.lowerBound))
            starts.insert(text.distance(from: text.startIndex, to: range.upperBound))
        }
        return starts
        #else
        return Set(chars.indices) // Linux 上没有中文分词，验收时不计这一项
        #endif
    }

    // MARK: 手写的不齐

    /// 同一句每次都歪得一样。
    struct Hand {
        private var seed = 11
        init(_ text: String) { for c in text { seed = (seed * 31 + Int(c.utf16.first ?? 0)) % 99991 } }
        private mutating func roll() -> Double { seed = (seed * 16807 + 11) % 2147483647; return Double(seed) / 2147483647 }
        mutating func next(isMark: Bool) -> (scale: Double, dy: Double, turn: Double) {
            let scale = isMark ? 1 : 1.12 + roll() * 0.10
            return (scale, (roll() - 0.5) * 2.2, (roll() - 0.5) * 0.07)
        }
    }
}

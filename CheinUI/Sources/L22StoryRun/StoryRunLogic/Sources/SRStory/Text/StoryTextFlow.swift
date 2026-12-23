import Foundation
import SRCore

/// 正文的排版数字，量自原型（390 宽，页面计算后的样式）。乘上系统字号的倍数再用。
public struct StoryTextMetrics: Equatable, Sendable {
    public var size: Double        // 字号
    public var leading: Double     // 行高是字号的几倍
    public var tracking: Double    // 字距，占字号的比例
    public var gap: Double         // 段落后面的空，不随字号变
    public var inkOpacity: Double
    /// 红格信笺：每一行字下面一道线，段后空一整行，格子才接得上。
    public var ruled: Bool

    public init(look: Look, pal: Palette) {
        let paper = look == .paper
        size = paper ? 18 : 16
        leading = paper ? 1.95 : 1.9
        tracking = look == .stardust ? 0.01 : 0.02
        ruled = paper && pal == .red
        gap = ruled ? 0 : 22
        inkOpacity = paper ? 1 : 0.86
    }

    public func lineHeight(scale: Double) -> Double { size * leading * scale }

    /// 段落的高。红格那一行空行算在里面。
    public func height(lines: Int, scale: Double) -> Double { Double(lines + (ruled && lines > 0 ? 1 : 0)) * lineHeight(scale: scale) }
}

/// 断行和标点。
public enum StoryTextFlow {
    /// 句尾给骰子留的空位，跟着前一个字走，不会单独掉到下一行。
    public static let slot: Character = "\u{FFFC}"
    static let notFirst = Set("\u{FFFC}，。、；：！？…”’」』）》】〉〕］｝·～,.;:!?)]}%‰℃")
    static let notLast = Set("“‘「『（《【〈〔［｛([{")
    static let pairs = Set("—…")

    /// 能不能在第 `index` 个字前面换行：标点不在行首，左引号左括号不在行尾，破折号和省略号不拆开。
    /// 一整行都是标点时放行，不然排不下。
    public static func mayBreak(before index: Int, in text: [Character]) -> Bool {
        guard index > 0, index < text.count else { return true }
        func bad(_ i: Int) -> Bool {
            notFirst.contains(text[i]) || notLast.contains(text[i - 1]) || (pairs.contains(text[i]) && text[i] == text[i - 1])
        }
        guard bad(index) else { return true }
        return index >= 8 && (index - 7...index).allSatisfy(bad)
    }

    /// 带骰子的那一句：骰子接在字后面，句号让位给它；掷过以后也一样，字不会动。其他正文一字不改。
    public static func beforeDie(_ text: String) -> String {
        var s = Substring(text)
        while let last = s.last, last.isWhitespace { s.removeLast() }
        guard s.last == "。" else { return text }
        s.removeLast()
        return String(s)
    }

    /// 星尘的字跟着滚动远近：离开读的地方就淡下去、退后一点。其他三套不动。
    /// `top`、`height` 是段落，`viewport` 是滚动区。段落比读的地方还高时，只要压着那一段就是全亮，字号再大也读得完。
    public static func depth(top: Double, height: Double, viewport: Double) -> (opacity: Double, shift: Double, scale: Double) {
        guard viewport > 0 else { return (1, 0, 1) }
        let mid = top + height / 2, spare = max(0, height / 2 - viewport * 0.13)
        let t = StoryImageReveal.unit((mid - spare - viewport * 0.56) / (viewport * 0.36))
        let u = StoryImageReveal.unit((viewport * 0.3 - mid - spare) / (viewport * 0.2))
        return ((1 - t * t) * (1 - u * 0.92), t * 34 - u * 14, 1 - t * 0.1 - u * 0.05)
    }

    /// 段落露出四成就开始显字；比屏幕还高的段落，占到屏幕四成也算。
    public static func appears(top: Double, height: Double, viewport: Double) -> Bool {
        let seen = min(top + height, viewport) - max(top, 0)
        return seen > 0 && seen >= 0.4 * min(height, viewport)
    }

    /// 同上，按画出来的位置算：星尘在下面时往下挪、缩小一点，所以晚一点才开始。
    public static func appears(look: Look, top: Double, height: Double, viewport: Double) -> Bool {
        guard look == .stardust else { return appears(top: top, height: height, viewport: viewport) }
        let d = depth(top: top, height: height, viewport: viewport)
        return appears(top: top + height * (1 - d.scale) / 2 + d.shift, height: height * d.scale, viewport: viewport)
    }
}

/// 排好的一行：第几个字到第几个字，每个字的左右边（`edges` 比字数多一个）。
public struct StoryTextLine: Equatable, Sendable {
    public var range: Range<Int>, edges: [Double]
    public init(range: Range<Int>, edges: [Double]) { self.range = range; self.edges = edges }
    public var width: Double { edges.last ?? 0 }
}

/// 排好的一段。显字和找字都用这一份，两边不会对不上。
public struct StoryTextPlan: Equatable, Sendable {
    public var chars: [Character], lines: [StoryTextLine], lineHeight: Double
    public init(chars: [Character], lines: [StoryTextLine], lineHeight: Double) { self.chars = chars; self.lines = lines; self.lineHeight = lineHeight }

    public struct Box: Equatable, Sendable { public var x: Double, y: Double, width: Double, height: Double }

    /// 第 `index` 个字在段落里的框。
    public func box(at index: Int) -> Box? {
        guard let row = lines.firstIndex(where: { $0.range.contains(index) }) else { return nil }
        let line = lines[row], i = index - line.range.lowerBound
        guard i + 1 < line.edges.count else { return nil }
        return Box(x: line.edges[i], y: Double(row) * lineHeight, width: line.edges[i + 1] - line.edges[i], height: lineHeight)
    }

    /// 一个词每个字的框。`nth` 是第几次出现，从 0 数。跨行也行。
    public func boxes(of word: String, nth: Int = 0) -> [Box] {
        let w = Array(word)
        guard !w.isEmpty, nth >= 0, chars.count >= w.count else { return [] }
        var left = nth
        for i in 0...(chars.count - w.count) where Array(chars[i..<i + w.count]) == w {
            if left == 0 { return (i..<i + w.count).compactMap(box(at:)) }
            left -= 1
        }
        return []
    }
}

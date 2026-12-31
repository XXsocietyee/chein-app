import Foundation
#if os(Linux)
import _FoundationICU
#endif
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

    private static let shuts = Set("，。、；：」』）》】〉〕］｝"), opens = Set("「『（《【〈〔［｛")
    /// 第几个字后面要收回半个字：全角标点挨着时，中间那半个空挤掉，和浏览器一样。
    public static func squeezes(_ text: [Character]) -> [Int] {
        text.indices.dropLast().filter { i in
            let next = text[i + 1]
            return shuts.contains(text[i]) ? shuts.contains(next) || opens.contains(next) : opens.contains(text[i]) && opens.contains(next)
        }
    }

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

    /// 最后一行只剩一个字（不算标点和骰子）时，从第几个字起一定要换到下一行，凑够三个字；不用改就是 nil。
    /// `lines` 是每行从第几个字开始。尽量在词的前面断，不把一个词拆成两半。
    public static func lastBreak(lines: [Int], in text: [Character]) -> Int? {
        guard lines.count > 1, let last = lines.last, last < text.count else { return nil }
        func counts(_ i: Int) -> Bool { !notFirst.contains(text[i]) && !notLast.contains(text[i]) && !pairs.contains(text[i]) && !text[i].isWhitespace }
        guard (last..<text.count).filter(counts).count < 2 else { return nil }
        let first = lines[lines.count - 2], floor = first + (last - first) / 2, words = wordStarts(text)
        var seen = (last..<text.count).filter(counts).count, plain: Int?
        for i in stride(from: last - 1, to: floor, by: -1) {
            if counts(i) { seen += 1 }
            guard seen >= 3, mayBreak(before: i, in: text) else { continue }
            if words.contains(i) { return i }
            if plain == nil { plain = i }
            if seen >= 6 { break }
        }
        return plain
    }

    private static func wordStarts(_ text: [Character]) -> Set<Int> {
        #if os(Linux)
        // Linux Foundation provides ICU word boundaries instead of CFStringTokenizer.
        let units = Array(String(text).utf16)
        return units.withUnsafeBufferPointer { buffer in
            var status = U_ZERO_ERROR
            guard let t = ubrk_open(UBRK_WORD, "zh_Hans", buffer.baseAddress, Int32(buffer.count), &status) else { return [] }
            defer { ubrk_close(t) }
            var boundary = ubrk_first(t), offset = 0, starts: Set<Int> = []
            for (i, c) in text.enumerated() {
                while boundary != UBRK_DONE && boundary < offset { boundary = ubrk_next(t) }
                // ICU can join an aspect particle to the preceding verb.
                if boundary == offset || "了着过".contains(c) { starts.insert(i) }
                offset += c.utf16.count
            }
            return starts
        }
        #else
        let s = String(text) as CFString
        guard let t = CFStringTokenizerCreate(nil, s, CFRange(location: 0, length: CFStringGetLength(s)), kCFStringTokenizerUnitWordBoundary, Locale(identifier: "zh-Hans") as CFLocale) else { return [] }
        var at = 0, index: [Int: Int] = [:], out: Set<Int> = []
        for (i, c) in text.enumerated() { index[at] = i; at += c.utf16.count }
        while !CFStringTokenizerAdvanceToNextToken(t).isEmpty { if let i = index[CFStringTokenizerGetCurrentTokenRange(t).location] { out.insert(i) } }
        return out
        #endif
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

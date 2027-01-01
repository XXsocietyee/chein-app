import Foundation
import SRCore

/// 排好的一句话：字号、断好的行；`scale` 只在最小字号也放不下时小于 1，一个字都不截。
public struct StoryCardLines: Equatable, Sendable {
    public var size: Double, lines: [String], scale: Double
    public static let lead = 1.42
    /// 行高是字号的几倍：手写的一句 1.42，印刷的一句 1.5。
    public var leading = 1.42
    public var lineHeight: Double { size * leading }
    public var height: Double { Double(lines.count) * lineHeight }
}

/// 卡上写什么：原样照服务器给的，缺就是 nil。
public enum StoryCardWords {
    /// 一个字在某个字号下的宽。界面传真字体量出来的，默认按半角半宽算。
    public typealias Measure = (Character, Double) -> Double
    public static let plainWidth: Measure = { c, size in isWide(c) ? size : size * 0.5 + (c == " " ? 0 : 0.4) }
    public static func isWide(_ c: Character) -> Bool { (c.unicodeScalars.first?.value ?? 0) > 0x2E7F }

    // MARK: 主角那句

    public enum Hero: Equatable, Sendable {
        case said(StorySaid)
        case ending(String)
        public var text: String { switch self { case .said(let s): s.text; case .ending(let t): t } }
    }

    /// 写过的话；没写过就用结局的最后一句；都没有就空着。
    public static func hero(said: StorySaid?, ending: StoryEnding) -> Hero? {
        if let said, !clean(said.text).isEmpty { return .said(said) }
        return lastSentence(of: ending).map(Hero.ending)
    }

    /// 结局最后一段里不超过 44 字的最后一句；都超过就用最后一句本身。行首的破折号去掉。
    public static func lastSentence(of ending: StoryEnding) -> String? {
        let text = ending.blocks.compactMap { block -> String? in if case .text(let t) = block.kind { t } else { nil } }.joined(separator: "\n")
        guard let line = text.components(separatedBy: .newlines).map(clean).last(where: { !$0.isEmpty }) else { return nil }
        let all = split(line)
        guard var pick = all.last(where: { $0.count <= 44 }) ?? all.last else { return nil }
        if pick.hasPrefix("——") { pick = clean(String(pick.dropFirst(2))) }
        return pick.isEmpty ? nil : pick
    }

    /// echo.js `split`：按句断开，引号里的不拆。
    public static func split(_ text: String) -> [String] {
        let open = Set("「“『（"), close = Set("」”』）"), stop = Set("。！？!?…"), quoteEnd = Set("」”』")
        let a = Array(text)
        var out: [String] = [], depth = 0, s = ""
        for (i, c) in a.enumerated() {
            s.append(c)
            if open.contains(c) { depth += 1 }
            if close.contains(c) { depth = max(0, depth - 1) }
            guard depth == 0 else { continue }
            let ends = stop.contains(c) || (quoteEnd.contains(c) && i > 0 && "。！？…".contains(a[i - 1]))
            let goesOn = i + 1 < a.count && (stop.contains(a[i + 1]) || close.contains(a[i + 1]))
            if ends && !goesOn { out.append(clean(s)); s = "" }
        }
        if !clean(s).isEmpty { out.append(clean(s)) }
        return out
    }

    /// 「结局 · 她自己来拿」只留后半截。
    public static func endingName(_ name: String) -> String {
        let t = clean(name)
        guard t.hasPrefix("结局"), let dot = t.firstIndex(of: "·") else { return t }
        let between = t[t.index(t.startIndex, offsetBy: 2)..<dot].filter { !$0.isWhitespace }
        guard between.allSatisfy({ "一二三四五六七八九十".contains($0) }) else { return t }
        let rest = clean(String(t[t.index(after: dot)...]))
        return rest.isEmpty ? t : rest
    }

    public static func clean(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: 字号和断行

    /// 正面那句的地方：有骰子 254 × 122，没有骰子 254 × 190；18 到 46 号。
    public static func front(_ hero: Hero, dice: Bool, wordStarts: Set<Int>? = nil, measure: @escaping Measure = plainWidth) -> StoryCardLines {
        var said: StorySaid?
        if case .said(let s) = hero { said = s }
        return fit(hero.text, width: 254, height: dice ? 122 : 190, max: 46, min: 18, said: said, wordStarts: wordStarts, measure: measure)
    }
    /// 背面支线那句：256 × 60，16 到 26 号。
    public static func back(_ said: StorySaid, wordStarts: Set<Int>? = nil, measure: @escaping Measure = plainWidth) -> StoryCardLines {
        fit(said.text, width: 256, height: 60, max: 26, min: 16, said: said, wordStarts: wordStarts, measure: measure)
    }

    /// echo.js `INK.fit`：从大到小一号一号试，放得下就用。写的时候正好是这个字号、断行也放得下，就用当时的断行。
    public static func fit(_ text: String, width: Double, height: Double, max hi: Double, min lo: Double, said: StorySaid? = nil,
                           wordStarts: Set<Int>? = nil, measure: @escaping Measure = plainWidth) -> StoryCardLines {
        let chars = Array(clean(text).map { $0.isNewline ? " " : $0 })
        func lines(_ size: Double) -> [String] {
            wrap(chars, widths: chars.map { measure($0, size) }, width: width, wordStarts: wordStarts).map { String(chars[$0]) }
        }
        var size = hi, rows = lines(hi)
        while size > lo, Double(rows.count) * (size * StoryCardLines.lead) > height { size -= 1; rows = lines(size) }
        if let said, said.fontSize == size, let own = said.lines, own.joined() == String(chars),
           own.allSatisfy({ $0.reduce(0) { $0 + measure($1, size) } <= width + 0.5 }), Double(own.count) * size * StoryCardLines.lead <= height { rows = own }
        let tall = Double(rows.count) * size * StoryCardLines.lead
        return StoryCardLines(size: size, lines: rows, scale: tall > height ? height / tall : 1)
    }

    /// echo.js `wrap`：行数少，尽量断在标点后面，长短差不多，最后不剩一个字。
    public static func wrap(_ c: [Character], widths: [Double], width W: Double, wordStarts seg: Set<Int>? = nil) -> [Range<Int>] {
        let n = c.count
        guard n > 0 else { return [] }
        let noHead = Set("，。、；：！？）」』》】…—·,.;:!?)%"), noTail = Set("（「『《【("), pause = Set("，。：；！？"), good = Set("，。：；！？—、")
        func word(_ ch: Character) -> Bool { ch.isASCII && (ch.isLetter || ch.isNumber || ch == "_") }
        var sum = [0.0]
        for w in widths { sum.append(sum[sum.count - 1] + w) }
        var best = [0.0], from = [0]
        for i in 1...n {
            best.append(1e9); from.append(i - 1)
            for j in stride(from: i - 1, through: 0, by: -1) {
                let w = sum[i] - sum[j]
                if w > W + 0.5 { break }
                let r = (W - w) / W, more = i < n
                var cost = best[j] + 1.1 + r * r * 0.9
                if more, let seg, !seg.contains(i) { cost += 0.55 }
                if more, noHead.contains(c[i]) || noTail.contains(c[i - 1]) || (word(c[i]) && word(c[i - 1])) { cost += 6 }
                if more, i > 1, i - j > 1, pause.contains(c[i - 2]) { cost += 0.6 }
                if more, good.contains(c[i - 1]) { cost -= 0.7 }
                if i == n, j > 0, i - j < 3 { cost += 0.8 }
                if cost < best[i] { best[i] = cost; from[i] = j }
            }
        }
        var out: [Range<Int>] = [], i = n
        while i > 0 { out.insert(from[i]..<i, at: 0); i = from[i] }
        return out
    }

    // MARK: 旁白

    /// 正面：那句话、结局名、每颗骰子的点数、同行的宠物。没有的不念。
    public static func spokenFront(title: String, hero: Hero?, ending: String, rolls: [DieResult], pet: Pet, english: Bool) -> String {
        var a: [String] = []
        switch hero {
        case .said(let s): a.append((english ? "You wrote: " : "你写的：") + clean(s.text))
        case .ending(let t): a.append(t)
        case nil: break
        }
        if !ending.isEmpty { a.append((english ? "Ending: " : "结局：") + ending) }
        for r in rolls.prefix(3) { a.append((english ? "Rolled " : "掷出 ") + "\(r.shown)") }
        a.append(clean(title)); a.append(pet.name)
        return join(a, english)
    }
    public static func spokenBack(title: String, chapters: [String], side: StorySaid?, english: Bool) -> String {
        var a = [clean(title)] + chapters
        if let side { a.append((english ? "You wrote: " : "你写的：") + clean(side.text)) }
        return join(a, english)
    }
    private static func join(_ a: [String], _ english: Bool) -> String { a.filter { !$0.isEmpty }.joined(separator: english ? ". " : "。") }

    /// 章号：一到十写汉字，再往后写数字（base.html `chapterNo`）。
    public static func chapterNumber(_ index: Int, english: Bool) -> String {
        let zh = Array("一二三四五六七八九十")
        return !english && zh.indices.contains(index) ? String(zh[index]) : String(index + 1)
    }
}

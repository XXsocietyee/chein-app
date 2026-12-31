import Foundation

/// 一段字：若干行，沿着行走的长度叫 along。写到哪、停了多久、什么时候写的、退掉多少，都从这几个数画出来。照 kinds/story/kind.js 的 run。
public struct QZStoryRun: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case title, body, option(Int), previous, hint }
    public struct Cell: Equatable, Sendable { public var char: String, x: Double, width: Double }
    public struct Line: Equatable, Sendable { public var y: Double, width: Double, start: Double, cells: [Cell]; public var text: String { cells.map(\.char).joined() } }
    /// 每一格 4 点宽，记一次停顿和写下的时间。
    public static let bin = 4.0
    public var kind: Kind, text: String, size: Double, lineHeight: Double, x: Double, y = 0.0, lines: [Line], length: Double
    /// 写到哪；退掉多少（0 到 1）；一开始就替玩家起好的那个头。
    public internal(set) var written = 0.0, gone = 0.0, head = 0.0
    /// 每一格停了多久（0 到 1），什么时候写下的。
    public internal(set) var dwell: [Double], inkedAt: [Double]
    public var height: Double { Double(lines.count) * lineHeight }
    var goneFrom = 0.0

    mutating func place(_ at: Double) -> Double { y = at; for i in lines.indices { lines[i].y = at + Double(i) * lineHeight }; return at + height }
    /// 笔尖在哪。
    public var tip: QZPoint { let l = lines.first { written <= $0.start + $0.width } ?? lines[lines.count - 1]; return QZPoint(x + min(l.width, written - l.start), l.y + lineHeight / 2) }
    /// 点在 (px, py) 时，沿着这句写到哪了。跨行要真的挪下去，手稍微低一点不算。
    func aim(_ px: Double, _ py: Double) -> Double {
        var i = max(0, min(lines.count - 1, Int(((py - y) / lineHeight).rounded(.down)))); let now = lines.firstIndex { written <= $0.start + $0.width + 0.1 } ?? lines.count - 1
        if i != now, abs(py - (lines[now].y + lineHeight / 2)) < lineHeight * 0.85 { i = now }
        return lines[i].start + max(0, min(lines[i].width, px - x + 7))
    }
}

/// 写完的一句，给故事页以后把它再写一遍。字段和故事组的 `StorySaid` 一样，停顿收成 0 到 9。
public struct QZStorySaid: Equatable, Codable, Sendable {
    public var text: String, after: String, fontSize: Double, lines: [String], dwell: [Int]
    public init(text: String, after: String, fontSize: Double, lines: [String], dwell: [Int]) { self.text = text; self.after = after; self.fontSize = fontSize; self.lines = lines; self.dwell = dwell }
}

/// 一页怎么排：上一句写过的在最上面，正文，几句起了头的话。
public struct QZStoryLayout: Equatable, Sendable {
    public typealias Measure = @Sendable (String, Double) -> Double
    /// 字号：选项、正文，还有句子之间的空。
    public struct Sizes: Equatable, Sendable { public var option: Double, body: Double, title: Double, gap: Double, scale: Double }
    public let width: Double, top: Double, bottom: Double
    private let measure: Measure
    var x: Double { 28 }
    var inner: Double { width - 56 }
    static let neverFirst = Set("，。、；：！？）」』》】…—·,.;:!?)%”’"), neverLast = Set("（「『《【(“‘")

    /// `measure`：一个字在某个字号下多宽（印刷体）。
    /// `question`：题面由外壳画在上面时（这一段自己没有小标题），正文往下让到网页的位置。
    public init(context: QZContext, question: QZQuestion? = nil, measure: @escaping Measure) { width = context.width; top = context.top + Self.drop(question); bottom = context.bottom; self.measure = measure }
    public static func == (a: Self, b: Self) -> Bool { a.width == b.width && a.top == b.top && a.bottom == b.bottom }

    /// 网页的小标题是 20 × 1.5 的一行，再空 6（kind.js:104 的 make、:108 的 lay），正文从 36 点起；外壳的题面一行是 20 × 1.62，进成 33 点。差的 3 点补在这里。
    static func drop(_ question: QZQuestion?) -> Double {
        guard let q = question, case let .story(step) = q.body, step.title.allSatisfy(\.isWhitespace), !q.title.allSatisfy(\.isWhitespace) else { return 0 }
        return 3
    }

    public static func sizes(_ k: Double) -> Sizes { let q = min(1, k); return Sizes(option: (20.5 * k * 2).rounded() / 2, body: max(k < 0.74 ? 11 : 13.5, (16 * q * 2).rounded() / 2), title: (20 * q * 2).rounded() / 2, gap: 24 * q, scale: k) }
    public func option(_ t: String, _ i: Int, _ z: Sizes) -> QZStoryRun { run(.option(i), t, z.option, 1.42, even: true) }
    public func title(_ t: String, _ z: Sizes) -> QZStoryRun? { t.isEmpty ? nil : run(.title, t, z.title, 1.5, even: true) }
    public func body(_ t: String, _ z: Sizes) -> QZStoryRun? { t.isEmpty ? nil : run(.body, t, z.body, 1.68, even: false) }
    public func hint(_ t: String, _ z: Sizes) -> QZStoryRun? { t.isEmpty ? nil : run(.hint, t, z.body, 1.55, even: false) }
    /// 从大到小试，整页放得下就停。下一段不会比上一段字大（`atMost`），免得一页大一页小。
    public func fit(_ step: QZStoryStep, previous: String?, atMost: Double = 1.36) -> Sizes {
        var k = atMost
        while k > 0.5 {
            let z = Self.sizes(k), g = max(k < 0.74 ? 12 : 18, z.gap - 6), all = (title(step.title, z).map { $0.height + 6 } ?? 0) + (body(step.text, z)?.height ?? 0) + step.options.enumerated().reduce(0) { $0 + option($1.element.text, $1.offset, z).height + g } + (previous.map { option($0, 0, z).height + 26 } ?? 0)
            if all <= bottom - top { return z }
            k -= 0.04
        }
        return Self.sizes(k)
    }
    /// 上下怎么放。提示插在正文和选项之间；放不下先收紧，再不行提示暂时盖住正文（返回的里面就没有正文）。
    public func arrange(previous: QZStoryRun?, title: QZStoryRun? = nil, body: QZStoryRun?, hint: QZStoryRun?, options: [QZStoryRun]) -> [QZStoryRun] {
        let n = Double(options.count + (previous == nil ? 0 : 1))
        var all = (previous?.height ?? 0) + (title.map { $0.height + 6 } ?? 0)
        all += body?.height ?? 0
        all += options.reduce(0.0) { $0 + $1.height }
        all += hint.map { $0.height + 12 } ?? 0
        var room = bottom - top - all, swap = false, bare = false; if hint != nil, room < n * 12 { swap = true; room += body?.height ?? 0; if room < n * 12, let t = title { bare = true; room += t.height + 6 } }
        let g = max(11, min(40, room / max(1, n + 0.8))); var y = top, out: [QZStoryRun] = []
        if var p = previous { y = p.place(y) + min(26, g); out.append(p) }
        if var t = title, !bare { y = t.place(y) + 6; out.append(t) }
        if var b = body, !swap { y = b.place(y); out.append(b) }
        if var h = hint { y = h.place(y + (swap ? 0 : 12)); h.written = h.length; out.append(h) }
        y += max(0, min(120, (bottom - y - options.reduce(0) { $0 + $1.height + g }) * 0.5))
        for var o in options { y = o.place(y + g); out.append(o) }
        return out
    }

    // MARK: 断行

    func run(_ kind: QZStoryRun.Kind, _ text: String, _ size: Double, _ leading: Double, even: Bool) -> QZStoryRun {
        var lines: [QZStoryRun.Line] = [], length = 0.0
        for part in text.split(separator: "\n") {
            let chars = Array(part), cells = chars.map { ($0.unicodeScalars.first!.value > 0x2e7f) ? size : measure(String($0), size) + ($0 == " " ? 0 : 0.4) }
            for (a, b) in breaks(String(part), chars, cells, even) {
                var w = 0.0; let row = (a..<b).map { i -> QZStoryRun.Cell in defer { w += cells[i] }; return .init(char: String(chars[i]), x: w, width: cells[i]) }
                lines.append(.init(y: 0, width: w, start: length, cells: row)); length += w
            }
        }
        let n = Int((length / QZStoryRun.bin).rounded(.up)) + 2
        return QZStoryRun(kind: kind, text: text, size: size, lineHeight: size * leading, x: x, lines: lines, length: length, dwell: Array(repeating: 0, count: n), inkedAt: Array(repeating: -9, count: n))
    }
    /// 正文一行排满再换；选项几行匀着来，尽量断在词和标点后面。
    private func breaks(_ text: String, _ c: [Character], _ w: [Double], _ even: Bool) -> [(Int, Int)] {
        let n = c.count; var sum = [0.0]; for v in w { sum.append(sum.last! + v) }
        func word(_ q: Character) -> Bool { q.isASCII && (q.isLetter || q.isNumber || q == "_") }
        func ok(_ i: Int) -> Bool { i >= n || (!Self.neverFirst.contains(c[i]) && !Self.neverLast.contains(c[i - 1]) && !(word(c[i]) && word(c[i - 1]))) }
        var out: [(Int, Int)] = []
        guard even else {
            var a = 0
            while a < n { var b = a + 1; while b < n, sum[b + 1] - sum[a] <= inner { b += 1 }; if b < n { var z = b; while z > a + 1, !ok(z) { z -= 1 }; if z > a + 1 { b = z } }; out.append((a, b)); a = b }
            return out
        }
        var starts = Set<Int>()
        #if os(Linux)
        // swift-corelibs-foundation has no localized word tokenizer.
        for i in c.indices where i == 0 || !word(c[i]) || !word(c[i-1]) { starts.insert(i) }
        #else
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .localized]) { _, r, _, _ in starts.insert(text.distance(from: text.startIndex, to: r.lowerBound)) }
        #endif
        // 网页的分词把标点也各算一段，系统的不算：标点自己和标点后面都补上
        func isWord(_ q: Character) -> Bool { q.isLetter || q.isNumber || q == "_" }
        if !starts.isEmpty { for i in 0..<n where !isWord(c[i]) || (i > 0 && !isWord(c[i - 1])) { starts.insert(i) } }
        var best = [0.0], from = [0]
        for i in 1...max(1, n) {
            var low = 1e9, at = i - 1, j = i - 1
            while j >= 0 {
                let wide = sum[i] - sum[j]; if wide > inner + 0.5, i - j > 1 { break }
                let r = (inner - wide) / inner; var cost = best[j] + 1.1 + r * r * (i == n ? 0.35 : 0.9)
                if i < n { if !starts.isEmpty, !starts.contains(i) { cost += 0.55 }; if "，。：；！？—、".contains(c[i - 1]) { cost -= 0.95 } }
                if !ok(i) { cost += 6 }; if cost < low { low = cost; at = j }
                j -= 1
            }
            best.append(low); from.append(at)
        }
        var i = n; while i > 0 { out.insert((from[i], i), at: 0); i = from[i] }
        return out
    }
}

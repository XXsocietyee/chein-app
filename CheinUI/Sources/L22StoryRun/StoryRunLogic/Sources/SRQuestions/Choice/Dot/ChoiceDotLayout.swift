import Foundation
import SRCore

/// 选择的圆形句号：整屏的大标题、一圈大圆、对了以后的海报、留在故事里的那一枚。照 kinds/choice/play/7-dot.js。
/// 原型是 390×844；这里竖着的都从题能画到的下沿算起，圆按屏幕宽高一起缩放。
public struct QZChoiceDotLayout: Equatable, Sendable {
    /// 一块排好的字，左上角在 (x, y)。
    public struct Block: Equatable, Sendable {
        public var lines: [String], widths: [Double], size: Double, x: Double, y: Double
        public var lineHeight: Double { size * 1.26 }
        public var height: Double { lineHeight * Double(lines.count) }
        public var width: Double { widths.max() ?? 0 }
        /// 开头是引号、括号的，把空着的半格挂到版心外面。
        public func hang(_ i: Int) -> Double { QZChoiceDotLayout.hang(lines[i]) * size }
    }
    /// 标题那一块。没话说时题目占满；有话时题目让小，话在下面，话末的句号由瘪掉的那个圆来当。
    public struct Head: Equatable, Sendable { public var title: Block, note: Block?, dot: Disc? }
    public struct Disc: Equatable, Sendable { public var x: Double, y: Double, r: Double; public init(x: Double, y: Double, r: Double) { self.x = x; self.y = y; self.r = r } }
    /// 还剩几个圆时怎么围：圆心、离圆心多远、圆多大、各自从哪个角度开始、里面的字。
    public struct Ring: Equatable, Sendable { public var centerY: Double, reach: Double, r: Double, angles: [Int: Double], labels: [Int: Block], headBottom: Double }
    /// 海报：题目让小，答案占满，一个大句号（中间是空的）。
    public struct Poster: Equatable, Sendable { public var title: Block, answer: Block, stop: Disc }
    /// 收尾：答案写在前面，后面一个句号。
    public struct Seal: Equatable, Sendable { public var text: Block, stop: Disc, top: Double, height: Double }

    public typealias Measure = @Sendable (String, Double) -> Double
    static let table: [(reach: Double, r: Double, size: Double)] = [(96, 128, 54), (96, 128, 54), (104, 100, 48), (118, 97, 44), (132, 88, 40), (138, 77, 34), (134, 63, 28)]
    public let title: String, options: [String], width: Double, top: Double, bottom: Double
    /// 停稳以后圆的外沿离左右屏边至少多远；0 是没开掷骰的主题，照网页的数，圆会出屏一点。照小程序 q-dot 的 edge。
    public static let safeEdge = 6.0
    let rim: Double, isMulti: Bool
    /// 圆和圆至少隔多远（390 宽上）。
    static let touch = 4.0
    /// 最下面那个圆最低到哪。
    let low: Double
    private let measure: Measure
    private var inner: Double { width - 48 }

    /// `context.top` 给题面本来的上沿：这种题自己画标题，外壳不画。
    /// `isMulti`：底下是交的按钮，几个圆让到它上面（q-shell/layout.js 的 under、q-dot 的 foot）。
    public init(title: String, options: [String], context: QZContext, isMulti: Bool = false, edge: Double = 0, measure: @escaping Measure) {
        self.title = title; self.options = options; self.measure = measure; rim = edge; self.isMulti = isMulti
        width = context.width; top = context.top - 10; bottom = context.bottom
        // 按钮的下沿比 `bottom` 高 4；圆离按钮 24
        low = isMulti ? context.bottom - 4 - QZShellLayout.buttonHeight - 24 : context.bottom + 30
    }
    public static func == (a: Self, b: Self) -> Bool { a.title == b.title && a.options == b.options && a.width == b.width && a.top == b.top && a.bottom == b.bottom && a.low == b.low && a.rim == b.rim }

    // MARK: 排字

    // 照 kit/play.js:23 的 T.fit 和 7-dot.js:14-24。原型到最小号还放不下就硬放；这里接着缩，不出界、不切字。

    static func hang(_ s: String) -> Double { guard let c = s.first else { return 0 }; return "「『（《【".contains(c) ? 0.5 : "“‘".contains(c) ? 0.1 : 0 }
    private struct Row { var text: String, width: Double }
    private static let noHead = Set("，。、；：？！）」』》”’…—,.;:?!)"), openers = Set("（「『“‘《〈【("), closers = Set("」』）"), tails = Set("）」』。，？！")
    /// 缩到这么小还放不下，就不再缩。
    private static let tiny = 7.0

    /// 英文、数字整段不断，空白并成一段，别的一个字一段。
    static func tokens(_ text: String) -> [String] {
        func group(_ c: Character) -> Int {
            if c.isWhitespace { return 2 }
            guard c.unicodeScalars.count == 1, let v = c.unicodeScalars.first?.value else { return 0 }
            let isWord = (48...57).contains(v) || (65...90).contains(v) || (97...122).contains(v) || (0xC0...0x24F).contains(v)
            return isWord || "’'.%-".contains(c) ? 1 : 0
        }
        var out: [String] = [], last = 0
        for c in text {
            let g = group(c)
            if g != 0, g == last { out[out.count - 1].append(c) } else { out.append(String(c)) }
            last = g
        }
        return out
    }
    private func row(_ text: String, _ z: Double) -> Row { Row(text: text, width: measure(text, z)) }
    /// 一行放满再换行；句读不落行首，行首的空白丢掉。
    private func flow(_ parts: [String], _ w: Double, _ z: Double) -> [Row] {
        var rows: [Row] = [], s = "", q = 0.0
        for k in parts {
            let a = measure(k, z), isHeadless = k.count == 1 && Self.noHead.contains(k.first ?? " ")
            if !s.isEmpty, q + a > w, !isHeadless {
                rows.append(Row(text: s, width: q)); s = ""; q = 0
                if k.allSatisfy({ $0.isWhitespace }) { continue }
            }
            s += k; q += a
        }
        if !s.isEmpty || rows.isEmpty { rows.append(Row(text: s, width: q)) }
        return rows
    }
    /// 从大到小试；行数定了以后把各行匀成差不多长。
    private func even(_ parts: [String], _ w: Double, _ h: Double, _ most: Double, _ least: Double) -> (rows: [Row], size: Double) {
        var z = most, rows = flow(parts, w, z)
        while z > least, Double(rows.count) * z * 1.26 > h || rows.contains(where: { $0.width > w + z * 0.6 }) {
            z = max(least, z - 1); rows = flow(parts, w, z)
        }
        let n = rows.count
        guard n > 1 else { return (rows, z) }
        let all = rows.reduce(0.0) { $0 + $1.width }
        var narrow = min(w, max(all / Double(n) * 1.08 + z * 0.5, z * 3)), best = rows
        while narrow <= w + 1 { best = flow(parts, narrow, z); if best.count <= n { break }; narrow += z * 0.5 }
        return (best.count == n ? best : rows, z)
    }
    /// 左括号不留在行尾，间隔号不排在行首。摆不下返回 false。
    private func tidy(_ rows: inout [Row], _ w: Double, _ z: Double) -> Bool {
        for i in rows.indices.dropLast() {
            let text = rows[i].text, bare = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard bare.count > 1, let c = bare.last, Self.openers.contains(c), let k = text.lastIndex(of: c) else { continue }
            let next = row(String(c) + rows[i + 1].text, z)
            if next.width > w + z * 0.3 { return false }
            rows[i + 1] = next; rows[i] = row(String(text[..<k]), z)
        }
        for i in rows.indices.dropFirst() where rows[i].text.first == "·" && rows[i].text.count > 1 {
            rows[i - 1] = row(rows[i - 1].text + "·", z)
            rows[i] = row(String(rows[i].text.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines), z)
        }
        return true
    }
    private func block(_ rows: [Row], _ z: Double) -> Block { Block(lines: rows.map { $0.text }, widths: rows.map { $0.width }, size: z, x: 24, y: 0) }
    /// 最后一行不只剩一个字。`shrinks`：到最小还放不下就接着缩。
    private func fit(_ t: String, _ w: Double, _ h: Double, _ most: Double, _ least: Double, shrinks: Bool = true) -> Block {
        let parts = Self.tokens(t)
        var z = most
        while true {
            let e = even(parts, w, h, z, least)
            var rows = e.rows
            z = e.size
            var isGood = tidy(&rows, w, z)
            if rows.count > 1, z > most * 0.72 {
                var end = rows[rows.count - 1].text
                while let c = end.last, c.isWhitespace || Self.tails.contains(c) { end.removeLast() }
                if end.count < 2 { isGood = false }
            }
            let b = block(rows, z)
            if isGood, b.width <= w + z * 0.35, b.height <= h || !shrinks { return b }
            if z <= least {
                guard shrinks, z > Self.tiny, b.height > h || b.width > w + z * 0.35 else { return b }
                break
            }
            z = max(least, z - 1)
        }
        while true {
            z = max(Self.tiny, z - 0.5)
            var rows = flow(parts, w, z)
            _ = tidy(&rows, w, z)
            let b = block(rows, z)
            if z <= Self.tiny || (b.height <= h && b.width <= w + z * 0.35) { return b }
        }
    }
    /// 选项常写成「谁（什么身份）」：括号前先断行，不从名字和身份中间拆开。
    private func option(_ t: String, _ w: Double, _ h: Double, _ most: Double, _ least: Double) -> Block {
        let f = fit(t, w, h, most, least)
        guard f.lines.count > 1, t.last == "）", let i = t.firstIndex(of: "（"), i > t.startIndex else { return f }
        var z = f.size
        while z >= max(least, f.size * 0.8) {
            let a = fit(String(t[..<i]), w, 1e4, z, z, shrinks: false), b = fit(String(t[i...]), w, 1e4, z, z, shrinks: false)
            let all = Block(lines: a.lines + b.lines, widths: a.widths + b.widths, size: z, x: 24, y: 0)
            if all.height <= h, all.width <= w + z * 0.5, b.lines[b.lines.count - 1].count > 2 { return all }
            z -= 1
        }
        return f
    }
    /// 大字：挂掉括号以后，每一行都不出版心。
    private func big(_ t: String, _ h: Double, _ most: Double, _ least: Double) -> Block {
        func isInside(_ b: Block) -> Bool {
            b.lines.indices.allSatisfy { i in
                let out = Self.hang(b.lines[i]) * b.size * (Self.closers.contains(b.lines[i].last ?? " ") ? 2 : 1)
                return b.widths[i] - out <= inner
            }
        }
        var f = option(t, inner + 12, h, most, least)
        while f.size > least, !isInside(f) { f = option(t, inner + 12, h, max(least, f.size - 2), least) }
        while f.size > Self.tiny, !isInside(f) { let z = max(Self.tiny, f.size - 0.5); f = option(t, inner, h, z, z) }
        return f
    }

    // MARK: 圆里放不下的长句

    /// 圆里的字不小于这个号；方框里只能更小时，改成照圆的弦长一行一行排。
    public static let leastLabel = 11.0
    /// 字的四个角离圆心最多到半径的几成。原来的方框 1.46r × 1.2r，角在 0.945r。
    static let edge = 0.945

    /// 句读跟着前一个字走，左括号跟着后一个字走，排的时候不拆开。
    static func pieces(_ text: String) -> [String] {
        var out: [String] = [], holds = false
        for t in tokens(text) {
            let isOne = t.count == 1, c: Character = t.first ?? " "
            let isTail = isOne && (noHead.contains(c) || c == "·"), isOpener = isOne && openers.contains(c)
            if !out.isEmpty, holds || isTail { out[out.count - 1] += t } else { out.append(t) }
            holds = isOpener
        }
        return out
    }
    /// 正好排成 n 行：每行的宽是这一行上下沿里离圆心远的那条弦，再乘 `tight`。排不下返回 nil。
    private func chords(_ parts: [String], _ n: Int, _ z: Double, _ far: Double, _ tight: Double) -> [Row]? {
        let line = z * 1.26
        func room(_ i: Int) -> Double {
            let half = Double(n) / 2, y: Double = max(abs(Double(i) - half), abs(Double(i) + 1 - half)) * line
            return y < far ? 2 * (far * far - y * y).squareRoot() * tight : 0
        }
        var rows: [Row] = [], s = ""
        for k in parts {
            if !s.isEmpty, measure(s + k, z) > room(rows.count) {
                rows.append(row(s, z)); s = ""
                if k.allSatisfy({ $0.isWhitespace }) { continue }
            }
            s += k
            if rows.count >= n || measure(s, z) > room(rows.count) { return nil }
        }
        if !s.isEmpty { rows.append(row(s, z)) }
        guard rows.count == n else { return nil }
        // 最后一行不只剩一个字
        let end = rows[n - 1].text.filter { !Self.tails.contains($0) && !$0.isWhitespace }
        return n > 1 && end.count < 2 ? nil : rows
    }
    /// 从 `most` 往下找最大的号，行数取最少的，各行收匀。比 `floor` 大的都排不下就返回 nil。
    private func round(_ t: String, _ r: Double, _ most: Double, _ floor: Double) -> Block? {
        let parts = Self.pieces(t), far = r * Self.edge
        var z = max(Self.leastLabel, most)
        while z > floor {
            for n in 1...max(1, Int(far * 2 / (z * 1.26))) {
                // 收得最窄还排得下的那一种
                var rows: [Row]?
                for step in 0...10 { rows = chords(parts, n, z, far, 1 - Double(step) * 0.03) ?? rows }
                if let rows { return block(rows, z) }
            }
            z = z > Self.leastLabel ? max(Self.leastLabel, z - 0.5) : z - 0.5
        }
        return nil
    }

    // MARK: 一圈圆

    /// 圆的外沿横着最远到离正中多远。多选点亮了外面还有一圈边。
    private var limit: Double { width / 2 - rim - (isMulti ? 3.2 * width / 390 : 0) }
    /// 角度 `a` 上的圆心横着在哪。
    public func across(_ a: Double, _ ring: Ring) -> Double {
        let far = cos(a) * ring.reach
        guard rim > 0 else { return width / 2 + far }
        let most = max(0, limit - ring.r)
        return width / 2 + max(-most, min(most, far))
    }
    /// 往里收以后圆和圆不碰：摆好、拨到底两种停法都算，最多收到八成。
    private func snug(_ n: Int, reach: Double, r: Double) -> Double {
        guard rim > 0 else { return r }
        func gap(_ r: Double, _ from: Double) -> Double {
            let most = max(0, limit - r), at = (0..<n).map { i -> QZPoint in let a = from + .pi * 2 / Double(n) * Double(i); return QZPoint(max(-most, min(most, cos(a) * reach)), sin(a) * reach) }
            return at.indices.map { i in let q = at[(i + 1) % n]; return hypot(at[i].x - q.x, at[i].y - q.y) }.min().map { $0 - r * 2 } ?? 0
        }
        var now = min(r, limit)
        while n > 1, now > r * 0.8, min(gap(now, .pi / 2), gap(now, .pi / 2 + .pi / Double(n))) < Self.touch * width / 390 { now -= 0.25 }
        return now
    }
    /// 圆收小了字不跟着缩：四角都还在圆里就用原来那一份，碰到边的才按收小的圆排。
    private func label(_ i: Int, _ r: Double, _ whole: Double, _ most: Double) -> Block {
        let b = option(options[i], whole * 1.46, whole * 1.2, most, 9.5), mid = Double(b.lines.count - 1) / 2
        guard r < whole, b.lines.indices.contains(where: { hypot(b.widths[$0] / 2, abs(Double($0) - mid) * b.lineHeight + b.size / 2) > r }) else { return b }
        return option(options[i], r * 1.46, r * 1.2, most, 9.5)
    }

    /// `scale`：矮屏加长字时圆再缩多少，只有多选用。
    public func ring(_ alive: [Int], scale: Double = 1) -> Ring {
        let n = max(1, alive.count), t = Self.table[min(6, n)], up = n % 2 == 1 ? 1 : cos(.pi / Double(n)), all = t.reach * (1 + up) + t.r * 2
        let k = max(0.4, min(width / 390 * scale, (low - 14 - top - 120) / all)), reach = t.reach * k, whole = t.r * k, r = snug(n, reach: reach, r: whole), c = low - reach - whole, step = .pi * 2 / Double(n)
        var labels: [Int: Block] = [:]
        for i in alive { labels[i] = label(i, r, whole, t.size * k) }
        // 只有小过 11 号的才照弦长重排，不比别的圆里的字大。
        let ceiling = labels.values.map(\.size).filter { $0 >= Self.leastLabel }.min() ?? t.size * k
        for i in alive where labels[i]!.size < Self.leastLabel { if let b = round(options[i], r, ceiling, labels[i]!.size) { labels[i] = b } }
        let least = labels.values.map(\.size).min() ?? 99
        // 字号收齐：最大的不超过最小的 1.35 倍。
        let most = (least * 1.35).rounded(); for i in alive where labels[i]!.size > most { labels[i] = label(i, r, whole, most) }
        for i in alive { labels[i]!.x = -labels[i]!.width / 2; labels[i]!.y = -labels[i]!.height / 2 }
        return Ring(centerY: c, reach: reach, r: r, angles: Dictionary(uniqueKeysWithValues: alive.enumerated().map { ($0.element, .pi / 2 + step * (Double($0.offset) + 0.5)) }), labels: labels, headBottom: c - reach * up - whole - 14)
    }
    public func head(_ ring: Ring, note: String = "", stop: Bool = false) -> Head {
        let h = ring.headBottom - top
        guard !note.isEmpty else { var t = big(title, h, 84, 16); t.y = top; return Head(title: t, note: nil, dot: nil) }
        var t = fit(title, inner, min(110, h * 0.4), 22, 13); t.y = top
        let isPeriod = stop && note.last == "。", text = isPeriod && note.count > 1 ? String(note.dropLast()) : note
        let y = top + t.height + 18, room = h - t.height - 18
        var m = big(text, room, 40, 13), dot: Disc?
        m.y = y
        if stop {
            func period(after m: Block) -> Disc {
                let i = m.lines.count - 1
                return Disc(x: 24 - m.hang(i) + m.widths[i] + m.size * 0.5, y: m.y + m.height - m.lineHeight / 2 + m.size * 0.3, r: isPeriod ? m.size * 0.24 : 0)
            }
            // 最后一行刚好排满时，句号会顶出屏幕：字再小一点
            while m.size > Self.tiny, period(after: m).x + period(after: m).r > width - 4 { let z = max(Self.tiny, m.size - 1); m = big(text, room, z, min(z, 13)); m.y = y }
            dot = period(after: m)
        }
        return Head(title: t, note: m, dot: dot)
    }
    /// 多选：放不下就把圆缩一点，字不缩到看不清（q-dot/engine/model.js 的 arrange）。
    public func arrange(_ alive: [Int], note: String) -> (ring: Ring, head: Head) {
        var made = ring(alive), top = head(made, note: note)
        for step in 1...4 where top.title.size < 13 || (top.note?.size ?? 13) < 13 {
            made = ring(alive, scale: 1 - Double(step) * 0.07); top = head(made, note: note)
        }
        return (made, top)
    }
    /// 几颗并成的那一颗：多大、里面的字。
    func merged(_ ring: Ring, _ text: String) -> (disc: Disc, label: Block) {
        let r = min(ring.r * 1.5, 150)
        var b = option(text, r * 1.46, r * 1.2, 40, 9.5)
        b.x = -b.width / 2; b.y = -b.height / 2
        return (Disc(x: width / 2, y: ring.centerY, r: r), b)
    }
    public func poster(_ i: Int) -> Poster { poster(text: options[i]) }
    public func poster(text: String) -> Poster {
        var q = fit(title, inner, 78, 19, 13); q.y = top; let y = top + q.height + 26
        var a = big(text, max(60, bottom - 164 - y - 2), 150, 24); a.y = y
        return Poster(title: q, answer: a, stop: Disc(x: width - 98, y: min(bottom - 56, max(y + a.height + 104, bottom - 164)), r: 74))
    }
    public func seal(_ i: Int) -> Seal { seal(text: options[i]) }
    public func seal(text: String) -> Seal {
        let r = 50.0, x = width - 26 - r, w = x - r - 24 - 18, one = fit(text, w, 58, 46, 32, shrinks: false), cy = top + 238
        var f = one.lines.count == 1 && one.width <= w ? one : option(text, w, 132, 46, 14)
        f.y = cy - f.height / 2; let h = max(r * 2 + 8, f.height)
        return Seal(text: f, stop: Disc(x: x, y: cy, r: r), top: cy - h / 2 - 6, height: h + 12)
    }
}

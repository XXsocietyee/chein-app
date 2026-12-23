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
    private let measure: Measure
    private var inner: Double { width - 48 }

    /// `context.top` 给题面本来的上沿：这种题自己画标题，外壳不画。
    public init(title: String, options: [String], context: QZContext, measure: @escaping Measure) {
        self.title = title; self.options = options; self.measure = measure
        width = context.width; top = context.top - 10; bottom = context.bottom
    }
    public static func == (a: Self, b: Self) -> Bool { a.title == b.title && a.options == b.options && a.width == b.width && a.top == b.top && a.bottom == b.bottom }

    // MARK: 排字

    static func hang(_ s: String) -> Double { guard let c = s.first else { return 0 }; return "「『（《【".contains(c) ? 0.5 : "“‘".contains(c) ? 0.1 : 0 }
    private func set(_ t: String, _ w: Double, _ z: Double) -> Block { let l = QZText.wrap(t, w) { measure($0, z) }.map { $0.trimmingCharacters(in: .whitespaces) }; return Block(lines: l, widths: l.map { measure($0, z) }, size: z, x: 24, y: 0) }
    /// 从大到小试，放得下就停；最后一行不只剩一个字。到最小还放不下就接着缩，不切字。
    private func fit(_ t: String, _ w: Double, _ h: Double, _ most: Double, _ least: Double) -> Block {
        var z = most
        while true {
            let b = set(t, w, z), tail = b.lines.count > 1 && b.lines.last!.filter { !"）」』。，？！".contains($0) }.count < 2 && z > max(least, most * 0.72)
            if b.height <= h, b.width <= w + z * 0.35, !tail { return b }
            if z <= least, b.height <= h && b.width <= w + z || z <= 7 { return b }
            z -= z <= least ? 0.5 : 1
        }
    }
    /// 选项常写成「谁（什么身份）」：括号前先断行。
    private func option(_ t: String, _ w: Double, _ h: Double, _ most: Double, _ least: Double) -> Block {
        let f = fit(t, w, h, most, least)
        guard f.lines.count > 1, t.last == "）", let i = t.firstIndex(of: "（"), i > t.startIndex else { return f }
        var z = f.size
        while z >= max(least, f.size * 0.8) {
            let a = set(String(t[..<i]), w, z), b = set(String(t[i...]), w, z)
            let all = Block(lines: a.lines + b.lines, widths: a.widths + b.widths, size: z, x: 24, y: 0)
            if all.height <= h, all.width <= w + z * 0.35, b.lines.last!.count > 2 { return all }
            z -= 1
        }
        return f
    }

    // MARK: 一圈圆

    public func ring(_ alive: [Int]) -> Ring {
        let n = max(1, alive.count), t = Self.table[min(6, n)], up = n % 2 == 1 ? 1 : cos(.pi / Double(n)), all = t.reach * (1 + up) + t.r * 2
        let low = bottom + 30, k = max(0.4, min(width / 390, (low - 14 - top - 120) / all)), reach = t.reach * k, r = t.r * k, c = low - reach - r, step = .pi * 2 / Double(n)
        var labels: [Int: Block] = [:], least = 99.0
        for i in alive { let b = option(options[i], r * 1.46, r * 1.2, t.size * k, 9.5); labels[i] = b; least = min(least, b.size) }
        // 字号收齐：最大的不超过最小的 1.35 倍。
        let most = (least * 1.35).rounded(); for i in alive where labels[i]!.size > most { labels[i] = option(options[i], r * 1.46, r * 1.2, most, 9.5) }
        for i in alive { labels[i]!.x = -labels[i]!.width / 2; labels[i]!.y = -labels[i]!.height / 2 }
        return Ring(centerY: c, reach: reach, r: r, angles: Dictionary(uniqueKeysWithValues: alive.enumerated().map { ($0.element, .pi / 2 + step * (Double($0.offset) + 0.5)) }), labels: labels, headBottom: c - reach * up - r - 14)
    }
    public func head(_ ring: Ring, note: String = "", stop: Bool = false) -> Head {
        let h = ring.headBottom - top
        guard !note.isEmpty else { var t = fit(title, inner, h, 84, 13); t.y = top; return Head(title: t, note: nil, dot: nil) }
        var t = fit(title, inner, min(110, h * 0.4), 22, 11); t.y = top
        let period = stop && note.last == "。", text = period && note.count > 1 ? String(note.dropLast()) : note
        var m = fit(text, inner - (stop ? 16 : 0), h - t.height - 18, 40, 11); m.y = top + t.height + 18
        var dot: Disc?
        if stop { let i = m.lines.count - 1; dot = Disc(x: 24 - m.hang(i) + m.widths[i] + m.size * 0.5, y: m.y + m.height - m.lineHeight / 2 + m.size * 0.3, r: period ? m.size * 0.24 : 0) }
        return Head(title: t, note: m, dot: dot)
    }
    public func poster(_ i: Int) -> Poster {
        var q = fit(title, inner, 78, 19, 11); q.y = top; let y = top + q.height + 26
        var a = option(options[i], inner, max(60, bottom - 164 - y - 2), 150, 16); a.y = y
        return Poster(title: q, answer: a, stop: Disc(x: width - 98, y: min(bottom - 56, max(y + a.height + 104, bottom - 164)), r: 74))
    }
    public func seal(_ i: Int) -> Seal {
        let r = 50.0, x = width - 26 - r, w = x - r - 24 - 18, one = fit(options[i], w, 58, 46, 32), cy = top + 238
        var f = one.lines.count == 1 && one.width <= w ? one : option(options[i], w, 132, 46, 11)
        f.y = cy - f.height / 2; let h = max(r * 2 + 8, f.height)
        return Seal(text: f, stop: Disc(x: x, y: cy, r: r), top: cy - h / 2 - 6, height: h + 12)
    }
}

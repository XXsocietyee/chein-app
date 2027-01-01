import Foundation
import SRCore

// 进场：故事里正在读的那几行字自己变成题。逐式照搬原型 proto/kit/entry.js，只把 390 × 844 换成真实宽高。
// 这里只算位置和透明度，画由 Questions/Shell/QZShellEnterView.swift 负责。

public struct QZPoint: Equatable, Sendable {
    public var x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

public struct QZRect: Equatable, Sendable {
    public var x: Double, y: Double, width: Double, height: Double
    public init(x: Double, y: Double, width: Double, height: Double) { self.x = x; self.y = y; self.width = width; self.height = height }
}

/// 故事里的一个字：在外壳坐标里的位置。`y` 是基线，`top` 是字框上沿。
public struct QZGlyph: Equatable, Sendable {
    public var char: String, x: Double, y: Double, top: Double, width: Double, height: Double, size: Double, line: Int, alpha: Double
    public init(char: String, x: Double, y: Double, top: Double, width: Double, height: Double, size: Double, line: Int, alpha: Double = 1) {
        self.char = char; self.x = x; self.y = y; self.top = top; self.width = width; self.height = height
        self.size = size; self.line = line; self.alpha = alpha
    }

    /// 从故事页收字：`frame(段, 第几个字)` 接 `StoryGlyphLocator.frame(ofCharacterAt:in:)`，返回外壳坐标。
    /// 照 core.js 的 grab：空白不要，出了屏幕的不要，最多 500 个；换行按字框上沿差 4 点以上算。
    public static func collect(_ paragraphs: [String], size: Double, top: Double, bottom: Double, ascent: Double = 0.757,
                               frame: (Int, Int) -> QZRect?) -> [QZGlyph] {
        var out: [QZGlyph] = []
        var line = -1
        var lastTop = -1e9
        for (p, text) in paragraphs.enumerated() {
            for (i, c) in text.enumerated() {
                if out.count >= 500 { return out }
                if c.isWhitespace { continue }
                guard let r = frame(p, i), r.width > 0, r.y + r.height >= top, r.y <= bottom else { continue }
                if abs(r.y - lastTop) > 4 { line += 1; lastTop = r.y }
                out.append(QZGlyph(char: String(c), x: r.x, y: r.y + ascent * r.height, top: r.y, width: r.width, height: r.height, size: size, line: line))
            }
        }
        return out
    }
}

/// 这一帧里一个字画在哪。`x`、`y` 是字的正中，缩放和旋转都绕它。
public struct QZGlyphMark: Equatable, Sendable {
    public var index: Int, x: Double, y: Double, scaleX: Double, scaleY: Double, angle: Double, alpha: Double
    public init(index: Int, x: Double, y: Double, scaleX: Double, scaleY: Double, angle: Double, alpha: Double) {
        self.index = index; self.x = x; self.y = y; self.scaleX = scaleX; self.scaleY = scaleY; self.angle = angle; self.alpha = alpha
    }
}

public struct QZStroke: Equatable, Sendable {
    public var points: [QZPoint], width: Double, alpha: Double
}

public struct QZEnterFrame: Equatable, Sendable {
    public enum Stage: Int, Equatable, Sendable { case moving, open, done }
    /// 选图的镜片：圈外的字照画，圈里的放大画。
    public struct Lens: Equatable, Sendable { public var x: Double, y: Double, radius: Double, zoom: Double, alpha: Double }
    public struct Bar: Equatable, Sendable { public var rect: QZRect, alpha: Double }
    public var glyphs: [QZGlyphMark] = []
    public var strokes: [QZStroke] = []
    /// 排序：每行字背后的条子。
    public var bars: [Bar] = []
    /// 选字：被抽走的那个字留下的空格。
    public var hole: Bar?
    public var lens: Lens?
    public var stage: Stage = .moving
}

/// 四套主题的动法：星尘顺滑，纸本一格一格，末世带震，城市会闪。
public enum QZGait {
    public static func time(_ t: Double, _ look: Look) -> Double { look == .paper ? floor(t * 15) / 15 : t }
    public static func alpha(_ t: Double, _ look: Look) -> Double { look == .cyber && t > 0.08 && sin(t * 91) > 0.82 ? 0.45 : 1 }
    /// 震多大（点）。方向每帧随机，由画的那边给。
    public static func shake(_ t: Double, _ look: Look) -> Double { look == .survival ? 3 * max(0, 1 - abs(t - 0.3) * 5) : 0 }
    public static func glows(_ look: Look) -> Bool { look == .cyber }
}

public enum QZEase {
    public static func clamp(_ x: Double) -> Double { x < 0 ? 0 : x > 1 ? 1 : x }
    public static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    public static func out(_ v: Double) -> Double { let x = clamp(v); return 1 - pow(1 - x, 3) }
    public static func `in`(_ v: Double) -> Double { let x = clamp(v); return x * x * x }
    public static func inOut(_ v: Double) -> Double { let x = clamp(v); return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
    public static func part(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp((t - a) / (b - a)) }
}

public struct QZEnter: Equatable, Sendable {
    public var kind: QZKind, glyphs: [QZGlyph], questionBottom: Double, width: Double, height: Double
    /// 选字：飞出去的那个字不能是候选字，免得剧透。
    public var avoid: Set<String>

    public init(kind: QZKind, glyphs: [QZGlyph], questionBottom: Double, width: Double, height: Double, avoid: Set<String> = []) {
        self.kind = kind; self.glyphs = glyphs; self.questionBottom = questionBottom
        self.width = width; self.height = height; self.avoid = avoid
    }

    /// 题什么时候可以动手（open）、字什么时候全退完（done），秒。
    public static func times(_ kind: QZKind) -> (open: Double, done: Double) {
        switch kind {
        case .spell: (0.85, 1.2)
        case .order: (0.95, 1.3)
        case .match: (0.78, 1.1)
        case .sorting: (0.92, 1.25)
        case .story: (0.95, 1.25)
        case .choice: (0.8, 1.0)
        case .image: (0.9, 1.2)
        }
    }

    /// 圆形句号那版自己有开场（play.js 的 entry:true），外壳不再演一遍。
    public static func plays(_ kind: QZKind, _ look: Look, glyphs: [QZGlyph], reduced: Bool, hasTable: Bool = false) -> Bool {
        !reduced && !glyphs.isEmpty && !(kind == .choice && !hasTable && look.choiceStyle == .dot)
    }

    /// 没有字的位置：从句尾展开，返回圆的半径。
    public static let unfoldTime: Double = 0.55
    public static func unfold(_ t: Double, from p: QZPoint, width: Double, height: Double) -> Double {
        let far = max(hypot(p.x, p.y), hypot(width - p.x, p.y), hypot(p.x, height - p.y), hypot(width - p.x, height - p.y))
        return QZEase.out(t / unfoldTime) * far
    }

    public func frame(at t: Double) -> QZEnterFrame {
        var f = QZEnterFrame()
        guard !glyphs.isEmpty else { f.stage = .done; return f }
        switch kind {
        case .spell: spell(t, &f)
        case .order: order(t, &f)
        case .match: match(t, &f)
        case .sorting: sorting(t, &f)
        case .story: story(t, &f)
        case .choice: choice(t, &f)
        case .image: image(t, &f)
        }
        let limit = QZEnter.times(kind)
        f.stage = t > limit.done ? .done : t > limit.open ? .open : .moving
        return f
    }

    // MARK: 各题的变法

    private var last: Int { glyphs.map(\.line).max() ?? 0 }
    private var ending: [QZGlyph] { let l = last; return glyphs.filter { $0.line == l } }

    /// x、y 是字的左边和基线，和原型 JN.chr 一样。
    private func put(_ f: inout QZEnterFrame, _ i: Int, _ x: Double, _ y: Double, alpha: Double = 1, sx: Double = 1, sy: Double = 1) {
        guard alpha > 0.004 else { return }
        let g = glyphs[i]
        f.glyphs.append(QZGlyphMark(index: i, x: x + g.width / 2, y: y - g.size * 0.36, scaleX: sx, scaleY: sy, angle: 0, alpha: alpha * g.alpha))
    }

    static func isHan(_ s: String) -> Bool { s.unicodeScalars.first.map { $0.value >= 0x4e00 && $0.value <= 0x9fff } ?? false }

    /// 选字时抽走哪个字。
    public var picked: Int {
        let skip = avoid.union(["的", "了", "着", "是", "在", "和", "与"])
        if let i = glyphs.lastIndex(where: { QZEnter.isHan($0.char) && !skip.contains($0.char) }) { return i }
        let l = last
        let tail = glyphs.indices.filter { glyphs[$0].line == l }
        return tail[tail.count / 2]
    }

    private func spell(_ t: Double, _ f: inout QZEnterFrame) {
        let pi = picked, m = glyphs[pi]
        let k = QZEase.inOut(QZEase.part(t, 0.18, 0.85)), a = 1 - QZEase.part(t, 0.8, 1.15), y1 = questionBottom + 200
        for (i, q) in glyphs.enumerated() where i != pi {
            let d = hypot(q.x - m.x, q.y - m.y)
            let u = QZEase.part(t, 0.3 + d / 900, 0.62 + d / 900)
            put(&f, i, q.x + (q.x - m.x) * u * 0.22, q.y + (q.y - m.y) * u * 0.22, alpha: 1 - u)
        }
        f.hole = QZEnterFrame.Bar(rect: QZRect(x: m.x - 1, y: m.y - m.size * 0.95, width: m.width + 2, height: m.size * 1.16),
                       alpha: QZEase.part(t, 0.12, 0.25) * (1 - QZEase.part(t, 0.75, 1)))
        let s = 1 + k * 7
        put(&f, pi, QZEase.mix(m.x, width / 2 - m.width / 2, k), QZEase.mix(m.y, y1, k) - sin(k * 3.14) * 30, alpha: a, sx: s, sy: s)
    }

    private func order(_ t: Double, _ f: inout QZEnterFrame) {
        let n = last + 1
        var rows: [Int: QZGlyph] = [:]
        for q in glyphs { rows[q.line] = q }
        for l in 0..<n {
            guard let row = rows[l] else { continue }
            let p = n < 2 ? 0 : (l * 2 + 1) % (n + (n % 2 == 1 ? 0 : 1))
            let d = Double(l), side: Double = l % 2 == 1 ? 1 : -1
            let k = QZEase.inOut(QZEase.part(t, 0.16 + d * 0.03, 0.62 + d * 0.03))
            let away = QZEase.in(QZEase.part(t, 0.72 + d * 0.035, 1.08 + d * 0.035))
            let dy = ((rows[p] ?? row).y - row.y) * k
            let dx = sin(k * 3.14) * 46 * side + away * (width + 40) * side
            f.bars.append(QZEnterFrame.Bar(rect: QZRect(x: 18 + dx, y: row.top + dy + 1, width: width - 36, height: row.height - 2), alpha: 0.13 * QZEase.part(t, 0, 0.2)))
            for (i, q) in glyphs.enumerated() where q.line == l { put(&f, i, q.x + dx, q.y + dy) }
        }
    }

    private func match(_ t: Double, _ f: inout QZEnterFrame) {
        let y0 = glyphs[0].top - 16, y1 = (ending.first?.y ?? 0) + 20
        let down = QZEase.out(QZEase.part(t, 0, 0.34)), k = QZEase.inOut(QZEase.part(t, 0.34, 0.95))
        let cx = width / 2, cy = height * 500 / 844, alpha = 1 - QZEase.part(t, 0.75, 1.05)
        func crack(_ y: Double) -> Double { cx + (Int(floor(y / 13)) % 2 != 0 ? 7 : -7) + sin(y * 0.37) * 5 }
        var line: [QZPoint] = []
        var y = y0
        let end = QZEase.mix(y0, y1, down)
        while y <= end { line.append(QZPoint(crack(y), y)); y += 6.5 }
        for s in [-1.0, 1.0] {
            let angle = s * k * 0.05, ca = cos(angle), sa = sin(angle)
            func move(_ p: QZPoint) -> QZPoint {
                let dx = p.x - cx, dy = p.y - cy
                return QZPoint(cx + s * k * 190 + dx * ca - dy * sa, cy + dx * sa + dy * ca)
            }
            for (i, q) in glyphs.enumerated() where (q.x + q.width / 2 < crack(q.y)) == (s < 0) {
                let c = move(QZPoint(q.x + q.width / 2, q.y - q.size * 0.36))
                if alpha > 0 { f.glyphs.append(QZGlyphMark(index: i, x: c.x, y: c.y, scaleX: 1, scaleY: 1, angle: angle, alpha: alpha * q.alpha)) }
            }
            if line.count > 1 { f.strokes.append(QZStroke(points: line.map(move), width: 1.3, alpha: alpha)) }
        }
    }

    private func sorting(_ t: Double, _ f: inout QZEnterFrame) {
        let cy = (ending.first?.y ?? 0) - 24
        let k = QZEase.out(QZEase.part(t, 0.04, 0.5)), s = QZEase.inOut(QZEase.part(t, 0.58, 1.05))
        for (i, q) in glyphs.enumerated() {
            let near = abs(q.y - cy) < 50, side: Double = q.x < width / 2 ? -1 : 1
            let u = near ? s : QZEase.part(t, 0.1, 0.45)
            put(&f, i, q.x + (near ? side * s * 26 : 0), q.y - (near ? 0 : u * 10), alpha: near ? 1 - QZEase.part(t, 0.7, 1.05) : 1 - u)
        }
        let count = 80
        var line: [QZPoint] = []
        for i in 0...count where Double(i) <= Double(count) * k {
            let a = Double(i) / Double(count) * 6.283 - 1.2, x = cos(a), y = sin(a)
            let pinch = 1 - s * 0.96 * exp(-x * x * 9)
            line.append(QZPoint(width / 2 + x * (width / 2 - 17), cy + y * 56 * pinch))
        }
        f.strokes.append(QZStroke(points: line, width: 2.4, alpha: 1 - QZEase.part(t, 0.95, 1.2)))
    }

    private func story(_ t: Double, _ f: inout QZEnterFrame) {
        let tail = ending
        guard let first = tail.first, let end = tail.last else { return }
        let x0 = first.x, x1 = end.x + first.width, ly = tail[tail.count / 2].y, l = last
        let k = QZEase.inOut(QZEase.part(t, 0.1, 0.7)), go = QZEase.in(QZEase.part(t, 0.72, 1.1)), x = QZEase.mix(x0, x1, k)
        for (i, q) in glyphs.enumerated() {
            let e = q.line == l, late = Double(l - q.line) * 0.04
            let u = QZEase.part(t, 0.04 + late, 0.34 + late), w = e ? QZEase.part(x, q.x - 6, q.x + 16) : 0
            put(&f, i, q.x, q.y - (e ? sin(w * 3.14) * 5 : u * 12), alpha: e ? (0.55 + 0.45 * w) * (1 - QZEase.part(t, 0.8, 1.05)) : 1 - u)
        }
        var line = [QZPoint(QZEase.mix(x0, x1, go), ly + 7), QZPoint(x, ly + 7)]
        if go > 0 {
            line.append(QZPoint(x1 + go * 20, ly + 7 + go * 60))
            line.append(QZPoint(QZEase.mix(x1, 60, go), ly + 7 + go * 210))
        }
        f.strokes.append(QZStroke(points: line, width: 2.6, alpha: 1 - QZEase.part(t, 1, 1.2)))
    }

    private func choice(_ t: Double, _ f: inout QZEnterFrame) {
        let n = Double(last + 1), cy = QZEase.mix(questionBottom, height - 40, 0.5)
        for (i, q) in glyphs.enumerated() {
            let l = Double(q.line)
            let k = QZEase.in(QZEase.part(t, 0.02 + abs(l - n / 2) * 0.02, 0.46)), g = QZEase.inOut(QZEase.part(t, 0.4, 0.82))
            let y = QZEase.mix(q.y - q.size * 0.36, cy + (l - (n - 1) / 2) * 5, max(k * 0.5, g))
            put(&f, i, QZEase.mix(q.x, 24 + (q.x - 24) * 1.02, k), y + q.size * 0.36,
                alpha: 1 - QZEase.part(t, 0.84, 0.98), sx: 1 + k * 0.12, sy: max(0.05, 1 - k * 0.95))
        }
    }

    private func image(_ t: Double, _ f: inout QZEnterFrame) {
        let a = QZEase.inOut(QZEase.part(t, 0.05, 0.72)), big = QZEase.in(QZEase.part(t, 0.7, 1.12)), tail = ending
        let ly = tail[tail.count / 2].y
        f.lens = QZEnterFrame.Lens(x: QZEase.mix(60, width - 140, a), y: ly - 70 + sin(a * 5) * 34,
                       radius: QZEase.out(QZEase.part(t, 0, 0.2)) * 62 + big * 620, zoom: 1.75 + big * 3, alpha: 1 - big)
        let dim = QZEase.mix(1, 0.35, QZEase.part(t, 0, 0.3))
        for (i, q) in glyphs.enumerated() { put(&f, i, q.x, q.y, alpha: dim) }
    }
}

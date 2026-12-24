import CoreGraphics
import Foundation

/// 从封面取的颜色和山脊。染成卡纸的颜色，明暗按层排，封面换成什么都排得开。数照 in-paper.js 的 dye()。
struct SREntrancePaperDye {
    let snow = SIMD3(0.95, 0.905, 0.82), cream = SIMD3(0.86, 0.765, 0.60)
    let warm: SIMD3<Double>, deep: SIMD3<Double>, mid: SIMD3<Double>, dusk: SIMD3<Double>, sky: SIMD3<Double>
    /// 封面从左到右最分明的那道明暗交界，0…1。
    let ridge: [Double]

    init(cover: CGImage) {
        var bins = [SIMD4<Double>](repeating: .zero, count: 12)
        for c in Self.pixels(cover, width: 24, height: 36) {
            let high = c.max(), s = high - c.min()
            guard s >= 0.07 else { continue }
            let hue: Double = high == c.x ? ((c.y - c.z) / s + 6).truncatingRemainder(dividingBy: 6) : high == c.y ? (c.z - c.x) / s + 2 : (c.x - c.y) / s + 4
            bins[Int(hue * 2) % 12] += SIMD4(c.x, c.y, c.z, 1) * (s * s)
        }
        func most(_ isHot: Bool) -> SIMD3<Double>? {
            let fit = bins.indices.filter { (Double(min(abs($0 - 1), 12 - abs($0 - 1))) <= 2.5) == isHot && bins[$0].w > 0.02 }
            return fit.max { bins[$0].w < bins[$1].w }.map { SIMD3(bins[$0].x, bins[$0].y, bins[$0].z) / bins[$0].w }
        }
        func set(_ c: SIMD3<Double>, _ light: Double, _ colour: Double) -> SIMD3<Double> {
            let a = c * (light / Self.light(c)), off = a - light, wide = max(abs(off.x), abs(off.y), abs(off.z), 1e-6), k = min(2.2, max(0.3, colour * light / wide))
            return (off * k + light).clamped(lowerBound: SIMD3(repeating: 0.008), upperBound: SIMD3(repeating: 0.97))
        }
        func kraft(_ c: SIMD3<Double>, _ light: Double, _ much: Double) -> SIMD3<Double> { c + (SIMD3(0.34, 0.25, 0.165) * (light / 0.265) - c) * much }
        let cold = most(false) ?? SIMD3(0.16, 0.30, 0.42)
        warm = set(most(true) ?? SIMD3(0.72, 0.28, 0.17), 0.33, 1.15)
        deep = kraft(set(cold, 0.19, 0.85), 0.19, 0.10); mid = kraft(set(cold, 0.40, 0.55), 0.40, 0.18)
        dusk = kraft(set(cold, 0.27, 0.72), 0.27, 0.14); sky = kraft(set(cold, 0.16, 0.95), 0.16, 0.12)

        let n = 26, m = 40, small = Self.pixels(cover, width: n, height: m).map(Self.light)
        let raw = (0..<n).map { i -> Double in
            var best = 0.0, row = m / 2
            for j in 5..<(m - 8) {
                let above = small[(j - 1) * n + i] + small[(j - 2) * n + i], below = small[(j + 1) * n + i] + small[(j + 2) * n + i]
                let g = abs(above - below) * (1 - abs(Double(j) / Double(m) - 0.45))
                if g > best { best = g; row = j }
            }
            return 1 - Double(row) / Double(m)
        }
        let soft = raw.indices.map { (raw[max(0, $0 - 1)] + raw[$0] * 2 + raw[min(n - 1, $0 + 1)]) / 4 }
        let low = soft.min() ?? 0, wide = max(0.08, (soft.max() ?? 0) - low)
        ridge = soft.map { min(1, max(0, ($0 - low) / wide)) }
    }

    private static func light(_ c: SIMD3<Double>) -> Double { max(1e-6, c.x * 0.3 + c.y * 0.59 + c.z * 0.11) }

    /// 缩成一小张读颜色。没有封面、透明的地方是纸本自己的底色。
    private static func pixels(_ image: CGImage, width w: Int, height h: Int) -> [SIMD3<Double>] {
        let base = SIMD3(138.0, 115.0, 80.0) / 255
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data else { return Array(repeating: base, count: w * h) }
        let box = CGRect(x: 0, y: 0, width: w, height: h)
        context.setFillColor(red: base.x, green: base.y, blue: base.z, alpha: 1)
        context.fill(box)
        context.interpolationQuality = .high
        context.draw(image, in: box)
        let bytes = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        return (0..<w * h).map { SIMD3(Double(bytes[$0 * 4]), Double(bytes[$0 * 4 + 1]), Double(bytes[$0 * 4 + 2])) / 255 }
    }
}

/// 剪这张卡用的随机数。样子（树冠、山脊）一直用同一个种子；哪扇窗亮照网页，种子从这条路线的编号来（in-paper.js 的 `(T.seed || 7) + 5`）。
/// 两串一起往前走，每一样东西取第几个数和网页对得上。
struct SREntrancePaperDice {
    private var shape = SRGroundDice(12), lamp: SRGroundDice
    init(route: String) { lamp = SRGroundDice(Self.seed(route)) }

    mutating func roll() -> Double { _ = lamp.roll(); return shape.roll() }
    mutating func isLit() -> Bool { _ = shape.roll(); return lamp.roll() < 0.72 }

    /// 网页的 hash()：FNV-1a，一个 UTF-16 一步。编号是空的就是 7。
    static func seed(_ route: String) -> UInt32 {
        guard !route.isEmpty else { return 12 }
        let made = route.utf16.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        return (made == 0 ? 7 : made) &+ 5
    }
}
protocol SREntrancePaperRoll { mutating func roll() -> Double }
extension SREntrancePaperDice: SREntrancePaperRoll {}
extension SRGroundDice: SREntrancePaperRoll {}

/// 那张立体贺卡：山、树、房子、电线、云、门。照 in-paper.js 的 sheet() 和 card() 一片一片剪出来。
/// 一个角三组数：x、离折线 b、高 a、前后 n ｜ 竖片离竖边多远（贴着背页的片是跟着晃多少）、折得多开、贴图 u v ｜ 颜色、种类。b 平铺在底页上的 a 记 -99。
struct SREntrancePaperCard {
    enum Kind: Float { case card = 0, ticket, window, ground, sky, print, edge, line, path, room, relief, page = 16, flap, flapEdge }
    typealias Point = SIMD2<Double>
    typealias Colour = SIMD3<Double>

    private(set) var corners: [SIMD4<Float>] = []
    private let dye: SREntrancePaperDye
    private var dice: SREntrancePaperDice
    /// 每扇窗亮不亮，照剪的先后。
    private(set) var windows: [Bool] = []

    /// 网页样例《最后一件失物》的编号。外面还没把这一局的编号传进来时用它，窗和网页那张样例一样。
    static let sample = "9900001"

    /// radius 是票的圆角，用卡的单位。route 是这条路线的编号，只管哪扇窗亮。
    init(dye: SREntrancePaperDye, radius: Double, route: String = Self.sample) {
        self.dye = dye; dice = SREntrancePaperDice(route: route)
        corners.reserveCapacity(90_000)
        backdrop(radius)
        hills()
        village()
        street()
        hanging()
        road()
        var half = Cut(b: 0, colour: tint(dye.cream, 0.32), kind: .ground, n0: -0.07)
        half.back = (SIMD3(1, 1, 1), .ticket)
        cut(Self.sheet(radius), half)
    }

    // MARK: 剪一片

    /// 一片怎么贴：离折线 b、前后 n0、厚 t、斜边 ch。hinge 是绕竖边转的片（竖边在哪、折得多开）；sway 是风一吹偏多少。
    struct Cut {
        var b: Double, colour: Colour, kind = Kind.card, n0 = 0.0, t = 0.07, ch = 0.032, isFlat = false
        var hinge: (x: Double, c: Double)?, back: (colour: Colour, kind: Kind)?
        var uv: ((Point) -> Point)?, sway: ((Point) -> Double)?
        init(b: Double, colour: Colour, kind: Kind = .card, n0: Double = 0, t: Double = 0.07, ch: Double = 0.032, isFlat: Bool = false) {
            self.b = b; self.colour = colour; self.kind = kind; self.n0 = n0; self.t = t; self.ch = ch; self.isFlat = isFlat || kind == .ground || kind == .path
        }
    }

    private mutating func put(_ at: SIMD4<Double>, _ fold: SIMD4<Double>, _ colour: Colour, _ kind: Kind) {
        corners.append(SIMD4<Float>(at)); corners.append(SIMD4<Float>(fold))
        corners.append(SIMD4(Float(colour.x), Float(colour.y), Float(colour.z), kind.rawValue))
    }

    private mutating func cut(_ shape: [Point], _ o: Cut) {
        var p = shape.indices.filter { i in let d = shape[i] - shape[(i + 1) % shape.count]; return (d * d).sum().squareRoot() > 0.004 }.map { shape[$0] }
        if Self.area(p) < 0 { p.reverse() }
        let n = p.count, ch = min(o.ch, o.t * 0.6)
        let inner = p.indices.map { i -> Point in
            func out(_ d: Point) -> Point { SIMD2(d.y, -d.x) / (d * d).sum().squareRoot() }
            let m = out(p[i] - p[(i + n - 1) % n]) + out(p[(i + 1) % n] - p[i]), long = max(0.7, (m * m).sum())
            let push = (m * (2 / long)).clamped(lowerBound: SIMD2(repeating: -1.6), upperBound: SIMD2(repeating: 1.6))
            return p[i] - push * ch
        }
        func add(_ q: Point, _ depth: Double, _ colour: Colour, _ kind: Kind, to card: inout Self) {
            let u = o.uv?(q) ?? q
            if o.isFlat { card.put(SIMD4(q.x, q.y, -99, depth), SIMD4(0, 0, u.x, u.y), colour, kind) }
            else if let h = o.hinge { card.put(SIMD4(h.x, o.b, q.y, depth), SIMD4(q.x - h.x, h.c, u.x, u.y), colour, kind) }
            else { card.put(SIMD4(q.x, o.b, q.y, depth), SIMD4(o.sway?(q) ?? 0, 0, u.x, u.y), colour, kind) }
        }
        for i in Self.triangles(inner) { add(inner[i], o.n0 + o.t, o.colour, o.kind, to: &self) }
        if o.t > 0.02 {
            let white = SIMD3(0.97, 0.945, 0.88), isThin = o.t < 0.06, low = isThin ? o.n0 : o.n0 + o.t - ch   // 薄的那层，白边和侧面并成一条
            for i in 0..<n {
                let j = (i + 1) % n
                let rim: [(Point, Double)] = [(p[i], low), (p[j], low), (inner[j], o.n0 + o.t), (p[i], low), (inner[j], o.n0 + o.t), (inner[i], o.n0 + o.t)]
                for (q, d) in rim { add(q, d, white, .edge, to: &self) }
                guard !isThin else { continue }
                let side: [(Point, Double)] = [(p[i], o.n0), (p[j], o.n0), (p[j], low), (p[i], o.n0), (p[j], low), (p[i], low)]
                for (q, d) in side { add(q, d, white, .edge, to: &self) }
            }
        }
        if let back = o.back { for i in Self.triangles(p) { add(p[i], o.n0, back.colour, back.kind, to: &self) } }
    }

    private static func area(_ p: [Point]) -> Double {
        p.indices.reduce(0) { sum, i in let a = p[i], b = p[(i + 1) % p.count]; return sum + a.x * b.y - b.x * a.y }
    }

    /// 剪掉一只只耳朵，把轮廓拆成三角形。
    private static func triangles(_ p: [Point]) -> [Int] {
        func turn(_ a: Int, _ b: Int, _ c: Int) -> Double { let u = p[b] - p[a], v = p[c] - p[a]; return u.x * v.y - u.y * v.x }
        var left = Array(p.indices), out: [Int] = [], i = 0, miss = 0
        while left.count > 3, miss <= left.count {
            let m = left.count, a = left[(i + m - 1) % m], b = left[i % m], c = left[(i + 1) % m], bend = turn(a, b, c)
            let isEar = bend > 1e-9 && !left.contains { $0 != a && $0 != b && $0 != c && turn(a, b, $0) >= 0 && turn(b, c, $0) >= 0 && turn(c, a, $0) >= 0 }
            if isEar { out += [a, b, c] }
            if isEar || abs(bend) <= 1e-9 { left.remove(at: i % m); miss = 0 } else { i += 1; miss += 1 }
            i %= left.count
        }
        return left.count == 3 ? out + left : out
    }

    // MARK: 手剪的线

    private func tint(_ c: Colour, _ much: Double) -> Colour { c + (dye.snow - c) * much }
    private func soft(_ c: Colour, _ much: Double) -> Colour { c + (dye.cream - c) * much }

    private static func wobble(_ r: inout some SREntrancePaperRoll, _ size: Double) -> (Double) -> Double {
        var waves: [SIMD3<Double>] = []
        for _ in 0..<4 { let p = r.roll() * 6.28, f = 1.1 + r.roll() * 3.4; waves.append(SIMD3(p, f, size * (0.4 + r.roll() * 0.6))) }
        return { x in waves.reduce(0) { $0 + sin(x * $1.y + $1.x) * $1.z } }
    }
    private static func wobble(seed: UInt32, _ size: Double) -> (Double) -> Double { var r = SRGroundDice(seed); return wobble(&r, size) }

    private static func arc(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ from: Double, _ to: Double, _ n: Int) -> [Point] {
        (0...n).map { i in let a = from + (to - from) * Double(i) / Double(n); return SIMD2(x + cos(a) * rx, y + sin(a) * ry) }
    }
    private static func range(_ x0: Double, _ x1: Double, step: Double = 0.13, _ f: (Double) -> Double) -> [Point] {
        let n = Int(((x1 - x0) / step).rounded(.up))
        let top = (0...n).map { i -> Point in let x = x0 + (x1 - x0) * Double(i) / Double(n); return SIMD2(x, max(0.015, f(x))) }
        return [SIMD2(x0, 0)] + top + [SIMD2(x1, 0)]
    }
    /// 一片树叶子的轮廓：一圈手剪的弧。
    private static func crown(_ r: inout some SREntrancePaperRoll, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ n: Int) -> [Point] {
        let turn = r.roll() * 6
        var lobes: [Double] = []
        for _ in 0..<n { lobes.append(0.9 + r.roll() * 0.2) }
        return (0..<n * 7).map { i in
            let a = Double(i) / Double(n * 7) * 6.2832, k = i / 7, f = Double(i % 7) / 7
            let m = (0.86 + 0.16 * sin(f * .pi)) * (lobes[k] + (lobes[(k + 1) % n] - lobes[k]) * f)
            return SIMD2(x + cos(a + turn) * rx * m, y + sin(a + turn) * ry * m)
        }
    }
    private static func sheet(_ r: Double, door: [Point] = []) -> [Point] {
        let w = SREntrancePaperPath.cardWidth / 2, h = SREntrancePaperPath.cardLength
let low = arc(-w + r, r, r, r, .pi, .pi * 1.5, 8), side = arc(w - r, r, r, r, -.pi / 2, 0, 8)
        let high = arc(w - r, h - r, r, r, 0, .pi / 2, 8), far = arc(-w + r, h - r, r, r, .pi / 2, .pi, 8)
        return Array([low, door, side, high, far].joined())
    }
    private static func box(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> [Point] { [SIMD2(x0, y0), SIMD2(x1, y0), SIMD2(x1, y1), SIMD2(x0, y1)] }

    // MARK: 小零件

    /// 撑条：从底页 b0 平着连到 b。
    private mutating func strut(_ x: Double, _ b: Double, _ a: Double, _ w: Double, _ colour: Colour, from b0: Double = 0) {
        let q = Self.box(x - w / 2, b0, x + w / 2, b)
        for i in [0, 1, 2, 0, 2, 3] { put(SIMD4(q[i].x, q[i].y, a, 0), SIMD4(0, 0, q[i].x, q[i].y), colour, .card) }
    }
    /// 粘在底页上的脚。
    private mutating func foot(_ x0: Double, _ x1: Double, _ b: Double, _ colour: Colour) {
        cut([SIMD2(x0, b), SIMD2(x1, b), SIMD2(x1 - 0.22, b + 0.42), SIMD2(x0 + 0.22, b + 0.42)], Cut(b: 0, colour: colour, n0: 0.004, t: 0.03, ch: 0.012, isFlat: true))
    }
    private mutating func house(_ x: Double, _ w: Double, _ h: Double, roof: Double, _ b: Double, _ wall: Colour, _ cap: Colour, n0: Double = 0) {
        let l = x - w / 2, r = x + w / 2, over = 0.17, eave = h - over * roof / (w / 2)
        cut([SIMD2(l, 0), SIMD2(r, 0), SIMD2(r, h), SIMD2(x, h + roof * 0.92), SIMD2(l, h)], Cut(b: b, colour: wall, n0: n0))
        cut([SIMD2(l - over, eave - 0.02), SIMD2(l - over + 0.04, eave - 0.12), SIMD2(x, h + roof - 0.3), SIMD2(r + over - 0.04, eave - 0.12), SIMD2(r + over, eave - 0.02), SIMD2(x, h + roof + 0.05)],
            Cut(b: b, colour: cap, n0: n0 + 0.07, ch: 0.025))
        let rows = max(1, Int(h / 0.95))
        for j in 0..<rows {
            for i in 0..<2 {
                let at = SIMD2(l + w / 2 * (Double(i) + 0.5), (Double(j) + 0.28) * h / Double(rows)), half = SIMD2(min(0.2, w / 2 * 0.28), min(0.25, h / Double(rows) * 0.3)), top = at.y + half.y * 1.2, isLit = dice.isLit()
                windows.append(isLit)
                var pane = Cut(b: b, colour: isLit ? SIMD3(1, 0.70, 0.30) : tint(dye.deep, 0.1), kind: isLit ? .window : .card, n0: n0 + 0.058, t: 0.016)
                pane.uv = { ($0 - at) / half }
                cut([SIMD2(at.x - half.x, at.y), SIMD2(at.x + half.x, at.y), SIMD2(at.x + half.x, top)] + Self.arc(at.x, top, half.x, half.x * 0.8, 0, .pi, 7) + [SIMD2(at.x - half.x, top)], pane)
            }
        }
    }
    private mutating func tree(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ b: Double, _ leaf: Colour, n0: Double = 0) {
        let side: Double = dice.roll() < 0.5 ? -1 : 1, ry = min(h * 0.40, w * 0.62), top = y + h - ry * 1.04, s = w * 0.05
        let lean: (Point) -> Double = { side * max(0, $0.y - y) * min(1, max(0, ($0.y - y) / h)) }
        var trunk = Cut(b: b, colour: tint(dye.warm, 0.1) * 0.55, n0: n0, t: 0.04), big = Cut(b: b, colour: leaf, kind: .relief, n0: n0 + 0.04, t: 0.045, ch: 0.02), small = Cut(b: b, colour: soft(leaf, 0.13), n0: n0 + 0.085, t: 0.035, ch: 0.016)
        trunk.sway = lean; big.sway = lean; small.sway = lean
        cut([SIMD2(x - s, y), SIMD2(x + s, y), SIMD2(x + s * 0.7, y + h * 0.4), SIMD2(x + w * 0.2, top), SIMD2(x + w * 0.15, top + 0.05), SIMD2(x, y + h * 0.5),
             SIMD2(x - w * 0.17, top - ry * 0.1), SIMD2(x - w * 0.22, top - ry * 0.12), SIMD2(x - s * 0.7, y + h * 0.38)], trunk)
        cut(Self.crown(&dice, x, top, w / 2 * 0.98, ry, 9), big)
        cut(Self.crown(&dice, x - w * 0.09, top + ry * 0.2, w * 0.31, ry * 0.58, 7), small)
    }
    /// 门口的小树：两片在中线相连，跟着卡一起朝人张开。
    private mutating func cornerTree(_ x: Double, _ b: Double, _ h: Double, _ w: Double, _ leaf: Colour) {
        var r = SRGroundDice(77)
        let ry = h * 0.36, crown = Self.crown(&r, x, h - ry, w / 2, ry, 8), long = w * 0.3, v = atan(1 / 0.5)
        for s in [-1.0, 1] {
            var leaves = Cut(b: b, colour: leaf), trunk = Cut(b: b, colour: dye.warm * 0.5)
            leaves.hinge = (x, 0.5); trunk.hinge = (x, 0.5)
            cut(crown.map { SIMD2(s * max(0, s * ($0.x - x)) + x, $0.y) }, leaves)
            cut([SIMD2(x, 0), SIMD2(x + s * 0.045, 0.03), SIMD2(x + s * 0.035, h * 0.4), SIMD2(x, h * 0.4)], trunk)
            put(SIMD4(x, b, 0, 0), .zero, dye.deep, .card); put(SIMD4(x, b + long, 0, 0), .zero, dye.deep, .card)
            put(SIMD4(x, b, long * cos(v), 0), SIMD4(s * long * sin(v), 0.5, 0, 0), dye.deep, .card)
        }
    }
    private mutating func thread(_ x: Double, _ b: Double, _ a0: Double, _ a1: Double, n: Double, sway: ((Point) -> Double)? = nil) {
        let q = Self.box(x - 0.012, a0, x + 0.012, a1)
        for i in [0, 1, 2, 0, 2, 3] { put(SIMD4(q[i].x, b, q[i].y, n), SIMD4(sway?(q[i]) ?? 0, 0, 0, 0), SIMD3(0.62, 0.56, 0.48), .line) }
    }

    // MARK: 一层一层

    /// 背页是天，正中切掉一道门；两扇门上印着封面的左半和右半。
    private mutating func backdrop(_ radius: Double) {
        cut(Self.sheet(radius, door: [SIMD2(-2, 0), SIMD2(-2, 6), SIMD2(2, 6), SIMD2(2, 0)]), Cut(b: 0, colour: dye.sky, kind: .sky, n0: -0.07))
        for s in [-1.0, 1] {
            let x = s * 2, far = x - s * 1.985
            var door = Cut(b: 0, colour: dye.snow, kind: .print, n0: -0.07)
            door.hinge = (x, -0.866); door.back = (dye.cream, .card)
            door.uv = { SIMD2($0.x / 4 + 0.5, $0.y / 6) }
            cut([SIMD2(x, 0.03), SIMD2(far, 0.03), SIMD2(far, 5.97), SIMD2(x, 5.97)], door)
        }
        cut([SIMD2(-2.26, 0), SIMD2(-2, 0), SIMD2(-2, 6), SIMD2(2, 6), SIMD2(2, 0), SIMD2(2.26, 0), SIMD2(2.26, 6.26), SIMD2(-2.26, 6.26)], Cut(b: 0, colour: tint(dye.warm, 0.08)))
    }

    /// 从路边 gap 往外爬高的一片坡。
    private mutating func slope(_ side: Double, _ b: Double, _ high: Double, _ gap: Double, _ seed: UInt32) -> (Double) -> Double {
        let w = Self.wobble(seed: seed, 0.08), phase = Double(seed)
        let f: (Double) -> Double = { x in
            let t = min(1, max(0, (side * x - gap) / (5 - gap)))
            return high * pow(t, 0.7) * (1 - 0.16 * sin(t * 5 + phase)) + w(x) * min(1, t * 4)
        }
        cut(side < 0 ? Self.range(-5, -gap, f) : Self.range(gap, 5, f), Cut(b: b, colour: dye.dusk, kind: .relief))
        return f
    }

    private mutating func hills() {
        let line = dye.ridge
        func level(_ x: Double) -> Double {
            let q = min(1, max(0, (x + 5) / 10)) * Double(line.count - 1), i = min(line.count - 2, Int(q))
            return line[i] + (line[i + 1] - line[i]) * (q - Double(i))
        }
        // 远山一整片，正中剪出拱门，把门框在里面
        let rough = Self.wobble(&dice, 0.035), hole = [SIMD2(2.55, 0)] + Self.arc(0, 5.65, 2.55, 1.55, 0, .pi, 22) + [SIMD2(-2.55, 0)]
        cut(Self.range(-5, 5, step: 0.16) { 7.75 + 4.9 * level($0) + rough($0) } + hole, Cut(b: 1.5, colour: dye.mid, kind: .relief))
        strut(-3.9, 1.5, 5, 0.5, dye.mid); strut(3.9, 1.5, 5, 0.5, dye.mid)
        foot(-4.9, -2.55, 1.5, dye.mid); foot(2.55, 4.9, 1.5, dye.mid)
        for (side, seed) in [(-1.0, UInt32(89)), (1, 91)] {
            let w = Self.wobble(seed: seed, 0.07), gap = 2.57
            let f: (Double) -> Double = { x in
                let t = min(1, max(0, (side * x - gap) / (5 - gap)))
                return (4.6 + 3.4 * level(-x)) * pow(t, 0.62) * (1 - 0.22 * sin(t * 6 + 1)) + w(x) * min(1, t * 4)
            }
            cut(side < 0 ? Self.range(-5, -gap, f) : Self.range(gap, 5, f), Cut(b: 1.5, colour: soft(dye.mid, 0.16), kind: .relief, n0: 0.07))
        }
        let left = slope(-1, 3, 6.6, 2.5, 11), right = slope(1, 3, 5.6, 2.6, 23)
        strut(-4.2, 3, 4.2, 0.4, dye.dusk); strut(4.2, 3, 3.4, 0.4, dye.dusk)
        foot(-4.9, -2.6, 3, dye.dusk); foot(2.7, 4.9, 3, dye.dusk)
        for (x, h, w) in [(-4.25, 2.1, 1.25), (-3.35, 1.7, 1.05), (3.4, 1.6, 1.0), (4.3, 2.1, 1.3)] {
            tree(x, max(0, (x < 0 ? left(x) : right(x)) - 0.35), w, h, 3, soft(dye.deep, 0.12), n0: 0.07)
        }
        cornerTree(-2.5, 3.7, 2.0, 1.1, soft(dye.deep, 0.2)); cornerTree(2.55, 3.9, 1.75, 1.0, soft(dye.deep, 0.14))
    }

    /// 小镇一排房子、几根天线。
    private mutating func village() {
        let b = 4.9, ink = dye.deep * 0.8
        let homes: [(x: Double, w: Double, h: Double, roof: Double, wall: Colour, cap: Colour)] = [
            (-4.12, 1.35, 2.5, 1.0, dye.cream, dye.warm), (-2.95, 1.15, 1.7, 0.8, soft(dye.warm, 0.45), dye.dusk), (3.05, 1.25, 1.9, 0.85, dye.cream, dye.warm), (4.14, 1.3, 3.0, 1.0, soft(dye.mid, 0.45), dye.deep),
        ]
        for one in homes { house(one.x, one.w, one.h, roof: one.roof, b, one.wall, one.cap); foot(one.x - one.w / 2, one.x + one.w / 2, b, one.wall) }
        strut(-4.12, b, 2.2, 0.4, dye.dusk); strut(4.14, b, 2.6, 0.4, dye.dusk); strut(3.05, b, 1.5, 0.3, dye.dusk); strut(-2.95, b, 1.4, 0.3, dye.dusk)
        for (x, y) in [(-2.7, 2.2), (3.35, 2.5), (4.45, 3.4)] {
            let stick = Cut(b: b, colour: ink, n0: -0.05, t: 0.025, ch: 0.006)
            cut(Self.box(x - 0.02, y, x + 0.02, y + 0.7), stick)
            for (d, k) in [(0.52, 0.22), (0.38, 0.15)] { cut(Self.box(x - k, y + d, x + k, y + d + 0.035), stick) }
        }
    }

    /// 电线杆、电线，和从两边挤过来的房子、树。
    private mutating func street() {
        let deep = dye.deep, warm = dye.warm, cream = dye.cream, b = 6.8, wood = tint(warm, 0.05) * 0.42
        for (x, h) in [(-2.62, 5.6), (2.75, 5.2)] {
            cut([SIMD2(x - 0.045, 0), SIMD2(x + 0.045, 0), SIMD2(x + 0.036, h), SIMD2(x - 0.036, h)], Cut(b: b, colour: wood, t: 0.05, ch: 0.012))
            for (d, k) in [(0.30, 0.48), (0.72, 0.36)] { cut(Self.box(x - k, h - d, x + k, h - d + 0.075), Cut(b: b, colour: wood, n0: 0.05, t: 0.03, ch: 0.01)) }
        }
        for (x0, y0, x1, y1) in [(-2.95, 5.3, -4.98, 5.75), (-2.96, 4.9, -4.98, 5.2), (3.05, 4.9, 4.98, 5.5), (3.0, 4.5, 4.98, 4.95)] {
            let sag = (0...12).map { i -> Point in let u = Double(i) / 12; return SIMD2(x0 + (x1 - x0) * u, y0 + (y1 - y0) * u - 0.28 * 4 * u * (1 - u)) }
            cut(sag.map { $0 - SIMD2(0, 0.013) } + sag.reversed().map { $0 + SIMD2(0, 0.013) }, Cut(b: b, colour: tint(deep, 0.02) * 0.5, n0: 0.06, t: 0.012))
        }
        foot(-3, -2.3, b, cream); foot(2.4, 3.1, b, cream); strut(-2.62, b, 0.5, 0.08, warm, from: 4.9); strut(2.75, b, 0.5, 0.08, warm, from: 4.9)
        for (x, h, w, k) in [(-4.0, 3.0, 1.75, 0.1), (4.05, 3.4, 1.8, 0.06)] { tree(x, 0, w, h, b, soft(deep, k), n0: 0.1); foot(x - 0.4, x + 0.4, b, deep); strut(x, b, h * 0.4, 0.1, deep, from: 4.9) }

        let near = 8.7, last = 10.9
        house(-2.75, 1.7, 3.7, roof: 1.25, near, soft(warm, 0.30), deep, n0: 0.09); foot(-3.6, -1.9, near, cream); strut(-2.62, near, 0.5, 0.3, cream, from: 6.8)
        tree(-4.22, 0, 1.3, 3.1, near, soft(deep, 0.1)); tree(2.35, 0, 2.3, 4.7, near, soft(deep, 0.10), n0: 0.09); foot(1.9, 2.9, near, deep); strut(2.35, near, 0.5, 0.1, deep, from: 6.8)
        house(4.05, 1.5, 2.6, roof: 1.0, near, cream, warm); strut(4.1, near, 1.1, 0.3, cream, from: 6.8)
        tree(-2.05, 0, 1.95, 3.75, last, soft(warm, 0.12), n0: 0.09); foot(-2.5, -1.6, last, warm); strut(-2.05, last, 0.5, 0.08, warm, from: near)
        house(-3.9, 1.7, 1.9, roof: 0.95, last, cream, dye.dusk); strut(-3.1, last, 0.5, 0.2, cream, from: near)
        house(2.45, 1.75, 2.15, roof: 1.05, last, cream, warm, n0: 0.09); foot(1.6, 3.3, last, cream); strut(2.45, last, 0.5, 0.1, cream, from: near)
        tree(4.05, 0, 1.45, 3.2, last, soft(deep, 0.16)); strut(4.05, last, 0.5, 0.08, deep, from: near)
    }

    /// 云和燕子，用线从上面吊着。
    private mutating func hanging() {
        for (x, a, b, s) in [(-3.1, 10.7, 3.2, 0.8), (3.3, 8.6, 4.4, 0.74), (-0.6, 12.4, 1.9, 0.55), (-3.3, 8.1, 5.0, 0.5)] {
            let top = SREntrancePaperPath.cardLength - b - 0.05, side: Double = x < 0 ? -1 : 1, swing: (Point) -> Double = { side * (100 + max(0, top - $0.y)) }
            let puffs = [(-1.5, 0.0, 0.55), (-0.75, 0.32, 0.72), (0.25, 0.5, 0.85), (1.15, 0.22, 0.62), (1.75, 0, 0.42)]
            let edge = puffs.enumerated().flatMap { i, q in Self.arc(q.0, q.1, q.2, q.2 * 0.9, i == 0 ? 3.7 : 2.5, i == 4 ? -0.6 : 0.62, 9) }
            var cloud = Cut(b: b, colour: dye.snow)
            cloud.sway = swing
            cut(edge.map { SIMD2(x + $0.x * s, a + max(-0.22, $0.y) * s) }, cloud)
            for d in [-0.8, 0.9] { thread(x + d * s, b, a + 0.5 * s, top, n: 0.03, sway: swing); strut(x + d * s, b, top, 0.07, dye.dusk) }
        }
        let wing: [Point] = [SIMD2(-1, 0.34), SIMD2(-0.45, 0.30), SIMD2(-0.05, 0.02), SIMD2(0.22, 0.10), SIMD2(0.62, 0.52), SIMD2(1.05, 0.62), SIMD2(0.62, 0.22),
                             SIMD2(0.34, -0.10), SIMD2(0.52, -0.24), SIMD2(0.30, -0.24), SIMD2(0.02, -0.26), SIMD2(-0.34, -0.52), SIMD2(-0.22, -0.24), SIMD2(-0.50, 0.02)]
        for (x, a, b, z, side) in [(2.7, 7.0, 5.6, 0.42, 1.0), (-2.9, 6.7, 6.2, 0.36, -1), (3.9, 7.4, 6.0, 0.3, 1)] {
            cut(wing.map { SIMD2(x + $0.x * z * side, a + $0.y * z) }, Cut(b: b, colour: tint(dye.deep, 0.04), t: 0.03, ch: 0.01))
            thread(x, b, a, SREntrancePaperPath.cardLength - b - 0.1, n: -0.01)
        }
    }

    private mutating func road() {
        func middle(_ a: Double) -> Double { 0.26 * sin(a * 0.62) * SREntrancePaperPath.smooth(a, 0, 3) }
        func half(_ a: Double) -> Double { 0.56 + 0.05 * sin(a * 2.1) + 0.015 * sin(a * 4.3) }
        let along = Array(stride(from: 0.06, through: SREntrancePaperPath.cardLength - 0.1, by: 0.14))
        cut(along.map { SIMD2(middle($0) + half($0), $0) } + along.reversed().map { SIMD2(middle($0) - half($0 + 1), $0) }, Cut(b: 0, colour: soft(dye.warm, 0.66) * 0.80, kind: .path, n0: 0.002, t: 0.035, ch: 0.014))
    }

    // MARK: 卡以外的几片

    private static func quad(_ p: [SIMD3<Double>], _ uv: [Point], _ colour: Colour, _ kind: Kind) -> [SIMD4<Float>] {
        [0, 1, 2, 0, 2, 3].flatMap { i -> [SIMD4<Float>] in
            let u = uv[i % uv.count]
            return [SIMD4(Float(p[i].x), 0, Float(p[i].y), Float(p[i].z)), SIMD4(0, 0, Float(u.x), Float(u.y)), SIMD4(Float(colour.x), Float(colour.y), Float(colour.z), kind.rawValue)]
        }
    }
    /// 整页垫在底下的那一张。
    static let table = quad([SIMD3(-40, -40, -0.09), SIMD3(40, -40, -0.09), SIMD3(40, 40, -0.09), SIMD3(-40, 40, -0.09)], [.zero], .zero, .page)
    /// 门里还没看见地的时候，先是一间暗屋子。
    static let room = quad([SIMD3(-9, -0.03, -10.98), SIMD3(9, -0.03, -10.98), SIMD3(9, 12, -11), SIMD3(-9, 12, -11)], [.zero], SIMD3(0.082, 0.066, 0.054), .room)
        + quad([SIMD3(-9, -0.012, 0.12), SIMD3(9, -0.012, 0.12), SIMD3(9, -0.012, -11), SIMD3(-9, -0.012, -11)], [SIMD2(1, 0)], SIMD3(0.115, 0.088, 0.066), .room)
    /// 门里吊着的一盏纸灯：灯罩和一根线。
    static let lamp: [SIMD4<Float>] = {
        let z = -2.6, low = 3.55, high = 4.17
        func spot(_ i: Int, _ r: Double, _ y: Double) -> SIMD3<Double> { let a = Double(i) / 44 * 6.2832; return SIMD3(cos(a) * r, y, z + sin(a) * r) }
        let shade = (0..<44).flatMap { i in quad([spot(i, 0.62, low), spot(i + 1, 0.62, low), spot(i + 1, 0.26, high), spot(i, 0.26, high)], [SIMD2(3, 0), SIMD2(3, 0), SIMD2(3, 1), SIMD2(3, 1)], SIMD3(1, 1, 1), .room) }
        return shade + quad([SIMD3(-0.014, high, z), SIMD3(0.014, high, z), SIMD3(0.014, 14, z), SIMD3(-0.014, 14, z)], [.zero], SIMD3(0.42, 0.30, 0.2), .room)
    }()

    /// 页面折起来的四片，连纸边。uv 是这一点在页面的几成。
    static func flaps(at t: Double, in size: CGSize, ticket: CGRect) -> [SIMD4<Float>] {
        let point = Double(ticket.width) / SREntrancePaperPath.cardWidth
        return SREntrancePaperPath.flaps(at: t, in: size, ticket: ticket).flatMap { f -> [SIMD4<Float>] in
            let c = cos(f.turn), s = sin(f.turn), reach = f.out * f.length
            func up(_ p: Point, _ k: Double) -> SIMD3<Double> { SIMD3(p.x + reach.x * c * k, p.y + reach.y * c * k, f.length * s * k - 0.02) }
            func page(_ p: Point) -> Point { SIMD2((p.x * point + Double(ticket.midX)) / Double(size.width), (Double(ticket.maxY) - p.y * point) / Double(size.height)) }
            let q = [up(f.from, 0), up(f.to, 0), up(f.to, 1), up(f.from, 1)], thick = SIMD3(-f.out.x * s, -f.out.y * s, c) * 0.055
            let edges = [(3, 2), (0, 3), (1, 2)].flatMap { a, b in quad([q[a], q[b], q[b] - thick, q[a] - thick], [.zero], SIMD3(1, 1, 1), .flapEdge) }
            return quad(q, [page(f.from), page(f.to), page(f.to + reach), page(f.from + reach)], SIMD3(1, 1, 1), .flap) + edges
        }
    }
}

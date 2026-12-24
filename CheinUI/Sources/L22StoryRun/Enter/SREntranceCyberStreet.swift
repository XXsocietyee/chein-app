import Foundation

/// 网页那一份随机数，数出来的一样，窗才亮在同样的地方。
struct SREntranceCyberRandom {
    private var state: UInt32
    init(_ seed: UInt32) { state = seed }
    mutating func next() -> Double {
        state = state &+ 0x6D2B_79F5
        var t: UInt32 = (state ^ (state >> 15)) &* (1 | state)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }
    mutating func next(_ a: Double, _ b: Double) -> Double { a + next() * (b - a) }
}

/// 一条直街的全部三角形。墙上真的开洞，窗和门陷进去，阳台雨棚伸出来；灯光在每个角上算好写死。每栋怎么盖在 SREntranceCyberHouses。
/// 一个顶点十五个数：位置 3、朝向 3、哪一组、贴图坐标 2、哪种画法、底色、灯光 3、暗角。
final class SREntranceCyberStreet {
    typealias V = SIMD3<Double>
    typealias T = SIMD2<Double>
    typealias Material = SREntranceCyberPath.Material
    static let stride = 15
    /// 画法：0 墙，1 自己发光，2 玻璃，3 镂空的，4 霓虹。
    enum Kind: Int { case solid, glow, glass, lace, neon }
    struct Sign { var p: V, color: V, power: Double, isFloor: Bool }
    struct Puff { var p: V, radius: Double, color: V, power: Double }
    private struct Lamp { var p: V, color: V, power: Double, along: V?, far: Double, group: Int }

    /// 一面墙的坐标：u 沿墙，v 往上，d 往墙里（负的是伸出来）。
    struct Frame {
        var o: V, U: V, D: V, w = 0.0, s = 1.0
        func at(_ u: Double, _ v: Double, _ d: Double = 0) -> V { V(o.x + U.x * u + D.x * d, o.y + U.y * u + D.y * d, o.z + v) }
        /// 朝人的那一面山墙。
        var end: Frame { Frame(o: o, U: V(s, 0, 0), D: V(0, 1, 0), w: 5, s: s) }
        func moved(_ u: Double, _ v: Double, _ d: Double, w: Double, s: Double) -> Frame { Frame(o: at(u, v, d), U: U, D: D, w: w, s: s) }
    }
    /// 墙上的洞。用引用：墙把临街的洞改浅以后，窗照着新的深浅装。
    final class Hole {
        let u: Double, v: Double, w: Double, h: Double
        var d: Double
        init(_ u: Double, _ v: Double, _ w: Double, _ h: Double, _ d: Double) { self.u = u; self.v = v; self.w = w; self.h = h; self.d = d }
    }
    struct Win {
        var lit = 0.0, half = 0, c = SREntranceCyberStreet.warm, cu = 0.0, n = 2, t = 0.68, fm = V(0.30, 0.24, 0.20), bare = false, drip = 1.3, cage = false, shut: V?, sm = Material.block
    }
    struct Shop {
        /// open 1 开着、0.5 半拉、0 关着；k 是四家里哪一家。
        var open = 0.0, k = 0, c = SREntranceCyberStreet.warm, lit = 1.0, rt = SREntranceCyberStreet.gray, bars: [Double] = [], v = 0.14, d = 1.7, bx = V(0.4, 0.4, 0.4)
    }

    static let gray = V(0.5, 0.5, 0.5), warm = V(1, 0.66, 0.34), amber = V(1, 0.52, 0.20), cream = V(1, 0.84, 0.60), cool = V(0.70, 0.90, 1)
    static let green = V(0.74, 1, 0.80), rose = V(1, 0.56, 0.46), black = V(0.10, 0.11, 0.12), iron = V(0.17, 0.18, 0.19), up = V(0, 0, 1), dark = V(0, 0, 0)

    private(set) var vertices: [Float] = [], signs: [Sign] = [], puffs: [Puff] = []
    /// 每盖完一栋记一次：实的、透的各几个顶点。
    private(set) var marks: [[Int]] = []
    var group = 0
    var random = SREntranceCyberRandom(4127)
    private var solid: [Float] = [], sheer: [Float] = [], lamps: [Lamp] = []

    init() {
        buildHouses()
        bake()
    }
    func mark() { marks.append([solid.count / Self.stride, sheer.count / Self.stride]) }

    // MARK: 小东西

    static func add(_ p: V, _ q: V, _ k: Double) -> V { V(p.x + q.x * k, p.y + q.y * k, p.z + q.z * k) }
    static func mul(_ c: V, _ k: Double) -> V { V(c.x * k, c.y * k, c.z * k) }
    static func neg(_ c: V) -> V { V(-c.x, -c.y, -c.z) }
    private static func pack(_ c: V) -> Double {
        func five(_ x: Double) -> Double { (min(1, max(0, x)) * 31 + 0.5).rounded(.down) }
        return five(c.x) * 1024 + five(c.y) * 32 + five(c.z)
    }
    /// 料是一张 2048 的图，十六格，每格 512，四边各让 16。
    static func uv(_ m: Material, _ u: Double, _ v: Double) -> T {
        if m == .flat { return T(1130.0 / 2048, 1124.0 / 2048) }
        let x = Double(m.rawValue % 4) * 512 + 16 + u * 480, y = Double(m.rawValue / 4) * 512 + 16 + (1 - v) * 480
        return T(x / 2048, y / 2048)
    }
    /// 四小格里的一格：左、下、右、上。
    static func part(_ i: Int) -> SIMD4<Double> {
        let x = Double(i % 2) * 0.5, y = i < 2 ? 0.5 : 0.0
        return SIMD4(x + 0.004, y + 0.004, x + 0.496, y + 0.496)
    }
    static let whole = SIMD4<Double>(0, 0, 1, 1)

    func quad(_ isSheer: Bool, _ p: [V], _ n: V, _ t: [T], _ kind: Kind, _ tint: V, _ light: V, _ ao: Double) {
        let c = Self.pack(tint)
        for k in [0, 1, 2, 0, 2, 3] {
            let a = p[k], b = t[k]
            let one: [Float] = [Float(a.x), Float(a.y), Float(a.z), Float(n.x), Float(n.y), Float(n.z), Float(group), Float(b.x), Float(b.y), Float(kind.rawValue), Float(c), Float(light.x), Float(light.y), Float(light.z), Float(ao)]
            if isSheer { sheer.append(contentsOf: one) } else { solid.append(contentsOf: one) }
        }
    }
    private static func cuts(_ l: Double, _ s: Double) -> [Double] {
        var c = [0.0], x = ((s / 2 + 1e-6).rounded(.down) + 1) * 2 - s
        while x < l - 1e-3 { c.append(x); x += 2 }
        c.append(l)
        var q = [0.0]
        for i in 1..<c.count {
            let d = c[i] - c[i - 1], k = Int((d / 1.05).rounded(.up))
            if k > 0 { for j in 1...k { q.append(c[i - 1] + d * Double(j) / Double(k)) } }
        }
        return q
    }
    /// 一块平面：按两米一张料切开，再切到一米以内，灯光才算得细。背着人的面不要。
    func plane(_ o: V, _ A: V, _ la: Double, _ B: V, _ lb: Double, _ n: V, _ m: Material, _ tint: V = SREntranceCyberStreet.gray, _ ao: Double = 1, _ oa: Double = 0, _ ob: Double = 0) {
        if la < 0.001 || lb < 0.001 || n.y > 0.3 || (n.z > 0.9 && o.z > 1.7) { return }
        let a = Self.cuts(la, oa), b = Self.cuts(lb, ob)
        for i in 1..<a.count { for j in 1..<b.count {
            let u0 = ((oa + a[i - 1]) / 2 + 1e-4).rounded(.down), v0 = ((ob + b[j - 1]) / 2 + 1e-4).rounded(.down)
            func spot(_ x: Double, _ y: Double) -> V { Self.add(Self.add(o, A, x), B, y) }
            func skin(_ x: Double, _ y: Double) -> T { Self.uv(m, min(1, max(0, (oa + x) / 2 - u0)), min(1, max(0, (ob + y) / 2 - v0))) }
            quad(false, [spot(a[i - 1], b[j - 1]), spot(a[i], b[j - 1]), spot(a[i], b[j]), spot(a[i - 1], b[j])], n,
                 [skin(a[i - 1], b[j - 1]), skin(a[i], b[j - 1]), skin(a[i], b[j]), skin(a[i - 1], b[j])], .solid, tint, Self.dark, ao)
        } }
    }
    func box(_ F: Frame, _ u0: Double, _ u1: Double, _ v0: Double, _ v1: Double, _ d0: Double, _ d1: Double, _ m: Material, _ tint: V = SREntranceCyberStreet.gray, _ ao: Double = 1) {
        let p = F.at(u0, v0, d0), u = u1 - u0, v = v1 - v0, d = d1 - d0
        plane(p, F.U, u, Self.up, v, Self.neg(F.D), m, tint, ao)
        plane(p, F.D, d, Self.up, v, Self.neg(F.U), m, tint, ao)
        plane(F.at(u1, v0, d0), F.D, d, Self.up, v, F.U, m, tint, ao)
        if v0 > 0.1 { plane(p, F.U, u, F.D, d, V(0, 0, -1), m, tint, ao * 0.8) }
        plane(F.at(u0, v1, d0), F.U, u, F.D, d, Self.up, m, tint, ao)
    }
    func sheet(_ isSheer: Bool, _ F: Frame, _ u0: Double, _ u1: Double, _ v0: Double, _ v1: Double, _ d: Double, _ kind: Kind, _ m: Material, _ q: SIMD4<Double> = SREntranceCyberStreet.whole, _ tint: V = SREntranceCyberStreet.gray, _ light: V = SREntranceCyberStreet.dark, _ ao: Double = 1) {
        quad(isSheer, [F.at(u0, v0, d), F.at(u1, v0, d), F.at(u1, v1, d), F.at(u0, v1, d)], Self.neg(F.D), Self.corners(m, q), kind, tint, light, ao)
    }
    private static func corners(_ m: Material, _ q: SIMD4<Double>) -> [T] { [uv(m, q.x, q.y), uv(m, q.z, q.y), uv(m, q.z, q.w), uv(m, q.x, q.w)] }
    private func lamp(_ p: V, _ c: V, _ power: Double, _ along: V?, _ far: Double) { lamps.append(Lamp(p: p, color: c, power: power, along: along, far: far, group: group)) }

    // MARK: 墙、窗、店

    func wall(_ F: Frame, _ u0: Double, _ u1: Double, _ v0: Double, _ v1: Double, _ holes: [Hole], _ m: Material, _ tint: V, _ ao: Double = 1, _ ou: Double = 0) {
        // 顺着街看过去很斜，临街的窗陷得浅一点，灯才看得见
        if F.U.y > 0.5 { for q in holes where q.d < 0.3 { q.d *= 0.4 } }
        func lines(_ all: [Double], _ low: Double, _ high: Double) -> [Double] {
            Set(all.map { (min(high, max(low, $0)) * 1000).rounded() / 1000 }).sorted()
        }
        let us = lines([u0, u1] + holes.flatMap { [$0.u, $0.u + $0.w] }, u0, u1), vs = lines([v0, v1] + holes.flatMap { [$0.v, $0.v + $0.h] }, v0, v1)
        for j in 1..<vs.count {
            var from: Double?
            func flush(_ to: Double) {
                if let a = from { plane(F.at(a, vs[j - 1]), F.U, to - a, Self.up, vs[j] - vs[j - 1], Self.neg(F.D), m, tint, ao, a + ou, vs[j - 1]) }
                from = nil
            }
            for i in 1..<us.count {
                let x = (us[i] + us[i - 1]) / 2, y = (vs[j] + vs[j - 1]) / 2
                if holes.contains(where: { x > $0.u && x < $0.u + $0.w && y > $0.v && y < $0.v + $0.h }) { flush(us[i - 1]) } else if from == nil { from = us[i - 1] }
            }
            flush(u1)
        }
        for q in holes {
            plane(F.at(q.u, q.v), F.D, q.d, Self.up, q.h, F.U, m, tint, ao * 0.7, 0, q.v)
            plane(F.at(q.u + q.w, q.v), F.D, q.d, Self.up, q.h, Self.neg(F.U), m, tint, ao * 0.8, 0, q.v)
            plane(F.at(q.u, q.v + q.h), F.U, q.w, F.D, q.d, V(0, 0, -1), m, tint, ao * 0.5, q.u)
            plane(F.at(q.u, q.v), F.U, q.w, F.D, q.d, Self.up, m, tint, ao, q.u)
        }
    }

    func win(_ F: Frame, _ q: Hole, _ o: Win) {
        let u = q.u, v = q.v, w = q.w, h = q.h, d = q.d, room = Self.part(Int(o.cu))
        for i in 0..<o.n {
            let a = Double(i) / Double(o.n), b = Double(i + 1) / Double(o.n), isMain = o.half == 0 || i == (o.half > 1 ? 1 : 0), on = isMain ? o.lit : o.lit * 0.1
            let x0 = room.x + (room.z - room.x) * a, x1 = room.x + (room.z - room.x) * b
            sheet(false, F, u + w * a, u + w * b, v, v + h, d + 0.02, .glow, .room, SIMD4(x0, room.y, x1, room.w), Self.gray, on > 0 ? Self.mul(o.c, on) : V(0.035, 0.05, 0.065))
        }
        let fb = 0.055, fo = d - 0.035
        for i in 0...o.n {
            let x = min(u + w - fb, max(u, u + w * Double(i) / Double(o.n) - fb / 2))
            box(F, x, x + fb, v, v + h, fo, d, .plaster, o.fm)
        }
        for y in [0, o.t, 1] {
            let a = min(v + h - fb, max(v, v + h * y - fb / 2))
            box(F, u, u + w, a, a + fb, fo + 0.01, d, .plaster, o.fm)
        }
        sheet(true, F, u, u + w, v, v + h, d - 0.02, .glass, .red)
        if !o.bare { box(F, u - 0.08, u + w + 0.08, v - 0.09, v, -0.10, 0.02, o.sm, V(0.55, 0.54, 0.5)) }
        if o.lit > 0.2 { lamp(F.at(u + w / 2, v + h * 0.55, d * 0.6), o.c, o.lit * w * h * (o.half > 0 ? 0.55 : 1), Self.neg(F.D), 7) }
        if o.drip > 0 { sheet(true, F, u - 0.1, u + w + 0.1, v - o.drip, v - 0.08, -0.012, .lace, .spot, Self.part(0)) }
        if o.cage {
            let e = -0.42, steel = V(0.6, 0.6, 0.58)
            sheet(true, F, u - 0.1, u + w + 0.1, v - 0.1, v + h + 0.1, e, .lace, .wire, Self.part(1), steel)
            sheet(true, Frame(o: F.at(u - 0.1, v - 0.1), U: F.D, D: F.U), e, 0, 0, h + 0.2, 0, .lace, .wire, Self.part(1), steel)
            box(F, u - 0.1, u + w + 0.1, v - 0.14, v - 0.09, e, 0, .flat, Self.iron)
        }
        if let shut = o.shut { for x in [u - 0.5, u + w] { box(F, x + 0.02, x + 0.48, v, v + h, -0.06, -0.01, .wood, shut) } }
    }

    /// 灯放在店里头，照亮门洞、台阶和对面。
    func shop(_ F: Frame, _ u: Double, _ w: Double, _ h: Double, _ o: Shop) {
        let v = o.v, isUpper = o.k % 2 == 0, q = SIMD4<Double>(0.004, isUpper ? 0.504 : 0.004, 0.996, isUpper ? 0.996 : 0.496), m: Material = o.k > 1 ? .shopB : .shopA
        if o.open > 0 {
            let L = o.lit, a = V(0.62, 0.58, 0.52), deep = o.d - 0.3
            sheet(false, F, u, u + w, v, v + h, o.d, .glow, m, q, Self.gray, Self.mul(o.c, L))
            plane(F.at(u, v, 0.3), F.D, deep, Self.up, h, F.U, .plaster, a)
            sheet(false, Frame(o: F.at(u + w, v, 0.3), U: F.D, D: F.U), 0, deep, 0, h, 0, .glow, m, SIMD4(0.02, q.y, 0.52, q.w), Self.gray, Self.mul(o.c, L * 0.95))
            plane(F.at(u, v + h, 0.3), F.U, w, F.D, deep, V(0, 0, -1), .plaster, a)
            plane(F.at(u, v, 0.3), F.U, w, F.D, deep, Self.up, .tile, V(0.4, 0.36, 0.32))
            let isHalf = o.open < 1
            lamp(F.at(u + w / 2, v + h * 0.82, o.d * 0.55), o.c, L * 2.6, nil, 3.2)
            lamp(F.at(u + w / 2, v + h * 0.5 * (isHalf ? 0.5 : 1), -0.05), o.c, L * w * (isHalf ? 1.4 : 2.6), Self.neg(F.D), 11)
            let p = F.at(u + w / 2, 0, -0.5)
            signs.append(Sign(p: V(p.x, p.y, isHalf ? 0.7 : 1.4), color: o.c, power: L * (isHalf ? 0.16 : 0.30), isFloor: true))
        }
        if o.open < 1 {
            let b = v + h * o.open
            plane(F.at(u, b, 0.10), F.U, w, Self.up, v + h - b, Self.neg(F.D), .shutter, o.rt)
            if o.open > 0 { box(F, u, u + w, b - 0.06, b, 0.06, 0.13, .flat, Self.black) } else { sheet(true, F, u + w * 0.1, u + w * 0.7, v, v + 1, 0.09, .lace, .spot, Self.part(2)) }
        }
        box(F, u - 0.05, u + w + 0.05, v + h, v + h + 0.30, -0.16, 0.05, .shutter, o.bx)
        if !o.bars.isEmpty {
            for x in o.bars { box(F, u + w * x - 0.03, u + w * x + 0.03, v, v + h, 0.06, 0.13, .flat, Self.black) }
            box(F, u, u + w, v + h * 0.78, v + h * 0.78 + 0.05, 0.06, 0.13, .flat, Self.black)
            sheet(true, F, u, u + w, v, v + h, 0.10, .glass, .red)
        }
        box(F, u - 0.1, u + w + 0.1, 0, v, -0.32, 0.3, .block, V(0.5, 0.5, 0.48))
    }

    // MARK: 零碎

    func cooler(_ F: Frame, _ u: Double, _ v: Double, _ w: Double = 0.82) {
        box(F, u, u + w, v, v + 0.56, -0.40, -0.06, .plaster, V(0.56, 0.56, 0.52))
        sheet(false, F, u, u + w, v, v + 0.56, -0.405, .solid, .part, Self.part(0))
        sheet(false, Frame(o: F.at(u - 0.004, v, -0.40), U: F.D, D: F.U), 0, 0.34, 0, 0.56, 0, .solid, .plaster, SIMD4(0.1, 0.1, 0.3, 0.4), V(0.5, 0.5, 0.47))
        for x in [0.08, w - 0.12] { box(F, u + x, u + x + 0.04, v - 0.06, v, -0.42, 0, .flat, Self.iron) }
        sheet(true, F, u, u + w, v - 1.5, v, -0.012, .lace, .spot, Self.part(3))
    }
    func pipe(_ F: Frame, _ u: Double, _ v0: Double, _ v1: Double, _ k: Double = 0.09, _ t: V = V(0.42, 0.42, 0.40)) {
        box(F, u, u + k, v0, v1, -k - 0.04, -0.03, .plaster, t)
        var v = v0 + 0.9
        while v < v1 { box(F, u - 0.03, u + k + 0.03, v, v + 0.05, -k - 0.06, 0, .flat, Self.iron); v += 2.2 }
    }
    func awning(_ F: Frame, _ u0: Double, _ u1: Double, _ v: Double, _ out: Double, _ c: V, _ drop: Double = 0.45, _ m: Material = .shutter, _ hasLegs: Bool = true) {
        let l = (out * out + drop * drop).squareRoot(), k = drop / l, e = V(-F.D.x * out / l, -F.D.y * out / l, -k)
        plane(F.at(u0, v), F.U, u1 - u0, e, l, V(F.D.x * k, F.D.y * k, -out / l), m, c)
        box(F, u0, u1, v - drop - 0.16, v - drop, -out - 0.02, -out + 0.01, m, c)
        if hasLegs { for u in [u0 + 0.06, u1 - 0.1] { box(F, u, u + 0.03, v - drop - 0.04, v - drop, -out, 0, .flat, Self.iron) } }
    }
    func rail(_ F: Frame, _ u0: Double, _ u1: Double, _ v: Double, _ out: Double, _ h: Double = 0.95, _ t: V = SREntranceCyberStreet.gray) {
        let n = max(1, Int((u1 - u0 + 0.5).rounded(.down))), d = (u1 - u0) / Double(n)
        for i in 0..<n { sheet(true, F, u0 + d * Double(i), u0 + d * Double(i + 1), v, v + h, -out, .lace, .wire, Self.part(0), t) }
        sheet(true, Frame(o: F.at(u0, v), U: F.D, D: F.U), -out, 0, 0, h, 0, .lace, .wire, Self.part(0), t)
    }
    func slab(_ F: Frame, _ u0: Double, _ u1: Double, _ v: Double, _ out: Double, _ m: Material, _ t: V) { box(F, u0, u1, v - 0.16, v, -out, 0, m, t) }
    func laundry(_ F: Frame, _ u: Double, _ v: Double, _ out: Double = 1.5) {
        box(F, u, u + 0.03, v, v + 0.03, -out, 0, .wood, V(0.6, 0.56, 0.5))
        sheet(true, Frame(o: F.at(u, v), U: F.D, D: F.U), -out + 0.1, -0.25, -0.95, 0.04, 0.01, .lace, .wire, Self.part(3), V(0.6, 0.6, 0.6))
    }
    func patch(_ F: Frame, _ u: Double, _ v: Double, _ w: Double, _ h: Double, _ i: Int, _ t: V = SREntranceCyberStreet.gray) { sheet(true, F, u, u + w, v, v + h, -0.011, .lace, .spot, Self.part(i), t) }

    /// 灯泡：一个小罩子，照亮身边的墙，自己是一团光。
    func bulb(_ F: Frame, _ u: Double, _ v: Double, _ out: Double, _ c: V, _ power: Double, far: Double = 5.5, r: Double = 0.55, g: Double = 0.55, isDry: Bool = false) {
        box(F, u - 0.02, u + 0.02, v + 0.12, v + 0.16, -out, 0, .flat, Self.black)
        box(F, u - 0.13, u + 0.13, v + 0.03, v + 0.13, -out - 0.13, -out + 0.13, .flat, Self.black)
        let p = F.at(u, v, -out), y = p.y - 0.02, skin = Self.uv(.flat, 0, 0)
        quad(false, [V(p.x - 0.05, y, p.z - 0.05), V(p.x + 0.05, y, p.z - 0.05), V(p.x + 0.05, y, p.z + 0.05), V(p.x - 0.05, y, p.z + 0.05)], V(0, -1, 0), [skin, skin, skin, skin], .glow, Self.gray, Self.mul(Self.add(c, V(1, 1, 1), 0.5), 1.3), 1)
        lamp(p, c, power, nil, far)
        puffs.append(Puff(p: V(p.x, p.y - 0.1, p.z), radius: r, color: c, power: g))
        if !isDry { signs.append(Sign(p: p, color: c, power: 0.22 * power, isFloor: true)) }
    }
    private func board(_ isSheer: Bool, _ x: Double, _ y: Double, _ v: Double, _ w: Double, _ m: Material, _ i: Int, _ kind: Kind, _ light: V) {
        quad(isSheer, [V(x, y, v), V(x + w, y, v), V(x + w, y, v + w), V(x, y, v + w)], V(0, -1, 0), Self.corners(m, Self.part(i)), kind, Self.gray, light, 1)
    }
    /// 横着伸出来、朝着来的人的霓虹。0 碗，1 伞。
    func sign(_ F: Frame, _ u: Double, _ v: Double, _ w: Double, _ i: Int, _ c: V, _ gap: Double) {
        let p = F.at(u, v + w / 2, -gap - w / 2)
        box(F, u, u + 0.04, v + w * 0.92, v + w * 0.92 + 0.05, -gap - w, 0, .flat, Self.iron)
        box(F, u, u + 0.04, v + w * 0.06, v + w * 0.06 + 0.05, -gap - w * 0.6, 0, .flat, Self.iron)
        board(true, p.x - w / 2, p.y - 0.03, v, w, .neon, i, .neon, c)
        lamp(p, c, 1.1, nil, 5)
        signs.append(Sign(p: p, color: c, power: 0.36, isFloor: false))
    }
    func lightbox(_ F: Frame, _ u: Double, _ v: Double, _ w: Double, _ i: Int, _ c: V, _ k: Double) {
        let p = F.at(u, v, -0.12 - w), x = min(p.x, F.at(u, v, -0.12).x)
        box(F, u, u + 0.16, v, v + w, -0.12 - w, -0.12, .flat, Self.iron)
        box(F, u + 0.05, u + 0.1, v + w * 0.7, v + w * 0.7 + 0.05, -0.12, 0, .flat, Self.iron)
        board(false, x, p.y - 0.02, v, w, .part, i, .glow, Self.mul(c, k))
        lamp(V(p.x, p.y - 0.1, v + w / 2), c, 0.35, V(0, -1, 0), 4)
    }

    // MARK: 灯光

    private func bake() {
        let one = Self.stride, face = one * 6
        // 透的从远到近画；尽头三栋的最远
        var order: [(far: Float, at: Int)] = []
        for i in Swift.stride(from: 0, to: sheer.count, by: face) {
            let y = sheer[i + 1], far = sheer[i + 6] > 1.5 ? 99 + y : (y + sheer[i + 16] + sheer[i + 31]) / 3
            order.append((far, i))
        }
        order.sort { $0.far != $1.far ? $0.far > $1.far : $0.at < $1.at }
        vertices = solid
        vertices.reserveCapacity(solid.count + sheer.count)
        for q in order { vertices.append(contentsOf: sheer[q.at..<(q.at + face)]) }
        solid = []; sheer = []
        let lamps = lamps
        vertices.withUnsafeMutableBufferPointer { v in
            for i in Swift.stride(from: 0, to: v.count, by: one) where v[i + 9] == 0 || v[i + 9] == 3 {
                let isLace = v[i + 9] == 3, g = Int(v[i + 6]), px = Double(v[i]), py = Double(v[i + 1]), pz = Double(v[i + 2]), nx = Double(v[i + 3]), ny = Double(v[i + 4]), nz = Double(v[i + 5])
                var r = 0.0, s = 0.0, b = 0.0
                for l in lamps where (g < 2 && l.group < 2) || l.group == g {
                    let x = l.p.x - px, y = l.p.y - py, z = l.p.z - pz, d2 = x * x + y * y + z * z
                    if d2 > l.far * l.far { continue }
                    let d = d2.squareRoot() + 1e-4, facing = (x * nx + y * ny + z * nz) / d
                    var k = isLace ? 0.3 + 0.5 * abs(facing) : max(0, facing * 0.92 + 0.08)
                    if let a = l.along { let toward = -(x * a.x + y * a.y + z * a.z) / d; k *= max(0, toward * 0.9 + 0.1) }
                    k *= l.power / (d2 + 0.22) * (1 - d / l.far)
                    r += l.color.x * k; s += l.color.y * k; b += l.color.z * k
                }
                let q = 1.9 / (1 + max(r, max(s, b)) * 0.5)
                v[i + 11] = Float(r * q); v[i + 12] = Float(s * q); v[i + 13] = Float(b * q)
            }
        }
        // 地上只映最亮的十处
        signs = Array(signs.enumerated().sorted { $0.element.power != $1.element.power ? $0.element.power > $1.element.power : $0.offset < $1.offset }.map(\.element).prefix(10))
    }
}

import Foundation

/// 画上去的一笔。坐标按 390 宽的画面算，外面按屏宽放大。
struct SRFeelMark: Equatable, Sendable {
    enum Shape: Equatable, Sendable { case dot(SRFeelPoint, radius: Double), square(SRFeelPoint, side: Double), fill([SRFeelPoint]), stroke([SRFeelPoint], width: Double) }
    /// tint 是心或星自己的颜色，ink 是正文色，back 是纸的背面（心和星的背面都是同一种暗红），tube 是没亮的灯管。
    enum Paint: String, Sendable { case tint, ink, back, tube, white, spark }
    var shape: Shape, paint: Paint, alpha: Double, glow = 0.0
}

/// 网页的 ease-out，cubic-bezier(0, 0, .58, 1)。
enum SRFeelEase {
    static func out(_ t: Double) -> Double {
        if !(t > 0) { return 0 }
        if t >= 1 { return 1 }
        var a = 0.0, b = 1.0
        for _ in 0..<30 { let s = (a + b) / 2; if 1.74 * s * s * (1 - s) + s * s * s < t { a = s } else { b = s } }
        let s = (a + b) / 2
        return 3 * s * s * (1 - s) + s * s * s
    }
}

/// 掉一颗、只剩一颗、得到一颗、掷出 20。四套主题是四种材料，得到就是失去倒着放。
struct SRFeelScene: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case lose(from: Int, to: Int), gain(DGStat, from: Int, to: Int), critical(at: SRFeelPoint) }
    static let center = SRFeelPoint(x: 230, y: 142), big = 5.0, small = 0.71
    /// 掉之前等那一排站好；飞过去；碎。
    static let wait = 0.33, fly = 0.26, land = 0.28, nova = 0.9

    let kind: Kind, look: DGLook, reduced: Bool
    /// 顶上那一排里，变的那一颗在哪。
    let slot: SRFeelPoint
    /// 东西从哪里拼出来；不给就在中间。
    let origin: SRFeelPoint

    init(kind: Kind, look: DGLook, slot: SRFeelPoint, origin: SRFeelPoint? = nil, reduced: Bool = false) {
        self.kind = kind; self.look = look; self.slot = slot; self.origin = origin ?? Self.center; self.reduced = reduced
    }

    static func breaking(_ look: DGLook) -> Double { switch look { case .stardust: 1.15; case .paper, .survival: 1.5; case .cyber: 1.4 } }
    /// 满了还得：不假装加了，只跳一下。
    var isFull: Bool { if case .gain(_, let a, let b) = kind { a >= b } else { false } }
    var duration: Double {
        if reduced || isFull { return 0 }
        switch kind {
        case .lose: return Self.wait + Self.fly + Self.breaking(look)
        case .gain: return Self.breaking(look) * 0.62 + Self.land
        case .critical: return Self.nova
        }
    }
    /// 什么时候开始碎：先等那一排站好，再飞到中间。没有这一段的是 nil。
    var breaksAt: Double? { if case .lose = kind, !reduced { return Self.wait + Self.fly }; return nil }
    /// 那一排里的那颗什么时候变：掉是飞起来那一刻空掉，得是落进去那一刻填上。
    var slotChangesAt: Double { if case .lose = kind, !reduced { return Self.wait }; return duration }

    func marks(at t: Double) -> [SRFeelMark] {
        guard t >= 0, t < duration else { return [] }
        switch kind {
        case .lose:
            if t < Self.wait { return [] }
            if t < Self.wait + Self.fly { let u = Self.easeOut((t - Self.wait) / Self.fly); return [whole(.hp, Self.mix(slot, Self.center, u), Self.small + (Self.big - Self.small) * u)] }
            return Self.material(look, .hp, t: (t - Self.wait - Self.fly) / Self.breaking(look), at: Self.center)
        case .gain(let stat, _, _):
            let made = Self.breaking(look) * 0.62
            if t < made { return Self.material(look, stat, t: 1 - Self.easeInOut(t / made), at: origin) }
            let u = Self.easeInOut((t - made) / Self.land)
            return [whole(stat, Self.mix(origin, slot, u), Self.big + (Self.small - Self.big) * u)]
        case .critical(let at): return Self.nova(look, t: t / Self.nova, at: at)
        }
    }

    private func whole(_ stat: DGStat, _ at: SRFeelPoint, _ scale: Double) -> SRFeelMark {
        SRFeelMark(shape: .fill(SRFeelShape.make(stat).line.map { SRFeelPoint(x: at.x + $0.x * scale, y: at.y + $0.y * scale) }), paint: .tint, alpha: 1)
    }

    // MARK: 四种材料。t 是 0 时完整，1 时没了。

    static func material(_ look: DGLook, _ stat: DGStat, t: Double, at o: SRFeelPoint) -> [SRFeelMark] {
        let t = min(1, max(0, t)), s = big, shape = SRFeelShape.make(stat)
        func place(_ q: SRFeelPoint) -> SRFeelPoint { SRFeelPoint(x: o.x + q.x * s, y: o.y + q.y * s) }
        switch look {
        case .stardust:   // 一把尘：先往里一缩，再散开
            let held = t < 0.14, u = min(1, max(0, (t - 0.14) / 0.86)), e = easeOut(u)
            return shape.grains.map { g in
                let n = held ? 1 - 0.45 * easeInOut(t / 0.14) : 0.55 + e * 0.2, a = g.angle + e * 1.4
                let p = SRFeelPoint(x: o.x + g.x * s * n + cos(a) * g.speed * e, y: o.y + g.y * s * n + sin(a) * g.speed * e * 0.9 + 60 * u * u)
                return SRFeelMark(shape: .dot(p, radius: g.radius * (held ? 1.35 : 1.25 - 0.6 * u)), paint: g.radius > 1.7 ? .ink : .tint, alpha: (1 - u * u) * (0.65 + 0.35 * sin(g.phase + t * 22)))
            }
        case .paper:   // 剪开的一张：两半翻着往下掉
            let u = min(1, max(0, (t - 0.16) / 0.84)), gap = min(1, t / 0.16)
            let cut = [(0.0, -4.0), (0, -2), (1.2, 6), (-1.1, 9.2), (1.4, 12.6), (-1, 16), (0.6, 26), (0.6, 30)]
            func edge(_ y: Double) -> Double { for i in 1..<cut.count where y <= cut[i].1 { let a = cut[i - 1], b = cut[i]; return a.0 + (b.0 - a.0) * (y - a.1) / (b.1 - a.1) }; return 0.6 }
            return [-1.0, 1].map { d in
                let x = o.x + d * (4.5 * gap + 74 * u) + sin(u * 6 + d) * 22 * u, y = o.y + 560 * u * u + (d > 0 ? 70 * u : 0), flip = cos(u * (d > 0 ? 6 : 4.8))
                let wide = (flip < 0 ? -1 : 1) * max(0.12, abs(flip)), turn = d * (0.1 * gap + 0.9 * u), c = cos(turn), n = sin(turn)
                // 另一半的点都贴到剪开的那条线上，剩下的正好是这一半。
                let half = shape.line.map { q -> SRFeelPoint in
                    let e = edge(q.y + shape.middle), px = (d < 0 ? min(q.x, e) : max(q.x, e)) * s * wide, py = q.y * s
                    return SRFeelPoint(x: x + px * c - py * n, y: y + px * n + py * c)
                }
                return SRFeelMark(shape: .fill(half), paint: flip < 0 ? .back : .tint, alpha: 1)
            }
        case .survival:   // 一条心跳线：轮廓拉直，跳一下，平了
            let u = easeInOut(min(1, t / 0.5)), flat = min(1, max(0, (t - 0.5) / 0.22)), last = Double(shape.line.count - 1)
            func beat(_ v: Double) -> Double { let q = (v - 0.5) * 14; return abs(q) > 1.6 ? 0 : (q < -0.5 ? -0.25 * (q + 1.6) : q < 0.2 ? 1.7 * (q + 0.5) - 0.28 : 1 - 1.4 * (q - 0.2)) * -46 }
            let line = shape.line.enumerated().map { i, q -> SRFeelPoint in
                let v = Double(i) / last, p = place(q)
                return SRFeelPoint(x: p.x * (1 - u) + 390 * v * u, y: p.y * (1 - u) + (o.y + beat(v) * (1 - flat)) * u)
            }
            var out = [SRFeelMark(shape: .stroke(line, width: 4 - 1.6 * u), paint: .tint, alpha: 1 - min(1, max(0, (t - 0.8) / 0.2)))]
            if u < 0.3 { out.append(SRFeelMark(shape: .fill(shape.line.map(place)), paint: .tint, alpha: 1 - u / 0.3)) }
            return out
        case .cyber:   // 一根灯管：闪几下灭了，断成三截掉下去
            let flicker = [1, 0.15, 1, 1, 0.08, 0.7, 0.1, 1, 0], on = t < 0.4 ? flicker[min(8, Int(t / 0.4 * 9))] : 0, u = min(1, max(0, (t - 0.4) / 0.6))
            var out: [SRFeelMark] = []
            for (j, g) in [(0, 41), (40, 82), (81, 120)].enumerated() {
                let m = shape.line[Int((Double(g.0 + g.1) / 2).rounded())], d = Double(j - 1), turn = (d == 0 ? 0.6 : d) * 2.6 * u, c = cos(turn), n = sin(turn)
                let at = SRFeelPoint(x: o.x + m.x * s + d * 46 * u, y: o.y + m.y * s + 640 * u * u - (1 - abs(d)) * 34 * u)
                let piece = shape.line[g.0...g.1].map { q -> SRFeelPoint in let x = (q.x - m.x) * s, y = (q.y - m.y) * s; return SRFeelPoint(x: at.x + x * c - y * n, y: at.y + x * n + y * c) }
                out.append(SRFeelMark(shape: .stroke(piece, width: 6), paint: .tube, alpha: 1 - min(1, max(0, (u - 0.75) / 0.25))))
                if on > 0 { out.append(SRFeelMark(shape: .stroke(piece, width: 6), paint: .tint, alpha: on, glow: 26)); out.append(SRFeelMark(shape: .stroke(piece, width: 2.2), paint: .white, alpha: on)) }
            }
            if u > 0, u < 0.5 { for i in 0..<16 {
                let a = Double(i) * 2.4, v = 60 + Double(i * 11 % 90)
                out.append(SRFeelMark(shape: .square(SRFeelPoint(x: o.x + cos(a) * v * u * 2 + 1.2, y: o.y + sin(a) * v * u * 2 + 260 * u * u + 1.2), side: 2.4), paint: i % 3 == 0 ? .white : .spark, alpha: 1 - u * 2))
            } }
            return out
        }
    }

    /// 掷出 20：二十道光，一面一道。
    private static func nova(_ look: DGLook, t: Double, at o: SRFeelPoint) -> [SRFeelMark] {
        let e = easeOut(t), near = 70 + 250 * e * e, far = 70 + 330 * e
        return (0..<20).flatMap { i -> [SRFeelMark] in
            let a = Double(i) / 20 * 2 * .pi - .pi / 2
            func at(_ r: Double) -> SRFeelPoint { SRFeelPoint(x: o.x + cos(a) * r, y: o.y + sin(a) * r) }
            if look == .stardust { return (0..<5).map { j in SRFeelMark(shape: .dot(at(near + (far - near) * Double(j) / 4), radius: 2.6 - Double(j) * 0.4), paint: .tint, alpha: 1 - t * t) } }
            return [SRFeelMark(shape: .stroke([at(near), at(far)], width: look == .paper ? 7 : 3), paint: .tint, alpha: 1 - t * t, glow: look == .cyber ? 14 : 0)]
        }
    }

    static func easeOut(_ t: Double) -> Double { 1 - pow(1 - t, 3) }
    static func easeInOut(_ t: Double) -> Double { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }
    private static func mix(_ a: SRFeelPoint, _ b: SRFeelPoint, _ t: Double) -> SRFeelPoint { SRFeelPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
}

/// 顶上那一排：只在变的那一刻出来。只剩一颗心时留着一直跳，直到这道题做完。
struct SRFeelStrip: Equatable, Sendable {
    private(set) var stat = DGStat.hp
    /// 现在画几颗满的。
    private(set) var filled = 0
    private(set) var isLast = false
    /// 变的是第几颗。
    private(set) var slot = 0
    private var after = 0, changesAt = 0.0, leavesAt: Double?, isOn = false, shownAt = 0.0, poppedAt: Double?
    static let fade = 0.32, enter = 0.2, pop = 0.34

    var spoken: String { (stat == .hp ? isGain ? "生命 " : "生命还剩 " : stat == .luck ? "幸运 " : "体力 ") + String(after) }
    private var isGain = false

    mutating func show(_ scene: SRFeelScene, now: Double) {
        let hold: Double
        switch scene.kind {
        case .lose(let a, let b): stat = .hp; filled = a; after = b; slot = max(0, a - 1); isGain = false; hold = 0.9
        case .gain(let s, let a, let b): stat = s; filled = a; after = b; slot = max(0, b - 1); isGain = true; hold = 1.5
        case .critical: return
        }
        isOn = true; isLast = false
        shownAt = scene.reduced ? -.infinity : now
        poppedAt = isGain && !scene.reduced ? now + scene.slotChangesAt : nil
        changesAt = now + scene.slotChangesAt
        leavesAt = stat == .hp && after == 1 ? nil : now + scene.duration + hold
    }
    /// 这道题做完了。
    mutating func finished(now: Double) { if isOn, leavesAt == nil { leavesAt = now + 0.2; isLast = false } }
    mutating func close() { self = SRFeelStrip() }

    /// 刚出来的 0.2 秒：从上面 10 个点落下来，一边变浓。1 是站好了。
    func entrance(now: Double) -> Double { SRFeelEase.out((now - shownAt) / Self.enter) }
    /// 落进那一格的时候蹦一下：1.7 倍，缩到 0.9，再回来。
    func popScale(now: Double) -> Double {
        guard let poppedAt, now >= poppedAt, now < poppedAt + Self.pop else { return 1 }
        let t = SRFeelEase.out((now - poppedAt) / Self.pop)
        return t < 0.6 ? 1.7 - 0.8 * t / 0.6 : 0.9 + 0.1 * (t - 0.6) / 0.4
    }

    /// 现在多浓；0 就不用画。
    mutating func opacity(now: Double) -> Double {
        guard isOn else { return 0 }
        if now >= changesAt, filled != after { filled = after }
        isLast = leavesAt == nil && now >= changesAt
        guard let leavesAt, now > leavesAt else { return 1 }
        let k = 1 - (now - leavesAt) / Self.fade
        if k <= 0 { isOn = false; return 0 }
        return k
    }
}

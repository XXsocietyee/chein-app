import Foundation

/// 洞怎么弯光。史瓦西黑洞：u″ = 1.5u² − u，u 是洞半径除以离洞多远。
/// 每一格先算 256 条光线排成一张表，画的时候一个像素只查一次。
struct SREntranceStardustRays {
    static let width = 256, height = 64
    /// 洞在眼里从正中到边的角；天从正后方到洞边的角。
    let hole: Double, sky: Double
    /// 每条光线最后绕了多少角、在眼里离正后方多少角。
    private(set) var ends = [Double](repeating: 0, count: SREntranceStardustRays.width), backs = [Double](repeating: 0, count: SREntranceStardustRays.width)
    /// 横着是视线（越靠近洞边越密），竖着是绕过的角 0…2π。x 是和直线差多少，y 是天弯了多少。
    private(set) var table: [SIMD2<Float>] = []

    init(distance: Double, table wantsTable: Bool) {
        let edge = asin(min(1, 2.598076 * (1 - 1 / distance).squareRoot() / distance)), isFar = distance > 1.5
        hole = isFar ? edge : Double.pi - edge
        sky = isFar ? Double.pi - edge : edge
        let w = Self.width, h = Self.height, start = 1 / distance, dip = (1 - start).squareRoot(), step = Double.pi / Double(h - 1)
        if wantsTable { table = Array(repeating: .zero, count: w * h) }
        for i in 0..<w {
            let t = (Double(i) + 0.5) / Double(w) * 2 - 1, isIn = t < 0, cube = t * t * t
            let angle = isIn ? hole * (1 + cube) : sky * (1 - cube), sine = sin(angle), slope = (isIn ? cos(angle) : -cos(angle)) / max(sine, 1e-9)
            var u = start, v = start * dip * slope, end = 0.0, isDead = false
            for j in 0..<h {
                let turned = Double(j) * 2 * step
                if wantsTable {
                    let straight = start * (cos(turned) + sin(turned) * slope * dip), at = isDead ? 1.5 : end > 0 ? -0.2 : u
                    table[j * w + i].x = Float(min(9, max(-9, at - straight)))
                }
                for k in 0..<2 where !isDead && end == 0 {
                    v += (1.5 * u * u - u) * step / 2
                    let before = u
                    u += v * step
                    v += (1.5 * u * u - u) * step / 2
                    if u > 1.2 { isDead = true } else if u < 0 { end = turned + (Double(k) + before / (before - u)) * step }
                }
            }
            if end == 0 { end = isDead || isIn ? 12 : 9 }
            ends[i] = end
            backs[i] = isIn ? Double.pi - angle : angle
            if wantsTable { for j in 0..<h { table[j * w + i].y = Float(min(9, max(0, end - backs[i]))) } }
        }
    }

    /// 反过来查：天上离正后方这么多角的一颗星，在眼里离正后方多少。
    func seen(_ angle: Double) -> Double {
        var a = Self.width / 2, b = Self.width - 1
        if angle >= ends[a] { return backs[a] }
        if angle <= ends[b] { return backs[b] * angle / max(ends[b], 1e-9) }
        while b - a > 1 { let m = (a + b) / 2; if ends[m] > angle { a = m } else { b = m } }
        return SREntranceStardustPath.mix(backs[a], backs[b], (ends[a] - angle) / (ends[a] - ends[b] + 1e-12))
    }
}

/// 和网页同一个随机数，星和丝才在同样的地方。
struct SREntranceStardustDice {
    var seed: UInt32
    mutating func next() -> Double {
        seed = seed &+ 0x6D2B79F5
        var t = (seed ^ seed >> 15) &* (1 | seed)
        t = (t &+ (t ^ t >> 7) &* (61 | t)) ^ t
        return Double(t ^ t >> 14) / 4294967296
    }
}

/// 光盘的颜色和丝。
enum SREntranceStardustInk {
    /// 没有封面时用的银白，也是光盘里圈的颜色。
    static let silver = SIMD3(0.80, 0.86, 0.96)
    static let coverSide = 256, ringWidth = 1024, ringHeight = 128

    /// 封面绕成一圈：角度照旧，从中间到边铺成从里到外；太暗的提起来，颜色还是它的颜色。
    /// cover 是 256 见方的 RGBA，左上角在先；整张透明就当没有封面。
    static func ring(cover: [UInt8]) -> (pixels: [UInt8], tone: SIMD3<Double>) {
        let side = Double(coverSide), isBare = !stride(from: 3, to: cover.count, by: 4).contains { cover[$0] > 0 }
        var out = [UInt8](repeating: 255, count: ringWidth * ringHeight * 4), tone = SIMD3<Double>.zero, weight = 0.0
        for j in 0..<ringHeight {
            let reach = (0.16 + 0.80 * Double(j) / Double(ringHeight)) * side / 2
            for i in 0..<ringWidth {
                let turn = Double(i) / Double(ringWidth) * 6.28319
                let x = Int((side / 2 + cos(turn) * reach).rounded()), y = Int((side / 2 - sin(turn) * reach).rounded()), p = (y * coverSide + x) * 4
                var c = isBare ? silver : SIMD3(Double(cover[p]), Double(cover[p + 1]), Double(cover[p + 2])) / 255
                let grey = SIMD3(repeating: c.x * 0.3 + c.y * 0.59 + c.z * 0.11)
                c = (grey + (c - grey) * 1.45).clamped(lowerBound: .zero, upperBound: SIMD3(repeating: 2))
                let top = max(c.max(), 0.04)
                c *= pow(top, 0.55) / top
                tone += c * top
                weight += top
                let o = (j * ringWidth + i) * 4
                for k in 0..<3 { out[o + k] = UInt8(min(255, c[k] * c[k] * 255)) }
            }
        }
        return (out, tone / weight)
    }

    static let threadWidth = 1024, threadHeight = 128
    /// 丝的图，一格两个数：横着是离洞远近，一格一根；竖着转一整圈，每根慢慢亮慢慢暗。四边接得上。
    static func threads() -> [UInt8] {
        let w = threadWidth, h = threadHeight, knots = 9
        var dice = SREntranceStardustDice(seed: 41)
        func layer(_ gap: Double, _ light: Double) -> [Double] {
            var out = [Double](repeating: 0, count: w * h)
            for i in 0..<Int((Double(w) / gap).rounded()) {
                let middle = (Double(i) + dice.next()) * gap, half = gap * (0.16 + dice.next() * 0.3), level = 0.25 + 0.75 * pow(dice.next(), 1.6)
                let knot = (0..<knots).map { _ in max(0, dice.next() * 1.5 - 0.4) }
                let cells = Int((middle - 3 * half).rounded(.down))...Int((middle + 3 * half).rounded(.down))
                let shape = cells.map { exp(-pow((Double($0) - middle) / half, 2)) * light * level }
                for y in 0..<h {
                    let u = Double(y) / Double(h) * Double(knots), k = Int(u), e = SREntranceStardustPath.mix(knot[k], knot[(k + 1) % knots], SREntranceStardustPath.smooth(0, 1, u - Double(k)))
                    for (n, x) in cells.enumerated() { out[y * w + (x + w) % w] += e * shape[n] }
                }
            }
            return out
        }
        let fine = layer(5, 0.75), middle = layer(13, 0.55), broad = layer(60, 0.5)
        var out = [UInt8](repeating: 0, count: w * h * 2)
        for i in 0..<w * h {
            out[i * 2] = UInt8(min(1, fine[i] * (0.45 + broad[i]) + middle[i] * 0.8 + 0.04) * 255)
            out[i * 2 + 1] = UInt8(min(1, broad[i] + 0.2) * 255)
        }
        return out
    }
}

/// 一条拖尾：从上一刻的位置拖到这一刻。排法和着色器里的 Dash 一样。
struct SREntranceStardustDash {
    var ends: SIMD4<Float>, color: SIMD4<Float>, half: SIMD4<Float>
}

/// 星和碎光。
struct SREntranceStardustSky {
    /// 迎面来的星（位置、大小），天上的星（方向、大小、冷暖），盘面上方的碎光（离洞多远、哪个角、多高、大小、冷暖）。
    private var ahead: [SIMD4<Double>] = [], far: [(at: SIMD3<Double>, size: Double, warm: Double)] = [], bits: [(reach: Double, turn: Double, up: Double, size: Double, warm: Double)] = []
    static let most = 1400
    /// 拖尾拖多久的路，毫秒。
    private static let trail = 26.0
    private static let warm = SIMD3(1, 0.92, 0.84), cold = SIMD3(0.84, 0.91, 1)

    init() {
        var dice = SREntranceStardustDice(seed: 77)
        for _ in 0..<760 { ahead.append(SIMD4((dice.next() * 2 - 1) * 700, dice.next() * 1700 - 850, dice.next() * 1400, dice.next())) }
        for _ in 0..<900 {
            let z = dice.next() * 2 - 1, a = dice.next() * 2 * .pi, size = pow(dice.next(), 5), flat = (1 - z * z).squareRoot()
            far.append((SIMD3(flat * cos(a), flat * sin(a), z), size, dice.next()))
        }
        for _ in 0..<420 { bits.append((2.8 + 15 * pow(dice.next(), 1.3), dice.next() * 2 * .pi, (dice.next() - 0.35) * 1.5, dice.next(), dice.next())) }
    }

    /// 某一刻从镜头看出去：洞那边的一个方向落在屏幕哪儿。
    private struct Eye {
        let shot: SREntranceStardustShot, rays: SREntranceStardustRays, axes: [SIMD3<Double>], focal: Double, middle: CGPoint, lean: (sin: Double, cos: Double), orbit: Double

        init(_ ms: Double, _ ticket: CGPoint, _ size: CGSize, rays: SREntranceStardustRays? = nil) {
            shot = SREntranceStardustPath.shot(at: ms)
            self.rays = rays ?? SREntranceStardustRays(distance: shot.distance, table: false)
            axes = shot.axes
            focal = SREntranceStardustPath.lens(at: ms, ticket: ticket, in: size)
            middle = SREntranceStardustPath.hole(at: ms, ticket: ticket, in: size)
            lean = (sin(shot.tilt * .pi / 180), cos(shot.tilt * .pi / 180))
            orbit = shot.orbit * .pi / 180
        }

        func put(_ way: SIMD3<Double>) -> SIMD2<Double>? {
            let z = (axes[2] * way).sum()
            return z > -0.05 ? nil : SIMD2(Double(middle.x) + focal * (axes[0] * way).sum() / -z, Double(middle.y) - focal * (axes[1] * way).sum() / -z)
        }
        private func laid(_ x: Double, _ y: Double, _ z: Double) -> SIMD3<Double> { SIMD3(x, y * lean.cos + z * lean.sin, -y * lean.sin + z * lean.cos) }

        /// 远处的星绕着洞滑，越靠近洞边越淡。
        func star(_ at: SIMD3<Double>) -> (at: SIMD2<Double>, light: Double)? {
            let c = cos(orbit), s = sin(orbit), p = laid(at.x * c + at.y * s, at.y * c - at.x * s, at.z), flat = max(1e-6, hypot(p.x, p.y))
            let back = rays.seen(atan2(flat, p.z)), k = sin(back) / flat
            return put(SIMD3(p.x * k, p.y * k, cos(back))).map { ($0, SREntranceStardustPath.smooth(0, 0.16, 1 - back / rays.sky)) }
        }

        /// 碎光浮在盘面上，跟着盘转。
        func bit(_ reach: Double, _ turn: Double, _ up: Double) -> SIMD3<Double> {
            let a = turn - orbit - shot.spin * pow(3 / reach, 1.5)
            return laid(reach * cos(a), reach * sin(a), up) - SIMD3(0, 0, shot.distance)
        }
    }

    private struct Trails {
        let size: CGSize
        var all: [SREntranceStardustDash] = []
        mutating func add(_ a: SIMD2<Double>?, _ b: SIMD2<Double>?, half: Double, light: Double, color: SIMD3<Double>) {
            guard let a, let b, all.count < SREntranceStardustSky.most else { return }
            let long = hypot(a.x - b.x, a.y - b.y), w = Double(size.width) + 20, h = Double(size.height) + 20
            guard long <= 420, max(a.x, b.x) >= -20, min(a.x, b.x) <= w, max(a.y, b.y) >= -20, min(a.y, b.y) <= h else { return }
            let alpha = light * pow(half * 2 / (half * 2 + long), 0.55)
            all.append(SREntranceStardustDash(ends: SIMD4(Float(a.x), Float(a.y), Float(b.x), Float(b.y)), color: SIMD4(Float(color.x), Float(color.y), Float(color.z), Float(alpha)), half: SIMD4(Float(half), 0, 0, 0)))
        }
    }

    /// 掉进洞里那一段。
    func around(_ ms: Double, rays: SREntranceStardustRays, tone: SIMD3<Double>, ticket: CGPoint, in size: CGSize) -> [SREntranceStardustDash] {
        let smooth = SREntranceStardustPath.smooth, glow = SREntranceStardustPath.glow(at: ms), show = smooth(1300, 2100, ms) * glow, near = smooth(1700, 2400, ms) * glow
        guard show > 0 else { return [] }
        let now = Eye(ms, ticket, size, rays: rays), before = Eye(ms - Self.trail, ticket, size)
        var trails = Trails(size: size)
        // 往下掉的人看天，越靠近洞边越亮。
        let bright = min(2.4, pow(1 - 1 / now.shot.distance, -0.45)) * show, thin = min(1, max(0.22, rays.sky * 2.2))
        for s in far {
            guard let a = now.star(s.at) else { continue }
            trails.add(a.at, before.star(s.at)?.at, half: (0.55 + s.size * 1.5) * thin, light: bright * (0.6 + 1.2 * s.size.squareRoot()) * a.light, color: s.warm < 0.3 ? SIMD3(1, 0.93, 0.86) : Self.cold)
        }
        if near > 0 {
            for b in bits {
                let p = now.bit(b.reach, b.turn, b.up), away = (p * p).sum().squareRoot(), q = before.bit(b.reach, b.turn, b.up)
                // 被洞挡住的不画。
                if Double.pi - atan2(hypot(p.x, p.y), p.z) < rays.hole * 1.25, away > min(3.2, now.shot.distance - 1.6) { continue }
                trails.add(now.put(p / away), before.put(q / (q * q).sum().squareRoot()), half: min(2.6, max(0.5, 3.2 / away)) * (0.5 + b.size),
                           light: near * (0.25 + 0.6 * b.size) * min(1, max(0.15, 5 / away)), color: b.warm < 0.45 ? tone * 0.8 + 0.35 : SIMD3(0.86, 0.92, 1))
            }
        }
        return trails.all
    }

    /// 迎着阿蓬掉那一段：星从灯那儿散开，掉得快就拖尾巴，收住了就是点。
    func rush(_ ms: Double, in size: CGSize) -> [SREntranceStardustDash] {
        let smooth = SREntranceStardustPath.smooth, path = SREntranceStardustPath.self, now = path.drop(at: ms, in: size), before = path.drop(at: max(path.hand, ms - Self.trail), in: size)
        let ground = smooth(4300, 4800, now.tempo), light = path.glow(at: ms) * (1 - smooth(4950, 5400, now.tempo)), moved = before.ahead - now.ahead
        guard light > 0 else { return [] }
        let focal = DGCamera(width: Double(size.width), height: Double(size.height)).focal, middle = Double(size.width) / 2
        func at(_ s: SIMD4<Double>, _ drop: SREntranceStardustDrop, _ z: Double) -> SIMD2<Double> { SIMD2(middle + focal * s.x / z, drop.horizon + focal * (drop.eye * ground - s.y) / z) }
        var trails = Trails(size: size)
        for s in ahead where s.y >= 0 || ground <= 0.98 {
            let z = (s.z + now.ahead).truncatingRemainder(dividingBy: 1400) + 6
            guard z >= 6.5, z <= 1395 else { continue }
            let level = (0.35 + 0.65 * s.w) * smooth(6, 60, z) * (1 - smooth(900, 1400, z)) * (s.y < 0 ? 1 - ground : 1)
            trails.add(at(s, now, z), at(s, before, min(z + moved, z * 3)), half: (0.6 + s.w * s.w * s.w * 1.5) * (1 + 30 / (z + 30)),
                       light: light * level * path.mix(1, 3.6, smooth(3, 40, moved)), color: (s.w * 7.3).truncatingRemainder(dividingBy: 1) < 0.4 ? Self.warm : Self.cold)
        }
        return trails.all
    }
}

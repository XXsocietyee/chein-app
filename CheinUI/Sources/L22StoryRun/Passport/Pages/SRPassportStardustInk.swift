import CoreGraphics
import Foundation

/// 星尘的三块版怎么画，画好以后怎么变成纸。
enum SRPassportStardustInk {
    private typealias Kit = SRPassportPaperKit
    typealias Tone = SIMD3<Double>

    private static func red(_ a: Double) -> CGColor { Kit.rgb(255, 0, 0, a) }
    private static func green(_ a: Double) -> CGColor { Kit.rgb(0, 255, 0, a) }
    private static func blue(_ a: Double) -> CGColor { Kit.rgb(0, 0, 255, a) }
    /// 最细的线不到一个像素就糊了，至少 0.8 个。
    static func hair(_ w: Double, _ scale: Double) -> Double { max(0.8 / scale, w) }

    // MARK: 底纹

    /// 两组椭圆轨道，各绕各的一颗星，一交就成了细网。上面那面淡一些。
    static func orbits(_ c: CGContext, _ W: Double, _ H: Double, _ scale: Double) {
        let fields: [(x: Double, y: Double, from: Double, turn: Double, e: Double, o: Double)] = [(0.20, 0.28, -0.42, 0.34, 0.60, 0.25), (0.86, -0.52, 0.52, -0.30, 0.66, 0.165)]
        c.setLineWidth(hair(0.3, scale))
        for (top, k) in [(-H, 0.4), (0, 0.72)] {
            Kit.keep(c) {
                c.clip(to: CGRect(x: 0, y: top, width: W, height: H))
                for isMica in [false, true] { for f in fields { for i in 5..<96 {
                    let a = W * Double(i) * 0.0178, t = f.from + f.turn * Double(i) / 96, b = a * (1 - f.e * f.e).squareRoot(), far = a * f.e * 0.42
                    let weight = f.o * (0.62 + 0.38 * sin(Double(i) * 0.37 + f.x * 9)), path = CGMutablePath()
                    Kit.addEllipse(path, f.x * W + cos(t) * far, f.y * W + sin(t) * far, a, b, t)
                    c.setStrokeColor(isMica ? blue(weight * 2.2) : red(weight * k)); c.addPath(path); c.strokePath()
                } } }
            }
        }
    }

    /// 三组倾角不同的轨道套在一个球上，像浑天仪。
    static func sphere(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ scale: Double, _ o: Double) {
        for (degrees, n, k) in [(-24.0, 13, 0.62), (38, 13, 0.50), (92, 9, 0.36)] {
            let path = CGMutablePath()
            for i in 0..<n { Kit.addEllipse(path, x, y, r, max(0.5, r * sin((Double(i) + 0.5) / Double(n) * Kit.turn / 4)), degrees * .pi / 180) }
            Kit.stroke(c, path, red(k * o), hair(0.32, scale))
        }
        Kit.stroke(c, Kit.ring(x, y, r), red(0.7 * o), hair(0.5, scale))
        Kit.stroke(c, ticks(x, y, 180, from: r * 1.006) { r * ($0 % 15 == 0 ? 1.05 : $0 % 5 == 0 ? 1.03 : 1.018) }, red(0.7 * o), hair(0.4, scale))
    }

    static func ticks(_ x: Double, _ y: Double, _ n: Int, from: Double, to: (Int) -> Double) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<n {
            let a = Double(i) / Double(n) * Kit.turn, far = to(i)
            path.move(to: CGPoint(x: x + cos(a) * from, y: y + sin(a) * from)); path.addLine(to: CGPoint(x: x + cos(a) * far, y: y + sin(a) * far))
        }
        return path
    }

    /// 站名下面升起一道星球的边，字的地方没有网，到机读码那一行前淡掉。
    static func globe(_ c: CGContext, _ W: Double, _ H: Double, _ scale: Double) {
        let r = W * 0.40
        Kit.keep(c) {
            c.clip(to: CGRect(x: 0, y: 0, width: W, height: H))
            Kit.layer(c) {
                sphere(c, W * 0.17, W * 0.388 + r, r, scale, 0.42)
                c.setBlendMode(.destinationIn)
                c.drawLinearGradient(Kit.gradient([(0, Kit.rgb(0, 0, 0)), (1, Kit.rgb(0, 0, 0, 0))]), start: CGPoint(x: 0, y: H * 0.70), end: CGPoint(x: 0, y: H * 0.84), options: .drawsBeforeStartLocation)
                c.setBlendMode(.destinationOut)
                Kit.shadow(c, 0, 0, 4, Kit.rgb(0, 0, 0), scale)
                c.setFillColor(Kit.rgb(0, 0, 0)); c.fill(CGRect(x: W * 0.025, y: H * 0.70 - W * 0.02, width: W * 0.215, height: W * 0.04))
            }
        }
    }

    /// 云母印的小图标：平时看不见，光过去才显。
    static func marks(_ c: CGContext, _ W: Double, _ H: Double) {
        let z = W * 0.0165, s = Kit.sealAt
        for j in -6..<6 { for i in 0..<7 {
            let x = W * (0.05 + Double(i) * 0.15), y = (Double(j) + 0.5) * W * 0.1
            if abs(y) > H - z * 1.6 { continue }
            let isWords = x < W * 0.45 && y < H * 0.76, isDie = x > W * 0.85 && y > H * 0.6, isSeal = hypot(x - s.x * W, y - s.y * H) < s.r * W + W * 0.012
            if y > 0, isWords || isDie || isSeal || y > H * 0.83 { continue }
            Kit.fill(c, (i + j) & 1 == 1 ? Kit.paw(x, y, z) : Kit.die(x, y, z), blue(0.2), evenOdd: (i + j) & 1 == 0)
        } }
    }

    /// 清点那两页的底：一张大星盘跨过中缝。前面盖章的几页也是它。
    static func ledger(_ c: CGContext, _ W: Double, _ H: Double, _ scale: Double) {
        orbits(c, W, H, scale)
        let r = W * 0.47, x = W / 2
        for (q, w, o) in [(1, 0.55, 0.55), (0.975, 0.35, 0.4), (0.72, 0.4, 0.34), (0.44, 0.4, 0.3)] { Kit.stroke(c, Kit.ring(x, 0, r * q), red(o), hair(w, scale)) }
        Kit.stroke(c, ticks(x, 0, 240, from: r) { r * ($0 % 20 == 0 ? 0.955 : $0 % 5 == 0 ? 0.976 : 0.988) }, red(0.5), hair(0.4, scale))
    }

    // MARK: 路线

    /// 一颗星：四道收尖的光，中间一个实心点。
    static func star(_ x: Double, _ y: Double, _ r: Double, _ ray: Double) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: (0..<8).map { i in
            let t = Double(i) / 8 * Kit.turn - Kit.turn / 4, q = i % 2 == 1 ? r * 0.55 : ray
            return CGPoint(x: x + cos(t) * q, y: y + sin(t) * q)
        })
        path.closeSubpath()
        path.addPath(Kit.ring(x, y, r))
        return path
    }

    /// 走过的路是一串星座：亮银线到每颗星跟前断开一点。print 在线和星之间画，印就压在线上、星下面。
    static func road(_ c: CGContext, _ t: SRPassportContent, _ trail: [CGPoint], _ W: Double, _ H: Double, _ scale: Double, isStamped: Bool, print: () -> Void = {}) {
        guard trail.count > 1 else { if isStamped { print() }; return }
        let seal = Kit.sealAt
        Kit.layer(c) {
            Kit.keep(c) { c.setLineCap(.round); c.setLineJoin(.round); Kit.stroke(c, Kit.line(trail), Kit.rgb(255, 0, 225), max(1.5 / scale, 1.15)) }
            c.setBlendMode(.destinationOut)
            for (i, p) in trail.enumerated() { Kit.fill(c, Kit.ring(p.x, p.y, W * (Kit.rolled(i, t) == nil ? 0.0145 : 0.021)), Kit.rgb(0, 0, 0)) }
        }
        if isStamped { print() }
        for (i, p) in trail.enumerated() {
            let x = Double(p.x), y = Double(p.y)
            guard let n = Kit.rolled(i, t) else {
                let under = isStamped && hypot(x - seal.x * W, y - seal.y * H) < seal.r * W * 0.86
                Kit.fill(c, star(x, y, W * 0.0052, W * 0.0165), red(under ? 0.5 : 1)); continue
            }
            // 三次点数是最亮的三颗，数字写在旁边最空的那一侧
            c.drawRadialGradient(Kit.gradient([(0, blue(1)), (0.19, blue(1)), (0.25, blue(0.5)), (0.5, blue(0.14)), (1, blue(0))]), startCenter: p, startRadius: 0, endCenter: p, endRadius: W * 0.05, options: [])
            Kit.fill(c, Kit.ring(x, y, W * 0.0082), green(1))
            for j in 0..<4 {
                let a = Double(j) * Kit.turn / 4, q = W * (j % 2 == 1 ? 0.031 : 0.024), u = sin(a) * W * 0.0017, v = cos(a) * W * 0.0017
                Kit.fill(c, Kit.line([CGPoint(x: x - u, y: y + v), CGPoint(x: x + cos(a) * q, y: y + sin(a) * q), CGPoint(x: x + u, y: y - v)], closed: true), green(1))
            }
            let f = W * 0.036, at = beside(p, trail, W, H), text = String(t.dice[n]), w = Kit.width(text, f, .black)
            Kit.keep(c) {
                c.setBlendMode(.normal)
                Kit.shadow(c, 0, 0, 3.2, Kit.rgb(0, 0, 0, 0.85), scale)
                c.setFillColor(Kit.rgb(0, 0, 0, 0.85)); c.fill(CGRect(x: at.x - w * 0.55, y: at.y - f * 0.42, width: w * 1.1, height: f * 0.84))
            }
            Kit.write(c, text, at.x, at.y, f, .black, red(1), align: 0.5)
        }
    }

    /// 离路线、照片、印的圈、大字、骰子都远的那一边。
    private static func beside(_ p: CGPoint, _ trail: [CGPoint], _ W: Double, _ H: Double) -> CGPoint {
        let z = W * 0.03, seal = Kit.sealAt
        func bad(_ u: Double, _ v: Double) -> Double {
            var sum = 0.0
            for q in trail { sum += max(0, 1 - hypot((Double(q.x) - u) / 1.25, Double(q.y) - v) / z) }
            for s in Kit.shots {
                let across = Kit.clamp((W * 0.20 + z - abs(u - s.x * W)) / z), down = Kit.clamp((W * 0.255 + z * 0.7 - abs(v - s.y * W)) / z)
                sum += 9 * across * down
            }
            let e = hypot(u - seal.x * W, v - seal.y * H) - seal.r * W
            if e < z { sum += e < -z * 1.6 ? 5 : 9 }
            let isDie = hypot(u - W * 0.926, v - H * 0.762) < W * 0.075, isCode = v > H * 0.83 && v < H * 0.96, isWords = v > 0 && u < W * 0.43 && v < H * 0.76
            if abs(v) < z * 0.6 || u < z || u > W - z || isDie || isCode || isWords { sum += 6 }
            return sum
        }
        let sides = [(-1, 0), (1, 0), (-0.85, -0.6), (0.85, -0.6), (-0.85, 0.6), (0.85, 0.6)].map { CGPoint(x: p.x + $0.0 * W * 0.047, y: p.y + $0.1 * W * 0.034) }
        return sides.min { bad($0.x, $0.y) < bad($1.x, $1.y) } ?? p
    }

    /// 右下角那颗骰子的压印：棱是银线，朝灯的面用云母托一点。
    static func gem(_ c: CGContext, _ t: SRPassportContent, _ W: Double, _ H: Double, _ scale: Double) {
        guard !t.dice.isEmpty else { return }
        let z = W * 0.056, die = Kit.dieFaces(z), rims = CGMutablePath()
        Kit.keep(c) {
            c.translateBy(x: W * 0.926, y: H * 0.762); c.rotate(by: -0.12); c.setLineJoin(.round)
            Kit.keep(c) { c.setBlendMode(.normal); Kit.fill(c, die.rim, Kit.rgb(0, 0, 0, 0.8)) }
            for f in die.faces {
                let m = Kit.middle(f), l = Kit.clamp((-0.6 * Double(m.x) - 0.8 * Double(m.y)) / z * 0.9 + 0.5), path = Kit.line(f, closed: true)
                Kit.fill(c, path, blue(0.12 + 0.5 * l)); Kit.fill(c, path, red(0.05 + 0.17 * l)); rims.addPath(path)
            }
            Kit.stroke(c, rims, red(0.72), hair(0.55, scale))
            for (i, v) in t.dice.prefix(3).enumerated() { let m = Kit.middle(die.faces[[2, 0, 1][i]]); Kit.write(c, String(v), m.x, m.y, z * 0.38, .black, red(0.9), align: 0.5) }
            Kit.fill(c, Kit.paw(0, 0, z * 0.15), red(0.9))
        }
    }

    // MARK: 光

    static func hash(_ x: Double, _ y: Double) -> Double {
        var a = x * 0.1031, b = y * 0.1030
        a -= a.rounded(.down); b -= b.rounded(.down)
        let d = a * (b + 33.33) + b * (a + 33.33), v = (a + b + 2 * d) * (a + d) * 7.13 + b + d
        return v - v.rounded(.down)
    }
    static func noise(_ x: Double, _ y: Double) -> Double {
        let i = x.rounded(.down), j = y.rounded(.down), u = Kit.smooth(0, 1, x - i), v = Kit.smooth(0, 1, y - j)
        return Kit.mix(Kit.mix(hash(i, j), hash(i + 1, j), u), Kit.mix(hash(i, j + 1), hash(i + 1, j + 1), u), v)
    }
    static func mix(_ a: Tone, _ b: Tone, _ t: Double) -> Tone { a + (b - a) * t }
    /// 银：平时是一片安静的灰银。
    static func silver(_ s: Double, _ t: Double) -> Tone { mix(Tone(0.68, 0.72, 0.84), Tone(0.90, 0.93, 0.99), 0.30 + 0.6 * (0.5 + 0.5 * sin(s * 7 + t))) }
    static func rain(_ s: Double) -> Tone {
        func wave(_ o: Double) -> Double { 0.5 + 0.5 * cos(Kit.turn * (s * 1.05 + o)) }
        return Tone(wave(0), wave(0.33), wave(0.67))
    }
    /// 云母：一片片极小的镜子，各朝各的方向。
    static func mica(_ x: Double, _ y: Double, _ cell: Double, _ s: Double, _ keep: Double) -> Double {
        let gx = x / cell, gy = y / cell, i = gx.rounded(.down), j = gy.rounded(.down), id = hash(i + 41, j + 41)
        if id < keep { return 0 }
        let d = hypot(gx - i - hash(i + 3, j + 3) * 0.6 - 0.2, gy - j - hash(i + 17, j + 17) * 0.6 - 0.2) * cell
        return Kit.smooth(0.52, 0.14, d) * pow(0.5 + 0.5 * cos(Kit.turn * (hash(i + 71, j + 71) + s * (1.2 + id))), 26)
    }

    /// 三块版 → 纸。灯停在网页静止时的地方；会走的那道高光不画，留给翻书的那边。
    static func develop(_ plates: CGContext, _ W: Double, _ H: Double, _ scale: Double, _ up: Bool) -> CGContext {
        let out = Kit.canvas(W, H, scale), from = plates.data!.assumingMemoryBound(to: UInt8.self), row = plates.bytesPerRow, wide = plates.width, tall = plates.height
        func foil(_ x: Int, _ y: Int) -> Double { Double(from[min(tall - 1, max(0, y)) * row + min(wide - 1, max(0, x)) * 4 + 1]) / 255 }
        Kit.shade(out) { px, py in
            let at = py * row + px * 4, r = Double(from[at]) / 255, g = Double(from[at + 1]) / 255, b = Double(from[at + 2]) / 255
            let lx = (Double(px) + 0.5) / scale - W / 2, ly = (Double(py) + 0.5) / scale - (up ? H : 0), u = lx / W + 0.5, v = ly / (2 * H) + 0.5
            let s = (lx * 0.62 + ly * 0.78) / W - 0.225, lamp = Kit.mix(0.40, 1, exp(-s * s / 0.30) * 0.62)
            // 夜色的纸：左下偏紫，右边偏青，中间最深
            var c = mix(Tone(0.066, 0.072, 0.196), Tone(0.040, 0.084, 0.196), Kit.smooth(0.1, 0.95, u))
            c = mix(c, Tone(0.090, 0.066, 0.212), Kit.smooth(0.75, 0, hypot(u, (v - 1) * 0.8)))
            c += Tone(0.014, 0.020, 0.034) * (noise(u * 3, v * 4) - 0.5)
            c *= 1.24 + 0.50 * lamp
            c += Tone(0.030, 0.038, 0.066) * lamp
            c *= 0.955 + 0.045 * (noise(lx * 0.9, ly * 3.1) + noise(lx * 3.7 + 9, ly * 1.1 + 9))
            let flecks = mica(lx, ly, 2.3, s, 0.55) * (0.10 + 0.75 * lamp) + mica(lx + 7, ly + 7, 5.1, s * 1.3, 0.72) * (0.18 + 0.9 * lamp)
            c += Tone(0.80, 0.88, 1) * flecks
            // 云母和水光：平时只比纸亮一点
            var water = Tone(0.08, 0.14, 0.25) + rain(s * 1.2 + u * 0.4) * 0.13
            water = Tone(0.030, 0.060, 0.120) + water * (lamp * 0.22)
            c += water * b
            c += Tone(0.5, 0.62, 0.9) * (Kit.smooth(0.55, 1, b) * 0.55)
            let speck = 0.97 + 0.06 * hash((lx * 4).rounded(.down), (ly * 4).rounded(.down)), ink = silver(s, lx * 0.02) * (1.05 * (0.92 + 0.18 * lamp) * speck)
            c = mix(c, ink, min(1, r * 1.04))
            c = mix(c, Tone(0.90, 0.93, 1), Kit.smooth(0.5, 0.85, b) * r * 0.85)
            // 烫银：压下去的边一侧亮一侧暗
            let dx = foil(px - 1, py) - foil(px + 1, py), dy = foil(px, py - 1) - foil(px, py + 1), rim = max(-1, min(1, dx * 0.6 + dy * 0.8))
            if g > 0 || rim != 0 {
                let sheen = noise(lx * 0.011 + ly * 0.006 + 3, ly * 0.016 - lx * 0.010), band = 0.5 + 0.5 * sin(s * 5.2 + 0.9)
                var f = mix(Tone(0.60, 0.65, 0.80), Tone(0.86, 0.89, 0.96), Kit.smooth(0.34, 1.02, band * 0.52 + sheen * 0.62))
                f *= (0.90 + 0.14 * lamp) * (0.965 + 0.07 * noise(lx * 0.25 + ly * 0.2, ly * 2.4 - lx * 1.6))
                f += Tone(repeating: rim * 0.28)
                c *= 1 - 0.55 * max(-rim, 0) * (1 - g)
                c = mix(c, f, g * 0.98)
                c = mix(c, Tone(1, 1, 1), Kit.smooth(0.70, 0.95, b) * g)
            }
            let y = abs(ly) / W
            let crease: Double = 0.62 * exp(-y / 0.008)
            let shadow: Double = 0.30 * exp(-y / 0.040)
            c *= 1.0 - crease - shadow
            return SIMD4(c, corner(lx, abs(ly), W / 2, H, W * 0.03, scale))
        }
        return out
    }

    /// 只有离中缝远的两个角是圆的。x 从正中量，y 从中缝量。
    static func corner(_ x: Double, _ y: Double, _ half: Double, _ tall: Double, _ r: Double, _ scale: Double) -> Double {
        let a = abs(x) - half + r, b = y - tall + r
        return a > 0 && b > 0 ? Kit.clamp(0.5 - (hypot(a, b) - r) * scale) : 1
    }

    /// 蓝版单独拿出来：光扫过才亮的，或者自己发光的。
    static func light(_ plates: CGContext) -> CGImage {
        let out = Kit.canvas(Double(plates.width), Double(plates.height), 1), from = plates.data!.assumingMemoryBound(to: UInt8.self), row = plates.bytesPerRow
        Kit.shade(out) { x, y in
            let at = y * row + x * 4
            return SIMD4(0.80, 0.88, 1, Double(max(from[at + 1], from[at + 2])) / 255)
        }
        return out.makeImage()!
    }
}

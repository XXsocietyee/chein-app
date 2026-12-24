import CoreGraphics
import Foundation

/// 星尘的封皮和桌面。封皮是细皮上烫一张银箔星图；桌面是磨过的石板，银丝嵌进去。
enum SRPassportStardustCover {
    private typealias Kit = SRPassportPaperKit
    private typealias Ink = SRPassportStardustInk
    private typealias Tone = SIMD3<Double>

    static func front(_ t: SRPassportContent, _ W: Double, _ H: Double, _ scale: Double, _ seed: Int) -> CGImage {
        let e = W * 0.013, w = W + e * 2, h = H + e, c = Kit.canvas(w, h, scale), dice = Kit.rng(seed + 31), x = w / 2, y = h / 2, r = H * 0.40
        func foil(_ a: Double) -> CGColor { Kit.rgb(0, 255, 0, a) }
        func thin(_ w: Double) -> Double { Ink.hair(w, scale) }
        c.setFillColor(Kit.rgb(0, 0, 0)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        c.setBlendMode(.plusLighter); c.setLineCap(.round); c.setLineJoin(.round)
        for q in [1, 0.965] { Kit.stroke(c, Kit.ring(x, y, r * q), foil(0.85), thin(0.55)) }
        Kit.stroke(c, Ink.ticks(x, y, 180, from: r * 0.997) { r * ($0 % 15 == 0 ? 0.945 : 0.978) }, foil(0.85), thin(0.5))
        Kit.keep(c) {
            c.addPath(Kit.ring(x, y, r * 0.965)); c.clip()
            let web = CGMutablePath()
            for q in [0.3, 0.52, 0.74] { web.addPath(Kit.ring(x, y, r * q)) }
            web.addPath(Ink.ticks(x, y, 12, from: r * 0.3) { _ in r })
            Kit.stroke(c, web, foil(0.42), thin(0.4))
            let ecliptic = CGMutablePath()
            Kit.addEllipse(ecliptic, x + r * 0.17, y - r * 0.1, r * 0.80, r * 0.74, -0.5)
            Kit.stroke(c, ecliptic, foil(0.8), thin(0.55))
            for _ in 0..<210 {
                let a = dice() * Kit.turn, q = Kit.mix(0.1, 0.9, dice()).squareRoot() * r, z = dice()
                Kit.fill(c, Kit.ring(x + cos(a) * q, y + sin(a) * q, 0.22 + pow(z, 9) * 0.75), foil(0.55 + z * 0.45))
            }
            // 星座是走出来的：每个扇区一串，沿着角度往外连
            for i in 0..<7 {
                var a = Double(i) / 7 * Kit.turn + dice() * 0.4, q = 0.38 + dice() * 0.1, stars: [CGPoint] = []
                for _ in 0..<4 + Int(dice() * 3) {
                    stars.append(CGPoint(x: x + cos(a) * q * r, y: y + sin(a) * q * r))
                    a += (dice() - 0.32) * 0.42 / q * 0.6; q = min(0.88, q + 0.06 + dice() * 0.1)
                }
                let links = CGMutablePath()
                for (o, p) in zip(stars, stars.dropFirst()) {
                    let u = 2.6 / max(1, hypot(p.x - o.x, p.y - o.y))
                    if u > 0.4 { continue }
                    links.move(to: CGPoint(x: Kit.mix(o.x, p.x, u), y: Kit.mix(o.y, p.y, u))); links.addLine(to: CGPoint(x: Kit.mix(p.x, o.x, u), y: Kit.mix(p.y, o.y, u)))
                }
                Kit.stroke(c, links, foil(0.75), thin(0.5))
                for (j, p) in stars.enumerated() { Kit.fill(c, Ink.star(p.x, p.y, j == 1 ? 1.15 : 0.8, j == 1 ? 4.2 : 2.4), foil(1)) }
            }
        }
        let z = W * 0.062, year = Kit.year(t.date)
        Kit.keep(c) { c.setBlendMode(.normal); Kit.fill(c, Kit.ring(x, y, z * 1.34), Kit.rgb(0, 0, 0)) }
        Kit.stroke(c, Kit.ring(x, y, z * 1.34), foil(1), thin(0.5))
        Kit.stroke(c, Kit.line(Kit.hexagon.map { CGPoint(x: x + $0.x * z, y: y + $0.y * z) }, closed: true), foil(1), 1.15)
        Kit.fill(c, Kit.paw(x, y, z * 0.46), foil(1))
        for (text, at) in [(year.0, 0.105), (year.1, 0.895)] { Kit.write(c, text, W * at + e, y + W * 0.004, W * 0.085, .black, foil(1), align: 0.5) }
        return edged(c, scale)
    }

    /// 封皮只交出版：绿是箔，红是箔边朝不朝光（0.5 是平的）。网页在着色器里为它多取四次，这里先算好。
    private static func edged(_ plate: CGContext, _ scale: Double) -> CGImage {
        let from = plate.data!.assumingMemoryBound(to: UInt8.self), row = plate.bytesPerRow, wide = plate.width, tall = plate.height, out = Kit.canvas(Double(wide), Double(tall), 1)
        func one(_ x: Int, _ y: Int) -> Double { Double(from[min(tall - 1, max(0, y)) * row + min(wide - 1, max(0, x)) * 4 + 1]) / 255 }
        func foil(_ x: Double, _ y: Double) -> Double {
            let i = Int(x.rounded(.down)), j = Int(y.rounded(.down)), u = x - Double(i), v = y - Double(j)
            return Kit.mix(Kit.mix(one(i, j), one(i + 1, j), u), Kit.mix(one(i, j + 1), one(i + 1, j + 1), u), v)
        }
        let ex = 0.0016 * Double(wide), ey = 0.0016 * 1.6 * Double(tall)
        Kit.shade(out) { px, py in
            let x = Double(px), y = Double(py), gx = foil(x + ex, y) - foil(x - ex, y), gy = foil(x, y + ey) - foil(x, y - ey)
            return SIMD4(0.5 + 0.5 * max(-1, min(1, (-gx * 0.6 - gy * 0.8) * 1.2)), one(px, py), 0, 1)
        }
        return out.makeImage()!
    }

    static func back(_ W: Double, _ H: Double, _ scale: Double) -> CGImage {
        let e = W * 0.013, c = Kit.canvas(W + e * 2, H + e, scale)
        c.setFillColor(Kit.rgb(0, 0, 0)); c.fill(CGRect(x: 0, y: 0, width: W + e * 2, height: H + e))
        return leather(c, W, H, scale)
    }

    /// 细皮的粒子自己起伏；绿版是箔，压得比皮低一点，边上一圈暗、一圈亮。
    private static func leather(_ plate: CGContext, _ W: Double, _ H: Double, _ scale: Double) -> CGImage {
        let e = W * 0.013, w = W + e * 2, h = H + e, out = Kit.canvas(w, h, scale), from = plate.data!.assumingMemoryBound(to: UInt8.self), row = plate.bytesPerRow, wide = plate.width, tall = plate.height
        func foil(_ x: Int, _ y: Int) -> Double { Double(from[min(tall - 1, max(0, y)) * row + min(wide - 1, max(0, x)) * 4 + 1]) / 255 }
        func skin(_ x: Double, _ y: Double) -> Double {
            let i = x.rounded(.down), j = y.rounded(.down)
            var near = 9.0, next = 9.0
            for b in [-1.0, 0, 1] { for a in [-1.0, 0, 1] {
                let q = hypot(a + Ink.hash(i + a, j + b) - (x - i), b + Ink.hash(i + a + 37, j + b + 37) - (y - j))
                if q < near { next = near; near = q } else { next = min(next, q) }
            } }
            return Kit.smooth(0, 0.32, next - near)
        }
        Kit.shade(out) { px, py in
            let lx = (Double(px) + 0.5) / scale - w / 2, ly = (Double(py) + 0.5) / scale
            let gx = Ink.noise(lx * 0.12, ly * 0.12) * 3 + lx * 0.62, gy = Ink.noise(lx * 0.12 + 9, ly * 0.12 + 9) * 3 + ly * 0.62
            let grain = skin(gx, gy), bx = (skin(gx + 0.22, gy) - grain) * -0.42, by = (skin(gx, gy + 0.22) - grain) * 0.42
            let s = (lx * 0.62 + (ly - H / 2) * 0.78) / W - 0.27, lamp = Kit.mix(0.62, 1, exp(-s * s / 0.42))
            // 合着的时候封皮朝着人，法线是 (-0.1, -0.4, 0.91)
            let nx = bx - 0.1045, ny = by - 0.4045, long = (nx * nx + ny * ny + 0.8208).squareRoot(), lit = min(1.6, max(0.2, (0.576 - nx * 0.46 - ny * 0.62) / long / 0.62))
            var c = Ink.mix(Tone(0.052, 0.056, 0.150), Tone(0.070, 0.082, 0.205), ly / h)
            c *= (0.55 + 0.55 * lit) * (0.70 + 0.30 * grain)
            c += Tone(0.30, 0.36, 0.62) * ((0.05 + 0.16 * lamp) * pow(Kit.clamp(lit - 0.55), 2) * 0.75)
            c += Tone(0.8, 0.88, 1) * (Ink.mica(lx, ly, 3.1, s, 0.8) * 0.35 * lamp)
            let f = foil(px, py), dx = foil(px - 2, py) - foil(px + 2, py), dy = foil(px, py - 2) - foil(px, py + 2), rim = max(-1, min(1, dx * 0.72 + dy * 0.96))
            var metal = Ink.silver(s * 1.4, lx * 0.01)
            metal *= (0.62 + 0.42 * lamp) * (0.97 + 0.06 * Ink.hash((lx * 3).rounded(.down), (ly * 3).rounded(.down)))
            metal += Tone(repeating: rim * 0.22)
            c *= 1 - 0.35 * max(-rim, 0) * (1 - f)
            c = Ink.mix(c, metal, f * 0.96)
            c += Tone(0.50, 0.56, 0.78) * (Kit.smooth(2, 0.6, lx + w / 2) * 0.6 * (0.30 + 0.5 * lamp))
            return SIMD4(c, Ink.corner(lx, ly, w / 2, h, W * 0.03 + e, scale))
        }
        return out.makeImage()!
    }

    // MARK: 桌面

    /// 离路线一样远的地方连成一圈圈银丝。先用一点一格算远近，再按像素画线，线才又细又不慢。
    static func desk(_ t: SRPassportContent, _ w: Double, _ h: Double, _ scale: Double, _ seed: Int) -> CGImage {
        let route = SRPassportPaperDesk.route(t, w, h, seed), z = Double(seed % 97) / 97, out = Kit.canvas(w, h, scale)
        func grain(_ x: Double, _ y: Double) -> Double { Ink.noise(x + z * 97, y + z * 31) }
        func cloud(_ x: Double, _ y: Double) -> Double {
            var sum = 0.0, a = 0.5, px = x, py = y
            for _ in 0..<4 { sum += a * grain(px, py); (px, py) = (1.6 * px - 1.2 * py + 3.7, 1.2 * px + 1.6 * py + 3.7); a *= 0.5 }
            return sum
        }
        let columns = Int(w) + 3, rows = Int(h) + 3
        var far = [Double](repeating: 0, count: columns * rows), tone = far
        for j in 0..<rows { for i in 0..<columns {
            let x = Double(i), y = Double(j), at = j * columns + i, vein = cloud(x * 0.02, y * 0.02) * 1.6
            far[at] = SRPassportPaperDesk.distance(x, y, route) + (grain(x * 0.0105 + 4, y * 0.0105 + 4) - 0.5) * 74 + (grain(x * 0.023 + 9, y * 0.023 + 9) - 0.5) * 26
            tone[at] = 0.8 + 0.5 * cloud(x * 0.02, y * 0.028) + Kit.smooth(0.46, 0.5, cloud(x * 0.011 + vein, y * 0.011 + vein)) * 0.15
        } }
        func height(_ x: Double, _ y: Double) -> Double { cloud(x * 0.045, y * 0.045) * 3 + cloud(x * 0.35, y * 0.5) * 0.5 + grain(x * 2.4, y * 2.4) * 0.1 }
        let base = Tone(0.1016, 0.1258, 0.1984)
        Kit.shade(out) { px, py in
            let x = (Double(px) + 0.5) / scale, y = (Double(py) + 0.5) / scale, i = Int(x), j = Int(y), u = x - Double(i), v = y - Double(j), at = j * columns + i, sx = x / w, sy = y / h
            func read(_ g: [Double]) -> Double { Kit.mix(Kit.mix(g[at], g[at + 1], u), Kit.mix(g[at + columns], g[at + columns + 1], u), v) }
            let f = read(far), fx = Kit.mix(far[at + 1] - far[at], far[at + columns + 1] - far[at + columns], v), fy = Kit.mix(far[at + columns] - far[at], far[at + columns + 1] - far[at + 1], u)
            let slope = hypot(fx, fy) + 0.02, ring = (f / 19 + 0.5).rounded(.down), off = abs(f / 19 + 0.5 - ring - 0.5) * 19 / slope
            let isBig = ring.truncatingRemainder(dividingBy: 4) == 0, half = isBig ? 0.62 : 0.38, line = 1 - Kit.smooth(half, half + 0.75, off)
            let h0 = height(x, y), nx = (h0 - height(x + 0.5, y)) * 0.5, ny = (h0 - height(x, y + 0.5)) * 0.5, long = (nx * nx + ny * ny + 0.25).squareRoot()
            let lit = max((0.318 - nx * 0.46 - ny * 0.62) / long, 0) / 0.636
            var c = base * ((0.3 + 0.7 * lit) * read(tone))
            let cx = (x * 0.23).rounded(.down), cy = (y * 0.23).rounded(.down), id = Ink.hash(cx + 91, cy + 91)
            if id > 0.8 {
                let d = hypot(x * 0.23 - cx - Ink.hash(cx, cy) * 0.6 - 0.2, y * 0.23 - cy - Ink.hash(cx + 37, cy + 37) * 0.6 - 0.2), twinkle = id * 17.3 + sx * 1.7 + sy * 1.1
                c += Tone(0.85, 0.9, 1) * (Kit.smooth(0.13, 0.03, d) * (0.12 + 0.88 * pow(twinkle - twinkle.rounded(.down), 18)) * 0.75)
            }
            let gleam = 0.3 + 0.7 * pow(0.5 + 0.5 * sin(x * 0.009 + y * 0.013 + fx / slope * 1.6), 3)
            c = Ink.mix(c, Tone(0.74, 0.77, 0.86) * (gleam * 0.62), line * (isBig ? 0.37 : 0.17))
            c *= max(1.24 - 0.92 * hypot((sx - 0.2) * 0.62, (sy - 0.12) * 0.82), 0.3)
            // 书底下那盏灯在着色器里打：先算银线的光再打灯，次序反了整片桌面都会发光
            c += Tone(repeating: (Ink.hash(Double(px), Double(py)) - 0.5) / 200)
            return SIMD4(c, 1)
        }
        return out.makeImage()!
    }
}

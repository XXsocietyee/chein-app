import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit
private typealias Fig = SRPassportSurvivalFigures

/// 城市那套刻在板上的线。和网页 book-cyber.js 一样，画布里只存「哪里刻了多少」，三种颜色是三个通道，真正的颜色最后逐个像素算。
struct SRPassportCyberLines {
    let spread: SRPassportSurvivalSpread
    private var w: CGFloat { spread.page.width }
    private var h: CGFloat { spread.page.height }
    private var hair: CGFloat { 1 / spread.scale }

    static let red = Kit.rgb(255, 0, 0), green = Kit.rgb(0, 255, 0), blue = Kit.rgb(0, 0, 255), black = Kit.rgb(0, 0, 0)

    /// 一张刻痕：黑底，颜色往上加。取某一点时四个像素揉一下。
    struct Etching {
        private var all: [UInt8] = [], w = 0, h = 0, k: Float
        init(_ size: CGSize, _ scale: CGFloat, _ draw: (CGContext) -> Void) {
            k = Float(scale)
            var bytes: [UInt8] = [], wide = 0, high = 0
            _ = Kit.picture(size, scale, touch: { d, w, h in bytes = Array(UnsafeBufferPointer(start: d, count: w * h * 4)); wide = w; high = h }) { x in
                x.setFillColor(SRPassportCyberLines.black); x.fill(CGRect(origin: .zero, size: size))
                x.setBlendMode(.plusLighter); x.setLineCap(.round); x.setLineJoin(.round); draw(x)
            }
            all = bytes; w = wide; h = high
        }
        /// x、y 是点，左上角是 0。
        func at(_ x: Float, _ y: Float) -> SIMD3<Float> {
            let u = x * k - 0.5, v = y * k - 0.5, i = Int(u.rounded(.down)), j = Int(v.rounded(.down)), a = u - Float(i), b = v - Float(j)
            func one(_ i: Int, _ j: Int) -> SIMD3<Float> {
                let o = (min(h - 1, max(0, j)) * w + min(w - 1, max(0, i))) * 4
                return SIMD3(Float(all[o]), Float(all[o + 1]), Float(all[o + 2])) / 255
            }
            if a < 0.001, b < 0.001 { return one(i, j) }
            return Kit.blend(Kit.blend(one(i, j), one(i + 1, j), a), Kit.blend(one(i, j + 1), one(i + 1, j + 1), a), b)
        }
        /// 揉开三遍，当光晕用。
        func glow(_ channel: Int, _ r: Int) -> [Float] {
            var a = (0..<(w * h)).map { Float(all[$0 * 4 + channel]) / 255 }
            for _ in 0..<3 {
                for (step, long, lines, next) in [(1, w, h, w), (w, h, w, 1)] {
                    let b = a
                    for line in 0..<lines {
                        let o = line * next
                        var sum: Float = 0
                        for i in 0..<min(long, r) { sum += b[o + i * step] }
                        for i in 0..<long {
                            if i + r < long { sum += b[o + (i + r) * step] }
                            if i > r { sum -= b[o + (i - r - 1) * step] }
                            a[o + i * step] = sum / Float(2 * r + 1)
                        }
                    }
                }
            }
            return a
        }
        func sample(_ a: [Float], _ x: Float, _ y: Float) -> Float {
            let u = max(0, min(Float(w - 1) - 0.001, x * k - 0.5)), v = max(0, min(Float(h - 1) - 0.001, y * k - 0.5)), i = Int(u), j = Int(v), s = u - Float(i), t = v - Float(j), o = j * w + i
            let right = min(i + 1, w - 1) - i, down = (min(j + 1, h - 1) - j) * w, top = a[o] + (a[o + right] - a[o]) * s, low = a[o + down] + (a[o + down + right] - a[o + down]) * s
            return top + (low - top) * t
        }
    }

    // MARK: 面上的网

    /// 两组斜线，一组偏青一组偏黄，间距慢慢变，叠出来的疏密是它们自己干涉的。
    func mesh(in x: CGContext) {
        var r = SRGroundDice(spread.seed &+ 7)
        let f = SRPassportSurvivalField(&r), high = h * 2, reach = high * 0.7 + w * 0.1
        x.setLineWidth(max(0.7 * hair, 0.3))
        for (k, color) in [(1.0, Kit.rgb(255, 0, 0, 0.62)), (-1.0, Kit.rgb(0, 255, 0, 0.62))] {
            for a in stride(from: -reach, to: w + reach, by: w * 0.0128) {
                let u = Double(a / w)
                Kit.smooth((0...36).map { i -> CGPoint in
                    let y = -h - 6 + (high + 12) * CGFloat(i) / 36, v = Double(y / w), sway = f.swing(u * 1.6 + k * 5 + 9, v * 1.6 + 3) * 0.062 + f.swing(u * 4 + 20, v * 4 + k * 3) * 0.010
                    return CGPoint(x: a + y * CGFloat(0.56 * k) + w * CGFloat(sway), y: y)
                }, in: x)
            }
            x.setStrokeColor(color); x.strokePath()
        }
    }
    /// 骰子：每个面里一套追逐线，三角形一层套一层，每层往前转一点。全是直线，弯是它们自己围出来的。正中那面空着，字坐在那儿。
    func facets(_ c: CGPoint, _ z: CGFloat, turn: Double = 0, layers: Int = 26, twist: CGFloat = 0.075, in x: CGContext) {
        let p = Fig.hexagon(.zero, z), m = Fig.faces(z)[0], a = m[0], b = m[1], d = m[2]
        let faces = [[a, b, p[1]], [b, d, p[3]], [d, a, p[5]], [a, p[1], p[0]], [a, p[0], p[5]], [b, p[2], p[1]], [b, p[3], p[2]], [d, p[4], p[3]], [d, p[5], p[4]]]
        x.saveGState(); x.translateBy(x: c.x, y: c.y); x.rotate(by: turn); x.setLineCap(.round)
        for (n, face) in faces.enumerated() {
            var t = face
            for i in 0..<layers {
                for k in 0..<3 {
                    let from = t[k], to = t[(k + 1) % 3], q = cos(Double(atan2(to.y - from.y, to.x - from.x)) + Double(n) * 0.35), s = q * q
                    // 线朝哪个方向，斜着看就偏哪种颜色：横的青，竖的黄。
                    x.setStrokeColor(Kit.rgb(60 + 195 * s, 60 + 195 * (1 - s), 0, i > 0 ? 0.80 - 0.4 * Double(i) / Double(layers) : 1))
                    x.setLineWidth(i > 0 ? max(0.75 * hair, 0.34) : max(1.3 * hair, 0.62)); Kit.trace([from, to], in: x); x.strokePath()
                }
                let u = n % 2 == 1 ? twist : 1 - twist
                t = (0..<3).map { let e = t[$0], g = t[($0 + 1) % 3]; return CGPoint(x: e.x + (g.x - e.x) * u, y: e.y + (g.y - e.y) * u) }
                if hypot(t[0].x - t[1].x, t[0].y - t[1].y) < 1.6 { break }
            }
        }
        x.restoreGState()
    }
    /// 下页左边那颗大骰子，底下的斜网先压暗；到机读码那一行以前淡掉。
    func rose(in x: CGContext) {
        let c = CGPoint(x: 0.138 * w, y: 0.46 * h), z = 0.30 * w
        x.saveGState(); x.setBlendMode(.normal); x.translateBy(x: c.x, y: c.y); x.rotate(by: -0.12)
        x.setFillColor(Kit.rgb(0, 0, 0, 0.86)); Kit.trace(Fig.hexagon(.zero, z), close: true, in: x); x.fillPath(); x.restoreGState()
        facets(c, z, turn: -0.12, in: x)
        fade(0.74, 0.85, 0.8, in: x)
    }
    private func fade(_ from: CGFloat, _ to: CGFloat, _ dark: Double, in x: CGContext) {
        x.saveGState(); x.setBlendMode(.normal); x.clip(to: CGRect(x: 0, y: h * from, width: w, height: h))
        Kit.linear([Kit.rgb(0, 0, 0, 0), Kit.rgb(0, 0, 0, dark)], [0, 1], from: CGPoint(x: 0, y: h * from), to: CGPoint(x: 0, y: h * to), in: x); x.restoreGState()
    }
    /// 右下角压进塑料里的骰子：不填色，只有棱，朝灯的亮，背灯的只剩一根细线；点数刻在三个面上。
    func gem(in x: CGContext) {
        guard !spread.rolls.isEmpty else { return }
        let z = w * 0.056, p = Fig.hexagon(.zero, z), faces = Fig.faces(z), q = faces[0]
        x.saveGState(); x.translateBy(x: w * 0.926, y: h * 0.762); x.rotate(by: -0.12); x.setLineCap(.round)
        func edge(_ a: CGPoint, _ b: CGPoint, _ alpha: Double, _ wide: CGFloat) { x.setStrokeColor(Kit.rgb(0, 0, 255, alpha)); x.setLineWidth(max(hair, wide)); Kit.trace([a, b], in: x); x.strokePath() }
        for i in 0..<6 { let a = p[i], b = p[(i + 1) % 6], l = Double((-(a.x + b.x) * 0.46 - (a.y + b.y) * 0.8) / z / 1.6); edge(a, b, l > 0 ? 0.45 + 0.55 * l : 0.26, l > 0 ? 0.7 + 0.8 * CGFloat(l) : 0.5) }
        for (i, j, alpha) in [(0, 1, 0.3), (0, 5, 0.5), (0, 0, 0.55), (1, 1, 0.2), (1, 2, 0.2), (1, 3, 0.2), (2, 3, 0.22), (2, 4, 0.3), (2, 5, 0.42)] { edge(q[i], p[j], alpha, 0.55) }
        for (i, j, alpha) in [(0, 1, 0.34), (1, 2, 0.28), (2, 0, 0.6)] { edge(q[i], q[j], alpha, 0.55) }
        for (value, f) in zip(spread.rolls, [faces[3], faces[1], faces[2]]) { let m = Fig.middle(f); Kit.write(String(value), z * 0.36, Kit.bold, Kit.rgb(0, 0, 255, 0.86), at: CGPoint(x: m.x, y: m.y + z * 0.12), align: 0.5, in: x) }
        x.setFillColor(Kit.rgb(0, 0, 255, 0.86)); Fig.paw(.zero, z * 0.15, in: x); x.restoreGState()
    }

    // MARK: 深层：江、街

    var road: SRPassportSurvivalSpread.Road? { spread.road(high: 0.88, x: 0.592, y: 0.495) }

    /// 主街顺一点：隔 26 米取一个点，连着抹平几遍，两头不动。
    private static func ease(_ p: [CGPoint]) -> [CGPoint] {
        var q = [p[0]]
        for i in 1..<p.count { let n = max(1, Int((hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y) / 26).rounded())); for j in 1...n { let u = CGFloat(j) / CGFloat(n); q.append(CGPoint(x: p[i - 1].x + (p[i].x - p[i - 1].x) * u, y: p[i - 1].y + (p[i].y - p[i - 1].y) * u)) } }
        for _ in 0..<7 where q.count > 2 { for i in 1..<(q.count - 1) { q[i] = CGPoint(x: (q[i - 1].x + q[i].x * 2 + q[i + 1].x) / 4, y: (q[i - 1].y + q[i].y * 2 + q[i + 1].y) / 4) } }
        return q
    }
    /// 红是街和岸线，绿是江水，蓝是水纹。
    func town(in x: CGContext) {
        guard let road, road.hasTown else { return }
        var r = SRGroundDice(spread.seed &+ 21)
        let f = SRPassportSurvivalField(&r)
        x.saveGState()
        x.saveGState(); for p in SRPassportCyberTown.water { Kit.trace(p.map(road.place), close: true, in: x) }; x.clip()
        x.setFillColor(Self.green); x.fill(spread.rect(true).union(spread.rect(false)))
        x.setStrokeColor(Self.blue); x.setLineWidth(max(0.8 * hair, 0.36))
        for y in stride(from: -h - 10, to: h + 10, by: w * 0.0088) {
            Kit.smooth(stride(from: -4, through: w + 5, by: w / 80).map { a -> CGPoint in
                let u = Double(a / w), wave = f.swing(u * 5, Double(y / w) * 8) * 0.017, ripple = sin(u * 62 + Double(y) * 0.45) * 0.0012
                return CGPoint(x: a, y: y + w * CGFloat(wave + ripple))
            }, in: x)
        }
        x.strokePath(); x.restoreGState()
        // 主街是两道边，像刻出来的槽，槽里头没有水。
        let streets = SRPassportSurvivalTown.streets.map { Self.ease($0).map(road.place) }
        x.setStrokeColor(Kit.rgb(255, 0, 0, 0.62)); x.setLineWidth(w * 0.0082); for s in streets { Kit.trace(s, in: x) }; x.strokePath()
        x.setBlendMode(.normal); x.setStrokeColor(Self.black); x.setLineWidth(max(0.5, w * 0.0082 - 1.3)); for s in streets { Kit.trace(s, in: x) }; x.strokePath()
        x.setBlendMode(.plusLighter); x.setStrokeColor(Kit.rgb(255, 0, 0, 0.95)); x.setLineWidth(0.8); for s in SRPassportSurvivalTown.shore { Kit.trace(Self.ease(s).map(road.place), in: x) }; x.strokePath()
        fade(0.77, 0.86, 0.78, in: x); x.restoreGState()
    }
    /// 满页的小图标，算在街那个通道里。
    func marks(in x: CGContext) {
        let seal = CGPoint(x: Fig.seal.x * w, y: Fig.seal.y * h)
        x.setFillColor(Kit.rgb(255, 0, 0, 0.31))
        Fig.marks(spread.page, keep: { p in !(p.y > 0 && (p.x < w * 0.45 && p.y > h * 0.1 && p.y < h * 0.76 || p.y > h * 0.83 || p.x > w * 0.85 && p.y > h * 0.6 || hypot(p.x - seal.x, p.y - seal.y) < (Fig.seal.r + 0.012) * w)) }) { isPaw, p, z in
            if isPaw { Fig.paw(p, z, in: x) } else { Fig.die(p, z, in: x) }
        }
    }

    // MARK: 发光的

    /// 路线是一道光，红；掷过骰子的三站是一颗骰子，数字算蓝。
    func route(in x: CGContext) {
        guard let road else { return }
        x.saveGState(); x.setStrokeColor(Self.red); x.setLineWidth(max(2 * hair, 1.15)); Kit.trace(road.path, in: x); x.strokePath(); x.setBlendMode(.normal)
        for (i, p) in road.stops.enumerated() {
            guard let value = spread.roll(at: i, of: road.stops.count) else {
                let r = w * 0.0062
                x.setFillColor(Self.black); Kit.dot(p, r + 1.5, in: x); x.setFillColor(Self.red); Kit.dot(p, r, in: x)
                if i == 0 { x.setFillColor(Self.black); Kit.dot(p, r * 0.5, in: x) }
                continue
            }
            let r = w * 0.0225
            for (size, color) in [(r + 1.6, Self.black), (r, Self.red)] { x.setFillColor(color); Kit.trace(Fig.hexagon(p, size), close: true, in: x); x.fillPath() }
            Kit.write(String(value), r * 1.06, Kit.bold, Self.blue, at: CGPoint(x: p.x, y: p.y + r * 0.385), align: 0.5, in: x)
        }
        x.restoreGState()
    }
    /// 荧光墨的印。没有站就没有。
    func seal(_ side: CGFloat) -> CGImage? {
        spread.content.stops.last.map { Fig.stamp(stop: $0.name, date: spread.content.date, route: spread.content.title, ink: Self.green, seed: spread.seed, side: side, scale: spread.scale) }
    }
    func stamp(_ image: CGImage, in x: CGContext) {
        let z = Fig.seal.r * 2 * w / 0.96
        Kit.put(image, CGRect(x: Fig.seal.x * w - z / 2, y: Fig.seal.y * h - z / 2, width: z, height: z), in: x)
    }
    /// 前面几页的章是磨白刻上去的，不发光。
    func visas(_ i: Int, _ upper: Bool, in x: CGContext) {
        for v in spread.visas where v.spread == i && v.upper == upper {
            let image = Fig.stamp(stop: v.name, date: spread.content.date, route: spread.content.title, ink: Self.blue, seed: v.seed, side: v.side, scale: spread.scale)
            x.saveGState(); x.translateBy(x: v.at.x, y: v.at.y); x.rotate(by: v.turn); x.setAlpha(v.alpha * 0.55)
            Kit.put(image, CGRect(x: -v.side / 2, y: -v.side / 2, width: v.side, height: v.side), in: x); x.restoreGState()
        }
    }
    /// 刻出来的口袋：三边一道细线，口子亮一点，正中一个拇指槽。r 是口袋的里口。
    static func pocket(_ r: CGRect, _ color: (Double) -> CGColor, hair: CGFloat, in x: CGContext) {
        let n = min(9, r.width * 0.16), m = r.midX, c = min(4, r.width * 0.08)
        x.setStrokeColor(color(0.42)); x.setLineWidth(max(hair, 0.5))
        x.move(to: CGPoint(x: r.minX, y: r.minY)); x.addLine(to: CGPoint(x: r.minX, y: r.maxY - c)); x.addQuadCurve(to: CGPoint(x: r.minX + c, y: r.maxY), control: CGPoint(x: r.minX, y: r.maxY))
        x.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY)); x.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY - c), control: CGPoint(x: r.maxX, y: r.maxY)); x.addLine(to: CGPoint(x: r.maxX, y: r.minY)); x.strokePath()
        x.setStrokeColor(color(0.95)); x.setLineWidth(max(1.4 * hair, 0.7))
        x.move(to: CGPoint(x: r.minX, y: r.minY)); x.addLine(to: CGPoint(x: m - n, y: r.minY)); x.addQuadCurve(to: CGPoint(x: m, y: r.minY + n * 0.7), control: CGPoint(x: m - n * 0.8, y: r.minY + n * 0.7))
        x.addQuadCurve(to: CGPoint(x: m + n, y: r.minY), control: CGPoint(x: m + n * 0.8, y: r.minY + n * 0.7)); x.addLine(to: CGPoint(x: r.maxX, y: r.minY)); x.strokePath()
    }
}

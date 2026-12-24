import CoreGraphics
import Foundation

/// 纸本清点用的东西：米白边的照片、带齿孔的小邮票、铅笔拓印的道具、撕过边的纸条、墨印的骰子。
enum SRPassportPaperThings {
    private typealias Kit = SRPassportPaperKit
    private typealias Tone = SIMD3<Double>

    static func print(_ photo: CGImage, _ size: CGSize, _ W: Double, _ scale: Double) -> CGImage {
        let w = Double(size.width), h = Double(size.height), c = Kit.canvas(w, h, scale), r = CGRect(x: 0, y: 0, width: w, height: h).insetBy(dx: W * 0.025, dy: W * 0.025)
        c.setFillColor(Kit.rgb(240, 235, 229)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        Kit.photo(c, photo, r)
        Kit.stroke(c, CGPath(rect: r, transform: nil), Kit.rgb(40, 30, 50, 0.18), 0.5)
        return c.makeImage()!
    }

    /// 一站的小邮票。只有最后一站放得大，才写站名和第几站。
    static func stub(_ t: SRPassportContent, _ index: Int, _ size: CGSize, _ scale: Double, _ seed: Int) -> CGImage {
        let w = Double(size.width), h = Double(size.height), c = Kit.canvas(w, h, scale), stop = t.stops[index], dice = Kit.rng(seed + index * 31), e = w * 0.1
        let isFull = index == t.stops.count - 1 && w > 118, r = CGRect(x: e, y: e, width: w - e * 2, height: h - e * 2 - (isFull ? h * 0.13 : 0))
        c.setFillColor(Kit.rgb(243, 234, 212)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        if let photo = stop.photo { Kit.photo(c, photo, r) } else { Kit.nameCard(c, stop.name, r, index, paper: true) }
        c.setFillColor(Kit.rgb(196, 150, 84, 0.2)); c.fill(r)
        let noise = Kit.Noise(dice, 128), bytes = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
        Kit.shade(c) { x, y in
            let at = y * row + x * 4, u = Double(x), v = Double(y), k = (noise(u * 0.8, v * 0.11) + noise(u * 0.13, v * 0.8) - 1) * 15 + (SRPassportStardustInk.hash(u, v) - 0.5) * 7
            return SIMD4((Tone(Double(bytes[at]), Double(bytes[at + 1]), Double(bytes[at + 2])) + Tone(repeating: k)) / 255, 1)
        }
        if isFull {
            let y = h - e - h * 0.058, z = h * 0.062, ink = Kit.rgb(74, 42, 32), number = String(index + 1), room = w - e * 2 - Kit.width(number, z, .serif) - z * 0.6
            Kit.write(c, number, w - e, y, z, .serif, ink, align: 1)
            Kit.block(c, stop.name, e, y, z, least: z * 0.6, .serif, ink, max: room, leading: 1.1)
        }
        // 齿孔最后打，上面的颗粒才不会把孔填回去
        c.setBlendMode(.destinationOut)
        let across = 11, down = Int((11 * h / w).rounded()), hole = w / 11 * 0.29
        for i in 0...across { for y in [0, h] { Kit.fill(c, Kit.ring(Double(i) * w / Double(across), y, hole), Kit.rgb(0, 0, 0)) } }
        for i in 0...down { for x in [0, w] { Kit.fill(c, Kit.ring(x, Double(i) * h / Double(down), hole), Kit.rgb(0, 0, 0)) } }
        return c.makeImage()!
    }

    /// 撕过边的一块纸，边长 side 的方画布正中，宽高是 w、h。只有形状。
    private static func scrap(_ side: Double, _ w: Double, _ h: Double, _ rag: Double, _ scale: Double, _ dice: Kit.Dice) -> CGContext {
        let c = Kit.canvas(side, side, scale), noise = Kit.Noise(dice, 64), a = (side - w) / 2, b = (side - h) / 2, corners = [(a, b), (a + w, b), (a + w, b + h), (a, b + h)], steps = max(2, Int(side * scale / 3))
        var edge: [CGPoint] = []
        for k in 0..<4 {
            let (ax, ay) = corners[k], (bx, by) = corners[(k + 1) % 4], long = hypot(bx - ax, by - ay), nx = (by - ay) / long, ny = (ax - bx) / long, row = Double(k + 1) * 7
            for i in 0..<steps {
                let u = Double(i) / Double(steps), slow = (noise(u * 5, row) - 0.5) * 0.02, torn = (noise(u * 46, row + 3) - 0.5) * 0.016 + (noise(u * 150, row + 5) - 0.5) * 0.008, d = (slow + torn * rag) * side
                edge.append(CGPoint(x: ax + (bx - ax) * u + nx * d, y: ay + (by - ay) * u + ny * d))
            }
        }
        Kit.fill(c, Kit.line(edge, closed: true), Kit.rgb(255, 255, 255))
        return c
    }

    /// 道具是薄纸上的铅笔拓印：轮廓磨得重，外面一圈留白。没有图就写名字。
    static func rubbing(_ item: SRPassportContent.Item, _ side: Double, _ scale: Double, _ seed: Int) -> CGImage {
        let dice = Kit.rng(Kit.seed(item.name) &+ seed), c = scrap(side, side * 0.9, side * 0.86, 1, scale, dice), n = c.width, shape = Kit.alpha(c), art = Kit.canvas(side, side, scale)
        if let picture = item.picture {
            let k = side * 0.76 / Double(max(picture.width, picture.height)), w = Double(picture.width) * k, h = Double(picture.height) * k
            Kit.picture(art, picture, CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
        let from = art.data!.assumingMemoryBound(to: UInt8.self), row = art.bytesPerRow, a = Kit.alpha(art)
        var l = a, low = 1.0, high = 0.0
        for i in l.indices where a[i] > 0.01 {
            let at = i / n * row + i % n * 4
            l[i] = (Double(from[at]) * 0.3 + Double(from[at + 1]) * 0.59 + Double(from[at + 2]) * 0.11) / 255 / a[i]
            if a[i] > 0.9 { low = min(low, l[i]); high = max(high, l[i]) }
        }
        for i in l.indices { l[i] = a[i] > 0.01 ? Kit.clamp((l[i] - low) / (high - low + 0.01)) : 0 }
        let coarse = Kit.Noise(dice, 64), fine = Kit.Noise(dice, 128), k = 512 / Double(n), step = max(1, Int((Double(n) / 220).rounded())), reach = Int((Double(n) * 0.016).rounded())
        func at(_ g: [Double], _ x: Int, _ y: Int) -> Double { x >= 0 && y >= 0 && x < n && y < n ? g[y * n + x] : 0 }
        Kit.shade(c) { x, y in
            let i = y * n + x, u = Double(x) * k, v = Double(y) * k, fx = Double(x) / Double(n), fy = Double(y) / Double(n)
            if shape[i] == 0 { return .zero }
            let along = u + v * 1.35, across = u * 0.8 - v * 0.6
            let fibre = fine(u * 0.9, v * 0.13) * 0.5 + fine(u * 0.16, v * 0.8 + 40) * 0.5, grain = fine(u * 0.52, v * 0.52), big = coarse(u / 90, v / 90)
            let strokes = fine(along * 0.012, across * 0.34) * 0.6 + fine(along * 0.03 + 7, across * 0.9) * 0.4, press = coarse(across / 46, (u + v) / 300)
            let gx = at(l, x + step, y) - at(l, x - step, y), gy = at(l, x, y + step) - at(l, x, y - step), ax = at(a, x + step, y) - at(a, x - step, y), ay = at(a, x, y + step) - at(a, x, y - step)
            let line = Kit.clamp(hypot(gx, gy) * 1.5 + hypot(ax, ay) * 0.9)
            var halo = 0.0
            if a[i] < 0.3 { for (p, q) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1)] { halo = max(halo, at(a, x + p * reach, y + q * reach)) } }
            let body = a[i] > 0.3 ? 0.34 + 0.4 * (1 - l[i]) : 0.4 * (1 - halo * 0.88), tone = body * (0.5 + press * 0.85) + line * 0.62
            let mark = Kit.smooth(-0.16, 0.16, tone - (grain + strokes) * 0.506 - 0.02)
            let inside = min(fx - 0.05, 0.95 - fx, (fy - 0.07) * 1.1, (0.93 - fy) * 1.1), edge = Kit.smooth(0, 0.1, inside + (strokes - 0.5) * 0.13 + (press - 0.5) * 0.05)
            let paper = Tone(234, 226, 204) * (0.93 + fibre * 0.1 - Kit.smooth(0.6, 1, big) * 0.05), pencil = min(0.88, max(0, mark * edge * (0.5 + tone * 0.5) + tone * edge * 0.12))
            // 没有图就只留纸，名字写上去才看得清
            let c = item.picture == nil ? paper : paper + (Tone(58, 57, 62) - paper) * pencil
            return SIMD4(c / 255, shape[i])
        }
        if item.picture == nil { Kit.block(c, item.name, side / 2, side / 2, side * 0.2, least: side * 0.12, .kai, Kit.rgb(58, 57, 62), max: side * 0.72, lines: 4, align: 0.5) }
        return c.makeImage()!
    }

    /// 清点下面那页的上半：一张纸条和掷出的点数。下半留给道具。
    static func found(_ c: CGContext, _ t: SRPassportContent, _ W: Double, _ H: Double, _ scale: Double, _ seed: Int, _ ink: SIMD3<Double>) {
        let pad = W * 0.055, w = W - pad * 2, h = H - pad * 2, dice = Kit.rng(seed + 41), color = Kit.rgb(ink.x * 255, ink.y * 255, ink.z * 255)
        // 没掷过骰子时道具会占满整页，只有四样以上才空得出上半
        let hasSlip = !t.echo.isEmpty && (!t.dice.isEmpty || t.items.isEmpty || t.items.count > 3)
        if hasSlip {
            let wide = w * (t.dice.isEmpty ? 0.8 : 0.62), tall = h * 0.34, lead = 23.0 / 15.5
            let f = Kit.fit(t.echo, min(15.5, h * 0.0674), least: W * 0.027, .kai, max: wide - 30, lines: max(2, Int((tall - W * 0.05) / (W * 0.027 * 1.2 * lead)))), high = Double(f.rows.count) * f.size * lead + W * 0.05
            let side = max(wide, high), paper = scrap(side, wide - 2, high - 2, 1, scale, Kit.rng(seed + 9)), shape = Kit.alpha(paper), n = paper.width, fine = Kit.Noise(Kit.rng(seed + 10), 128), coarse = Kit.Noise(Kit.rng(seed + 11), 64), k = 2.4 / scale
            Kit.shade(paper) { x, y in
                let u = Double(x) * k, v = Double(y) * k, m = 0.94 + fine(u * 0.9, v * 0.12) * 0.05 + fine(u * 0.15, v * 0.8 + 9) * 0.05 - Kit.smooth(0.6, 1, coarse(u / 80, v / 80)) * 0.06
                return SIMD4(Tone(240, 231, 207) * (m / 255), shape[y * n + x])
            }
            Kit.keep(c) {
                c.translateBy(x: pad + wide / 2, y: pad + high / 2); c.rotate(by: -1.5 * .pi / 180)
                Kit.keep(c) { Kit.lift(c, 2.2, scale); Kit.picture(c, paper.makeImage()!, CGRect(x: -side / 2, y: -side / 2, width: side, height: side)) }
                for (i, row) in f.rows.enumerated() { Kit.write(c, row, 15 - wide / 2, (Double(i) - Double(f.rows.count - 1) / 2) * f.size * lead, f.size, .kai, color) }
            }
        }
        // 骰子一颗错一颗往下排；多了就缩小，不压到道具
        let n = Double(t.dice.count), room = t.items.isEmpty ? h : h * 0.36, z = min(54, w * 0.34 / (n > 1 ? 1.7 : 1), room / (1 + max(0, n - 1) * 0.44)), x0 = hasSlip ? pad + w * 0.66 : pad + w / 2 - z * (n > 1 ? 0.91 : 0.5)
        for (i, v) in t.dice.enumerated() {
            Kit.keep(c) {
                c.translateBy(x: x0 + (i % 2 == 1 ? z * 0.82 : 0) + z / 2, y: pad - 2 + Double(i) * z * 0.44 + z / 2); c.rotate(by: (dice() - 0.5) * 26 * .pi / 180)
                Kit.picture(c, die(v, z, scale, seed + i, ink), CGRect(x: -z / 2, y: -z / 2, width: z, height: z))
            }
        }
    }

    /// 掷出的点数：盖上去的一枚小印，墨有浓淡。
    private static func die(_ v: Int, _ side: Double, _ scale: Double, _ seed: Int, _ ink: SIMD3<Double>) -> CGImage {
        let c = Kit.canvas(side, side, scale), m = side / 2, black = Kit.rgb(0, 0, 0), rim = Kit.hexagon.map { CGPoint(x: m + $0.x * side * 0.43, y: m + $0.y * side * 0.43) }
        let face = [0, 2, 4].map { CGPoint(x: m + Kit.hexagon[$0].x * side * 0.258, y: m + Kit.hexagon[$0].y * side * 0.258) }
        c.setLineJoin(.round)
        Kit.stroke(c, Kit.line(rim, closed: true), black, side * 0.036); Kit.stroke(c, Kit.line(face, closed: true), black, side * 0.022)
        for (i, p) in face.enumerated() { for j in [i * 2, i * 2 + 1, i * 2 + 5] { Kit.stroke(c, Kit.line([p, rim[j % 6]]), black, side * 0.016) } }
        Kit.keep(c) { c.setBlendMode(.destinationOut); Kit.fill(c, Kit.ring(m, side * 0.53, side * 0.22), black) }
        Kit.write(c, String(v), m, side * 0.545, side * 0.36, .black, black, align: 0.5)
        let shape = Kit.alpha(c), n = c.width, dice = Kit.rng(seed), coarse = Kit.Noise(dice, 64), fine = Kit.Noise(dice, 128), k = 160 / Double(n)
        Kit.shade(c) { x, y in
            let u = Double(x) * k, w = Double(y) * k, wear = (0.68 + coarse(u / 26, w / 26) * 0.4) * (1 - Kit.smooth(0.72, 0.84, fine(u * 0.55, w * 0.55)))
            return SIMD4(ink, shape[y * n + x] * wear)
        }
        return c.makeImage()!
    }
}

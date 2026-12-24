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
        if let photo = stop.image { Kit.photo(c, photo, r) } else { Kit.nameCard(c, stop.name, r, index, paper: true) }
        c.setFillColor(Kit.rgb(196, 150, 84, 0.2)); c.fill(r)
        grain(c, dice)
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

    /// 一站一枚的大邮票，画面照旧票那样上一层暖色，四边打孔。没有图就把站名印满。
    static func postage(_ image: CGImage?, _ name: String, _ size: CGSize, _ W: Double, _ scale: Double, _ seed: Int, _ index: Int) -> CGImage {
        let w = Double(size.width), h = Double(size.height), c = Kit.canvas(w, h, scale), e = W * 0.026, r = CGRect(x: e, y: e, width: w - e * 2, height: h - e * 2), dice = Kit.rng(seed)
        c.setFillColor(Kit.rgb(243, 234, 212)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        if let image { Kit.photo(c, image, r) } else { Kit.nameCard(c, name, r, index, paper: true) }
        c.setFillColor(Kit.rgb(196, 150, 84, 0.16)); c.fill(r)
        Kit.stroke(c, CGPath(rect: r, transform: nil), Kit.rgb(74, 42, 32, 0.45), 0.6)
        grain(c, dice)
        // 孔最后打，上面的颗粒才不会把孔填回去；四个角各是一个整孔
        c.setBlendMode(.destinationOut)
        let across = max(4, Int((w / (W * 0.03)).rounded())), down = max(4, Int((h / (W * 0.03)).rounded())), hole = W * 0.0088
        for i in 0...across { for y in [0, h] { Kit.fill(c, Kit.ring(Double(i) * w / Double(across), y, hole), Kit.rgb(0, 0, 0)) } }
        for i in 0...down { for x in [0, w] { Kit.fill(c, Kit.ring(x, Double(i) * h / Double(down), hole), Kit.rgb(0, 0, 0)) } }
        return c.makeImage()!
    }
    /// 照纸的纹路抖一下深浅。
    private static func grain(_ c: CGContext, _ dice: Kit.Dice) {
        let noise = Kit.Noise(dice, 128), bytes = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
        Kit.shade(c) { x, y in
            let at = y * row + x * 4, u = Double(x), v = Double(y), k = (noise(u * 0.8, v * 0.11) + noise(u * 0.13, v * 0.8) - 1) * 15 + (SRPassportStardustInk.hash(u, v) - 0.5) * 7
            return SIMD4((Tone(Double(bytes[at]), Double(bytes[at + 1]), Double(bytes[at + 2])) + Tone(repeating: k)) / 255, 1)
        }
    }

    /// 没有图的东西：一枚牛皮纸吊牌，切掉两个角，孔里穿着线，名字用楷体写全。
    static func label(_ name: String, _ size: CGSize, _ scale: Double, _ seed: Int) -> CGImage {
        let w = Double(size.width), h = Double(size.height), c = Kit.canvas(w, h, scale), q = h * 0.2, x = w * 0.075, brown = Kit.rgb(96, 62, 34)
        let edge = Kit.line([CGPoint(x: q, y: 0), CGPoint(x: w, y: 0), CGPoint(x: w, y: h), CGPoint(x: q, y: h), CGPoint(x: 0, y: h - q), CGPoint(x: 0, y: q)], closed: true)
        c.setFillColor(Kit.rgb(226, 203, 160)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        grain(c, Kit.rng(Kit.seed(name) &+ seed))
        Kit.stroke(c, edge, brown.copy(alpha: 0.6)!, max(1, h * 0.025))
        Kit.lines(c, name, SRPassportPlaces.label(width: w, height: h), h * 0.28, .kai, Kit.rgb(52, 34, 20), align: 0.5)
        Kit.keep(c) {
            let outside = CGMutablePath()
            outside.addRect(CGRect(x: -1, y: -1, width: w + 2, height: h + 2)); outside.addPath(edge)
            c.setBlendMode(.destinationOut); Kit.fill(c, outside, Kit.rgb(0, 0, 0), evenOdd: true); Kit.fill(c, Kit.ring(x, h / 2, h * 0.055), Kit.rgb(0, 0, 0))
        }
        Kit.stroke(c, Kit.ring(x, h / 2, h * 0.075), brown, max(0.8, h * 0.03))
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

    /// 道具是薄纸上的铅笔拓印：轮廓磨得重，外面一圈留白。没有图的走 label。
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
            return SIMD4((paper + (Tone(58, 57, 62) - paper) * pencil) / 255, shape[i])
        }
        return c.makeImage()!
    }

    /// 清点下面那页：最后一条线索写在撕下来的纸条上，旁边是掷出的点数，底下是结局那句话。
    static func found(_ c: CGContext, _ t: SRPassportContent, _ g: SRPassportNotes, _ W: Double, _ scale: Double, _ seed: Int, _ ink: SIMD3<Double>) {
        let color = Kit.rgb(ink.x * 255, ink.y * 255, ink.z * 255), dice = Kit.rng(seed + 41), lead = 23.0 / 15.5
        if let b = g.slip {
            let set = SRPassportPlaces.rows(t.clue, width: b.width - W * 0.085, height: b.height - W * 0.055, most: W * (g.dice.isEmpty ? 0.052 : 0.043), lead: lead), wide = b.width, high = min(b.height, Double(set.rows.count) * set.size * lead + W * 0.055)
            let side = max(wide, high), paper = scrap(side, wide - 2, high - 2, 1, scale, Kit.rng(seed + 9)), shape = Kit.alpha(paper), n = paper.width, fine = Kit.Noise(Kit.rng(seed + 10), 128), coarse = Kit.Noise(Kit.rng(seed + 11), 64), k = 2.4 / scale
            Kit.shade(paper) { x, y in
                let u = Double(x) * k, v = Double(y) * k, m = 0.94 + fine(u * 0.9, v * 0.12) * 0.05 + fine(u * 0.15, v * 0.8 + 9) * 0.05 - Kit.smooth(0.6, 1, coarse(u / 80, v / 80)) * 0.06
                return SIMD4(Tone(240, 231, 207) * (m / 255), shape[y * n + x])
            }
            Kit.keep(c) {
                c.translateBy(x: b.midX, y: b.midY); c.rotate(by: -1.5 * .pi / 180)
                Kit.keep(c) { Kit.lift(c, 2.2, scale); Kit.picture(c, paper.makeImage()!, CGRect(x: -side / 2, y: -side / 2, width: side, height: side)) }
                for (i, row) in set.rows.enumerated() { Kit.write(c, row, W * 0.0425 - wide / 2, (Double(i) - Double(set.rows.count - 1) / 2) * set.size * lead, set.size, .kai, color) }
            }
        }
        for (i, b) in g.dice.enumerated() {
            Kit.keep(c) {
                c.translateBy(x: b.midX, y: b.midY); c.rotate(by: (dice() - 0.5) * 26 * .pi / 180)
                Kit.picture(c, die(t.dice[i], b.width, scale, seed + i, ink), CGRect(x: -b.width / 2, y: -b.width / 2, width: b.width, height: b.width))
            }
        }
        if let b = g.said { Kit.lines(c, t.closing, b, W * 0.05, .medium, color, lead: 1.4) }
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

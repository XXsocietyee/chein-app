import CoreGraphics
import Foundation

/// 星尘清点用的东西：拉丝银板、磁扣、蚀刻的道具、刻字的条、印上去的骰子。
enum SRPassportStardustThings {
    private typealias Kit = SRPassportPaperKit

    /// 一块拉丝银板，四边留 0.021 W，顶上一颗磁扣；里面画什么由 body 定。
    static func plate(_ size: CGSize, _ W: Double, _ scale: Double, _ seed: Int, _ body: (CGContext, CGRect) -> Void) -> CGImage {
        let w = Double(size.width), h = Double(size.height), b = W * 0.021, c = Kit.canvas(w, h, scale)
        silver(c, w, h, W * 0.008, 0.55, scale, seed, [0xDFE4EF, 0xB4BCCF, 0xE9EDF6, 0xA3ABC2, 0xCDD3E2])
        let r = CGRect(x: b, y: b, width: w - b * 2, height: h - b * 2)
        body(c, r)
        Kit.stroke(c, CGPath(rect: r.insetBy(dx: -0.2, dy: -0.2), transform: nil), Kit.rgb(16, 20, 48, 0.55), 0.6)
        Kit.stroke(c, Kit.line([CGPoint(x: b - 0.7, y: h - b + 0.8), CGPoint(x: w - b + 0.8, y: h - b + 0.8), CGPoint(x: w - b + 0.8, y: b - 0.7)]), Kit.rgb(255, 255, 255, 0.5), 0.6)
        pin(c, w / 2, b * 1.02, min(W * 0.0205, w * 0.08), scale)
        return c.makeImage()!
    }

    /// 银板的底：斜着几段亮暗，一根根横的拉丝，左上亮边、右下暗边。
    private static func silver(_ c: CGContext, _ w: Double, _ h: Double, _ round: Double, _ gap: Double, _ scale: Double, _ seed: Int, _ tones: [UInt32]) {
        let dice = Kit.rng(seed), edge = CGPath(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerWidth: round, cornerHeight: round, transform: nil)
        c.addPath(edge); c.clip()
        let stops = zip([0, 0.28, 0.5, 0.72, 1], tones).map { ($0, Kit.rgb(Double($1 >> 16), Double($1 >> 8 & 255), Double($1 & 255))) }
        c.drawLinearGradient(Kit.gradient(stops), start: .zero, end: CGPoint(x: w, y: h), options: [])
        for _ in 0..<Int(h / gap) {
            let color = dice() < 0.5 ? Kit.rgb(255, 255, 255, 0.16) : Kit.rgb(40, 48, 80, 0.10), y = dice() * h
            Kit.stroke(c, Kit.line([CGPoint(x: 0, y: y), CGPoint(x: w, y: y)]), color, 1 / scale)
        }
        Kit.stroke(c, CGPath(roundedRect: CGRect(x: 0.4, y: 0.4, width: w - 0.8, height: h - 0.8), cornerWidth: round, cornerHeight: round, transform: nil), Kit.rgb(255, 255, 255, 0.85), 0.9)
        Kit.stroke(c, Kit.line([CGPoint(x: w - 0.4, y: 3), CGPoint(x: w - 0.4, y: h - 0.4), CGPoint(x: 3, y: h - 0.4)]), Kit.rgb(30, 36, 70, 0.35), 0.9)
    }

    /// 磨过的圆头钉：亮暗绕着圈走。
    static func pin(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ scale: Double) {
        Kit.keep(c) { Kit.shadow(c, 1.3, 2, 3.4, Kit.rgb(8, 10, 34, 0.75), scale); Kit.fill(c, Kit.ring(x, y, r), Kit.rgb(142, 150, 173)) }
        for (q, tones) in [(r, [246.0, 150, 96, 172, 226, 120, 84, 160, 246]), (r * 0.8, [255, 196, 120, 190, 244, 150, 110, 190, 255])] {
            Kit.keep(c) {
                c.addPath(Kit.ring(x, y, q)); c.clip()
                // 一小片一小片拼成一圈，关掉抗锯齿才没有缝
                c.setShouldAntialias(false)
                for i in 0..<120 {
                    let at = Double(i) / 15, k = Int(at), l = Kit.mix(tones[k], tones[k + 1], at - Double(k)), from = Double(i) / 120 * Kit.turn - 2.2, to = from + Kit.turn / 120, far = q * 1.1
                    Kit.fill(c, Kit.line([CGPoint(x: x, y: y), CGPoint(x: x + cos(from) * far, y: y + sin(from) * far), CGPoint(x: x + cos(to) * far, y: y + sin(to) * far)], closed: true), Kit.rgb(l, min(255, l + 4), min(255, l + 14)))
                }
            }
        }
        for q in [0.8, 0.3] { Kit.stroke(c, Kit.ring(x, y, r * q), Kit.rgb(30, 36, 70, 0.4), 0.35) }
        Kit.fill(c, Kit.ring(x, y, r * 0.26), Kit.rgb(20, 24, 56, 0.72))
    }

    /// 道具蚀在深色板上，亮的地方是银；没有图就刻名字。
    static func etch(_ c: CGContext, _ item: SRPassportContent.Item, _ r: CGRect, _ scale: Double) {
        Kit.keep(c) {
            c.clip(to: r)
            c.drawRadialGradient(Kit.gradient([(0, Kit.rgb(39, 51, 110)), (1, Kit.rgb(13, 18, 50))]), startCenter: CGPoint(x: r.minX + r.width * 0.4, y: r.minY + r.height * 0.35), startRadius: 0,
                                 endCenter: CGPoint(x: r.midX, y: r.midY), endRadius: r.width * 0.8, options: .drawsAfterEndLocation)
            guard let picture = item.picture else {
                Kit.block(c, item.name, Double(r.midX), Double(r.midY), Double(r.width) * 0.2, least: Double(r.width) * 0.12, .semibold, Kit.rgb(244, 248, 255), max: Double(r.width) * 0.84, lines: 4, align: 0.5)
                return
            }
            let side = Double(min(r.width, r.height)) * 1.22 * 0.76, k = side / Double(max(picture.width, picture.height)), art = Kit.canvas(side, side, scale)
            let w = Double(picture.width) * k, h = Double(picture.height) * k
            Kit.picture(art, picture, CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
            let from = art.data!.assumingMemoryBound(to: UInt8.self), row = art.bytesPerRow, n = art.width
            func light(_ x: Int, _ y: Int) -> (l: Double, a: Double) {
                let at = y * row + x * 4, a = Double(from[at + 3]) / 255
                return a > 0.01 ? ((Double(from[at]) * 0.3 + Double(from[at + 1]) * 0.59 + Double(from[at + 2]) * 0.11) / 255 / a, a) : (0, 0)
            }
            var low = 1.0, high = 0.0
            for y in 0..<art.height { for x in 0..<n { let v = light(x, y); if v.a > 0.9 { low = min(low, v.l); high = max(high, v.l) } } }
            let silver = Kit.canvas(side, side, scale)
            Kit.shade(silver) { x, y in
                let v = light(x, y), lit = v.a * (0.42 + 0.6 * Kit.clamp((v.l - low) / (high - low + 0.01))), l = 0.31 + 0.56 * lit, u = pow(Kit.clamp((l - 0.30) / 0.60), 2.1)
                return SIMD4((88 + 156 * u) / 255, (102 + 146 * u) / 255, (158 + 97 * u) / 255, v.a * Kit.smooth(0.22, 0.58, l))
            }
            Kit.picture(c, silver.makeImage()!, CGRect(x: Double(r.midX) - side / 2, y: Double(r.midY) - side / 2 + Double(r.height) * 0.02, width: side, height: side))
        }
    }

    /// 清点下面那页的上半：一条刻字的银板和掷出的点数。下半留给道具。
    static func found(_ c: CGContext, _ t: SRPassportContent, _ W: Double, _ H: Double, _ scale: Double, _ seed: Int) {
        let p = W * 0.05, w = W - p * 2, h = H - p * 2, tall = h * (t.items.isEmpty ? 0.7 : 0.345), dice = Kit.rng(seed + 41)
        // 没掷过骰子时道具会占满整页，只有四样以上才空得出上半
        let hasStrip = !t.echo.isEmpty && (!t.dice.isEmpty || t.items.isEmpty || t.items.count > 3), wide = t.dice.isEmpty ? w : w * 0.60, z = W * 0.036
        if hasStrip {
            Kit.keep(c) {
                c.translateBy(x: p + wide / 2, y: p + tall / 2); c.rotate(by: -0.7 * .pi / 180)
                Kit.keep(c) { Kit.lift(c, 3, scale); c.setFillColor(Kit.rgb(188, 196, 215)); c.fill(CGRect(x: -wide / 2, y: -tall / 2, width: wide, height: tall)) }
                Kit.keep(c) {
                    c.translateBy(x: -wide / 2, y: -tall / 2)
                    silver(c, wide, tall, 3, 0.5, scale, seed + 9, [0xE3E8F3, 0xBCC4D7, 0xEEF1F8, 0xB1B9CF, 0xD5DBE9])
                    let room = wide - z * 3.7, f = Kit.fit(t.echo, W * 0.040, least: W * 0.028, .semibold, max: room, lines: max(2, Int(tall / (W * 0.034)))), lead = min(f.size * 1.45, (tall - 8) / Double(f.rows.count))
                    for (i, row) in f.rows.enumerated() {
                        let y = tall / 2 + (Double(i) - Double(f.rows.count - 1) / 2) * lead
                        Kit.write(c, row, wide / 2, y + 0.7, f.size, .semibold, Kit.rgb(255, 255, 255, 0.8), align: 0.5)
                        Kit.write(c, row, wide / 2, y, f.size, .semibold, Kit.rgb(22, 29, 72), align: 0.5)
                    }
                }
                for side in [-1.0, 1] { pin(c, side * (wide / 2 - z * 0.95), 0, z / 2, scale) }
            }
        }
        let n = Double(t.dice.count), room = hasStrip ? w * 0.355 : w, x0 = hasStrip ? p + w * 0.645 : p, g = min(tall, room / max(1, n))
        for (i, v) in t.dice.enumerated() {
            Kit.keep(c) {
                c.translateBy(x: x0 + room * (Double(i) + 0.5) / n, y: p + tall / 2 + (hasStrip ? (i % 2 == 1 ? 1 : -1) * min(tall * 0.13, (tall - g) / 2) : 0))
                c.rotate(by: (dice() - 0.5) * 14 * .pi / 180)
                hexagon(c, g, v)
            }
        }
    }

    /// 银墨印的六角，中间是掷出的那一面。
    private static func hexagon(_ c: CGContext, _ g: Double, _ v: Int) {
        let z = g * 0.46, silver = Kit.rgb(232, 236, 248), rim = Kit.hexagon.map { CGPoint(x: $0.x * z, y: $0.y * z) }, face = [(0, -0.62), (0.54, 0.31), (-0.54, 0.31)].map { CGPoint(x: $0.0 * z * 1.12, y: $0.1 * z * 1.12) }
        c.setLineJoin(.round)
        Kit.stroke(c, Kit.line(rim, closed: true), silver, max(1, g * 0.028))
        let inner = CGMutablePath()
        inner.addPath(Kit.line(face, closed: true))
        for (i, p) in face.enumerated() { for j in [i * 2 + 5, i * 2, i * 2 + 1] { inner.addPath(Kit.line([p, rim[j % 6]])) } }
        Kit.stroke(c, inner, silver.copy(alpha: 0.55)!, max(0.7, g * 0.015))
        Kit.write(c, String(v), 0, z * 0.05, z * 0.62, .black, silver, align: 0.5)
    }
}

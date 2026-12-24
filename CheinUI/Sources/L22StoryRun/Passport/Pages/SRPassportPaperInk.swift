import CoreGraphics
import Foundation

/// 纸本印在纸上的东西：纸色、波浪、扭索花、小图标、路线、骰子的钢印，还有封皮。
enum SRPassportPaperInk {
    private typealias Kit = SRPassportPaperKit
    private typealias Tone = SIMD3<Double>

    private static func hair(_ w: Double, _ scale: Double) -> Double { max(0.8 / scale, w) }

    // MARK: 纸

    private static let tints: [(x: Double, y: Double, tone: SIMD3<Double>)] = [
        (0, 0.96, Tone(214, 205, 246)), (0, 0.5, Tone(216, 209, 249)), (0.02, 0.06, Tone(224, 232, 248)), (0.2, 0.46, Tone(209, 226, 247)), (0.46, 0.45, Tone(207, 230, 247)), (0.5, 0.92, Tone(204, 222, 245)),
        (0.7, 0.42, Tone(214, 245, 239)), (0.97, 0.5, Tone(234, 246, 230)), (0.96, 0.95, Tone(221, 246, 234)), (0.97, 0.04, Tone(248, 235, 223)), (0.8, 0.06, Tone(239, 241, 230))
    ]

    /// 一片连着的淡虹彩：取色点按远近揉在一起。上面那面再浅一点。
    static func sheet(_ c: CGContext, _ W: Double, _ H: Double, _ scale: Double, _ up: Bool) {
        let columns = 49, rows = 31
        let grid = (0..<columns * rows).map { i -> Tone in
            let u = Double(i % columns) / 48, v = Double(i / columns) / 30, y = up ? 0.9 + (v - 1) * 0.86 : v
            var sum = Tone.zero, all = 0.0
            for t in tints {
                let a = (u - t.x) * 1.25, b = y - t.y, k = exp(-(a * a + b * b) * 12) + 1e-5
                sum += t.tone * k; all += k
            }
            sum /= all * 255
            return up ? sum + (Tone(repeating: 1) - sum) * 0.12 : sum
        }
        Kit.shade(c) { px, py in
            let x = min(47.999, (Double(px) + 0.5) / scale / W * 48), y = min(29.999, (Double(py) + 0.5) / scale / H * 30), i = Int(x), j = Int(y), at = j * columns + i, u = x - Double(i), v = y - Double(j)
            let top = grid[at] + (grid[at + 1] - grid[at]) * u, low = grid[at + columns] + (grid[at + columns + 1] - grid[at + columns]) * u
            // 一点点抖动，浅色过渡不出色带
            return SIMD4(top + (low - top) * v + Tone(repeating: (SRPassportStardustInk.hash(Double(px), Double(py)) - 0.5) / 255), 1)
        }
    }

    /// 中缝暗一线，外面两个角是圆的。
    static func spine(_ c: CGContext, _ W: Double, _ H: Double, _ scale: Double, _ up: Bool) -> CGImage {
        let from = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
        Kit.shade(c) { px, py in
            let at = py * row + px * 4, y = (Double(py) + 0.5) / scale, deep = (up ? H - y : y) / W
            let k = 1 - 0.30 * exp(-deep / 0.007) - 0.10 * exp(-deep / 0.034)
            return SIMD4(Tone(Double(from[at]), Double(from[at + 1]), Double(from[at + 2])) * (k / 255), SRPassportStardustInk.corner((Double(px) + 0.5) / scale - W / 2, deep * W, W / 2, H, W * 0.03, scale))
        }
        return c.makeImage()!
    }

    // MARK: 线

    /// 先画线，再拿渐变把线染上颜色。
    private static func dyed(_ c: CGContext, _ path: CGPath, _ width: Double, _ dye: () -> Void) {
        Kit.layer(c) {
            Kit.keep(c) { c.setLineJoin(.round); Kit.stroke(c, path, Kit.rgb(0, 0, 0), width) }
            c.setBlendMode(.sourceIn)
            dye()
        }
    }

    /// 满页横着的细波浪，像等高线，挨着的几条疏密会变，一根都不断。
    static func waves(_ c: CGContext, _ W: Double, _ H: Double, _ scale: Double, _ seed: Int, _ colors: CGGradient, from: CGPoint, to: CGPoint) {
        dyed(c, wavePath(W, H, seed), hair(0.34, scale)) { c.drawLinearGradient(colors, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]) }
    }

    private static func wavePath(_ W: Double, _ H: Double, _ seed: Int) -> CGPath {
        let field = Kit.Noise(Kit.rng(seed)), path = CGMutablePath()
        for y in stride(from: -H - W * 0.06, to: H + W * 0.06, by: W * 0.008) {
            Kit.smoothLine(path, stride(from: -4, through: W + 5, by: W / 72).map { x -> CGPoint in
                let u = x / W, v = y / W, big = field(u * 2.7 + 3, v * 6.5) - 0.5, small = field(u * 6.5 + 11, v * 15 + 5) - 0.5
                return CGPoint(x: x, y: y + W * (big * 0.046 + small * 0.0155))
            })
        }
        return path
    }

    /// 扭索花：一支笔不抬，26 瓣画一圈。一层套一层都是同一条式子换个系数。
    static func rose(_ c: CGContext, _ x: Double, _ y: Double, _ r0: Double, _ r: Double, _ scale: Double) {
        func pen(_ path: CGPath, _ a: Double, _ b: Double, _ tone: (Double, Double, Double)) {
            let colors = Kit.gradient([(0, a), (0.5, a * 0.8), (1, b)].map { ($0.0, Kit.rgb(tone.0, tone.1, tone.2, $0.1)) }), at = CGPoint(x: x, y: y)
            dyed(c, path, hair(0.32, scale)) { c.drawRadialGradient(colors, startCenter: at, startRadius: r0, endCenter: at, endRadius: r, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]) }
        }
        let tones = [(78.0, 72.0, 206.0), (92, 84, 212), (128, 92, 212), (156, 96, 206), (172, 104, 204)]
        for (m, tone) in zip(rings, tones) { pen(petals(x, y, r0, r, m), 0.56 * (0.62 + 0.38 * m), 0.26, tone) }
        pen(veins(x, y, r0, r), 0.26, 0.10, (150, 100, 210))
    }
    private static let rings = [1, 0.86, 0.68, 0.46, 0.22]

    private static func petal(_ x: Double, _ y: Double, _ r0: Double, _ r: Double, _ i: Int, _ t: Double, _ side: Double) -> CGPoint {
        // 两头都是圆的，每片是一个拉长的环，宽过两个瓣距
        let u = Kit.clamp((t - 0.70) / 0.30), v = Kit.clamp(1 - t / 0.34), swing = (2.5 - 0.5 * t) * max(0, (1 - u * u) * (1 - v * v)).squareRoot()
        let far = Kit.mix(r0, r, t), a = (Double(i) + side * 0.5 * swing) / 26 * Kit.turn
        return CGPoint(x: x + cos(a) * far, y: y + sin(a) * far)
    }

    private static func petals(_ x: Double, _ y: Double, _ r0: Double, _ r: Double, _ m: Double) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: (0..<26).flatMap { i in
            (0...68).map { k -> CGPoint in
                let u = Double(k) / 34, out = u <= 1, t = (1 - cos((out ? u : 2 - u) * .pi)) / 2
                return petal(x, y, r0, r, i, t, (out ? -1 : 1) * Kit.mix(1, m, Kit.smooth(0, 0.3, t)))
            }
        })
        return path
    }

    private static func veins(_ x: Double, _ y: Double, _ r0: Double, _ r: Double) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<26 { for j in 0..<9 {
            path.addLines(between: (-6...6).map { k in petal(x, y, r0, r, i, min(0.99, 0.36 + Double(j) * 0.066 + 0.034 * (1 - Double(k * k) / 36)), Double(k) / 6) })
        } }
        return path
    }

    /// 下面那页左边的花，到机读码那一行前淡掉。
    static func flower(_ c: CGContext, _ W: Double, _ H: Double, _ scale: Double) {
        Kit.layer(c) {
            Kit.keep(c) { rose(c, W * 0.138, H * 0.46, W * 0.078, W * 0.2875, scale) }
            fade(c, W, H)
        }
    }
    private static func fade(_ c: CGContext, _ W: Double, _ H: Double) {
        c.setBlendMode(.destinationIn)
        c.drawLinearGradient(Kit.gradient([(0, Kit.rgb(0, 0, 0)), (1, Kit.rgb(0, 0, 0, 0))]), start: CGPoint(x: 0, y: H * 0.66), end: CGPoint(x: 0, y: H * 0.82), options: .drawsBeforeStartLocation)
    }

    /// 只有爪印和骰子，横竖对齐，颜色跟着那一处的虹彩走。
    static func marks(_ c: CGContext, _ W: Double, _ H: Double, _ skip: (Double, Double) -> Bool) {
        let hues: [(Double, Tone)] = [(0, Tone(126, 84, 232)), (0.3, Tone(78, 120, 236)), (0.5, Tone(32, 170, 214)), (0.72, Tone(44, 184, 122)), (0.88, Tone(226, 168, 40)), (1, Tone(240, 110, 150))], z = W * 0.0165
        for j in -6..<6 { for i in 0..<7 {
            let x = W * (0.05 + Double(i) * 0.15), y = (Double(j) + 0.5) * W * 0.1
            if abs(y) > H - z * 1.6 || skip(x, y) { continue }
            let v = 1 - abs(y) / H, u = Kit.clamp(x / W * 0.86 + 0.16 * (y < 0 ? 1 - v : v) * x / W), at = max(1, hues.firstIndex { $0.0 >= u } ?? 5)
            let a = hues[at - 1], b = hues[at], tone = a.1 + (b.1 - a.1) * Kit.clamp((u - a.0) / (b.0 - a.0))
            Kit.fill(c, (i + j) & 1 == 1 ? Kit.paw(x, y, z) : Kit.die(x, y, z), Kit.rgb(tone.x, tone.y, tone.z, 0.17), evenOdd: (i + j) & 1 == 0)
        } }
    }

    /// 走过的路是一根深墨线，起点空心，掷过骰子的三站是小骰子。盖了章，印里头的线就淡下去，印才读得清。
    static func road(_ c: CGContext, _ t: SRPassportContent, _ trail: [CGPoint], _ W: Double, _ H: Double, _ scale: Double, _ ink: CGColor, isStamped: Bool) {
        guard trail.count > 1 else { return }
        Kit.layer(c) {
            Kit.keep(c) {
                c.setLineCap(.round); c.setLineJoin(.round)
                Kit.stroke(c, Kit.line(trail), ink, max(1.5 / scale, 0.72))
                for (i, p) in trail.enumerated() {
                    let x = Double(p.x), y = Double(p.y)
                    if let n = Kit.rolled(i, t) {
                        let z = W * 0.0215, rim = Kit.line(Kit.hexagon.map { CGPoint(x: x + $0.x * z, y: y + $0.y * z) }, closed: true)
                        Kit.fill(c, rim, Kit.rgb(238, 243, 253)); Kit.stroke(c, rim, ink, max(1.4 / scale, 0.7))
                        Kit.write(c, String(t.dice[n]), x, y, z * 1.02, .black, ink, align: 0.5)
                    } else if i > 0 {
                        Kit.fill(c, Kit.ring(x, y, W * 0.0058), ink)
                    } else {
                        Kit.keep(c) { c.setBlendMode(.destinationOut); Kit.fill(c, Kit.ring(x, y, W * 0.00725), ink) }
                        Kit.stroke(c, Kit.ring(x, y, W * 0.00725), ink, max(1.5 / scale, 0.72))
                    }
                }
            }
            guard isStamped else { return }
            let at = Kit.sealAt
            c.setBlendMode(.destinationOut)
            Kit.fill(c, Kit.ring(at.x * W, at.y * H, at.r * W * 0.95), Kit.rgb(0, 0, 0, 0.82))
        }
    }

    /// 右下角一颗二十面骰，像钢印压在纸里：朝灯的一侧亮，背灯的一侧暗。
    static func gem(_ c: CGContext, _ t: SRPassportContent, _ W: Double, _ H: Double, _ scale: Double) {
        guard !t.dice.isEmpty else { return }
        let z = W * 0.056, die = Kit.dieFaces(z), rims = CGMutablePath()
        Kit.keep(c) {
            c.translateBy(x: W * 0.926, y: H * 0.762); c.rotate(by: -0.12); c.setLineJoin(.round)
            Kit.fill(c, die.rim, Kit.rgb(220, 230, 249, 0.52))
            for f in die.faces {
                let m = Kit.middle(f), l = (-0.6 * Double(m.x) - 0.8 * Double(m.y)) / z, path = Kit.line(f, closed: true)
                Kit.fill(c, path, l > 0 ? Kit.rgb(255, 255, 255, 0.5 * l) : Kit.rgb(66, 64, 150, -0.20 * l)); rims.addPath(path)
            }
            for (o, tone) in [(-0.55, Kit.rgb(255, 255, 255, 0.95)), (0.4, Kit.rgb(62, 60, 150, 0.42))] {
                Kit.keep(c) { c.translateBy(x: o * 0.8, y: o); Kit.stroke(c, rims, tone, max(1 / scale, 0.55)); Kit.fill(c, Kit.paw(0, 0, z * 0.15), tone) }
            }
            // 点数网页上也是压出来的，浅纸上看不清，换成深墨
            for (i, v) in t.dice.prefix(3).enumerated() { let m = Kit.middle(die.faces[[2, 0, 1][i]]); Kit.write(c, String(v), m.x, m.y, z * 0.37, .black, Kit.rgb(62, 60, 150), align: 0.5) }
        }
    }

    /// 光扫过时亮起来的彩色线：波浪和花。
    static func shine(_ W: Double, _ H: Double, _ scale: Double, _ seed: Int, _ up: Bool, hasFlower: Bool) -> CGImage {
        let c = Kit.canvas(W, H, scale)
        if up { c.translateBy(x: 0, y: H) }
        Kit.stroke(c, wavePath(W, H, seed), Kit.rgb(0, 0, 0, 0.52), hair(0.34, scale))
        if hasFlower {
            Kit.layer(c) {
                for m in rings { Kit.stroke(c, petals(W * 0.138, H * 0.46, W * 0.078, W * 0.2875, m), Kit.rgb(0, 0, 0, 0.74), hair(0.32, scale)) }
                fade(c, W, H)
            }
        }
        c.setBlendMode(.sourceIn)
        let hues = (0...12).map { i -> (Double, CGColor) in
            let tone = SRPassportStardustInk.rain(Double(i) / 12 * 1.5 + 0.55) * Tone(0.86, 0.72, 0.92) + Tone(0.10, 0.08, 0.16)
            return (Double(i) / 12, Kit.rgb(tone.x * 255, tone.y * 255, tone.z * 255))
        }
        c.drawLinearGradient(Kit.gradient(hues), start: CGPoint(x: 0, y: -H), end: CGPoint(x: W, y: H), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        return c.makeImage()!
    }

    // MARK: 封皮

    /// 近黑的紫，发亮的扭索花，正中一个小徽记，两边是年份的两半。封底只有皮和波浪。
    static func cover(_ t: SRPassportContent, _ W: Double, _ H: Double, _ scale: Double, _ seed: Int, hasFlower: Bool) -> CGImage {
        let e = W * 0.013, w = W + e * 2, h = H + e, c = Kit.canvas(w, h, scale), x = w / 2, y = h / 2
        c.drawLinearGradient(Kit.gradient([(0, Kit.rgb(33, 10, 51)), (0.5, Kit.rgb(23, 6, 34)), (1, Kit.rgb(18, 4, 28))]), start: .zero, end: CGPoint(x: w, y: h), options: [])
        Kit.keep(c) { c.translateBy(x: e, y: y); Kit.stroke(c, wavePath(W, H, seed + 3), Kit.rgb(126, 92, 220, 0.20), hair(0.34, scale)) }
        if hasFlower {
            let colors = Kit.gradient([(0, Kit.rgb(141, 107, 255, 0.62)), (0.45, Kit.rgb(88, 201, 255, 0.62)), (0.75, Kit.rgb(197, 139, 255, 0.62)), (1, Kit.rgb(255, 134, 180, 0.62))])
            for path in rings.map({ petals(x, y, W * 0.1, W * 0.285, $0) }) + [veins(x, y, W * 0.1, W * 0.285)] {
                dyed(c, path, hair(0.32, scale)) { c.drawLinearGradient(colors, start: CGPoint(x: w * 0.12, y: 0), end: CGPoint(x: w * 0.88, y: h), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]) }
            }
            let z = W * 0.058, pale = Kit.rgb(239, 232, 255), year = Kit.year(t.date)
            c.setLineJoin(.round)
            Kit.stroke(c, Kit.line(Kit.hexagon.map { CGPoint(x: x + $0.x * z, y: y + $0.y * z) }, closed: true), pale, 1.1)
            Kit.fill(c, Kit.paw(x, y, z * 0.46), pale)
            for (text, at) in [(year.0, 0.105), (year.1, 0.895)] { Kit.write(c, text, W * at + e, y + W * 0.004, W * 0.085, .black, pale, align: 0.5) }
        }
        let from = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
        // 线自己发亮：越亮的地方再提一档
        Kit.shade(c) { px, py in
            let at = py * row + px * 4, tone = Tone(Double(from[at]), Double(from[at + 1]), Double(from[at + 2])) / 255
            return SIMD4(tone * (1 + tone.max() * 0.35), SRPassportStardustInk.corner((Double(px) + 0.5) / scale - x, (Double(py) + 0.5) / scale, x, h, W * 0.03 + e, scale))
        }
        return c.makeImage()!
    }
}

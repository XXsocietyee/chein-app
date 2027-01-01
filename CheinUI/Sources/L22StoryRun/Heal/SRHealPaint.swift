import SwiftUI

/// 归零那场画的东西：一格怎么被填满、球、尾巴。四套主题四种材料，照网页的 FILL、TRAIL 和 DOT。
struct SRHealPaint {
    var look: DGLook, ink: Color

    static func seed(_ i: Int) -> Double { let v = sin(Double(i) * 127.1 + 311.7) * 43758.5; return v - v.rounded(.down) }
    static func tint(_ stat: DGStat) -> Color { stat == .hp ? Color(red: 1, green: 0.271, blue: 0.227) : Color(red: 1, green: 0.722, blue: 0) }
    private func seed(_ i: Int) -> Double { Self.seed(i) }

    private func path(_ points: [CGPoint], closed: Bool = false) -> Path { Path { p in p.addLines(points); if closed { p.closeSubpath() } } }
    private func dot(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    private func outline(_ shape: SRFeelShape, _ s: Double, jitter: (Int) -> (Double, Double) = { _ in (0, 0) }) -> Path {
        path(shape.line.enumerated().map { i, q in let j = jitter(i); return CGPoint(x: q.x * s + j.0, y: q.y * s + j.1) }, closed: true)
    }

    /// 整颗，飞回那一排时用；没满的那些只有边，用字的颜色，强光下也看得见。
    func icon(_ c: GraphicsContext, _ stat: DGStat, scale s: Double, full: Bool, alpha: Double = 1) {
        let shape = outline(SRFeelShape.make(stat), s), color = Self.tint(stat)
        var c = c; c.opacity *= full ? alpha : alpha * 0.75
        if !full { under(c, shape, 1.5 * s) }
        if full { c.fill(shape, with: .color(color)) }
        c.stroke(shape, with: .color(full ? color : ink), style: StrokeStyle(lineWidth: 1.5 * s, lineJoin: .round))
    }

    /// 末世的天有亮有暗，字的颜色在亮的那几张上不到两倍：边底下垫一道深的，哪张都看得清。
    private func under(_ c: GraphicsContext, _ shape: Path, _ line: Double) {
        guard look == .survival else { return }
        c.stroke(shape, with: .color(Color(white: 0.05).opacity(0.75)), style: StrokeStyle(lineWidth: line + 3, lineJoin: .round))
    }

    /// filled 0…1；shaken 刚挨了一下是 1，慢慢退到 0；t 是它自己的秒数。原点在图形中间。
    func fill(_ c: GraphicsContext, _ stat: DGStat, scale s: Double, filled u: Double, shaken k: Double, t: Double) {
        let shape = SRFeelShape.make(stat), color = Self.tint(stat), whole = outline(shape, s)
        switch look {
        case .stardust:   // 一粒粒落进去
            for i in stride(from: 0, to: shape.line.count, by: 2) {
                var g = c; g.opacity *= 0.75 + 0.2 * sin(t * 2 + Double(i))
                g.fill(dot(shape.line[i].x * s, shape.line[i].y * s, 1.15), with: .color(ink))
            }
            let low = shape.grains.sorted { $0.y > $1.y }
            for (i, q) in low.prefix(Int((Double(low.count) * u).rounded())).enumerated() {
                var g = c; g.opacity *= 0.7 + 0.3 * sin(q.phase + t * 5)
                g.fill(dot(q.x * s + cos(q.angle) * k * 26 * seed(i), q.y * s + sin(q.angle) * k * 26 * seed(i + 7), q.radius * 1.25), with: .color(color))
            }
        case .paper:   // 一张纸从底下推上来
            if u > 0.01 {
                var g = c; g.clip(to: whole)
                let top = 22 - 19.5 * u - shape.middle
                func edge(_ d: Double, _ paint: Color) {
                    var p = [CGPoint(x: -12 * s, y: 14 * s)]
                    for i in 0...16 { p.append(CGPoint(x: (Double(i) * 1.5 - 12) * s, y: (top + d + (seed(i + 3) - 0.5) * 1.3 + sin(Double(i) + t * 3) * 0.25 * k) * s)) }
                    p.append(CGPoint(x: 12 * s, y: 14 * s))
                    g.fill(path(p, closed: true), with: .color(paint))
                }
                edge(-0.75, Color(red: 1, green: 0.973, blue: 0.918)); edge(0, color)
            }
            var g = c; g.opacity *= 0.9
            g.stroke(outline(shape, s) { i in ((seed(i) - 0.5) * 1.3, (seed(i + 50) - 0.5) * 1.3) }, with: .color(ink), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
        case .survival:   // 一道道划满
            under(c, whole, 2.4)
            var g = c; g.clip(to: whole)
            for i in 0..<Int((30 * u).rounded(.up)) {
                let y = 23 - Double(i) * 0.78 - shape.middle, w = (seed(i * 3) - 0.5) * 1.6
                var h = g; h.opacity *= 0.62 + 0.38 * seed(i + 5)
                h.stroke(path([CGPoint(x: -11 * s, y: (y + 1.6 + w) * s), CGPoint(x: 11 * s, y: (y - 2.4 + w * 0.4) * s)]), with: .color(color), style: StrokeStyle(lineWidth: (0.62 + 0.34 * seed(i)) * s, lineCap: .round))
            }
            for p in 0..<3 {
                let rough = 3 + Double(p) * 2.4
                var h = c; h.opacity *= 0.75 - Double(p) * 0.2
                h.stroke(outline(shape, s) { i in ((seed(i * 2 + p * 91) - 0.5) * rough, (seed(i * 2 + 1 + p * 91) - 0.5) * rough) }, with: .color(ink), style: StrokeStyle(lineWidth: 2.2 - Double(p) * 0.5, lineCap: .round, lineJoin: .round))
            }
        case .cyber:   // 一截截亮起来，从最上面往两边
            let round = StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
            c.stroke(whole, with: .color(Color(red: 0.357, green: 0.38, blue: 0.431)), style: round)
            guard u > 0.01 else { return }
            let n = shape.line.count - 1, m = Int((Double(n) * u / 2).rounded())
            let lit = path((-m...m).map { i in let q = shape.line[((i % n) + n) % n]; return CGPoint(x: q.x * s, y: q.y * s) })
            var g = c; g.opacity *= k > 0.35 && Int(t * 22) % 3 == 0 ? 0.25 : 1
            var glow = g; glow.addFilter(.shadow(color: color, radius: 6))   // 网页画布两倍大，光晕减半；CSS 的模糊又是这里的两倍
            glow.stroke(lit, with: .color(color), style: round)
            g.stroke(lit, with: .color(.white), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            if u > 0.98 { var f = c; f.opacity *= 0.16; f.fill(whole, with: .color(color)) }
        }
    }

    /// 球：故事里那颗句号。原点在球心，已经转好、压好。
    func ball(_ c: GraphicsContext, radius r: Double) {
        switch look {
        case .stardust:
            for i in 0..<Int((60 + r * r * 0.5).rounded()) {
                let a = seed(i) * 2 * .pi, d = pow(seed(i + 500), 0.62) * r
                var g = c; g.opacity *= 0.45 + 0.55 * seed(i + 900)
                g.fill(dot(cos(a) * d, sin(a) * d, 0.5 + seed(i + 70) * 0.9), with: .color(ink))
            }
            var g = c; g.opacity *= 0.28; g.fill(dot(0, 0, r * 0.92), with: .color(ink))
        case .paper:
            c.fill(path((0...60).map { j in let a = Double(j) / 60 * 2 * .pi, d = r * (0.95 + 0.05 * sin(a * 3 + 1) + 0.03 * sin(a * 7)); return CGPoint(x: cos(a) * d, y: sin(a) * d) }, closed: true), with: .color(ink))
        case .survival:
            var g = c; g.opacity *= 0.9
            for i in 0..<5 {
                let line = (0...40).map { j -> CGPoint in let a = Double(j) / 40 * 2 * .pi * 1.08 + Double(i), d = r * (0.97 - Double(i) * 0.2) + (seed(i * 41 + j) - 0.5) * r * 0.16; return CGPoint(x: cos(a) * d, y: sin(a) * d) }
                g.stroke(path(line), with: .color(ink), style: StrokeStyle(lineWidth: max(1.1, r * 0.11), lineCap: .round))
            }
        case .cyber:
            var g = c; g.addFilter(.shadow(color: ink, radius: r * 0.18))   // 那颗球是按三倍画的
            g.stroke(dot(0, 0, r * 0.82), with: .color(ink), lineWidth: max(2, r * 0.2)); g.fill(dot(0, 0, r * 0.34), with: .color(ink))
        }
    }

    /// 最近十六帧走过的地方，从旧到新；id 是第几帧。
    func trail(_ c: GraphicsContext, _ q: [(x: Double, y: Double, id: Int)]) {
        guard q.count > 1 else { return }
        let n = Double(q.count)
        if look == .cyber {   // 一整条一起发光，不一段段各算一次
            var g = c
            g.addFilter(.shadow(color: ink, radius: 4))
            g.drawLayer { l in
                for i in 1..<q.count {
                    let u = Double(i) / n
                    var one = l
                    one.opacity *= u * 0.6
                    one.stroke(path([CGPoint(x: q[i - 1].x, y: q[i - 1].y), CGPoint(x: q[i].x, y: q[i].y)]), with: .color(ink), style: StrokeStyle(lineWidth: 1 + 5 * u, lineCap: .round))
                }
            }
            return
        }
        for i in q.indices {
            let p = q[i], u = Double(i) / n
            var g = c
            switch look {
            case .stardust: g.opacity *= u * 0.55; g.fill(dot(p.x + (seed(i + p.id) - 0.5) * 12, p.y + (seed(i + 9 + p.id) - 0.5) * 12, 1 + u), with: .color(ink))
            case .paper: if (p.id + 40) % 3 == 0 { g.opacity *= u * 0.28; g.fill(dot(p.x, p.y, 2 + 5 * u), with: .color(ink)) }
            case .survival:
                guard i > 0 else { continue }
                g.opacity *= u * 0.5
                g.stroke(path([CGPoint(x: q[i - 1].x, y: q[i - 1].y + (seed(p.id) - 0.5) * 5), CGPoint(x: p.x, y: p.y)]), with: .color(ink), style: StrokeStyle(lineWidth: 0.6 + 2 * u, lineCap: .round))
            case .cyber: break
            }
        }
    }
}

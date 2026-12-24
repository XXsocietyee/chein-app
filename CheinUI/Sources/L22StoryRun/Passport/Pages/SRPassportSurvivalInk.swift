import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit
private typealias Fig = SRPassportSurvivalFigures

/// 末世纸上印的、画的、贴的。每个函数对着网页 book-survival.js 里同名的一段，坐标是页宽的倍数，中缝是 0。
struct SRPassportSurvivalInk {
    let spread: SRPassportSurvivalSpread
    private var w: CGFloat { spread.page.width }
    private var h: CGFloat { spread.page.height }
    private var center: CGPoint { CGPoint(x: Fig.seal.x * w, y: Fig.seal.y * h) }

    static let ink = Kit.rgb(27, 24, 19), red = Kit.rgb(176, 29, 23)
    private static func rust(_ a: Double) -> CGColor { Kit.rgb(196, 84, 42, a) }
    private static func teal(_ a: Double) -> CGColor { Kit.rgb(36, 112, 112, a) }
    private static func pencil(_ a: Double) -> CGColor { Kit.rgb(199, 44, 30, a) }

    // MARK: 底纹

    /// 在一块形状里排线：方向 r、间距 g。
    private func hatch(_ f: [CGPoint], _ r: Double, _ g: CGFloat, in x: CGContext) {
        let co = CGFloat(cos(r)), si = CGFloat(sin(r)), v = f.map { -$0.x * si + $0.y * co }, u = f.map { $0.x * co + $0.y * si }
        guard let low = v.min(), let high = v.max() else { return }
        for at in stride(from: (low / g).rounded(.up) * g, to: high, by: g) {
            let cuts = f.indices.compactMap { i -> CGFloat? in
                let j = (i + 1) % f.count
                return (v[i] - at) * (v[j] - at) < 0 ? u[i] + (u[j] - u[i]) * (at - v[i]) / (v[j] - v[i]) : nil
            }.sorted()
            for i in stride(from: 0, to: cuts.count - 1, by: 2) {
                x.move(to: CGPoint(x: cuts[i] * co - at * si, y: cuts[i] * si + at * co)); x.addLine(to: CGPoint(x: cuts[i + 1] * co - at * si, y: cuts[i + 1] * si + at * co))
            }
        }
    }
    /// 光芒越往外越淡，要用渐变来描线。
    private func strokeRays(_ color: (Double) -> CGColor, _ k: Double, _ z: CGFloat, in x: CGContext) {
        x.saveGState(); x.replacePathWithStrokedPath(); x.clip()
        Kit.radial([color(k), color(k * 0.45)], [0, 1], at: .zero, from: z, to: w * 1.15, in: x); x.restoreGState()
    }
    /// 两块版各印一次，第二块歪了。正中一颗二十面骰，每一面朝不同的方向排线，从它往外射出去一道道光。
    func plates(in x: CGContext) {
        let z = w * 0.25, n = 20, far = Double(w) * 1.5, near = Double(z) * 1.10, faces = Fig.faces(z), tone: [CGFloat] = [0, 0.16, 0.30, 0.10, 0.10, 0.06, 0.26, 0.40, 0.34, 0.16]
        func at(_ i: Double, _ r: Double) -> CGPoint { let a = i / Double(n) * 2 * .pi; return CGPoint(x: cos(a) * r, y: sin(a) * r) }
        x.saveGState(); x.translateBy(x: 0.205 * w, y: 0.46 * h); x.rotate(by: -0.035); x.setLineCap(.butt)
        x.setLineWidth(w * 0.0024)
        for i in 0..<n { let a = Double(i) + 0.02, b = Double(i) + 0.48; hatch([at(a, near), at(a, far), at(b, far), at(b, near)], 0.26, w * 0.0074, in: x) }
        strokeRays(Self.rust, 0.34, z, in: x)
        x.setStrokeColor(Self.rust(0.40))
        for (i, f) in faces.enumerated() where tone[i] > 0 { x.setLineWidth(w * 0.0082 * tone[i]); hatch(f, 0.26 + Double(i) * 1.13, w * 0.0082, in: x); x.strokePath() }
        // 第二块版：青绿，往右下偏了一点。轮廓、棱和光的边。
        x.translateBy(x: w * 0.0062, y: w * 0.0042); x.rotate(by: 0.006); x.setLineJoin(.round)
        x.setStrokeColor(Self.teal(0.50)); x.setLineWidth(w * 0.0013)
        for f in faces { Kit.trace(f, close: true, in: x) }
        x.strokePath(); x.setLineWidth(w * 0.0021); Kit.trace(Fig.hexagon(.zero, z * 1.035), close: true, in: x); x.strokePath()
        x.setStrokeColor(Self.teal(0.30))
        for (i, f) in faces.enumerated() { x.setLineWidth(w * 0.0014 * (0.5 + tone[i] * 2)); hatch(f, 0.26 + Double(i) * 1.13 + .pi / 2, w * 0.0105, in: x); x.strokePath() }
        x.setLineWidth(w * 0.0015)
        for i in 0..<(n * 2) { let a = Double(i / 2) + (i & 1 == 1 ? 0.48 : 0.02); Kit.trace([at(a, near), at(a, far)], in: x) }
        strokeRays(Self.teal, 0.42, z, in: x)
        x.restoreGState()
    }
    /// 爪印和骰子，两个颜色各印一次，也没对准。字、印和压印底下空着。
    func marks(in x: CGContext) {
        Fig.marks(spread.page, keep: { p in !(p.y > 0 && (p.x < w * 0.5 || p.y > h * 0.83 || p.x > w * 0.85 && p.y > h * 0.6 || hypot(p.x - center.x, p.y - center.y) < Fig.seal.r * w * 1.06)) }) { isPaw, p, z in
            let draw = isPaw ? Fig.paw : Fig.die
            x.setFillColor(Self.rust(0.22)); draw(p, z, x)
            x.setFillColor(Self.teal(0.17)); draw(CGPoint(x: p.x + w * 0.0075, y: p.y + w * 0.005), z, x)
        }
    }
    /// 大字、印、机读码底下的线让一让。
    func hush(in x: CGContext) {
        x.saveGState(); x.setBlendMode(.destinationOut)
        x.setFillColor(Kit.rgb(0, 0, 0, 0.34)); x.fill(CGRect(x: w * 0.035, y: h * 0.24, width: w * 0.40, height: h * 0.40))
        x.setFillColor(Kit.rgb(0, 0, 0, 0.5)); Kit.dot(center, Fig.seal.r * w * 0.97, in: x); x.fill(CGRect(x: w * 0.035, y: h * 0.872, width: w * 0.93, height: h * 0.046))
        x.restoreGState()
    }

    // MARK: 江、街、红铅笔

    var road: SRPassportSurvivalSpread.Road? { spread.road(high: 0.90, x: 0.545, y: 0.522) }

    func land(_ road: SRPassportSurvivalSpread.Road, upper: Bool, in x: CGContext) {
        guard road.hasTown else { return }
        var r = SRGroundDice(spread.seed &+ 21)
        let field = SRPassportSurvivalField(&r), shift = w * 0.006, shore = SRPassportSurvivalTown.shore.map { $0.map(road.place) }, river = shore.flatMap { $0 }.map { CGPoint(x: $0.x + shift, y: $0.y + shift * 0.7) }
        x.saveGState(); x.setLineJoin(.round); x.setLineCap(.round)
        x.setFillColor(Self.teal(0.115)); Kit.trace(river, close: true, in: x); x.fillPath()
        x.saveGState(); Kit.trace(river, close: true, in: x); x.clip()
        x.setStrokeColor(Self.teal(0.42)); x.setLineWidth(w * 0.0019)
        for y in stride(from: -h - 10, to: h + 10, by: w * 0.0125) {
            Kit.smooth(stride(from: -4, through: w + 5, by: w / 80).map { a -> CGPoint in
                let u = Double(a / w), wave = field.swing(u * 5, Double(y / w) * 7) * 0.022, ripple = sin(u * 62 + Double(y) * 0.7) * 0.0017
                return CGPoint(x: a, y: y + w * CGFloat(wave + ripple))
            }, in: x)
        }
        x.strokePath(); x.restoreGState()
        x.setStrokeColor(Kit.rgb(30, 74, 76, 0.72)); x.setLineWidth(w * 0.0032)
        for s in shore { Kit.trace(s, in: x) }
        x.strokePath(); x.restoreGState()
        // 主街：两根细边线，中间露出纸。
        let streets = SRPassportSurvivalTown.streets.map { $0.map(road.place) }
        Kit.put(spread.face(upper) { y in
            y.setLineJoin(.round)
            for (width, mode) in [(0.0128, CGBlendMode.normal), (0.0084, .destinationOut)] {
                y.setBlendMode(mode); y.setStrokeColor(Kit.rgb(74, 58, 36, mode == .normal ? 0.74 : 1)); y.setLineWidth(w * width)
                for s in streets { Kit.trace(s, in: y) }
                y.strokePath()
            }
            for (box, part) in [(CGRect(x: w * 0.03, y: h * 0.125, width: w * 0.39, height: h * 0.60), 0.93), (CGRect(x: w * 0.03, y: h * 0.872, width: w * 0.94, height: h * 0.046), 0.75)] {
                y.setFillColor(Kit.rgb(0, 0, 0, 1 - pow(1 - part, 1.0 / 6)))
                for i in 0..<6 { y.fill(box.insetBy(dx: -w * 0.05 * CGFloat(i) / 6, dy: -w * 0.05 * CGFloat(i) / 12)) }
            }
            y.setFillColor(Kit.rgb(0, 0, 0, 0.62)); Kit.dot(center, Fig.seal.r * w * 0.95, in: y)
        }, spread.rect(upper), in: x)
    }

    /// 红铅笔：一小点一小点压上去，拐弯和停下的地方重。soft 是把拐角抹圆几格，shake 是手抖多少。
    private func pencil(_ p: [CGPoint], _ width: CGFloat, _ r: inout SRGroundDice, soft: Int = 5, shake: Double = 1, in x: CGContext) {
        guard p.count > 1 else { return }
        var far: [CGFloat] = [0]
        for i in 1..<p.count { far.append(far[i - 1] + hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y)) }
        let gap = width * 0.30, all = far[p.count - 1], n = max(2, Int((all / gap).rounded()))
        var j = 0
        let even = (0...n).map { i -> CGPoint in
            let s = all * CGFloat(i) / CGFloat(n)
            while j < p.count - 2, far[j + 1] < s { j += 1 }
            let u = (s - far[j]) / max(1e-6, far[j + 1] - far[j])
            return CGPoint(x: p[j].x + (p[j + 1].x - p[j].x) * u, y: p[j].y + (p[j + 1].y - p[j].y) * u)
        }
        let line = even.indices.map { i in Fig.middle((-soft...soft).map { even[min(n, max(0, i + $0))] }) }, f = SRPassportSurvivalField(&r), wide = Double(width)
        for i in 0...n {
            let s = Double(i) * 0.30, a = line[max(0, i - 7)], b = line[min(n, i + 7)], c = line[i]
            var turn = 0.0
            if i > 6, i < n - 6 { let t = Double(atan2(b.y - c.y, b.x - c.x) - atan2(c.y - a.y, c.x - a.x)); turn = abs(atan2(sin(t), cos(t))) }
            let end = 1 - Double(Kit.step(0, 9, Float(min(i, n - i)))), bend = Double(Kit.step(0.25, 1.2, Float(turn)))
            let press = min(1.2, max(0.3, 0.60 + f.swing(s * 0.11, 1.5) * 0.62 + f.swing(s * 0.6, 7.5) * 0.28 + bend * 0.5 + end * 0.35))
            x.setFillColor(Self.pencil(0.30 + 0.34 * press))
            Kit.oval(c.x + CGFloat(f.swing(s * 0.07, 3.3) * wide * 1.1 * shake), c.y + CGFloat(f.swing(s * 0.07, 9.3) * wide * 1.1 * shake), width * (0.34 + 0.24 * press), width * (0.28 + 0.2 * press), 0.7, in: x)
            x.fillPath()
        }
    }
    /// 蜡吃不进纸的坑：192 见方的一张白点，铺满以后把铅笔挖淡。
    private static let tooth: CGImage = {
        let n = 192
        var r = SRGroundDice(77)
        let grid = (0..<(n * n)).map { _ in Float(r.roll()) }
        return Kit.pixels(CGSize(width: n, height: n), 1) { x, y in
            let i = Int(x), j = Int(y)
            func at(_ a: Int, _ b: Int) -> Float { grid[(j + b) % n * n + (i + a) % n] }
            let v = at(0, 0) * 0.4 + at(1, 0) * 0.2 + at(0, 1) * 0.2 + at(1, 1) * 0.1 + at(n - 1, 0) * 0.1
            return SIMD4(0, 0, 0, (v - 0.50) * 5.2)
        }
    }()
    /// 站是转着圈涂出来的一个点，掷过骰子的三站圈成骰子。盖了印以后，印里头的铅笔让一让，字才读得清。
    func route(_ road: SRPassportSurvivalSpread.Road, upper: Bool, isStamped: Bool, in x: CGContext) {
        var r = SRGroundDice(spread.seed &+ 5)
        let width = w * 0.0104, dice = road.stops.enumerated().compactMap { i, p in spread.roll(at: i, of: road.stops.count).map { (at: p, value: $0) } }
        let layer = spread.face(upper) { y in
            pencil(road.path, width, &r, in: y)
            for (i, p) in road.stops.enumerated() where spread.roll(at: i, of: road.stops.count) == nil {
                pencil((0...40).map { t in let u = Double(t) / 40, q = Double(w) * 0.0085 * (0.25 + 0.75 * u), a = u * 16.8; return CGPoint(x: Double(p.x) + cos(a) * q, y: Double(p.y) + sin(a) * q) }, width * 0.72, &r, soft: 1, shake: 0.4, in: y)
            }
            y.setBlendMode(.destinationOut); y.setFillColor(Kit.rgb(0, 0, 0))
            for d in dice { Kit.trace(Fig.hexagon(d.at, w * 0.025), close: true, in: y) }
            y.fillPath(); y.setBlendMode(.normal)
            for d in dice { let p = Fig.hexagon(d.at, w * 0.025); pencil(p + [p[0], Fig.hexagon(d.at, w * 0.0262)[1]], width * 0.62, &r, soft: 1, shake: 0.5, in: y) }
            y.setBlendMode(.destinationOut); y.saveGState(); y.setAlpha(0.62); y.clip(to: spread.rect(upper))
            y.draw(Self.tooth, in: CGRect(x: 0, y: 0, width: 80.64, height: 80.64), byTiling: true); y.restoreGState()
            if isStamped { y.setFillColor(Kit.rgb(0, 0, 0, 0.72)); Kit.dot(center, Fig.seal.r * w * 0.97, in: y) }
        }
        x.setFillColor(Kit.rgb(244, 231, 196, 0.96))
        for d in dice { Kit.trace(Fig.hexagon(d.at, w * 0.025), close: true, in: x) }
        x.fillPath()
        x.setBlendMode(.multiply); Kit.put(layer, spread.rect(upper), in: x); x.setBlendMode(.normal)
        for d in dice { Kit.write(String(d.value), w * 0.0265, Kit.bold, Self.ink, at: CGPoint(x: d.at.x, y: d.at.y + w * 0.0096), align: 0.5, in: x) }
    }

    // MARK: 印和压印

    /// 盖得重：墨从边上挤出来一圈，往纸里洇。
    func stamp(in x: CGContext) {
        guard let stop = spread.content.stops.last?.name else { return }
        let z = Fig.seal.r * 2 * w / 0.96, image = Fig.stamp(stop: stop, date: spread.content.date, route: spread.content.title, ink: Self.red, seed: spread.seed, side: z, scale: spread.scale), box = CGRect(x: center.x - z / 2, y: center.y - z / 2, width: z, height: z)
        x.saveGState(); x.setBlendMode(.multiply)
        for (r, a, n) in [(0.0052, 0.016, 14), (0.0022, 0.05, 10)] {
            x.setAlpha(a)
            for i in 0..<n { let t = Double(i) / Double(n) * 2 * .pi + r * 900; Kit.put(image, box.offsetBy(dx: CGFloat(cos(t) * r) * w, dy: CGFloat(sin(t) * r) * w), in: x) }
        }
        x.setAlpha(0.55); Kit.put(image, box, in: x)
        x.setBlendMode(.normal); x.setAlpha(0.94); Kit.put(image, box, in: x); x.restoreGState()
    }
    /// 骰子压印：没有墨，铁钳子夹出来的。没掷过就没有。
    func pinch(in x: CGContext) {
        guard !spread.rolls.isEmpty else { return }
        let z = w * 0.056, faces = Fig.faces(z)
        x.saveGState(); x.translateBy(x: w * 0.922, y: h * 0.735); x.rotate(by: -0.12); x.setLineJoin(.round)
        x.setFillColor(Kit.rgb(247, 235, 203, 0.62)); Kit.trace(Fig.hexagon(.zero, z * 1.12), close: true, in: x); x.fillPath()
        for f in faces {
            let m = Fig.middle(f), l = Double((-m.x * 0.6 - m.y * 0.8) / z)
            x.setFillColor(l > 0 ? Kit.rgb(255, 250, 228, 0.55 * l) : Kit.rgb(96, 60, 22, -0.34 * l)); Kit.trace(f, close: true, in: x); x.fillPath()
        }
        // 压出来的棱：朝灯的一侧亮，背灯的一侧暗。
        for (o, color) in [(-0.55, Kit.rgb(255, 251, 234, 0.95)), (0.42, Kit.rgb(84, 52, 18, 0.62))] as [(CGFloat, CGColor)] {
            x.saveGState(); x.translateBy(x: o * 0.8, y: o); x.setStrokeColor(color); x.setFillColor(color); x.setLineWidth(max(1 / spread.scale, 0.6))
            for f in faces { Kit.trace(f, close: true, in: x) }
            x.strokePath()
            for (value, f) in zip(spread.rolls, [faces[3], faces[1], faces[2]]) { let m = Fig.middle(f); Kit.write(String(value), z * 0.39, Kit.bold, color, at: CGPoint(x: m.x, y: m.y + z * 0.12), align: 0.5, in: x) }
            Fig.paw(.zero, z * 0.15, in: x); x.restoreGState()
        }
        x.restoreGState()
    }

    // MARK: 走过的站

    /// 红铅笔把站名一个个连起来，线头落在最后一站那张图上。
    func walk(_ g: SRPassportLine, upper: Bool, in x: CGContext) {
        let names = spread.content.walkedNames, last = spread.content.stops.count - 1, W = Double(w)
        spread.local(upper, in: x) {
            let layer = Kit.picture(spread.page, spread.scale) { y in
                var r = SRGroundDice(spread.seed &+ 5)
                pencil(g.bends.map { CGPoint(x: $0.x, y: $0.y) }, w * 0.0104, &r, in: y)
                for d in g.dots {
                    pencil((0...40).map { t in let u = Double(t) / 40, q = W * 0.0085 * (0.25 + 0.75 * u), a = u * 16.8; return CGPoint(x: d.x + cos(a) * q, y: d.y + sin(a) * q) }, w * 0.0075, &r, soft: 1, shake: 0.4, in: y)
                }
                y.setBlendMode(.destinationOut); y.setAlpha(0.62)
                y.draw(Self.tooth, in: CGRect(x: 0, y: 0, width: 80.64, height: 80.64), byTiling: true)
            }
            x.saveGState(); x.setBlendMode(.multiply); Kit.put(layer, CGRect(origin: .zero, size: spread.page), in: x); x.restoreGState()
            for (i, d) in g.dots.enumerated() { Kit.lines(names[i], d.name, g.most, Kit.bold, Self.ink, align: 0.5, in: x) }
            if let b = g.caption { Kit.lines(names[names.count - 1], b, W * 0.045, Kit.bold, Self.ink, align: 0.5, in: x) }
            if let b = g.picture { pressed(last, b, in: x) }
        }
    }
    /// 一站的图。有图印成两块版的网点，没有图贴一张漆着站名的。
    func pressed(_ stop: Int, _ b: SRPassportBox, in x: CGContext) {
        let size = CGSize(width: b.width, height: b.height)
        guard let image = spread.content.visited(stop).image else { return Kit.put(mounted(stop, size), Kit.rect(b), in: x) }
        x.saveGState(); x.setBlendMode(.multiply)
        Kit.put(SRPassportPrints.halftone(image, size, Double(w), Double(spread.scale), spread.salt(stop)), Kit.rect(b), in: x); x.restoreGState()
    }
    /// 没有图的那一站：单数的用两条胶带，双数的用回形针。把站名漆满一张。
    private func mounted(_ stop: Int, _ size: CGSize) -> CGImage {
        let i = max(0, stop), grounds = [Kit.rgb(57, 68, 58), Kit.rgb(74, 67, 52), Kit.rgb(47, 61, 71)], k: CGFloat = 0.95, inner = CGSize(width: size.width * k, height: size.height * k)
        let image = Kit.picture(inner, spread.scale) { x in
            spread.poster(spread.content.name(stop), CGRect(origin: .zero, size: inner), ground: grounds[i % 3], ink: Kit.rgb(233, 228, 211), in: x)
        }
        return Kit.picture(size, spread.scale) { x in
            var r = SRGroundDice(spread.salt(stop) &+ 9)
            x.translateBy(x: size.width / 2, y: size.height / 2)
            old(image, CGRect(x: -inner.width / 2, y: -inner.height / 2, width: inner.width, height: inner.height), &r, in: x)
            guard i % 2 == 0 else { return clip(CGPoint(x: -size.width * 0.3, y: -size.height / 2 + w * 0.06), w * 0.8, 2, in: x) }
            tape(CGPoint(x: -size.width / 2 + w * 0.045, y: -size.height / 2 + w * 0.035), CGSize(width: w * 0.11, height: w * 0.036), -42, &r, in: x)
            tape(CGPoint(x: size.width / 2 - w * 0.045, y: size.height / 2 - w * 0.035), CGSize(width: w * 0.11, height: w * 0.036), -40, &r, in: x)
        }
    }
    /// 没有图的东西：一块漆过的铁皮牌，左边一个铆钉孔，名字漏印写全。
    func plate(_ name: String, _ size: CGSize, _ i: Int) -> CGImage {
        var r = SRGroundDice(Kit.seed(name) ^ spread.seed)
        let wide = size.width, high = size.height, q = high * 0.12, paint = [Kit.rgb(57, 68, 58), Kit.rgb(74, 67, 52), Kit.rgb(47, 61, 71)][i % 3], white = Kit.rgb(233, 228, 211)
        let corners = ([(q, 0), (wide - q, 0), (wide, q), (wide, high - q), (wide - q, high), (q, high), (0, high - q), (0, q)] as [(CGFloat, CGFloat)]).map { CGPoint(x: $0.0, y: $0.1) }
        return Kit.picture(size, spread.scale, touch: { SRPassportSurvivalSpread.grain($0, $1, $2, &r) }) { x in
            x.setFillColor(paint); Kit.trace(corners, close: true, in: x); x.fillPath()
            x.setStrokeColor(white.copy(alpha: 0.5) ?? white); x.setLineWidth(max(0.7, high * 0.018)); x.stroke(CGRect(x: 0, y: 0, width: wide, height: high).insetBy(dx: high * 0.07, dy: high * 0.07))
            Kit.lines(name, SRPassportPlaces.label(width: Double(wide), height: Double(high)), Double(high) * 0.28, Kit.bold, white, align: 0.5, in: x)
            x.setBlendMode(.destinationOut); Kit.dot(CGPoint(x: wide * 0.08, y: high / 2), high * 0.05, in: x)
        }
    }

    // MARK: 贴上去的

    /// 一张旧照片。左边那张用两条胶带，右边那张用回形针；照片缩到九成，给它们留地方。
    func photo(_ index: Int, _ size: CGSize) -> CGImage? {
        let shots = spread.shots(), k: CGFloat = 0.9
        guard shots.indices.contains(index) else { return nil }
        return Kit.picture(size, spread.scale) { x in
            var r = SRGroundDice(spread.seed &+ 9 &+ UInt32(index))
            x.translateBy(x: size.width / 2, y: size.height / 2)
            old(shots[index], CGRect(x: -size.width * k / 2, y: -size.height * k / 2, width: size.width * k, height: size.height * k), &r, in: x)
            guard index == 0 else { return clip(CGPoint(x: -size.width * 0.25, y: -size.height * 0.36), w * k, 2, in: x) }
            tape(CGPoint(x: -size.width * 0.34, y: -size.height * 0.375), CGSize(width: w * 0.135, height: w * 0.0414), -44, &r, in: x)
            tape(CGPoint(x: size.width * 0.345, y: size.height * 0.38), CGSize(width: w * 0.126, height: w * 0.0414), -40, &r, in: x)
        }
    }
    /// 贴久了跟着纸一起黄，再用胶带或回形针固定。i 决定用哪样。
    func fixed(_ image: CGImage, _ size: CGSize, _ i: Int, isClip: Bool) -> CGImage {
        let box = CGRect(origin: .zero, size: size), wide = size.width > w * 0.2
        return Kit.picture(size, spread.scale) { x in
            Kit.put(image, box, in: x); x.setBlendMode(.sourceAtop); x.setFillColor(Kit.rgb(176, 128, 62, 0.15)); x.fill(box); x.setBlendMode(.normal)
            var r = SRGroundDice(spread.seed &+ 77 &+ UInt32(i))
            if isClip { let base = w * (wide ? 0.82 : 0.62); clip(CGPoint(x: size.width * (wide ? 0.74 : 0.34), y: base * 0.078), base, 3, in: x) }
            else { tape(CGPoint(x: size.width * CGFloat(0.5 + (r.roll() - 0.5) * 0.12), y: w * 0.02), CGSize(width: min(size.width * 0.52, w * 0.13), height: w * 0.034), (r.roll() - 0.5) * 9, &r, in: x) }
        }
    }
    /// 米白边的一张，晒黄了，右下角折过，药膜从折角往里裂。
    private func old(_ image: CGImage, _ r: CGRect, _ dice: inout SRGroundDice, in x: CGContext) {
        x.setFillColor(Kit.rgb(240, 235, 229)); x.fill(r)
        let inner = r.insetBy(dx: w * 0.0225, dy: w * 0.0225)
        Kit.fill(image, inner, in: x); x.setLineWidth(0.5); x.setStrokeColor(Kit.rgb(40, 30, 50, 0.18)); x.stroke(inner)
        x.saveGState(); x.clip(to: r); x.setBlendMode(.multiply); x.setFillColor(Kit.rgb(240, 214, 164, 0.42)); x.fill(r)
        Kit.linear([Kit.rgb(255, 255, 255, 0), Kit.rgb(150, 110, 60, 0.20)], [0, 1], from: r.origin, to: CGPoint(x: r.minX + r.width * 0.4, y: r.maxY), in: x)
        x.setBlendMode(.normal); x.setLineCap(.round); x.setLineJoin(.round)
        let q = w * 0.06, step = Double(w) * 0.0042
        func crack(_ from: CGPoint, _ angle: Double, _ length: Double, _ z: Double) {
            var p = from, a = angle, t = 0.0
            while t < length {
                let n = 1 - t / length
                a += (dice.roll() - 0.5) * 0.85
                let to = CGPoint(x: Double(p.x) + cos(a) * step, y: Double(p.y) + sin(a) * step)
                x.setLineWidth(CGFloat((0.18 + 0.34 * n) * z)); x.setStrokeColor(Kit.rgb(247, 236, 212, 0.20 + 0.42 * n)); Kit.trace([p, to], in: x); x.strokePath()
                if z > 0.6, dice.roll() < 0.10 { crack(to, a + (dice.roll() < 0.5 ? -0.8 : 0.8), length * 0.28 * n, z * 0.6) }
                p = to; t += step; a += (-0.86 - a) * 0.12
            }
        }
        for i in 0..<4 { let u = (Double(i) + 0.5) / 4; crack(CGPoint(x: r.maxX - q * CGFloat(1 - u), y: r.maxY - q * 1.15 * CGFloat(u)), -1.36 + u, Double(w) * (0.05 + dice.roll() * 0.07), 1) }
        let a = CGPoint(x: r.maxX - q, y: r.maxY), b = CGPoint(x: r.maxX, y: r.maxY - q * 1.15)
        x.setStrokeColor(Kit.rgb(255, 250, 236, 0.85)); x.setLineWidth(0.9); Kit.trace([a, b], in: x); x.strokePath()
        x.setStrokeColor(Kit.rgb(70, 46, 20, 0.35)); x.setLineWidth(0.6); Kit.trace([CGPoint(x: a.x + 1, y: a.y), CGPoint(x: b.x, y: b.y + 1.1)], in: x); x.strokePath()
        Kit.trace([a, b, CGPoint(x: r.maxX, y: r.maxY)], close: true, in: x); x.clip()
        Kit.linear([Kit.rgb(90, 60, 24, 0.30), Kit.rgb(90, 60, 24, 0.04)], [0, 1], from: CGPoint(x: r.maxX, y: r.maxY), to: CGPoint(x: r.maxX - q * 0.5, y: r.maxY - q * 0.55), in: x)
        x.restoreGState()
    }
    /// 黄了的胶带，两头是撕出来的锯齿。c 是正中，turn 是度。
    func tape(_ c: CGPoint, _ size: CGSize, _ turn: Double, _ r: inout SRGroundDice, in x: CGContext) {
        let u = spread.unit, wide = size.width, high = size.height, n = 9
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0...n {
            left.append(CGPoint(x: (CGFloat(i & 1) * 1.7 + CGFloat(r.roll()) * 0.7) * u, y: high * CGFloat(i) / CGFloat(n)))
            right.append(CGPoint(x: wide - (CGFloat(i & 1) * 1.7 + CGFloat(r.roll()) * 0.7) * u, y: high * (1 - CGFloat(i) / CGFloat(n))))
        }
        let edge = Array(left.reversed()) + Array(right.reversed())
        x.saveGState(); x.translateBy(x: c.x, y: c.y); x.rotate(by: turn * .pi / 180); x.translateBy(x: -wide / 2, y: -high / 2)
        x.saveGState(); Kit.shadow(0.8, 1.2, 2.2, Kit.rgb(30, 18, 6, 0.45), spread.scale, in: x)
        x.setFillColor(Kit.rgb(208, 170, 96, 0.70)); Kit.trace(edge, close: true, in: x); x.fillPath(); x.restoreGState()
        Kit.trace(edge, close: true, in: x); x.clip()
        Kit.linear([Kit.rgb(255, 240, 196, 0.28), Kit.rgb(255, 240, 196, 0.10), Kit.rgb(120, 76, 20, 0.05), Kit.rgb(90, 54, 14, 0.22)], [0, 0.16, 0.8, 1], from: .zero, to: CGPoint(x: 0, y: high), in: x)
        for i in 0..<9 {
            let a = CGFloat(r.roll()) * wide, d = CGFloat(r.roll() * 14 - 7) * u
            x.setStrokeColor(i & 1 == 1 ? Kit.rgb(255, 248, 220, 0.22) : Kit.rgb(110, 68, 16, 0.13)); x.setLineWidth(0.3 + CGFloat(r.roll()) * 0.5)
            x.move(to: CGPoint(x: a, y: -1)); x.addQuadCurve(to: CGPoint(x: a + d * 0.4, y: high + 1), control: CGPoint(x: a + d, y: high / 2)); x.strokePath()
        }
        for _ in 0..<26 {
            x.setFillColor(Kit.rgb(74, 48, 18, 0.12 + r.roll() * 0.3))
            let at = CGFloat(r.roll()) * wide, y = r.roll() < 0.5 ? r.roll() * 0.12 : 1 - r.roll() * 0.12
            Kit.dot(CGPoint(x: at, y: CGFloat(y) * high), (0.25 + CGFloat(r.roll()) * 0.6) * u, in: x)
        }
        x.restoreGState()
    }
    /// 锈了的回形针。base 是按多宽的页算它的大小。
    func clip(_ c: CGPoint, _ base: CGFloat, _ turn: Double, in x: CGContext) {
        let wide = base * 0.052, high = base * 0.150, m = wide / 2, a = wide * 0.30, b = wide * 0.19, t = high * 0.10, e = high * 0.94, s = base * 0.0088, wire = CGMutablePath()
        wire.move(to: CGPoint(x: m - a, y: high * 0.34)); wire.addLine(to: CGPoint(x: m - a, y: e - a))
        wire.addArc(center: CGPoint(x: m, y: e - a), radius: a, startAngle: .pi, endAngle: 0, clockwise: true)
        wire.addLine(to: CGPoint(x: m + a, y: t + a))
        wire.addArc(center: CGPoint(x: m + a - (a + b) / 2, y: t + (a + b) / 2), radius: (a + b) / 2, startAngle: 0, endAngle: .pi, clockwise: true)
        wire.addLine(to: CGPoint(x: m - b, y: high * 0.74 - b * 0.9))
        wire.addArc(center: CGPoint(x: m - b * 0.1, y: high * 0.74 - b * 0.9), radius: b * 0.9, startAngle: .pi, endAngle: 0, clockwise: true)
        wire.addLine(to: CGPoint(x: m + b * 0.8, y: high * 0.30))
        func draw(_ o: CGFloat, _ width: CGFloat, _ color: CGColor, _ down: CGFloat = 0) { x.saveGState(); x.translateBy(x: o, y: o + down); x.addPath(wire); x.setLineWidth(width); x.setStrokeColor(color); x.strokePath(); x.restoreGState() }
        x.saveGState(); x.translateBy(x: c.x, y: c.y); x.rotate(by: turn * .pi / 180); x.translateBy(x: -wide / 2, y: -high / 2); x.setLineCap(.round); x.setLineJoin(.round)
        draw(1.3, s * 1.25, Kit.rgb(24, 14, 4, 0.38), 0.6)
        // 锈只沾在铁丝上，所以单独一层。
        x.beginTransparencyLayer(auxiliaryInfo: nil)
        draw(0, s, Kit.rgb(74, 66, 56)); draw(-0.25, s * 0.72, Kit.rgb(141, 132, 116)); draw(-0.5, s * 0.30, Kit.rgb(240, 232, 214))
        x.setBlendMode(.sourceAtop)
        var r = SRGroundDice(41)
        for _ in 0..<40 { x.setFillColor(Kit.rgb(150, 66, 20, 0.2 + r.roll() * 0.45)); let at = CGPoint(x: r.roll() * Double(wide), y: r.roll() * Double(high) * 0.55); Kit.dot(at, 0.4 + CGFloat(r.roll()) * 1.6, in: x) }
        x.endTransparencyLayer(); x.restoreGState()
    }
    /// 一件东西留下的痕迹：冲印的老照片，白边，中间一道折痕。
    func print(_ item: SRPassportContent.Item, side: CGFloat) -> CGImage {
        var r = SRGroundDice(Kit.seed(item.name) ^ spread.seed)
        let n = max(1, Int((side * spread.scale).rounded())), edge = SRPassportSurvivalSpread.sheet(CGRect(x: side * 0.11, y: side * 0.04, width: side * 0.78, height: side * 0.92), &r, rag: 0.06)
        let near = SRPassportSurvivalField(&r, 64), fine = SRPassportSurvivalField(&r, 128), (light, alpha) = spread.relief(item, n, part: 0.7)
        let k = 512 / Double(n), size = Double(n), shift = Int((size * 0.018).rounded()) * (n + 1)
        let photo = Kit.pixels(CGSize(width: n, height: n), 1) { px, py in
            let i = Int(px), j = Int(py), o = j * n + i, u = Double(i) * k, v = Double(j) * k, x = Double(i) / size, y = Double(j) / size
            let fibre = fine.value(u * 0.9, v * 0.13) * 0.5 + fine.value(u * 0.16, v * 0.8 + 40) * 0.5, speck = fine.value(u * 0.52, v * 0.52), wide = near.value(u / 90, v / 90)
            let inside = Kit.step(0.072, 0.078, Float(min(min(x - 0.11, 0.89 - x), min(y - 0.04, 0.96 - y))))
            let shade = Double(alpha[max(0, o - shift)]), t = alpha[o] > 0.02 ? 0.16 + Double(light[o]) * 0.74 : 0.5 - shade * 0.26 + (wide - 0.5) * 0.1
            let vignette = 1 - 0.4 * pow(hypot(x - 0.5, y - 0.5) * 1.5, 2.4), g = Kit.clamp(Float(t * vignette + (speck - 0.5) * 0.13))
            let white = Float(0.95 + fibre * 0.07) - Kit.step(0.55, 0.95, Float(near.value(u / 60, v / 60 + 9))) * 0.09
            var c = Kit.blend(Kit.dim(SIMD3(0.886, 0.851, 0.761), white), SIMD3(0.149, 0.129, 0.106) + Kit.dim(SIMD3(0.745, 0.690, 0.573), g), inside)
            let fold = (Double(i) - size * 0.5) * 0.42 + Double(j) - size * 0.62 + (near.value(u / 14, 3) - 0.5) * 24 / k
            if abs(fold) < 1.3 / k { c += SIMD3(repeating: 0.2) }
            return SIMD4(c, 1)
        }
        return Kit.picture(CGSize(width: side, height: side), spread.scale) { x in Kit.trace(edge, close: true, in: x); x.clip(); Kit.put(photo, CGRect(x: 0, y: 0, width: side, height: side), in: x) }
    }
}

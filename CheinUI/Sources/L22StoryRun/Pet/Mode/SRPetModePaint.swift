#if canImport(UIKit)
import SwiftUI
import UIKit

/// 把台上的东西画出来。路径和颜色每样只做一次，之后每帧只摆位置。
@MainActor final class SRPetModeSketch {
    struct Line { var path: Path, width: Double, isStroke: Bool, gradient: Gradient, from: CGPoint, to: CGPoint, move: SRPetModeArt.Move, pivot: SRPetModePoint }
    let lines: [Line]
    init(_ art: SRPetModeArt) {
        lines = art.strokes.map { s in
            var path = Path(), width = 0.0, isStroke = false
            switch s.shape {
            case .block(let x, let y, let w, let h, let r): path.addRoundedRect(in: CGRect(x: x - w / 2, y: y, width: w, height: h), cornerSize: CGSize(width: min(r, w / 2), height: min(r, h / 2)))
            case .oval(let x, let y, let rx, let ry): path.addEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
            case .polygon(let p): path.addLines(p.map { CGPoint(x: $0.x, y: $0.y) }); path.closeSubpath()
            case .line(let p, let w): path.addLines(p.map { CGPoint(x: $0.x, y: $0.y) }); width = w; isStroke = true
            case .ring(let x, let y, let r, let w): path.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)); width = w; isStroke = true
            }
            // 光从左上来：左边亮一点，右边暗一点，平的画也有个体积。
            let c = SRGroundRGB(hex: s.color), b = path.boundingRect
            return Line(path: path, width: width, isStroke: isStroke, gradient: Gradient(colors: [c.mixed(.white, 0.16).color, c.color, c.mixed(.black, 0.24).color]),
                        from: CGPoint(x: b.minX, y: b.maxY), to: CGPoint(x: b.maxX, y: b.minY), move: s.move, pivot: s.pivot)
        }
    }
    private static var things: [SRPetModeThing: SRPetModeSketch] = [:], parts: [SRPetModePart: SRPetModeSketch] = [:]
    static func of(_ thing: SRPetModeThing) -> SRPetModeSketch { if let s = things[thing] { return s }; let s = SRPetModeSketch(.of(thing)); things[thing] = s; return s }
    static func of(_ part: SRPetModePart) -> SRPetModeSketch { if let s = parts[part] { return s }; let s = SRPetModeSketch(.of(part)); parts[part] = s; return s }

    /// 已经挪到脚底、放大好了；y 向上。
    func draw(_ context: GraphicsContext, spin: Double, glow: Double, time: Double, turnsFlat: Bool) {
        for l in lines {
            var c = context
            switch l.move {
            case .still: break
            case .spin, .hand:
                c.translateBy(x: l.pivot.x, y: l.pivot.y)
                if turnsFlat { c.scaleBy(x: cos(spin), y: 1) } else { c.rotate(by: .radians(-spin)) }
                c.translateBy(x: -l.pivot.x, y: -l.pivot.y)
            case .key: c.translateBy(x: 0, y: -0.28 * glow)
            case .open:
                if l.pivot.x == 0 { c.opacity *= 0.3 + 0.7 * min(1, glow) } else { c.translateBy(x: l.pivot.x, y: 0); c.scaleBy(x: 1 - 0.72 * min(1, glow), y: 1); c.translateBy(x: -l.pivot.x, y: 0) }
            case .shake:
                c.translateBy(x: l.pivot.x, y: l.pivot.y); c.rotate(by: .radians(sin(time * 0.9) * 0.012 + sin(time * 9) * 0.3 * glow)); c.translateBy(x: -l.pivot.x, y: -l.pivot.y)
            }
            let shade = GraphicsContext.Shading.linearGradient(l.gradient, startPoint: l.from, endPoint: l.to)
            if l.isStroke { c.stroke(l.path, with: shade, style: StrokeStyle(lineWidth: l.width, lineCap: .round, lineJoin: .round)) } else { c.fill(l.path, with: shade) }
        }
    }
}

/// 一层台面：前面一层、后面一层各用一次。
@MainActor struct SRPetModePaint {
    let camera: DGCamera, colors: SRPetModeColors, time: Double
    /// 影子剪影和照片要用宠物自己的图。
    var ghost: Image?, ghostAspect = 480.0 / 508, photos: [Image] = []

    func draw(_ items: [SRPetModeItem], _ context: GraphicsContext) {
        var photo = 0
        let shown = items.reduce(0) { if case .photo = $1.art { return $0 + 1 }; return $0 }
        for item in items.sorted(by: { $0.spot.distance > $1.spot.distance }) {
            let p = camera.project(item.spot, height: item.height), k = p.scale * item.scale
            guard item.spot.distance > 1, k.isFinite, k > 0 else { continue }
            var c = context
            c.opacity *= min(1, max(0, item.alpha))
            switch item.art {
            case .thing(let thing):
                shadow(c, item, width: thing.size.width * item.scale)
                stand(&c, p, k, item.angle)
                SRPetModeSketch.of(thing).draw(c, spin: item.spin, glow: item.glow, time: time, turnsFlat: thing == .sign)
            case .part(let part):
                stand(&c, p, k, item.angle)
                SRPetModeSketch.of(part).draw(c, spin: 0, glow: 0, time: time, turnsFlat: false)
            case .paper(let paper, let mark):
                c.translateBy(x: p.x, y: p.y); c.rotate(by: .radians(item.angle)); Self.paper(paper, mark: mark, c, unit: k)
            case .tag(let name): shadow(c, item, width: 6 * item.scale); c.translateBy(x: p.x, y: p.y - 3.2 * k); c.rotate(by: .radians(item.angle)); tag(name, c, k)
            case .drop:
                stand(&c, p, k, 0)
                var path = Path(); path.move(to: CGPoint(x: 0, y: 1.1)); path.addCurve(to: CGPoint(x: 0, y: -0.8), control1: CGPoint(x: 0.75, y: 0.1), control2: CGPoint(x: 0.75, y: -0.8)); path.addCurve(to: CGPoint(x: 0, y: 1.1), control1: CGPoint(x: -0.75, y: -0.8), control2: CGPoint(x: -0.75, y: 0.1))
                c.fill(path, with: .color(SRGroundRGB(95, 147, 196).color.opacity(0.9))); c.stroke(path, with: .color(.white.opacity(0.55)), lineWidth: 0.08)
            case .pad(let r):
                let rx = r * p.scale, ry = rx * DGCamera.eye / item.spot.distance, side = 0.5 * p.scale, top = CGRect(x: p.x - rx, y: p.y - ry, width: rx * 2, height: ry * 2)
                c.fill(Path(ellipseIn: top.offsetBy(dx: 0, dy: side)), with: .color(colors.pad.mixed(.black, 0.35).color))
                c.fill(Path(ellipseIn: top), with: .color(colors.pad.mixed(colors.accent, item.glow).color)); c.stroke(Path(ellipseIn: top), with: .color(colors.ink.color.opacity(0.55)), lineWidth: 1.5)
            case .dash(let long):
                let w = (long ? 2.3 : 0.85) * p.scale * (1 + item.glow * 0.15), h = 0.84 * p.scale * (1 + item.glow * 0.15)
                c.fill(Path(roundedRect: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), cornerRadius: h / 2), with: .color(colors.ink.mixed(colors.accent, item.glow >= 1 ? 1 : 0).color))
            case .word(let text):
                let t = c.resolve(Text(text).font(.system(size: max(8, k * 0.9), weight: .heavy, design: colors.look == .paper ? .serif : .default)).foregroundColor(colors.ink.mixed(colors.accent, item.glow).color))
                c.draw(t, at: CGPoint(x: p.x, y: p.y), anchor: .bottom)
            case .die(let face, let sides): die(face, sides, c, item, p, k)
            case .ghost(let tall): silhouette(tall, c, p)
            case .photo: photo += 1; print(photos.count - shown + photo - 1, c, p, k, item.angle)
            case .clock(let angle, let tolerance, let radius): clock(angle, tolerance, radius * p.scale, c, p)
            case .ball: ball(c, p, k * SRPetModeBall.radius, item.angle)
            case .cookie: Self.cookie(c, center: CGPoint(x: p.x, y: p.y), radius: k * 0.75)
            case .puff:
                let r = k
                c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .radialGradient(Gradient(colors: [colors.pad.mixed(.white, 0.4).color, colors.pad.color.opacity(0)]), center: CGPoint(x: p.x, y: p.y), startRadius: 0, endRadius: r))
            }
        }
    }

    private func stand(_ c: inout GraphicsContext, _ p: (x: Double, y: Double, scale: Double), _ k: Double, _ angle: Double) { c.translateBy(x: p.x, y: p.y); c.scaleBy(x: k, y: -k); c.rotate(by: .radians(-angle)) }

    private func shadow(_ c: GraphicsContext, _ item: SRPetModeItem, width: Double) {
        guard colors.shadowAlpha > 0 else { return }
        let p = camera.project(item.spot), rx = max(4, width * 0.62 * p.scale), ry = max(2, rx * 0.5 * DGCamera.eye / item.spot.distance)
        var s = c
        s.translateBy(x: p.x, y: p.y); s.scaleBy(x: 1, y: ry / rx)
        s.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)), with: .radialGradient(Gradient(colors: [colors.shadow.color.opacity(colors.shadowAlpha), colors.shadow.color.opacity(0)]), center: .zero, startRadius: rx * 0.2, endRadius: rx))
    }

    private func die(_ face: Int, _ sides: Int, _ context: GraphicsContext, _ item: SRPetModeItem, _ p: (x: Double, y: Double, scale: Double), _ k: Double) {
        shadow(context, item, width: item.scale * 1.8 / (1 + item.height * 0.12))
        var c = context
        c.translateBy(x: p.x, y: p.y - k); c.rotate(by: .radians(item.angle))
        if sides == 20 {
            func hex(_ r: Double) -> [CGPoint] { (0..<6).map { let a = Double($0) * .pi / 3 - .pi / 2; return CGPoint(x: cos(a) * r, y: sin(a) * r) } }
            let out = hex(k), inner = [CGPoint(x: 0, y: -k * 0.62), CGPoint(x: k * 0.58, y: k * 0.4), CGPoint(x: -k * 0.58, y: k * 0.4)]
            var body = Path(); body.addLines(out); body.closeSubpath()
            c.fill(body, with: .linearGradient(Gradient(colors: [SRGroundRGB(214, 84, 66).color, SRGroundRGB(140, 32, 24).color]), startPoint: CGPoint(x: -k, y: -k), endPoint: CGPoint(x: k, y: k)))
            var edge = Path(); edge.addLines(inner); edge.closeSubpath()
            for (i, a) in inner.enumerated() { for j in [i * 2, (i * 2 + 1) % 6, (i * 2 + 5) % 6] { edge.move(to: a); edge.addLine(to: out[j]) } }
            c.fill(Path { $0.addLines(inner); $0.closeSubpath() }, with: .color(SRGroundRGB(184, 55, 42).color)); c.stroke(edge, with: .color(SRGroundRGB(255, 217, 192).color.opacity(0.7)), lineWidth: 1.2)
            c.draw(c.resolve(Text("\(face)").font(.system(size: max(8, k * 0.56), weight: .heavy, design: .rounded)).foregroundColor(SRGroundRGB(255, 244, 220).color)), at: CGPoint(x: 0, y: k * 0.1))
        } else {
            let r = CGRect(x: -k, y: -k, width: k * 2, height: k * 2)
            c.fill(Path(roundedRect: r, cornerRadius: k * 0.3), with: .linearGradient(Gradient(colors: [.white, SRGroundRGB(214, 206, 188).color]), startPoint: CGPoint(x: -k, y: -k), endPoint: CGPoint(x: k, y: k)))
            let spots = Self.pips[min(6, max(1, face)) - 1]
            let d = k * (face == 1 ? 0.27 : 0.18), ink = face == 1 ? SRGroundRGB(174, 56, 38).color : SRGroundRGB(28, 31, 38).color
            for s in spots { c.fill(Path(ellipseIn: CGRect(x: s.0 * k * 0.53 - d, y: s.1 * k * 0.53 - d, width: d * 2, height: d * 2)), with: .color(ink)) }
        }
    }

    private static let pips: [[(Double, Double)]] = [[(0, 0)], [(-1, -1), (1, 1)], [(-1, -1), (0, 0), (1, 1)], [(-1, -1), (1, -1), (-1, 1), (1, 1)], [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)], [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)]]

    private func silhouette(_ tall: Double, _ c: GraphicsContext, _ p: (x: Double, y: Double, scale: Double)) {
        let h = tall * p.scale * SRPetPlace.cellHeight, w = h * ghostAspect, rect = CGRect(x: p.x - w / 2, y: p.y - h * (1 - SRPetPlace.foot), width: w, height: h)
        guard let ghost else { c.fill(Path(ellipseIn: rect.insetBy(dx: w * 0.24, dy: h * 0.14)), with: .color(colors.ink.color)); return }
        c.drawLayer { layer in layer.draw(ghost, in: rect); layer.blendMode = .sourceIn; layer.fill(Path(rect), with: .color(colors.ink.color)) }
    }

    private func print(_ i: Int, _ context: GraphicsContext, _ p: (x: Double, y: Double, scale: Double), _ k: Double, _ angle: Double) {
        var c = context
        let w = 2.5 * k, h = 2.84 * k, inside = CGRect(x: -w * 0.445, y: -h * 0.452, width: w * 0.89, height: h * 0.76)
        c.translateBy(x: p.x, y: p.y); c.rotate(by: .radians(angle))
        c.fill(Path(CGRect(x: -w / 2, y: -h / 2, width: w, height: h)), with: .color(SRGroundRGB(255, 253, 246).color))
        c.fill(Path(inside), with: .linearGradient(Gradient(colors: [colors.ground.mixed(.white, 0.3).color, colors.pad.color]), startPoint: CGPoint(x: 0, y: inside.minY), endPoint: CGPoint(x: 0, y: inside.maxY)))
        guard photos.indices.contains(i) else { return }
        c.clip(to: Path(inside)); let tall = inside.width / ghostAspect
        c.draw(photos[i], in: CGRect(x: inside.minX, y: inside.minY - tall * 0.06, width: inside.width, height: tall))
    }

    private func clock(_ angle: Double, _ tolerance: Double, _ r: Double, _ context: GraphicsContext, _ p: (x: Double, y: Double, scale: Double)) {
        var c = context
        c.translateBy(x: p.x, y: p.y)
        c.stroke(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .color(colors.ink.color.opacity(0.4)), lineWidth: 5)
        var arc = Path(); arc.addArc(center: .zero, radius: r, startAngle: .radians(-.pi / 2 - tolerance), endAngle: .radians(-.pi / 2 + tolerance), clockwise: false)
        c.stroke(arc, with: .color(colors.accent.color), style: StrokeStyle(lineWidth: 13, lineCap: .butt))
        let d = 11.0
        c.fill(Path(ellipseIn: CGRect(x: sin(angle) * r - d, y: -cos(angle) * r - d, width: d * 2, height: d * 2)), with: .color(colors.ink.color))
    }

    private func ball(_ context: GraphicsContext, _ p: (x: Double, y: Double, scale: Double), _ r: Double, _ angle: Double) {
        var c = context
        c.translateBy(x: p.x, y: p.y - r); c.rotate(by: .radians(angle)); Self.ball(c, radius: r, look: colors.look)
    }

    /// 四套主题四种球：纸团、红白皮球、雪球、亮球。
    static func ball(_ c: GraphicsContext, radius r: Double, look: DGLook) {
        let circle = Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), light = CGPoint(x: -r * 0.32, y: -r * 0.42)
        func round(_ a: SRGroundRGB, _ b: SRGroundRGB, _ d: SRGroundRGB) { c.fill(circle, with: .radialGradient(Gradient(stops: [.init(color: a.color, location: 0), .init(color: b.color, location: 0.45), .init(color: d.color, location: 1)]), center: light, startRadius: 0, endRadius: r * 1.6)) }
        switch look {
        case .paper: round(.white, SRGroundRGB(239, 228, 200), SRGroundRGB(184, 159, 110))
        case .survival: round(.white, SRGroundRGB(238, 244, 249), SRGroundRGB(169, 188, 205))
        case .cyber: round(SRGroundRGB(255, 217, 240), SRGroundRGB(255, 95, 191), SRGroundRGB(122, 31, 107))
        case .stardust:
            c.fill(circle, with: .color(SRGroundRGB(226, 73, 47).color)); var band = c; band.clip(to: circle); band.fill(Path(CGRect(x: -r, y: -r * 0.28, width: r * 2, height: r * 0.56)), with: .color(SRGroundRGB(255, 246, 230).color))
            c.fill(circle, with: .radialGradient(Gradient(colors: [.white.opacity(0.5), .white.opacity(0)]), center: light, startRadius: 0, endRadius: r * 0.8))
        }
    }

    static func cookie(_ c: GraphicsContext, center: CGPoint, radius r: Double) {
        c.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)), with: .radialGradient(Gradient(colors: [SRGroundRGB(224, 167, 96).color, SRGroundRGB(201, 138, 69).color, SRGroundRGB(169, 108, 48).color]), center: CGPoint(x: center.x - r * 0.28, y: center.y - r * 0.44), startRadius: 0, endRadius: r * 1.7))
        for s in [(-0.32, -0.36, 0.17), (0.28, -0.48, 0.15), (0.4, 0.16, 0.19), (-0.16, 0.32, 0.17)] as [(Double, Double, Double)] {
            c.fill(Path(ellipseIn: CGRect(x: center.x + (s.0 - s.2) * r, y: center.y + (s.1 - s.2) * r, width: s.2 * 2 * r, height: s.2 * 2 * r)), with: .color(SRGroundRGB(74, 42, 20).color))
        }
    }

    private func tag(_ name: String, _ c: GraphicsContext, _ k: Double) {
        let w = 9.6 * k, h = 6.4 * k
        var path = Path(); path.addLines([CGPoint(x: -w * 0.36, y: -h / 2), CGPoint(x: w / 2, y: -h / 2), CGPoint(x: w / 2, y: h / 2), CGPoint(x: -w * 0.36, y: h / 2), CGPoint(x: -w / 2, y: 0)]); path.closeSubpath()
        c.fill(path, with: .color(SRGroundRGB(230, 211, 166).color)); c.fill(Path(ellipseIn: CGRect(x: -w * 0.4, y: -h * 0.07, width: h * 0.14, height: h * 0.14)), with: .color(SRGroundRGB(122, 74, 30).color))
        let short = String(name.prefix(8)), size = min(h * 0.33, w * 0.68 / Double(max(1, short.count)))
        guard size > 5 else { return }
        c.draw(c.resolve(Text(short).font(.system(size: size, weight: .bold)).foregroundColor(SRGroundRGB(43, 28, 16).color)), at: CGPoint(x: w * 0.06, y: 0))
    }

    /// 一张纸，中心在原点；unit 是一个单位几个点。横的 1.95 × 1.3，竖的 1.26 × 1.7。
    static func paper(_ paper: SRPetModePaper, mark: Int, _ context: GraphicsContext, unit: Double) {
        let W = paper.isTall ? 200.0 : 300.0, H = paper.isTall ? 270.0 : 200.0, s = (paper.isTall ? 1.7 : 1.3) / H * unit
        var c = context
        c.scaleBy(x: s, y: s); c.translateBy(x: -W / 2, y: -H / 2)
        func rgb(_ hex: String) -> Color { SRGroundRGB(hex: hex).color }
        func fill(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) { c.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color)) }
        func dot(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: Color) { c.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(color)) }
        func line(_ p: [(Double, Double)], _ w: Double, _ color: Color, dash: [CGFloat] = []) { var path = Path(); path.addLines(p.map { CGPoint(x: $0.0, y: $0.1) }); c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round, dash: dash)) }
        let ink = rgb("#42362c").opacity(0.75)
        func hand(_ x: Double, _ y: Double, _ w: Double, _ a: Double, _ width: Double = 2) {
            var points: [(Double, Double)] = []
            for i in stride(from: 0.0, to: w, by: 5) { let up = sin(i * 1.7 + y) * a, down = sin(i * 0.6) * a * 0.6; points.append((x + i, y + up + down)) }
            line(points, width, ink)
        }
        let base = switch paper { case .card: "#f0e2c0"; case .letter: "#efe6d2"; case .poster: "#f7f1df"; case .sketch: "#fbf6e8"; case .notice: "#f3d9a0"; case .stamp: "#fff7e6"; case .note: "#f4f1e6"; case .ticket: "#e9d9b2" }
        fill(0, 0, W, H, rgb(base))
        switch paper {
        case .card:
            for i in 0..<6 { hand(16, 34 + Double(i) * 25, 100 + Double(i * 37 % 26), 3) }
            line([(150, 18), (150, 182)], 1, ink); for y in [108.0, 136, 164] { line([(170, y), (284, y)], 1, ink) }
            hand(176, 128, 60, 4); line([(236, 16), (282, 16), (282, 70), (236, 70), (236, 16)], 2, ink, dash: [4, 4])
        case .letter: line([(0, 0), (150, 112), (300, 0)], 1.5, ink); dot(150, 112, 21, 21, rgb("#a3271c")); dot(144, 105, 8, 8, .white.opacity(0.3))
        case .poster:
            dot(100, 132, 48, 42, rgb("#e08a3c"))
            for ear in [[(60, 108), (64, 64), (92, 92)], [(140, 108), (136, 64), (108, 92)]] as [[(Double, Double)]] { var path = Path(); path.addLines(ear.map { CGPoint(x: $0.0, y: $0.1) }); path.closeSubpath(); c.fill(path, with: .color(rgb("#e08a3c"))) }
            for x in [82.0, 118] { dot(x, 126, 6, 6, rgb("#2a1a10")) }; dot(100, 142, 4, 4, rgb("#2a1a10"))
            hand(40, 206, 120, 4); hand(56, 232, 90, 4); fill(40, 22, 120, 22, rgb("#c43a2a"))
        case .sketch:
            var hill = Path(); hill.move(to: CGPoint(x: 14, y: 170)); hill.addQuadCurve(to: CGPoint(x: 100, y: 150), control: CGPoint(x: 60, y: 90)); hill.addQuadCurve(to: CGPoint(x: 188, y: 160), control: CGPoint(x: 140, y: 70)); c.stroke(hill, with: .color(ink), lineWidth: 2.5)
            hand(20, 200, 150, 3); hand(30, 216, 120, 2); line([(116, 206), (182, 206), (182, 254), (116, 254), (116, 206)], 2, ink, dash: [5, 5])
        case .note:
            for y in stride(from: 34.0, to: 200, by: 27) { line([(0, y), (300, y)], 1, rgb("#466eaa").opacity(0.35)) }
            for (i, w) in [150.0, 210, 120].enumerated() { hand(24, 56 + Double(i) * 54, w, 5, 2.4) }
            c.stroke(Path(ellipseIn: CGRect(x: 18, y: 86, width: 156, height: 48)), with: .color(rgb("#b3261e").opacity(0.8)), lineWidth: 3)
        case .ticket:
            fill(0, 0, 300, 40, rgb("#a5281f")); fill(0, 160, 300, 40, rgb("#a5281f")); line([(236, 0), (236, 200)], 2, rgb("#7a4a1e"), dash: [6, 6])
            c.draw(c.resolve(Text("电 影 票").font(.system(size: 24, weight: .bold, design: .serif)).foregroundColor(rgb("#f7e7bd"))), at: CGPoint(x: 118, y: 20)); c.draw(c.resolve(Text("4 排 7 座").font(.system(size: 40, weight: .bold, design: .serif)).foregroundColor(rgb("#3a1d12"))), at: CGPoint(x: 118, y: 100))
        case .notice: fill(0, 0, 300, 36, rgb("#b3261e")); for i in 0..<5 { hand(26, 66 + Double(i) * 24, 220 - Double(i) * 18, 4) }
        case .stamp: fill(20, 20, 260, 160, rgb("#2f7d6b")); dot(150, 100, 56, 56, rgb("#f7e7b4")); c.stroke(Path(ellipseIn: CGRect(x: 116, y: 66, width: 68, height: 68)), with: .color(rgb("#2f7d6b")), lineWidth: 7)
        }
        guard mark > 0 else { return }
        let red = rgb("#a5281b").opacity(0.86)
        c.translateBy(x: W * 0.7, y: H * (paper.isTall ? 0.8 : 0.32)); c.rotate(by: .radians(-0.22))
        for (r, w) in [(40, 4), (32, 2)] as [(Double, Double)] { c.stroke(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .color(red), lineWidth: w) }
        c.draw(c.resolve(Text("\(mark)").font(.system(size: 30, weight: .bold)).foregroundColor(red)), at: .zero)
    }

    /// 手该怎么动：转、点、往上甩、左右拖。moving 为假时画成静止的高亮。
    func cue(_ cue: SRPetModeCue, _ context: GraphicsContext, moving: Bool) {
        let p = camera.project(cue.spot, height: cue.height), t = moving ? time : 0, size = ([.turn: 128, .tap: 120, .up: 62, .side: 116] as [SRPetModeCue.Kind: Double])[cue.kind] ?? 100, k = size / 128
        var c = context
        c.translateBy(x: p.x, y: p.y)
        var path = Path()
        switch cue.kind {
        case .turn:
            c.rotate(by: .radians(t * 3.4)); path.addArc(center: .zero, radius: 46, startAngle: .radians(-0.4), endAngle: .radians(3.9), clockwise: false)
            path.move(to: CGPoint(x: 22, y: -34)); path.addLine(to: CGPoint(x: 44, y: -16)); path.addLine(to: CGPoint(x: 50, y: -44))
        case .tap:
            let u = moving ? (t * 1.3).truncatingRemainder(dividingBy: 1) : 0.6
            c.scaleBy(x: 0.55 + u * 0.6, y: 0.55 + u * 0.6); if moving { c.opacity *= 1 - u * u }
            path.addEllipse(in: CGRect(x: -48, y: -48, width: 96, height: 96))
        case .up:
            let u = moving ? (t * 0.9).truncatingRemainder(dividingBy: 1) : 0.5
            c.translateBy(x: 0, y: -u * 2.4 * p.scale); if moving { c.opacity *= sin(u * .pi) }
            path.move(to: CGPoint(x: 0, y: 44)); path.addLine(to: CGPoint(x: 0, y: -40)); path.move(to: CGPoint(x: -30, y: -10)); path.addLine(to: CGPoint(x: 0, y: -40)); path.addLine(to: CGPoint(x: 30, y: -10))
        case .side:
            c.translateBy(x: sin(t * 2.6) * 0.7 * p.scale, y: 0)
            path.move(to: CGPoint(x: -50, y: 0)); path.addLine(to: CGPoint(x: 50, y: 0))
            for s in [-1.0, 1] { path.move(to: CGPoint(x: 30 * s, y: -24)); path.addLine(to: CGPoint(x: 50 * s, y: 0)); path.addLine(to: CGPoint(x: 30 * s, y: 24)) }
        }
        c.scaleBy(x: k, y: k)
        c.stroke(path, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 17, lineCap: .round, lineJoin: .round))
        c.stroke(path, with: .color((colors.look == .paper ? SRGroundRGB(174, 56, 38) : SRGroundRGB(232, 89, 12)).color), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
    }

    /// 点到哪儿，那儿荡开一圈。
    func ring(_ spot: DGGround, age: Double, big: Double, _ c: GraphicsContext) {
        guard age < 1 else { return }
        let p = camera.project(spot), r = (0.6 + age * 1.5) * big * p.scale, ry = r * DGCamera.eye / spot.distance
        c.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - ry, width: r * 2, height: ry * 2)), with: .color(colors.accent.color.opacity(0.9 * (1 - age))), lineWidth: max(2, 0.2 * p.scale))
    }
}
#endif

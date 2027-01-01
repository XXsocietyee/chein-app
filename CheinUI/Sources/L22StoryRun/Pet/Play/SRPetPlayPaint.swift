#if canImport(UIKit)
import SwiftUI
import UIKit

/// 一件东西分好层的路径，只做一次，之后每一帧只摆位置。
@MainActor final class SRPetPlaySketch {
    private let layers: [(part: SRPetPlayPart, pivot: SRPetModePoint, sketch: SRPetModeSketch)]
    private static var all: [SRPetModeThing: SRPetPlaySketch] = [:]
    static func of(_ thing: SRPetModeThing) -> SRPetPlaySketch {
        if let s = all[thing] { return s }
        let s = SRPetPlaySketch(thing); all[thing] = s
        return s
    }
    private init(_ thing: SRPetModeThing) { layers = SRPetPlayArt.of(thing).layers.map { ($0.part, $0.pivot, SRPetModeSketch($0.art)) } }

    /// 已经挪到脚底、放大好了；y 向上。路上和小游戏里都能用这一个画。
    func draw(_ context: GraphicsContext, rig: SRPetPlayRig) {
        var base = context
        Self.move(&base, rig.whole, around: SRPetModePoint(0, 0))
        for l in layers {
            let pose = rig.pose(l.part)
            guard pose.alpha > 0.01 else { continue }
            var c = base
            if l.part != .still { Self.move(&c, pose, around: l.pivot) }
            l.sketch.draw(c, spin: 0, glow: 0, time: 0, turnsFlat: false)
        }
    }
    private static func move(_ c: inout GraphicsContext, _ p: SRPetPlayPose, around o: SRPetModePoint) {
        c.opacity *= min(1, p.alpha)
        c.translateBy(x: o.x + p.x, y: o.y + p.y)
        c.rotate(by: .radians(p.angle)); c.scaleBy(x: p.scaleX, y: p.scaleY)
        c.translateBy(x: -o.x, y: -o.y)
    }
}

struct SRPetPlayPhoto { var image: Image?, tilt = 0.0 }

/// 小游戏的台面。纸、零件、垫子、影子、手势用 SRPetModePaint 画好的；会动的东西、骰子、大字、长短条、表盘、拍立得、灰和水花在这里。
@MainActor struct SRPetPlayPaint {
    let camera: DGCamera, tone: SRGroundTone, colors: SRPetModeColors, skin: SRDieSkin, base: SRPetModePaint
    /// 立体东西的图；没有图的（吊牌、大字、骰子、灰）还是自己画。
    let art: SRPetArtPaint?

    init(camera: DGCamera, tone: SRGroundTone, colors: SRPetModeColors, skin: SRDieSkin, time: Double, ghost: Image?, art: SRPetArtPaint?) {
        self.art = art; self.camera = camera; self.tone = tone; self.colors = colors; self.skin = skin
        base = SRPetModePaint(camera: camera, colors: colors, time: time, ghost: ghost)
    }

    // MARK: 东西

    /// 路尽头那件。没有模型的，把名字立成大字。
    func prop(_ item: SRPetModeItem, rig: SRPetPlayRig?, _ context: GraphicsContext) {
        let p = camera.project(item.spot, height: item.height), k = p.scale * item.scale
        guard item.spot.distance > 1, k.isFinite, k > 0 else { return }
        if let art, let picture = SRPetArtItem(item, rig: rig, look: colors.look) { art.shadows([picture], context); art.draw(picture, context); return }
        // 七十以外慢慢融进天色，走近了才清楚。有图的自己算过了。
        var context = context
        context.opacity *= 1 - min(0.8, max(0, (item.spot.distance - 70) / 230))
        switch item.art {
        case .thing(let thing):
            shadow(context, item.spot, width: thing.size.width * item.scale)
            var c = context
            // 太空里没有地，东西轻轻浮着。
            let float = colors.look == .stardust ? sin(base.time / 1.5) * 0.4 * p.scale : 0
            c.translateBy(x: p.x, y: p.y - float); c.scaleBy(x: k, y: -k); c.rotate(by: .radians(-item.angle))
            SRPetPlaySketch.of(thing).draw(c, rig: rig ?? SRPetPlayRig(thing))
        case .tag(let name):
            shadow(context, item.spot, width: 7 * item.scale)
            let short = String(name.prefix(4))
            word(short, item.spot, unit: (short.count > 2 ? 4.6 : 6.4) * item.scale, tall: 1, glow: item.glow, context)
        default: base.draw([item], context)
        }
    }
    func items(_ items: [SRPetModeItem], rig: SRPetPlayRig?, dashes: SRPetPlayDashes, _ context: GraphicsContext) {
        var dash = 0
        for item in items.sorted(by: { $0.spot.distance > $1.spot.distance }) {
            switch item.art {
            case .word, .die, .photo: continue   // 各有各的画法，不走这里
            case .thing: prop(item, rig: nil, context)
            case .dash(let long): self.dash(item, long, size: dashes.size.indices.contains(dash) ? dashes.size[dash] : 1, context); dash += 1
            case .clock(let angle, let tolerance, let radius): clock(item, angle, tolerance, radius, context)
            default: small([item], context)
            }
        }
    }
    /// 零件、纸、球、饼干：有图用图，别的自己画。
    func small(_ items: [SRPetModeItem], _ context: GraphicsContext) {
        for item in items {
            if let art, let picture = SRPetArtItem(item, look: colors.look) { art.draw(picture, context) } else { base.draw([item], context) }
        }
    }
    /// 天上掉的、地上滚的，影子在宠物底下那一层先画，看得出会落在哪。
    func shadows(_ items: [SRPetModeItem], _ context: GraphicsContext) {
        guard let art else { return }
        art.shadows(items.compactMap { SRPetArtItem($0, look: colors.look, falls: true) }, context)
    }
    private func shadow(_ c: GraphicsContext, _ spot: DGGround, width: Double, strength: Double = 1) {
        guard colors.shadowAlpha > 0 else { return }
        let p = camera.project(spot), rx = max(4, width * 0.62 * p.scale), squash = max(0.06, 0.5 * DGCamera.eye / spot.distance)
        var s = c
        s.translateBy(x: p.x, y: p.y); s.scaleBy(x: 1, y: squash)
        s.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)), with: .radialGradient(Gradient(colors: [colors.shadow.color.opacity(colors.shadowAlpha * strength), colors.shadow.color.opacity(0)]), center: .zero, startRadius: rx * 0.2, endRadius: rx))
    }

    // MARK: 立着的大字

    func words(_ all: [SRPetPlayWord], _ c: GraphicsContext) { for w in all where w.tall > 0.02 { word(w.text, w.spot, unit: w.scale, tall: w.tall, glow: w.glow, c) } }
    private func word(_ text: String, _ spot: DGGround, unit: Double, tall: Double, glow: Double, _ context: GraphicsContext) {
        let front = colors.ink.mixed(colors.accent, glow), side = front.mixed(colors.ground, 0.55), font = Font.system(size: 60, weight: .heavy, design: colors.look == .paper ? .serif : .default)
        let face = context.resolve(Text(text).font(font).foregroundColor(front.color)), edge = context.resolve(Text(text).font(font).foregroundColor(side.color))
        // 从后往前叠几层，看着有厚度。
        for i in stride(from: 5, through: 0, by: -1) {
            let p = camera.project(DGGround(distance: spot.distance + unit * 0.24 * Double(i) / 5, x: spot.x)), k = unit * p.scale / 60
            guard k.isFinite, k > 0 else { continue }
            var c = context
            c.translateBy(x: p.x, y: p.y); c.scaleBy(x: k, y: k * tall)
            c.draw(i == 0 ? face : edge, at: CGPoint(x: 0, y: 8), anchor: .bottom)
        }
    }
    private func dash(_ item: SRPetModeItem, _ long: Bool, size: Double, _ context: GraphicsContext) {
        let p = camera.project(item.spot, height: item.height), w = (long ? 2.3 : 0.85) * p.scale * size, h = 0.84 * p.scale * size, isOn = item.glow > 0
        let shape = Path(roundedRect: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), cornerRadius: h * 0.34)
        context.fill(shape, with: .color(colors.ink.mixed(colors.accent, item.glow >= 1 ? 1 : 0).color.opacity(isOn ? 1 : 0.3)))
        if isOn { context.fill(Path(roundedRect: CGRect(x: p.x - w / 2 + h * 0.2, y: p.y - h * 0.36, width: w - h * 0.4, height: h * 0.2), cornerRadius: h * 0.1), with: .color(.white.opacity(0.4))) }
    }
    /// 自己没有指针的东西，外面套一圈：细圆环，顶上一段亮的窗口，一颗实心点绕着走。
    private func clock(_ item: SRPetModeItem, _ angle: Double, _ tolerance: Double, _ radius: Double, _ context: GraphicsContext) {
        let p = camera.project(item.spot, height: item.height), k = p.scale, r = radius * k
        var c = context
        c.translateBy(x: p.x, y: p.y)
        c.stroke(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .color(colors.ink.color.opacity(0.4)), lineWidth: max(3, 0.24 * k))
        var arc = Path(); arc.addArc(center: .zero, radius: r, startAngle: .radians(-.pi / 2 - tolerance), endAngle: .radians(-.pi / 2 + tolerance), clockwise: false)
        c.stroke(arc, with: .color(colors.accent.color.opacity(0.95)), style: StrokeStyle(lineWidth: max(9, 0.6 * k), lineCap: .butt))
        let d = max(9, 0.62 * k), at = CGPoint(x: sin(angle) * r, y: -cos(angle) * r), dot = Path(ellipseIn: CGRect(x: at.x - d, y: at.y - d, width: d * 2, height: d * 2))
        c.fill(dot, with: .color(colors.ink.color)); c.stroke(dot, with: .color(colors.ground.color), lineWidth: 2)
    }

    // MARK: 骰子

    /// 一颗真的立体的骰子：一面一面按镜头投影，背过去的不画。
    func die(_ d: SRPetPlayDie, age: Double, at spot: DGGround, height: Double, _ context: GraphicsContext) {
        shadow(context, spot, width: d.radius * 1.9 * min(1, max(0.4, 1 - height / 16)), strength: 1)
        let q = d.turn(age), r = d.radius, center = DGVec3(spot.x, height + d.rest, 0), eye = DGVec3(-spot.x, DGCamera.eye - center.y, spot.distance), light = SRDieMath.unit(DGVec3(-0.4, 0.8, 0.45))
        func flat(_ v: DGVec3) -> CGPoint { let p = camera.project(DGGround(distance: spot.distance - v.z, x: spot.x + v.x), height: center.y + v.y); return CGPoint(x: p.x, y: p.y) }
        let body = SRGroundRGB(hex: d.sides == 20 ? skin.body : Self.dice(colors.look)), ink = SRGroundRGB(hex: d.sides == 20 ? skin.ink : "#1c1f26"), one = onePip
        for s in d.shape {
            let n = q.rotate(s.normal), corners = s.corners.map { SRDieMath.scale(q.rotate($0), r) }, middle = SRDieMath.scale(corners.reduce(DGVec3(0, 0, 0)) { SRDieMath.add($0, $1) }, 1 / Double(corners.count))
            guard SRDieMath.dot(n, SRDieMath.sub(eye, middle)) > 0 else { continue }
            let lit = SRDieMath.dot(n, light), color = lit > 0 ? body.mixed(.white, lit * 0.16) : body.mixed(.black, -lit * 0.3)
            var path = Path(); path.addLines(corners.map(flat)); path.closeSubpath()
            context.fill(path, with: .color(color.color)); context.stroke(path, with: .color(d.sides == 20 ? SRGroundRGB(hex: skin.edge).color.opacity(0.6) : body.mixed(.black, 0.3).color.opacity(0.5)), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
            // 数字刻在面上：跟着那一面一起歪。
            let o = flat(middle), a = flat(SRDieMath.add(middle, q.rotate(s.right), r * 0.2)), b = flat(SRDieMath.add(middle, q.rotate(s.up), r * 0.2))
            var c = context
            c.concatenate(CGAffineTransform(a: (a.x - o.x) / 20, b: (a.y - o.y) / 20, c: (o.x - b.x) / 20, d: (o.y - b.y) / 20, tx: o.x, ty: o.y))   // 一百个单位是一个半径
            if d.sides == 20 {
                c.draw(c.resolve(Text("\(s.number)").font(.system(size: s.number > 9 ? 36 : 43, weight: .heavy, design: .rounded)).foregroundColor(ink.color)), at: .zero)
                if s.number == 6 || s.number == 9 { c.fill(Path(CGRect(x: -10, y: 19, width: 20, height: 3.4)), with: .color(ink.color)) }
            } else {
                let size = s.number == 1 ? 27.0 : 18
                for p in Self.pips[s.number - 1] { c.fill(Path(ellipseIn: CGRect(x: p.0 * 53 - size, y: p.1 * 53 - size, width: size * 2, height: size * 2)), with: .color(s.number == 1 ? one.color : ink.color)) }
            }
        }
    }
    static func dice(_ look: DGLook) -> String { switch look { case .paper: "#fbf4e2"; case .survival: "#ffffff"; case .stardust, .cyber: "#f3f5fa" } }
    /// 一点是强调色；太浅看不清就压深一点。
    private var onePip: SRGroundRGB { let face = SRGroundRGB(hex: Self.dice(colors.look)); return SRGroundRGB(hex: tone.accent).reach(.black) { $0.contrast(with: face) >= 3 } }
    private static let pips: [[(Double, Double)]] = [[(0, 0)], [(-1, -1), (1, 1)], [(-1, -1), (0, 0), (1, 1)], [(-1, -1), (1, -1), (-1, 1), (1, 1)], [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)], [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)]]

    // MARK: 拍立得、灰、盖章

    func photos(_ items: [SRPetModeItem], _ all: [SRPetPlayPhoto], _ context: GraphicsContext) {
        for (i, item) in items.enumerated() {
            let p = camera.project(item.spot, height: item.height), k = p.scale * item.scale, w = 2.5 * k, h = 2.84 * k, inside = CGRect(x: -w * 0.445, y: -h * 0.452, width: w * 0.89, height: h * 0.76)
            var c = context
            c.translateBy(x: p.x, y: p.y); c.rotate(by: .radians(-item.angle))
            c.fill(Path(CGRect(x: -w / 2 + 2, y: -h / 2 + 4, width: w, height: h)), with: .color(.black.opacity(0.22)))
            c.fill(Path(CGRect(x: -w / 2, y: -h / 2, width: w, height: h)), with: .color(SRGroundRGB(255, 253, 246).color))
            c.fill(Path(inside), with: .linearGradient(Gradient(stops: [.init(color: SRGroundRGB(hex: tone.sky).color, location: 0), .init(color: colors.ground.mixed(.white, tone.isLight ? 0.3 : 0.12).color, location: 0.62), .init(color: colors.ground.color, location: 1)]), startPoint: CGPoint(x: 0, y: inside.minY), endPoint: CGPoint(x: 0, y: inside.maxY)))
            let at = all.count - items.count + i
            guard all.indices.contains(at), let image = all[at].image else { continue }
            c.clip(to: Path(inside))
            let tall = inside.width / SRPetPlace.cellAspect
            c.draw(image, in: CGRect(x: inside.minX, y: inside.minY - h * 0.048, width: inside.width, height: tall))
        }
    }
    func puffs(_ all: [SRPetPlayPuff], _ context: GraphicsContext) {
        for q in all {
            let p = camera.project(q.spot, height: q.height), r = q.size * p.scale / 2, color = q.dust == .water ? SRGroundRGB(127, 176, 220) : colors.ground.mixed(tone.isLight ? .white : colors.ink, 0.4), box = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
            var c = context
            c.opacity *= q.alpha
            c.fill(Path(ellipseIn: box), with: .radialGradient(Gradient(stops: [.init(color: color.color, location: 0), .init(color: color.color.opacity(0.55), location: 0.35), .init(color: color.color.opacity(0), location: 1)]), center: CGPoint(x: p.x, y: p.y), startRadius: 0, endRadius: r))
        }
    }
    func stamp(_ paper: SRPetModePaper, mark: Int, age: Double, _ context: GraphicsContext) {
        let s = SRPetPlayStamp.pose(age), p = camera.project(DGGround(distance: s.distance, x: 0), height: s.height), wide = paper.isTall ? 1.26 : 1.95
        var c = context
        c.translateBy(x: p.x, y: p.y); c.rotate(by: .radians(s.angle))
        let unit = p.scale * s.scale * SRPetPlayStamp.fit(width: wide, camera: camera), w = wide * unit, h = (paper.isTall ? 1.7 : 1.3) * unit
        c.fill(Path(roundedRect: CGRect(x: -w / 2 + 3, y: -h / 2 + 9, width: w, height: h), cornerRadius: 3), with: .color(.black.opacity(0.24)))
        art?.loose(SRPetArtSource.item(paper.rawValue), unit: unit, mark: s.isMarked ? mark : 0, c)
    }
}
#endif

#if canImport(UIKit)
import SwiftUI

/// 实心的心、闪电、星，四套外观各一种质感，都不描边。图层在 SRSolidTone，这里只管画。
///
/// 在 Canvas 里画一颗：`SRSolid.draw(context, .hp, at: 中心, size: 40, look: look, isLight: ink.isLight)`。
/// size 是图形长的那一边多少点；光和影子还会往外伸，四边各留 size × 0.3 才不会被裁掉。
/// 一颗只画一次存成小图，后面都是贴图：大小要一直变的（跳一下、胀一下）改 scale，别改 size。
@MainActor enum SRSolid {
    static func draw(_ context: GraphicsContext, _ stat: DGStat, at center: CGPoint, size: Double, look: DGLook, isLight: Bool,
                     scale: Double = 1, radians: Double = 0, opacity: Double = 1, flash: Double = 0) {
        guard size > 0, scale > 0, opacity > 0.01 else { return }
        let edge = size * SRSolidTone.box / SRSolidTone.long, display = Double(context.environment.displayScale)
        var g = context
        g.translateBy(x: center.x, y: center.y)
        if radians != 0 { g.rotate(by: .radians(radians)) }
        g.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        let box = CGRect(x: -edge / 2, y: -edge / 2, width: edge, height: edge)
        func put(_ finish: SRSolidTone.Finish, _ alpha: Double) {
            guard alpha > 0.01, let image = figure(stat, finish, isLight: isLight, pixels: edge * display) else { return }
            var one = g
            one.opacity = g.opacity * min(1, alpha)
            one.draw(Image(decorative: image, scale: 1), in: box)
        }
        put(.look(look), opacity)
        put(.lit, flash * opacity)
    }

    /// 条里的一格，不带外面的光和影子。wide、tall 是它本来多大，in 是现在画在哪儿（可以压扁）。unit 是一格材质几点。
    static func cell(_ context: GraphicsContext, _ stat: DGStat, in rect: CGRect, wide: Double, tall: Double, unit: Double, look: DGLook, isLight: Bool, opacity: Double = 1) {
        guard rect.width > 0, rect.height > 0, wide > 0, opacity > 0.01 else { return }
        let display = Double(context.environment.displayScale), key = "cell|\(stat.rawValue)|\(look.rawValue)|\(isLight)|\(wide)|\(tall)|\(unit)|\(display)"
        let form = SRSolidTone.block(wide: wide / unit, tall: tall / unit, radius: min(1.8, wide / unit * 0.3))
        guard let image = stamp(key, { bake(form, SRSolidTone.cell(stat, look, isLight: isLight), wide: wide * display, tall: tall * display, unit: unit * display) }) else { return }
        var g = context
        g.opacity = context.opacity * min(1, opacity)
        g.draw(Image(decorative: image, scale: 1), in: rect)
    }

    /// 把手那一张：wide × tall 点的框，圆角块站在正中。只画一次，拿着挪。
    static func handle(ink: String, look: DGLook, isLight: Bool, form: SRSolidTone.Form, wide: Double, tall: Double, unit: Double, display: Double) -> CGImage? {
        stamp("hand|\(ink)|\(look.rawValue)|\(isLight)|\(form.wide)|\(form.tall)|\(wide)|\(tall)|\(unit)|\(display)") {
            bake(form, SRSolidTone.handle(ink: ink, look: look, isLight: isLight), wide: wide * display, tall: tall * display, unit: unit * display)
        }
    }

    // MARK: 小图

    private static var made: [String: CGImage] = [:]
    private static func stamp(_ key: String, _ make: () -> CGImage?) -> CGImage? {
        if let old = made[key] { return old }
        if made.count > 96 { made.removeAll() }   // 转屏、换字号攒下来的旧尺寸
        let image = make()
        made[key] = image
        return image
    }
    private static func figure(_ stat: DGStat, _ finish: SRSolidTone.Finish, isLight: Bool, pixels: Double) -> CGImage? {
        let side = pixels.rounded(.up)
        return stamp("\(stat.rawValue)|\(finish)|\(isLight)|\(side)") {
            bake(SRSolidTone.form(stat), SRSolidTone.stack(stat, finish, isLight: isLight), wide: side, tall: side, unit: side / SRSolidTone.box)
        }
    }

    /// 一叠图层从下往上画成一张小图。wide、tall 是几个像素，unit 是一格几个像素。
    private static func bake(_ form: SRSolidTone.Form, _ layers: [SRSolidTone.Layer], wide: Double, tall: Double, unit: Double) -> CGImage? {
        let w = Int(wide.rounded(.up)), h = Int(tall.rounded(.up))
        guard w > 0, h > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // 换成左上角是原点。
        c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: 1, y: -1)
        c.setLineJoin(.round); c.setLineCap(.round)
        for layer in layers {
            let z = form.scale(layer)
            c.saveGState()
            c.translateBy(x: CGFloat(Double(w) / 2 + layer.x * form.squeeze * unit), y: CGFloat(Double(h) / 2 + layer.y * unit))
            c.scaleBy(x: CGFloat(unit * z.x), y: CGFloat(unit * z.y))
            c.translateBy(x: CGFloat(-form.x), y: CGFloat(-form.y))
            c.setAlpha(CGFloat(min(1, layer.alpha ?? 1)))
            c.addPath(path(form, layer))
            if layer.halo > 0 {
                c.setStrokeColor(layer.color.cg()); c.setLineWidth(CGFloat(layer.halo / z.x)); c.strokePath()
            } else if layer.fill == .flat {
                c.setFillColor(layer.color.cg()); c.fillPath()
            } else if let gradient = CGGradient(colorsSpace: space, colors: layer.stops.map { $0.color.cg() } as CFArray, locations: layer.stops.map { CGFloat($0.at) }) {
                c.clip()
                c.drawLinearGradient(gradient, start: CGPoint(x: 0, y: form.y - SRSolidTone.long / 2), end: CGPoint(x: 0, y: form.y + SRSolidTone.long / 2),
                                     options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            c.restoreGState()
        }
        return c.makeImage()
    }

    private static func path(_ form: SRSolidTone.Form, _ layer: SRSolidTone.Layer) -> CGPath {
        guard let steps = SRSolidTone.outline(form, layer) else {
            return SRDuelStatShape(stat: form.stat ?? .hp).path(in: CGRect(x: 0, y: 0, width: 24, height: 24)).cgPath
        }
        let p = CGMutablePath()
        for step in steps {
            switch step {
            case .move(let x, let y): p.move(to: CGPoint(x: x, y: y))
            case .line(let x, let y): p.addLine(to: CGPoint(x: x, y: y))
            case .curve(let a, let b, let c, let d, let x, let y): p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
            case .close: p.closeSubpath()
            }
        }
        return p
    }
}

/// 单独摆一颗，占 size × 1.6 见方，光和影子都在里面。
struct SRSolidFigure: View {
    let stat: DGStat, size: Double, look: DGLook, isLight: Bool

    var body: some View {
        Canvas { context, box in
            SRSolid.draw(context, stat, at: CGPoint(x: box.width / 2, y: box.height / 2), size: size, look: look, isLight: isLight)
        }
        .frame(width: CGFloat(size * 1.6), height: CGFloat(size * 1.6))
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("实心图形 · 四套 × 亮暗") {
    VStack(spacing: 0) {
        ForEach([false, true], id: \.self) { isLight in
            VStack(spacing: 4) {
                ForEach(DGLook.allCases, id: \.self) { look in
                    HStack { ForEach(DGStat.allCases, id: \.self) { SRSolidFigure(stat: $0, size: 40, look: look, isLight: isLight) } }
                }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12).background(isLight ? Color(duel: "#eae6de") : Color(duel: "#131416"))
        }
    }
}
#endif
#endif

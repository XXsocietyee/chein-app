import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 四样工具：排笔、墨包、灯笔、刮板。接触纸的那条线在画布的 y = 66。照 kind.js 的 tool()。
struct QZOrderToolArt: View, Equatable {
    static let height = 84.0, contact = 66.0
    var look: Look, palette: Palette, column: Double
    var width: Double { column + 24 }

    var body: some View {
        let skin = Skin.of(look, palette)
        Canvas { c, _ in
            c.translateBy(x: width / 2, y: Self.contact)
            switch look {
            case .paper: brush(&c, skin)
            case .survival: bag(&c, skin)
            case .cyber: pen(&c, skin)
            case .stardust: squeegee(&c)
            }
        }
        .frame(width: width, height: Self.height)
        .shadow(color: .black.opacity(look == .survival ? 0.5 : 0), radius: 2.25, y: 2) // 网页的影子按两倍图的像素写，这里减半
    }

    private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) }
    private func fade(_ colors: [Color], _ from: CGPoint, _ to: CGPoint) -> GraphicsContext.Shading { .linearGradient(Gradient(colors: colors), startPoint: from, endPoint: to) }

    private func brush(_ c: inout GraphicsContext, _ skin: Skin) {
        let w = min(92, column * 0.8), n = 9, s = w / Double(n)
        let ink = Color(skin.isLight ? skin.ink.mixed(RGBA(0x8a5f2e), 0.6) : skin.ink), paper = Color(skin.isLight ? RGBA(0xEFE7D6) : skin.ground.mixed(skin.ink, 0.3))
        c.drawLayer { shaft in // 只有笔杆有影子，笔毛贴着纸
            shaft.addFilter(.shadow(color: Color(RGBA(0x281C0C)).opacity(0.2), radius: 1.5, y: 1.5))
            shaft.fill(box(-w / 2, -60, w, 40, 3), with: .color(paper))
        }
        for i in 0..<n {
            let x = -w / 2 + Double(i) * s
            let shade = Gradient(stops: [.init(color: ink.opacity(0.5), location: 0), .init(color: ink.opacity(0.12), location: 0.35), .init(color: ink.opacity(0.34), location: 1)])
            c.fill(box(x, -60 + QZOrderNoise.white(Double(i * 9), 5) * 2.4, s - 0.5, 38), with: .linearGradient(shade, startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + s, y: 0)))
        }
        for y in [-45.0, -41.5, -28] { c.fill(box(-w / 2 - 0.6, y, w + 1.2, 1.5), with: .color(ink.opacity(0.62))) }
        var hair = Path()
        hair.move(to: CGPoint(x: -w / 2, y: -22)); hair.addLine(to: CGPoint(x: w / 2, y: -22))
        for i in 0...60 { hair.addLine(to: CGPoint(x: w / 2 + 2.5 - (w + 5) * Double(i) / 60, y: (QZOrderNoise.white(Double(i * 7), 3) - 0.5) * 4 + 1)) }
        hair.closeSubpath()
        c.fill(hair, with: .color(paper))
        var inner = c
        inner.clip(to: hair)
        for i in 0..<90 {
            let x = -w / 2 + w * Double(i) / 90, d = Double(i)
            var line = Path()
            line.move(to: CGPoint(x: x, y: -22))
            line.addQuadCurve(to: CGPoint(x: x * 1.06 + (QZOrderNoise.white(d, 15) - 0.5) * 3, y: 5), control: CGPoint(x: x * 1.02, y: -9))
            inner.stroke(line, with: .color(ink.opacity(0.06 + QZOrderNoise.white(d, 8) * 0.28)), lineWidth: 0.5 + QZOrderNoise.white(d, 12) * 0.7)
        }
        inner.fill(box(-99, -24, 198, 30), with: fade([ink.opacity(0), ink.opacity(0.5)], CGPoint(x: 0, y: -13), CGPoint(x: 0, y: 3)))
    }

    private func bag(_ c: inout GraphicsContext, _ skin: Skin) {
        let r = min(38, column * 0.34), cloth = Color(skin.ground.mixed(RGBA(0x0b0c0e), 0.7)), light = Color(skin.deep)
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        var p = Path()
        p.move(to: at(-7, -37))
        p.addCurve(to: at(-15, -57), control1: at(-13, -48), control2: at(-19, -53))
        p.addCurve(to: at(0, -57), control1: at(-9, -55), control2: at(-6, -59))
        p.addCurve(to: at(17, -56), control1: at(7, -60), control2: at(11, -54))
        p.addCurve(to: at(7, -37), control1: at(18, -50), control2: at(10, -46))
        p.addCurve(to: at(r, 2), control1: at(r * 1.02, -31), control2: at(r * 1.16, -9))
        p.addCurve(to: at(-r, 2), control1: at(r * 0.5, 8), control2: at(-r * 0.5, 8))
        p.addCurve(to: at(-7, -37), control1: at(-r * 1.16, -9), control2: at(-r * 1.02, -31))
        p.closeSubpath()
        c.fill(p, with: .color(cloth))
        var inner = c
        inner.clip(to: p)
        for (i, q) in [-0.95, -0.66, -0.36, -0.1, 0.2, 0.48, 0.8].enumerated() {
            let d = Double(i)
            var fold = Path()
            fold.move(to: at(q * 6, -38))
            fold.addQuadCurve(to: at(q * r * (0.8 + QZOrderNoise.white(d, 47) * 0.3), -9 + QZOrderNoise.white(d, 50) * 8), control: at(q * r * 1.05, -24))
            fold.move(to: at(q * 6, -38)); fold.addLine(to: at(q * 15, -56))
            inner.stroke(fold, with: .color(light.opacity(0.16 + QZOrderNoise.white(d, 40) * 0.16)), lineWidth: 0.8 + QZOrderNoise.white(d, 44))
        }
        inner.fill(box(-60, -8, 120, 16), with: fade([light.opacity(0), light.opacity(0.75)], at(0, -8), at(0, 5)))
        for y in [-38.6, -36, -33.6] {
            var string = Path()
            string.move(to: at(-7.4, y)); string.addQuadCurve(to: at(7.4, y), control: at(0, y + 2.4))
            c.stroke(string, with: .color(light.opacity(0.75)), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
        }
        c.stroke(p, with: .color(light.opacity(0.4)), lineWidth: 0.9)
    }

    private func pen(_ c: inout GraphicsContext, _ skin: Skin) {
        c.rotate(by: .radians(0.42)); c.scaleBy(x: 0.74, y: 0.74)
        var wire = Path()
        wire.move(to: .zero); wire.addLine(to: CGPoint(x: 0, y: -24))
        c.stroke(wire, with: .color(Color(skin.ink).opacity(0.42)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        c.fill(box(-7, -66, 14, 43, 4), with: .color(Color(RGBA(0x07090d))))
        c.stroke(box(-7, -66, 14, 43, 4), with: .color(Color(skin.ink).opacity(0.2)), lineWidth: 1)
    }

    private func squeegee(_ c: inout GraphicsContext) {
        let w = min(116, column * 0.9)
        var handle = Path()
        handle.move(to: CGPoint(x: -6, y: -62)); handle.addQuadCurve(to: CGPoint(x: 6, y: -62), control: CGPoint(x: 0, y: -66))
        handle.addLine(to: CGPoint(x: 4.4, y: -24)); handle.addLine(to: CGPoint(x: -4.4, y: -24)); handle.closeSubpath()
        c.drawLayer { top in // 只有手柄和黑夹条有影子，胶条贴着纸
            top.addFilter(.shadow(color: .black.opacity(0.55), radius: 2.25, y: 2))
            top.fill(handle, with: .color(Color(RGBA(0xECEBE6))))
            top.fill(box(-w / 2, -25, w, 13, 2), with: .color(Color(RGBA(0x121212))))
            top.stroke(box(-w / 2, -25, w, 13, 2), with: .color(Color.white.opacity(0.3)), lineWidth: 1)
        }
        c.fill(box(-w / 2 + 2, -12, w - 4, 12), with: .color(Color(RGBA(0x565654))))
        c.fill(box(-w / 2 + 2, -12, w - 4, 12), with: fade([Color.white.opacity(0.05), Color.white.opacity(0.42)], CGPoint(x: 0, y: -12), CGPoint(x: 0, y: 1)))
        c.fill(box(-w / 2 + 2, -23.4, w - 4, 0.9), with: .color(Color.white.opacity(0.3)))
    }
}

/// 灯笔尖上的光。
struct QZOrderSpark: View {
    var color: RGBA, isOn: Bool, brightness: Double

    var body: some View {
        let r: Double = isOn ? 50 : 24, tube = Color(color)
        Circle()
            .fill(RadialGradient(stops: [.init(color: .white, location: 0), .init(color: .white.opacity(0.9), location: isOn ? 0.09 : 0.1), .init(color: tube.opacity(0.62), location: 0.2),
                                         .init(color: tube.opacity(0.16), location: 0.5), .init(color: tube.opacity(0), location: 1)], center: .center, startRadius: 0, endRadius: r))
            .frame(width: r * 2, height: r * 2)
            .blendMode(.plusLighter)
            .opacity(brightness)
    }
}

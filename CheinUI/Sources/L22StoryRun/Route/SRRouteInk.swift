#if canImport(UIKit)
import SRCore
import SRSkins
import SwiftUI

/// 四套主题四种材料，照网页 rmap.js 的 `CONF`、`GLS.road` 和 `GLS.spr` 里画圆记的那段：
/// 城市三股光带、星尘细银线、纸本红铅笔、末世雪地脚印。
struct SRRouteInk {
    let look: Look, isEnd: Bool, accent: RGBA

    /// 网页的底图不进包，先用它没走过那张的平均色。
    var ground: Color {
        switch look {
        case .paper: Color(RGBA(0xe1d5bb))
        case .stardust: Color(RGBA(0x1d2a48))
        case .survival: Color(RGBA(0x53637d))
        case .cyber: Color(RGBA(0x1c2131))
        }
    }
    var text: Color { look == .paper ? Color(RGBA(0x2a1a16)) : .white }
    /// 字底下的一圈，压在什么上都读得清。
    var halo: Color { look == .paper ? Color(RGBA(0xf4e8ce)) : .black.opacity(0.9) }

    private typealias Tone = (r: Double, g: Double, b: Double)
    /// 结局那次线要接到护照上：纸本换成蓝墨水，城市换成荧光黄；另外两套不换。
    private var road: Tone {
        switch look {
        case .cyber: isEnd ? (0.96, 1, 0.54) : (accent.r, accent.g, accent.b)
        case .stardust: (1, 0.84, 0.58)
        case .paper: isEnd ? (0.122, 0.176, 0.667) : (0.72, 0.13, 0.10)
        case .survival: (0.13, 0.17, 0.25)
        }
    }
    private var mark: Tone {
        switch look {
        case .cyber: isEnd ? road : (accent.r * 0.75 + 0.25, accent.g * 0.75 + 0.25, accent.b * 0.75 + 0.25)
        case .stardust: (1, 0.86, 0.60)
        case .paper: road
        case .survival: (1, 0.66, 0.32)
        }
    }
    private func color(_ t: Tone, _ u: Double = 0, toward to: Tone = (1, 1, 1)) -> Color {
        Color(.sRGB, red: t.r + (to.r - t.r) * u, green: t.g + (to.g - t.g) * u, blue: t.b + (to.b - t.b) * u, opacity: 1)
    }

    // MARK: 线

    /// 走过的那一段，已经换成屏幕上的点。`unit` 是相邻两点隔多少，按网页那条线的刻度，纹理就不跟着镜头跑。
    func line(_ c: GraphicsContext, _ p: [SRRoutePoint], unit: Double, near: Double) {
        guard p.count > 1, let head = p.last else { return }
        let w = 9 + 8 * near
        func band(_ side: (Double) -> Double, _ half: (Double) -> Double) -> Path { Self.band(p, unit: unit, side: { side($0) * w }, half: { half($0) * w }) }
        func glow(_ g: GraphicsContext, _ radius: Double, _ paint: Color) {
            g.fill(Path(ellipseIn: CGRect(x: head.x - radius, y: head.y - radius, width: radius * 2, height: radius * 2)),
                   with: .radialGradient(Gradient(colors: [paint, paint.opacity(0)]), center: CGPoint(x: head.x, y: head.y), startRadius: 0, endRadius: radius))
        }
        var light = c; light.blendMode = .plusLighter
        switch look {
        case .cyber:
            for half in [0.65, 0.45, 0.25] { light.fill(band({ _ in 0 }, { _ in half }), with: .color(color(road).opacity(0.075))) }
            for f in 0..<3 {
                let k = Double(f), paint = color(road, 0.62, toward: (1, 0.97, 0.92)).opacity((0.95 - 0.22 * k) * 0.62)
                func sway(_ t: Double) -> Double {
                    let slow = sin(t * 0.021 + k * 2.1) * 0.5, quick = sin(t * 0.047 + k * 4) * 0.3
                    return (slow + quick) * 0.22 + (k - 1) * 0.11
                }
                light.fill(band(sway, { _ in 0.1 / (1 + k * 0.25) }), with: .color(paint))
            }
            glow(light, w * 1.4, color(road, 0.5, toward: (1, 0.97, 0.92)).opacity(0.66))
        case .stardust:
            let paint = color(road, 0.35)
            light.fill(band({ _ in 0 }, { _ in 0.33 }), with: .color(paint.opacity(0.05)))
            light.fill(band({ _ in 0 }, { _ in 0.07 }), with: .color(paint.opacity(0.55)))
            glow(light, w * 0.8, paint.opacity(0.55))
        case .paper:
            // 手抖出来的两道，轻重不匀
            func shake(_ t: Double) -> Double {
                let slow = Self.noise(t * 0.16 + 1) - 0.5, quick = Self.noise(t * 0.6 + 40) - 0.5
                return slow * 0.2 + quick * 0.06
            }
            c.fill(band({ shake($0) * 0.4 - 0.10 + 0.12 * sin($0 * 0.02) }, { _ in 0.1 }), with: .color(color(road).opacity(0.55)))
            c.fill(band(shake, { 0.155 * (0.72 + 0.5 * Self.noise($0 * 0.05 + 7)) }), with: .color(color(road).opacity(0.88)))
        case .survival:
            c.fill(band({ _ in 0 }, { _ in 0.3 }), with: .color(color(road).opacity(0.15)))
            let feet = Self.feet(p, unit: unit, w: w)
            light.stroke(feet, with: .color(color((0.75, 0.84, 0.98)).opacity(0.34)), lineWidth: 0.8)
            c.fill(feet, with: .color(color(road).opacity(0.86)))
        }
    }

    /// 一条带子：`side` 偏离中线多少，`half` 半宽，都按走过的刻度给。
    private static func band(_ p: [SRRoutePoint], unit: Double, side: (Double) -> Double, half: (Double) -> Double) -> Path {
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in p.indices {
            let n = normal(p, i), t = Double(i) * unit, s = side(t), h = half(t)
            left.append(CGPoint(x: p[i].x + n.x * (s + h), y: p[i].y + n.y * (s + h)))
            right.append(CGPoint(x: p[i].x + n.x * (s - h), y: p[i].y + n.y * (s - h)))
        }
        return Path { $0.addLines(left + right.reversed()); $0.closeSubpath() }
    }
    private static func normal(_ p: [SRRoutePoint], _ i: Int) -> SRRoutePoint {
        let a = p[max(0, i - 2)], b = p[min(p.count - 1, i + 2)], l = max(1e-6, hypot(b.x - a.x, b.y - a.y))
        return SRRoutePoint(x: -(b.y - a.y) / l, y: (b.x - a.x) / l)
    }
    /// 7.5 个刻度一步，左一脚右一脚。
    private static func feet(_ p: [SRRoutePoint], unit: Double, w: Double) -> Path {
        var path = Path(), step = 0
        while true {
            let at = (Double(step) + 0.5) * 7.5 / unit, i = Int(at)
            guard i < p.count - 1 else { return path }
            let n = normal(p, i), q = p[i].mixed(p[i + 1], at - Double(i)), side = (step.isMultiple(of: 2) ? -0.2 : 0.2) * w, long = 7.5 / unit * p[i].distance(p[i + 1])
            path.addPath(Path(ellipseIn: CGRect(x: -long * 0.16, y: -w * 0.075, width: long * 0.32, height: w * 0.15)),
                         transform: CGAffineTransform(translationX: q.x + n.x * side, y: q.y + n.y * side).rotated(by: atan2(-n.x, n.y)))
            step += 1
        }
    }
    private static func noise(_ x: Double) -> Double {
        func at(_ i: Double) -> Double { let v = sin(i * 12.9898) * 43758.5453; return v - v.rounded(.down) }
        let i = x.rounded(.down), f = x - i
        return at(i) + (at(i + 1) - at(i)) * f * f * (3 - 2 * f)
    }

    // MARK: 站

    /// 躺在路上的圆记：没亮是空的，亮了填满，亮的那一下跳一跳。`lit` 0…1。
    func stop(_ c: GraphicsContext, at p: SRRoutePoint, lit: Double, index: Int, near: Double) {
        let r = (6.5 + 5.5 * near) * (1 + 0.5 * sin(.pi * lit)), base: RGBA = look == .paper ? RGBA(0xf7edd1) : look == .survival ? RGBA(0x1a2133) : RGBA(0x0d0d17)
        c.fill(Self.oval(SRRoutePoint(x: p.x + r * 0.10, y: p.y + r * 0.14), r * 0.8), with: .color(.black.opacity(0.28)))
        c.fill(Self.oval(p, r * 0.72), with: .color(Color(base).opacity(0.82)))
        // 纸本的圈是手画的，不圆
        let wobble = look == .paper ? Double(index) * 1.7 : nil
        c.stroke(Self.oval(p, r * 0.74, wobble: wobble), with: .color(color(mark)), lineWidth: r * 0.2)
        if lit > 0 { c.fill(Self.oval(p, r * 0.42, wobble: wobble), with: .color(color(mark).opacity(lit))) }
    }
    /// 走到这儿了：一圈不动，一圈往外散。`beat` 0…1。
    func here(_ c: GraphicsContext, at p: SRRoutePoint, beat: Double, near: Double) {
        let r = 6.5 + 5.5 * near
        for (size, alpha) in [(r * 1.9, 0.95), (r * (1.9 + beat * 1.5), (1 - beat) * 0.7)] {
            c.stroke(Self.oval(p, size * 0.74), with: .color(color(mark).opacity(alpha)), lineWidth: size * 0.1)
        }
    }
    private static func oval(_ p: SRRoutePoint, _ r: Double, wobble: Double? = nil) -> Path {
        guard let wobble else { return Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r * 0.83, width: r * 2, height: r * 1.66)) }
        return Path { path in
            path.addLines((0..<36).map { i in
                let a = Double(i) / 18 * .pi, off = 0.045 * sin(a * 2 + wobble) + 0.012 * sin(a * 5 + wobble * 3), q = r + r / 0.74 * off
                return CGPoint(x: p.x + cos(a) * q, y: p.y + sin(a) * q * 0.83)
            })
            path.closeSubpath()
        }
    }
}
#endif

import CoreGraphics
import Foundation

/// 木章印：照网页 seal.js 的 STAMP。墨往纸里洇一点，靠边一段没压实，里头有小白点。
enum SRPassportPaperStamp {
    private typealias Kit = SRPassportPaperKit

    /// 每一枚歪几度，字和色带一起歪。
    static func tilt(_ seed: Int) -> Double {
        let dice = Kit.rng(seed + 11)
        _ = dice()
        return (6.2 + dice() * 2.8) * .pi / 180
    }

    /// 还没盖：一圈细虚线，和盖下去的外圈重合。
    static func ghost(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ ink: CGColor, _ scale: Double) {
        let step = Kit.turn * r / 60
        Kit.keep(c) {
            c.setLineDash(phase: 0, lengths: [step * 0.6, step * 0.4])
            Kit.stroke(c, Kit.ring(x, y, r * 0.974), ink.copy(alpha: 0.62)!, max(1 / scale, r * 0.0125))
        }
    }

    /// 透明底的一枚，边长 side 点，印占 96%。
    static func image(stop: String, date: String, route: String, ink: SIMD3<Double>, seed: Int, side: Double, scale: Double) -> CGImage {
        let c = Kit.canvas(side, side, scale), r = side * 0.48, dice = Kit.rng(seed * 7 + 3), black = Kit.rgb(0, 0, 0)
        c.translateBy(x: side / 2, y: side / 2)
        plate(c, stop: stop, date: date, route: route, r: r, tilt: tilt(seed), color: black, paw: pad(0, 0.55 * r, 0.072 * r))
        wear(c, r * scale, ink, dice)
        speckle(c, r, dice)
        return c.makeImage()!
    }

    /// 版上刻的：两道圈、日期的色带、站名、路线名、爪印。两套共用，烫银那枚只到这一步。
    static func plate(_ c: CGContext, stop: String, date: String, route: String, r: Double, tilt: Double, color: CGColor, paw: CGPath) {
        Kit.stroke(c, Kit.ring(0, 0, 0.974 * r), color, 0.052 * r)
        Kit.stroke(c, Kit.ring(0, 0, 0.88 * r), color, 0.0178 * r)
        Kit.keep(c) {
            c.rotate(by: tilt)
            Kit.fill(c, CGPath(roundedRect: CGRect(x: -0.785 * r, y: -0.188 * r, width: 1.57 * r, height: 0.376 * r), cornerWidth: 0.046 * r, cornerHeight: 0.046 * r, transform: nil), color)
            Kit.keep(c) {
                c.setBlendMode(.destinationOut)
                Kit.block(c, Kit.day(date), 0, 0, 0.34 * r, least: 0.1 * r, .black, Kit.rgb(0, 0, 0), max: 1.3 * r, lines: 1, align: 0.5, gap: 0.012)
            }
            Kit.block(c, Kit.short(stop), 0, -0.375 * r, 0.222 * r, least: 0.13 * r, .black, color, max: 1.16 * r, align: 0.5, gap: 0.02, leading: 1.12)
            Kit.block(c, route, 0, 0.325 * r, 0.16 * r, least: 0.105 * r, .semibold, color, max: 1.2 * r, align: 0.5, gap: 0.04, leading: 1.1)
            Kit.fill(c, paw, color)
        }
    }

    private static func pad(_ x: Double, _ y: Double, _ r: Double) -> CGPath {
        let p = CGMutablePath()
        for (a, b, u, v, t) in [(-0.70, -0.10, 0.20, 0.29, -0.42), (-0.27, -0.56, 0.21, 0.32, -0.12), (0.27, -0.56, 0.21, 0.32, 0.12), (0.70, -0.10, 0.20, 0.29, 0.42)] {
            Kit.addEllipse(p, x + a * r, y + b * r, u * r, v * r, t)
        }
        func at(_ a: Double, _ b: Double) -> CGPoint { CGPoint(x: x + a * r, y: y + b * r) }
        p.move(to: at(0, -0.12))
        p.addCurve(to: at(0.56, 0.66), control1: at(0.34, -0.12), control2: at(0.66, 0.38))
        p.addCurve(to: at(0, 0.70), control1: at(0.46, 0.90), control2: at(0.20, 0.70))
        p.addCurve(to: at(-0.56, 0.66), control1: at(-0.20, 0.70), control2: at(-0.46, 0.90))
        p.addCurve(to: at(0, -0.12), control1: at(-0.66, 0.38), control2: at(-0.34, -0.12))
        return p
    }

    private static func wear(_ c: CGContext, _ r: Double, _ ink: SIMD3<Double>, _ dice: Kit.Dice) {
        let w = c.width, h = c.height, q = max(1, Int((r * 0.006).rounded())), grid = (0..<4096).map { _ in dice() }, lean = 0.35 + dice() * 0.55
        func noise(_ u: Double, _ v: Double) -> Double {
            let i = Int(u.rounded(.down)), j = Int(v.rounded(.down)), a = u - Double(i), b = v - Double(j)
            func at(_ p: Int, _ s: Int) -> Double { grid[((j + s) & 63) * 64 + ((i + p) & 63)] }
            return Kit.mix(Kit.mix(at(0, 0), at(1, 0), a), Kit.mix(at(0, 1), at(1, 1), a), b)
        }
        var a = Kit.alpha(c), b = a
        for (step, isLast) in [(1, false), (w, true)] {
            let from = isLast ? b : a
            var to = from
            for i in from.indices {
                var v = 0.0
                for k in -q...q where from.indices.contains(i + k * step) { v += from[i + k * step] }
                to[i] = v / Double(2 * q + 1)
            }
            if isLast { a = to } else { b = to }
        }
        let soft = 0.62 / Double(2 * q + 1)
        Kit.shade(c) { x, y in
            var v = a[y * w + x]
            if v < 0.02 { return .zero }
            let u = (Double(x) - Double(w) / 2) / r, g = (Double(y) - Double(h) / 2) / r
            let e = noise(u * 46 + 90, g * 46 + 90), fine = noise(u * 110 + 200, g * 110 + 200), big = noise(u * 7 + 40, g * 7 + 40)
            v = Kit.smooth(0.5 - soft, 0.5 + soft, v + (e - 0.5) * 0.13 + (fine - 0.5) * 0.10)
            let dry = Kit.smooth(0.42, 1.02, u * cos(lean) + g * sin(lean) + (big - 0.5) * 0.5)
            v *= 1 - dry * (0.34 + 0.62 * Kit.smooth(0.42, 0.72, fine * 0.55 + e * 0.45)) - (big * 0.5 + e * 0.5) * 0.07
            return SIMD4(ink, v)
        }
    }

    private static func speckle(_ c: CGContext, _ r: Double, _ dice: Kit.Dice) {
        c.setBlendMode(.destinationOut)
        let nests = (0..<9).map { _ -> (Double, Double, Double) in
            let t = dice() * Kit.turn, q = sqrt(dice()) * r
            return (cos(t) * q, sin(t) * q, (0.12 + dice() * 0.2) * r)
        }
        for i in 0..<620 {
            let t = dice() * Kit.turn
            var x = 0.0, y = 0.0
            if i % 5 < 3 {
                let (u, v, s) = nests[i % 9], q = (dice() + dice() - 1) * s
                x = u + cos(t) * q; y = v + sin(t) * q
            } else {
                let q = sqrt(dice()) * r * 1.01
                x = cos(t) * q; y = sin(t) * q
            }
            // 小字那两行不放大白点，笔画不断
            let z = dice() * (abs(y) > 0.2 * r && abs(y) < 0.52 * r ? 0.72 : 1), size = r * (0.0018 + pow(z, 9) * 0.011 + z * 0.0014), alpha = 0.7 + dice() * 0.3, from = dice() * Kit.turn
            Kit.fill(c, Kit.line((0..<9).map { k in
                let a = from + Double(k) / 9 * Kit.turn, far = size * (0.86 + dice() * 0.28)
                return CGPoint(x: x + cos(a) * far, y: y + sin(a) * far)
            }, closed: true), Kit.rgb(0, 0, 0, alpha))
        }
    }
}

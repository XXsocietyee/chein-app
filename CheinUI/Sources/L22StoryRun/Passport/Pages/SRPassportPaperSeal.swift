import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit

/// 盖章用的木柄邮戳：核桃木柄，黄铜箍，木座包铜边，座前一颗铜钉指着正面。网页 seal.js 的 TOOL.paper，圆的那一种（印也是圆的）。
enum SRPassportPaperSeal: SRPassportCarving {
    private typealias V = SIMD3<Float>
    static let base = 5
    static let boxes = [CGRect(x: -82, y: -86, width: 164, height: 170), CGRect(x: -26, y: -56, width: 52, height: 68), CGRect(x: -32, y: -76, width: 64, height: 88)]

    // MARK: 形状

    /// 车出来的形状：一串（半径、高），拐角硬不硬；先算好一格格离轮廓多远。
    private struct Turned: Sendable {
        private let far: [Float], wide: Int, tall: Int, low: Float

        init(_ p: [(r: Float, z: Float, isHard: Bool)]) {
            var q: [(r: Float, z: Float)] = []
            for i in 0..<(p.count - 1) {
                let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
                if b.isHard || c.isHard { q.append((max(0, b.r), b.z)); continue }
                for j in 0..<7 {
                    let t = Float(j) / 7
                    func at(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
                        let one = (c - a) * t, two = (2 * a - 5 * b + 4 * c - d) * t * t, three = (3 * b - a - 3 * c + d) * t * t * t
                        return 0.5 * (2 * b + one + two + three)
                    }
                    q.append((max(0, at(a.r, b.r, c.r, d.r)), at(a.z, b.z, c.z, d.z)))
                }
            }
            q.append((p[p.count - 1].r, p[p.count - 1].z))
            let z0 = p[0].z - 6, z1 = p[p.count - 1].z + 14, w = Int((p.map(\.r).max()! + 14).rounded(.up)) + 2, h = Int((z1 - z0).rounded(.up)) + 2
            var g = [Float](repeating: 0, count: w * h)
            for j in 0..<h { for i in 0..<w {
                let x = Float(i), z = z0 + Float(j)
                var best: Float = 1e9, isIn = false
                for k in 0..<(q.count - 1) {
                    let a = q[k], b = q[k + 1], ex = b.r - a.r, ez = b.z - a.z, u = Kit.clamp(((x - a.r) * ex + (z - a.z) * ez) / (ex * ex + ez * ez + 1e-9)), dx = x - a.r - ex * u, dz = z - a.z - ez * u
                    best = min(best, dx * dx + dz * dz)
                    if (a.z > z) != (b.z > z), x < a.r + (z - a.z) / (b.z - a.z) * ex { isIn.toggle() }
                }
                g[j * w + i] = (isIn ? -1 : 1) * best.squareRoot()
            } }
            far = g; wide = w; tall = h; low = z0
        }
        func callAsFunction(_ p: SIMD3<Float>) -> Float {
            var i = (p.x * p.x + p.y * p.y).squareRoot(), j = p.z - low, out: Float = 0
            if i > Float(wide - 2) { out += i - Float(wide) + 2; i = Float(wide) - 2.001 }
            if j < 0 { out -= j; j = 0 }
            if j > Float(tall - 2) { out += j - Float(tall) + 2; j = Float(tall) - 2.001 }
            let a = Int(i), b = Int(j), u = i - Float(a), v = j - Float(b), o = b * wide + a, s = far[o] + (far[o + 1] - far[o]) * u, t = far[o + wide] + (far[o + wide + 1] - far[o + wide]) * u
            return s + (t - s) * v + out * 0.8
        }
    }
    private static let collar = Turned([(0, 19, true), (27, 19, true), (27, 22, false), (24, 24, true), (21, 25, false), (19.5, 28, false), (20, 31, true), (0, 31, true)])
    private static let neck = Turned([(0, 28, true), (14, 28, true), (13.5, 31, false), (10.5, 38, false), (10.2, 45, false), (13, 54, true), (0, 54, true)])
    private static let knob = Turned([(0, 54, true), (13.6, 54, true), (19.5, 61.5, false), (25, 70, false), (27.4, 80, false), (25.6, 90, false), (19.5, 98, false), (10, 102.4, false), (0, 103.6, false)])

    /// 印面、铜边、木座、铜箍、铜钉，再是颈和柄。
    static func parts(_ p: SIMD3<Float>) -> SIMD8<Float> {
        let wood = min(disc(p, 69, 6, 15, 3.6), disc(p, 58, 8, 22, 6.5)), dy = p.y - 48, dz = (p.z - 20.8) * 1.6, pin = (p.x * p.x + dy * dy + dz * dz).squareRoot() - 3.4
        return SIMD8(disc(p, 68.5, 0, 5, 1), disc(p, 71, 4, 9, 1.4), wood, collar(p), pin, neck(p), knob(p), 1e9)
    }

    // MARK: 材料

    /// 年轮从偏心的一点往外长，再加一根根导管。
    private static func wood(_ a: V, _ b: V, _ p: V) -> V {
        let wx = p.x + 7 + (noise(p.z * 0.05 + 3, p.x * 0.04) - 0.5) * 9, wy = p.y - 11 + (noise(p.z * 0.05, p.y * 0.04 + 8) - 0.5) * 9
        let r = (wx * wx + wy * wy).squareRoot() * 0.3 * 0.8 + p.z * 0.012 + (noise(wx * 0.2, wy * 0.2) - 0.5) * 0.7, ring = pow(Kit.fract(r), 2.2), pore = noise(atan2(wy, wx) * 26, p.z * 0.11 + r * 2)
        return Kit.blend(a, b, Kit.clamp(ring * (0.3 + 0.3 * noise(r * 2.3, 4)) + (pore - 0.5) * 0.55 + 0.16))
    }
    private static func brass(_ p: V) -> V {
        let a = noise(p.x * 0.5, p.y * 0.5 + p.z) * 10 - 5 + (noise(p.x * 0.05 + 4, p.y * 0.05) - 0.5) * 26
        return V(214 + a, 164 + a, 84 + a).clamped(lowerBound: V(repeating: 0), upperBound: V(repeating: 255))
    }

    static func look(_ part: Int, _ p: SIMD3<Float>, _ n: SIMD3<Float>) -> SRPassportCarvedLook {
        switch part {
        case 0: return SRPassportCarvedLook(color: V(92.4, 22, 15.4), gloss: 0.5, sharp: 20)
        case 2:
            let c = wood(V(132, 66, 28), V(64, 26, 11), V(p.z * 1.2 + p.x * 0.12, p.y * 0.9 + 40, p.x * 1.3)), worn: Float = noise(p.x * 0.3, p.y * 0.3) > 0.9 ? 0.8 : 1
            let rim = 1 + 0.5 * Kit.step(-5.5, -1.2, (p.x * p.x + p.y * p.y).squareRoot() - 70) * Kit.step(0.62, 0.8, noise(p.x * 0.12 + 5, p.y * 0.12))
            return SRPassportCarvedLook(color: Kit.dim(c, worn * rim), gloss: 0.8, sharp: 50)
        case 5: return SRPassportCarvedLook(color: wood(V(158, 82, 36), V(76, 32, 13), p), gloss: 1, sharp: 70)
        case 6: return SRPassportCarvedLook(color: wood(V(158, 82, 36), V(76, 32, 13), p), gloss: 1.15, sharp: 90)
        default: return SRPassportCarvedLook(color: brass(p), metal: 0.92, gloss: 0.3, sharp: 60)
        }
    }
}

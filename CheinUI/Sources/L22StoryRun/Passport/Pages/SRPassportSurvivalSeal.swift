import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit

/// 盖章用的铁章：刷过漆又磕掉的铁座，四颗螺栓，一根螺杆，胶皮握柄上缠了一圈颜色。
/// 网页 seal.js 的 TOOL.survival：立体是算出来的，从上往下斜 24 度看，灯在左上。单位照网页，印面约 144 宽，图是 200 见方，正中是落点。
enum SRPassportSurvivalSeal {
    private typealias V = SIMD3<Float>
    private struct Look { var color: V, metal: Float = 0, gloss: Float, sharp: Float, bump = V(repeating: 0) }
    private static let sa = sin(Float(24) * .pi / 180), ca = cos(Float(24) * .pi / 180), lamp = V(-0.46, -0.62, 0.636)

    /// side 是 200 那一格画多大。
    static func picture(_ side: CGFloat, _ scale: CGFloat) -> CGImage {
        let k = 200 / Float(side), px = k / Float(scale)
        return Kit.pixels(CGSize(width: side, height: side), scale) { x, y in shade(x * k - 100, y * k - 100, px) }
    }

    // MARK: 形状

    private static func box(_ a: Float, _ b: Float, _ r: Float) -> Float {
        let u = max(a + r, 0), v = max(b + r, 0)
        return (u * u + v * v).squareRoot() + min(max(a + r, b + r), 0) - r
    }
    private static func disc(_ p: V, _ radius: Float, _ low: Float, _ high: Float, _ r: Float = 0) -> Float { box((p.x * p.x + p.y * p.y).squareRoot() - radius, abs(p.z - (low + high) / 2) - (high - low) / 2, r) }
    private static func nut(_ x: Float, _ y: Float, _ size: Float, _ z: Float) -> Float { max(max(abs(x) * 0.866 + abs(y) * 0.5, abs(y)) - size, z) }

    /// 印面、铁座、螺栓、垫圈和螺母、螺杆、握柄，各离这一点多远。
    private static func parts(_ p: V) -> SIMD8<Float> {
        let bolt = nut(abs(p.x) - 40.3, abs(p.y) - 40.3, 5, abs(p.z - 14) - 3), washer = min(disc(p, 31, 12, 16), disc(p, 20, 16, 22))
        return SIMD8(disc(p, 68.5, 0, 5, 1), disc(p, 71, 4, 13, 1.3), bolt, min(washer, nut(p.x, p.y, 15, abs(p.z - 23) - 4.5)), disc(p, 7.5, 26, 60), disc(p, 26 - Kit.bump(p.z - 74, 8), 54, 102.5, 7), 1e9, 1e9)
    }
    private static func distance(_ p: V) -> Float { parts(p).min() }

    // MARK: 材料

    private static let table: [Float] = { var r = SRGroundDice(9173); return (0..<65536).map { _ in Float(r.roll()) } }()
    private static func noise(_ x: Float, _ y: Float) -> Float {
        let i = x.rounded(.down), j = y.rounded(.down), u = x - i, v = y - j, s = u * u * (3 - 2 * u), t = v * v * (3 - 2 * v)
        func at(_ a: Int, _ b: Int) -> Float { table[((Int(j) + b) & 255) << 8 + ((Int(i) + a) & 255)] }
        let top = at(0, 0) + (at(1, 0) - at(0, 0)) * s
        return top + (at(0, 1) + (at(1, 1) - at(0, 1)) * s - top) * t
    }
    private static func cloud(_ x: Float, _ y: Float) -> Float { noise(x, y) * 0.55 + noise(x * 2.1 + 7, y * 2.1 + 3) * 0.3 + noise(x * 4.3 + 1, y * 4.3 + 9) * 0.15 }
    private static func steel(_ gray: Float, _ p: V, _ rough: Float) -> V { V(repeating: gray + noise(p.x * 0.5, p.y * 0.5 + p.z) * rough - rough / 2 + (noise(p.x * 0.05 + 4, p.y * 0.05) - 0.5) * 26) }

    private static func look(_ part: Int, _ p: V, _ n: V) -> Look {
        let rough = cloud(p.x * 0.09 + 3, p.y * 0.09 + p.z * 0.1), rust = Kit.dim(V(122, 66, 34), 0.7 + 0.6 * noise(p.x * 0.9, p.y * 0.9)), iron = steel(149, p, 26), reach = (p.x * p.x + p.y * p.y).squareRoot()
        switch part {
        case 0: return Look(color: V(88, 14.5, 11.5), gloss: 0.4, sharp: 20)
        case 1:
            // 漆：越靠边磕得越厉害，掉漆的一圈先生锈，里头露出钢。
            let edge = Kit.step(0, 9, 70 - reach), worn = cloud(p.x * 0.1, p.y * 0.1 + 20) + (noise(p.x * 0.7, p.y * 0.7) - 0.5) * 0.16 - (0.44 + 0.30 * edge)
            let bare = Kit.step(0, 0.05, worn + (p.z < 11 ? 0.12 : 0)), rim = 1 - Kit.step(0.03, 0.1, abs(worn)), scratched = abs(noise(p.x * 0.05 + p.y * 0.02, p.y * 0.7 - p.x * 0.55) - 0.5) < 0.012
            let b = max(bare, scratched ? 0.7 : 0), paint = Kit.dim(V(91.6, 100.0, 92.4), 0.8 + 0.4 * cloud(p.x * 0.05 + 30, p.y * 0.05))
            let color = Kit.blend(Kit.blend(paint, rust, rim * 0.75), Kit.blend(iron, rust, 0.35 * Kit.step(0.5, 0.7, rough)), b)
            return Look(color: color, metal: b * 0.8, gloss: 0.28, sharp: 26, bump: V((noise(p.x * 0.5, p.y * 0.5) - 0.5) * 0.14, (noise(p.x * 0.5 + 9, p.y * 0.5) - 0.5) * 0.14, 0))
        case 2, 3: return Look(color: Kit.blend(iron, rust, Kit.step(0.48, 0.72, rough) * 0.75), metal: 0.75, gloss: 0.25, sharp: 40)
        case 4: return Look(color: steel(145, p, 20), metal: 0.85, gloss: 0.3, sharp: 50, bump: V(0, sin(p.z * 2.6) * 0.3, sin(p.z * 2.6 + 0.6) * 0.5))
        default:
            let a = atan2(p.y, p.x), side = 1 - Kit.step(0.55, 0.8, n.z)
            if p.z > 64, p.z < 80, side > 0.2 {
                let gap = abs((p.z + a * 1.2).truncatingRemainder(dividingBy: 5.4) - 2.7) < 0.35
                return Look(color: Kit.dim(V(255, 138, 61), (0.6 + 0.5 * cloud(a * 5, p.z * 0.3)) * (gap ? 0.6 : 1)), gloss: 0.3, sharp: 18)
            }
            let dust = Kit.step(0.5, 0.75, cloud(p.x * 0.12, p.y * 0.12 + p.z * 0.1)) * 34, rib = sin(a * 22) * 0.42 * side
            if n.z > 0.8, reach < 13 { return Look(color: V(34 + dust, 34 + dust, 35 + dust), gloss: 0.4, sharp: 14, bump: V(0, 0, reach > 10.5 && reach < 12.5 ? -0.3 : 0)) }
            return Look(color: V(30 + dust, 30 + dust * 0.95, 32 + dust * 0.86), gloss: 0.55, sharp: 16, bump: V(-sin(a) * rib, cos(a) * rib, 0))
        }
    }

    // MARK: 光

    /// 屋里的光：左上一扇窗，右边一条反光，下面是纸。
    private static func room(_ r: V) -> Float {
        if r.z <= 0.02 { return 0.16 + 0.3 * Kit.clamp(-r.z) }
        let a = r.x / (r.z + 0.25), b = r.y / (r.z + 0.25)
        let window = Kit.step(-1.02, -0.86, a) * (1 - Kit.step(-0.34, -0.2, a)) * Kit.step(-1.05, -0.9, b) * (1 - Kit.step(-0.3, -0.16, b)), bar = 1 - 0.55 * (1 - Kit.step(0.015, 0.05, abs(a + 0.6)))
        let strip = Kit.step(0.62, 0.8, a) * (1 - Kit.step(1.05, 1.3, a)) * (1 - Kit.step(0.5, 1, abs(b)))
        return 0.1 + 0.3 * r.z * r.z + window * bar * 2.5 + strip * 0.7
    }
    private static func unit(_ v: V) -> V { let l = (v * v).sum().squareRoot(); return l > 0 ? v / l : v }

    private static func shade(_ sx: Float, _ sy: Float, _ px: Float) -> SIMD4<Float> {
        let from = V(sx, sy * ca + sa * 170, -sy * sa + ca * 170), eye = V(0, sa, ca)
        var t: Float = 0, best: Float = 1e9, at: Float = 0, isHit = false
        for _ in 0..<70 where t < 260 {
            let d = distance(from - eye * t)
            if d < best { best = d; at = t }
            if d < 0.03 { isHit = true; break }
            t += max(d * 0.9, 0.04)
        }
        let alpha = isHit ? 1 : 1 - best / px
        guard alpha > 0 else { return SIMD4(repeating: 0) }
        let p = from - eye * at, e: Float = 0.6
        var n = unit(V(distance(p + V(e, 0, 0)) - distance(p - V(e, 0, 0)), distance(p + V(0, e, 0)) - distance(p - V(0, e, 0)), distance(p + V(0, 0, e)) - distance(p - V(0, 0, e))))
        let all = parts(p), low = all.min(), m = look((0..<6).first { all[$0] == low } ?? 0, p, n)
        n = unit(n + m.bump)
        var lit: Float = 1, u: Float = 2.5, dark: Float = 0
        for _ in 0..<14 where u < 70 { let d = distance(p + n + lamp * u); lit = max(0, min(lit, 5 * d / u)); if lit == 0 { break }; u += max(d, 2) }
        for r in [2, 6, 13] as [Float] { dark += Kit.clamp((r - distance(p + n * r)) / r) * 0.33 }
        let open = 1 - dark * 0.85, facing = (n * lamp).sum(), direct = max(0, facing) * (0.12 + 0.88 * lit), view = (n * eye).sum()
        let shine = room(n * (2 * view) - eye) * (0.35 + 0.65 * lit) * open, ambient = (0.2 + 0.16 * n.z) * open, fresnel = pow(1 - Kit.clamp(view), 4)
        let glint = pow(Kit.clamp((n * unit(lamp + eye)).sum()), m.sharp) * lit
        let metal = (shine * 1.5 + direct * 0.5 + ambient * 0.5) * m.metal + (direct * (m.metal > 0 ? 0.9 : 1.25) + ambient) * (1 - m.metal), gloss = m.gloss * (shine * (0.045 + 0.6 * fresnel) + glint * 0.55)
        let c = m.color / 255, v = Kit.dim(c * c, metal) + V(repeating: gloss)
        func tone(_ v: Float) -> Float { Kit.clamp(v / (1 + v * 0.28)).squareRoot() }
        return SIMD4(tone(v.x), tone(v.y), tone(v.z), Kit.clamp(alpha))
    }
}

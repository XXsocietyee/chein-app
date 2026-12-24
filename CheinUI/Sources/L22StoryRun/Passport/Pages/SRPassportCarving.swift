import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit

/// 一点的材料：颜色 0～255。
struct SRPassportCarvedLook { var color: SIMD3<Float>, metal: Float = 0, gloss: Float, sharp: Float, bump = SIMD3<Float>(repeating: 0) }

/// 立体的章：从上往下斜 24 度看，灯在左上，网页 seal.js 的 bake。单位照网页，印面约 144 宽。
/// 座、颈、柄横着排在一张图里，一格 176 见方，正中是落点；怎么挪归 SRPassportCarved。
protocol SRPassportCarving {
    /// 前几样算座；往后一样是颈，再一样是柄。
    static var base: Int { get }
    static var boxes: [CGRect] { get }
    /// 每一样离这一点多远。
    static func parts(_ p: SIMD3<Float>) -> SIMD8<Float>
    static func look(_ part: Int, _ p: SIMD3<Float>, _ n: SIMD3<Float>) -> SRPassportCarvedLook
}

/// 噪点和木头、金属的底子，几件共用。
enum SRPassportCarvedGrain {
    static let table: [Float] = { var r = SRGroundDice(9173); return (0..<65536).map { _ in Float(r.roll()) } }()
    static func noise(_ x: Float, _ y: Float) -> Float {
        let i = x.rounded(.down), j = y.rounded(.down), u = x - i, v = y - j, s = u * u * (3 - 2 * u), t = v * v * (3 - 2 * v)
        func at(_ a: Int, _ b: Int) -> Float { table[((Int(j) + b) & 255) << 8 + ((Int(i) + a) & 255)] }
        let top = at(0, 0) + (at(1, 0) - at(0, 0)) * s
        return top + (at(0, 1) + (at(1, 1) - at(0, 1)) * s - top) * t
    }
    static func cloud(_ x: Float, _ y: Float) -> Float { noise(x, y) * 0.55 + noise(x * 2.1 + 7, y * 2.1 + 3) * 0.3 + noise(x * 4.3 + 1, y * 4.3 + 9) * 0.15 }
    static func steel(_ gray: Float, _ p: SIMD3<Float>, _ rough: Float) -> SIMD3<Float> { SIMD3<Float>(repeating: gray + noise(p.x * 0.5, p.y * 0.5 + p.z) * rough - rough / 2 + (noise(p.x * 0.05 + 4, p.y * 0.05) - 0.5) * 26) }
}

extension SRPassportCarving {
    fileprivate typealias V = SIMD3<Float>
    static func noise(_ x: Float, _ y: Float) -> Float { SRPassportCarvedGrain.noise(x, y) }
    static func cloud(_ x: Float, _ y: Float) -> Float { SRPassportCarvedGrain.cloud(x, y) }
    static func steel(_ gray: Float, _ p: SIMD3<Float>, _ rough: Float) -> SIMD3<Float> { SRPassportCarvedGrain.steel(gray, p, rough) }
    static func box(_ a: Float, _ b: Float, _ r: Float) -> Float {
        let u = max(a + r, 0), v = max(b + r, 0)
        return (u * u + v * v).squareRoot() + min(max(a + r, b + r), 0) - r
    }
    static func disc(_ p: SIMD3<Float>, _ radius: Float, _ low: Float, _ high: Float, _ r: Float = 0) -> Float { box((p.x * p.x + p.y * p.y).squareRoot() - radius, abs(p.z - (low + high) / 2) - (high - low) / 2, r) }

    /// 一个单位两个像素，够贴在印的三分之一那么大。
    static func picture() -> CGImage {
        let tile = Float(SRPassportCarved.tile)
        return Kit.pixels(CGSize(width: SRPassportCarved.tile * 3, height: SRPassportCarved.tile), 2) { x, y in
            let i = min(2, Int(x / tile)), sx = x - (Float(i) + 0.5) * tile, sy = y - tile / 2
            return boxes[i].contains(CGPoint(x: CGFloat(sx), y: CGFloat(sy))) ? shade(sx, sy, 0.5, piece: i) : SIMD4(repeating: 0)
        }
    }
    private static func distance(_ p: V) -> Float { parts(p).min() }
    private static func distance(_ p: V, _ piece: Int) -> Float {
        let all = parts(p)
        if piece > 0 { return all[base + piece - 1] }
        var low = all[0]
        for i in 1..<base { low = min(low, all[i]) }
        return low
    }

    /// 屋里的光：左上一扇窗，右边一条反光，下面是纸。
    private static func room(_ r: V) -> Float {
        if r.z <= 0.02 { return 0.16 + 0.3 * Kit.clamp(-r.z) }
        let a = r.x / (r.z + 0.25), b = r.y / (r.z + 0.25)
        let window = Kit.step(-1.02, -0.86, a) * (1 - Kit.step(-0.34, -0.2, a)) * Kit.step(-1.05, -0.9, b) * (1 - Kit.step(-0.3, -0.16, b)), bar = 1 - 0.55 * (1 - Kit.step(0.015, 0.05, abs(a + 0.6)))
        let strip = Kit.step(0.62, 0.8, a) * (1 - Kit.step(1.05, 1.3, a)) * (1 - Kit.step(0.5, 1, abs(b)))
        return 0.1 + 0.3 * r.z * r.z + window * bar * 2.5 + strip * 0.7
    }
    private static func unit(_ v: V) -> V { let l = (v * v).sum().squareRoot(); return l > 0 ? v / l : v }

    private static func shade(_ sx: Float, _ sy: Float, _ px: Float, piece: Int) -> SIMD4<Float> {
        let sa = sin(Float(24) * .pi / 180), ca = cos(Float(24) * .pi / 180), lamp = V(-0.46, -0.62, 0.636)
        let from = V(sx, sy * ca + sa * 170, -sy * sa + ca * 170), eye = V(0, sa, ca)
        var t: Float = 0, best: Float = 1e9, at: Float = 0, isHit = false
        for _ in 0..<70 where t < 260 {
            let d = distance(from - eye * t, piece)
            if d < best { best = d; at = t }
            if d < 0.03 { isHit = true; break }
            t += max(d * 0.9, 0.04)
        }
        let alpha = isHit ? 1 : 1 - best / px
        guard alpha > 0 else { return SIMD4(repeating: 0) }
        let p = from - eye * at, e: Float = 0.6
        var n = unit(V(distance(p + V(e, 0, 0), piece) - distance(p - V(e, 0, 0), piece), distance(p + V(0, e, 0), piece) - distance(p - V(0, e, 0), piece), distance(p + V(0, 0, e), piece) - distance(p - V(0, 0, e), piece)))
        let all = parts(p), mine = piece == 0 ? 0..<base : (base + piece - 1)..<(base + piece), low = distance(p, piece), m = look(mine.first { all[$0] == low } ?? mine.lowerBound, p, n)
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

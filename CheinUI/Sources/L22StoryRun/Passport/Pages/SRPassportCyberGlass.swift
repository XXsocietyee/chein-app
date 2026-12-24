import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit
private typealias Fig = SRPassportSurvivalFigures

/// 城市那套交给着色器的几层刻痕，和桌面。
/// plate 是停住那一刻的颜色，只给拿不到显卡时平着看的那两页用；会动的都在 SRPassportShaderCyber。
struct SRPassportCyberGlass {
    typealias Etching = SRPassportCyberLines.Etching
    let page: CGSize, scale: CGFloat, seed: UInt32

    /// 塑料的烟色。网页从封面取色相，只在青到蓝之间走，取不到就是 208 度；这里没有封面，就用那个。
    static let tint = SIMD3<Float>(0.197, 0.275, 0.343)
    static let cyan = SIMD3<Float>(0.20, 0.90, 0.97), yellow = SIMD3<Float>(1, 0.86, 0.20), ink = SIMD3<Float>(0.93, 1, 0.27), edge = SIMD3<Float>(0.66, 0.95, 0.98)
    private static let light = (x: Float(-0.34), y: Float(-0.94))

    /// 圆角方块：离边多远，里头是负的。
    private static func box(_ x: Float, _ y: Float, _ w: Float, _ h: Float, _ r: Float) -> Float {
        let a = abs(x) - w + r, b = abs(y) - h + r, u = max(a, 0), v = max(b, 0)
        return (u * u + v * v).squareRoot() + min(max(a, b), 0) - r
    }
    /// 迎光的那道切口亮，别的几乎看不见。
    private static func cut(_ nx: Float, _ ny: Float) -> Float { let f = max(nx * light.x + ny * light.y, 0); return 0.045 + 1.15 * f * f * f }

    /// 一面板子上刻了什么。lines 是面上的网和字，town 是深层，print 是荧光印（盖了才有），halo 是它的光晕；route 是路线，gleam 是它的光晕。
    struct Plate { var lines: Etching, town: Etching?, print: Etching?, halo: Halo?, isJourney = false, route: Etching? = nil, gleam: Halo? = nil }
    /// 揉开的光，整本一张小图，跨过中缝也接得上。y 从中缝算。
    struct Halo {
        private let base: Etching, values: [Float], half: Float
        init(_ base: Etching, _ values: [Float], half: CGFloat) { self.base = base; self.values = values; self.half = Float(half) }
        func at(_ x: Float, _ y: Float) -> Float { base.sample(values, x, y + half) }
    }

    func plate(_ p: Plate, upper: Bool) -> CGImage {
        let w = Float(page.width), h = Float(page.height), top = upper ? h : 0, one = Float(scale), noise = SRPassportSurvivalNoise(seed), tint = Self.tint, seal = (x: Float(Fig.seal.x) * w, y: Float(Fig.seal.y) * h, r: Float(Fig.seal.r) * w), isLow = p.isJourney && !upper
        let water = Kit.blend(tint, Self.cyan, 0.55), gap = 0.0062 * w, side: Float = upper ? -1 : 1
        func far(_ x: Float, _ y: Float) -> Float { Self.box(x, y - side * (h + gap) / 2, w / 2, (h - gap) / 2, 0.03 * w * (abs(y) > h / 2 ? 1 : 0.42)) }
        return Kit.pixels(page, scale) { px, py in
            let x = px - w / 2, y = py - top, d = far(x, y), cover = Kit.clamp(0.5 - d * one)
            guard cover > 0 else { return SIMD4(repeating: 0) }
            // 沿口磨过一道斜边，隔着它看，底下的线往里弯。
            let slope = Kit.step(-0.012 * w, 0, d), nx = d > -0.12 * w ? (far(x + 0.5, y) - d) * 2 : 0, ny = d > -0.12 * w ? (far(x, y + 0.5) - d) * 2 : 0, bend = -slope * slope * 0.030 * w * 0.5
            let bx = px + nx * bend, by = py + ny * bend, at = (x * 0.62 + y * 0.78) / w
            var t = p.lines.at(bx, by)
            t.z = p.lines.at(px, py).z
            let next = p.lines.at(w - px, py)
            let rim = Self.cut(nx, ny), lamp = 0.62 + 0.38 * (1 - Kit.step(-0.55, 0.55, at)), away = hypot(px - seal.x, y - seal.y)
            let disc: Float = p.print == nil ? 0 : 1 - Kit.step(0.90, 0.95, away / seal.r)
            // 站名底下沉一点
            let quiet = isLow ? 1 - Kit.step(-0.03 * w, 0.055 * w, Self.box(x + 0.262 * w, y - h * 0.435, 0.200 * w, h * 0.275, 0.05 * w)) : 0
            t.x *= 1 - 0.80 * quiet; t.y *= 1 - 0.80 * quiet
            // 板子自己：烟色，靠边更亮，底下的地透上来一点。
            var c = Kit.dim(tint, 0.50) + SIMD3(0.063, 0.070, 0.076)
            c += Kit.dim(Kit.dim(tint, 0.72) + Kit.dim(Self.cyan, 0.045), exp(d / (0.10 * w)) * lamp * (0.30 + 0.70 * min(rim, 1)))
            c += Kit.dim(Self.edge, 0.16 * exp(d / (0.026 * w)) * lamp * rim)
            c += Kit.dim(tint, 0.16 * (1 - Kit.step(-0.8, 0.6, at)))
            c += Kit.dim(Self.cyan, next.x * 0.085) + Kit.dim(Self.yellow, next.y * 0.085)
            if let town = p.town {
                let m = town.at(bx, by)
                c = Kit.blend(c, Kit.dim(c, 0.46) + Kit.dim(water, 0.115), m.y)
                c += Kit.dim(water, m.z * 0.56 * (1 - 0.6 * disc)) + Kit.dim(SIMD3(0.66, 0.88, 0.94), m.x * 0.40 * (1 - 0.65 * disc) * (1 - 0.62 * quiet))
            }
            c = Kit.dim(c, 1 - 0.40 * disc)
            // 正着看只有一点灰，斜着对上灯才分出青和黄；0.027 是书躺着时那个角度。
            let tilt = at + 0.027, mesh = 0.62 * (1 - 0.75 * disc)
            c += Kit.dim(Self.cyan, t.x * (0.17 + 0.62 * Kit.bump(tilt + 0.20, 0.19)) * mesh) + Kit.dim(Self.yellow, t.y * (0.11 + 0.58 * Kit.bump(tilt - 0.20, 0.19)) * mesh)
            if isLow { c = Kit.dim(c, 1 - 0.26 * quiet - 0.20 * Kit.step(0.80, 0.86, y / h) * (1 - Kit.step(0.93, 0.97, y / h))) }
            // 字是磨白的，影子掉在下一层。
            c = Kit.dim(c, 1 - 0.50 * p.lines.at(px - 0.9, py - 1.4).z * (1 - t.z))
            c = Kit.blend(c, SIMD3(0.97, 1, 1), t.z)
            if let print = p.print {
                let s = print.at(px, py).y, around = p.halo?.at(px, y) ?? 0
                c += Kit.dim(Self.ink, around * 0.27 * (1 - s))
                c = Kit.blend(c, Kit.dim(Self.ink, 1.02 - 0.16 * Kit.step(-0.35, 0.55, at)), s * 0.97)
            } else if isLow {
                // 还没盖：一圈细虚线等着。
                let off = away - seal.r * 0.974, part = Kit.fract(atan2(y - seal.y, px - seal.x) / 6.2832 * 60)
                c += Kit.dim(SIMD3(0.62, 0.80, 0.84), 0.30 * exp(-off * off / 0.5) * Kit.step(0, 0.06, part) * (1 - Kit.step(0.55, 0.61, part)))
            }
            // 面上的反光：硬边的一条灯管，旁边一条细的；再加沿口。
            let tube = Kit.step(-0.105, -0.095, tilt) * (1 - Kit.step(0.06, 0.10, tilt)), thin = Kit.step(0.128, 0.132, tilt) * (1 - Kit.step(0.142, 0.150, tilt))
            c += Kit.dim(SIMD3(0.72, 0.92, 1), tube * 0.055 + thin * 0.075)
            c += Kit.dim(Self.edge, exp(-abs(d + 0.7) / 0.6) * (0.05 + 1.05 * lamp * rim) + 0.16 * exp(-abs(d + 0.012 * w) / 0.6) * lamp * rim)
            c += SIMD3(repeating: (noise.hash(px * one, py * one) - 0.5) / 160)
            return SIMD4(c, cover)
        }
    }

    /// 一层刻痕，三个通道。y 从这一面的上沿量，v 从中缝量。
    func layer(_ value: @escaping (Float, Float) -> SIMD3<Float>) -> CGImage { Kit.pixels(page, scale) { SIMD4(value($0, $1), 1) } }
    func layer(upper: Bool, _ value: @escaping (Float, Float, Float) -> SIMD3<Float>) -> CGImage {
        let top = upper ? Float(page.height) : 0
        return Kit.pixels(page, scale) { SIMD4(value($0, $1, $1 - top), 1) }
    }
    /// 封面：线在上，里头那团光在下（只占五分之一高，本来就是糊的）。网页隔着磨砂取五次，这里先揉好。
    func cover(_ size: CGSize, _ lines: Etching, _ route: Halo?, _ seal: Halo?) -> CGImage {
        let w = Float(page.width), h = Float(page.height), wide = Float(size.width), high = Float(size.height)
        return Kit.pixels(CGSize(width: size.width, height: size.height * 1.25), scale) { x, y in
            guard y >= high else { return SIMD4(lines.at(x, y), 1) }
            let px = x / wide * w, py = (y - high) / (high * 0.25) * h
            var a: Float = 0, b: Float = 0
            for i in 0..<5 {
                let f = Float(i) * 1.2566, u = px + cos(f) * 0.018 * w, v = py + sin(f) * 0.013 * 2 * h
                a += min(1, route?.at(u, v) ?? 0) * 0.2; b += min(1, seal?.at(u, v) ?? 0) * 0.2
            }
            return SIMD4(a, b, 0, 1)
        }
    }

    /// 合着的那一面：磨砂硬塑料，光从左上斜着压过去。顶边是铰链。
    func shell(_ size: CGSize, _ lines: Etching?) -> CGImage {
        let w = Float(page.width), wide = Float(size.width), high = Float(size.height), noise = SRPassportSurvivalNoise(seed), tint = Self.tint
        func far(_ x: Float, _ y: Float) -> Float { Self.box(x - wide / 2, y, wide / 2, high, 0.043 * w) }
        return Kit.pixels(size, scale) { x, y in
            let d = far(x, y), t = lines?.at(x, y) ?? .zero, s = ((x - wide / 2) * 0.62 + (y - high / 2) * 0.78) / w, band = exp(-s * s / 0.030) * 0.5
            var c = Kit.dim(tint, 0.30 + 0.50 * exp(d / 26)) + SIMD3(repeating: 0.016)
            c += Kit.dim(Kit.dim(tint, 1.3) + SIMD3(repeating: 0.10), band * 0.55)
            c += Kit.dim(Self.cyan, t.x * (0.24 + 0.75 * Kit.bump(s + 0.13, 0.13))) + Kit.dim(Self.yellow, t.y * (0.15 + 0.75 * Kit.bump(s - 0.13, 0.13)))
            c = Kit.blend(c, Kit.dim(SIMD3(0.90, 0.97, 0.98), 0.86 + 0.3 * band), t.z)
            c += SIMD3(repeating: (noise.hash((x * 4).rounded(.down), (y * 4).rounded(.down)) - 0.5) * 0.030 * (0.5 + band))
            // 铰链那一边：一道软槽，几条细棱，再起一条亮边。
            let slot = 0.030 * w, rib = 0.5 + 0.5 * cos((x - wide / 2) * 6.2832 / w * 46), ridge = 0.42 * rib * Kit.step(0, slot * 0.4, y) * (1 - Kit.step(slot * 0.6, slot, y))
            c = Kit.blend(c, Kit.dim(tint, 0.16 + ridge) + SIMD3(repeating: 0.01), 1 - Kit.step(slot - 0.6, slot + 0.6, y))
            c += Kit.dim(Self.edge, (0.42 * exp(-abs(y - slot - 0.6) / 0.7) + 0.55 * exp(-y / 0.8)) * 0.8)
            if d > -6 {
                let nx = (far(x + 0.5, y) - d) * 2, ny = (far(x, y + 0.5) - d) * 2
                c += Kit.dim(Self.edge, exp(-abs(d + 0.9) / 0.8) * (Self.cut(nx, -ny) * 0.35 + Self.cut(nx, ny) * 0.75 + 0.05) * 0.8)
            }
            return SIMD4(c, Kit.clamp(0.5 - d * Float(scale)))
        }
    }

    // MARK: 雨后的石板地

    /// 一块块磨平的深色石板，缝里是黑的。每块歪一点点，同一盏灯的倒影到了缝上就错开一截。只有三道灯，护照周围是暗的。
    func road(_ size: CGSize) -> CGImage {
        let w = Float(size.width), h = Float(size.height), n = Stone(z: Float(seed % 89) / 89), one = Float(scale)
        // 这套默认配色的两种强调色。
        let gold = SIMD3<Float>(0.953, 0.902, 0), aqua = SIMD3<Float>(0.141, 0.878, 0.910), gray = Self.tint.x * 0.3 + Self.tint.y * 0.5 + Self.tint.z * 0.2, stone = Kit.blend(SIMD3(repeating: gray), Self.tint, 0.55)
        /// 一道倒影：中间一根亮芯，外面一层很宽的晕，上下两头慢慢没了；风吹过的地方横着淡一截。
        func lamp(_ x: Float, _ y: Float, _ at: Float, _ from: Float, _ to: Float, _ wide: Float) -> Float {
            let u = (x - at * w) / wide, v = Kit.step(from - 0.16, from + 0.12, y / h) * (1 - Kit.step(to - 0.14, to + 0.16, y / h)), wind = 0.72 + 0.28 * n.one(x * 0.02, y * 0.16)
            return (exp(-u * u) * 0.78 * wind + exp(-u * u * 0.10) * 0.22) * v
        }
        return Kit.pixels(size, scale) { x, y in
            let sx = x / w, sy = y / h, ca = cos(Float(0.115)), sa = sin(Float(0.115)), v = (-sa * x + ca * y) / 104, row = v.rounded(.down)
            let u = (ca * x + sa * y) / 172 + (Int(row) & 1 != 0 ? 0.5 : 0) + 0.13 * n.hash(row, 4), column = u.rounded(.down), fx = u - column, fy = v - row
            let d = min(min(fx, 1 - fx) * 172, min(fy, 1 - fy) * 104) + (n.one(x * 0.35, y * 0.35) - 0.5) * 0.7, gap = 1 - Kit.step(0.9, 1.9, d), lip = Kit.step(1.6, 2.4, d) * (1 - Kit.step(2.4, 5.5, d))
            let k = n.hash(column + 7, row + 7), leanX = n.hash(column + 21, row + 21) - 0.5, leanY = n.hash(column + 53, row + 53) - 0.5, grain = n.hash((x * 2).rounded(.down), (y * 2).rounded(.down)), cloud = n.sum(x * 0.012 + k * 9, y * 0.012 + k * 9), mottle = n.sum(x * 0.06 + k * 5, y * 0.06 + k * 5)
            var c = Kit.dim(stone, (0.27 + 0.13 * k + 0.21 * cloud) * (0.93 + 0.14 * mottle) + (grain - 0.5) * 0.030)
            if grain >= 0.9965 { c += SIMD3(0.06, 0.072, 0.08) }
            let rx = x + leanX * 12 + (n.one(x * 0.02, y * 0.07) - 0.5) * 7 + (n.one(x * 0.03 + 7, y * 0.30 + 7) - 0.5) * 2.6, wet = 0.62 * (0.80 + 0.35 * cloud)
            c += Kit.dim(gold, lamp(rx, y, 0.085, 0.12, 0.50, 9) * 0.62 * wet) + Kit.dim(aqua, lamp(rx, y, 0.885, 0.04, 0.38, 11) * 0.80 * wet)
            c += Kit.dim(Kit.blend(gold, aqua, 0.82), lamp(rx, y, 0.63, 0.82, 1.06, 13) * 0.55 * wet)
            // 天光在水膜上
            let sky = max(0, 1 - hypot((sx - 0.24) * 0.9, (sy - 0.05) * 1.35))
            c += Kit.dim(stone, 0.42 * sky * sky * (0.8 + 0.5 * leanY))
            c = Kit.dim(c, 1 - 0.55 * gap) + Kit.dim(stone, fy <= 0.5 ? 0.16 * lip : 0)
            c = Kit.dim(c, 0.46 + 0.54 * Kit.step(0.22, 0.72, hypot(sx - 0.5, (sy - 0.535) * 1.42))) + SIMD3(repeating: (n.hash(x * one, y * one) - 0.5) / 220)
            return SIMD4(c, 1)
        }
    }
    /// 石板那段着色器自己的噪点：抹得比纸圆，四层。
    private struct Stone {
        let z: Float
        func hash(_ x: Float, _ y: Float) -> Float {
            var a = Kit.fract(x * 0.1031 + z), b = Kit.fract(y * 0.1030 + z), c = Kit.fract(x * 0.0973 + z)
            let d = a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
            a += d; b += d; c += d
            return Kit.fract((a + b) * c)
        }
        func one(_ x: Float, _ y: Float) -> Float {
            let i = x.rounded(.down), j = y.rounded(.down), u = x - i, v = y - j, s = u * u * u * (u * (u * 6 - 15) + 10), t = v * v * v * (v * (v * 6 - 15) + 10)
            let a = hash(i, j), b = hash(i + 1, j), c = hash(i, j + 1), d = hash(i + 1, j + 1), top = a + (b - a) * s
            return top + (c + (d - c) * s - top) * t
        }
        func sum(_ x: Float, _ y: Float) -> Float {
            var x = x, y = y, s: Float = 0, a: Float = 0.5
            for _ in 0..<4 { s += a * one(x, y); (x, y) = (1.6 * x - 1.2 * y + 3.7, 1.2 * x + 1.6 * y + 3.7); a *= 0.5 }
            return s
        }
    }
}

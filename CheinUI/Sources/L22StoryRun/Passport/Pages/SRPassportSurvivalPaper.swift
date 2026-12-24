import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit

/// 末世的纸、帆布、铁皮。网页 book-survival.js 里 PAPER、HOLE、CLOTH、TIN 四段着色器，一个数不改地搬过来，在手机里逐个像素算。
struct SRPassportSurvivalPaper {
    let page: CGSize, scale: CGFloat, noise: SRPassportSurvivalNoise
    /// 半本多高，页宽的倍数。
    private var half: Float { Float(page.height / page.width) }

    init(page: CGSize, scale: CGFloat, seed: UInt32) { self.page = page; self.scale = scale; noise = SRPassportSurvivalNoise(seed) }

    /// 离烧穿的那一角多远，小于 0 就是洞。x、y 是页宽的倍数，中缝是 0。
    private func burn(_ x: Float, _ y: Float) -> Float {
        let a = (x - 1) * 0.6, b = y - half
        return (a * a + b * b).squareRoot() + (noise.sum(x * 15, y * 15) - 0.5) * 0.030 + (noise.one(x * 70, y * 70) - 0.5) * 0.006 + (noise.one(x * 170, y * 170) - 0.5) * 0.003 - 0.046
    }
    /// 右下角烧穿的洞，只算那五分之一。盖在画好的页上把它挖掉。
    func hole() -> CGImage {
        let side = page.width * 0.2, w = Float(page.width), edge = 0.8 / Float(page.width * scale)
        return Kit.pixels(CGSize(width: side, height: side), scale) { x, y in SIMD4(0, 0, 0, Kit.step(edge, -edge, burn(x / w + 0.8, y / w + half - 0.2))) }
    }

    /// 再生黄纸：水渍、手拿黑的边、折痕、烧焦的一角。isBack 是翻过去的那一面，烧的是同一个角，看它在上边。
    func sheet(upper: Bool, isBack: Bool) -> CGImage {
        let w = Float(page.width), top = upper ? half : 0
        return Kit.pixels(page, scale) { x, y in SIMD4(paper(x / w, y / w - top, burnt: upper ? isBack : true), 1) }
    }

    private func wet(_ x: Float, _ y: Float, _ cx: Float, _ cy: Float, _ r: Float, _ c: inout SIMD3<Float>) {
        let a = x - cx, b = (y - cy) * 1.12, d = (a * a + b * b).squareRoot() + (noise.sum(x * 4.6 + cx * 9, y * 4.6 + cy * 9) - 0.5) * 0.15 - r, e = (noise.one(x * 70, y * 70) - 0.5) * 0.002
        let inside = Kit.step(0, -0.004, d), stain = Kit.bump(d + 0.002 + e, 0.0026) * 0.75 + inside * exp(min(0, d) / 0.028) * 0.42 + inside * 0.10
        c *= SIMD3(1 - 0.10 * stain, 1 - 0.17 * stain, 1 - 0.30 * stain)
    }

    private func paper(_ x: Float, _ y: Float, burnt: Bool) -> SIMD3<Float> {
        let n = noise
        var c = SIMD3<Float>(0.925, 0.862, 0.706)
        c = Kit.dim(c, 0.955 + 0.09 * n.sum(x * 2.6 + 5, y * 2.6 + 5))
        c = Kit.blend(c, SIMD3(0.86, 0.83, 0.74), 0.34 * n.sum(x * 6 + 20, y * 6 + 20))
        c = Kit.dim(c, 0.955 + 0.065 * n.sum(x * 34, y * 52) + 0.025 * n.one(x * 330, y * 330))
        // 纸浆里的碎屑
        let i = (x * 150).rounded(.down), j = (y * 150).rounded(.down), h = n.hash(i, j)
        if h >= 0.93 {
            let t = n.hash(i + 9, j + 9) * 6.28, u = x * 150 - i - 0.5 + (n.hash(i + 3, j + 3) - 0.5) * 0.5, v = y * 150 - j - 0.5 + (n.hash(i + 5, j + 5) - 0.5) * 0.5
            let along = abs(cos(t) * u + sin(t) * v), across = abs(-sin(t) * u + cos(t) * v)
            c = Kit.blend(c, h > 0.975 ? SIMD3(0.40, 0.30, 0.20) : SIMD3(0.66, 0.52, 0.34), Kit.step(0.06, 0, across) * Kit.step(0.34, 0.2, along) * 0.5)
        }
        wet(x, y, 0.985, -0.03, 0.215, &c); wet(x, y, 1.03, 0.10, 0.155, &c); wet(x, y, -0.02, -0.50, 0.20, &c)
        // 手拿过的边和左下角的拇指印
        let edge = min(min(x, 1 - x), half - abs(y)), grip = exp(-edge / 0.022) * (0.35 + 0.9 * n.sum(x * 9, y * 9))
        c *= SIMD3(1 - 0.20 * grip, 1 - 0.25 * grip, 1 - 0.32 * grip)
        let tx = x - 0.03, ty = (y - 0.50) * 0.7, thumb = exp(-(tx * tx + ty * ty) / 0.006) * n.sum(x * 16, y * 16)
        c *= SIMD3(1 - 0.22 * thumb, 1 - 0.26 * thumb, 1 - 0.30 * thumb)
        // 折痕：竖的一道从头到尾，上页横的一道，左下角折过一次
        for fold in 0..<3 {
            let d: Float
            switch fold {
            case 0: d = x - 0.5 + (n.one(y * 22, 1) - 0.5) * 0.0035
            case 1: d = y < -0.02 ? y + 0.318 + (n.one(x * 22, 4) - 0.5) * 0.0035 : 9
            default: d = x * 0.707 + (half - y) * 0.707 - 0.105 + (n.one(x * 20, y * 20) - 0.5) * 0.003
            }
            guard abs(d) < 0.15 else { continue }   // 再远就一点都不剩了
            let w = n.sum(x * 26 + Float(fold) * 7, y * 26 + Float(fold) * 7)
            c = Kit.blend(c, SIMD3(0.985, 0.955, 0.875), (Kit.bump(d, 0.0016) * 0.8 + Kit.bump(d, 0.0062) * 0.45) * Kit.step(0.36, 0.62, w))
            c = Kit.dim(c, 1 - 0.20 * Kit.bump(d - 0.0022, 0.0013) * (0.4 + w) - 0.05 * exp(-abs(d) / 0.02))
        }
        guard burnt else { return c }
        // 烧过的边：焦黄、深棕、炭黑
        let d = burn(x, abs(y))
        guard d < 0.03 else { return c }
        var z = c; z *= Kit.blend(SIMD3(repeating: 1), SIMD3(0.80, 0.58, 0.32), Kit.step(0.026, 0.008, d))
        z = Kit.blend(z, SIMD3(0.36, 0.19, 0.075), Kit.step(0.0125, 0.0065, d + (n.one(x * 60, y * 60) - 0.5) * 0.004))
        return Kit.blend(z, Kit.dim(SIMD3(0.045, 0.036, 0.032), (0.7 + 0.9 * n.one(x * 240, y * 240))), Kit.step(0.0072, 0.0048, d + (n.one(x * 80, y * 80) - 0.5) * 0.003))
    }

    // MARK: 帆布

    /// 平纹帆布：一根根纱，磨白的边角，包边和缝线。mask 是漏版，白漆只沾在纱的顶上；封底没有。
    func cloth(_ size: CGSize, mask: CGImage?) -> CGImage {
        let w = Float(page.width), sx = Float(size.width) / w, sy = Float(size.height) / w, n = noise
        let paint = mask.map { Stencil($0, w * Float(scale)) }
        return Kit.pixels(size, scale) { px, py in
            let x = px / w, y = py / w
            let u = (x + (n.sum(x * 7, y * 7) - 0.5) * 0.006) / 0.0062, v = (y + (n.sum(x * 7 + 9, y * 7 + 9) - 0.5) * 0.006) / 0.0062, i = u.rounded(.down), j = v.rounded(.down)
            let ax = max(0, sin(3.1416 * (u - i))), ay = max(0, sin(3.1416 * (v - j))), over = (Int(i) + Int(j)) & 1 != 0
            let top = over ? pow(ax, 0.7) * (0.45 + 0.55 * ay) : pow(ay, 0.7) * (0.45 + 0.55 * ax), thread = over ? n.hash(i, 3) : n.hash(7, j)
            let fuzz = n.one(x * 900, y * 240) * 0.5 + n.one(x * 240, y * 900) * 0.5
            var c = Kit.dim(SIMD3(0.315, 0.322, 0.215), (0.80 + 0.34 * thread) * (0.82 + 0.3 * n.sum(x * 5, y * 5)))
            // 磨白：边、角、折过的地方
            let e = min(min(x, sx - x), min(y, sy - y)), g = n.sum(x * 11 + 2, y * 11 + 2), hem: Float = 0.034
            let cx = max(0.10 - min(x, sx - x), 0), cy = max(0.10 - (sy - y), 0), corner = (cx * cx + cy * cy).squareRoot()
            let wear = Kit.clamp(Kit.step(0.022, 0, e + (g - 0.5) * 0.03) + Kit.step(0.045, 0.12, corner + (g - 0.5) * 0.09) * 0.9 + Kit.step(0.60, 0.76, n.sum(x * 3 + 4, y * 7 + 4)) * 0.45)
            c = Kit.blend(c, Kit.dim(SIMD3(0.62, 0.585, 0.44), (0.8 + 0.4 * thread)), wear * (0.35 + 0.65 * top))
            c = Kit.dim(c, 1 - 0.42 * Kit.step(0.56, 0.72, n.sum(x * 3.1 + 13, y * 3.1 + 13)) * (1 - wear))
            if let paint {
                let m = paint.at(x, y), stuck = m * Kit.step(0.10, 0.34, top + 0.55 * (n.sum(x * 24, y * 24) - 0.36) - wear * 0.35) * (1 - 0.75 * Kit.step(0.57, 0.66, n.sum(x * 15 + 31, y * 15 + 31)))
                c = Kit.blend(c, Kit.dim(SIMD3(0.90, 0.875, 0.79), (0.86 + 0.14 * thread)), stuck * 0.95)
                // 漏版边上飞出来的漆雾
                var mist: Float = 0
                for k in 0..<8 { let t = Float(k) * 0.785; mist += paint.at(x + cos(t) * 0.011, y + sin(t) * 0.011) }
                if n.hash((x * 560).rounded(.down), (y * 560).rounded(.down)) >= 0.55 { c = Kit.blend(c, SIMD3(0.82, 0.80, 0.70), (1 - m) * mist / 8 * 0.22) }
            }
            c = Kit.dim(c, (0.52 + 0.60 * top) * (0.92 + 0.16 * fuzz))
            // 包边和缝线
            c = Kit.dim(c, (1 - 0.45 * Kit.bump(e - hem - 0.004, 0.0028)) * (1 + 0.22 * Kit.bump(e - hem + 0.006, 0.005)))
            let along = (x < hem + 0.004 || sx - x < hem + 0.004 ? y : x) / 0.0165, off = e - hem + 0.0085, s = Kit.fract(along + (n.hash(along.rounded(.down), 1) - 0.5) * 0.05)
            let stitch = Kit.step(0.0022, 0.0012, abs(off)) * Kit.step(0.10, 0.16, s) * Kit.step(0.86, 0.80, s)
            c = Kit.dim(c, 1 - 0.5 * Kit.step(0.004, 0.001, abs(off - 0.0012)) * Kit.step(0.05, 0.1, s) * Kit.step(0.95, 0.9, s))
            c = Kit.blend(c, Kit.dim(SIMD3(0.70, 0.65, 0.45), (0.7 + 0.45 * sin(3.14 * s)) * (1 - 0.35 * Kit.step(0, 0.002, off))), stitch)
            return SIMD4(Kit.dim(c, 1.18), 1)
        }
    }
    /// 漏版哪儿有洞。page 是页宽有几个像素。
    private struct Stencil {
        private let alpha: [UInt8], w: Int, h: Int, k: Float
        init(_ image: CGImage, _ page: Float) {
            var all: [UInt8] = []
            let size = CGSize(width: image.width, height: image.height)
            _ = Kit.picture(size, 1, touch: { d, w, h in all = (0..<(w * h)).map { d[$0 * 4 + 3] } }) { Kit.put(image, CGRect(origin: .zero, size: size), in: $0) }
            alpha = all; w = image.width; h = image.height; k = page
        }
        func at(_ x: Float, _ y: Float) -> Float {
            let i = min(w - 1, max(0, Int(x * k))), j = min(h - 1, max(0, Int(y * k)))
            return Float(alpha[j * w + i]) / 255
        }
    }

    // MARK: 桌面

    /// 刷过漆的铁皮：漆一层层磨薄，磨穿的地方是亮的钢，边上一圈底漆，划痕顺着几个方向；左上一盏提灯照着。
    func tin(_ size: CGSize) -> CGImage {
        let w = Float(size.width), sy = Float(size.height) / w, pixels = Float(size.width * scale), book = Float(page.width), n = noise
        func fine(_ x: Float, _ y: Float) -> Float { 0.5 * n.one(x, y) + 0.5 * n.one((0.8 * x - 0.6 * y) * 1.13 + 5, (0.6 * x + 0.8 * y) * 1.13 + 5) }
        /// 漆还剩多厚，小于 0 就磨穿了；中间放护照和标题，磨得少。
        func coat(_ x: Float, _ y: Float) -> Float {
            let v = y / sy, a = 0.8 * x - 0.6 * y, b = 0.6 * x + 0.8 * y, keep = 0.045 * Kit.step(0.02, 0.14, v) * (1 - Kit.step(0.80, 0.96, v))
            return 0.612 + keep - (n.sum(a * 2.3 + 1, b * 2.3 + 1) * 0.60 + n.sum(a * 7 + 7, b * 7 + 7) * 0.30 + fine(x * 44, y * 44) * 0.055 + fine(x * 120, y * 120) * 0.03)
        }
        func scratch(_ x: Float, _ y: Float, _ turn: Float, _ g: Float, _ k: Float) -> Float {
            let u = cos(turn) * x + sin(turn) * y, v = -sin(turn) * x + cos(turn) * y + 0.006 * n.one(u * 3, k), i = (v * g).rounded(.down), o = n.hash(i, k)
            guard o >= 0.90 else { return 0 }
            let l = n.one(u * (2 + 3 * n.hash(k, i)) + o * 40, i * 3.1)
            return Kit.step(0.60, 0.78, l) * Kit.step(1.3, 0.3, abs(Kit.fract(v * g) - 0.5) / g * pixels * (1.1 + o * 0.4))
        }
        return Kit.pixels(size, scale) { px, py in
            let x = px / w, y = py / w, h = coat(x, y), low = coat(x - 0.0026, y - 0.0026), brushed = fine(x * 4 + y, y * 230)
            var paint = Kit.dim(SIMD3(0.1404, 0.1738, 0.2395), (0.88 + 0.34 * n.sum(x * 1.7 + 3, y * 1.7 + 3)) * (0.965 + 0.07 * fine(x * 190, y * 190)))
            paint = Kit.dim(paint, 1 + 0.16 * Kit.step(0.10, 0.02, h))
            var steel = Kit.dim(SIMD3(0.215, 0.218, 0.220), (0.76 + 0.42 * brushed))
            steel = Kit.blend(steel, Kit.dim(SIMD3(0.150, 0.112, 0.088), (0.7 + 0.6 * fine(x * 70, y * 70))), Kit.step(0.42, 0.64, n.sum(x * 15 + 5, y * 15 + 5)) * 0.85)
            var c = Kit.blend(paint, Kit.dim(SIMD3(0.112, 0.092, 0.080), (0.8 + 0.4 * fine(x * 90, y * 90))), Kit.step(0.0075, 0.003, h) * 0.8)
            c = Kit.blend(c, steel, Kit.step(0.002, -0.002, h))
            c = Kit.dim(c, 1 + max(-0.5, min(0.5, Kit.step(-0.002, 0.014, h) - Kit.step(-0.002, 0.014, low))) * 0.45)
            let s = max(scratch(x, y, 0.31, 95, 1), scratch(x, y, -0.62, 70, 5) * 0.7, scratch(x, y, 1.32, 60, 9) * 0.6)
            c = Kit.blend(c, SIMD3(0.46, 0.46, 0.44), s * 0.34 * Kit.step(0, 0.02, h))
            c = Kit.dim(c, 1 - 0.32 * Kit.step(0.46, 0.70, n.sum(x * 2.7 + 19, y * 2.7 + 19)))
            // 提灯：网页的 lamp0，书的中缝在屏幕正中偏下一点。近处暖，远处冷，灯罩的铁条投出很淡的影。
            let dx = -0.78 - (px - w / 2) / book, dy = -1.05 - (py - Float(size.height) * 0.53) / book, r = (dx * dx + dy * dy + 1.42 * 1.42).squareRoot()
            let bar = 1 - 0.10 * Kit.step(0.55, 0.95, cos(atan2(-dy, -dx) * 9 - 3.9)), beam = 1.42 / r * bar * 1.16 * pow(1.82 / r, 1.05)
            let far = Kit.blend(SIMD3(0.60, 0.70, 0.84), SIMD3(repeating: 1), Kit.step(3.4, 1.9, r)), light = Kit.dim(far, 0.30) + Kit.dim(SIMD3(1.04, 0.94, 0.76), beam)
            return SIMD4(Kit.dim(c * light, 1.55), 1)
        }
    }
}

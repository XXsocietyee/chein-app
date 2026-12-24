import CoreGraphics
import Foundation

/// 三套各自把一张图印进纸里的办法，照小程序 paper-stop.js、survival-stop.js、stardust-stop.js。都是逐个像素算，几行一起算。
enum SRPassportPrints {
    private typealias Kit = SRPassportPaperKit
    private typealias Tone = SIMD3<Double>

    /// 铺满一块的图，和拉开过的明暗（0 黑 1 白）：太暗、太灰的照片也印得出东西。
    private struct Plate {
        let c: CGContext, light: [Double]
        init(_ image: CGImage, _ w: Double, _ h: Double, _ scale: Double, middle: Double) {
            let c = Kit.canvas(w, h, scale)
            Kit.photo(c, image, CGRect(x: 0, y: 0, width: w, height: h))
            let bytes = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow, n = c.width, all = c.width * c.height
            var level = [UInt8](repeating: 0, count: all), count = [Int](repeating: 0, count: 256)
            for i in 0..<all {
                let at = i / n * row + i % n * 4, v = (Int(bytes[at]) * 77 + Int(bytes[at + 1]) * 150 + Int(bytes[at + 2]) * 29) >> 8
                level[i] = UInt8(min(255, v)); count[min(255, v)] += 1
            }
            func quantile(_ u: Double) -> Double {
                var sum = 0
                for i in 0..<256 { sum += count[i]; if Double(sum) >= Double(all) * u { return Double(i) } }
                return 255
            }
            let low = quantile(0.02), span = max(48, quantile(0.98) - low), half = min(0.94, max(0.06, (quantile(0.5) - low) / span)), bow = min(1.7, max(0.42, log(middle) / log(half)))
            let table = (0..<256).map { pow(Kit.clamp((Double($0) - low) / span), bow) }
            self.c = c; light = level.map { table[Int($0)] }
        }
    }

    /// 纸本：钞票的雕线。一道道横线随明暗变粗变细，跟着起伏，边上淡进纸。fade 是这一处印几成，u、v 从 0 到 1。
    static func engraved(_ image: CGImage, _ size: CGSize, _ W: Double, _ scale: Double, _ seed: Int, _ ink: SIMD3<Double>, _ fade: (Double, Double) -> Double) -> CGImage {
        let plate = Plate(image, Double(size.width), Double(size.height), scale, middle: 0.56), c = plate.c, light = plate.light, w = c.width, h = c.height
        let bytes = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow, gap = W * 0.0086 * scale, sway = gap * 2.1, soft = 2.2 / gap, start = Double(seed % 7)
        let a = Kit.turn / (Double(w) * 0.9), b = Kit.turn / (Double(h) * 1.1)
        let across = (0..<w).map { sin(Double($0) * a + start) }, side = (0..<w).map { cos(Double($0) * a + start) }, small = (0..<w).map { sin(Double($0) * a * 2.7 + start * 2) * 0.35 }
        let down = (0..<h).map { (sin(Double($0) * b), cos(Double($0) * b)) }
        Kit.shade(c) { x, y in
            let part = fade(Double(x) / Double(w), Double(y) / Double(h))
            if part < 0.01 { return .zero }
            let at = y * row + x * 4, dark = 1 - light[y * w + x], wave = (across[x] * down[y].1 + side[x] * down[y].0 + small[x]) * sway
            var v = (Double(y) + wave) / gap - dark * 0.55
            v = abs(v - v.rounded(.down) - 0.5) * 2
            let wide = (0.06 + 0.86 * dark) * part, line = Kit.clamp((wide - v) / soft + 0.5) * min(1, wide * 5), wash = dark * 0.40 * part
            let own = Tone(Double(bytes[at]), Double(bytes[at + 1]), Double(bytes[at + 2])) / 255 * 0.86, k = 0.50 * (1 - line * 0.45)
            return SIMD4(ink + (own - ink) * k, line * 0.80 + (1 - line) * wash)
        }
        return c.makeImage()!
    }

    /// 末世：两块版套出来的。青黑的网点、橘红的线，没对准，边上墨没吃满。正片叠到纸上。
    static func halftone(_ image: CGImage, _ size: CGSize, _ W: Double, _ scale: Double, _ seed: UInt32) -> CGImage {
        let plate = Plate(image, Double(size.width), Double(size.height), scale, middle: 0.56), c = plate.c, light = plate.light, w = c.width, h = c.height
        let bytes = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
        // 橘红那块版要看旁边那一点，先抄一份谁偏暖
        let warm = (0..<w * h).map { i -> Double in let at = i / w * row + i % w * 4; return (Double(bytes[at]) - Double(bytes[at + 2])) / 255 }
        var dice = SRGroundDice(seed)
        let noise = SRPassportSurvivalField(&dice, 64), dot = Kit.turn / max(3.2, W * 0.0088 * scale) * 0.7071, line = Kit.turn / max(3, W * 0.0068 * scale) / 3.162
        let ox = Int((W * 0.0046 * scale).rounded()), oy = Int((W * 0.003 * scale).rounded()), rough = W * 0.011 * scale, one = 1 / (W * scale)
        let green = Tone(22, 69, 69) / 255, orange = Tone(196, 84, 42) / 255, paper = Tone(repeating: 1)
        Kit.shade(c) { x, y in
            let i = y * w + x, far = Double(min(x, w - 1 - x, min(y, h - 1 - y))), u = Double(x) * one, v = Double(y) * one, big = noise.value(u * 9, v * 9)
            var ink = 1 - max(0, big - 0.62) * 1.1
            if far < rough * 1.6 {
                let torn = noise.value(u * 37, v * 37) * 0.55 + noise.value(u * 170 + 9, v * 170) * 0.32 + big * 0.5 - 0.2
                ink *= Kit.clamp((far - rough * torn) * 0.8)
            }
            let s = 1 - light[i], o = 1 - light[max(0, y - oy) * w + max(0, x - ox)], net = 0.5 + 0.25 * cos(Double(x + y) * dot) + 0.25 * cos(Double(x - y) * dot)
            let first = ink * Kit.clamp(0.42 * s * s + 0.62 * Kit.clamp((s * 1.06 - net) * 3 + 0.45))
            let rule = 0.62 + 0.55 * (0.5 + 0.5 * cos(Double(x + y * 3) * line)), second = ink * min(0.86, Kit.clamp((0.16 + 0.62 * o + 0.55 * warm[i]) * rule))
            let a = paper - (paper - green) * first, b = paper - (paper - orange) * second, tone = a * b, alpha = 1 - tone.min()
            if alpha < 0.004 { return .zero }
            return SIMD4((tone - paper * (1 - alpha)) / alpha, alpha)
        }
        return c.makeImage()!
    }

    /// 星尘：绕着星心一圈圈的刻线，粗的地方亮。给的是三块版：红是银墨，绿是最亮处的箔，蓝是暗处的云母。x、y 是星心，从这一块的左上角量。
    static func ringed(_ image: CGImage, _ size: CGSize, _ x: Double, _ y: Double, _ scale: Double) -> CGImage {
        let plate = Plate(image, Double(size.width), Double(size.height), scale, middle: 0.44), c = plate.c, light = plate.light, w = c.width, pitch = 1.75 * scale, cx = x * scale, cy = y * scale
        Kit.shade(c) { px, py in
            let l = light[py * w + px], f = hypot(Double(px) - cx, Double(py) - cy) / pitch, p = abs(f - f.rounded(.down) - 0.5) * 2
            let cut = Kit.clamp((l * 1.12 - p) * 2.2 + 0.5), v = l * (0.5 + 0.5 * cut)
            return SIMD4(0.933 * v, l > 0.8 ? 0.588 * (l - 0.8) * 5 * cut : 0, 0.227 * (1 - v) * l.squareRoot(), 1)
        }
        return c.makeImage()!
    }
}

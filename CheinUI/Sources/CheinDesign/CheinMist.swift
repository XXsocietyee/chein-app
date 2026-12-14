import SwiftUI

/// Prototype `noiseTex()` (zz-mist.js): 96×192 fbm value noise, cool blue-grey, alpha 150…245.
package enum CheinMist {
    private static let image: CGImage? = {
        let w = 96
        let h = 192
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        func rnd(_ x: Double, _ y: Double, _ s: Double) -> Double {
            let n = sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453
            return n - n.rounded(.down)
        }
        func vn(_ x: Double, _ y: Double, _ s: Double) -> Double {
            let xi = x.rounded(.down)
            let yi = y.rounded(.down)
            let xf = x - xi
            let yf = y - yi
            let u = xf * xf * (3 - 2 * xf)
            let v = yf * yf * (3 - 2 * yf)
            let a = rnd(xi, yi, s)
            let b = rnd(xi + 1, yi, s)
            let c = rnd(xi, yi + 1, s)
            let d = rnd(xi + 1, yi + 1, s)
            return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
        }
        for y in 0..<h {
            for x in 0..<w {
                var f = 0.0
                var amp = 0.55
                var fr = 1.0 / 22.0
                for o in 0..<4 {
                    f += amp * vn(Double(x) * fr, Double(y) * fr, Double(o))
                    amp *= 0.5
                    fr *= 2.1
                }
                let v = max(0, min(1, (f - 0.25) * 1.6))
                let alpha = (150 + v * 95) / 255
                let i = (y * w + x) * 4
                bytes[i] = UInt8(min(255, (150 + v * 70) * alpha))
                bytes[i + 1] = UInt8(min(255, (158 + v * 70) * alpha))
                bytes[i + 2] = UInt8(min(255, (176 + v * 66) * alpha))
                bytes[i + 3] = UInt8(min(255, alpha * 255))
            }
        }
        let space = CGColorSpaceCreateDeviceRGB()
        let made: CGImage? = bytes.withUnsafeMutableBytes { raw -> CGImage? in
            guard let ctx = CGContext(
                data: raw.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
        return made
    }()

    // Keep both drifting layers over the viewport, including the short location preview.
    private static func offsets(size: CGSize, elapsed t: Double) -> (CGFloat, CGFloat) {
        let travel = max(1, size.width) * 0.6
        let phase = CGFloat(abs(t) * 6).truncatingRemainder(dividingBy: travel * 2)
        let dx = travel - abs(travel - phase)
        let dy = max(20 - size.height * 0.1, CGFloat(sin(t * 0.2) * 12))
        return (dx, dy)
    }

    package static func draw(_ context: inout GraphicsContext, size: CGSize, elapsed t: Double) {
        let w = size.width
        let h = size.height
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 18 / 255, green: 20 / 255, blue: 28 / 255, opacity: 0.55)))
        if let cg = image {
            let tex = Image(decorative: cg, scale: 1)
            let (dx, dy) = offsets(size: size, elapsed: t)
            context.opacity = 0.85
            context.draw(tex, in: CGRect(x: -dx, y: dy - 20, width: w * 1.6, height: h * 1.1))
            context.opacity = 0.5
            context.draw(tex, in: CGRect(x: dx * 0.6 - w * 0.4, y: min(0, max(-h * 0.05, -dy)), width: w * 1.4, height: h * 1.05))
            context.opacity = 1
        }
    }
}

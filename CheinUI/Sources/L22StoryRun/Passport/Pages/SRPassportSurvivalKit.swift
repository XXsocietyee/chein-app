import CoreGraphics
import CoreText
import Foundation

/// 末世、城市两套共用的底子，照网页 book.js 的 KIT。画布里 y 朝下，和网页一个坐标，数字才能直接搬。
enum SRPassportSurvivalKit {
    static let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a) }

    /// 路线名的散列当种子，同一趟两次画出来一样。
    static func seed(_ text: String) -> UInt32 { text.utf16.reduce(2_166_136_261) { ($0 ^ UInt32($1)) &* 16_777_619 } }

    // MARK: 画布

    /// touch 在画完以后逐个像素改，拿到的是预乘过的 RGBA。
    static func picture(_ size: CGSize, _ scale: CGFloat, touch: ((UnsafeMutablePointer<UInt8>, Int, Int) -> Void)? = nil, _ draw: (CGContext) -> Void) -> CGImage {
        let w = max(1, Int((size.width * scale).rounded())), h = max(1, Int((size.height * scale).rounded()))
        guard let x = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { preconditionFailure("护照：开不出 \(w)×\(h) 的画布") }
        x.translateBy(x: 0, y: CGFloat(h))
        x.scaleBy(x: CGFloat(w) / size.width, y: -CGFloat(h) / size.height)
        x.interpolationQuality = .high
        draw(x)
        if let touch, let data = x.data { touch(data.assumingMemoryBound(to: UInt8.self), w, h) }
        guard let image = x.makeImage() else { preconditionFailure("护照：\(w)×\(h) 的画布取不出图") }
        return image
    }

    /// 网页交给显卡算的那几张，这里逐个像素算，一行一行分给几个核。给的是没有预乘的颜色和不透明度，0～1。
    static func pixels(_ size: CGSize, _ scale: CGFloat, _ color: @escaping (Float, Float) -> SIMD4<Float>) -> CGImage {
        picture(size, scale, touch: { data, w, h in
            let sx = Float(size.width) / Float(w), sy = Float(size.height) / Float(h)
            DispatchQueue.concurrentPerform(iterations: h) { j in
                for i in 0..<w {
                    let c = color((Float(i) + 0.5) * sx, (Float(j) + 0.5) * sy), a = clamp(c.w), at = (j * w + i) * 4
                    data[at] = byte(c.x * a); data[at + 1] = byte(c.y * a); data[at + 2] = byte(c.z * a); data[at + 3] = byte(a)
                }
            }
        }, { _ in })
    }
    static func byte(_ v: Float) -> UInt8 { UInt8(clamp(v) * 255 + 0.5) }

    static func put(_ image: CGImage, _ r: CGRect, in x: CGContext) {
        x.saveGState(); x.translateBy(x: r.minX, y: r.maxY); x.scaleBy(x: 1, y: -1)
        x.draw(image, in: CGRect(origin: .zero, size: r.size)); x.restoreGState()
    }
    /// 放大到盖满，多出来的裁掉。
    static func fill(_ image: CGImage, _ r: CGRect, in x: CGContext) {
        let k = max(r.width / CGFloat(image.width), r.height / CGFloat(image.height)), w = CGFloat(image.width) * k, h = CGFloat(image.height) * k
        x.saveGState(); x.clip(to: r); put(image, CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h), in: x); x.restoreGState()
    }
    /// 影子的偏移不跟着坐标系走，要自己换成像素、把上下倒过来。
    static func shadow(_ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat, _ color: CGColor, _ scale: CGFloat, in x: CGContext) {
        x.setShadow(offset: CGSize(width: dx * scale, height: -dy * scale), blur: blur * scale, color: color)
    }

    // MARK: 线

    static func trace(_ points: [CGPoint], close: Bool = false, in x: CGContext) {
        guard points.count > 1 else { return }
        x.addLines(between: points)
        if close { x.closePath() }
    }
    /// 每一点到下一点的正中，拐弯是圆的。
    static func smooth(_ p: [CGPoint], in x: CGContext) {
        guard let first = p.first, let last = p.last else { return }
        x.move(to: first)
        for i in 1..<max(1, p.count - 1) { x.addQuadCurve(to: CGPoint(x: (p[i].x + p[i + 1].x) / 2, y: (p[i].y + p[i + 1].y) / 2), control: p[i]) }
        x.addLine(to: last)
    }
    static func oval(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ turn: CGFloat = 0, in x: CGContext) {
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2), transform: CGAffineTransform(translationX: cx, y: cy).rotated(by: turn))
        x.addPath(path)
    }
    static func dot(_ p: CGPoint, _ r: CGFloat, in x: CGContext) { x.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)) }

    static func gradient(_ colors: [CGColor], _ stops: [CGFloat]) -> CGGradient {
        guard let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: stops) else { preconditionFailure("护照：渐变的颜色和位置对不上") }
        return g
    }
    static func linear(_ colors: [CGColor], _ stops: [CGFloat], from a: CGPoint, to b: CGPoint, in x: CGContext) {
        x.drawLinearGradient(gradient(colors, stops), start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    static func radial(_ colors: [CGColor], _ stops: [CGFloat], at p: CGPoint, from r0: CGFloat, to r1: CGFloat, in x: CGContext) {
        x.drawRadialGradient(gradient(colors, stops), startCenter: p, startRadius: r0, endCenter: p, endRadius: r1, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    // MARK: 字

    static let bold = "PingFangSC-Semibold", medium = "PingFangSC-Medium", kai = "CYWenKai-Regular"

    /// gap 是字距，字号的几倍。
    static func line(_ text: String, _ size: CGFloat, _ face: String, _ color: CGColor, gap: CGFloat = 0) -> (line: CTLine, width: CGFloat) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName(face as CFString, size, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
            NSAttributedString.Key(kCTKernAttributeName as String): size * gap,
        ]))
        return (line, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) - size * gap)
    }
    /// align：0 靠左，0.5 居中，1 靠右。y 是基线。
    static func write(_ text: String, _ size: CGFloat, _ face: String, _ color: CGColor, at p: CGPoint, align: CGFloat = 0, gap: CGFloat = 0, in x: CGContext) {
        let set = line(text, size, face, color, gap: gap)
        x.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        x.textPosition = CGPoint(x: p.x - set.width * align, y: p.y)
        CTLineDraw(set.line, x)
    }
    /// 太长先缩小，缩到 least 还放不下就多折一行，一个字都不切掉。height 是这几行一共能占多高。
    static func fit(_ text: String, _ size: CGFloat, _ face: String, width: CGFloat, height: CGFloat, least: CGFloat, gap: CGFloat = 0) -> (size: CGFloat, rows: [String]) {
        let all = Array(text), black = rgb(0, 0, 0)
        var best: (size: CGFloat, rows: [String]) = (0, [text])
        for n in 1...4 where n <= max(1, all.count) {
            let long = Int((Double(all.count) / Double(n)).rounded(.up))
            let rows = stride(from: 0, to: all.count, by: max(1, long)).map { String(all[$0..<min(all.count, $0 + long)]) }
            let wide = rows.map { line($0, size, face, black, gap: gap).width }.max() ?? 0
            let fits = min(size, size * width / max(1, wide), height / (1.2 * CGFloat(max(1, rows.count))))
            if fits > best.size { best = (fits, rows) }
            if best.size >= least { break }
        }
        return best
    }
    /// 几行字的正中落在 middle 上。
    static func block(_ text: String, _ size: CGFloat, _ face: String, _ color: CGColor, x at: CGFloat, middle: CGFloat, width: CGFloat, height: CGFloat, least: CGFloat, align: CGFloat = 0, gap: CGFloat = 0, in x: CGContext) {
        let set = fit(text, size, face, width: width, height: height, least: least, gap: gap), step = set.size * 1.2
        for (i, row) in set.rows.enumerated() {
            write(row, set.size, face, color, at: CGPoint(x: at, y: middle + (CGFloat(i) - CGFloat(set.rows.count - 1) / 2) * step + set.size * 0.355), align: align, gap: gap, in: x)
        }
    }
    /// 折行：标点不站在行首，开引号不留在行尾，最后不剩一两个字。
    static func wrap(_ text: String, _ limit: Int) -> [String] {
        var a = Array(text), out: [String] = []
        let m = max(4, limit), stop = Set("，。！？；…"), close = Set("」』）"), tail = Set("，。、！？…；：」』）》"), open = Set("「『（《")
        while a.count > m {
            var n = a.count - m < 4 ? max(4, a.count - 6) : m, i = min(n, m)
            while Double(i) > Double(m) * 0.55 {
                if stop.contains(a[i - 1]), !close.contains(a[i]), a.count - i >= 4 { n = i; break }
                i -= 1
            }
            while n > 1, tail.contains(a[n]) || open.contains(a[n - 1]) { n -= 1 }
            out.append(String(a[0..<n])); a.removeFirst(n)
        }
        return a.isEmpty ? out : out + [String(a)]
    }

    // MARK: 数

    static func clamp(_ v: Float) -> Float { v > 0 ? min(1, v) : 0 }
    // 颜色乘一个数、两种颜色掺在一起，单独写成函数：直接在长式子里混着写，编译器要算很久。
    static func blend(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ u: Float) -> SIMD3<Float> { a + (b - a) * u }
    static func dim(_ c: SIMD3<Float>, _ k: Float) -> SIMD3<Float> { c * k }
    static func step(_ a: Float, _ b: Float, _ v: Float) -> Float { let u = clamp((v - a) / (b - a)); return u * u * (3 - 2 * u) }
    /// 离 0 越远越小的一道鼓包。
    static func bump(_ v: Float, _ w: Float) -> Float { let u = v / w; return exp(-u * u) }
    static func fract(_ v: Float) -> Float { v - v.rounded(.down) }
}

/// 着色器里的那种噪点，z 是种子。和网页一样用单精度，算出来的花纹才是同一片。
struct SRPassportSurvivalNoise {
    let z: Float
    init(_ seed: UInt32) { z = Float(seed % 97) / 97 }

    func hash(_ x: Float, _ y: Float) -> Float {
        var a = SRPassportSurvivalKit.fract(x * 0.1031 + z), b = SRPassportSurvivalKit.fract(y * 0.1030 + z)
        let d = a * (b + 33.33) + b * (a + 33.33)
        a += d; b += d
        return SRPassportSurvivalKit.fract((a + b) * a * 7.13 + b)
    }
    func one(_ x: Float, _ y: Float) -> Float {
        let i = x.rounded(.down), j = y.rounded(.down), u = x - i, v = y - j, s = u * u * (3 - 2 * u), t = v * v * (3 - 2 * v)
        let a = hash(i, j), b = hash(i + 1, j), c = hash(i, j + 1), d = hash(i + 1, j + 1), top = a + (b - a) * s
        return top + (c + (d - c) * s - top) * t
    }
    /// 五层叠在一起。
    func sum(_ x: Float, _ y: Float) -> Float {
        var x = x, y = y, s: Float = 0, a: Float = 0.5
        for _ in 0..<5 { s += a * one(x, y); (x, y) = (1.6 * x - 1.2 * y + 3.7, 1.2 * x + 1.6 * y + 3.7); a *= 0.5 }
        return s
    }
}

/// 一张 n×n 的随机格子，中间抹平，走出边界从另一头接着来。
struct SRPassportSurvivalField {
    private let n: Int, grid: [Float]
    init(_ dice: inout SRGroundDice, _ n: Int = 32) { self.n = n; grid = (0..<(n * n)).map { _ in Float(dice.roll()) } }

    func value(_ x: Double, _ y: Double) -> Double {
        let i = Int(x.rounded(.down)), j = Int(y.rounded(.down)), u = x - Double(i), v = y - Double(j), s = u * u * (3 - 2 * u), t = v * v * (3 - 2 * v)
        func at(_ a: Int, _ b: Int) -> Double { Double(grid[((b % n + n) % n) * n + (a % n + n) % n]) }
        let top = at(i, j) + (at(i + 1, j) - at(i, j)) * s
        return top + (at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * s - top) * t
    }
    /// 正负各一半。
    func swing(_ x: Double, _ y: Double) -> Double { value(x, y) - 0.5 }
}

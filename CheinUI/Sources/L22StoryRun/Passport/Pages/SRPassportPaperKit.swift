import CoreGraphics
import CoreText
import Foundation
#if canImport(UIKit)
import UIKit
private typealias SRPassportPaperFont = UIFont
#else
import AppKit
private typealias SRPassportPaperFont = NSFont
#endif

/// 两套护照共用的零件，照网页 book.js 的 kit。坐标都从左上角起，单位是点；
/// 摊开的两面合用一套坐标：中缝是 y = 0，上面那面是负的，W 是页宽，H 是一面的高。
enum SRPassportPaperKit {
    typealias Dice = () -> Double
    static let turn = 2 * Double.pi
    static let sealAt = (x: 0.683, y: 0.455, r: 0.225), left = 0.045
    static let hexagon: [CGPoint] = (0..<6).map { CGPoint(x: cos(Double($0) / 6 * turn - turn / 4), y: sin(Double($0) / 6 * turn - turn / 4)) }

    // MARK: 数

    static func rng(_ seed: Int) -> Dice {
        var a = UInt32(truncatingIfNeeded: seed)
        if a == 0 { a = 1 }
        return {
            a = a &+ 0x6D2B79F5
            var t = (a ^ a >> 15) &* (1 | a)
            t = (t &+ (t ^ t >> 7) &* (61 | t)) ^ t
            return Double(t ^ t >> 14) / 4294967296
        }
    }

    static func seed(_ text: String) -> Int {
        var h: UInt32 = 2166136261
        for unit in text.utf16 { h = (h ^ UInt32(unit)) &* 16777619 }
        return Int(h)
    }

    static func clamp(_ v: Double) -> Double { min(1, max(0, v)) }
    static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    static func smooth(_ a: Double, _ b: Double, _ v: Double) -> Double { let t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t) }

    /// 一格格随机数，中间揉匀，四边接得上。
    struct Noise {
        let side: Int, values: [Double]
        init(_ dice: Dice, _ side: Int = 32) { self.side = side; values = (0..<side * side).map { _ in dice() } }
        func callAsFunction(_ x: Double, _ y: Double) -> Double {
            let i = Int(x.rounded(.down)), j = Int(y.rounded(.down)), u = smooth(0, 1, x - Double(i)), v = smooth(0, 1, y - Double(j))
            func at(_ a: Int, _ b: Int) -> Double { values[((b % side + side) % side) * side + (a % side + side) % side] }
            return mix(mix(at(i, j), at(i + 1, j), u), mix(at(i, j + 1), at(i + 1, j + 1), u), v)
        }
    }

    // MARK: 画布

    static func canvas(_ w: Double, _ h: Double, _ scale: Double) -> CGContext {
        let c = CGContext(data: nil, width: max(1, Int((w * scale).rounded())), height: max(1, Int((h * scale).rounded())), bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: CGFloat(c.height)); c.scaleBy(x: scale, y: -scale)
        c.interpolationQuality = .high
        return c
    }

    /// 一个像素一个像素地算，几行一起算。给出来的颜色还没乘透明度。
    static func shade(_ c: CGContext, _ pixel: (Int, Int) -> SIMD4<Double>) {
        let bytes = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow, width = c.width
        DispatchQueue.concurrentPerform(iterations: c.height) { y in
            for x in 0..<width {
                let v = pixel(x, y), a = clamp(v.w), at = y * row + x * 4
                bytes[at] = UInt8(clamp(v.x) * a * 255 + 0.5); bytes[at + 1] = UInt8(clamp(v.y) * a * 255 + 0.5)
                bytes[at + 2] = UInt8(clamp(v.z) * a * 255 + 0.5); bytes[at + 3] = UInt8(a * 255 + 0.5)
            }
        }
    }

    /// 透明度那一层，0～1。
    static func alpha(_ c: CGContext) -> [Double] {
        let bytes = c.data!.assumingMemoryBound(to: UInt8.self)
        return (0..<c.width * c.height).map { Double(bytes[$0 / c.width * c.bytesPerRow + $0 % c.width * 4 + 3]) / 255 }
    }

    static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a) }

    static func gradient(_ stops: [(Double, CGColor)]) -> CGGradient {
        CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops.map(\.1) as CFArray, locations: stops.map { CGFloat($0.0) })!
    }

    static func layer(_ c: CGContext, _ body: () -> Void) { c.beginTransparencyLayer(auxiliaryInfo: nil); body(); c.endTransparencyLayer() }
    static func keep(_ c: CGContext, _ body: () -> Void) { c.saveGState(); body(); c.restoreGState() }

    static func picture(_ c: CGContext, _ image: CGImage, _ r: CGRect) {
        keep(c) { c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(image, in: CGRect(origin: .zero, size: r.size)) }
    }

    /// 照片铺满一块，多的裁掉。
    static func photo(_ c: CGContext, _ image: CGImage, _ r: CGRect) {
        let k = max(r.width / CGFloat(image.width), r.height / CGFloat(image.height)), w = CGFloat(image.width) * k, h = CGFloat(image.height) * k
        keep(c) { c.clip(to: r); picture(c, image, CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h)) }
    }

    /// 影子的偏移不跟着坐标走，要自己换成像素，向下是负的。
    static func shadow(_ c: CGContext, _ x: Double, _ y: Double, _ blur: Double, _ color: CGColor, _ scale: Double) {
        c.setShadow(offset: CGSize(width: x * scale, height: -y * scale), blur: blur * scale, color: color)
    }

    /// 贴在纸上的东西，离纸 z 点，灯在左上。
    static func lift(_ c: CGContext, _ z: Double, _ scale: Double) {
        let k = z / 0.636
        shadow(c, 0.46 * k, 0.62 * k, (1.5 + z * 0.85) * 1.6, rgb(24, 14, 10, 0.52 / (1 + z / 46)), scale)
    }

    // MARK: 形状

    static func line(_ points: [CGPoint], closed: Bool = false) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: points)
        if closed { p.closeSubpath() }
        return p
    }

    static func ring(_ x: Double, _ y: Double, _ r: Double) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil) }

    static func addEllipse(_ p: CGMutablePath, _ x: Double, _ y: Double, _ a: Double, _ b: Double, _ angle: Double) {
        p.addEllipse(in: CGRect(x: -a, y: -b, width: a * 2, height: b * 2), transform: CGAffineTransform(translationX: x, y: y).rotated(by: angle))
    }

    static func stroke(_ c: CGContext, _ path: CGPath, _ color: CGColor, _ width: Double) { c.setStrokeColor(color); c.setLineWidth(width); c.addPath(path); c.strokePath() }
    static func fill(_ c: CGContext, _ path: CGPath, _ color: CGColor, evenOdd: Bool = false) { c.setFillColor(color); c.addPath(path); c.fillPath(using: evenOdd ? .evenOdd : .winding) }

    /// 照着这些点走一条顺的线。
    static func smoothLine(_ p: CGMutablePath, _ points: [CGPoint]) {
        p.move(to: points[0])
        for i in 1..<points.count - 1 {
            p.addQuadCurve(to: CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2), control: points[i])
        }
        p.addLine(to: points[points.count - 1])
    }

    static func paw(_ x: Double, _ y: Double, _ z: Double) -> CGPath {
        let p = CGMutablePath()
        for (a, b, u, v, r) in [(-0.72, -0.14, 0.2, 0.29, -0.42), (-0.27, -0.58, 0.21, 0.31, -0.1), (0.27, -0.58, 0.21, 0.31, 0.1), (0.72, -0.14, 0.2, 0.29, 0.42), (0, 0.36, 0.52, 0.42, 0)] {
            addEllipse(p, x + a * z, y + b * z, u * z, v * z, r)
        }
        return p
    }

    /// 骰子小图标，用奇偶填。
    static func die(_ x: Double, _ y: Double, _ z: Double) -> CGPath {
        let p = CGMutablePath()
        func add(_ ids: [Int], _ k: Double) { p.addLines(between: ids.map { CGPoint(x: x + hexagon[$0].x * z * k, y: y + hexagon[$0].y * z * k) }); p.closeSubpath() }
        add(Array(0..<6), 1); add([0, 2, 4], 0.64); add([0, 2, 4], 0.44)
        return p
    }

    /// 二十面骰朝着人的十个面，最后一个是正中那面；第三、一、二个写点数。
    static func dieFaces(_ z: Double) -> (rim: CGPath, faces: [[CGPoint]]) {
        let p = hexagon.map { CGPoint(x: $0.x * z, y: $0.y * z) }, q = [(0, -0.6), (0.52, 0.3), (-0.52, 0.3)].map { CGPoint(x: $0.0 * z, y: $0.1 * z) }
        return (line(p, closed: true), [[q[0], q[1], p[1]], [q[1], q[2], p[3]], [q[2], q[0], p[5]], [q[0], p[0], p[1]], [q[0], p[0], p[5]],
                                        [q[1], p[1], p[2]], [q[1], p[2], p[3]], [q[2], p[3], p[4]], [q[2], p[4], p[5]], q])
    }
    static func middle(_ f: [CGPoint]) -> CGPoint { CGPoint(x: (f[0].x + f[1].x + f[2].x) / 3, y: (f[0].y + f[1].y + f[2].y) / 3) }

    // MARK: 字

    enum Face { case medium, semibold, black, serif, kai }

    static func font(_ size: Double, _ face: Face) -> CTFont {
        switch face {
        case .medium: return SRPassportPaperFont.systemFont(ofSize: size, weight: .medium) as CTFont
        case .semibold: return SRPassportPaperFont.systemFont(ofSize: size, weight: .semibold) as CTFont
        case .black: return SRPassportPaperFont.systemFont(ofSize: size, weight: .black) as CTFont
        case .serif: return CTFontCreateWithName("NotoSerifSC-Black" as CFString, size, nil)
        case .kai: return CTFontCreateWithName("CYWenKai-Regular" as CFString, size, nil)
        }
    }

    private static func typeset(_ text: String, _ size: Double, _ face: Face, _ color: CGColor, _ gap: Double) -> CTLine {
        let attributes: [CFString: Any] = [kCTFontAttributeName: font(size, face), kCTForegroundColorAttributeName: color, kCTKernAttributeName: gap * size]
        return CTLineCreateWithAttributedString(CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary)!)
    }

    static func width(_ text: String, _ size: Double, _ face: Face, gap: Double = 0) -> Double {
        text.isEmpty ? 0 : CTLineGetTypographicBounds(typeset(text, size, face, rgb(0, 0, 0), gap), nil, nil, nil) - gap * size
    }

    /// y 是这一行正中的高度。align：0 靠左，0.5 居中，1 靠右。gap 是字距，按字号的倍数。
    static func write(_ c: CGContext, _ text: String, _ x: Double, _ y: Double, _ size: Double, _ face: Face, _ color: CGColor, align: Double = 0, gap: Double = 0) {
        c.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        c.textPosition = CGPoint(x: x - align * width(text, size, face, gap: gap), y: y + size * 0.36)
        CTLineDraw(typeset(text, size, face, color, gap), c)
    }

    /// 放不下先缩小；缩到 least 还放不下就换行，行数用完了再接着缩。
    static func fit(_ text: String, _ size: Double, least: Double, _ face: Face, max room: Double, lines: Int, gap: Double = 0) -> (size: Double, rows: [String]) {
        let letters = Array(text), least = min(least, size)
        for n in 1...lines {
            let each = max(1, (letters.count + n - 1) / n)
            let rows = stride(from: 0, to: letters.count, by: each).map { String(letters[$0..<min($0 + each, letters.count)]) }
            let wide = rows.map { width($0, 100, face, gap: gap) }.max() ?? 1, z = min(n == 1 ? size : least * 1.2, room / wide * 100)
            if z >= least || n == lines { return (z, rows) }
        }
        return (size, [])
    }

    /// 一段放得下的字，几行一起以 y 为正中。
    static func block(_ c: CGContext, _ text: String, _ x: Double, _ y: Double, _ size: Double, least: Double, _ face: Face, _ color: CGColor, max room: Double, lines: Int = 2,
                      align: Double = 0, gap: Double = 0, leading: Double = 1.22) {
        let f = fit(text, size, least: least, face, max: room, lines: lines, gap: gap)
        for (i, row) in f.rows.enumerated() { write(c, row, x, y + (Double(i) - Double(f.rows.count - 1) / 2) * f.size * leading, f.size, face, color, align: align, gap: gap) }
    }

    // MARK: 内容

    static func short(_ name: String) -> String {
        String(name.prefix { $0 != "（" && $0 != "(" }).trimmingCharacters(in: .whitespaces)
    }

    /// 2026.12.23 → 12月23日；认不出来就照原样写。
    static func day(_ date: String) -> String {
        let d = date.split(whereSeparator: { ".-/".contains($0) }).compactMap { Int($0) }
        return d.count > 2 ? "\(d[1])月\(d[2])日" : date
    }

    /// 封面上的年份，拆成左右两半。
    static func year(_ date: String) -> (String, String) {
        let y = String(date.prefix(4))
        return y.count == 4 && Int(y) != nil ? (String(y.prefix(2)), String(y.suffix(2))) : ("", "")
    }

    /// 左边那一栏：第几站、从哪到哪、走了多远。没有公里数就写分钟，都没有就不写。
    static func words(_ c: CGContext, _ t: SRPassportContent, _ W: Double, _ H: Double, _ ink: CGColor) {
        let x = W * left, room = W * (sealAt.x - sealAt.r - 0.04) - x, n = t.stops.count, small = W * 0.0235
        if n > 0 { block(c, "第 \(n) 站 / 共 \(n) 站", x, H * 0.16, small, least: small * 0.7, .medium, ink, max: room, gap: 0.01) }
        let names = n > 1 ? [t.stops[0].name, t.stops[n - 1].name] : t.stops.map(\.name)
        let sizes = names.map { fit(short($0), W * 0.071, least: W * 0.034, .black, max: room, lines: 2, gap: -0.035).size }
        for (i, name) in names.enumerated() {
            block(c, short(name), x, H * (n > 1 ? (i == 0 ? 0.34 : 0.54) : 0.44), min(sizes[i], (sizes.min() ?? 0) * 1.1), least: W * 0.034, .black, ink, max: room, gap: -0.035)
        }
        if let far = far(t) { block(c, far, x, H * 0.70, small, least: small * 0.7, .medium, ink, max: room, gap: 0.01) }
    }

    private static func far(_ t: SRPassportContent) -> String? {
        if let km = t.kilometres, km > 0 { return "走了 " + String(format: "%.1f", km) + " 公里" }
        // 起止是 [时, 分]，过了零点就加一天
        guard t.start.count == 2, t.end.count == 2 else { return nil }
        let minutes = (t.end[0] * 60 + t.end[1] - t.start[0] * 60 - t.start[1] + 1440) % 1440
        return minutes > 0 ? "走了 \(minutes) 分钟" : nil
    }

    /// 机读码固定 40 格：超了从前面的填充里减，点数一个都不少。
    static func machineCode(_ t: SRPassportContent) -> String {
        func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        let metres = String(Int(((t.kilometres ?? 0) * 1000).rounded()))
        let parts = ["P<CHEIN", t.date.filter { $0.isASCII && $0.isNumber }, two(t.stops.count) + "ST", String(repeating: "0", count: max(0, 4 - metres.count)) + metres + "M",
                     t.dice.prefix(3).map { "D" + two($0) }.joined()]
        var gaps = [2, 2, 2, 2, 0]
        let over = parts.joined().count + 8 - 40
        for i in 0..<max(0, min(4, over)) { gaps[i] = 1 }
        let code = zip(parts, gaps).map { $0 + String(repeating: "<", count: $1) }.joined()
        return code + String(repeating: "<", count: max(0, 40 - code.count))
    }

    static func code(_ c: CGContext, _ t: SRPassportContent, _ W: Double, _ H: Double, _ ink: CGColor) {
        let text = machineCode(t), k = W * 0.022 / 6, step = (W * (1 - left * 2) - 4 * k) / Double(text.count - 1), path = CGMutablePath()
        for (i, letter) in text.enumerated() {
            guard let d = letters[letter] else { continue }
            path.addPath(outline(d), transform: CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: W * left + Double(i) * step, ty: H * 0.895 - 3 * k))
        }
        keep(c) { c.setLineCap(.round); c.setLineJoin(.round); stroke(c, path, ink, W * 0.0024) }
    }

    /// 只有 M H V L Q Z 六种笔画，全是绝对坐标。
    private static func outline(_ d: String) -> CGPath {
        let p = CGMutablePath()
        var x = 0.0, y = 0.0, rest = Substring(d)
        while let command = rest.popFirst() {
            let body = rest.prefix { !$0.isLetter }, n = body.split(separator: " ").compactMap { Double($0) }
            rest = rest.dropFirst(body.count)
            switch command {
            case "H": x = n[0]; p.addLine(to: CGPoint(x: x, y: y))
            case "V": y = n[0]; p.addLine(to: CGPoint(x: x, y: y))
            case "Q": x = n[2]; y = n[3]; p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: n[0], y: n[1]))
            case "Z": p.closeSubpath()
            default:
                x = n[0]; y = n[1]
                if command == "M" { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
            }
        }
        return p
    }

    private static let letters: [Character: String] = [
        "0": "M1 0H3Q4 0 4 1V5Q4 6 3 6H1Q0 6 0 5V1Q0 0 1 0Z", "1": "M.6 1.2L2.2 0V6M.4 6H4", "2": "M0 1Q0 0 1 0H3Q4 0 4 1V2Q4 3 3 3.2L1 3.8Q0 4.2 0 5V6H4",
        "3": "M0 0H4L1.8 2.4Q4 2.4 4 4.2Q4 6 2 6H1Q0 6 0 5", "4": "M3 6V0L0 4.2H4", "5": "M4 0H.5V2.6H2.6Q4 2.6 4 4.3Q4 6 2.6 6H1Q0 6 0 5",
        "6": "M3.4 0Q0 1.2 0 4.2Q0 6 2 6Q4 6 4 4.3Q4 2.7 2.2 2.7Q.6 2.7 .1 3.9", "7": "M0 0H4V1L1.6 6",
        "8": "M2 0Q3.6 0 3.6 1.4Q3.6 2.8 2 2.8Q.4 2.8 .4 1.4Q.4 0 2 0ZM2 2.8Q4 2.8 4 4.4Q4 6 2 6Q0 6 0 4.4Q0 2.8 2 2.8Z", "9": "M.6 6Q4 4.8 4 1.8Q4 0 2 0Q0 0 0 1.7Q0 3.3 1.8 3.3Q3.4 3.3 3.9 2.1",
        "<": "M3.6 .8L.6 3L3.6 5.2", "C": "M4 1Q4 0 3 0H1Q0 0 0 1V5Q0 6 1 6H3Q4 6 4 5", "D": "M0 0H2.4Q4 0 4 1.8V4.2Q4 6 2.4 6H0Z", "E": "M4 0H0V6H4M0 3H3", "H": "M0 0V6M4 0V6M0 3H4",
        "I": "M.6 0H3.4M2 0V6M.6 6H3.4", "M": "M0 6V0L2 2.8L4 0V6", "N": "M0 6V0L4 6V0", "P": "M0 6V0H2.8Q4 0 4 1.7Q4 3.4 2.8 3.4H0",
        "S": "M4 .9Q4 0 3 0H1Q0 0 0 1.4Q0 2.6 1 2.8L3 3.2Q4 3.4 4 4.6Q4 6 3 6H1Q0 6 0 5.1", "T": "M0 0H4M2 0V6"
    ]

    /// 走过的路。北在上，方位不变，整条缩进右边那一栏，不压左边的字。不到两个点就没有。
    static func trail(_ t: SRPassportContent, _ W: Double, _ H: Double) -> [CGPoint] {
        let xs = t.stops.compactMap { $0.point.map { Double($0.x) } }, ys = t.stops.compactMap { $0.point.map { Double($0.y) } }
        guard xs.count == t.stops.count, let a = xs.min(), let b = xs.max(), let c = ys.min(), let d = ys.max(), b - a + d - c > 0 else { return [] }
        let k = min(W * 0.42 / max(b - a, 1e-9), H * 1.76 / max(d - c, 1e-9)), x = (a + b) / 2, y = (c + d) / 2
        return zip(xs, ys).map { CGPoint(x: W * 0.66 + ($0 - x) * k, y: H * -0.057 + ($1 - y) * k) }
    }

    /// 掷过骰子的三站：头、正中、尾。给出这一站是第几次掷的。
    static func rolled(_ i: Int, _ t: SRPassportContent) -> Int? {
        let m = t.stops.count - 1
        return [0, m / 2, m].prefix(min(3, t.dice.count)).firstIndex(of: i)
    }

    /// 贴在上面那页的两张照片，挑颜色多、反差大的。
    static func photos(_ t: SRPassportContent) -> [CGImage] {
        let all = t.stops.compactMap(\.photo).enumerated().map { i, image -> (i: Int, image: CGImage, v: Double) in
            let c = canvas(24, 24, 1)
            picture(c, image, CGRect(x: 0, y: 0, width: 24, height: 24))
            let d = c.data!.assumingMemoryBound(to: UInt8.self)
            var colour = 0.0, light = 0.0, square = 0.0, hot = 0.0
            for y in 0..<24 { for x in 0..<24 {
                let at = y * c.bytesPerRow + x * 4, p = [d[at], d[at + 1], d[at + 2]].map(Double.init), high = p.max()!, low = p.min()!
                colour += high - low; light += high; square += high * high
                if low > 232 { hot += 1 }
            } }
            let spread = max(0, square / 576 - light / 576 * light / 576).squareRoot()
            return (i, image, colour / 576 + spread * 0.8 - hot / 576 * 130)
        }
        return all.sorted { ($0.v, $1.i) > ($1.v, $0.i) }.prefix(2).sorted { $0.i > $1.i }.map(\.image)
    }

    static let shots = [(x: 0.207, y: -0.405, turn: -3.0), (x: 0.772, y: -0.40, turn: 4.0)], shotSize = (w: 0.40, h: 0.51)

    /// 贴纸：宽是页宽的 0.27，歪 6 度，靠着中缝。
    static func sticker(_ c: CGContext, _ image: CGImage, _ W: Double, _ scale: Double) {
        let k = W * 0.27 / Double(max(image.width, image.height)), w = Double(image.width) * k, h = Double(image.height) * k
        keep(c) {
            c.translateBy(x: min(W * 0.85, W - w * 0.56), y: min(W * -0.19, -h * 0.64)); c.rotate(by: -6 * .pi / 180)
            lift(c, 3, scale)
            picture(c, image, CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        }
    }

    // MARK: 前面几页的章

    struct Visa { var spread: Int, isUp: Bool, name: String, x: Double, y: Double, size: Double, turn: Double, alpha: Double, seed: Int }
    /// 前面有几个跨页盖着走过的站；翻开连翻六张，和网页一样。
    static let visaSpreads = 6

    static func visas(_ t: SRPassportContent, _ W: Double, _ H: Double) -> [Visa] {
        let stops = t.stops.dropLast(), dice = rng(seed(t.title) + 63), base = seed(t.title)
        guard !stops.isEmpty else { return [] }
        var out: [Visa] = []
        func add(_ stop: Int, _ i: Int, _ up: Bool, _ a: Double) {
            let size = sealAt.r * 2 * W * (0.92 + 0.2 * dice()), x = up ? 0.70 - 0.36 * a + (dice() - 0.5) * 0.08 : 0.30 + 0.38 * a + (dice() - 0.5) * 0.08
            let y = H * ((up ? -0.5 : 0.5) + (dice() - 0.5) * 0.16)
            out.append(Visa(spread: i, isUp: up, name: stops[stop].name, x: x * W, y: y, size: size, turn: (dice() - 0.5) * 0.62, alpha: 0.62 + 0.3 * dice(), seed: base + i * 7 + (up ? 1 : 0)))
        }
        for i in 0..<visaSpreads {
            add(i % stops.count, i, i % 2 == 1, i % 3 == 0 ? 0 : 1)
            if i < stops.count - visaSpreads { add(visaSpreads + i, i, i % 2 == 0, i % 2 == 1 ? 1 : 0) }
        }
        return out
    }

    // MARK: 结局

    /// 第一行是题目，后面是原文；只有一段就不当题目。
    static func ending(_ c: CGContext, _ text: String, _ W: Double, _ H: Double, _ title: CGColor, _ ink: CGColor) {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let first = lines.first else { return }
        let head = first.count <= 14 ? first : nil, body = head == nil ? lines : Array(lines.dropFirst()), w = W * 0.86
        var f = W * 0.0385
        while true {
            var rows: [(text: String, size: Double, isHead: Bool, up: Double, down: Double)] = []
            if let head { let z = min(W * 0.074, w / Double(head.count)); rows.append((head, z, true, z, f * 0.95)) }
            for (i, line) in body.enumerated() { for (j, row) in wrap(line, Int(w / f)).enumerated() { rows.append((row, f, false, f * (j > 0 ? 1.5 : i > 0 ? 1.72 : 1.3), 0)) } }
            let tall = rows.reduce(0) { $0 + $1.up + $1.down }
            if tall > H * 0.76 { f *= 0.95; continue }
            var y = H * 0.5 - tall / 2 + W * 0.012
            // write 按正中摆，这里算的是底线
            for row in rows { y += row.up; write(c, row.text, W * 0.07, y - row.size * 0.36, row.size, row.isHead ? .black : .medium, row.isHead ? title : ink); y += row.down }
            return
        }
    }

    /// 折行：标点不站在行首，开引号不留在行尾，最后不剩一两个字。
    private static func wrap(_ text: String, _ m: Int) -> [String] {
        var a = Array(text), out: [String] = []
        while a.count > m {
            var n = a.count - m < 4 ? max(4, a.count - 6) : m, i = min(n, m)
            while Double(i) > Double(m) * 0.55 {
                if "，。！？；…".contains(a[i - 1]), !"」』）".contains(a[i]), a.count - i >= 4 { n = i; break }
                i -= 1
            }
            while n > 1, "，。、！？…；：」』）》".contains(a[n]) || "「『（《".contains(a[n - 1]) { n -= 1 }
            out.append(String(a[..<n])); a.removeFirst(n)
        }
        return a.isEmpty ? out : out + [String(a)]
    }

    /// 没有照片的站：站名排满一张，挑让字最大的排法。纸本竖排，从右往左。
    static func nameCard(_ c: CGContext, _ name: String, _ r: CGRect, _ index: Int, paper: Bool) {
        let t = name.filter { !" ·，。、！？「」《》（）()".contains($0) }.map(String.init), w = Double(r.width), h = Double(r.height), u = w / 60
        guard !t.isEmpty else { return }
        let tints: [UInt32] = paper ? [0x7D2A1E, 0x22405C, 0x3D5236, 0x8A5A1C, 0x4B2F4E] : [0x141A3C, 0x1D1640, 0x0E2A40], tint = tints[index % tints.count]
        let ink = paper ? rgb(244, 234, 210) : rgb(238, 241, 255), dice = rng(seed(name))
        keep(c) {
            c.clip(to: r); c.translateBy(x: r.minX, y: r.minY)
            c.setFillColor(rgb(Double(tint >> 16), Double(tint >> 8 & 255), Double(tint & 255))); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            c.drawRadialGradient(gradient([(0, rgb(255, 255, 255, 0.16)), (1, rgb(0, 0, 0, 0.26))]), startCenter: CGPoint(x: w * 0.3, y: h * 0.2), startRadius: 0,
                                 endCenter: CGPoint(x: w * 0.5, y: h * 0.5), endRadius: max(w, h) * 0.8, options: .drawsAfterEndLocation)
            for _ in 0..<260 {
                c.setFillColor(dice() < 0.5 ? rgb(255, 255, 255, 0.05) : rgb(0, 0, 0, 0.07))
                c.fill(CGRect(x: dice() * w, y: dice() * h, width: (0.4 + dice() * 1.2) * u, height: 0.35 * u))
            }
            if !paper { for _ in 0..<40 { let a = 0.2 + dice() * 0.6; fill(c, ring(dice() * w, dice() * h, (0.15 + dice() * 0.4) * u), rgb(255, 255, 255, a)) } }
            stroke(c, CGPath(rect: CGRect(x: 2.6 * u, y: 2.6 * u, width: w - 5.2 * u, height: h - 5.2 * u), transform: nil), ink.copy(alpha: 0.55)!, 0.7 * u)
            let inW = w - 12 * u, inH = h - 12 * u, across = paper ? 1.1 : 1.06, down = paper ? 1.06 : 1.14
            var best = (lanes: 1, each: t.count, z: 0.0)
            for lanes in 1...t.count {
                let each = (t.count + lanes - 1) / lanes, columns = paper ? lanes : each, rows = paper ? each : lanes
                let z = min(inW / Double(columns) / across, inH / Double(rows) / down)
                if z > best.z { best = (lanes, each, z) }
            }
            let z = min(best.z, min(inW, inH) * 0.62)
            for (i, letter) in t.enumerated() {
                let lane = Double(i / best.each) - Double(best.lanes - 1) / 2, inLane = i / best.each == best.lanes - 1 ? t.count - (best.lanes - 1) * best.each : best.each
                let place = Double(i % best.each) - Double(inLane - 1) / 2
                if paper { write(c, letter, w / 2 - lane * z * across, h / 2 + place * z * down, z, .serif, ink, align: 0.5) }
                else { write(c, letter, w / 2 + place * z * across, h / 2 + lane * z * down, z, .serif, ink, align: 0.5) }
            }
        }
    }
}

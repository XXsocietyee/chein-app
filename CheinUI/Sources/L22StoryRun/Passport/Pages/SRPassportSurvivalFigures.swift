import CoreGraphics
import CoreText
import Foundation

private typealias Kit = SRPassportSurvivalKit

/// 两套都用的图形：骰子、爪印、机读码、那枚圆印。形状和数照网页 book.js、seal.js。
enum SRPassportSurvivalFigures {
    /// 路线、印、大字各占哪儿，页宽或页高的倍数。
    static let seal: (x: CGFloat, y: CGFloat, r: CGFloat) = (0.683, 0.455, 0.225), left: CGFloat = 0.045

    static let hex: [CGPoint] = (0..<6).map { let a = Double($0) / 6 * 2 * .pi - .pi / 2; return CGPoint(x: cos(a), y: sin(a)) }
    static func hexagon(_ c: CGPoint = .zero, _ z: CGFloat) -> [CGPoint] { hex.map { CGPoint(x: c.x + $0.x * z, y: c.y + $0.y * z) } }

    /// 二十面骰看得见的十个面，第一个是正中那面。
    static func faces(_ z: CGFloat) -> [[CGPoint]] {
        let p = hexagon(.zero, z), q = [(0, -0.6), (0.52, 0.3), (-0.52, 0.3)].map { CGPoint(x: $0.0 * z, y: $0.1 * z) }
        return [q, [q[0], q[1], p[1]], [q[1], q[2], p[3]], [q[2], q[0], p[5]], [q[0], p[0], p[1]], [q[0], p[0], p[5]], [q[1], p[1], p[2]], [q[1], p[2], p[3]], [q[2], p[3], p[4]], [q[2], p[4], p[5]]]
    }
    static func middle(_ f: [CGPoint]) -> CGPoint { CGPoint(x: f.reduce(0) { $0 + $1.x } / CGFloat(f.count), y: f.reduce(0) { $0 + $1.y } / CGFloat(f.count)) }

    static func paw(_ c: CGPoint, _ z: CGFloat, in x: CGContext) {
        for (p, q, u, v, r) in [(-0.72, -0.14, 0.2, 0.29, -0.42), (-0.27, -0.58, 0.21, 0.31, -0.1), (0.27, -0.58, 0.21, 0.31, 0.1), (0.72, -0.14, 0.2, 0.29, 0.42), (0, 0.36, 0.52, 0.42, 0)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
            Kit.oval(c.x + p * z, c.y + q * z, u * z, v * z, r, in: x)
        }
        x.fillPath()
    }
    static func die(_ c: CGPoint, _ z: CGFloat, in x: CGContext) {
        Kit.trace(hexagon(c, z), close: true, in: x)
        for k in [0.64, 0.44] as [CGFloat] { let p = hexagon(c, z * k); Kit.trace([p[0], p[2], p[4]], close: true, in: x) }
        x.fillPath(using: .evenOdd)
    }
    /// 满页的小图标，爪印和骰子隔着来；keep 说这一处画不画。
    static func marks(_ page: CGSize, keep: (CGPoint) -> Bool, draw: (Bool, CGPoint, CGFloat) -> Void) {
        let w = page.width, z = w * 0.0165
        for j in -6..<6 {
            for i in 0..<7 {
                let p = CGPoint(x: w * (0.05 + CGFloat(i) * 0.15), y: (CGFloat(j) + 0.5) * w * 0.1)
                if abs(p.y) <= page.height - z * 1.6, keep(p) { draw((i + j) & 1 != 0, p, z) }
            }
        }
    }

    // MARK: 机读码

    /// 自己画的单线字，4 × 6 的格子。
    private static let glyphs: [Character: String] = [
        "0": "M1 0H3Q4 0 4 1V5Q4 6 3 6H1Q0 6 0 5V1Q0 0 1 0Z", "1": "M.6 1.2L2.2 0V6M.4 6H4", "2": "M0 1Q0 0 1 0H3Q4 0 4 1V2Q4 3 3 3.2L1 3.8Q0 4.2 0 5V6H4",
        "3": "M0 0H4L1.8 2.4Q4 2.4 4 4.2Q4 6 2 6H1Q0 6 0 5", "4": "M3 6V0L0 4.2H4", "5": "M4 0H.5V2.6H2.6Q4 2.6 4 4.3Q4 6 2.6 6H1Q0 6 0 5",
        "6": "M3.4 0Q0 1.2 0 4.2Q0 6 2 6Q4 6 4 4.3Q4 2.7 2.2 2.7Q.6 2.7 .1 3.9", "7": "M0 0H4V1L1.6 6",
        "8": "M2 0Q3.6 0 3.6 1.4Q3.6 2.8 2 2.8Q.4 2.8 .4 1.4Q.4 0 2 0ZM2 2.8Q4 2.8 4 4.4Q4 6 2 6Q0 6 0 4.4Q0 2.8 2 2.8Z",
        "9": "M.6 6Q4 4.8 4 1.8Q4 0 2 0Q0 0 0 1.7Q0 3.3 1.8 3.3Q3.4 3.3 3.9 2.1", "<": "M3.6 .8L.6 3L3.6 5.2", "C": "M4 1Q4 0 3 0H1Q0 0 0 1V5Q0 6 1 6H3Q4 6 4 5",
        "D": "M0 0H2.4Q4 0 4 1.8V4.2Q4 6 2.4 6H0Z", "E": "M4 0H0V6H4M0 3H3", "H": "M0 0V6M4 0V6M0 3H4", "I": "M.6 0H3.4M2 0V6M.6 6H3.4",
        "M": "M0 6V0L2 2.8L4 0V6", "N": "M0 6V0L4 6V0", "P": "M0 6V0H2.8Q4 0 4 1.7Q4 3.4 2.8 3.4H0", "S": "M4 .9Q4 0 3 0H1Q0 0 0 1.4Q0 2.6 1 2.8L3 3.2Q4 3.4 4 4.6Q4 6 3 6H1Q0 6 0 5.1", "T": "M0 0H4M2 0V6",
    ]
    /// 固定 40 格：超了从前面的填充里减，点数一个都不少。
    static func code(date: String, stops: Int, metres: Int, dice: [Int]) -> String {
        func two(_ v: Int) -> String { String(format: "%02d", v) }
        let parts = ["P<CHEIN", date.filter(\.isNumber), two(stops) + "ST", String(format: "%04d", metres) + "M", dice.map { "D" + two($0) }.joined()]
        let over = max(0, parts.joined().count + 8 - 40)
        let text = parts.enumerated().map { $1 + ($0 < 4 ? ($0 < over ? "<" : "<<") : "") }.joined()
        return text + String(repeating: "<", count: max(0, 40 - text.count))
    }
    static func write(code text: String, page: CGSize, color: CGColor, in x: CGContext) {
        let w = page.width, k = w * 0.022 / 6, from = w * left, step = (w * (1 - left * 2) - 4 * k) / CGFloat(max(1, text.count - 1)), top = page.height * 0.895 - w * 0.011
        for (i, letter) in text.enumerated() {
            let words = (glyphs[letter] ?? "").reduce(into: "") { $0 += $1.isLetter ? " \($1) " : String($1) }.split(separator: " ")
            var at = 0, pen = CGPoint.zero
            func next() -> CGFloat { at += 1; return at <= words.count ? CGFloat(Double(words[at - 1]) ?? 0) : 0 }
            func put(_ p: CGPoint) -> CGPoint { CGPoint(x: from + CGFloat(i) * step + p.x * k, y: top + p.y * k) }
            while at < words.count {
                let order = words[at]; at += 1
                switch order {
                case "M": pen = CGPoint(x: next(), y: next()); x.move(to: put(pen))
                case "L": pen = CGPoint(x: next(), y: next()); x.addLine(to: put(pen))
                case "H": pen.x = next(); x.addLine(to: put(pen))
                case "V": pen.y = next(); x.addLine(to: put(pen))
                case "Q": let bend = CGPoint(x: next(), y: next()); pen = CGPoint(x: next(), y: next()); x.addQuadCurve(to: put(pen), control: put(bend))
                default: x.closePath()
                }
            }
        }
        x.setLineCap(.round); x.setLineJoin(.round); x.setLineWidth(w * 0.0024); x.setStrokeColor(color); x.strokePath()
    }

    // MARK: 圆印

    /// 走过一站盖的那一枚：两圈、一条反白的日期、站名、路线名、爪印，再按盖的力气缺墨。side 是边长（点）。
    static func stamp(stop: String, date: String, route: String, ink: CGColor, seed: UInt32, side: CGFloat, scale: CGFloat) -> CGImage {
        var tilt = SRGroundDice(seed &+ 11), r = SRGroundDice(seed &* 7 &+ 3)
        _ = tilt.roll()
        let turn = (6.2 + tilt.roll() * 2.8) * .pi / 180, big = side * 0.48
        let plate = Kit.picture(CGSize(width: side, height: side), scale, touch: { wear($0, $1, $2, &r) }) { x in
            x.translateBy(x: side / 2, y: side / 2); x.setFillColor(ink); x.setStrokeColor(ink)
            for (q, w) in [(0.974, 0.052), (0.88, 0.0178)] as [(CGFloat, CGFloat)] { x.setLineWidth(w * big); x.strokeEllipse(in: CGRect(x: -q * big, y: -q * big, width: q * big * 2, height: q * big * 2)) }
            x.rotate(by: turn)
            x.addPath(CGPath(roundedRect: CGRect(x: -0.785 * big, y: -0.188 * big, width: 1.57 * big, height: 0.376 * big), cornerWidth: 0.046 * big, cornerHeight: 0.046 * big, transform: nil)); x.fillPath()
            x.setBlendMode(.destinationOut)
            Kit.block(day(date), 0.345 * big, Kit.bold, Kit.rgb(0, 0, 0), x: 0, middle: 0, width: 1.3 * big, height: 0.42 * big, least: 0.1 * big, align: 0.5, gap: 0.012, in: x)
            x.setBlendMode(.normal)
            Kit.block(stop, 0.222 * big, Kit.bold, ink, x: 0, middle: -0.375 * big, width: 1.16 * big, height: 0.32 * big, least: 0.13 * big, align: 0.5, gap: 0.02, in: x)
            Kit.block(route, 0.160 * big, Kit.bold, ink, x: 0, middle: 0.325 * big, width: 1.2 * big, height: 0.24 * big, least: 0.1 * big, align: 0.5, gap: 0.04, in: x)
            paw(CGPoint(x: 0, y: 0.57 * big), 0.072 * big, in: x)
        }
        // 白点：九处成片，其余散着；小字那两行不放大点，笔画不断。
        return Kit.picture(CGSize(width: side, height: side), scale) { x in
            Kit.put(plate, CGRect(x: 0, y: 0, width: side, height: side), in: x)
            x.translateBy(x: side / 2, y: side / 2); x.setBlendMode(.destinationOut)
            let nest = (0..<9).map { _ -> (x: Double, y: Double, r: Double) in let t = r.roll() * 2 * .pi, q = r.roll().squareRoot() * big; return (cos(t) * q, sin(t) * q, (0.12 + r.roll() * 0.2) * big) }
            for i in 0..<620 {
                var p = CGPoint.zero
                if i % 5 < 3 { let n = nest[i % 9], t = r.roll() * 2 * .pi, q = (r.roll() + r.roll() - 1) * n.r; p = CGPoint(x: n.x + cos(t) * q, y: n.y + sin(t) * q) }
                else { let t = r.roll() * 2 * .pi, q = r.roll().squareRoot() * big * 1.01; p = CGPoint(x: cos(t) * q, y: sin(t) * q) }
                let z = r.roll() * (abs(p.y) > 0.2 * big && abs(p.y) < 0.52 * big ? 0.72 : 1), size = big * (0.0018 + pow(z, 9) * 0.011 + z * 0.0014)
                x.setFillColor(Kit.rgb(0, 0, 0, 0.7 + r.roll() * 0.3))
                let from = r.roll() * 2 * .pi
                Kit.trace((0..<9).map { let t = from + Double($0) / 9 * 2 * .pi, q = size * (0.86 + r.roll() * 0.28); return CGPoint(x: p.x + cos(t) * q, y: p.y + sin(t) * q) }, close: true, in: x)
                x.fillPath()
            }
        }
    }
    /// 「12月23日」。认不出年月日就照原样写。
    static func day(_ date: String) -> String {
        let p = date.split { !$0.isNumber }.compactMap { Int($0) }
        return p.count > 2 ? "\(p[1])月\(p[2])日" : date
    }
    /// 墨往纸里洇一点，边就不齐；朝一个方向靠边的那段没压实，断断续续。
    private static func wear(_ data: UnsafeMutablePointer<UInt8>, _ w: Int, _ h: Int, _ r: inout SRGroundDice) {
        let big = Double(min(w, h)) * 0.48, q = max(1, Int((big * 0.006).rounded())), n = w * h, noise = SRPassportSurvivalField(&r, 64)
        var a = (0..<n).map { Float(data[$0 * 4 + 3]) / 255 }
        for step in [1, w] {
            let b = a
            for i in 0..<n { var v: Float = 0; for k in -q...q { let at = i + k * step; if at >= 0, at < n { v += b[at] } }; a[i] = v / Float(2 * q + 1) }
        }
        let f = 0.35 + r.roll() * 0.55, fx = cos(f), fy = sin(f), edge = 0.62 / Double(2 * q + 1)
        func smooth(_ a: Double, _ b: Double, _ v: Double) -> Double { Double(Kit.step(Float(a), Float(b), Float(v))) }
        for i in 0..<n {
            let old = data[i * 4 + 3]; var v = Double(a[i])
            if v < 0.02 { v = 0 } else {
                let u = (Double(i % w) - Double(w) / 2) / big, g = (Double(i / w) - Double(h) / 2) / big
                let e = noise.value(u * 46 + 90, g * 46 + 90), s = noise.value(u * 110 + 200, g * 110 + 200), wide = noise.value(u * 7 + 40, g * 7 + 40)
                v = smooth(0.5 - edge, 0.5 + edge, v + (e - 0.5) * 0.13 + (s - 0.5) * 0.10)
                let dry = smooth(0.42, 1.02, u * fx + g * fy + (wide - 0.5) * 0.5)
                v *= 1 - dry * (0.34 + 0.62 * smooth(0.42, 0.72, s * 0.55 + e * 0.45)) - (wide * 0.5 + e * 0.5) * 0.07
            }
            // 预乘过的颜色跟着不透明度一起变；洇出去的那一圈原来没有颜色，不补。
            let k = old > 0 ? max(0, min(1, v * 255 / Double(old))) : 0
            for c in 0..<4 { data[i * 4 + c] = UInt8(Double(data[i * 4 + c]) * k) }
        }
    }
}

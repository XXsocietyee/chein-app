#if canImport(UIKit)
import CoreGraphics
import Foundation

/// 楼的料：一张 2048 的图，十六格，全是程序画的，照网页 in-cyber.js 的 paintMat。每格 480，四边各多画 16 接着自己，缩小时不串色。
/// 坐标和网页画布一样，左上角是原点。
final class SREntranceCyberPaint {
    typealias C = SIMD3<Double>
    static let side = 2048
    private static let S = 480.0
    let atlas: CGContext
    private var g: CGContext, random = SREntranceCyberRandom(771)

    init?() {
        guard let atlas = Self.canvas(Self.side), let one = Self.canvas(480) else { return nil }
        self.atlas = atlas; g = one
        guard let noise = grain() else { return nil }
        for i in 0..<16 {
            guard let c = Self.canvas(480) else { return nil }
            g = c
            draw(i)
            let isTiled = i < 9
            if isTiled { g.setBlendMode(.overlay); Self.put(noise, in: g, 0, 0) }
            guard let image = g.makeImage() else { return nil }
            let x = Double(i % 4) * 512, y = Double(i / 4) * 512
            atlas.saveGState()
            atlas.clip(to: CGRect(x: x, y: y, width: 512, height: 512))
            for a in isTiled ? [-480.0, 0, 480] : [0] { for b in isTiled ? [-480.0, 0, 480] : [0] { Self.put(image, in: atlas, x + 16 + a, y + 16 + b) } }
            atlas.restoreGState()
        }
    }

    private static func canvas(_ n: Int) -> CGContext? {
        guard let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        c.translateBy(x: 0, y: CGFloat(n)); c.scaleBy(x: 1, y: -1)
        return c
    }
    private static func put(_ image: CGImage, in g: CGContext, _ x: Double, _ y: Double) {
        g.saveGState()
        g.translateBy(x: x, y: y + S); g.scaleBy(x: 1, y: -1)
        g.draw(image, in: CGRect(x: 0, y: 0, width: S, height: S))
        g.restoreGState()
    }
    private func grain() -> CGImage? {
        for y in 0..<480 { for x in 0..<480 { let v = random.next() * 255; fill(C(v, v, v), 1, 0.133); rect(Double(x), Double(y), 1, 1) } }
        return g.makeImage()
    }

    // MARK: 画笔

    private func r(_ a: Double, _ b: Double) -> Double { random.next(a, b) }
    private func fill(_ c: C, _ k: Double = 1, _ a: Double = 1) { g.setFillColor(red: min(1, c.x * k / 255), green: min(1, c.y * k / 255), blue: min(1, c.z * k / 255), alpha: a) }
    private func pen(_ c: C, _ width: Double, _ a: Double = 1) { g.setStrokeColor(red: c.x / 255, green: c.y / 255, blue: c.z / 255, alpha: a); g.setLineWidth(width) }
    private func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { g.fill(CGRect(x: x, y: y, width: w, height: h)) }
    private func disc(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) { g.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)) }
    private func ring(_ x: Double, _ y: Double, _ q: Double) { g.strokeEllipse(in: CGRect(x: x - q, y: y - q, width: q * 2, height: q * 2)) }
    private func poly(_ p: [(Double, Double)]) { g.beginPath(); g.addLines(between: p.map { CGPoint(x: $0.0, y: $0.1) }); g.closePath(); g.fillPath() }
    private func line(_ p: [(Double, Double)]) { g.beginPath(); g.addLines(between: p.map { CGPoint(x: $0.0, y: $0.1) }); g.strokePath() }
    /// 下半个圆：碗、挂着的盘子。
    private func bowl(_ x: Double, _ y: Double, _ q: Double) {
        g.saveGState(); g.clip(to: CGRect(x: x - q, y: y, width: q * 2, height: q)); disc(x, y, q, q); g.restoreGState()
    }
    private func shade(_ stops: [(Double, C, Double)]) -> CGGradient? {
        let parts: [CGFloat] = stops.flatMap { [CGFloat(min(1, $0.1.x / 255)), CGFloat(min(1, $0.1.y / 255)), CGFloat(min(1, $0.1.z / 255)), CGFloat($0.2)] }
        return CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(), colorComponents: parts, locations: stops.map { CGFloat($0.0) }, count: stops.count)
    }
    private func radial(_ x: Double, _ y: Double, _ r0: Double, _ r1: Double, _ stops: [(Double, C, Double)]) {
        guard let s = shade(stops) else { return }
        let c = CGPoint(x: x, y: y)
        g.drawRadialGradient(s, startCenter: c, startRadius: r0, endCenter: c, endRadius: r1, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    private func linear(_ box: CGRect, isAcross: Bool, _ stops: [(Double, C, Double)]) {
        guard let s = shade(stops) else { return }
        g.saveGState(); g.clip(to: box)
        g.drawLinearGradient(s, start: box.origin, end: isAcross ? CGPoint(x: box.maxX, y: box.minY) : CGPoint(x: box.minX, y: box.maxY), options: [])
        g.restoreGState()
    }
    /// 出了边的从对面接回来。
    private func wrap(_ x: Double, _ y: Double, _ q: Double, _ body: () -> Void) {
        for a in [-480.0, 0, 480] { for b in [-480.0, 0, 480] where x + a > -q && x + a < 480 + q && y + b > -q && y + b < 480 + q {
            g.saveGState(); g.translateBy(x: x + a, y: y + b); body(); g.restoreGState()
        } }
    }
    private func blot(_ n: Int, _ a: Double, _ b: Double, _ c: C, _ alpha: Double, _ tall: Double = 1) {
        for _ in 0..<n {
            let q = r(a, b), l = r(0.4, 1) * alpha, x = r(0, 480), y = r(0, 480)
            wrap(x, y, q * max(1, tall)) { g.scaleBy(x: 1, y: tall); g.clip(to: CGRect(x: -q, y: -q, width: 2 * q, height: 2 * q)); radial(0, 0, 0, q, [(0, c, l), (1, c, 0)]) }
        }
    }
    private func crack(_ n: Int, _ c: C) {
        for _ in 0..<n {
            var p = [(0.0, 0.0)], a = r(0, 6.3)
            for _ in 0..<12 { a += r(-0.6, 0.6); let q = p[p.count - 1], u = r(4, 13), v = r(4, 13); p.append((q.0 + cos(a) * u, q.1 + sin(a) * v)) }
            let x = r(0, 480), y = r(0, 480), w = r(0.7, 1.7)
            wrap(x, y, 150) { pen(c, w, 0.8); line(p) }
        }
    }
    private func pick(_ all: [C]) -> C { all[min(all.count - 1, Int(r(0, Double(all.count))))] }
    /// 四小格里的一格，自己的坐标。
    private func quarter(_ i: Int, _ body: () -> Void) {
        g.saveGState(); g.clip(to: CGRect(x: Double(i % 2) * 240, y: Double(i / 2) * 240, width: 240, height: 240)); g.translateBy(x: CGFloat(i % 2) * 240, y: CGFloat(i / 2) * 240); body(); g.restoreGState()
    }
    private func half(_ i: Int, _ body: () -> Void) {
        g.saveGState(); g.clip(to: CGRect(x: 0, y: Double(i) * 240, width: 480, height: 240)); g.translateBy(x: 0, y: CGFloat(i) * 240); body(); g.restoreGState()
    }
    private func room(_ a: C, _ b: C, _ x: Double, _ y: Double) { radial(x, y, 6, 210, [(0, a, 1), (1, b, 1)]) }
    private func back(_ a: C, _ b: C) { linear(CGRect(x: 0, y: 0, width: 480, height: 240), isAcross: false, [(0, a, 1), (1, b, 1)]) }
    private func man(_ x: Double, _ y: Double, _ k: Double, _ c: C, _ a: Double = 1) {
        fill(c, 1, a); disc(x, y, 17 * k, 17 * k)
        g.beginPath(); g.move(to: CGPoint(x: x - 34 * k, y: y + 130 * k))
        g.addQuadCurve(to: CGPoint(x: x, y: y + 20 * k), control: CGPoint(x: x - 36 * k, y: y + 22 * k))
        g.addQuadCurve(to: CGPoint(x: x + 34 * k, y: y + 130 * k), control: CGPoint(x: x + 36 * k, y: y + 22 * k))
        g.fillPath()
    }

    // MARK: 十六格

    private func draw(_ i: Int) {
        switch i {
        case 0: bricks(C(146, 74, 54), C(104, 94, 84))
        case 1: bricks(C(98, 106, 112), C(136, 134, 126))
        case 2: wash()
        case 3: tile()
        case 4:
            fill(C(164, 158, 142)); rect(0, 0, 480, 480)
            blot(26, 30, 120, C(96, 92, 80), 0.32); blot(16, 16, 60, C(200, 196, 182), 0.35); blot(12, 10, 34, C(48, 46, 40), 0.38, 5); crack(8, C(54, 50, 44))
        case 5: blocks()
        case 6:
            for y in 0..<24 { linear(CGRect(x: 0, y: y * 20, width: 480, height: 20), isAcross: false, [(0, C(74, 80, 84), 1), (0.3, C(178, 186, 188), 1), (0.75, C(122, 130, 132), 1), (1, C(32, 34, 36), 1)]) }
            blot(12, 10, 40, C(104, 62, 34), 0.5, 2.4); blot(8, 26, 70, C(30, 32, 34), 0.35)
        case 7: planks()
        case 8: roof()
        case 9: rooms()
        case 10: half(0, noodleShop); half(1, corner)
        case 11: half(0, clothes); half(1, pharmacy)
        case 12: lace()
        case 13: spots()
        case 14: parts()
        default: neon()
        }
    }
    private func bricks(_ base: C, _ mortar: C) {
        fill(mortar); rect(0, 0, 480, 480); blot(30, 20, 70, C(0, 0, 0), 0.3)
        let bh = 480.0 / 28, bw = 60.0, h = bh - 2.8, w = bw - 3.2
        for y in 0..<28 { for x in 0..<8 {
            let k = r(0.70, 1.18) * (random.next() < 0.09 ? 0.5 : 1), d = r(-9, 9), c = C(base.x + d, base.y + d * 0.3, base.z - d * 0.3)
            let x0 = (Double(x) + Double(y % 2) / 2) * bw + 1.6, y0 = Double(y) * bh + 1.4
            for a in [0.0, -480] {
                fill(c, k); rect(x0 + a, y0, w, h); fill(c, k * 1.35); rect(x0 + a, y0, w, 1.5); fill(c, k * 0.5); rect(x0 + a, y0 + h - 1.8, w, 1.8)
                if random.next() < 0.3, a == 0 { fill(c, k * 0.7); rect(x0 + r(0, w * 0.7), y0 + 2, r(3, 12), r(2, 7)) }
            }
        } }
        blot(12, 30, 90, C(18, 16, 16), 0.32, 2); blot(7, 12, 34, C(190, 180, 165), 0.22)
    }
    private func wash() {
        let line = C(50, 46, 42)
        fill(C(164, 154, 134)); rect(0, 0, 480, 480)
        for _ in 0..<9000 { fill(random.next() < 0.5 ? C(206, 198, 180) : C(92, 86, 78), r(0.8, 1.1), 0.75); rect(r(0, 480), r(0, 480), r(1, 3), r(1, 3)) }
        blot(14, 30, 110, C(44, 40, 36), 0.28, 2.2)
        for y in [0.0, 120, 240, 360] { fill(line); rect(0, y, 480, 4); fill(C(220, 212, 196)); rect(0, y + 4, 480, 1.5) }
        fill(line)
        for (x, y) in [(0.0, 0.0), (240, 120), (0, 240), (240, 360)] { rect(x, y, 4, 120) }
    }
    private func tile() {
        let gone = C(74, 68, 62)
        fill(C(112, 114, 110)); rect(0, 0, 480, 480)
        for j in 0..<40 { for i in 0..<20 {
            let q = random.next(), x = Double(i) * 24, y = Double(j) * 12
            if q < 0.012 { fill(gone); rect(x, y, 24, 12); continue }
            let k = r(0.86, 1.05)
            fill(q < 0.05 ? C(150, 146, 128) : C(190, 196, 190), k); rect(x + 1.2, y + 1.2, 21.6, 9.6)
            fill(C(232, 238, 234), k); rect(x + 1.2, y + 1.2, 21.6, 1.8)
        } }
        fill(gone); rect(168, 252, 72, 36); rect(192, 288, 48, 12)
        blot(13, 14, 46, C(70, 60, 44), 0.42, 4)
    }
    private func blocks() {
        fill(C(122, 120, 114)); rect(0, 0, 480, 480)
        for y in 0..<10 { for x in 0..<5 { for a in [0.0, -480] { fill(C(138, 135, 128), r(0.8, 1.12)); rect((Double(x) + Double(y % 2) / 2) * 96 + 3 + a, Double(y) * 48 + 3, 90, 42) } } }
        blot(12, 24, 80, C(70, 68, 64), 0.4)
        for _ in 0..<26 { fill(C(168, 164, 154), 1, 0.7); rect(r(0, 480), r(0, 10).rounded(.down) * 48 - 2, r(14, 60), r(4, 9)) }
        blot(3, 40, 70, C(176, 170, 158), 0.8)
    }
    private func planks() {
        for i in 0..<12 {
            let k = r(0.7, 1.1), x = Double(i) * 40
            fill(C(128, 80, 52), k); rect(x, 0, 40, 480)
            for _ in 0..<12 { fill(C(70, 42, 28), k, 0.5); rect(x + r(3, 36), 0, r(0.6, 1.8), 480) }
            fill(C(26, 17, 12)); rect(x, 0, 4, 480); fill(C(176, 122, 84), k); rect(x + 4, 0, 1.6, 480)
        }
        blot(16, 16, 70, C(30, 22, 18), 0.4, 3); blot(8, 8, 24, C(176, 154, 130), 0.3, 4)
    }
    private func roof() {
        fill(C(22, 25, 29)); rect(0, 0, 480, 480)
        for x in 0..<12 { for y in 0..<16 {
            let k = r(0.7, 1.2)
            linear(CGRect(x: Double(x) * 40 + 3, y: Double(y) * 30, width: 34, height: 26), isAcross: true, [(0, C(36, 40, 46) * k, 1), (0.4, C(108, 116, 124) * k, 1), (1, C(28, 31, 36) * k, 1)])
        } }
        blot(9, 14, 50, C(60, 74, 48), 0.5)
    }
    /// 屋里四间，灯的颜色由那扇窗自己给。
    private func rooms() {
        quarter(0) {
            room(C(250, 238, 214), C(150, 130, 104), 130, 90)
            for x in stride(from: 0.0, to: 240, by: 15) { fill(C(90, 66, 46), 1, r(0.10, 0.40)); rect(x + r(-2, 2), 0, r(4, 8), 240) }
            fill(C(60, 42, 30), 1, 0.8); rect(0, 0, 240, 9); man(164, 128, 1, C(72, 50, 36), 0.35)
        }
        quarter(1) {
            room(C(246, 236, 214), C(120, 104, 84), 70, 40)
            for y in [92.0, 150, 208] {
                fill(C(54, 38, 28)); rect(104, y, 130, 6)
                var x = 108.0
                while x < 226 { let w = r(6, 15), q = r(20, 44); fill(pick([C(140, 70, 50), C(70, 96, 104), C(170, 146, 96), C(84, 92, 66)]), r(0.6, 1)); rect(x, y - q, w, q); x += w + r(0, 5) }
            }
            fill(C(40, 58, 36))
            for _ in 0..<16 { g.saveGState(); g.translateBy(x: 48 + r(-30, 30), y: 178 + r(-42, 14)); g.rotate(by: r(-1.2, 1.2)); disc(0, 0, 7, 19); g.restoreGState() }
            fill(C(112, 62, 42)); rect(28, 198, 42, 42)
        }
        quarter(2) {
            room(C(255, 246, 226), C(96, 80, 66), 120, 96)
            fill(C(34, 26, 22)); rect(118, 0, 3, 62); poly([(84, 88), (156, 88), (134, 60), (106, 60)])
            fill(C(255, 255, 255)); disc(120, 92, 12, 12)
            fill(C(70, 52, 42)); rect(18, 74, 44, 58); fill(C(170, 160, 140)); rect(23, 79, 34, 48); fill(C(44, 32, 26)); rect(30, 204, 180, 36)
            man(176, 148, 0.85, C(46, 34, 30))
        }
        quarter(3) {
            room(C(236, 246, 240), C(104, 122, 118), 120, 20)
            pen(C(130, 146, 142), 1, 0.6)
            for x in stride(from: 0, to: 240, by: 20) { g.stroke(CGRect(x: x, y: 110, width: 20, height: 60)) }
            fill(C(38, 42, 42)); rect(0, 60, 240, 5)
            var x = 16.0
            while x < 220 { rect(x + 6, 65, 2, 14); let q = r(8, 14); disc(x + 7, 90, q, q); x += r(26, 40) }
            rect(0, 186, 240, 54); man(92, 122, 0.95, C(54, 62, 62))
        }
    }
    private func noodleShop() {
        back(C(232, 206, 166), C(104, 74, 50)); fill(C(88, 52, 34))
        for x in stride(from: 0.0, to: 480, by: 60) { rect(x, 0, 5, 160) }
        rect(0, 58, 480, 6)
        for x in stride(from: 20.0, to: 460, by: 27) { fill(random.next() < 0.5 ? C(236, 230, 214) : C(84, 110, 122)); bowl(x, 46, 11) }
        for x in [90.0, 240, 390] { fill(C(40, 26, 20)); rect(x - 1, 0, 2, 70); fill(C(255, 255, 255)); disc(x, 84, 19, 15) }
        man(150, 98, 1.05, C(60, 38, 28)); man(330, 104, 1, C(78, 48, 34))
        fill(C(70, 40, 26)); rect(0, 172, 480, 68); fill(C(176, 116, 70)); rect(0, 168, 480, 7); fill(C(228, 222, 206))
        for x in [60.0, 210, 262, 410] { bowl(x, 156, 14) }
    }
    private func corner() {
        back(C(240, 244, 232), C(132, 134, 122))
        let frame = C(84, 88, 84), goods = [C(196, 74, 56), C(226, 180, 74), C(74, 128, 116), C(210, 208, 194), C(64, 86, 124), C(128, 154, 74)]
        for y in [52.0, 100, 148, 198] {
            var x = 6.0
            while x < 472 { let w = r(9, 22), q = r(20, 40); fill(pick(goods), r(0.7, 1.05)); rect(x, y - q, w, q); x += w + r(1, 4) }
            fill(frame); rect(0, y, 480, 5)
        }
        fill(frame)
        for x in [0.0, 158, 318, 474] { rect(x, 0, 6, 240) }
        man(236, 108, 1.05, C(50, 52, 54)); fill(C(92, 80, 66)); rect(140, 196, 200, 44)
    }
    private func clothes() {
        back(C(238, 214, 188), C(116, 92, 76)); fill(C(54, 42, 36)); rect(20, 50, 440, 4)
        var x = 34.0
        while x < 440 {
            fill(pick([C(136, 52, 52), C(58, 80, 98), C(196, 176, 140), C(70, 84, 64), C(48, 42, 48)]), r(0.8, 1.1))
            poly([(x, 58), (x + 22, 58), (x + 27, r(130, 180)), (x - 5, r(130, 180))]); x += r(24, 36)
        }
        fill(C(74, 52, 40)); rect(150, 186, 180, 54); man(372, 106, 1.05, C(58, 42, 38))
    }
    private func pharmacy() {
        back(C(226, 240, 244), C(128, 146, 152))
        for y in stride(from: 30.0, to: 170, by: 28) { for x in stride(from: 14.0, to: 460, by: 38) { fill(C(176, 192, 194), r(0.75, 1.05)); rect(x, y, 34, 24); fill(C(64, 78, 82)); rect(x + 14, y + 10, 6, 4) } }
        fill(C(214, 226, 226)); rect(0, 182, 480, 58); fill(C(88, 108, 112)); rect(0, 178, 480, 6)
        man(120, 104, 1, C(236, 240, 240)); man(120, 104, 0.55, C(90, 84, 80))
    }
    /// 镂空的：栏杆、防盗窗、脚手架的网、晾的衣服。
    private func lace() {
        quarter(0) {
            let c = C(88, 94, 96)
            fill(c); rect(0, 6, 240, 12); rect(0, 214, 240, 10)
            for x in stride(from: 6.0, to: 240, by: 24) { rect(x, 10, 6, 210) }
            pen(c, 5)
            for x in stride(from: 21.0, to: 240, by: 48) { ring(x, 96, 15) }
        }
        quarter(1) {
            fill(C(150, 156, 156))
            for x in stride(from: 4.0, to: 240, by: 25) { rect(x, 0, 5, 240) }
            for y in [2.0, 78, 156, 232] { rect(0, y, 240, 6) }
        }
        quarter(2) {
            fill(C(58, 122, 96), 1, 0.60); rect(0, 0, 240, 240); fill(C(32, 78, 62), 1, 0.6)
            for i in stride(from: 0.0, to: 240, by: 6) { rect(i, 0, 2, 240); rect(0, i, 240, 2) }
            for _ in 0..<6 { fill(C(26, 60, 50), 1, 0.45); rect(r(0, 220), 0, r(5, 18), 240) }
            g.setBlendMode(.destinationOut); fill(C(0, 0, 0))
            poly([(150, 240), (172, 176), (196, 204), (226, 158), (240, 240)])
            g.translateBy(x: 60, y: 70); g.rotate(by: 0.4); disc(0, 0, 10, 24)
        }
        quarter(3) {
            fill(C(150, 140, 120)); rect(0, 8, 240, 5)
            func shirt(_ x: Double, _ c: C) {
                fill(c); poly([(x, 14), (x + 48, 14), (x + 66, 48), (x + 52, 56), (x + 46, 44), (x + 48, 130), (x + 2, 134), (x + 2, 44), (x - 6, 56), (x - 18, 48)])
                fill(C(0, 0, 0), 1, 0.22); rect(x + 12, 40, 5, 92); rect(x + 32, 40, 4, 90)
            }
            shirt(24, C(186, 194, 196)); fill(C(70, 86, 112)); rect(96, 14, 50, 60); rect(96, 70, 20, 118); rect(126, 70, 20, 112); shirt(174, C(160, 72, 58))
        }
    }
    /// 贴在墙上的：窗台下的水渍、补过的一块、爬上去的青苔、漏水的黑道子。
    private func spots() {
        quarter(0) { for _ in 0..<26 { let x = r(10, 226), q = r(60, 230), c = C(24, 22, 18); linear(CGRect(x: x, y: 0, width: r(2, 12), height: q), isAcross: false, [(0, c, r(0.3, 0.7)), (1, c, 0)]) } }
        quarter(1) {
            fill(C(150, 146, 136))
            poly((0..<24).map { i in let a = Double(i) * 0.2618, q = 1 / max(abs(cos(a)), abs(sin(a))); return (120 + cos(a) * q * r(84, 104), 120 + sin(a) * q * r(84, 104)) })
            pen(C(196, 190, 178), 3, 0.6)
            for _ in 0..<15 { g.beginPath(); g.addArc(center: CGPoint(x: r(40, 200), y: r(110, 260)), radius: 80, startAngle: -2.2, endAngle: -1, clockwise: false); g.strokePath() }
        }
        quarter(2) { for _ in 0..<260 { let u = random.next(), y = 240 - u * u * 220; fill(C(44, 62, 38), r(0.6, 1.2), 0.75); let x = r(8, 232), q = r(2, 9); disc(x, y, q, q) } }
        quarter(3) {
            fill(C(16, 16, 14), 1, 0.35)
            for _ in 0..<9 {
                let x = r(80, 150)
                g.beginPath(); g.move(to: CGPoint(x: x, y: 0)); g.addQuadCurve(to: CGPoint(x: x + r(-14, 14), y: 240), control: CGPoint(x: x + r(-20, 20), y: 120))
                g.addLine(to: CGPoint(x: x + r(10, 40), y: 240)); g.addLine(to: CGPoint(x: x + r(6, 22), y: 0)); g.fillPath()
            }
        }
    }
    /// 整件的：空调外机、石库门的黑漆门、钥匙灯箱。网页还有一格茶壶，没有一栋用到。
    private func parts() {
        quarter(0) {
            fill(C(172, 172, 164)); rect(0, 0, 240, 240); fill(C(50, 52, 52)); disc(98, 120, 88, 88); pen(C(150, 152, 148), 4)
            for q in stride(from: 14.0, to: 90, by: 14) { ring(98, 120, q) }
            for i in 0..<6 { let a = Double(i) * 1.05; line([(98, 120), (98 + cos(a) * 88, 120 + sin(a) * 88)]) }
            fill(C(104, 104, 98))
            for y in stride(from: 30.0, to: 210, by: 14) { rect(198, y, 32, 5) }
            fill(C(120, 74, 40), 1, 0.5); rect(0, 206, 240, 34)
        }
        quarter(1) {
            fill(C(46, 42, 42)); rect(0, 0, 240, 240)
            for x in [0.0, 122] {
                fill(C(66, 60, 58)); rect(x + 6, 6, 106, 228)
                for (y, q) in [(18.0, 62.0), (90, 134)] { fill(C(40, 36, 36)); rect(x + 18, y, 82, q); fill(C(84, 76, 72)); rect(x + 18, y + q, 82, 3) }
            }
            fill(C(8, 8, 8)); rect(117, 0, 6, 240); pen(C(196, 156, 86), 5); ring(98, 128, 11); ring(142, 128, 11)
        }
        quarter(3) {
            let a = C(226, 240, 236), ink = C(28, 74, 88)
            radial(120, 112, 10, 168, [(0, a, 1), (0.55, a * 0.78, 1), (1, C(44, 74, 82), 1)])
            fill(C(20, 24, 26)); rect(0, 0, 240, 11); rect(0, 229, 240, 11); rect(0, 0, 11, 240); rect(229, 0, 11, 240)
            pen(ink, 17); ring(120, 74, 34); fill(ink); rect(111, 106, 18, 104); rect(129, 160, 32, 15); rect(129, 188, 24, 15)
        }
    }
    /// 霓虹：碗、伞。红的一路是管子，绿的一路是光。网页还有一格鱼，没有一栋用到。
    private func neon() {
        func icon(_ i: Int, _ shape: () -> Void) {
            quarter(i) {
                g.setBlendMode(.plusLighter); g.setLineCap(.round); g.setLineJoin(.round)
                for (w, a) in [(46.0, 0.05), (34, 0.07), (24, 0.10), (16, 0.16), (11, 0.22)] { pen(C(0, 255, 0), w, a); shape() }
                pen(C(255, 0, 0), 5); shape()
            }
        }
        icon(0) {
            g.beginPath(); g.move(to: CGPoint(x: 44, y: 112)); g.addLine(to: CGPoint(x: 196, y: 112))
            g.addCurve(to: CGPoint(x: 120, y: 190), control1: CGPoint(x: 192, y: 168), control2: CGPoint(x: 160, y: 190))
            g.addCurve(to: CGPoint(x: 44, y: 112), control1: CGPoint(x: 80, y: 190), control2: CGPoint(x: 48, y: 168)); g.strokePath()
            line([(90, 200), (150, 200)]); line([(128, 100), (186, 42)]); line([(146, 100), (202, 54)])
            for x in [72.0, 98] { g.beginPath(); g.move(to: CGPoint(x: x, y: 96)); g.addCurve(to: CGPoint(x: x, y: 48), control1: CGPoint(x: x - 14, y: 80), control2: CGPoint(x: x + 14, y: 66)); g.strokePath() }
        }
        icon(1) {
            g.beginPath(); g.move(to: CGPoint(x: 36, y: 122)); g.addCurve(to: CGPoint(x: 204, y: 122), control1: CGPoint(x: 40, y: 40), control2: CGPoint(x: 200, y: 40))
            for x in [162.0, 120, 78, 36] { g.addQuadCurve(to: CGPoint(x: x, y: 122), control: CGPoint(x: x + 21, y: 104)) }
            g.strokePath(); line([(120, 122), (120, 186)])
            g.beginPath(); g.addArc(center: CGPoint(x: 106, y: 186), radius: 14, startAngle: 0, endAngle: .pi, clockwise: false); g.strokePath()
        }
    }
}
#endif

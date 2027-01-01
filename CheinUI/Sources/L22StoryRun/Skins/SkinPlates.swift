import CoreGraphics
import Foundation
import SRCore
import SRSkins

/// 背景里不动的几张底：云、星云、雾、纸。一次画好，之后只是搬位置。
struct SkinPlates: Sendable {
    /// 云两张远近各一；星云、雾、纸各一张。
    var images: [CGImage]
    /// 纸比屏幕四边各多出这些，手机倾斜时露不出边。
    static let margin = 10.0

    /// 尺寸是点。云、星云、雾本来就糊，一点一像素够了；纸要看得见纤维，画两倍。
    static func draw(_ skin: Skin, width: Double, height: Double) -> SkinPlates {
        var plates: [CGImage?] = []
        switch skin.look {
        case .stardust: plates = [nebula(skin, width, height)]
        case .paper: if let sheet = skin.sheet { plates = [paper(skin, sheet, width + margin * 2, height + margin * 2)] }
        case .survival:
            if let cloud = SkinScene.weather(skin)?.cloud { plates = [clouds(cloud, 1, 11, width, height), clouds(cloud, 0.8, 23, width, height)] }
            if SkinScene.weather(skin)?.hasHaze == true { plates = [haze(width, height)] }
        case .cyber: break
        }
        return SkinPlates(images: plates.compactMap { $0 })
    }

    /// 一团团软的亮斑，上亮下暗，底边化掉。宽是两屏，左右接得上，来回漂不露缝。
    private static func clouds(_ cloud: SkinScene.Cloud, _ part: Double, _ seed: Int, _ width: Double, _ height: Double) -> CGImage? {
        let w = width * 2, h = height * cloud.cover * part + 120
        return canvas(w, h) { c, dice in
            for _ in 0..<260 {
                let x = dice() * w, y = pow(dice(), 1.6) * (h - 80) + 10, r = 26 + dice() * 90 * (1 - y / h * 0.5)
                let color = mix(cloud.top, cloud.base, min(1, y / h * 1.25)), alpha = 0.16 + dice() * 0.14
                for shift in [-w, 0, w] where x + shift + r > 0 && x + shift - r < w { disc(c, x + shift, y, r, color, alpha, lift: r * 0.3) }
            }
            c.setBlendMode(.destinationOut)
            ramp(c, [(0, RGBA(0, 0)), (0.72, RGBA(0, 0)), (1, RGBA(0, 1))], from: .zero, to: CGPoint(x: 0, y: h))
        } seed: { seed }
    }

    private static func nebula(_ skin: Skin, _ width: Double, _ height: Double) -> CGImage? {
        let w = width * 1.4, h = height * 1.4, base = RGBA(skin.isLight ? 0x3C4250 : 0x96A0BE)
        return canvas(w, h) { c, dice in
            for i in 0..<40 {
                let x = w * (0.2 + dice() * 0.6 + sin(Double(i)) * 0.12), y = h * (0.15 + dice() * 0.7), r = w * (0.08 + dice() * 0.3)
                disc(c, x, y, r, i % 5 == 0 ? skin.accent : base, 0.02 + dice() * 0.03)
            }
        } seed: { 3 }
    }

    private static func haze(_ width: Double, _ height: Double) -> CGImage? {
        canvas(width * 2, height) { c, dice in
            for _ in 0..<180 {
                let x = dice() * width * 2, y = dice() * height, r = 60 + dice() * 160, dark = dice() < 0.5
                for shift in [-width * 2, 0, width * 2] { disc(c, x + shift, y, r, RGBA(dark ? 0x787C74 : 0xF0ECDE), dark ? 0.10 : 0.12) }
            }
        } seed: { 77 }
    }

    // MARK: 纸

    private static func paper(_ skin: Skin, _ sheet: Skin.Sheet, _ w: Double, _ h: Double) -> CGImage? {
        let area = w * h / (390 * 844), long = sheet.length.upperBound > 90
        return canvas(w, h, scale: 2) { c, dice in
            fill(c, skin.ground, CGRect(x: 0, y: 0, width: w, height: h))
            // 纸浆厚薄不匀：大中小三层，一层亮一层暗
            for (cell, part) in [(150.0, 1.0), (52, 0.6), (18, 0.35)] {
                blotch(c, w, h, cell, sheet.cloud * part, 255, dice)
                blotch(c, w, h, cell, sheet.cloud * part * (skin.isLight ? 0.8 : 1.2), 0, dice)
            }
            for _ in 0..<Int(Double(sheet.count) * area) {
                let x = dice() * w, y = dice() * h, l = sheet.length.lowerBound + pow(dice(), 1.6) * (sheet.length.upperBound - sheet.length.lowerBound)
                let turn = dice() * 2 * .pi, bend = turn + (dice() - 0.5) * (long ? 0.5 : 0.7)
                let alpha = sheet.alpha.lowerBound + dice() * (sheet.alpha.upperBound - sheet.alpha.lowerBound)
                c.setStrokeColor(cg(dice() < 0.55 ? sheet.fibre : sheet.fibreLight, alpha))
                c.setLineWidth(0.5 + dice() * 0.5)
                c.move(to: CGPoint(x: x, y: y))
                c.addQuadCurve(to: CGPoint(x: x + cos(turn) * l, y: y + sin(turn) * l), control: CGPoint(x: x + cos(bend) * l / 2, y: y + sin(bend) * l / 2))
                c.strokePath()
            }
            for _ in 0..<Int(Double(sheet.specks) * area) {
                let s = 0.4 + dice() * 0.9
                fill(c, RGBA(0x4E341A, 0.12 + dice() * 0.2), CGRect(x: dice() * w, y: dice() * h, width: s, height: s * (0.5 + dice())))
            }
            if sheet.isFoxed {
                for (edge, inner) in [(0, 34), (w, w - 34)] {
                    c.saveGState(); c.clip(to: CGRect(x: min(edge, inner), y: 0, width: 34, height: h))
                    ramp(c, [(0, RGBA(0x966830, 0.20)), (0.45, RGBA(0xA07238, 0.07)), (1, RGBA(0xA07238, 0))], from: CGPoint(x: edge, y: 0), to: CGPoint(x: inner, y: 0))
                    c.restoreGState()
                }
                for _ in 0..<Int(46 * area) {
                    let far = pow(dice(), 1.8) * 26, x = dice() < 0.5 ? far : w - far
                    disc(c, x, dice() * h, 1.2 + pow(dice(), 3) * 10, RGBA(0x925C28), 0.10 + dice() * 0.14)
                }
            }
            // 金箔：三到五个角的碎片，大的很少
            for _ in 0..<Int(Double(sheet.gold) * area) {
                let x = dice() * w, y = dice() * h, s = 0.5 + pow(dice(), 5) * 4.5, corners = 3 + Int(dice() * 3)
                c.setFillColor(CGColor(srgbRed: (206 + dice() * 30) / 255, green: (164 + dice() * 30) / 255, blue: (80 + dice() * 30) / 255, alpha: 0.35 + dice() * 0.45))
                for j in 0..<corners {
                    let a = Double(j) / Double(corners) * 2 * .pi + dice(), r = s * (0.4 + dice() * 0.8), p = CGPoint(x: x + cos(a) * r, y: y + sin(a) * r)
                    if j == 0 { c.move(to: p) } else { c.addLine(to: p) }
                }
                c.fillPath()
            }
            tooth(c, Int(w), Int(h), sheet.grain, dice)
            if sheet.isRuled {
                for (inset, line, alpha) in [(24.0, 1.3, 0.5), (28.0, 0.6, 0.38)] {
                    for x in [inset, w - inset] { fill(c, RGBA(0xB22E24, alpha), CGRect(x: x - line / 2, y: 0, width: line, height: h)) }
                }
            }
        } seed: { 11 }
    }

    /// 一小张随机的浓淡放大铺满，放大时自己就化开了。
    private static func blotch(_ c: CGContext, _ w: Double, _ h: Double, _ cell: Double, _ alpha: Double, _ gray: UInt8, _ dice: () -> Double) {
        let columns = max(2, Int((w / cell).rounded(.up))), rows = max(2, Int((h / cell).rounded(.up)))
        var pixels = [UInt8](repeating: 0, count: columns * rows * 4)
        for i in 0..<columns * rows {
            let a = UInt8(dice() * 255)
            // 颜色先乘过透明度
            pixels[i * 4] = gray == 0 ? 0 : a; pixels[i * 4 + 1] = pixels[i * 4]; pixels[i * 4 + 2] = pixels[i * 4]; pixels[i * 4 + 3] = a
        }
        guard let data = CGDataProvider(data: Data(pixels) as CFData),
              let small = CGImage(width: columns, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: columns * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return }
        c.saveGState()
        c.setAlpha(alpha); c.interpolationQuality = .high
        c.draw(small, in: CGRect(x: 0, y: 0, width: w, height: h))
        c.restoreGState()
    }

    /// 纸面的细齿：高低不平的一层，左上来光，压在画好的纸上。按点算高低，按像素上色。
    private static func tooth(_ c: CGContext, _ w: Int, _ h: Int, _ grain: Double, _ dice: () -> Double) {
        guard let base = c.data, w > 2, h > 2 else { return }
        var high = [Float](repeating: 0, count: w * h), shade = high
        for i in high.indices { high[i] = Float(dice()) }
        for y in 1..<h - 1 { for x in 1..<w - 1 {
            let i = y * w + x
            high[i] = (high[i] * 2 + high[i - 1] + high[i + 1] + high[i - w] + high[i + w]) / 6
        } }
        let g = Float(grain)
        for y in 1..<h - 1 { for x in 1..<w - 1 {
            let i = y * w + x
            shade[i] = (high[i - w - 1] - high[i + w + 1]) * g * 4 + (Float(dice()) - 0.5) * g
        } }
        let scale = c.width / w, row = c.bytesPerRow, pixels = base.assumingMemoryBound(to: UInt8.self), step = 1 / Float(scale)
        for py in 0..<min(c.height, (h - 1) * scale) {
            let v = Float(py) * step, y = Int(v), fy = v - Float(y)
            for px in 0..<min(c.width, (w - 1) * scale) {
                let u = Float(px) * step, x = Int(u), fx = u - Float(x), i = y * w + x
                let top = shade[i] + (shade[i + 1] - shade[i]) * fx, low = shade[i + w] + (shade[i + w + 1] - shade[i + w]) * fx
                let add = top + (low - top) * fy, at = py * row + px * 4
                for k in 0..<3 { pixels[at + k] = UInt8(max(0, min(255, Float(pixels[at + k]) + add + 0.5))) }
            }
        }
    }

    // MARK: 画法

    private static func canvas(_ w: Double, _ h: Double, scale: Double = 1, _ body: (CGContext, () -> Double) -> Void, seed: () -> Int) -> CGImage? {
        guard let c = CGContext(data: nil, width: Int(w * scale), height: Int(h * scale), bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // 换成左上角起，和屏幕一样
        c.translateBy(x: 0, y: h * scale); c.scaleBy(x: scale, y: -scale)
        var n = seed() &* 100_003
        body(c) { n += 1; return SkinScene.chance(n) }
        return c.makeImage()
    }

    private static func disc(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ color: RGBA, _ alpha: Double, lift: Double = 0) {
        guard let g = CGGradient(colorsSpace: nil, colors: [cg(color, alpha), cg(color, 0)] as CFArray, locations: [0, 1]) else { return }
        c.drawRadialGradient(g, startCenter: CGPoint(x: x, y: y - lift), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
    }

    private static func ramp(_ c: CGContext, _ stops: [(Double, RGBA)], from: CGPoint, to: CGPoint) {
        guard let g = CGGradient(colorsSpace: nil, colors: stops.map { cg($0.1, $0.1.a) } as CFArray, locations: stops.map { CGFloat($0.0) }) else { return }
        c.drawLinearGradient(g, start: from, end: to, options: [])
    }

    private static func fill(_ c: CGContext, _ color: RGBA, _ rect: CGRect) { c.setFillColor(cg(color, color.a)); c.fill(rect) }
    private static func cg(_ c: RGBA, _ alpha: Double) -> CGColor { CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: alpha) }
    private static func mix(_ a: RGBA, _ b: RGBA, _ t: Double) -> RGBA {
        var v = a
        v.r += (b.r - a.r) * t; v.g += (b.g - a.g) * t; v.b += (b.b - a.b) * t
        return v
    }
}

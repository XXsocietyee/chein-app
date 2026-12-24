import CoreGraphics
import SwiftUI

extension SRGroundRGB {
    func cg(_ alpha: Double = 1) -> CGColor { CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: alpha) }
    var color: Color { Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: 1) }
}

/// 照 paperTexture() 画一张纸：云、纤维、渣、霉斑、金箔、红格。坐标是 410 × 864，左上角是原点。
enum SRGroundPaper {
    static func draw(_ sheet: SRGroundSheet, _ texture: SRGroundTexture, in x: CGContext) {
        let w = SRGroundTexture.sheetWidth, h = SRGroundTexture.sheetHeight
        x.setFillColor(sheet.base.cg()); x.fill(CGRect(x: 0, y: 0, width: w, height: h))
        clouds(sheet, texture, in: x)
        x.setLineCap(.butt)
        for f in texture.fibres {
            x.setStrokeColor((f.pale ? sheet.pale : sheet.dark).cg(f.alpha)); x.setLineWidth(f.width)
            x.move(to: CGPoint(x: f.x, y: f.y)); x.addQuadCurve(to: CGPoint(x: f.endX, y: f.endY), control: CGPoint(x: f.midX, y: f.midY)); x.strokePath()
        }
        if sheet.aged { margins(in: x) }
        for f in texture.flecks {
            switch f.kind {
            case .bark:
                x.setFillColor(SRGroundRGB(78, 52, 26).cg(f.alpha)); x.fill(CGRect(x: f.x, y: f.y, width: f.radius * 2, height: f.radius * 1.6))
            case .fox:
                let c = SRGroundRGB(146, 92, 40)
                radial([c.cg(f.alpha), c.cg(0.05), c.cg(0)], [0, 0.55, 1], at: CGPoint(x: f.x, y: f.y), radius: f.radius, in: x)
            case .gold:
                x.setFillColor(SRGroundRGB(221, 179, 95).cg(f.alpha))
                for i in 0..<4 {
                    let a = f.turn + Double(i) * 1.57, r = f.radius * (i % 2 == 0 ? 1 : 0.6), p = CGPoint(x: f.x + cos(a) * r, y: f.y + sin(a) * r)
                    if i == 0 { x.move(to: p) } else { x.addLine(to: p) }
                }
                x.closePath(); x.fillPath()
            }
        }
        for (i, rule) in texture.rules.enumerated() {
            let outer = i == 0 || i == texture.rules.count - 1
            x.setStrokeColor(SRGroundRGB(178, 46, 36).cg(outer ? 0.5 : 0.38)); x.setLineWidth(outer ? 1.3 : 0.6)
            x.move(to: CGPoint(x: rule, y: 0)); x.addLine(to: CGPoint(x: rule, y: h)); x.strokePath()
        }
    }

    static func draw(_ strands: [SRGroundStrand], _ sheet: SRGroundSheet, isLight: Bool, in x: CGContext) {
        let side = SRGroundStrand.side, dark = isLight ? sheet.dark : SRGroundRGB(168, 146, 108), pale = isLight ? sheet.pale : SRGroundRGB(120, 102, 74)
        x.setLineCap(.round)
        for s in strands {
            x.setStrokeColor((s.isPale ? pale : dark).cg(s.alpha)); x.setLineWidth(s.width)
            for (dx, dy) in [(0.0, 0.0), (side, 0), (-side, 0), (0, side), (0, -side)] {
                func at(_ angle: Double, _ reach: Double) -> CGPoint { CGPoint(x: s.x + dx + cos(angle) * s.length * reach, y: s.y + dy + sin(angle) * s.length * reach) }
                x.move(to: at(0, 0)); x.addCurve(to: at(s.angle, 1), control1: at(s.angle + s.bend, 0.35), control2: at(s.angle - s.bend, 0.7)); x.strokePath()
            }
        }
    }

    /// 纸有厚有薄：三层粗格子放大糊开，浅一点、深一点。
    private static func clouds(_ sheet: SRGroundSheet, _ texture: SRGroundTexture, in x: CGContext) {
        let w = SRGroundTexture.sheetWidth, h = SRGroundTexture.sheetHeight
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
        for (layer, setting) in [(150.0, 1.0), (52, 0.6), (18, 0.35)].enumerated() where layer < texture.clouds.count {
            let columns = max(2, Int((w / setting.0).rounded(.up))), values = texture.clouds[layer], rows = values.count / columns
            guard rows > 0, let small = CGContext(data: nil, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: columns * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let data = small.data?.bindMemory(to: UInt8.self, capacity: small.bytesPerRow * rows) else { continue }
            for i in 0..<(columns * rows) {
                let at = (i / columns) * small.bytesPerRow + (i % columns) * 4, alpha = UInt8(min(1, abs(values[i]) * sheet.cloud * setting.1) * 255), tone = values[i] > 0 ? alpha : 0
                data[at] = tone; data[at + 1] = tone; data[at + 2] = tone; data[at + 3] = alpha
            }
            guard let image = small.makeImage() else { continue }
            x.interpolationQuality = .high
            x.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
    }

    /// 旧纸只有左右两边晒黄，中间写字的地方是干净的。
    private static func margins(in x: CGContext) {
        let w = SRGroundTexture.sheetWidth, h = SRGroundTexture.sheetHeight, c = SRGroundRGB(155, 109, 52)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ramp = CGGradient(colorsSpace: space, colors: [c.cg(0.20), c.cg(0.07), c.cg(0)] as CFArray, locations: [0, 0.45, 1]) else { return }
        for (edge, side) in [(0.0, 34.0), (w, -34.0)] {
            x.saveGState(); x.clip(to: CGRect(x: min(edge, edge + side), y: 0, width: 34, height: h))
            x.drawLinearGradient(ramp, start: CGPoint(x: edge, y: 0), end: CGPoint(x: edge + side, y: 0), options: [])
            x.restoreGState()
        }
    }

    private static func radial(_ colors: [CGColor], _ stops: [CGFloat], at p: CGPoint, radius: Double, in x: CGContext) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: stops) else { return }
        x.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: radius, options: [])
    }
}

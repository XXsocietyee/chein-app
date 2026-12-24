import CheinDesign
import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 字体、量字、大词的外形、噪声图。只算一次的都存着。
@MainActor
enum QZOrderFace {
    /// 句子：纸本用楷体，另外三套用系统字。
    static func text(_ look: Look, _ size: Double) -> CTFont {
        look == .paper ? CTFontCreateWithName("CYWenKai-Regular" as CFString, size, nil) : system(size)
    }
    /// 大词：纸本、末世用毛笔字（英文数字用 Palatino，和网页的字体单一样），城市最细的黑体，星尘最黑的宋体。包里没有这个字时 CoreText 自己换一个有的。
    private static func big(_ look: Look) -> CTFont {
        switch look {
        case .paper, .survival: return brush
        case .cyber: return CTFontCreateWithName("PingFangSC-Ultralight" as CFString, 100, nil)
        case .stardust:
            _ = Font.cheinSerif(12, relativeTo: .body) // 头一次用时登记包里的宋体
            return CTFontCreateWithName("NotoSerifSC-Black" as CFString, 100, nil)
        }
    }
    private static let brush: CTFont = {
        SkinFont.prepare()
        let rest = ["MaShanZheng-Regular", "CYWenKai-Regular"].map { CTFontDescriptorCreateWithNameAndSize($0 as CFString, 100) }
        let all: [CFString: Any] = [kCTFontNameAttribute: "Palatino-Roman", kCTFontCascadeListAttribute: rest]
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(all as CFDictionary), 100, nil)
    }()
    private static func system(_ size: Double) -> CTFont {
        CTFontCreateUIFontForLanguage(.system, size, nil) ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
    }
    private static func typeset(_ text: String, _ font: CTFont) -> CTLine {
        let key = NSAttributedString.Key(kCTFontAttributeName as String)
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [key: font]) as CFAttributedString)
    }

    // MARK: 量字、排版

    private static var widths: [Look: [Character: Double]] = [:]
    static func measure(_ look: Look) -> QZOrderLayout.Measure {
        let font = text(look, 100)
        return { string, size in
            var sum = 0.0
            for c in string {
                if let w = widths[look]?[c] { sum += w; continue }
                // 新系统的字体把标点挤成半格，网页里它占满一格
                let w = QZMatchType.isWide(c) ? 100 : Double(CTLineGetTypographicBounds(typeset(String(c), font), nil, nil, nil))
                widths[look, default: [:]][c] = w
                sum += w
            }
            return sum * size / 100
        }
    }

    private struct LayoutKey: Equatable { var texts: [String], look: Look, width: Double, top: Double, bottom: Double, hasWord: Bool }
    private static var lastLayout: (key: LayoutKey, value: QZOrderLayout)?
    /// 大词几个字，答对以前不知道，所以一律按两个字留宽：词到了，条和字都不挪。
    static func layout(_ texts: [String], _ context: QZContext, hasWord: Bool) -> QZOrderLayout {
        let key = LayoutKey(texts: texts, look: context.look, width: context.width, top: context.top, bottom: context.bottom, hasWord: hasWord)
        if let last = lastLayout, last.key == key { return last.value }
        let value = QZOrderLayout(texts: texts, word: nil, hasWord: hasWord, context: context, measure: measure(context.look))
        lastLayout = (key, value)
        return value
    }

    // MARK: 大词

    /// 一串字的外形，左上右下都贴着字，中心在原点。
    private static func outline(_ text: String, _ look: Look) -> CGPath {
        let whole = CGMutablePath(), line = typeset(text, big(look))
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName as String] else { continue }
            let font = value as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count), places = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &places)
            for i in 0..<count {
                guard let glyph = CTFontCreatePathForGlyph(font, glyphs[i], nil) else { continue }
                whole.addPath(glyph, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: places[i].x, ty: -places[i].y))
            }
        }
        let box = whole.boundingBoxOfPath
        guard !box.isNull, box.width > 0 else { return whole }
        var middle = CGAffineTransform(translationX: -box.midX, y: -box.midY)
        return whole.copy(using: &middle) ?? whole
    }

    /// 整张上的大词，坐标从整张左上角算。
    static func word(_ word: QZOrderWord, _ layout: QZOrderLayout, _ look: Look) -> Path {
        var all = Path()
        guard layout.hasWord else { return all }
        let column = layout.column - (look == .cyber ? 8 : 0), x = layout.columnX
        if word.isSideways {
            let shape = outline(word.text, look), box = shape.boundingBoxOfPath
            let k = QZOrderWord.fitSideways(glyphWidth: box.width, glyphHeight: box.height, height: layout.height, column: column, look: look)
            // 先缩放，再顺时针转 90 度，再放到那一栏中间
            let place = CGAffineTransform(scaleX: k.x, y: k.y).concatenating(CGAffineTransform(rotationAngle: .pi / 2))
                .concatenating(CGAffineTransform(translationX: x, y: layout.height / 2))
            all.addPath(Path(shape), transform: place)
        } else {
            let aspect = layout.aspect(word.rows.count, look: look)
            for (letter, cell) in zip(word.rows, layout.cells(word.text, look: look)) {
                let shape = outline(letter, look), box = shape.boundingBoxOfPath
                let k = QZOrderWord.fit(glyphWidth: box.width, glyphHeight: box.height, cell: cell.upperBound - cell.lowerBound, column: column, aspect: aspect)
                all.addPath(Path(shape), transform: CGAffineTransform(a: k.x, b: 0, c: 0, d: k.y, tx: x, ty: (cell.lowerBound + cell.upperBound) / 2))
            }
        }
        guard look == .cyber else { return all }
        // 灯管是圆头的，比最细的黑体粗一点
        var tube = all
        tube.addPath(all.strokedPath(StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)))
        return tube
    }

    // MARK: 噪声图

    static let noise: Image = {
        let n = QZOrderNoise.size
        var bytes = [UInt8](repeating: 255, count: n * n * 4)
        for (i, v) in QZOrderNoise.tables.soft.enumerated() {
            let b = UInt8(max(0, min(255, (v * 255).rounded())))
            bytes[i * 4] = b; bytes[i * 4 + 1] = b; bytes[i * 4 + 2] = b
        }
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)
        guard let data = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: space, bitmapInfo: info,
                                  provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return Image(systemName: "circle") }
        return Image(decorative: image, scale: 1)
    }()
}

extension Look {
    /// 着色器里的编号。
    var qzOrderCode: Double {
        switch self {
        case .stardust: 0
        case .paper: 1
        case .survival: 2
        case .cyber: 3
        }
    }
}

/// 一条或一整张的外形，画在四边各多出 10 点的框里。
struct QZOrderShape: Shape {
    var look: Look, width: Double, height: Double, inset: Double = 0

    func path(in rect: CGRect) -> Path {
        let p = QZOrderLayout.pad
        switch look {
        case .cyber: return Path(roundedRect: CGRect(x: p, y: p + 1, width: width, height: max(0, height - 2)), cornerRadius: 3)
        case .stardust: return Path(CGRect(x: p, y: p + 0.5, width: width, height: max(0, height - 1)))
        case .paper, .survival: return torn(p)
        }
    }

    private func torn(_ p: Double) -> Path {
        func jag(_ x: Double, _ r: Double) -> Double { inset > 0 ? inset * (0.5 + QZOrderNoise.along(x * 0.9, r) * 1.1) : 0 }
        let first = QZOrderEdge.y(0, look), last = QZOrderEdge.y(width, look)
        var path = Path()
        path.move(to: CGPoint(x: p + jag(0, 11), y: p + first + jag(0, 60)))
        for x in stride(from: 1.0, through: width, by: 1) { path.addLine(to: CGPoint(x: p + x, y: p + QZOrderEdge.y(x, look) + jag(x, 60))) }
        for y in stride(from: 0.0, through: height, by: 4) {
            path.addLine(to: CGPoint(x: p + width - QZOrderNoise.along(y * 0.3, 17) * 2 - jag(y, 13), y: p + last + y))
        }
        for x in stride(from: width, through: 0, by: -1) { path.addLine(to: CGPoint(x: p + x, y: p + height + QZOrderEdge.y(x, look) - jag(x, 77))) }
        for y in stride(from: height, through: 0, by: -4) {
            path.addLine(to: CGPoint(x: p + QZOrderNoise.along(y * 0.3, 23) * 2 + jag(y, 19), y: p + first + y))
        }
        path.closeSubpath()
        return path
    }
}

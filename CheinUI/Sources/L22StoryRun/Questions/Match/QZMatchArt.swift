import Accelerate
import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 连线用的字。纸本是文楷，只有一种粗细；另外三套是系统字。
enum QZMatchFont {
    static func font(_ size: Double, _ look: Look) -> CTFont {
        // 网页写的是 500，画出来比系统的 .medium 粗；这一档再描一圈细边，墨量才一样（见 `line`）
        QZStoryFace.printed(look, size, .semibold)
    }
    static func line(_ text: String, _ font: CTFont, isInked: Bool = false) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
            // 不说是简体，逗号句号会落到格子正中
            NSAttributedString.Key(kCTLanguageAttributeName as String): "zh-Hans",
            // 量过：网页「屋里太安静了」的墨比 .semibold 多三成，描边是字号的 2.5%
            NSAttributedString.Key(kCTStrokeWidthAttributeName as String): isInked ? -2.5 : 0,
            NSAttributedString.Key(kCTStrokeColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    }
    static func measure(_ look: Look) -> QZMatchLayout.Measure { QZMatchType.measure(natural: natural(look)) }
    /// 字体自己的宽：一个字量一次，排版时要量几千回。
    static func natural(_ look: Look) -> QZMatchLayout.Measure {
        var fonts: [Double: CTFont] = [:], widths: [Double: [Character: Double]] = [:]
        return { text, size in
            let font = fonts[size] ?? QZMatchFont.font(size, look)
            fonts[size] = font
            var known = widths[size] ?? [:], total = 0.0
            for c in text {
                if let w = known[c] { total += w; continue }
                let w = Double(CTLineGetTypographicBounds(QZMatchFont.line(String(c), font), nil, nil, nil))
                known[c] = w; total += w
            }
            widths[size] = known
            return total
        }
    }
}

/// 着色器要的那张灰图。噪点和撕口照原型，字按这道题现画。
struct QZMatchArt {
    let map: QZMatchMap, image: CGImage, layout: QZMatchLayout, look: Look, screen: Double

    /// 第一行的上沿不影响图，题面高度变了不用重画。
    static func same(_ a: QZMatchLayout, _ b: QZMatchLayout) -> Bool { var c = a; c.top = b.top; c.asked = b.asked; return c == b }

    @MainActor private static var recent: [QZMatchArt] = []
    @MainActor static func cached(_ layout: QZMatchLayout, _ look: Look, screen: Double) -> QZMatchArt? {
        recent.first { $0.look == look && $0.screen == screen && same($0.layout, layout) }
    }
    @MainActor static func load(_ layout: QZMatchLayout, _ look: Look, screen: Double) async -> QZMatchArt? {
        if let old = cached(layout, look, screen: screen) { return old }
        let made = await Task.detached(priority: .userInitiated) { make(layout, look, screen: screen) }.value
        if let made, cached(layout, look, screen: screen) == nil {
            recent.append(made)
            if recent.count > 2 { recent.removeFirst() }
        }
        return made
    }

    nonisolated static func make(_ layout: QZMatchLayout, _ look: Look, screen: Double) -> QZMatchArt? {
        let map = QZMatchMap(layout, look), w = map.width, h = map.height
        var gray = [UInt8](repeating: 0, count: w * h)

        // 噪点两块，四边各多一圈，头尾才接得上
        let grain = QZMatchGrain.shared, n = QZMatchGrain.side
        for y in 0..<n + 2 {
            let from = ((y + n - 1) % n) * n, to = y * w
            for x in 0..<n + 2 {
                let i = from + (x + n - 1) % n
                gray[to + x] = UInt8(grain.cloud[i] * 255)
                gray[to + n + 2 + x] = UInt8(grain.speck[i] * 255)
            }
        }
        let edge = grain.edges(look, row: layout.row, width: screen)
        for r in 0..<3 {
            for x in 0..<edge.seam.count {
                gray[(QZMatchMap.seamY + r) * w + x] = edge.seam[x]
                gray[(QZMatchMap.acrossY + r) * w + x] = edge.across[x]
            }
        }

        guard let cover = letters(map, layout.fontSize, look, width: map.coverWidth, height: map.coverHeight, scale: QZMatchMap.coverScale),
              let flat = letters(map, layout.fontSize, look, width: map.glowWidth, height: map.glowHeight, scale: QZMatchMap.glowScale) else { return nil }
        let glow = blurred(flat, width: map.glowWidth, height: map.glowHeight, kernel: look == .paper ? 3 : 5), gain = look == .paper ? 300.0 / 255 : 480.0 / 255
        for y in 0..<map.coverHeight { gray.replaceSubrange((map.coverY + y) * w..<(map.coverY + y) * w + map.coverWidth, with: cover[y * map.coverWidth..<(y + 1) * map.coverWidth]) }
        for y in 0..<map.glowHeight {
            for x in 0..<map.glowWidth { gray[(map.glowY + y) * w + x] = UInt8(min(255, Double(glow[y * map.glowWidth + x]) * gain)) }
        }
        guard let image = picture(&gray, width: w, height: h) else { return nil }
        return QZMatchArt(map: map, image: image, layout: layout, look: look, screen: screen)
    }

    private nonisolated static func letters(_ map: QZMatchMap, _ size: Double, _ look: Look, width: Int, height: Int, scale: Double) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: width * height)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.setShouldSmoothFonts(false)
            context.textMatrix = .identity
            context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            let font = QZMatchFont.font(size, look), natural = QZMatchFont.natural(look), tall = Double(height) / scale
            for line in map.lines {
                for run in QZMatchType.runs(line.text, size, natural: natural) {
                    context.textPosition = CGPoint(x: line.x + run.x, y: tall - line.baseline)
                    CTLineDraw(QZMatchFont.line(run.text, font, isInked: look != .paper), context)
                }
            }
            return true
        }
        return drawn ? bytes : nil
    }

    private nonisolated static func blurred(_ bytes: [UInt8], width: Int, height: Int, kernel: UInt32) -> [UInt8] {
        var a = bytes, b = bytes
        for _ in 0..<2 {
            a.withUnsafeMutableBytes { from in
                b.withUnsafeMutableBytes { to in
                    var source = vImage_Buffer(data: from.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width)
                    var target = vImage_Buffer(data: to.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width)
                    _ = vImageBoxConvolve_Planar8(&source, &target, nil, 0, 0, kernel, kernel, 0, vImage_Flags(kvImageEdgeExtend))
                }
            }
            swap(&a, &b)
        }
        return a
    }

    /// 三个通道一样的不透明图：灰色在哪种屏幕的色彩空间里都不变，着色器读到的就是原来那个数。
    private nonisolated static func picture(_ gray: inout [UInt8], width: Int, height: Int) -> CGImage? {
        var rgb = [UInt8](repeating: 0, count: width * height * 3)
        let ok: Bool = gray.withUnsafeMutableBytes { from in
            rgb.withUnsafeMutableBytes { to in
                var plane = vImage_Buffer(data: from.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width)
                var target = vImage_Buffer(data: to.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 3)
                var green = plane, blue = plane
                return vImageConvert_Planar8toRGB888(&plane, &green, &blue, &target, vImage_Flags(kvImageNoFlags)) == kvImageNoError
            }
        }
        guard ok, let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(rgb) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: width * 3, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// 把一桌料子画出来。原点是第一行的上沿、屏幕左边。
struct QZMatchTable: View {
    let desk: QZMatchDesk, art: QZMatchArt, skin: Skin

    var body: some View {
        let ink = QZMatchInk(skin), image = Image(decorative: art.image, scale: 1)
        let brush = ShaderFunction(library: ShaderLibrary.bundle(.module), name: "qz_match_" + skin.look.rawValue)
        let waiting = desk.isUnsent ? desk.waitingRow.flatMap { desk.board.rows[$0].strip } : nil
        ZStack(alignment: .topLeading) {
            ForEach(QZMatchPiece.all(desk, map: art.map, skin: skin, screen: art.screen)) { piece in
                Rectangle()
                    .fill(Color.white)
                    .frame(width: piece.frame.width, height: piece.frame.height)
                    .colorEffect(Shader(function: brush, arguments: [
                        .floatArray(piece.values), .image(image), .color(Color(ink.deep)), .color(Color(ink.body)),
                        .color(Color(ink.text)), .color(Color(ink.gold)), .color(Color(ink.rule)), .color(Color(ink.lamp)),
                    ]))
                    // 没送到：那一条还贴着，但淡下去
                    .opacity(shade(piece.id, waiting))
                    .offset(x: piece.frame.x, y: piece.frame.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func shade(_ id: Int, _ waiting: Int?) -> Double {
        if id < 0 { return 1 }
        if let waiting, id == waiting { return 0.5 }
        if let hint = desk.hintStrip, id != hint, !desk.board.strips[id].done { return 0.6 }
        return 1
    }
}

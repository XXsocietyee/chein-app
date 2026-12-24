import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 字体、量字。
@MainActor
enum QZChoiceBambooFace {
    /// 照 kind.js:69 的 fnt：大字是毛笔楷书「马善政」，取不到退回文楷；小字和回应跟主题走，纸本文楷，另外三套系统字，小字 600 粗。
    nonisolated static func font(_ look: Look, _ font: QZChoiceBambooFont) -> CTFont {
        font.big ? QZStoryFace.hand(font.size) : QZStoryFace.printed(look, font.size, .semibold)
    }
    static func reply(_ look: Look, _ size: Double) -> Font {
        look == .paper ? Font(QZStoryFace.printed(.paper, size)) : .system(size: size, weight: .medium)
    }

    /// 字要描粗多少，单位是字号的百分之几。毛笔体不描；退回文楷时笔画细，补一圈。
    /// 纸本的小字：网页那份楷体标了 400 到 700 都归它，写 600 也不加粗。末世的小字原型描 0.7（kind.js:86）。
    private nonisolated static func thicken(_ face: CTFont, _ look: Look, _ font: QZChoiceBambooFont) -> Double {
        if font.big { return CTFontCopyPostScriptName(face) as String == "MaShanZheng-Regular" ? 0 : 2.4 }
        switch look {
        case .survival: return 70 / font.size
        case .paper, .stardust, .cyber: return 0
        }
    }
    nonisolated static func line(_ text: String, _ look: Look, _ font: QZChoiceBambooFont) -> CTLine {
        let face = QZChoiceBambooFace.font(look, font), extra = thicken(face, look, font)
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): face,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        if extra > 0 {
            // 负数是又填又描，单位是字号的百分之几
            attributes[NSAttributedString.Key(kCTStrokeWidthAttributeName as String)] = NSNumber(value: -extra)
            attributes[NSAttributedString.Key(kCTStrokeColorAttributeName as String)] = CGColor(gray: 1, alpha: 1)
        }
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes) as CFAttributedString)
    }

    private struct WidthKey: Hashable { var look: Look, big: Bool, character: Character }
    private static var widths: [WidthKey: Double] = [:]
    /// 一个字量一次，按 100 点量，再按字号缩。
    private static func measure(_ text: String, _ look: Look, _ font: QZChoiceBambooFont) -> Double {
        var sum = 0.0
        for c in text {
            let key = WidthKey(look: look, big: font.big, character: c)
            if let known = widths[key] { sum += known; continue }
            let one = line(String(c), look, QZChoiceBambooFont(size: 100, big: font.big))
            let wide = Double(CTLineGetTypographicBounds(one, nil, nil, nil))
            widths[key] = wide
            sum += wide
        }
        return sum * font.size / 100
    }

    private struct LayoutKey: Equatable { var texts: [String], look: Look, width: Double, top: Double, bottom: Double, hintLines: Int, isMulti: Bool }
    /// 提示写出来以后占几行。成品要和做题时摆在同一处，所以按题记着。
    private static var hinted: [[String]: Int] = [:]
    /// 这道题要给提示让出几行。原型打开时就知道提示写了什么；App 要玩家点了才有，先按一行，真写了两行再让。
    static func hintLines(_ question: QZQuestion, _ texts: [String]) -> Int { max(hinted[texts] ?? 0, question.canHint ? 1 : 0) }
    /// 提示写出来了，记下它有几行。
    static func note(hint: String, _ texts: [String], _ context: QZContext) {
        guard !hint.isEmpty else { return }
        let look = context.look, lines = QZChoiceBambooLayout.hintLines(hint, width: context.width, measure: { text, font in measure(text, look, font) })
        if lines > hinted[texts] ?? 0 { hinted[texts] = lines }
    }
    private static var lastLayout: (key: LayoutKey, value: QZChoiceBambooLayout)?
    static func layout(_ texts: [String], _ context: QZContext, hintLines: Int, isMulti: Bool = false) -> QZChoiceBambooLayout {
        let key = LayoutKey(texts: texts, look: context.look, width: context.width, top: context.top, bottom: context.bottom, hintLines: hintLines, isMulti: isMulti), look = context.look
        if let last = lastLayout, last.key == key { return last.value }
        let value = QZChoiceBambooLayout(texts: texts, context: context, hintLines: hintLines, isMulti: isMulti, measure: { text, font in measure(text, look, font) })
        lastLayout = (key, value)
        return value
    }
}

/// 着色器要的那张灰图：噪点照原型，字按这道题现画。
struct QZChoiceBambooArt {
    let map: QZChoiceBambooMap, look: Look, image: CGImage

    /// 这台手机一点有几个像素，字照它画。
    static let density: Int = {
        #if canImport(UIKit)
        max(2, Int(UITraitCollection.current.displayScale.rounded()))
        #else
        2
        #endif
    }()
    @MainActor private static var recent: [QZChoiceBambooArt] = []
    @MainActor static func cached(_ map: QZChoiceBambooMap, _ look: Look) -> QZChoiceBambooArt? {
        recent.first { $0.look == look && $0.map == map }
    }
    @MainActor static func load(_ map: QZChoiceBambooMap, _ look: Look) async -> QZChoiceBambooArt? {
        if let old = cached(map, look) { return old }
        let made = await Task.detached(priority: .userInitiated) { make(map, look) }.value
        if let made, cached(map, look) == nil {
            recent.append(made)
            if recent.count > 2 { recent.removeFirst() }
        }
        return made
    }

    nonisolated static func make(_ map: QZChoiceBambooMap, _ look: Look) -> QZChoiceBambooArt? {
        guard let ink = letters(map, look) else { return nil }
        let w = map.imageWidth, h = map.imageHeight, n = QZChoiceBambooMap.grain, tables = QZOrderNoise.tables
        // 三个通道一样的不透明图：灰色在哪种屏幕的色彩空间里都不变，着色器读到的就是原来那个数
        var rgb = [UInt8](repeating: 0, count: w * h * 3)
        rgb.withUnsafeMutableBufferPointer { (out: inout UnsafeMutableBufferPointer<UInt8>) -> Void in
            func put(_ x: Int, _ y: Int, _ v: UInt8) {
                let i = (y * w + x) * 3
                out[i] = v; out[i + 1] = v; out[i + 2] = v
            }
            for y in 0..<(n + 2) {
                let row = ((y + n - 1) % n) * n
                for x in 0..<(n + 2) {
                    let i = row + (x + n - 1) % n
                    put(x, y, UInt8(max(0, min(255, tables.soft[i] * 255))))
                    put(n + 2 + x, y, UInt8(max(0, min(255, tables.white[i] * 255))))
                }
            }
            for y in 0..<map.inkHeight { for x in 0..<map.inkWidth { put(x, map.inkY + y, ink[y * map.inkWidth + x]) } }
            let glow = QZChoiceBambooMap.glows(ink, width: map.inkWidth, height: map.inkHeight, density: map.density)
            for y in 0..<map.glowHeight {
                for x in 0..<map.glowWidth {
                    put(x, map.glowY + y, glow.near[y * map.glowWidth + x])
                    put(map.glowWidth + x, map.glowY + y, glow.far[y * map.glowWidth + x])
                }
            }
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(rgb) as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: w * 3, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: provider, decode: nil,
                                  shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return QZChoiceBambooArt(map: map, look: look, image: image)
    }

    private nonisolated static func letters(_ map: QZChoiceBambooMap, _ look: Look) -> [UInt8]? {
        let w = map.inkWidth, h = map.inkHeight, scale = Double(map.density)
        var bytes = [UInt8](repeating: 0, count: w * h)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.setShouldSmoothFonts(false)
            context.textMatrix = .identity
            context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            let tall = Double(h) / scale
            for line in map.lines {
                context.textPosition = CGPoint(x: line.x, y: tall - line.baseline)
                CTLineDraw(QZChoiceBambooFace.line(line.text, look, line.font), context)
            }
            return true
        }
        return drawn ? bytes : nil
    }
}

/// 一整叠，画在 `map` 那么大的一块里。
struct QZChoiceBambooSheet: View {
    let art: QZChoiceBambooArt, skin: Skin, values: [Float]

    var body: some View {
        let ink = QZChoiceBambooInk(skin)
        let brush = ShaderFunction(library: ShaderLibrary.bundle(.module), name: "qz_choice_bamboo_" + skin.look.rawValue)
        Rectangle()
            .fill(Color.white)
            .frame(width: art.map.width, height: art.map.height)
            .colorEffect(Shader(function: brush, arguments: [
                .floatArray(values), .image(Image(decorative: art.image, scale: 1)),
                .color(Color(ink.ground)), .color(Color(ink.deep)), .color(Color(ink.glow)), .color(Color(ink.sheet)), .color(Color(ink.wire)),
            ]))
            .accessibilityHidden(true)
    }
}

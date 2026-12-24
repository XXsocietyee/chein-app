import Accelerate
import CheinDesign
import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 匾上和字块上用的字，用 CoreText 取墨形。
/// 和网页一样是毛笔楷书「马善政」，残字也是照它切的；取不到才用粗宋。
struct QZSpellFace: QZSpellInk {
    static let names = ["MaShanZheng-Regular", "NotoSerifSC-Black", "NotoSerifSC-Bold"]

    static func font(_ size: Double) -> CTFont {
        SkinFont.prepare()
        // 粗宋是用到时才登记的，先取一次。
        _ = Font.cheinSeal(size: 12)
        for name in names {
            let font = CTFontCreateWithName(name as CFString, CGFloat(size), nil)
            if CTFontCopyPostScriptName(font) as String == name { return font }
        }
        return CTFontCreateUIFontForLanguage(.system, CGFloat(size), "zh-Hans" as CFString) ?? CTFontCreateWithName("PingFangSC-Semibold" as CFString, CGFloat(size), nil)
    }

    func ink(_ char: String, width: Int, height: Int, stretch: Bool) -> [Float] {
        let empty = [Float](repeating: 0, count: max(0, width * height))
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): Self.font(Double(height) * QZSpellFit.size),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        // 字体里没有的字，CoreText 自己会换一个有的。
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: char, attributes: attributes))
        let box = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        guard width > 0, height > 0, !box.isNull, box.width > 0, box.height > 0 else { return empty }
        let fit = QZSpellFit.scale(inkWidth: Double(box.width), inkHeight: Double(box.height), width: Double(width), height: Double(height), stretch: stretch)
        var bytes = [UInt8](repeating: 0, count: width * height)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.setShouldSmoothFonts(false)
            context.textMatrix = .identity
            context.translateBy(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
            context.scaleBy(x: CGFloat(fit.x), y: CGFloat(fit.y))
            context.textPosition = CGPoint(x: -box.midX, y: -box.midY)
            CTLineDraw(line, context)
            return true
        }
        return drawn ? bytes.map { Float($0) / 255 } : empty
    }
}

/// 着色器要的图，和它是按哪份排版做的。
struct QZSpellArt {
    var plate: QZSpellPlate, image: CGImage

    /// 三个通道一样的不透明图：灰色在哪种屏幕的色彩空间里都不变，着色器读到的就是原来那个数。
    static func picture(_ plate: QZSpellPlate) -> CGImage? {
        let w = plate.width, h = plate.height
        var gray = plate.gray, rgb = [UInt8](repeating: 0, count: w * h * 3)
        let ok: Bool = gray.withUnsafeMutableBytes { from in
            rgb.withUnsafeMutableBytes { to in
                var red = vImage_Buffer(data: from.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w)
                var green = red, blue = red
                var target = vImage_Buffer(data: to.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w * 3)
                return vImageConvert_Planar8toRGB888(&red, &green, &blue, &target, vImage_Flags(kvImageNoFlags)) == kvImageNoError
            }
        }
        guard ok, let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(rgb) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: w * 3, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /// 字变成题的那一会儿先画好的，用一次就放掉。
    @MainActor private static var early: (layout: QZSpellLayout, look: Look, letters: [String?], isJoined: Bool, art: QZSpellArt)?
    @MainActor static func ready(_ desk: QZSpellDesk) async {
        guard let art = await make(desk)?.1, !Task.isCancelled else { return }
        early = (desk.layout, desk.look, desk.letters, desk.isJoined, art)
    }
    @MainActor static func load(_ desk: QZSpellDesk) async -> QZSpellArt? {
        defer { early = nil }
        if let e = early, e.layout == desk.layout, e.look == desk.look, e.letters == desk.letters, e.isJoined == desk.isJoined { return e.art }
        return await make(desk)?.1
    }

    /// 第一次要算噪点、写每个字，放到后台。同时把灯管接好。
    static func make(_ start: QZSpellDesk) async -> (QZSpellDesk, QZSpellArt)? {
        await Task.detached(priority: .userInitiated) { () -> (QZSpellDesk, QZSpellArt)? in
            var desk = start
            var plate = QZSpellPlate(layout: start.layout, look: start.look)
            let fresh = plate.write(desk.letters, QZSpellFace(), joined: desk.isJoined)
            desk.rewire(fresh, plate: plate)
            guard let image = picture(plate) else { return nil }
            return (desk, QZSpellArt(plate: plate, image: image))
        }.value
    }
}

/// 把匾画出来。原点是画面左上角。
struct QZSpellBoardFace: View {
    let desk: QZSpellDesk, art: QZSpellArt, skin: Skin

    var body: some View {
        let tint = QZSpellTint(skin), canvas = desk.layout.canvas
        let brush = ShaderFunction(library: ShaderLibrary.bundle(.module), name: "qz_spell_" + skin.look.rawValue)
        Rectangle()
            .fill(Color.white)
            .frame(width: canvas.width, height: canvas.height)
            .colorEffect(Shader(function: brush, arguments: [
                .floatArray(art.plate.uniforms(desk, isLight: skin.isLight)), .data(Data(desk.frame())),
                .image(Image(decorative: art.image, scale: 1)),
                .color(Color(skin.deep)), .color(Color(tint.join)), .color(Color(tint.plate)), .color(Color(QZSpellTint.sign)),
            ]))
            .accessibilityHidden(true)
    }
}

/// 一块字。
struct QZSpellTile: View {
    let char: String, side: Double, tint: QZSpellTint, look: Look
    /// 每一帧都要用，做一次就留着。
    @MainActor private static var fonts: [Double: Font] = [:]
    @MainActor private static func font(_ size: Double) -> Font {
        if let old = fonts[size] { return old }
        let made = Font(QZSpellFace.font(size))
        fonts[size] = made
        return made
    }

    var body: some View {
        Text(char)
            .font(Self.font(side * 0.64))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(Color(tint.letter))
            .frame(width: side, height: side)
            .background(Color(tint.tile))
            .overlay(RoundedRectangle(cornerRadius: tint.corner).strokeBorder(Color(tint.edge), lineWidth: tint.edgeWidth))
            .clipShape(QZSpellTileShape(torn: look == .paper, corner: tint.corner))
            .shadow(color: .black.opacity(look == .paper ? 0.22 : 0), radius: 1.5, y: 1)
    }
}

/// 纸本的字块是撕下来的，边不齐；别的是方块。
struct QZSpellTileShape: Shape {
    let torn: Bool, corner: Double
    private static let edge: [(Double, Double)] = [(0, 0.03), (0.22, 0), (0.51, 0.02), (0.78, 0), (1, 0.04), (0.98, 0.38), (1, 0.71), (0.97, 1), (0.64, 0.98), (0.33, 1), (0.02, 0.97), (0, 0.62)]

    func path(in rect: CGRect) -> Path {
        guard torn else { return Path(roundedRect: rect, cornerRadius: CGFloat(corner)) }
        var path = Path()
        path.addLines(Self.edge.map { CGPoint(x: rect.minX + rect.width * CGFloat($0.0), y: rect.minY + rect.height * CGFloat($0.1)) })
        path.closeSubpath()
        return path
    }
}

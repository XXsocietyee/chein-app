import Accelerate
import CheinDesign
import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI
#if canImport(UIKit)
import UIKit
private typealias QZStoryPlatformFont = UIFont
#else
import AppKit
private typealias QZStoryPlatformFont = NSFont
#endif

/// 剧情选择用的字。印刷体照主题：纸本是楷体，另外三套是系统字。
/// 手写体原型用毛笔楷书「马善政」，App 里登记了就用它，没有就用霞鹜文楷，再没有用宋体。
enum QZStoryFace {
    private static let ready: Void = {
        // 字体文件是用到时才登记的，先各取一次
        _ = SkinFont.title(17); _ = SkinFont.body(.paper, 17)
    }()
    private static func named(_ names: [String], _ size: Double) -> CTFont? {
        _ = ready
        for name in names {
            let font = CTFontCreateWithName(name as CFString, CGFloat(size), nil)
            if CTFontCopyPostScriptName(font) as String == name { return font }
        }
        return nil
    }
    static func printed(_ look: Look, _ size: Double, _ weight: Font.Weight = .regular) -> CTFont {
        if look == .paper, let kai = named(["CYWenKai-Regular", "NotoSerifSC-Regular"], size) { return kai }
        let heavy: QZStoryPlatformFont.Weight = weight == .semibold ? .semibold : weight == .medium ? .medium : .regular
        return QZStoryPlatformFont.systemFont(ofSize: CGFloat(size), weight: heavy) as CTFont
    }
    static func hand(_ size: Double) -> CTFont {
        named(["MaShanZheng-Regular", "CYWenKai-Regular", "NotoSerifSC-Regular"], size) ?? printed(.stardust, size)
    }
    static func line(_ text: String, _ font: CTFont) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
            NSAttributedString.Key(kCTLanguageAttributeName as String): QZStoryPlate.language,
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    }
    static func weight(_ kind: QZStoryRun.Kind) -> Font.Weight {
        switch kind { case .title: .semibold; case .hint: .medium; default: .regular }
    }
    static func measure(_ look: Look) -> QZStoryLayout.Measure {
        let ruler = QZStoryRuler.of(look)
        return { text, size in ruler.width(text) * size / 100 }
    }
}

/// 量字宽：一个字量一次，记着。排版会在后台算，所以加锁。
private final class QZStoryRuler: @unchecked Sendable {
    private static let paper = QZStoryRuler(.paper), other = QZStoryRuler(.stardust)
    static func of(_ look: Look) -> QZStoryRuler { look == .paper ? paper : other }
    private let font: CTFont, lock = NSLock()
    private var known: [String: Double] = [:]
    private init(_ look: Look) { font = QZStoryFace.printed(look, 100) }

    func width(_ text: String) -> Double {
        lock.lock(); defer { lock.unlock() }
        if let w = known[text] { return w }
        let w = Double(CTLineGetTypographicBounds(QZStoryFace.line(text, font), nil, nil, nil))
        known[text] = w
        return w
    }
}

/// 一句一句的手写体，画过的留着：换页、插提示都不用重画。下一段来了就在后台先画好。
private final class QZStoryHands: @unchecked Sendable {
    struct Key: Hashable { var text: String, size: Double, lines: [String], neon: Bool, width: Int }
    static let shared = QZStoryHands()
    private let lock = NSLock()
    private var made: [(key: Key, bytes: [UInt8])] = []

    static func height(_ run: QZStoryRun) -> Int { points(run) * QZStoryMap.handScale }
    private static func points(_ run: QZStoryRun) -> Int { Int((run.height + QZStoryMap.bleed * 2).rounded(.up)) }

    func bytes(_ run: QZStoryRun, _ look: Look, width: Int) -> [UInt8]? {
        let key = Key(text: run.text, size: run.size, lines: run.lines.map(\.text), neon: look == .cyber, width: width)
        lock.lock()
        let old = made.first { $0.key == key }?.bytes
        lock.unlock()
        if let old { return old }
        guard let fresh = Self.draw(run, neon: look == .cyber, width: width) else { return nil }
        lock.lock()
        made.append((key: key, bytes: fresh))
        if made.count > 16 { made.removeFirst(made.count - 16) }
        lock.unlock()
        return fresh
    }

    private static func draw(_ run: QZStoryRun, neon: Bool, width: Int) -> [UInt8]? {
        // 灯管先按四倍画，收成管子再落到三倍，粗细不变
        let own = QZStoryMap.handScale, times = neon ? 4 : own, w = width / own * times, h = points(run) * times, scale = Double(times), tall = Double(points(run))
        let pale = QZStoryArt.draw(width: w, height: h, scale: scale) { context in
            for s in QZStoryStroke.all(run) {
                let line = QZStoryFace.line(s.char, QZStoryFace.hand(s.size)), wide = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
                context.saveGState()
                context.translateBy(x: CGFloat(s.x), y: CGFloat(tall - QZStoryMap.bleed - s.y))
                context.rotate(by: CGFloat(-s.turn))
                context.textPosition = CGPoint(x: -wide / 2, y: -1 - s.size * QZStoryArt.drop)
                CTLineDraw(line, context)
                context.restoreGState()
            }
        }
        guard let drawn = pale else { return nil }
        let flat = QZStoryInk.lift(drawn, QZStoryInk.hand)
        return neon ? QZStoryPlate.tube(flat, width: w, height: h, density: own) : flat
    }
}

/// 着色器要的那张灰图，和它是按哪一页做的。
struct QZStoryArt {
    /// 字的中线到基线，几个字高。
    static let drop = 0.38

    /// 哪些字、在哪：这些变了才要重画。
    struct Page: Equatable {
        struct Item: Equatable { var kind: QZStoryRun.Kind, text: String, size: Double, y: Double }
        var items: [Item], look: Look, width: Double
        init(_ runs: [QZStoryRun], look: Look, width: Double) {
            items = runs.map { Item(kind: $0.kind, text: $0.text, size: $0.size, y: $0.y) }; self.look = look; self.width = width
        }
    }
    let page: Page, map: QZStoryMap, image: CGImage

    /// 字变成题的那一会儿先画好的，用一次就放掉。
    @MainActor private static var early: QZStoryArt?
    @MainActor static func ready(_ runs: [QZStoryRun], look: Look, width: Double) async {
        let made = await Task.detached(priority: .userInitiated) { make(runs, look: look, width: width) }.value
        if !Task.isCancelled { early = made }
    }
    @MainActor static func load(_ runs: [QZStoryRun], look: Look, width: Double) async -> QZStoryArt? {
        defer { early = nil }
        if let early, early.page == Page(runs, look: look, width: width) { return early }
        return await Task.detached(priority: .userInitiated) { make(runs, look: look, width: width) }.value
    }

    nonisolated static func make(_ runs: [QZStoryRun], look: Look, width: Double) -> QZStoryArt? {
        let map = QZStoryMap(runs, width: width), scale = Double(QZStoryMap.printScale), tall = Double(map.rows * 2)
        let print = draw(width: map.printWidth, height: map.printHeight, scale: scale) { context in
            for run in runs where run.kind != .previous {
                let font = QZStoryFace.printed(look, run.size, QZStoryFace.weight(run.kind))
                for line in run.lines {
                    for cell in line.cells {
                        let glyph = QZStoryFace.line(cell.char, font), wide = Double(CTLineGetTypographicBounds(glyph, nil, nil, nil))
                        let middle = line.y + run.lineHeight / 2 + 1 - map.top
                        // 标点贴着格子的左边，左引号贴右边；居中的话逗号会飘在两个字中间
                        let from = QZText.inset(cell.char, natural: wide, cell: cell.width)
                        context.textPosition = CGPoint(x: run.x + cell.x + from, y: tall - middle - run.size * drop)
                        CTLineDraw(glyph, context)
                    }
                }
            }
        }
        guard let print else { return nil }
        var hands: [(y: Double, height: Int, bytes: [UInt8])] = []
        for run in runs {
            switch run.kind {
            case .option, .previous:
                guard let bytes = QZStoryHands.shared.bytes(run, look, width: map.handWidth) else { return nil }
                hands.append((y: run.y, height: QZStoryHands.height(run), bytes: bytes))
            case .title, .body, .hint: break
            }
        }
        guard let image = picture(QZStoryPlate.gray(map, print: print, hands: hands, look: look), width: map.width, height: map.height) else { return nil }
        return QZStoryArt(page: Page(runs, look: look, width: width), map: map, image: image)
    }
    /// 后台先把下一段的手写体画好，翻过去那一下就不卡。
    static func warm(_ step: QZStoryStep, after text: String, layout: QZStoryLayout, scale: Double, look: Look, width: Double) {
        let sizes = layout.fit(step, previous: text, atMost: scale), wide = Int((width / 2).rounded(.up)) * 2 * QZStoryMap.handScale
        for run in [layout.option(text, 0, sizes)] + step.options.enumerated().map({ layout.option($0.element.text, $0.offset, sizes) }) {
            _ = QZStoryHands.shared.bytes(run, look, width: wide)
        }
    }

    static func draw(width: Int, height: Int, scale: Double, _ work: (CGContext) -> Void) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: width * height)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.setShouldSmoothFonts(false)
            context.textMatrix = .identity
            context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            work(context)
            return true
        }
        return drawn ? bytes : nil
    }

    /// 三个通道一样的不透明图：灰色在哪种屏幕的色彩空间里都不变，着色器读到的就是原来那个数。
    private static func picture(_ plate: [UInt8], width: Int, height: Int) -> CGImage? {
        var gray = plate, rgb = [UInt8](repeating: 0, count: width * height * 3)
        let ok: Bool = gray.withUnsafeMutableBytes { from in
            rgb.withUnsafeMutableBytes { to in
                var red = vImage_Buffer(data: from.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width)
                var green = red, blue = red
                var target = vImage_Buffer(data: to.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 3)
                return vImageConvert_Planar8toRGB888(&red, &green, &blue, &target, vImage_Flags(kvImageNoFlags)) == kvImageNoError
            }
        }
        guard ok, let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(rgb) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: width * 3, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// 把一页字画出来。原点是画面左上角；`from` 到 `to` 是画面里要画的那一截。
struct QZStoryPaper: View {
    let scene: QZStoryScene, art: QZStoryArt, skin: Skin, from: Double, to: Double

    var body: some View {
        let wide = Double(art.map.columns * 2), high = max(1, to - from)
        let field = QZStoryField(scene.runs, tones: scene.tones, map: art.map, look: scene.look, now: scene.now, flicker: !scene.reduced)
        let gild = skin.look == .cyber ? skin.accent : skin.gold
        let brush = ShaderFunction(library: ShaderLibrary.bundle(.module), name: "qz_story_" + skin.look.rawValue)
        Rectangle()
            .fill(Color.white)
            .frame(width: wide, height: high)
            .colorEffect(Shader(function: brush, arguments: [
                .floatArray(QZStoryPlate.uniforms(scene, map: art.map, isLight: skin.isLight, offset: from)), .data(Data(field.bytes)),
                .image(Image(decorative: art.image, scale: 1)),
                .color(Color(skin.ground)), .color(Color(skin.ink)), .color(Color(skin.deep)), .color(Color(gild)), .color(Color(skin.neon)), .color(Color(gild.mixed(skin.ink, 0.25))),
            ]))
            .offset(y: from)
            .accessibilityHidden(true)
    }
}

/// 石屑和火星。
struct QZStorySparks: View {
    let sparks: [QZStoryDesk.Spark], scroll: Double, skin: Skin

    var body: some View {
        Canvas { context, _ in
            let neon = skin.look == .cyber, color = neon ? Color(RGBA(0xffe9d8)) : Color(skin.deep)
            for s in sparks {
                let r = s.size, x = s.x, y = s.y - (scroll - s.page)
                context.opacity = max(0, min(1, s.alpha))
                if neon {
                    let disc = Path(ellipseIn: CGRect(x: x - r / 2, y: y - r / 2, width: r, height: r))
                    context.fill(disc, with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r / 2))
                } else {
                    // 歪着的小方片，不是圆点
                    let a = r * 0.36, k = a * 0.4; var chip = Path()
                    chip.move(to: CGPoint(x: x - a + k, y: y - a)); chip.addLine(to: CGPoint(x: x + a + k, y: y - a))
                    chip.addLine(to: CGPoint(x: x + a - k, y: y + a)); chip.addLine(to: CGPoint(x: x - a - k, y: y + a)); chip.closeSubpath()
                    context.fill(chip, with: .color(color))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

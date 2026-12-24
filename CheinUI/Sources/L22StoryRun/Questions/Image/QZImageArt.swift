import Accelerate
import CheinAssets
import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 一张图现在怎么样。
enum QZImagePicture {
    case waiting
    case ready(CGImage)
    /// 没下来，点一下重试。
    case failed
    /// 题面里就没有图：把那几个字画上去。
    case plain(String)

    var image: CGImage? { if case let .ready(image) = self { image } else { nil } }
}

/// 取图：走 App 共用的图片管道，内存里有的当场就有。
@MainActor enum QZImageShelf {
    private static var ratios: [URL: Double] = [:]

    /// 宽除以高；没见过这张图就是 nil。
    static func ratio(_ item: QZItem) -> Double? { item.image.flatMap { ratios[$0] } }
    static func now(_ item: QZItem) -> QZImagePicture {
        guard let url = item.image else { return .plain(item.text) }
        guard let image = CheinImagePipeline.shared.latest(.remote(url)) else { return .waiting }
        return keep(image, url)
    }
    static func load(_ item: QZItem) async -> QZImagePicture {
        guard let url = item.image else { return .plain(item.text) }
        guard let image = await CheinImagePipeline.shared.image(.remote(url), points: .zero, scale: 0), image.width > 0, image.height > 0 else { return .failed }
        return keep(image, url)
    }
    /// 几张图是不是都在手上了，当场就能画。
    static func has(_ items: [QZItem]) -> Bool { items.allSatisfy { if case .waiting = now($0) { false } else { true } } }
    /// 把没到的都去取，到齐了或者等够 `limit` 秒就回来。取不完的接着在后面取。
    static func gather(_ items: [QZItem], limit: Double) async {
        let missing = items.filter { if case .waiting = now($0) { true } else { false } }
        guard !missing.isEmpty else { return }
        let tally = Tally(missing.count), start = Date()
        for item in missing { Task { _ = await load(item); tally.left -= 1 } }
        while tally.left > 0, Date().timeIntervalSince(start) < limit { try? await Task.sleep(for: .seconds(0.03)) }
    }
    @MainActor private final class Tally { var left: Int; init(_ n: Int) { left = n } }
    private static func keep(_ image: CGImage, _ url: URL) -> QZImagePicture {
        ratios[url] = QZImageLayout.ratio(Double(image.width), Double(image.height))
        return .ready(image)
    }
}

/// 着色器要的那张图：几张照片拼在一起，下面接两块噪点。
struct QZImageAtlas {
    let map: QZImageAtlasMap, image: CGImage, tones: [QZImageTone]

    /// `blank` 是没图的那几格垫的颜色。
    /// 字变成题的那一会儿先拼好的，用一次就放掉。图有一张没到就不先拼。
    @MainActor private static var early: (images: [CGImage], blank: RGBA, atlas: QZImageAtlas)?
    @MainActor private static func images(_ pictures: [QZImagePicture]) -> [CGImage]? {
        let got: [CGImage] = pictures.compactMap { if case .ready(let image) = $0 { image } else { nil } }
        return got.isEmpty || got.count < pictures.count ? nil : got
    }
    @MainActor static func ready(_ items: [QZItem], blank: RGBA) async {
        guard let all = images(items.map { QZImageShelf.now($0) }) else { return }
        let ratios = items.map { QZImageShelf.ratio($0) ?? 4.0 / 3 }
        guard let atlas = await load(all.map { .ready($0) }, ratios: ratios, blank: blank), !Task.isCancelled else { return }
        early = (all, blank, atlas)
    }
    @MainActor static func take(_ pictures: [QZImagePicture], ratios: [Double], blank: RGBA) async -> QZImageAtlas? {
        defer { early = nil }
        if let e = early, e.blank == blank, let now = images(pictures), now.count == e.images.count, zip(now, e.images).allSatisfy({ $0 === $1 }) { return e.atlas }
        return await load(pictures, ratios: ratios, blank: blank)
    }

    static func load(_ pictures: [QZImagePicture], ratios: [Double], blank: RGBA, side: Int = 2048) async -> QZImageAtlas? {
        await Task.detached(priority: .userInitiated) { make(pictures, ratios: ratios, blank: blank, side: side) }.value
    }

    nonisolated static func make(_ pictures: [QZImagePicture], ratios: [Double], blank: RGBA, side: Int) -> QZImageAtlas? {
        let map = QZImageAtlasMap(ratios: ratios, side: side)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: map.width, height: map.height, bitsPerComponent: 8, bytesPerRow: map.width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        for (i, r) in map.photos.enumerated() {
            // CoreGraphics 的原点在左下
            let box = CGRect(x: r.x, y: Double(map.height) - r.y - r.height, width: r.width, height: r.height)
            if pictures.indices.contains(i) { paint(pictures[i], box, blank, context) }
        }
        guard let data = context.data else { return nil }
        let bytes = data.bindMemory(to: UInt8.self, capacity: map.width * map.height * 4)
        let grain = QZImageGrain.shared, n = QZImageGrain.side
        // 四边各多一圈，头尾才接得上
        for y in 0..<n + 2 {
            let from = ((y + n - 1) % n) * n, row = (map.noiseY + y) * map.width
            for x in 0..<n + 2 {
                let i = from + (x + n - 1) % n
                for (block, value) in [(0, grain.cloud[i]), (n + 2, grain.speck[i])] {
                    let to = (row + block + x) * 4
                    bytes[to] = value; bytes[to + 1] = value; bytes[to + 2] = value; bytes[to + 3] = 255
                }
            }
        }
        guard let image = context.makeImage() else { return nil }
        return QZImageAtlas(map: map, image: image, tones: pictures.map { $0.image.map(tone) ?? QZImageTone() })
    }

    private nonisolated static func paint(_ picture: QZImagePicture, _ box: CGRect, _ blank: RGBA, _ context: CGContext) {
        let bleed = CGFloat(QZImageAtlasMap.bleed)
        switch picture {
        case let .ready(image):
            for r in [box.insetBy(dx: -bleed, dy: -bleed), box] {
                // 太长太宽的裁掉两头，正中留着
                let k = max(r.width / CGFloat(image.width), r.height / CGFloat(image.height)), w = CGFloat(image.width) * k, h = CGFloat(image.height) * k
                context.saveGState()
                context.clip(to: r)
                context.draw(image, in: CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
                context.restoreGState()
            }
        case .waiting, .failed, .plain:
            let parts: [CGFloat] = [CGFloat(blank.r), CGFloat(blank.g), CGFloat(blank.b), 1]
            if let space = context.colorSpace, let color = CGColor(colorSpace: space, components: parts) { context.setFillColor(color) }
            context.fill(box.insetBy(dx: -bleed, dy: -bleed))
            if case let .plain(text) = picture { write(text, box, context) }
        }
    }

    private nonisolated static func write(_ text: String, _ box: CGRect, _ context: CGContext) {
        guard !text.isEmpty else { return }
        let size = min(box.height * 0.3, box.width * 0.8 / CGFloat(max(2, text.count)))
        let font = CTFontCreateUIFontForLanguage(.system, size, nil) ?? CTFontCreateWithName("PingFangSC-Medium" as CFString, size, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: box.midX - width / 2, y: box.midY - size * 0.36)
        CTLineDraw(line, context)
    }

    /// 缩成 48 见方，量它自己的明暗。
    private nonisolated static func tone(_ image: CGImage) -> QZImageTone {
        let n = 48
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return QZImageTone() }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
        guard let data = context.data else { return QZImageTone() }
        let bytes = data.bindMemory(to: UInt8.self, capacity: n * n * 4)
        let lights: [Double] = (0..<n * n).map { i in
            let r = Double(bytes[i * 4]), g = Double(bytes[i * 4 + 1]), b = Double(bytes[i * 4 + 2])
            return (r * 0.3 + g * 0.59 + b * 0.11) / 255
        }
        return QZImageTone(lights: lights)
    }
}

/// 一帧的场变成图：三个通道一样，灰色在哪种屏幕的色彩空间里都不变。
enum QZImageSheet {
    static func picture(_ field: QZImageField) -> CGImage? {
        let width = field.width * 2, height = field.height * 2
        var gray = field.plane, rgb = [UInt8](repeating: 0, count: width * height * 3)
        let isDone: Bool = gray.withUnsafeMutableBytes { from in
            rgb.withUnsafeMutableBytes { to in
                var red = vImage_Buffer(data: from.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width)
                var target = vImage_Buffer(data: to.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 3)
                var green = red, blue = red
                return vImageConvert_Planar8toRGB888(&red, &green, &blue, &target, vImage_Flags(kvImageNoFlags)) == kvImageNoError
            }
        }
        guard isDone, let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(rgb) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: width * 3, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// 把一帧画出来：场铺在底下，着色器照它把图、圈、镜片一起画。
struct QZImageCanvas: View {
    let sheet: CGImage, atlas: CGImage, scene: QZImageScene, skin: Skin, width: Double, height: Double

    var body: some View {
        let brush = ShaderFunction(library: ShaderLibrary.bundle(.module), name: "qz_image_" + skin.look.rawValue)
        Image(decorative: sheet, scale: 1)
            .resizable()
            .interpolation(.low)
            .frame(width: width, height: height)
            .layerEffect(Shader(function: brush, arguments: [
                .floatArray(scene.values), .image(Image(decorative: atlas, scale: 1)), .color(Color(skin.ground)), .color(Color(skin.ink)),
                .color(Color(skin.deep)), .color(Color(QZImageScene.pen(skin))), .color(Color(skin.gold)),
            ]), maxSampleOffset: CGSize(width: width, height: height))
            .accessibilityHidden(true)
    }
}

/// 玩家圈的那一圈记在本机，故事页重进时成品还是那一笔。只记笔迹和图摆在哪。
@MainActor enum QZImageLoops {
    private static let key = "qz.image.loops", limit = 60
    private static var recent: [String: QZImageLoop] = [:]

    static func keep(_ loop: QZImageLoop, for question: String) {
        guard recent[question] != loop else { return }
        recent[question] = loop
        guard let data = try? JSONEncoder().encode(loop) else { return }
        var saved = UserDefaults.standard.dictionary(forKey: key) as? [String: Data] ?? [:]
        var order = UserDefaults.standard.stringArray(forKey: key + ".order") ?? []
        saved[question] = data
        order.removeAll { $0 == question }; order.append(question)
        while order.count > limit { saved[order.removeFirst()] = nil }
        UserDefaults.standard.set(saved, forKey: key); UserDefaults.standard.set(order, forKey: key + ".order")
    }
    /// 这道题刚画的那一圈是不是顺时针；没画过按顺时针。
    static func isClockwise(_ question: String) -> Bool { recent[question]?.isClockwise ?? true }
    /// 选的不是那一张就不用。
    static func find(_ question: String, option: String) -> QZImageLoop? {
        if let loop = recent[question] { return loop.optionID == option ? loop : nil }
        guard let data = (UserDefaults.standard.dictionary(forKey: key) as? [String: Data])?[question],
              let loop = try? JSONDecoder().decode(QZImageLoop.self, from: data), loop.isSound, loop.optionID == option else { return nil }
        recent[question] = loop
        return loop
    }
}

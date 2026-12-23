#if canImport(UIKit)
import CoreText
import Metal
import UIKit

/// 数字的距离图：一格一层，1…60 先做好，别的字（很少）用最后四层轮着放。
@MainActor final class SRDieGlyphs {
    nonisolated static let numbers = 60, layers = 64
    let texture: MTLTexture
    let kind: Int
    private var extra: [String: Int] = [:], next = SRDieGlyphs.numbers

    /// 两块画面同时在（预览、转场）时共用；没人用了自己就没了。
    private static let shared = NSMapTable<NSNumber, SRDieGlyphs>.strongToWeakObjects()

    static func load(kind: Int, device: MTLDevice) async -> SRDieGlyphs? {
        if let hit = shared.object(forKey: NSNumber(value: kind)), hit.texture.device === device { return hit }
        let d = MTLTextureDescriptor()
        d.textureType = .type2DArray
        d.pixelFormat = .r8Unorm
        d.width = SRDieDistance.width
        d.height = SRDieDistance.height
        d.arrayLength = layers
        d.usage = .shaderRead
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        // 画字和算距离都在后台，主线程只搬结果。
        let cells = await Task.detached(priority: .userInitiated) { () -> [[UInt8]] in
            await withTaskGroup(of: (Int, [UInt8]).self) { group in
                for n in 1...numbers { group.addTask { (n, draw(String(n), kind: kind)) } }
                var out = [[UInt8]](repeating: [], count: numbers)
                for await (n, cell) in group { out[n - 1] = cell }
                return out
            }
        }.value
        guard cells.allSatisfy({ !$0.isEmpty }) else { return nil }
        let g = SRDieGlyphs(texture: t, kind: kind)
        let blank = [UInt8](repeating: 0, count: SRDieDistance.width * SRDieDistance.height)
        for i in 0..<layers { g.put(i < numbers ? cells[i] : blank, layer: i) }
        shared.setObject(g, forKey: NSNumber(value: kind))
        return g
    }

    private init(texture: MTLTexture, kind: Int) { self.texture = texture; self.kind = kind }

    /// 这个字在第几层。画的时候叫，不分配内存；没准备过的先当空格。
    func slot(_ text: String) -> Int {
        if let n = Int(text), n >= 1, n <= Self.numbers { return n - 1 }
        return extra[text] ?? Self.layers - 1
    }

    func prepare(_ text: String) {
        if let n = Int(text), n >= 1, n <= Self.numbers { return }
        guard extra[text] == nil else { return }
        let cell = Self.draw(text, kind: kind)
        guard !cell.isEmpty else { return }
        let layer = next
        next = next + 1 < Self.layers ? next + 1 : Self.numbers
        for (k, v) in extra where v == layer { extra[k] = nil }
        extra[text] = layer
        put(cell, layer: layer)
    }

    private func put(_ cell: [UInt8], layer: Int) {
        let w = SRDieDistance.width, h = SRDieDistance.height
        cell.withUnsafeBytes { p in
            guard let base = p.baseAddress else { return }
            texture.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, slice: layer, withBytes: base, bytesPerRow: w, bytesPerImage: w * h)
        }
    }

    /// 字号、描粗、位置照网页 glyph 那一段：星尘圆体、纸本楷体、末世窄体、城市细圆体。
    nonisolated static func draw(_ text: String, kind: Int) -> [UInt8] {
        let w = SRDieDistance.width, h = SRDieDistance.height
        let size: CGFloat = [116, 122, 146, 116][min(3, max(0, kind))], stroke: CGFloat = kind == 1 ? 6 : kind == 3 ? 3 : 0
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font(kind: kind, size: size),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1)
        ]
        if stroke > 0 {
            // 负数是又填又描；单位是字号的百分之几。
            attributes[NSAttributedString.Key(kCTStrokeWidthAttributeName as String)] = -stroke / size * 100
            attributes[NSAttributedString.Key(kCTStrokeColorAttributeName as String)] = CGColor(gray: 1, alpha: 1)
        }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)), limit: CGFloat = text.count > 2 ? 108 : 104
        let squeeze = width > limit ? limit / width : 1, base = CGFloat(h) / 2 + 12.4 + size * 0.36
        var pixels = [UInt8](repeating: 0, count: w * h)
        let ok = pixels.withUnsafeMutableBytes { p -> Bool in
            guard let c = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            c.setFillColor(gray: 1, alpha: 1)
            c.saveGState()
            c.translateBy(x: CGFloat(w) / 2, y: CGFloat(h) - base)
            c.scaleBy(x: squeeze, y: 1)
            c.setLineJoin(.round)
            c.textMatrix = .identity
            c.textPosition = CGPoint(x: -width / 2, y: 0)
            CTLineDraw(line, c)
            c.restoreGState()
            // 6 和 9 下面画一道，倒过来也分得清。
            if text == "6" || text == "9" {
                let bar: CGFloat = kind == 3 ? 6 : 8
                c.fill(CGRect(x: CGFloat(w) / 2 - 17, y: CGFloat(h) - base - 9 - bar, width: 34, height: bar))
            }
            return true
        }
        return ok ? SRDieDistance.field(pixels) : []
    }

    nonisolated static func font(kind: Int, size: CGFloat) -> UIFont {
        switch kind {
        case 1: return UIFont(name: "CYWenKai-Regular", size: size) ?? UIFont(name: "STSongti-SC-Bold", size: size) ?? .systemFont(ofSize: size, weight: .bold)
        case 2: return UIFont(name: "DINCondensed-Bold", size: size) ?? .systemFont(ofSize: size, weight: .heavy)
        default:
            let f = UIFont.systemFont(ofSize: size, weight: kind == 0 ? .bold : .regular)
            return f.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? f
        }
    }
}
#endif

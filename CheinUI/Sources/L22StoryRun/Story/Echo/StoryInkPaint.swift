import CoreGraphics
import CoreText
import Foundation
import Metal  // 验收放行 S02：只用来看着色器在不在
import SRCore
import SRQuestions  // 验收放行 S02：噪点和灯管用题目组现成的，和网页同一份
import SRSkins
import SRStory
import SwiftUI

/// 写过的一句画在屏上。边写边出用着色器；早就写好的（包括分享图）和着色器起不来时，用同一套算式算好的一张图。
/// 这一块比字四边各多 18 点，左上角要放在字的左上角往外 18 点的地方。
struct StoryInkSheet: View {
    let layout: StoryInkLayout, timeline: StoryInkTimeline, memo: StoryInkMemo
    let cut: Bool
    /// 要当着面写：从什么时候开始写的。`hurry` 是直接看写好的，`isOver` 是写完也干了。
    let isLive: Bool, began: Date?, hurry: Bool, isOver: Bool

    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var isStill: Bool { reduceMotion || hurry }

    var body: some View {
        let art = memo.art(layout, look: skin.look, face: skin.bodyFont, cut: cut), map = art.plate.map
        Group {
            if isLive, !isStill, !isOver, StoryInkBrush.isReady(skin.look), let picture = art.picture {
                TimelineView(.animation(paused: isStill || isOver)) { clock in
                    film(art.plate, picture, seconds: seconds(clock.date))
                }
            } else if isLive, !isStill, !isOver {
                TimelineView(.animation) { clock in curtain(art.plate, front: timeline.front(at: seconds(clock.date) ?? 0)) }
            } else {
                still(art.plate, blank: false)
            }
        }
        .frame(width: map.sheetWidth, height: map.sheetHeight)
    }

    /// 写了几秒；nil 是直接看写好的。干了就停在最后那一刻。
    private func seconds(_ now: Date) -> Double? {
        if isStill { return nil }
        let last = timeline.duration + StoryInkTimeline.drying
        if isOver { return last }
        return min(last, began.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }

    // MARK: 着色器

    private func film(_ plate: StoryInkPlate, _ picture: CGImage, seconds: Double?) -> some View {
        let map = plate.map
        let field = StoryInkField(layout, map: map, look: skin.look, timeline: timeline, elapsed: seconds), tones = StoryInkPaint(skin.base)
        // The shader computes its own alpha. When a renderer omits colorEffect
        // (e.g. layer capture), leave the actual inscription behind, never a white quad.
        return still(plate, blank: false)
            .colorEffect(Shader(function: StoryInkBrush.function(skin.look), arguments: [
                .floatArray(map.uniforms(seconds: seconds ?? 0, isLight: skin.isLight)), .data(Data(field.bytes)),
                .image(Image(decorative: picture, scale: 1)),
                .color(skin.ground), .color(skin.ink), .color(Color(tones.ink)), .color(Color(tones.neon)),
            ]))
    }

    // MARK: 算好的图

    @ViewBuilder private func still(_ plate: StoryInkPlate, blank: Bool) -> some View {
        if let image = memo.still(plate, layout: layout, timeline: timeline, skin: skin, blank: blank) {
            Image(decorative: image, scale: CGFloat(StoryInkMap.handScale)).resizable()
        } else if !blank {
            Text(verbatim: layout.lines.map(\.text).joined(separator: "\n"))
                .font(SkinFont.title(layout.fontSize))
                .foregroundStyle(skin.ink)
                .minimumScaleFactor(0.7)
        }
    }

    /// 没有着色器时边写边出：写好的那张跟着笔尖一行一行露出来，没写到的还是印刷体。
    private func curtain(_ plate: StoryInkPlate, front: Double) -> some View {
        ZStack {
            if cut { still(plate, blank: true).mask { veil(front, written: false) } }
            still(plate, blank: false).mask { veil(front, written: true) }
        }
    }

    private func veil(_ front: Double, written: Bool) -> some View {
        let soft = StoryInkLook.soft(skin.look), pad = StoryInkMap.pad
        return Canvas { context, size in
            for (index, line) in layout.lines.enumerated() {
                let isFirst = index == 0, isLast = index == layout.lines.count - 1
                let top = isFirst ? 0 : pad + Double(index) * layout.lineHeight
                let bottom = isLast ? Double(size.height) : pad + Double(index + 1) * layout.lineHeight
                let band = Path(CGRect(x: 0, y: top, width: Double(size.width), height: bottom - top))
                let isDone = front >= timeline.end || front >= line.start + line.width, isBare = front <= line.start
                if isDone || isBare {
                    // 写断的那句，断口已经画在图里，两张在断口后面是一样的
                    if isDone == written { context.fill(band, with: .color(StoryPaint.dark)) }
                    continue
                }
                let edge = pad + front - line.start, solid = StoryPaint.dark, clear = StoryPaint.dark.opacity(0)
                context.fill(band, with: .linearGradient(Gradient(colors: written ? [solid, clear] : [clear, solid]),
                                                         startPoint: CGPoint(x: edge - soft, y: 0), endPoint: CGPoint(x: edge + soft, y: 0)))
            }
        }
    }
}

/// 着色器在不在。没登记进包里、或者这台机器起不来，就用算好的图。
enum StoryInkBrush {
    private static let ready: Set<Look> = {
        guard let device = MTLCreateSystemDefaultDevice(), let library = try? device.makeDefaultLibrary(bundle: .module) else { return [] }
        return Set(Look.allCases.filter { library.makeFunction(name: name($0)) != nil })
    }()
    static func name(_ look: Look) -> String { "story_ink_" + look.rawValue }
    static func isReady(_ look: Look) -> Bool { ready.contains(look) }
    static func function(_ look: Look) -> ShaderFunction { ShaderFunction(library: ShaderLibrary.bundle(.module), name: name(look)) }
}

/// 一句的字形和噪点拼好的图。
struct StoryInkArt {
    let plate: StoryInkPlate, picture: CGImage?

    static func make(_ layout: StoryInkLayout, look: Look, face: String?, cut: Bool) -> StoryInkArt {
        let map = StoryInkMap(layout, cut: cut), grain = QZSpellGrain.shared
        let empty = [UInt8](repeating: 0, count: map.columns * 4 * map.rows * 4)
        let plate = StoryInkPlate(map, look: look, cloud: grain.cloud, speck: grain.speck, hand: hand(layout, map, isNeon: look == .cyber) ?? empty,
                                  print: cut ? print(layout, map, face: face) ?? empty : nil)
        return StoryInkArt(plate: plate, picture: picture(plate))
    }

    /// 手写体，两倍大。灯管先按四倍画，收成管子再缩回两倍。
    private static func hand(_ layout: StoryInkLayout, _ map: StoryInkMap, isNeon: Bool) -> [UInt8]? {
        let scale = isNeon ? 4 : 2, width = map.columns * 2 * scale, height = map.rows * 2 * scale
        let flat = QZStoryArt.draw(width: width, height: height, scale: Double(scale)) { context in
            each(layout, map) { glyph, x, y in
                let size = layout.fontSize * glyph.scale, line = QZStoryFace.line(glyph.text, QZStoryFace.hand(size))
                let wide = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
                context.saveGState()
                context.translateBy(x: CGFloat(x), y: CGFloat(y - glyph.dy))
                context.rotate(by: CGFloat(-glyph.turn))
                context.textPosition = CGPoint(x: -wide / 2, y: -1 - size * QZStoryArt.drop)
                CTLineDraw(line, context)
                context.restoreGState()
            }
        }
        guard let flat else { return nil }
        return isNeon ? QZStoryPlate.tube(flat, width: width, height: height) : flat
    }

    /// 墨不够时没写成的那几个字，两倍大的印刷体。
    private static func print(_ layout: StoryInkLayout, _ map: StoryInkMap, face: String?) -> [UInt8]? {
        let font = QZStoryFace.printed(face == nil ? .stardust : .paper, layout.fontSize)
        return QZStoryArt.draw(width: map.columns * 4, height: map.rows * 4, scale: 2) { context in
            each(layout, map) { glyph, x, y in
                let line = QZStoryFace.line(glyph.text, font), wide = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
                context.textPosition = CGPoint(x: x - wide / 2, y: y - 1 - layout.fontSize * QZStoryArt.drop)
                CTLineDraw(line, context)
            }
        }
    }

    /// 每个字的中心，按 CoreGraphics 的坐标（左下角是原点，往上是正）。
    private static func each(_ layout: StoryInkLayout, _ map: StoryInkMap, _ work: (StoryInkLayout.Glyph, Double, Double) -> Void) {
        let tall = Double(map.rows * 2), first = StoryInkMap.line - map.top + layout.lineHeight / 2
        for (index, line) in layout.lines.enumerated() {
            for glyph in line.glyphs { work(glyph, StoryInkMap.left + glyph.center, tall - first - Double(index) * layout.lineHeight) }
        }
    }

    /// 三个通道一样的不透明图：灰色在哪种屏幕上都是原来那个数。
    private static func picture(_ plate: StoryInkPlate) -> CGImage? {
        var rgb = [UInt8](repeating: 0, count: plate.gray.count * 3)
        for (i, v) in plate.gray.enumerated() where v > 0 { rgb[i * 3] = v; rgb[i * 3 + 1] = v; rgb[i * 3 + 2] = v }
        return image(rgb, width: plate.map.width, height: plate.map.height, channels: 3, alpha: .none)
    }

    static func image(_ bytes: [UInt8], width: Int, height: Int, channels: Int, alpha: CGImageAlphaInfo) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: channels * 8, bytesPerRow: width * channels, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: alpha.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

extension StoryInkPress.Tints {
    init(_ skin: StorySkin) {
        func tint(_ c: RGBA) -> StoryInkPress.Tint { StoryInkPress.Tint(r: c.r, g: c.g, b: c.b) }
        let tones = StoryInkPaint(skin.base)
        self.init(ground: tint(skin.base.ground), print: tint(skin.base.ink), ink: tint(tones.ink), neon: tint(tones.neon), isLight: skin.isLight)
    }
}

/// 算过的图留几张：滑走又回来、出分享图，不用再算。
final class StoryInkShelf: @unchecked Sendable {
    struct Key: Equatable { var layout: StoryInkLayout, end: Double, dwell: [Int], look: Look, tints: StoryInkPress.Tints, cut: Bool, blank: Bool }
    static let shared = StoryInkShelf()
    private let lock = NSLock()
    private var made: [(key: Key, image: CGImage)] = []

    func image(_ key: Key, _ make: () -> CGImage?) -> CGImage? {
        lock.lock()
        let old = made.first { $0.key == key }?.image
        lock.unlock()
        if let old { return old }
        guard let fresh = make() else { return nil }
        lock.lock()
        made.append((key: key, image: fresh))
        if made.count > 8 { made.removeFirst(made.count - 8) }
        lock.unlock()
        return fresh
    }
}

import CheinDesign
import SRCore
import SRStory
import CoreText
import SwiftUI

/// 玩家写过的一句，用当时的字写出来。
/// `live`：当着玩家的面再写一遍，快慢照当时的停顿；`cut`：墨不够，最后几个字还是印刷体，没写成。
public struct StoryInkView: View {
    private let said: StorySaid, maxSize: Double, cut: Bool, live: Bool
    private var minSize = 18.0, keepsLines = false, centered = false, hurry = false
    private var onWritten: () -> Void = {}

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began: Date?
    @State private var isDry = false
    @State private var memo = StoryInkMemo()

    public init(said: StorySaid, maxSize: Double, cut: Bool, live: Bool) {
        self.said = said; self.maxSize = maxSize; self.cut = cut; self.live = live
        keepsLines = said.fontSize == maxSize
    }

    /// 正文里的那几句：断行照当时，字号跟着系统放大。
    init(echo said: StorySaid, size: Double) {
        self.init(said: said, maxSize: size, cut: false, live: false)
        keepsLines = true
    }

    /// 结局开头单独的那一句。`hurry` 变成 true 就直接写完。
    init(solo said: StorySaid, maxSize: Double, minSize: Double, cut: Bool, live: Bool, hurry: Bool, onWritten: @escaping () -> Void) {
        self.init(said: said, maxSize: maxSize, cut: cut, live: live)
        self.minSize = minSize; self.hurry = hurry; self.onWritten = onWritten
        keepsLines = false; centered = true
    }

    private var isWriting: Bool { live && !reduceMotion && !hurry && !isDry }

    public var body: some View {
        let ask = StoryInkAsk(text: said.text, lines: keepsLines ? said.lines : nil, maxSize: maxSize, minSize: minSize, face: skin.bodyFont)
        StoryInkFit(ask: ask, memo: memo) {
            TimelineView(.animation(paused: !isWriting)) { clock in
                Canvas { context, size in
                    let inner = CGSize(width: size.width - StoryInkFit.pad * 2, height: size.height - StoryInkFit.pad * 2)
                    let made = memo.layout(ask, width: inner.width, height: inner.height + 0.5)
                    let elapsed = isWriting ? began.map { max(0, clock.date.timeIntervalSince($0)) } ?? 0 : nil
                    StoryInkPainter(skin: skin, layout: made, timeline: memo.timeline(made, said: said, cut: cut), elapsed: elapsed, cut: cut,
                                    origin: CGPoint(x: StoryInkFit.pad + (centered ? max(0, (inner.width - made.width) / 2) : 0), y: StoryInkFit.pad))
                        .paint(context)
                }
            }
        }
        .task(id: isWriting) {
            guard isWriting else { return }
            guard began == nil else { isDry = true; onWritten(); return } // 滑走又回来：不重写
            began = .now
            guard (try? await Task.sleep(for: .seconds(StoryInkTimeline.duration(count: said.text.count)))) != nil else { return }
            onWritten()
            guard (try? await Task.sleep(for: .seconds(StoryInkTimeline.drying))) != nil else { return }
            isDry = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(StoryEchoCopy.wrote(said.text).text(lang))
        .accessibilityAddTraits(.isStaticText)
    }
}

enum StoryEchoCopy {
    static let done = CheinCopy(zh: "已完成", en: "Done")
    static let picked = CheinCopy(zh: "你圈出的那一张", en: "The one you circled")
    static func wrote(_ text: String) -> CheinCopy { CheinCopy(zh: "你写的：\(text)", en: "You wrote: \(text)") }
    static func side(_ name: String) -> CheinCopy { CheinCopy(zh: "支线：\(name)", en: "Side story: \(name)") }
}

// MARK: - 尺寸

struct StoryInkAsk: Equatable {
    var text: String, lines: [String]?, maxSize: Double, minSize: Double, face: String?
}

/// 逐帧画的时候不重新断行。
final class StoryInkMemo {
    private struct Key: Equatable { var ask: StoryInkAsk, width: Double, height: Double }
    private var last: (key: Key, layout: StoryInkLayout)?
    private var clock: (layout: StoryInkLayout, said: StorySaid, cut: Bool, timeline: StoryInkTimeline)?

    func layout(_ ask: StoryInkAsk, width: Double, height: Double) -> StoryInkLayout {
        let key = Key(ask: ask, width: width, height: height)
        if let last, last.key == key { return last.layout }
        let measure = StoryInkType.measure(ask.face)
        var made: StoryInkLayout?
        if let lines = ask.lines { // 当时的断行放得下就照旧
            let kept = StoryInkLayout(text: ask.text, fontSize: ask.maxSize, width: width, keep: lines, measure: measure)
            if kept.height <= height { made = kept }
        }
        let layout = made ?? StoryInkLayout(text: ask.text, fontSize: StoryInkLayout.fit(ask.text, width: width, height: height, from: ask.maxSize, to: ask.minSize, measure: measure),
                                            width: width, measure: measure)
        last = (key, layout)
        return layout
    }

    func timeline(_ layout: StoryInkLayout, said: StorySaid, cut: Bool) -> StoryInkTimeline {
        if let clock, clock.layout == layout, clock.said == said, clock.cut == cut { return clock.timeline }
        let made = StoryInkTimeline(length: layout.length, count: said.text.count, dwell: said.dwell, cut: cut ? layout.cutAt : nil)
        clock = (layout, said, cut, made)
        return made
    }
}

enum StoryInkType {
    /// 中文一字一格；西文和数字照正文字体量。
    static func measure(_ face: String?) -> StoryInkLayout.Measure {
        let base: CGFloat = 100
        let font = face.map { CTFontCreateWithName($0 as CFString, base, nil) }
            ?? CTFontCreateUIFontForLanguage(.system, base, nil) ?? CTFontCreateWithName("Helvetica" as CFString, base, nil)
        return { character, size in
            let text = NSAttributedString(string: String(character), attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(text), nil, nil, nil) / Double(base) * size
        }
    }
}

/// 按给的宽和高算出字号和高度。画布四边多出一圈，给晕开的地方留位置，不占版面。
private struct StoryInkFit: Layout {
    static let pad: CGFloat = 18
    var ask: StoryInkAsk, memo: StoryInkMemo

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 330, height = proposal.height ?? .infinity
        let made = memo.layout(ask, width: min(width, 4000), height: height)
        return CGSize(width: width.isFinite ? width : made.width, height: made.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let box = bounds.insetBy(dx: -Self.pad, dy: -Self.pad)
        for view in subviews { view.place(at: box.origin, proposal: ProposedViewSize(box.size)) }
    }
}

// MARK: - 四种材料

/// 星尘显影、纸本洇墨、末世拓石、城市灯管。只用 Canvas，不写 Metal。
private struct StoryInkPainter {
    let skin: StorySkin, layout: StoryInkLayout, timeline: StoryInkTimeline
    let elapsed: Double?, cut: Bool, origin: CGPoint

    private var tones: StoryInkPaint { StoryInkPaint(skin.base) }
    private var ink: Color { Color(tones.ink) }
    private var size: Double { layout.fontSize }
    private var front: Double { elapsed.map(timeline.front) ?? timeline.end }
    private var soft: Double { StoryInkLook.soft(skin.look) }

    func paint(_ context: GraphicsContext) {
        for (index, line) in layout.lines.enumerated() {
            let top = origin.y + Double(index) * layout.lineHeight
            let band = CGRect(x: 0, y: top - 18, width: origin.x + line.width + 40, height: layout.lineHeight + 36)
            let edge = origin.x + front - line.start, isWhole = front >= line.start + line.width - 0.01
            if cut, !isWhole { // 没写到的还是印刷体
                context.drawLayer { layer in
                    if front > line.start { mask(&layer, band, edge, written: false) }
                    layer.opacity = 0.5
                    for glyph in line.glyphs { draw(glyph.text, in: layer, at: point(glyph, top, dy: 0), font: printed, color: skin.ink) }
                }
            }
            guard front > line.start else { continue }
            context.drawLayer { layer in
                if !isWhole { mask(&layer, band, edge, written: true) }
                let glyphs = line.glyphs.filter { line.start + $0.x < front + soft }
                switch skin.look {
                case .stardust: stardust(layer, line, glyphs, top)
                case .paper: paper(layer, line, glyphs, top)
                case .survival: stone(layer, line, glyphs, top)
                case .cyber: tube(layer, line, glyphs, top)
                }
            }
        }
    }

    private func mask(_ layer: inout GraphicsContext, _ band: CGRect, _ edge: Double, written: Bool) {
        let solid = skin.ink, clear = skin.ink.opacity(0)
        layer.clipToLayer { hole in
            hole.fill(Path(band), with: .linearGradient(Gradient(colors: written ? [solid, clear] : [clear, solid]),
                                                        startPoint: CGPoint(x: edge - soft, y: 0), endPoint: CGPoint(x: edge + soft, y: 0)))
        }
    }

    private func look(_ glyph: StoryInkLayout.Glyph, _ line: StoryInkLayout.Line) -> StoryInkLook {
        let place = line.start + glyph.center
        let age = elapsed.map { now in timeline.time(at: place).map { now - $0 } ?? 0 }
        return StoryInkLook(skin.look, age: age, pause: timeline.pause(at: place))
    }

    // MARK: 字

    private var printed: Font { skin.bodyFont.map { .custom($0, fixedSize: size) } ?? .system(size: size) }  // 验收放行 S10：字号由 StoryInkLayout 按写字区和系统字号算好
    private func hand(_ scale: Double) -> Font {
        skin.handFont.map { .custom($0, fixedSize: size * scale) } ?? .system(size: size * scale, design: .serif)  // 验收放行 S10：字号由 StoryInkLayout 按写字区和系统字号算好
    }
    private func point(_ glyph: StoryInkLayout.Glyph, _ top: Double, dy: Double) -> CGPoint {
        CGPoint(x: origin.x + glyph.center, y: top + layout.lineHeight / 2 + dy)
    }
    private func draw(_ text: String, in context: GraphicsContext, at point: CGPoint, font: Font, color: Color) {
        context.draw(Text(text).font(font).foregroundStyle(color), at: point, anchor: .center)
    }
    /// 手写的一个字；`blur`、`opacity` 只管这一遍。
    private func write(_ glyph: StoryInkLayout.Glyph, _ context: GraphicsContext, _ top: Double, _ color: Color, opacity: Double = 1, blur: Double = 0) {
        guard opacity > 0.01 else { return }
        var pen = context
        pen.opacity *= opacity
        if blur > 0.2 { pen.addFilter(.blur(radius: blur)) }
        let at = point(glyph, top, dy: glyph.dy)
        pen.translateBy(x: at.x, y: at.y)
        pen.rotate(by: .radians(glyph.turn))
        draw(glyph.text, in: pen, at: .zero, font: hand(glyph.scale), color: color)
    }

    // MARK: 显影

    private func stardust(_ layer: GraphicsContext, _ line: StoryInkLayout.Line, _ glyphs: [StoryInkLayout.Glyph], _ top: Double) {
        for glyph in glyphs {
            let look = look(glyph, line)
            write(glyph, layer, top, ink, opacity: look.wet * 0.34, blur: size * 0.3)  // 水光
            write(glyph, layer, top, ink, opacity: look.halo * 0.6, blur: size * 0.16) // 过曝
            write(glyph, layer, top, ink, opacity: look.body, blur: look.blur)
        }
        var holes = layer
        holes.blendMode = .destinationOut
        holes.opacity = 0.55
        holes.fill(specks(line, top, count: line.width * 0.9, 0.35...0.95, seed: 3), with: .color(skin.ink))
        layer.fill(specks(line, top, count: line.width * 0.12, 0.4...1.0, seed: 41), with: .color(ink.opacity(0.5)))
    }

    // MARK: 洇墨

    private func paper(_ layer: GraphicsContext, _ line: StoryInkLayout.Line, _ glyphs: [StoryInkLayout.Glyph], _ top: Double) {
        for glyph in glyphs {
            let look = look(glyph, line)
            write(glyph, layer, top, ink, opacity: look.wet * 0.28, blur: size * 0.2)
            write(glyph, layer, top, ink, opacity: look.halo * 0.22, blur: size * 0.24)
            write(glyph, layer, top, ink, opacity: look.halo * 0.5, blur: size * 0.07)
            write(glyph, layer, top, ink, opacity: look.body)
        }
        var dry = layer // 飞白：横着几道没沾上墨
        dry.blendMode = .destinationOut
        dry.opacity = 0.34
        var streaks = Path()
        for i in 0..<Int(line.width / 7) {
            let x = origin.x + noise(i, 7) * line.width, y = top + noise(i, 19) * layout.lineHeight
            streaks.move(to: CGPoint(x: x, y: y))
            streaks.addLine(to: CGPoint(x: x + 5 + noise(i, 31) * 13, y: y - 0.8))
        }
        dry.stroke(streaks, with: .color(skin.ink), lineWidth: 0.7)
    }

    // MARK: 拓石：手过之处沾上墨，字是空出来的，裂缝里填色

    private func stone(_ layer: GraphicsContext, _ line: StoryInkLayout.Line, _ glyphs: [StoryInkLayout.Glyph], _ top: Double) {
        let y = top + layout.lineHeight * 0.03, height = layout.lineHeight * 0.94
        for glyph in glyphs {
            let first = glyph.x == 0, last = glyph.x + glyph.width >= line.width - 0.01
            let box = CGRect(x: origin.x + glyph.x - (first ? 6 : 0.3), y: y, width: glyph.width + (first ? 6 : 0.3) + (last ? 6 : 0.3), height: height)
            layer.fill(Path(box), with: .color(ink.opacity(look(glyph, line).halo)))
        }
        var chisel = layer
        chisel.blendMode = .destinationOut
        for glyph in glyphs { write(glyph, chisel, top, skin.ink) }
        chisel.fill(specks(line, top, count: line.width * 1.6, 0.4...1.3, seed: 5), with: .color(skin.ink.opacity(0.85)))
        var crack = Path()
        let steps = max(2, Int(line.width / 16))
        for i in 0...steps {
            let at = CGPoint(x: origin.x + line.width * Double(i) / Double(steps), y: y + height * (0.2 + 0.6 * noise(i, 77)))
            if i == 0 { crack.move(to: at) } else { crack.addLine(to: at) }
        }
        var vein = layer
        vein.blendMode = .sourceAtop // 只填在墨上，不压字
        vein.stroke(crack, with: .color(Color(tones.vein)), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
    }

    // MARK: 灯管：电跟着手跑，照亮后面的砖

    private func tube(_ layer: GraphicsContext, _ line: StoryInkLayout.Line, _ glyphs: [StoryInkLayout.Glyph], _ top: Double) {
        let neon = Color(tones.neon)
        layer.drawLayer { wall in
            for glyph in glyphs {
                let look = look(glyph, line)
                write(glyph, wall, top, neon, opacity: 0.8 * look.body * look.halo, blur: size * 0.42)
            }
            wall.blendMode = .destinationOut
            wall.opacity = 0.5
            wall.stroke(bricks(line, top), with: .color(skin.ink), lineWidth: 1)
        }
        for glyph in glyphs {
            let look = look(glyph, line)
            write(glyph, layer, top, Color(tones.tube), opacity: 0.75 * (1 - look.body))
            write(glyph, layer, top, neon, opacity: look.body, blur: size * 0.09)
            write(glyph, layer, top, neon, opacity: look.body)
            write(glyph, layer, top, StoryPaint.light, opacity: look.body * (0.45 + 0.45 * look.halo), blur: 0.5)
        }
    }

    private func bricks(_ line: StoryInkLayout.Line, _ top: Double) -> Path {
        var path = Path()
        let left = origin.x - 16, right = origin.x + line.width + 16, rows = Int((layout.lineHeight + 30) / 13)
        for row in 0...rows {
            let y = top - 15 + Double(row) * 13
            path.move(to: CGPoint(x: left, y: y)); path.addLine(to: CGPoint(x: right, y: y))
            for x in stride(from: left + (row % 2 == 0 ? 0 : 17), to: right, by: 34) {
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x, y: y + 13))
            }
        }
        return path
    }

    /// 固定的颗粒：同一句每次都一样，不会逐帧乱跳。
    private func specks(_ line: StoryInkLayout.Line, _ top: Double, count: Double, _ radius: ClosedRange<Double>, seed: Int) -> Path {
        var path = Path()
        for i in 0..<Int(min(700, count)) {
            let r = radius.lowerBound + noise(i, seed + 2) * (radius.upperBound - radius.lowerBound)
            path.addEllipse(in: CGRect(x: origin.x - 6 + noise(i, seed) * (line.width + 12) - r, y: top + noise(i, seed + 1) * layout.lineHeight - r, width: r * 2, height: r * 2))
        }
        return path
    }
    private func noise(_ i: Int, _ seed: Int) -> Double {
        let v = sin(Double(i) * 127.1 + Double(seed) * 311.7 + 0.5) * 43758.5
        return v - v.rounded(.down)
    }
}

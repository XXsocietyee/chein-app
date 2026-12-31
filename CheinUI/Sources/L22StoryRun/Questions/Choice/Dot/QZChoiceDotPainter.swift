import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI
#if canImport(UIKit)
import UIKit
private typealias QZChoiceDotPlatformFont = UIFont
#else
import AppKit
private typealias QZChoiceDotPlatformFont = NSFont
#endif

/// 字：星尘是粗黑体；末世是又窄又重的工业字，中文落到苹方。
enum QZChoiceDotFont {
    static func font(_ look: Look, _ size: Double) -> CTFont {
        switch look {
        case .survival:
            let next = CTFontDescriptorCreateWithNameAndSize("PingFangSC-Semibold" as CFString, CGFloat(size))
            let names: [CFString: Any] = [kCTFontNameAttribute: "DINCondensed-Bold", kCTFontCascadeListAttribute: [next]]
            return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(names as CFDictionary), CGFloat(size), nil)
        case .paper:
            let plain = QZChoiceDotPlatformFont.systemFont(ofSize: CGFloat(size), weight: .bold)
            guard let serif = plain.fontDescriptor.withDesign(.serif) else { return plain as CTFont }
            return CTFontCreateWithFontDescriptor(serif as CTFontDescriptor, CGFloat(size), nil)
        case .stardust:
            // 原型的字体表是 Helvetica Neue、苹方（kit/play.js:14），600 粗：英文、数字、引号落到它的粗体，汉字是苹方中粗
            let next = CTFontDescriptorCreateWithNameAndSize("PingFangSC-Semibold" as CFString, CGFloat(size))
            let names: [CFString: Any] = [kCTFontNameAttribute: "HelveticaNeue-Bold", kCTFontCascadeListAttribute: [next]]
            return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(names as CFDictionary), CGFloat(size), nil)
        case .cyber:
            return QZChoiceDotPlatformFont.systemFont(ofSize: CGFloat(size), weight: .semibold) as CTFont
        }
    }

    private static let meters: [Look: QZChoiceDotMeter] = Dictionary(uniqueKeysWithValues: Look.allCases.map { ($0, QZChoiceDotMeter(font($0, 100))) })
    static func measure(_ look: Look) -> QZChoiceDotLayout.Measure {
        guard let meter = meters[look] else { return { text, size in Double(text.count) * size } }
        return { text, size in meter.width(text) * size / 100 }
    }
}

/// 一个字量一次。排版要量几千回，可能在别的线程，所以加锁。
final class QZChoiceDotMeter: @unchecked Sendable {
    private let font: CTFont, lock = NSLock()
    private var known: [Character: Double] = [:]
    init(_ font: CTFont) { self.font = font }
    func width(_ text: String) -> Double {
        lock.lock(); defer { lock.unlock() }
        var sum = 0.0
        for c in text {
            if let w = known[c] { sum += w; continue }
            let key = NSAttributedString.Key(kCTFontAttributeName as String)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(c), attributes: [key: font]) as CFAttributedString)
            let w = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
            known[c] = w; sum += w
        }
        return sum
    }
}

/// 崩漆和划痕那张图：算一次，全 App 共用。
enum QZChoiceDotWearArt {
    private static let task = Task.detached(priority: .utility) { make() }
    static func load() async -> Image? { await task.value.map { Image(decorative: $0, scale: 1).renderingMode(.template) } }

    private static func make() -> CGImage? {
        let w = QZChoiceDotWear.width, h = QZChoiceDotWear.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = c.data else { return nil }
        let chips = QZChoiceDotWear.chips(), bytes = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        for i in 0..<w * h { for k in 0..<4 { bytes[i * 4 + k] = chips[i] } }
        // CoreGraphics 的 y 朝上，图的第一行在最上面
        c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: 1, y: -1)
        for s in QZChoiceDotWear.scratches() {
            c.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: CGFloat(s.alpha)))
            c.setLineWidth(CGFloat(s.width))
            c.setLineDash(phase: 0, lengths: s.dash.map { CGFloat($0) })
            c.move(to: CGPoint(x: s.x, y: s.y)); c.addLine(to: CGPoint(x: s.x + s.dx, y: s.y + s.dy))
            c.strokePath()
        }
        return c.makeImage()
    }
}

/// 笔：一行字、一块字、一个圆。
struct QZChoiceDotInk {
    typealias Block = QZChoiceDotLayout.Block
    typealias Disc = QZChoiceDotLayout.Disc
    let look: Look, width: Double

    /// 一行字，`x` 是左边，`y` 是正中。末世的字比字体本身再重一点（原型描一圈边）。
    func write(_ c: GraphicsContext, _ text: String, _ size: Double, x: Double, y: Double, _ color: RGBA) {
        guard !text.isEmpty, size > 0 else { return }
        let ready = c.resolve(Text(verbatim: text).font(Font(QZChoiceDotFont.font(look, size))).foregroundColor(Color(color)))
        let box = CGSize(width: 4000, height: 4000), up = Double(ready.firstBaseline(in: box))
        let at = CGPoint(x: x, y: y + size * 0.37 - up)
        if look == .survival {
            let d = CGFloat(size * 0.055 / 2 * 0.7)
            for (a, b) in [(-d, -d), (d, -d), (-d, d), (d, d)] as [(CGFloat, CGFloat)] {
                c.draw(ready, at: CGPoint(x: at.x + a, y: at.y + b), anchor: .topLeading)
            }
        }
        c.draw(ready, at: at, anchor: .topLeading)
    }

    /// 靠左的大字，一行一行从下面顶上来（`up`：往上顶走）。
    func rise(_ c: GraphicsContext, _ b: Block, _ k: Double, up: Bool = false, _ color: RGBA) {
        guard k > 0 else { return }
        for i in b.lines.indices {
            let u = QZChoiceDotPace.rise(k, line: i, of: b.lines.count), y = b.y + (Double(i) + 0.5) * b.lineHeight
            guard u > 0 else { continue }
            var line = c
            if u < 1 { line.clip(to: Path(CGRect(x: 0, y: y - b.lineHeight * 0.6, width: width, height: b.lineHeight * 1.14))) }
            let slip = (1 - u) * b.lineHeight * 1.1 * (up ? -1 : 1)
            write(line, b.lines[i], b.size, x: b.x - b.hang(i), y: y + slip, color)
        }
    }

    /// 圆里的字，居中。
    func label(_ c: GraphicsContext, _ b: Block, x: Double, y: Double, scaleX: Double, scaleY: Double, alpha: Double = 1, _ color: RGBA) {
        guard scaleX > 0.001, scaleY > 0.001, alpha > 0 else { return }
        var inner = c
        inner.opacity *= alpha
        inner.translateBy(x: CGFloat(x), y: CGFloat(y))
        inner.scaleBy(x: CGFloat(scaleX), y: CGFloat(scaleY))
        let n = Double(b.lines.count)
        for (i, line) in b.lines.enumerated() {
            write(inner, line, b.size, x: -b.widths[i] / 2 + QZChoiceDotShape.center(line, b.size), y: (Double(i) - (n - 1) / 2) * b.lineHeight, color)
        }
    }

    /// 圆的轮廓。末世是一条条横闸。
    func outline(_ o: Disc, off: Double = 0, count: Int = 9) -> Path {
        let r = max(0.01, o.r)
        guard look == .survival else { return Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)) }
        var path = Path()
        for bar in QZChoiceDotShape.bars(x: o.x, y: o.y, r: r, off: off, count: count) { path.addRect(CGRect(x: bar.x, y: bar.y, width: bar.width, height: bar.height)) }
        return path
    }
    func disc(_ c: GraphicsContext, _ o: Disc, off: Double = 0, _ color: RGBA) {
        guard o.r >= 0.5 else { return }
        c.fill(outline(o, off: off), with: .color(Color(color)))
    }

    /// 收尾：句号，和写在它前面的答案。
    func seal(_ c: GraphicsContext, _ s: QZChoiceDotLayout.Seal, _ skin: Skin, _ k: Double) {
        disc(c, s.stop, QZChoiceDotPage.stop(skin))
        rise(c, s.text, k, skin.deep)
    }
}

/// 整屏的画。每一帧从 `desk` 重画一遍，自己不记任何东西。
struct QZChoiceDotPainter {
    typealias Disc = QZChoiceDotLayout.Disc
    let desk: QZChoiceDotDesk, skin: Skin, enter: QZChoiceDotEnter, width: Double, height: Double, wear: Image?

    private var ring: QZChoiceDotRing { desk.ring }
    private var layout: QZChoiceDotLayout { desk.layout }
    private var ink: QZChoiceDotInk { QZChoiceDotInk(look: skin.look, width: width) }
    private var isReduced: Bool { desk.context.reduced }
    private func page(_ k: Int) -> QZChoiceDotPage { .of(skin, k) }
    private func part(_ t: Double, _ a: Double, _ b: Double) -> Double { QZChoiceDotPace.part(t, a, b) }

    func draw(_ canvas: GraphicsContext) {
        var c = canvas
        if desk.shake > 0.3 { c.translateBy(x: CGFloat(Double.random(in: -0.5...0.5) * desk.shake * 1.6), y: CGFloat(Double.random(in: -0.5...0.5) * desk.shake)) }
        let t = ring.stageTime
        switch ring.stage {
        case .enter: opening(c, ring.time)
        case .play, .swell, .bad, .over: spread(c); worn(c, page(0))
        case .hit: spread(c); burst(c, t); worn(c, page(t > 0.3 ? 1 : 0))
        case .seal: closing(c, t)
        case .settled: closing(c, 9)
        }
    }

    // MARK: 能玩的那一屏

    private func ground(_ c: GraphicsContext, _ p: QZChoiceDotPage) {
        c.fill(Path(CGRect(x: -20, y: -20, width: width + 40, height: height + 40)), with: .color(Color(p.ground)))
    }

    private func headline(_ c: GraphicsContext, _ head: QZChoiceDotLayout.Head, _ k: Double, up: Bool = false, isCurrent: Bool = true) {
        let p = page(0)
        ink.rise(c, head.title, k, up: up, p.ink)
        if let note = head.note { ink.rise(c, note, k, up: up, p.ink) }
        // 瘪下去的那个圆飞到以前，句号的位置空着
        if let dot = head.dot, dot.r > 0, !(ring.stage == .bad && isCurrent) { ink.disc(c, Disc(x: dot.x, y: dot.y, r: dot.r * k), page(1).ground) }
    }

    /// 最底下露出半个的那个句号：拨到这里。
    private func stop(_ c: GraphicsContext, _ k: Double) {
        // 多选不拨，底下是交的按钮
        guard ring.many == nil else { return }
        let p = page(1), y = height + 8, held = ring.isDragging
        if isReduced, ring.stage == .play, !held {
            // 减弱动态的示范：不动，底下一圈一圈由粗到细、由亮到暗
            for (r, w, a) in [(46.0, 5.0, 0.75), (58, 3, 0.45), (69, 1.5, 0.25)] as [(Double, Double, Double)] {
                c.stroke(Path(ellipseIn: CGRect(x: width / 2 - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(p.ground).opacity(a)), lineWidth: CGFloat(w))
            }
        }
        let demo = ring.demo.map { sin($0 * .pi) * 9 } ?? 0
        ink.disc(c, Disc(x: width / 2, y: y, r: max(0, (30 + (held ? 10 : 0) + demo) * k)), p.ground)
    }

    private func spread(_ c: GraphicsContext) {
        let now = page(0), next = page(1), picked = ring.picked, swell = picked.map { ring.circles[$0].swell } ?? 0
        let age = isReduced ? 9 : ring.time - ring.headAt, middle = (layout.top + ring.ring.headBottom) / 2
        ground(c, now)
        var top = c
        top.translateBy(x: 24, y: CGFloat(middle - swell * 12))
        top.rotate(by: .radians(ring.headTilt * 0.06))
        top.scaleBy(x: 1, y: CGFloat(max(0.01, ring.headScale * (1 - swell * 0.1))))
        top.translateBy(x: -24, y: CGFloat(-middle))
        if age < 0.14, let old = ring.oldHead {
            headline(top, old, 1 - min(1, max(0, age / 0.14)), up: true, isCurrent: false)
        } else {
            headline(top, ring.head, part(age, 0.1, 0.62))
        }
        stop(c, 1)
        for i in ring.circles.indices where !ring.circles[i].isDead && i != picked { circle(c, i, next) }
        if let picked { circle(c, picked, next) }
        // 多选：几颗已经并成一颗
        if let label = ring.many?.merged, let o = ring.burstFrom {
            ink.disc(c, o, next.ground)
            let scale = o.r / ring.ring.r
            ink.label(c, label, x: o.x, y: o.y, scaleX: scale, scaleY: scale, next.ink)
        }
    }

    private func circle(_ c: GraphicsContext, _ i: Int, _ p: QZChoiceDotPage) {
        let q = ring.circles[i], o = desk.spot(i), scale = ring.labelScale(i)
        ink.disc(c, o, off: skin.look == .survival && q.swell > 0 ? 6 + q.swell * 16 : 0, p.ground)
        var color = p.ink, alpha = 1.0
        if let many = ring.many {
            let lit = many.lit[i], lamp = QZChoiceDotPage.lamp(skin.look)
            alpha = many.ink
            if lit > 0.6 { color = lamp.ink }
            if lit * o.r > 5 {
                // 亮着：里面一盏灯，外面一圈细边
                ink.disc(c, Disc(x: o.x, y: o.y, r: o.r * min(1, lit)), lamp.ground)
                let r = o.r + 1.5 * lit
                c.stroke(Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r * 2, height: r * 2)), with: .color(Color(page(0).ink).opacity(lit)), lineWidth: 3.4)
            }
        } else if desk.isUnsent, desk.pending == i {
            // 没送到：还胀着，里面是空的
            ink.disc(c, Disc(x: o.x, y: o.y, r: max(0, o.r - 4)), off: skin.look == .survival ? 6 + q.swell * 16 : 0, page(0).ground)
            color = page(0).ink
        }
        if scale > 0.16, let b = desk.labels[i] { ink.label(c, b, x: o.x, y: o.y, scaleX: scale, scaleY: scale * (q.isDead ? 1 - q.swell * 0.4 : 1), alpha: alpha, color) }
    }

    // MARK: 胀破、海报、收尾

    /// 从 `o` 这个圆里露出另一屏。
    private func flood(_ c: GraphicsContext, _ o: Disc, _ p: Double, _ inside: (GraphicsContext) -> Void) {
        var inner = c
        let open = p > 0 && p < 1
        inner.clip(to: ink.outline(o, off: open ? sin(p * .pi) * 190 : 0, count: 9 + Int(p * 14)))
        inside(inner)
    }

    private func poster(_ c: GraphicsContext, _ t: Double) {
        guard let sheet = desk.poster else { return }
        let p = page(1)
        ground(c, p)
        ink.rise(c, sheet.title, part(t, 0.3, 0.74), p.ink)
        ink.rise(c, sheet.answer, part(t, 0.42, 0.9), p.ink)
        let r = sheet.stop.r * QZChoiceDotPace.back(part(t, 0.62, 0.95))
        guard r > 1 else { return }
        ink.disc(c, Disc(x: sheet.stop.x, y: sheet.stop.y, r: r), page(2).ground)
        ink.disc(c, Disc(x: sheet.stop.x, y: sheet.stop.y, r: r * 0.52), p.ground)
    }

    private func burst(_ c: GraphicsContext, _ t: Double) {
        guard let o = ring.burstFrom, let label = ring.many?.merged ?? ring.picked.flatMap({ desk.labels[$0] }) else { return }
        let p = part(t, 0, 0.62), far = QZChoiceDotPace.cover(o.x, o.y, width: width, height: height)
        flood(c, Disc(x: o.x, y: o.y, r: QZChoiceDotPace.mix(o.r, far, pow(p, 2.6))), p) { inner in
            poster(inner, t)
            let fade = 1 - part(t, 0.02, 0.3), scale = o.r / ring.ring.r * (1 + p * 0.8)
            if fade > 0 { ink.label(inner, label, x: o.x, y: o.y, scaleX: scale, scaleY: scale, alpha: fade, page(1).ink) }
        }
    }

    private func closing(_ c: GraphicsContext, _ t: Double) {
        guard let seal = desk.seal, let from = desk.poster?.stop else { return }
        let u = QZChoiceDotPace.ease(part(t, 0, 0.62)), far = max(980, hypot(width, height) + 40)
        if u < 1 {
            flood(c, Disc(x: QZChoiceDotPace.mix(from.x, seal.stop.x, u), y: QZChoiceDotPace.mix(from.y, seal.stop.y, u), r: QZChoiceDotPace.mix(far, seal.stop.r, u)), 0) { poster($0, 1.3) }
        } else {
            ink.seal(c, seal, skin, part(t, 0.6, 1.05))
        }
    }

    // MARK: 进场

    private func opening(_ c: GraphicsContext, _ t: Double) {
        let now = page(0), next = page(1), p = enter.swell(t), o = Disc(x: enter.x, y: enter.y, r: enter.radius(t, width: width, height: height)), alive = ring.alive
        for j in enter.glyphs.indices where j != enter.stop { glyph(c, j, QZGlyphMark(index: j, x: enter.glyphs[j].x + enter.glyphs[j].width / 2, y: enter.glyphs[j].y - enter.glyphs[j].size * 0.36, scaleX: 1, scaleY: 1, angle: 0, alpha: 0.86), skin.ink) } // 故事里的字就是八成六，点开不能先亮一下
        var outer = c
        if p <= 0 {
            // 还没胀开时是个空心的句号
            var hole = Path(CGRect(x: -20, y: -20, width: width + 40, height: height + 40))
            hole.addPath(Path(ellipseIn: CGRect(x: o.x - o.r * 0.56, y: o.y - o.r * 0.56, width: o.r * 1.12, height: o.r * 1.12)))
            outer.clip(to: hole, style: FillStyle(eoFill: true))
        }
        flood(outer, o, p) { inner in
            ground(inner, now)
            if !alive.isEmpty {
                for j in enter.glyphs.indices where j != enter.stop { glyph(inner, j, enter.mark(j, to: ring.place(alive[j % alive.count]), at: t), now.ink) }
            }
            for (n, i) in alive.enumerated() {
                let v = QZChoiceDotEnter.grow(n, t), e = QZChoiceDotPace.ease(v), at = ring.place(i), s = part(v, 0.6, 1)
                guard v > 0 else { continue }
                ink.disc(inner, Disc(x: at.x, y: at.y, r: at.r * e), off: v < 1 ? 30 * (1 - e) : 0, next.ground)
                if s > 0, let b = desk.labels[i] { ink.label(inner, b, x: at.x, y: at.y, scaleX: s, scaleY: s, next.ink) }
            }
            headline(inner, ring.head, part(t, 1.38, 2))
            stop(inner, t < 1.6 ? 0 : QZChoiceDotPace.back(part(t, 1.6, 1.95)))
            worn(inner, now)
        }
    }

    private func glyph(_ c: GraphicsContext, _ j: Int, _ m: QZGlyphMark, _ color: RGBA) {
        let g = enter.glyphs[j]
        guard m.alpha > 0.004 else { return }
        var one = c
        one.opacity *= m.alpha * g.alpha
        one.translateBy(x: CGFloat(m.x), y: CGFloat(m.y))
        one.rotate(by: .radians(m.angle))
        one.scaleBy(x: CGFloat(m.scaleX), y: CGFloat(m.scaleY))
        let text = one.resolve(Text(verbatim: g.char).font(.system(size: CGFloat(g.size))).foregroundColor(Color(color)))
        let up = text.firstBaseline(in: CGSize(width: 400, height: 400))
        one.draw(text, at: CGPoint(x: -g.width / 2, y: g.size * 0.36 - Double(up)), anchor: .topLeading)
    }

    // MARK: 做旧

    private func worn(_ c: GraphicsContext, _ p: QZChoiceDotPage) {
        guard skin.look == .survival, let wear else { return }
        var top = c, art = c.resolve(wear)
        art.shading = .color(Color(p.ground))
        top.opacity *= QZChoiceDotWear.strength
        top.draw(art, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
}

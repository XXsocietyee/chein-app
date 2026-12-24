import CoreGraphics
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI
#if canImport(UIKit)
import UIKit
private typealias QZTablePlatformFont = UIFont
#else
import AppKit
private typealias QZTablePlatformFont = NSFont
#endif

/// 表里的字：纸本是文楷，末世是又窄又重的工业字，另外两套是系统字。
enum QZTableFont {
    static func font(_ look: Look, _ size: Double, bold: Bool) -> CTFont {
        switch look {
        case .paper: return QZStoryFace.printed(.paper, size)
        case .survival: return QZChoiceDotFont.font(.survival, size)
        case .stardust, .cyber: return QZTablePlatformFont.systemFont(ofSize: CGFloat(size), weight: bold ? .bold : .medium) as CTFont
        }
    }
    /// 文楷只有一个粗细，表头要粗就再描一点（浏览器给没有粗体的字体加粗，约字号的 1/24）。
    static func thick(_ look: Look, _ size: Double, bold: Bool) -> Double { look == .paper && bold ? size / 48 : 0 }

    private static let plain = meters(false), heavy = meters(true)
    private static func meters(_ bold: Bool) -> [Look: QZChoiceDotMeter] {
        Dictionary(uniqueKeysWithValues: Look.allCases.map { ($0, QZChoiceDotMeter(font($0, 100, bold: bold))) })
    }
    static func measure(_ look: Look) -> QZTableLayout.Measure {
        let a = plain[look], b = heavy[look]
        return { text, size, bold in ((bold ? b : a)?.width(text) ?? Double(text.count) * 100) * size / 100 }
    }
}

/// 底纹：算一次，全 App 共用。
@MainActor
enum QZTableGrain {
    private static var made: [Look: Image] = [:]
    static func cached(_ look: Look) -> Image? { made[look] }
    @discardableResult static func load(_ look: Look) async -> Image? {
        if let old = made[look] { return old }
        let picture = await Task.detached(priority: .userInitiated) { make(look) }.value
        guard let picture else { return nil }
        let image = Image(decorative: picture, scale: 1)
        made[look] = image
        return image
    }
    private nonisolated static func make(_ look: Look) -> CGImage? {
        let n = QZTableShape.grain
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(QZTableShape.texture(look)) as CFData) else { return nil }
        return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// 画一整张。坐标是屏幕上的点；影子和光晕照小程序的数减半（那边是画布上的模糊宽度，这里是散开的半径）。
struct QZTablePainter {
    let board: QZTableBoard, skin: Skin, grain: Image?
    /// 只画表，不画规则：留在故事里的成品。
    var isBare = false

    private var layout: QZTableLayout { board.layout }
    private var look: Look { skin.look }
    private var ink: QZTableInk { QZTableInk(skin) }
    private var isDrawn: Bool { look == .paper || look == .survival }

    func draw(_ canvas: GraphicsContext) {
        let l = layout, ink = self.ink, boxes = QZTableBoxes(board), shown = board.shown
        let plate = QZRect(x: l.x, y: boxes.top, width: l.width, height: boxes.height)
        var c = canvas
        c.opacity *= QZTableShape.smooth(0, 0.3, shown)
        let shape = outline(plate)
        self.plate(c, plate, shape, ink)
        c.clip(to: shape)
        cells(c, l.head, y: boxes.top + 2, height: l.headHeight, bold: true, ink.head, QZEase.clamp(shown * 3 - 0.4), ink)
        ruled(c, from: l.x + 8, to: l.x + l.width - 8, y: boxes.top + l.headHeight, QZTableShape.smooth(0.1, 0.6, shown), heavy: true, ink)
        var inside = c
        inside.clip(to: Path(CGRect(x: l.x, y: boxes.top + l.headHeight, width: l.width, height: max(0, boxes.height - l.headHeight))))
        for i in board.rows.indices { row(inside, i, boxes, ink) }
        if l.most > 0, board.win < 0.01 { edges(c, boxes, ink) }
        // 最后画：展开的那条盖在表上
        if !isBare { rules(canvas, ink, 1 - QZTableShape.smooth(0, 0.5, board.win)) }
    }

    // MARK: 板子

    private func path(_ points: [QZPoint], closed: Bool = false) -> Path {
        var p = Path()
        p.addLines(points.map { CGPoint(x: $0.x, y: $0.y) })
        if closed { p.closeSubpath() }
        return p
    }
    private func rect(_ r: QZRect) -> CGRect { CGRect(x: r.x, y: r.y, width: max(0, r.width), height: max(0, r.height)) }
    private func grown(_ r: QZRect, _ by: Double) -> QZRect { QZRect(x: r.x - by, y: r.y - by, width: r.width + by * 2, height: r.height + by * 2) }
    private func outline(_ r: QZRect) -> Path {
        isDrawn ? path(QZTableShape.outline(look, r), closed: true) : Path(roundedRect: rect(r), cornerRadius: look == .cyber ? 9 : 2)
    }

    private func plate(_ c: GraphicsContext, _ r: QZRect, _ shape: Path, _ ink: QZTableInk) {
        // 相纸的白边、屏幕的框
        let border: Double = look == .stardust ? 7 : look == .cyber ? 5 : 0
        var back = c
        back.addFilter(.shadow(color: .black.opacity(0.42), radius: 7.5, x: 0, y: 6))
        back.fill(border > 0 ? outline(grown(r, border)) : shape, with: .color(Color(border > 0 ? ink.rim : ink.plate)))
        if look == .cyber { c.stroke(outline(grown(r, border - 0.5)), with: .color(.white.opacity(0.2)), lineWidth: 1) }
        var face = c
        face.clip(to: shape)
        if border > 0 { face.fill(Path(rect(r)), with: .color(Color(ink.plate))) }
        if !isDrawn {
            let lit = look == .stardust ? Color.white.opacity(0.16) : Color(ink.wire).opacity(0.12)
            let sheen = Gradient(stops: [.init(color: lit, location: 0), .init(color: .white.opacity(0.02), location: 0.55), .init(color: .black.opacity(0.25), location: 1)])
            face.fill(Path(rect(r)), with: .linearGradient(sheen, startPoint: CGPoint(x: r.x, y: r.y), endPoint: CGPoint(x: r.x + r.width * 0.7, y: r.y + r.height)))
        }
        if let grain {
            var tiled = face
            if look == .cyber { tiled.opacity *= 0.4 }
            let n = Double(QZTableShape.grain)
            for y in stride(from: r.y, to: r.y + r.height, by: n) {
                for x in stride(from: r.x, to: r.x + r.width, by: n) { tiled.draw(grain, in: CGRect(x: x, y: y, width: n, height: n)) }
            }
        }
        if look == .cyber {
            var lines = Path()
            for y in stride(from: r.y, to: r.y + r.height, by: 3) { lines.addRect(CGRect(x: r.x, y: y, width: r.width, height: 1)) }
            face.fill(lines, with: .color(.black.opacity(0.2)))
        }
        if isDrawn { face.stroke(shape, with: .color(.white.opacity(look == .paper ? 0.55 : 0.3)), lineWidth: 2.4) }
    }

    private func ruled(_ canvas: GraphicsContext, from x0: Double, to x1: Double, y: Double, _ k: Double, heavy: Bool, _ ink: QZTableInk) {
        guard k > 0 else { return }
        var c = canvas
        let line = path(QZTableShape.ruled(look, from: x0, to: x1, y: y, k))
        if look == .survival {
            // 凿出来的：下沿一道亮，上面一道暗
            let style = StrokeStyle(lineWidth: heavy ? 2.4 : 1.5, lineCap: .round)
            c.stroke(line.offsetBy(dx: 0, dy: 1.3), with: .color(.white.opacity(0.32)), style: style)
            c.stroke(line, with: .color(.black.opacity(0.5)), style: style)
        } else {
            c.opacity *= heavy ? 0.75 : look == .paper ? 0.34 : 0.26
            c.stroke(line, with: .color(Color(look == .cyber ? ink.wire : ink.text)), style: StrokeStyle(lineWidth: heavy ? 1.8 : 1, lineCap: .round))
        }
    }

    // MARK: 字

    /// 一行字，`x` 是左边，`y` 是正中。
    private func write(_ c: GraphicsContext, _ text: String, _ size: Double, bold: Bool, x: Double, y: Double, _ color: RGBA) {
        guard !text.isEmpty else { return }
        let ready = c.resolve(Text(verbatim: text).font(Font(QZTableFont.font(look, size, bold: bold))).foregroundColor(Color(color)))
        let up = Double(ready.firstBaseline(in: CGSize(width: 4000, height: 4000))), at = CGPoint(x: x, y: y + size * 0.37 - up)
        let thick = CGFloat(QZTableFont.thick(look, size, bold: bold))
        if thick > 0 { for d in [-thick, thick] { c.draw(ready, at: CGPoint(x: at.x + d, y: at.y), anchor: .topLeading) } }
        c.draw(ready, at: at, anchor: .topLeading)
    }
    private func cells(_ canvas: GraphicsContext, _ list: [[String]], y: Double, height: Double, bold: Bool, _ color: RGBA, _ alpha: Double, _ ink: QZTableInk) {
        guard alpha > 0.004 else { return }
        let l = layout, size = bold ? l.headSize : l.size, line = bold ? l.headLineHeight : l.lineHeight
        func all(_ c: GraphicsContext, _ dx: Double, _ dy: Double, _ color: RGBA) {
            for (i, lines) in list.enumerated() {
                for (k, text) in lines.enumerated() {
                    write(c, text, size, bold: bold, x: l.columnX[i] + dx, y: y + height / 2 + (Double(k) - Double(lines.count - 1) / 2) * line + dy, color)
                }
            }
        }
        var c = canvas
        c.opacity *= alpha
        // 凿出来的字，下沿有一道亮，暗底上是一道暗
        if look == .survival, color == ink.text { all(c, 0.8, 1, skin.isLight ? RGBA(0xffffff, 0.75) : RGBA(0x000000, 0.7)) }
        if look == .cyber, alpha > 0.6 {
            c.addFilter(.shadow(color: Color(color == ink.text ? ink.wire : color), radius: 2.5))
            c.drawLayer { all($0, 0, 0, color) }
        } else { all(c, 0, 0, color) }
    }

    // MARK: 一行

    private func row(_ canvas: GraphicsContext, _ i: Int, _ boxes: QZTableBoxes, _ ink: QZTableInk) {
        let l = layout, r = board.rows[i], b = boxes.rows[i]
        guard b.height >= 1, b.y <= boxes.top + boxes.height, b.y + b.height >= boxes.top + l.headHeight else { return }
        let isKept = i == board.selected, come = QZEase.clamp(board.shown * 2.4 - 0.5 - Double(i) * 0.09)
        var c = canvas
        if !isKept { c.opacity *= 1 - QZTableShape.smooth(0, 0.6, board.win) }
        if board.shaking == i, board.shake > 0 { c.translateBy(x: CGFloat(sin(board.time * 60) * 7 * board.shake), y: 0) }
        chosen(c, QZRect(x: l.x + 3, y: b.y + 1, width: l.width - 6, height: b.height - 1), r, ink)
        let dim = 1 - 0.58 * max(r.cut * (r.isStruck ? 1 : 0.4), r.wrong * 0.8)
        cells(c, l.rows[i].cells, y: b.y, height: b.height, bold: false, r.on > 0.55 && look != .paper ? ink.onMark : ink.text, come * dim, ink)
        gash(c, b, r.cut, direction: r.direction, isWrong: false, ink)
        gash(c, b, r.wrong, direction: 1, isWrong: true, ink)
        if i < board.rows.count - 1 {
            ruled(c, from: l.x + QZTableLayout.pad - 4, to: l.x + l.width - QZTableLayout.pad + 4, y: b.y + b.height, come * (1 - QZTableShape.smooth(0, 0.4, board.win)), heavy: false, ink)
        }
    }

    /// 选中：纸上用色笔圈，石头上刷漆，相纸显影，屏幕点亮。等结果时一明一暗，减弱动态就停在中间。
    private func chosen(_ canvas: GraphicsContext, _ r: QZRect, _ row: QZTableBoard.Row, _ ink: QZTableInk) {
        guard row.on > 0.005 else { return }
        var c = canvas
        c.opacity *= 1 - board.wait * (0.22 + 0.22 * (board.isReduced ? 0 : sin(board.time * 7)))
        let mark = Color(ink.mark)
        if look == .paper {
            c.opacity *= 0.9
            c.stroke(path(QZTableShape.ring(r, row.on)), with: .color(mark), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
            c.fill(Path(CGRect(x: r.x + 6, y: r.y + 3, width: r.width - 12, height: max(0, r.height - 6))), with: .color(mark.opacity(0.12)))
            return
        }
        let s = QZTableShape.spread(r, from: row.startX, row.on), wide = max(0, s.right - s.left)
        switch look {
        case .survival: c.fill(path(QZTableShape.paint(r, left: s.left, right: s.right), closed: true), with: .color(mark))
        case .cyber:
            c.fill(Path(CGRect(x: s.left, y: r.y + 1, width: wide, height: max(0, r.height - 2))), with: .color(mark.opacity(0.3)))
            var tubes = Path()
            tubes.addRect(CGRect(x: s.left, y: r.y + 1, width: wide, height: 2))
            tubes.addRect(CGRect(x: s.left, y: r.y + r.height - 3, width: wide, height: 2))
            if s.left <= r.x + 1 { tubes.addRect(CGRect(x: r.x, y: r.y + 1, width: 4, height: max(0, r.height - 2))) }
            c.addFilter(.shadow(color: mark, radius: 6))
            c.fill(tubes, with: .color(mark))
        case .stardust, .paper: c.fill(Path(CGRect(x: s.left, y: r.y + 1, width: wide, height: max(0, r.height - 2))), with: .color(mark))
        }
    }

    /// 划掉的那一道；错的那一行用错色划两道。
    private func gash(_ c: GraphicsContext, _ r: QZRect, _ k: Double, direction: Double, isWrong: Bool, _ ink: QZTableInk) {
        guard k > 0.01 else { return }
        func run(_ offset: Double, _ tilt: Double, _ width: Double, _ color: Color, _ alpha: Double) {
            let line = path(QZTableShape.gash(look, r, k, direction: direction, offset: offset, tilt: tilt))
            c.stroke(line, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: width, lineCap: look == .survival ? .butt : .round))
        }
        let color = Color(isWrong ? ink.wrong : look == .stardust ? ink.mark : look == .cyber ? ink.wire : ink.text)
        if look == .survival {
            run(1.6, -5, 3, .white, skin.isLight ? 0.7 : 0.3)
            if isWrong { run(0, -5, 3.6, color, 1) } else { run(0, -5, 3.6, .black, 0.75) }
        } else { run(0, -5, isWrong ? 2.8 : look == .stardust ? 1.6 : 2.2, color, 0.88) }
        if isWrong || look == .stardust {
            run(look == .stardust ? 2.6 : 5, look == .stardust ? -4 : 6, isWrong ? 2.4 : 0.8, color, isWrong ? 0.88 : 0.6)
        }
    }

    /// 上面、下面还有：边上压暗一点，右边一小条说滚到哪了。
    private func edges(_ c: GraphicsContext, _ boxes: QZTableBoxes, _ ink: QZTableInk) {
        let l = layout, plate = Color(ink.plate), first = boxes.top + l.headHeight, foot = boxes.top + boxes.height
        func fade(_ y: Double, _ height: Double, from: Double, to: Double, _ alpha: Double) {
            guard alpha > 0 else { return }
            c.fill(Path(CGRect(x: l.x, y: y, width: l.width, height: height)),
                   with: .linearGradient(Gradient(colors: [plate.opacity(0), plate.opacity(alpha)]), startPoint: CGPoint(x: l.x, y: from), endPoint: CGPoint(x: l.x, y: to)))
        }
        fade(foot - 34, 34, from: foot - 34, to: foot, QZEase.clamp((l.most - board.scroll) / 24))
        fade(first, 26, from: first + 26, to: first, QZEase.clamp(board.scroll / 24))
        let bar = max(24, l.viewHeight * l.viewHeight / l.total)
        c.fill(Path(CGRect(x: l.x + l.width - 5, y: first + (l.viewHeight - bar) * (board.scroll / l.most), width: 2.5, height: bar)),
               with: .color(Color(look == .cyber ? ink.wire : ink.text).opacity(0.45)))
    }

    // MARK: 规则

    private func rules(_ canvas: GraphicsContext, _ ink: QZTableInk, _ alpha: Double) {
        guard alpha > 0 else { return }
        let l = layout, line = l.ruleLineHeight
        for i in l.rules.indices.sorted(by: { board.rules[$0].open < board.rules[$1].open }) {
            let rule = l.rules[i], state = board.rules[i], come = QZEase.clamp((board.shown - Double(i) * 0.05) * 4) * alpha
            let color = state.hot > 0.5 ? ink.wrong : ink.rule
            var y = board.ruleY(i)
            if l.isChips {
                // 一排编号；点开的那条接在下面
                var c = canvas
                c.opacity *= come
                let size = l.ruleSize + 1, middle = rule.x + rule.width / 2, wide = QZTableFont.measure(look)(rule.key, size, true)
                write(c, rule.key, size, bold: true, x: middle - wide / 2, y: y + 13, color)
                let most = max(state.open, state.hot)
                if most > 0.05 { c.fill(Path(CGRect(x: middle - 14, y: y + 26, width: 28 * most, height: 2)), with: .color(Color(color))) }
                if state.open < 0.02 { continue }
                y += 38
            }
            let lines = l.isChips || state.open > 0.5 || !l.isFolded ? rule.lines : [rule.short]
            if l.isFolded, state.open > 0.01 {
                var under = canvas
                under.opacity *= alpha * state.open
                under.addFilter(.shadow(color: .black.opacity(0.4), radius: 4))
                let tall = QZEase.mix(1, Double(rule.lines.count), state.open) * line + 7 + (l.isChips ? 3 : 0)
                under.fill(Path(CGRect(x: l.x - 2, y: y - 3, width: l.width + 4, height: tall)), with: .color(Color(skin.ground)))
            }
            var c = canvas
            c.opacity *= l.isChips ? come * state.open : come
            let left = l.x + 4 + l.keyWidth
            write(c, rule.key, l.ruleSize, bold: true, x: l.x + 4, y: y + line / 2, color)
            for (k, text) in lines.enumerated() { write(c, text, l.ruleSize, bold: state.hot > 0.5, x: left, y: y + (Double(k) + 0.5) * line, color) }
            guard state.hot > 0.02 else { continue }
            var marks = canvas
            marks.opacity *= l.isChips ? alpha * state.open : alpha
            for (k, text) in lines.enumerated() {
                let wide = QZTableFont.measure(look)(text, l.ruleSize, false) * state.hot
                marks.stroke(path(QZTableShape.underline(look, x: left, y: y + Double(k + 1) * line - 1, width: wide, seed: i + k)), with: .color(Color(ink.wrong)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
    }
}

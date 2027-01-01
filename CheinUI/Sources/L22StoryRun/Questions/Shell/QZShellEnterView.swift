import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 字变成题的那一秒。位置全部由 `QZEnter` 算，这里只画。
struct QZShellEnterView: View {
    let enter: QZEnter, start: Date, context: QZContext, font: (Double, Font.Weight) -> Font
    /// 倒着放：字从题里收回原处。
    var isReturning = false

    var body: some View {
        TimelineView(.animation) { line in
            Canvas { canvas, size in
                draw(canvas, size, after: max(0, line.date.timeIntervalSince(start)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ canvas: GraphicsContext, _ size: CGSize, after seconds: Double) {
        let look = context.look, t = QZGait.time(isReturning ? QZReturn.moment(seconds, enter.kind) : seconds, look)
        // 倒放时最后一帧一直留着，等故事里的字回来再一起收，中间不空
        let frame = isReturning ? QZReturn.frame(enter, at: min(seconds, QZReturn.seconds)) { QZGait.time($0, look) } : enter.frame(at: t)
        guard isReturning || frame.stage != .done else { return }
        var ctx = canvas
        ctx.opacity = QZGait.alpha(t, look)
        let shake = QZGait.shake(t, look)
        if shake > 0 { ctx.translateBy(x: Double.random(in: -0.5...0.5) * shake, y: Double.random(in: -0.5...0.5) * shake) }
        // 原型 shadowBlur 14 是两倍图上的，散开 3.5 点
        if QZGait.glows(look) { ctx.addFilter(.shadow(color: Color(context.skin.accent), radius: 3.5)) }
        ctx.drawLayer { layer in
            paint(layer, frame, size)
        }
    }

    private func paint(_ ctx: GraphicsContext, _ frame: QZEnterFrame, _ size: CGSize) {
        let ink = Color(context.skin.ink)
        for bar in frame.bars {
            ctx.fill(Path(rect(bar.rect)), with: .color(ink.opacity(bar.alpha)))
        }
        if let lens = frame.lens {
            let circle = Path(ellipseIn: CGRect(x: lens.x - lens.radius, y: lens.y - lens.radius, width: lens.radius * 2, height: lens.radius * 2))
            var outside = ctx
            var hole = Path(CGRect(origin: .zero, size: size))
            hole.addPath(circle)
            outside.clip(to: hole, style: FillStyle(eoFill: true))
            write(outside, frame.glyphs)
            var inside = ctx
            inside.clip(to: circle)
            inside.opacity *= lens.alpha
            inside.translateBy(x: lens.x, y: lens.y)
            inside.scaleBy(x: lens.zoom, y: lens.zoom)
            inside.translateBy(x: -lens.x, y: -lens.y)
            write(inside, enter.glyphs.indices.compactMap { i -> QZGlyphMark? in
                let g = enter.glyphs[i]
                guard hypot(g.x - lens.x, g.y - lens.y) < 80 else { return nil }
                return QZGlyphMark(index: i, x: g.x + g.width / 2, y: g.y - g.size * 0.36, scaleX: 1, scaleY: 1, angle: 0, alpha: g.alpha)
            })
            ctx.stroke(circle, with: .color(ink.opacity(lens.alpha)), lineWidth: 3)
        } else {
            write(ctx, frame.glyphs)
        }
        if let hole = frame.hole {
            ctx.stroke(Path(rect(hole.rect)), with: .color(ink.opacity(hole.alpha)), lineWidth: 1.4)
        }
        for stroke in frame.strokes {
            var path = Path()
            for (i, p) in stroke.points.enumerated() {
                if i == 0 { path.move(to: CGPoint(x: p.x, y: p.y)) } else { path.addLine(to: CGPoint(x: p.x, y: p.y)) }
            }
            ctx.stroke(path, with: .color(ink.opacity(stroke.alpha)), style: StrokeStyle(lineWidth: stroke.width, lineCap: .round, lineJoin: .round))
        }
    }

    private func write(_ ctx: GraphicsContext, _ marks: [QZGlyphMark]) {
        var ready: [String: GraphicsContext.ResolvedText] = [:]
        let box = CGSize(width: 400, height: 400), ink = context.look == .paper ? 1 : 0.86
        for mark in marks {
            let g = enter.glyphs[mark.index], key = "\(g.char)\(g.size)"
            let text = ready[key] ?? ctx.resolve(Text(g.char).font(font(g.size, .regular)).foregroundColor(Color(context.skin.ink)))
            ready[key] = text
            var c = ctx
            c.opacity *= mark.alpha * ink // 故事正文多深就多深，不然开头会跳一下
            c.translateBy(x: mark.x, y: mark.y)
            if mark.angle != 0 { c.rotate(by: .radians(mark.angle)) }
            c.scaleBy(x: mark.scaleX, y: mark.scaleY)
            c.draw(text, at: CGPoint(x: -g.width / 2, y: g.size * 0.36 - text.firstBaseline(in: box)), anchor: .topLeading)
        }
    }

    private func rect(_ r: QZRect) -> CGRect { CGRect(x: r.x, y: r.y, width: r.width, height: r.height) }
}

/// 没有字的位置时：题从句尾一圈一圈展开。
struct QZUnfoldShape: Shape {
    var center: CGPoint, radius: Double
    var animatableData: Double { get { radius } set { radius = newValue } }
    func path(in rect: CGRect) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

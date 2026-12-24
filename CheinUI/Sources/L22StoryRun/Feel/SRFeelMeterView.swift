import SwiftUI

private struct SRFeelIsDiceKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// 这一局开了掷骰：答错只由顶上那一颗演，题不抖。没开掷骰的照旧抖一下。
    var feelIsDice: Bool { get { self[SRFeelIsDiceKey.self] } set { self[SRFeelIsDiceKey.self] = newValue } }
}

#if canImport(UIKit)
import UIKit

/// 一颗实心的图形，加「HP 4/5」。按 390 宽的画面排，外面整个缩放。样子全从 `SRFeelMeter.pose` 来，自己不带动画。
struct SRFeelMeterView: View {
    let meter: SRFeelMeter, now: Double, name: String, look: DGLook, isLight: Bool, ink: Color
    /// 背后的底色：裂开的那一道填它，看着就是豁开了。
    let back: Color
    var reduced = false

    var body: some View {
        let pose = meter.pose(now: now, reduced: reduced), size = SRFeelMeterSize.self
        HStack(spacing: 0) {
            Color.clear.frame(width: CGFloat(size.box), height: CGFloat(size.box))
                .overlay(alignment: .topLeading) { figure(pose).frame(width: CGFloat(size.full), height: CGFloat(size.full)).offset(x: -21, y: -14.5) }
                .padding(.leading, -6).padding(.trailing, 3)
            Text(verbatim: size.short(name)).fixedSize()
            VStack(spacing: 0) { digit(pose.upper); digit(pose.lower) }
                .offset(y: CGFloat(pose.roll))
                .frame(height: CGFloat(size.line), alignment: .top)
                .clipped()
                .padding(.leading, CGFloat(size.gap))
            Text(verbatim: "/\(meter.most)").fixedSize()
        }
        .font(.system(size: CGFloat(size.font), weight: .bold).monospacedDigit())
        .foregroundStyle(ink)
        .frame(height: CGFloat(size.box))
        .fixedSize()
    }

    private func digit(_ n: Int) -> some View { Text(verbatim: "\(n)").fixedSize().frame(height: CGFloat(SRFeelMeterSize.line)) }

    /// 缩放的定点在图形的右边沿，往左长，不压字。
    private func figure(_ p: SRFeelMeter.Pose) -> some View {
        Canvas { context, _ in
            let pin = 57.0, half = SRFeelMeterSize.full / 2, center = CGPoint(x: pin - (pin - half) * p.scale, y: half), scale = p.scale * p.beat
            SRSolid.draw(context, meter.stat, at: center, size: SRFeelMeterSize.long, look: look, isLight: isLight, scale: scale, radians: p.degrees * .pi / 180, opacity: p.alpha)
            guard p.lit > 0.01 || p.gap > 0.01 else { return }
            let form = SRSolidTone.form(meter.stat), unit = SRFeelMeterSize.full / SRSolidTone.box * form.fit
            var g = context
            g.translateBy(x: center.x, y: center.y)
            g.rotate(by: .degrees(p.degrees))
            g.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            if p.lit > 0.01 {
                var l = g
                l.opacity = p.lit
                l.fill(SRDuelStatShape(stat: meter.stat).path(in: CGRect(x: -form.x * unit, y: -form.y * unit, width: 24 * unit, height: 24 * unit)), with: .color(Self.flash(meter.stat)))
            }
            if p.gap > 0.01 {
                g.scaleBy(x: CGFloat(p.gap), y: 1)
                g.fill(Path { path in
                    path.addLines(SRFeelMeter.crack.map { CGPoint(x: ($0.0 - form.x) * unit, y: ($0.1 - form.y) * unit) })
                    path.closeSubpath()
                }, with: .color(back))
            }
        }
    }
    private static func flash(_ stat: DGStat) -> Color { switch stat { case .hp: Color(duel: "#fff4ef"); case .stamina: Color(duel: "#fffbe8"); case .luck: Color(duel: "#effff6") } }
}

extension Color {
    /// 和这个颜色反着的那一头：亮的回黑，暗的回白。题面只给了字色时，拿它当背后的底色。
    var feelOpposite: (color: Color, isLight: Bool) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func line(_ v: CGFloat) -> Double { let c = Double(min(1, max(0, v))); return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let bright = 0.2126 * line(r) + 0.7152 * line(g) + 0.0722 * line(b)
        return (bright + 0.05) * (bright + 0.05) > 1.05 * 0.05 ? (.black, false) : (.white, true)
    }
}
#endif

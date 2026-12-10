import SwiftUI

/// Cover of an imported external game, after chein-design import.html v5 (`.rv` / `.gico.cover` / `CAT()`):
/// an orange-to-red 140° gradient tile with the cat mark. 132 pt on the result page (30 pt corners, red glow),
/// 38 pt in the 游戏 row (12 pt corners); sizes in between interpolate, so a flying cover morphs smoothly.
struct CYGameCoverArt: View {
    let size: CGFloat
    /// The result page's soft red glow under the tile.
    var glows = false

    private static let top = Color(red: 1, green: 0x9F / 255, blue: 0x0A / 255)       // #FF9F0A
    private static let bottom = Color(red: 1, green: 0x45 / 255, blue: 0x3A / 255)    // #FF453A
    private static let fur = Color(red: 1, green: 0xB3 / 255, blue: 0x40 / 255)       // #FFB340
    private static let ink = Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255) // #1C1C1E

    /// Corner radius: 12/38 for the row tile, 30/132 for the result tile, linear between.
    static func cornerRadius(_ size: CGFloat) -> CGFloat {
        let t = min(max((size - 38) / (132 - 38), 0), 1)
        return size * ((12.0 / 38) + ((30.0 / 132) - (12.0 / 38)) * t)
    }

    /// Cat mark: 30/38 of the row tile, 92/132 of the result tile.
    static func markSize(_ size: CGFloat) -> CGFloat {
        let t = min(max((size - 38) / (132 - 38), 0), 1)
        return size * ((30.0 / 38) + ((92.0 / 132) - (30.0 / 38)) * t)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius(size), style: .continuous)
        // CSS 140deg runs from top-left-ish to bottom-right-ish.
        shape
            .fill(LinearGradient(colors: [Self.top, Self.bottom], startPoint: UnitPoint(x: 0.18, y: 0), endPoint: UnitPoint(x: 0.82, y: 1)))
            .overlay { Self.cat.frame(width: Self.markSize(size), height: Self.markSize(size)) }
            .frame(width: size, height: size)
            .shadow(color: glows ? Self.bottom.opacity(0.28) : .clear, radius: glows ? 20 : 0, y: glows ? 18 : 0)
            .accessibilityHidden(true)
    }

    /// The prototype's 48 × 48 cat, drawn to fit its frame.
    static var cat: some View {
        Canvas { context, canvas in
            let k = min(canvas.width, canvas.height) / 48
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
            func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: (x - r) * k, y: (y - r) * k, width: 2 * r * k, height: 2 * r * k))
            }
            var ears = Path()
            ears.move(to: p(12, 20)); ears.addLine(to: p(11, 10)); ears.addLine(to: p(20, 16)); ears.closeSubpath()
            ears.move(to: p(36, 20)); ears.addLine(to: p(37, 10)); ears.addLine(to: p(28, 16)); ears.closeSubpath()
            context.fill(ears, with: .color(fur))
            context.fill(circle(24, 27, 13), with: .color(fur))
            context.fill(circle(19.5, 26, 2), with: .color(ink))
            context.fill(circle(28.5, 26, 2), with: .color(ink))
            var mouth = Path()
            mouth.move(to: p(21.5, 31.5)); mouth.addQuadCurve(to: p(26.5, 31.5), control: p(24, 33.5))
            context.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 1.8 * k, lineCap: .round))
        }
    }
}

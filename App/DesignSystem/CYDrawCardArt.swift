import SwiftUI

/// The draw-card face picture (MP `pages/playkit/components/playkit-random/art.js` `artSvg(i)`), drawn natively.
/// It is the card's only "face": stacked cards are told apart by it, so the three accent colours rotate by card
/// position and the same position always gets the same picture. Coordinates are the MP's 230 × 200 viewBox.
struct CYDrawCardArt: View {
    let index: Int

    /// MP `PALETTE` (green, yellow, red, blue) and the black outline `K`; fixed game-art colours, not theme tokens.
    static let palette: [Color] = [CYRGB(hex: 0x34A853).swiftUIColor, CYRGB(hex: 0xF7B326).swiftUIColor,
                                   CYRGB(hex: 0xDD363C).swiftUIColor, CYRGB(hex: 0x0B6ADC).swiftUIColor]
    static let ink = CYRGB(hex: 0x111111).swiftUIColor
    static let paper = CYRGB(hex: 0xFBFBFB).swiftUIColor

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 230, size.height / 200)
            context.translateBy(x: (size.width - 230 * scale) / 2, y: (size.height - 200 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            let n = max(0, index)
            let a1 = Self.palette[n % 4], a2 = Self.palette[(n + 1) % 4], a3 = Self.palette[(n + 2) % 4]
            let stroke = StrokeStyle(lineWidth: 2.4)
            func shape(_ path: Path, _ fill: Color) {
                context.fill(path, with: .color(fill))
                context.stroke(path, with: .color(Self.ink), style: stroke)
            }
            // Left half-disc: M62 30 a52 52 0 0 0 0 104 Z.
            var half = Path()
            half.move(to: CGPoint(x: 62, y: 30))
            half.addRelativeArc(center: CGPoint(x: 62, y: 82), radius: 52, startAngle: .degrees(-90), delta: .degrees(-180))
            half.closeSubpath()
            shape(half, a1)
            // Triangle: M156 26 214 42 168 88Z.
            var triangle = Path()
            triangle.move(to: CGPoint(x: 156, y: 26))
            triangle.addLine(to: CGPoint(x: 214, y: 42))
            triangle.addLine(to: CGPoint(x: 168, y: 88))
            triangle.closeSubpath()
            shape(triangle, a2)
            // Circle (58, 162) r 28.
            shape(Path(ellipseIn: CGRect(x: 30, y: 134, width: 56, height: 56)), a3)
            // Square 48 × 48 at (162, 132), rx 3, rotated −8° about (186, 156).
            let square = Path(roundedRect: CGRect(x: 162, y: 132, width: 48, height: 48), cornerRadius: 3)
                .applying(CGAffineTransform(translationX: -186, y: -156)
                    .concatenating(CGAffineTransform(rotationAngle: -8 * .pi / 180))
                    .concatenating(CGAffineTransform(translationX: 186, y: 156)))
            shape(square, a1)
            // MP `win(58, 34, 116, 132, inner)`: shadow, window, title bar, three dots.
            context.fill(Path(roundedRect: CGRect(x: 62, y: 40, width: 116, height: 132), cornerRadius: 4), with: .color(Self.ink))
            shape(Path(roundedRect: CGRect(x: 58, y: 34, width: 116, height: 132), cornerRadius: 4), Self.paper)
            var bar = Path(); bar.move(to: CGPoint(x: 58, y: 47)); bar.addLine(to: CGPoint(x: 174, y: 47))
            context.stroke(bar, with: .color(Self.ink), style: stroke)
            for (offset, colour) in [(7.0, Self.palette[2]), (15.0, Self.palette[1]), (23.0, Self.palette[0])] {
                context.fill(Path(ellipseIn: CGRect(x: 58 + offset - 2.4, y: 40.5 - 2.4, width: 4.8, height: 4.8)), with: .color(colour))
            }
            // Inner: circle (116, 78) r 16, then the "< — >" strokes.
            shape(Path(ellipseIn: CGRect(x: 100, y: 62, width: 32, height: 32)), a2)
            var marks = Path()
            marks.move(to: CGPoint(x: 96, y: 116)); marks.addLine(to: CGPoint(x: 136, y: 116))
            marks.move(to: CGPoint(x: 78, y: 106)); marks.addLine(to: CGPoint(x: 68, y: 116)); marks.addLine(to: CGPoint(x: 78, y: 126))
            marks.move(to: CGPoint(x: 154, y: 106)); marks.addLine(to: CGPoint(x: 164, y: 116)); marks.addLine(to: CGPoint(x: 154, y: 126))
            context.stroke(marks, with: .color(Self.ink), style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))
        }
        .aspectRatio(230.0 / 200.0, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

import SwiftUI
import CheinDesign
import CheinAssets

/// Prototype location marker (`ic('pin')`): a filled teardrop with a round hole — not SF `mappin`
/// (ball on a needle), which is what the native screens showed in the 12-13 comparison shots.
struct L01APinShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w: CGFloat = min(rect.width, rect.height * 0.75)
        let r: CGFloat = w / 2
        let cx: CGFloat = rect.midX
        let cy: CGFloat = rect.minY + r
        let tip = CGPoint(x: cx, y: rect.minY + w / 0.75)
        var p = Path()
        p.move(to: tip)
        p.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(140), endAngle: .degrees(40), clockwise: false)
        p.closeSubpath()
        let hole: CGFloat = r * 0.42
        p.addEllipse(in: CGRect(x: cx - hole, y: cy - hole, width: hole * 2, height: hole * 2))
        return p
    }
}

/// Text-sized pin glyph; scales with the surrounding font like an SF symbol would.
struct L01APin: View {
    var style: CheinTextStyle = .footnote
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    private var height: CGFloat {
        switch style {
        case .caption: return 11
        case .footnote: return 13
        case .subhead: return 14
        case .body: return 16
        default: return 18
        }
    }

    var body: some View {
        L01APinShape()
            .fill(style: FillStyle(eoFill: true))
            .frame(width: height * 0.75 * unit, height: height * unit)
            .accessibilityHidden(true)
    }
}

/// Prototype `.pcard .pb`: four stacked backdrop blurs over the bottom 58 % of an image card, each masked
/// lower than the last (6/6/6/20 px). SwiftUI has no backdrop-filter, so the card's own picture is drawn again
/// blurred and masked the same way — visually identical because the picture is the only thing behind it.
struct L01APictureBlur: View {
    let picture: String

    private func band(_ from: CGFloat, _ to: CGFloat) -> LinearGradient {
        // `.pb` covers the bottom 58 %; its mask stops are relative to that band.
        let top: CGFloat = 0.42
        let span: CGFloat = 0.58
        return LinearGradient(
            stops: [
                .init(color: Color.clear, location: top + span * from),
                .init(color: CheinColor.ground, location: top + span * to)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        ZStack {
            CheinPicture(picture)
                .blur(radius: 6, opaque: true)
                .mask(band(0, 0.3))
            CheinPicture(picture)
                .blur(radius: 12, opaque: true)
                .mask(band(0.45, 0.75))
            CheinPicture(picture)
                .blur(radius: 20, opaque: true)
                .mask(band(0.65, 0.95))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The prototype's 帖文 mark (`sv('mark')` in threads.js, also the dock's 帖文 icon): a Threads-style "@"
/// stroked at 2/24 with round caps. Transcribed from the SVG path (24 × 24 view box).
struct L01AThreadsMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s: CGFloat = min(rect.width, rect.height) / 24
        let ox: CGFloat = rect.midX - 12 * s
        let oy: CGFloat = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        // inner "a"
        path.move(to: p(16.6, 11.4))
        path.addCurve(to: p(11.7, 6.4), control1: p(16.3, 8.1), control2: p(14.4, 6.4))
        path.addCurve(to: p(6.8, 12.0), control1: p(8.7, 6.4), control2: p(6.8, 8.6))
        path.addCurve(to: p(11.8, 17.6), control1: p(6.8, 15.4), control2: p(8.7, 17.6))
        path.addCurve(to: p(16.0, 15.0), control1: p(14.0, 17.6), control2: p(15.4, 16.6))
        path.addCurve(to: p(13.2, 11.4), control1: p(16.6, 13.3), control2: p(15.7, 11.4))
        path.addCurve(to: p(10.2, 13.6), control1: p(11.2, 11.4), control2: p(10.2, 12.4))
        path.addCurve(to: p(12.2, 15.4), control1: p(10.2, 14.7), control2: p(11.1, 15.4))
        path.addCurve(to: p(14.8, 12.0), control1: p(13.8, 15.4), control2: p(14.8, 14.1))
        path.addLine(to: p(14.8, 9.0))
        // outer ring, open at the upper right
        path.move(to: p(19.5, 12))
        path.addCurve(to: p(12, 19.8), control1: p(19.5, 16.4), control2: p(16.5, 19.8))
        path.addCurve(to: p(4.5, 12), control1: p(7.5, 19.8), control2: p(4.5, 16.4))
        path.addCurve(to: p(12, 4.2), control1: p(4.5, 7.6), control2: p(7.5, 4.2))
        path.addCurve(to: p(18.6, 8.2), control1: p(15.1, 4.2), control2: p(17.4, 5.7))
        return path
    }
}

/// The mark at a given point size, stroked like the prototype (2 / 24 of the box).
struct L01AThreadsMark: View {
    var size: CGFloat = 17

    var body: some View {
        L01AThreadsMarkShape()
            .stroke(style: StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// `.amb > i` with no picture (proto.css:99): the default wash behind every non-photo screen — a cool blue glow
/// from the top-left, a warm one top-right and a faint one from below, on #0A0A0B.
struct L01ADefaultAmbient: View {
    var body: some View {
        GeometryReader { geo in
            let w: CGFloat = geo.size.width
            let h: CGFloat = geo.size.height
            ZStack {
                CheinColor.ground
                RadialGradient(
                    colors: [Color(red: 92 / 255, green: 104 / 255, blue: 150 / 255).opacity(0.30), Color.clear],
                    center: .topLeading,
                    startRadius: 0,
                    endRadius: max(w * 1.2, h * 0.55) * 0.62
                )
                RadialGradient(
                    colors: [Color(red: 160 / 255, green: 118 / 255, blue: 84 / 255).opacity(0.24), Color.clear],
                    center: UnitPoint(x: 1, y: 0.06),
                    startRadius: 0,
                    endRadius: max(w * 0.9, h * 0.45) * 0.6
                )
                RadialGradient(
                    colors: [Color(red: 70 / 255, green: 80 / 255, blue: 104 / 255).opacity(0.22), Color.clear],
                    center: UnitPoint(x: 0.5, y: 1.05),
                    startRadius: 0,
                    endRadius: max(w * 1.1, h * 0.5) * 0.7
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

import SwiftUI
import CheinDesign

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

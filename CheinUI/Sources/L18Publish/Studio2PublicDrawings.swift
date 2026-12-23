import CheinDesign
import SwiftUI

// studio2-public drawings, from the same numbers as the HTML (`ring` and `crowd` in zz-studio2-public.js).

/// 30 ticks, one a day, on a 200-unit square: each from y 7 to y 24, turned 12° apart. The first `on` ticks are bright.
struct Studio2PublicRing: View {
    var on: Int
    var bright: Color
    var dim: Color
    /// Stroke width in the 200-unit drawing (4.4 on the pass, 7 on the small tile).
    var width: CGFloat = 4.4

    var body: some View {
        Canvas { ctx, size in
            let side = min(size.width, size.height)
            let k = side / 200
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            var lit = Path(), unlit = Path()
            for i in 0..<Studio2PublicLogic.days {
                let a = Double(i) * 12 * .pi / 180
                let (s, c) = (sin(a), cos(a))
                // Point (100, y) turned by `a` around (100, 100): x = 100 + (100 − y)·sin a, y' = 100 − (100 − y)·cos a.
                func p(_ y: CGFloat) -> CGPoint {
                    let r = (100 - y) * k
                    return CGPoint(x: centre.x + r * s, y: centre.y - r * c)
                }
                if i < on {
                    lit.move(to: p(7)); lit.addLine(to: p(24))
                } else {
                    unlit.move(to: p(7)); unlit.addLine(to: p(24))
                }
            }
            let style = StrokeStyle(lineWidth: width * k, lineCap: .round)
            ctx.stroke(unlit, with: .color(dim), style: style)
            ctx.stroke(lit, with: .color(bright), style: style)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// 100 team leaders around you, the nearest first: a sunflower layout, so any share is an even disc.
/// Dot i sits at radius 9.35·√(i + 0.6) and angle i·2.399963 on a 200-unit square; dots are 6.5 units, off dots at 0.62.
enum Studio2PublicCrowd {
    static let points: [CGPoint] = (0..<100).map { i in
        let r = 9.35 * (Double(i) + 0.6).squareRoot(), a = Double(i) * 2.399963
        return CGPoint(x: 100 + r * cos(a), y: 100 + r * sin(a))
    }
    static let radius: CGFloat = 6.5
    static let offScale: CGFloat = 0.62
}

/// The lit (`on`) or unlit dots for a share. The share animates: dot i grows as the share passes i.
struct Studio2PublicCrowdShape: Shape {
    var share: Double
    var on: Bool

    var animatableData: Double {
        get { share }
        set { share = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let k = side / 200
        let origin = CGPoint(x: rect.midX - side / 2, y: rect.midY - side / 2)
        var path = Path()
        for (i, p) in Studio2PublicCrowd.points.enumerated() {
            let f = min(1, max(0, share - Double(i)))
            if on ? f <= 0 : f >= 1 { continue }
            let scale = on ? Studio2PublicCrowd.offScale + (1 - Studio2PublicCrowd.offScale) * f : Studio2PublicCrowd.offScale
            let r = Studio2PublicCrowd.radius * scale * k
            let c = CGPoint(x: origin.x + p.x * k, y: origin.y + p.y * k)
            path.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        }
        return path
    }
}

/// The disc and the number. For VoiceOver they are one element: 每 100 个队长里 10 个看得到.
struct Studio2PublicWhoDisc: View {
    var share: Int
    var english: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .largeTitle) private var disc: CGFloat = 236

    init(share: Int, english: Bool) {
        self.share = share
        self.english = english
    }

    private var motion: Animation? { reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.75) }

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            ZStack {
                Studio2PublicCrowdShape(share: Double(share), on: false)
                    .fill(palette.systemFillStrong)
                Studio2PublicCrowdShape(share: Double(share), on: true)
                    .fill(palette.textPrimary)
            }
            .frame(width: min(disc, 300), height: min(disc, 300))
            .animation(motion, value: share)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) { number; unit }
                VStack(spacing: 2) { number; unit }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(english ? "\(share) of every 100 team leaders can see it" : "每 100 个队长里 \(share) 个看得到")
    }

    private var number: some View {
        Text(verbatim: "\(share)%")
            .font(.chein(.largeTitle, weight: .heavy))
            .foregroundStyle(palette.textPrimary)
            .monospacedDigit()
            .contentTransition(reduceMotion ? .identity : .numericText(value: Double(share)))
            .animation(motion, value: share)
    }

    private var unit: some View {
        Text(english ? "Reach" : "公开范围")
            .font(.chein(.subhead))
            .foregroundStyle(palette.textSecondary)
    }
}

import SwiftUI

// studio2-results · the road. One Shape whose widths animate together, so changing the version morphs the whole
// road in one motion. The vertical stops come from the real row frames, so the road follows rows that grow with
// Dynamic Type. Decorative: VoiceOver reads each row instead.

/// A fixed-length list of numbers that SwiftUI can interpolate.
public struct Studio2ResultsWidths: VectorArithmetic, Sendable {
    public var values: [Double]

    public init(_ values: [Double]) {
        self.values = values
    }

    public static var zero: Studio2ResultsWidths { Studio2ResultsWidths([]) }

    public static func + (lhs: Studio2ResultsWidths, rhs: Studio2ResultsWidths) -> Studio2ResultsWidths {
        let n = max(lhs.values.count, rhs.values.count)
        return Studio2ResultsWidths((0..<n).map { lhs[$0] + rhs[$0] })
    }

    public static func - (lhs: Studio2ResultsWidths, rhs: Studio2ResultsWidths) -> Studio2ResultsWidths {
        let n = max(lhs.values.count, rhs.values.count)
        return Studio2ResultsWidths((0..<n).map { lhs[$0] - rhs[$0] })
    }

    public mutating func scale(by rhs: Double) {
        values = values.map { $0 * rhs }
    }

    public var magnitudeSquared: Double {
        values.reduce(0) { $0 + $1 * $1 }
    }

    /// Missing entries read as 0, so lists of different lengths still add up.
    public subscript(_ i: Int) -> Double {
        i < values.count ? values[i] : 0
    }
}

/// The black road: `widths` are parts of the column width (start, each chapter, finish); `stops` are the vertical
/// centres of the same rows in the shape's own space, plus the card height last.
struct Studio2ResultsRoadShape: Shape {
    var widths: Studio2ResultsWidths
    var stops: [CGFloat]

    var animatableData: Studio2ResultsWidths {
        get { widths }
        set { widths = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // stops: [start mid, chapter mids…, finish mid, height]; widths: [start, chapters…, finish]
        let n = widths.values.count
        guard n >= 2, stops.count == n + 1 else { return Path() }
        let height = stops[n]
        let column = rect.width
        let w = { (i: Int) -> CGFloat in CGFloat(widths[i]) * column }
        // Knots: each row holds its width for 30 pt around its centre; the start and finish run to the card edges.
        var knots: [(y: CGFloat, w: CGFloat)] = [(0, w(0)), (stops[0], w(0))]
        for i in 1..<(n - 1) {
            knots.append((stops[i] - 15, w(i)))
            knots.append((stops[i] + 15, w(i)))
        }
        knots.append((stops[n - 1], w(n - 1)))
        knots.append((height, w(n - 1)))

        let cx = rect.midX
        var path = Path()
        // Left edge down, right edge up; smooth S-curves between knots (the HTML's strand()).
        path.move(to: CGPoint(x: cx - knots[0].w / 2, y: knots[0].y))
        for k in 1..<knots.count {
            let a = knots[k - 1], b = knots[k], m = (a.y + b.y) / 2
            path.addCurve(to: CGPoint(x: cx - b.w / 2, y: b.y),
                          control1: CGPoint(x: cx - a.w / 2, y: m),
                          control2: CGPoint(x: cx - b.w / 2, y: m))
        }
        path.addLine(to: CGPoint(x: cx + knots[knots.count - 1].w / 2, y: knots[knots.count - 1].y))
        for k in stride(from: knots.count - 2, through: 0, by: -1) {
            let a = knots[k + 1], b = knots[k], m = (a.y + b.y) / 2
            path.addCurve(to: CGPoint(x: cx + b.w / 2, y: b.y),
                          control1: CGPoint(x: cx + a.w / 2, y: m),
                          control2: CGPoint(x: cx + b.w / 2, y: m))
        }
        path.closeSubpath()
        return path
    }
}

/// The dotted centre line under the road: what a pending stretch shows.
struct Studio2ResultsDottedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

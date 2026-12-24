import SRCore
import SwiftUI

/// 心、闪电、星，照网页 STAT_IC 的 24×24 路径。
struct StoryVitalGlyph: Shape {
    let vital: StatKind

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch vital {
        case .hp:
            path.move(to: CGPoint(x: 12, y: 20.5))
            path.addCurve(to: CGPoint(x: 4.5, y: 10.3), control1: CGPoint(x: 12, y: 20.5), control2: CGPoint(x: 4.5, y: 15.9))
            path.addArc(center: CGPoint(x: 8.797, y: 10.469), radius: 4.3, startAngle: .degrees(182.25), endAngle: .degrees(318.15), clockwise: false)
            path.addArc(center: CGPoint(x: 15.203, y: 10.469), radius: 4.3, startAngle: .degrees(221.85), endAngle: .degrees(357.75), clockwise: false)
            path.addCurve(to: CGPoint(x: 12, y: 20.5), control1: CGPoint(x: 19.5, y: 15.9), control2: CGPoint(x: 12, y: 20.5))
        case .sta:
            path.addLines([(13.5, 2.5), (5, 13.5), (10.5, 13.5), (9.5, 21.5), (19, 10), (13, 10)].map { CGPoint(x: $0.0, y: $0.1) })
        case .luck:
            path.addLines([(12, 3), (14.4, 8.6), (20.5, 9.2), (15.9, 13.2), (17.3, 19.2), (12, 16), (6.7, 19.2), (8.1, 13.2), (3.5, 9.2), (9.6, 8.6)].map { CGPoint(x: $0.0, y: $0.1) })
        }
        path.closeSubpath()
        let size = min(rect.width, rect.height) / 24
        return path.applying(CGAffineTransform(translationX: rect.midX - 12 * size, y: rect.midY - 12 * size).scaledBy(x: size, y: size))
    }
}

import SwiftUI

/// The prototype's location marker (`ic('pin')`, proto.js): a filled drop with a round hole, not SF `mappin` (a ball
/// on a needle). Drawn even-odd, so the hole shows what is behind.
public struct CheinPinShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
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

/// The drop pin at the size of a text style (11 caption, 13 footnote, 14 subhead, 16 body, 18 larger), growing with
/// Dynamic Type like a symbol in that text. Takes the foreground style; decoration, hidden from VoiceOver.
public struct CheinPin: View {
    private let style: CheinTextStyle
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    public init(style: CheinTextStyle = .footnote) {
        self.style = style
    }

    /// The drop's height in points at the default text size.
    public static func height(_ style: CheinTextStyle) -> CGFloat {
        switch style {
        case .caption: return 11
        case .footnote: return 13
        case .subhead: return 14
        case .body: return 16
        default: return 18
        }
    }

    public var body: some View {
        let height = Self.height(style)
        CheinPinShape()
            .fill(style: FillStyle(eoFill: true))
            .frame(width: height * 0.75 * unit, height: height * unit)
            .accessibilityHidden(true)
    }
}

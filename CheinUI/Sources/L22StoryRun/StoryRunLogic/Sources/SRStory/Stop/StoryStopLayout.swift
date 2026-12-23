import Foundation
import SRCore

/// 卡片的尺寸，照原型 `.nx`：小地图 150 高，字从地图下沿往上 26 点开始，左右 18。
public struct StoryStopLayout: Equatable, Sendable {
    public static let mapHeight: CGFloat = 150
    public static let overlap: CGFloat = 26
    public static let inset: CGFloat = 18
    public static let minimumHit: CGFloat = 44

    public let width: CGFloat
    /// 系统字号相对默认的倍数。
    public let scale: CGFloat
    public let hasMap: Bool

    public init(width: CGFloat, scale: CGFloat, hasMap: Bool) {
        self.width = max(0, width); self.scale = max(0.5, scale); self.hasMap = hasMap
    }

    /// 点了打开地图的那一块；没有地图就没有这一块。
    public var mapArea: CGRect? {
        hasMap ? CGRect(x: 0, y: 0, width: width, height: Self.mapHeight - Self.overlap) : nil
    }
    /// 点了打开这一站的那一块从哪里开始，正好接着地图那块，不重叠。
    public var bodyTop: CGFloat { mapArea?.maxY ?? 0 }
    /// 没有地图时，字离卡片上沿的距离。
    public var bodyPadding: CGFloat { hasMap ? 2 : Self.inset }

    /// 字宽估算（偏宽）：中日韩一字一个字号，其余按 0.62。
    public static func textWidth(_ text: String, size: CGFloat, scale: CGFloat) -> CGFloat {
        text.unicodeScalars.reduce(0) { $0 + ($1.value >= 0x2E80 ? 1 : 0.62) } * size * scale
    }

    /// 「到了」和「怎么走」一行放不下时上下排。
    public func stacks(action: String, aside: String) -> Bool {
        let pill = Self.textWidth(action, size: 15, scale: scale) + 36
        let link = max(Self.minimumHit, Self.textWidth(aside, size: 15, scale: scale) + 12)
        return pill + 12 + link > width - Self.inset * 2
    }
    /// 字号放大后，物件图让位给字。
    public var showsObjectBeside: Bool { scale < 1.6 && width >= 300 }
}

/// 四套主题里卡片各自的样子。颜色只写比例，真正的颜色在 `StoryStopPaint`。
public struct StoryStopSurface: Equatable, Sendable {
    public enum Edge: Equatable, Sendable { case none, hairline, accent }
    public let radius: CGFloat
    /// 底色有多实。
    public let ground: Double
    /// 底色上再罩一层多少的字色。
    public let wash: Double
    public let edge: Edge
    public let shadow: CGFloat

    public static func of(_ look: Look) -> StoryStopSurface {
        switch look {
        case .stardust: .init(radius: 26, ground: 1, wash: 0, edge: .none, shadow: 0)
        case .paper: .init(radius: 4, ground: 1, wash: 0.05, edge: .hairline, shadow: 17)
        case .survival: .init(radius: 6, ground: 0.72, wash: 0, edge: .none, shadow: 0)
        case .cyber: .init(radius: 0, ground: 0.82, wash: 0, edge: .none, shadow: 0)
        }
    }
}

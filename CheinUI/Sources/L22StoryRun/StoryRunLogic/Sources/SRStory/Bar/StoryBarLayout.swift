import Foundation

/// 顶栏第一行的尺寸。界面直接用这些数；测试用同一份数核对各种宽度和字号下不重叠。
/// 和系统的栏一样，字长到 xxxLarge 为止，再大的字号用长按放大看。
public struct StoryBarLayout: Equatable, Sendable {
    public static let side = 16.0, hit = 44.0, gap = 8.0, above = 4.0
    /// 标题离返回那一格多远；看得见的地方隔 6。
    public static let titleGap = 5.0
    public static let mostScale = 1.4
    static let title = 14.5

    public var scale: Double
    public init(scale: Double) { self.scale = min(Self.mostScale, max(0.8, scale)) }

    public var titleSize: Double { Self.title * scale }

    public struct Span: Equatable, Sendable {
        public var x: Double, width: Double
        public var end: Double { x + width }
    }

    /// 返回那一格，和标题能占的地方：一直到右边，放不下就截断。
    public func plan(width: Double) -> (back: Span, title: Span) {
        let back = Span(x: Self.side - 1, width: Self.hit), x = back.end + Self.titleGap
        return (back, Span(x: x, width: max(0, width - Self.side - x)))
    }
}

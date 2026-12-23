import Foundation
import SRCore

/// 顶栏一行的尺寸。界面直接用这些数；测试用同一份数核对各种宽度和字号下不重叠。
/// 和系统的栏一样，字长到 xxxLarge 为止，再大的字号用长按放大看。
public struct StoryBarLayout: Equatable, Sendable {
    public static let side = 16.0, hit = 44.0, gap = 8.0, above = 4.0, below = 4.0
    /// 中间放得下这么宽才写标题，放不下只留菜单图标。
    public static let titleLeast = 96.0
    public static let mostScale = 1.4
    /// 三个数照网页 .stats：外面一颗 40 高、里面三小颗 30 高，外边距 5、相隔 6；小颗左 7 右 9，图形和数字隔 4。
    public static let vitalsHeight = 40.0, cellHeight = 30.0, cellLead = 7.0, cellTrail = 9.0
    static let pad = 5.0, between = 6.0, glyphGap = 4.0
    static let font = 15.0, glyph = 15.0, menuFont = 14.5
    /// 图形最多放大到这么多，省下的宽让给标题。
    static let mostGlyph = 1.1
    /// 等宽数字一位约占字号的多少，取宽的一头。
    static let digit = 0.66

    public var scale: Double
    public init(scale: Double) { self.scale = min(Self.mostScale, max(0.8, scale)) }

    public var fontSize: Double { Self.font * scale }
    public var glyphSize: Double { Self.glyph * min(Self.mostGlyph, scale) }
    public var padding: Double { Self.pad }
    public var spacing: Double { Self.between }
    public var glyphSpacing: Double { Self.glyphGap }
    public var titleSize: Double { Self.menuFont * scale }

    public func vitalsWidth(_ vitals: RunStats) -> Double {
        let each = StatKind.allCases.map { Self.cellLead + Self.cellTrail + glyphSize + Self.glyphGap + Double(String(vitals[$0]).count) * fontSize * Self.digit }
        return max(Self.hit, Self.pad * 2 + each.reduce(0, +) + Self.between * Double(each.count - 1))
    }

    public struct Span: Equatable, Sendable {
        public var x: Double, width: Double
        public var end: Double { x + width }
    }

    public struct Plan: Equatable, Sendable {
        public var back: Span, menu: Span, vitals: Span?
        public var showsTitle: Bool
        public var height: Double
    }

    /// 从左到右：返回、标题（菜单）、三个数。三个数贴右边；没有掷骰时标题一直到右边。
    public func plan(width: Double, vitals: RunStats?) -> Plan {
        let back = Span(x: Self.side, width: Self.hit)
        let right = width - Self.side
        let numbers = vitals.map { (v: RunStats) -> Span in
            let w = vitalsWidth(v)
            return Span(x: right - w, width: w)
        }
        let start = back.end + Self.gap
        let room = (numbers.map { $0.x - Self.gap } ?? right) - start
        let title = room >= Self.titleLeast
        return Plan(back: back, menu: Span(x: start, width: title ? room : Self.hit), vitals: numbers, showsTitle: title, height: Self.hit)
    }
}

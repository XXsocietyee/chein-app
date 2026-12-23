import Foundation
import SRCore

/// 结局一页各块占多高。网页一屏 844，这里按实际屏高同比放缩。照 echo.css 的 `.ec-solo` `.ec-last` `.ec-way.is-fin`。
public struct StoryEndingLayout: Equatable, Sendable {
    public static let web = 844.0
    /// 「收下纪念」那行字的点按高。
    public static let keepHeight = 44.0
    public var height: Double
    public init(height: Double) { self.height = max(1, height) }
    private var k: Double { height / Self.web }

    /// 那句话单独占的一屏；减弱动态时矮一点，下面的字先露出来。
    public func solo(still: Bool) -> Double { (still ? 640 : 844) * k }
    /// 写字的地方有多高，和它比正中往上提多少。
    public var ink: Double { 330 * k }
    public var lift: Double { 60 * k }
    /// 看着那句话时，顶栏和宠物让开；往下滑过这么远再回来。
    public var quiet: Double { 330 * k }

    /// 最后几行：上面空多少、自己至少多高（字在里面居中）、下面隔多远是「收下纪念」、它下面再空多少。
    public var tailAbove: Double { 150 * k }
    public var tail: Double { 444 * k }
    public var tailBelow: Double { 72 * k }
    public var keepBelow: Double { 212 * k }

    /// 「收下纪念」升上来多少，0 到 1：刚露头是 0，滑到底正好是 1。`top` 是它离可见区顶上多远。
    public func progress(top: Double) -> Double {
        let from = height - 40 * k, rest = height - keepBelow - Self.keepHeight
        return min(1, max(0, (from - top) / max(1, from - rest)))
    }
    public static let rise = 46.0
    public static func opacity(_ p: Double) -> Double { 0.1 + p * 0.9 }
}

public extension StoryEndingShape {
    /// 第 i 行的行高是字号的几倍。
    func lead(_ i: Int) -> Double { i == count - 1 ? 1.6 : 1.75 }
    /// 圆满版末句下面还有一行的空，所以整块比正中高一点。
    var under: Double { centered ? 34 : 0 }
}

/// 最后几行里的一句，断好行以后换成显字用的那一份。
public enum StoryEndingLine {
    /// `width` 是一个字在这个字号下多宽（没算字距）。
    public static func plan(rows: [String], tracking: Double, lineHeight: Double, width: (Character) -> Double) -> StoryTextPlan {
        var chars: [Character] = [], lines: [StoryTextLine] = []
        for row in rows {
            let from = chars.count
            var edges = [0.0]
            for c in row { chars.append(c); edges.append(edges[edges.count - 1] + width(c) + tracking) }
            lines.append(StoryTextLine(range: from..<chars.count, edges: edges))
        }
        return StoryTextPlan(chars: chars, lines: lines, lineHeight: lineHeight)
    }
}

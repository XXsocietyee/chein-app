import Foundation
import SRCore

/// 支线那一行轮到时自己示范：线从左到右亮一遍，箭头往前一探。五秒没动再来一次，之后不催。
public enum StorySideDemo {
    public static let length = 1.2, idle = 5.0
    /// 两次示范都做完要多久。
    public static let total = length * 2 + idle

    public struct Frame: Equatable, Sendable {
        public var arrow: Double        // 箭头往前几点
        public var sweep: Double?       // 亮到线的几分之几；nil 是没在示范
        public static let rest = Frame(arrow: 0, sweep: nil)
    }

    /// `t`：轮到它以后过了多少秒；nil 是还没轮到。
    public static func frame(at t: Double?) -> Frame {
        guard let t, t >= 0 else { return .rest }
        for start in [0, length + idle] where t >= start && t < start + length {
            let u = (t - start) / length
            return Frame(arrow: 5 * sin(.pi * u), sweep: u)
        }
        return .rest
    }

    public static func isOver(at t: Double) -> Bool { t >= total }
}

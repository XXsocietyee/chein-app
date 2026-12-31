import Foundation
import SRCore

/// 走完一站，那一枚从屏幕中间落下，停一停，缩进背包。照网页 `stampIssue`：两段都是弹簧。
public enum StoryStampFlight {
    /// 做完以后等 1.3 秒才来，和那一站收起来错开。
    public static let wait = 1.3
    public static let leave = 1.95, end = 2.75
    /// 减弱动态：原地出现，停 1.4 秒就走。
    public static let still = 1.4

    public struct Pose: Equatable, Sendable {
        public var x = 0.0, y = 0.0, turn = 0.0, scale = 1.0, opacity = 1.0
        public init(x: Double = 0, y: Double = 0, turn: Double = 0, scale: Double = 1, opacity: Double = 1) {
            self.x = x; self.y = y; self.turn = turn; self.scale = scale; self.opacity = opacity
        }
    }

    /// `dx`、`dy`：从中间到背包有多远。
    public static func pose(at t: Double, dx: Double, dy: Double) -> Pose {
        if t < leave {
            let q = spring(max(0, t), stiffness: 240, damping: 15)
            return Pose(y: (1 - q) * -60, turn: -8 + q * 5, scale: 1.35 - 0.35 * q, opacity: min(1, max(0, q * 2)))
        }
        let q = spring(t - leave, stiffness: 190, damping: 22)
        return Pose(x: dx * q, y: dy * q, turn: -3 + q * 14, scale: max(0.05, 1 - 0.86 * q), opacity: min(1, max(0, 1 - max(0, q - 0.75) * 4)))
    }

    /// 从 0 弹到 1，质量 1，欠阻尼。
    static func spring(_ t: Double, stiffness k: Double, damping c: Double) -> Double {
        let a = c / 2, w = (k - a * a).squareRoot()
        return 1 - exp(-a * t) * (cos(w * t) + a / w * sin(w * t))
    }
}

/// 前后两份一比，新走完的站才发一枚；第一次读到、换了一局，只记住不发。
public struct StoryStampGains: Equatable, Sendable {
    public private(set) var queue: [StoryStamp] = []
    private var scope: String?, seen: Set<Int> = []
    public init() {}
    public var showing: StoryStamp? { queue.first }
    public mutating func next() { if !queue.isEmpty { queue.removeFirst() } }
    public mutating func take(_ read: StoryToolsRead) {
        let all = StoryStamp.all(read)
        guard scope == read.scope else { scope = read.scope; seen = Set(all.map(\.id)); queue = []; return }
        queue += all.filter { !seen.contains($0.id) }
        seen.formUnion(all.map(\.id))
    }
}

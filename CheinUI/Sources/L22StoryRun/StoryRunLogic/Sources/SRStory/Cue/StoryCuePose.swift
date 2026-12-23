import Foundation
import SRCore

/// 示范往哪边去。
public enum StoryCueAim: String, CaseIterable, Sendable {
    case up, down, left, right
    public var x: Double { switch self { case .left: -1; case .right: 1; case .up, .down: 0 } }
    public var y: Double { switch self { case .up: -1; case .down: 1; case .left, .right: 0 } }
}

/// 示范到某一刻的样子。首尾都回到原位，所以随时能停。
public struct StoryCuePose: Equatable, Sendable {
    public static let maxShift = 12.0, maxReach = 26.0

    public var dx = 0.0, dy = 0.0, scale = 1.0
    /// 0...1，亮起来多少。
    public var light = 0.0
    /// 连线示范从边上伸出去多长（点）。
    public var reach = 0.0

    public static let rest = StoryCuePose()

    public static func length(_ kind: StoryCueKind) -> TimeInterval {
        switch kind {
        case .tap: 0.7
        case .drag: 1.1
        case .scroll: 1.2
        case .connect: 1.1
        }
    }

    public static func aim(_ kind: StoryCueKind) -> StoryCueAim {
        switch kind {
        case .tap: .down
        case .scroll: .up
        case .drag, .connect: .right
        }
    }

    public static func at(_ progress: Double, kind: StoryCueKind, aim: StoryCueAim? = nil) -> StoryCuePose {
        guard progress > 0, progress < 1 else { return .rest }
        let aim = aim ?? Self.aim(kind), u = progress
        let swell = sin(.pi * u)
        var pose = StoryCuePose()
        pose.light = swell
        switch kind {
        case .tap:
            // 按下去，弹起来一点，落回。
            pose.scale = 1 - 0.05 * sin(2 * .pi * u) * (1 - 0.4 * u)
        case .drag:
            // 先拎起来，再挪出去，放回。
            let out = smooth(0.15, 0.55, u) * (1 - smooth(0.6, 1, u))
            pose.scale = 1 + 0.03 * swell
            pose.dx = aim.x * maxShift * out; pose.dy = aim.y * maxShift * out
        case .scroll:
            // 推两下，第二下轻。
            let push = u < 0.55 ? sin(.pi * u / 0.55) : 0.5 * sin(.pi * (u - 0.55) / 0.45)
            pose.dx = aim.x * 10 * push; pose.dy = aim.y * 10 * push
        case .connect:
            // 本体不动，线伸出去再收回。
            pose.reach = maxReach * smooth(0, 0.55, u) * (1 - smooth(0.7, 1, u))
        }
        return pose
    }

    private static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// 减弱动态时的样子：不动，靠亮度和一道线的粗细、长短分出四种。
public struct StoryCueStill: Equatable, Sendable {
    /// 0...1，亮起来多少。
    public var light: Double
    /// 线宽（点）、线长占那条边的比例。
    public var width: Double, span: Double

    public static func of(_ kind: StoryCueKind) -> StoryCueStill {
        switch kind {
        case .tap: StoryCueStill(light: 1, width: 3, span: 1)
        case .drag: StoryCueStill(light: 0.8, width: 5, span: 0.5)
        case .scroll: StoryCueStill(light: 0.6, width: 2, span: 0.3)
        case .connect: StoryCueStill(light: 0.8, width: 4, span: 0)   // 直接画出伸出去的那截线
        }
    }
}

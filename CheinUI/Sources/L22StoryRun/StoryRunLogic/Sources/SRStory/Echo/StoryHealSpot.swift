import Foundation
import SRCore

/// 恢复球放在哪、什么时候来。照 ball.js 的 `due` 和 `open`。
/// 网页里它不在某一句后面占一行：整页的字和顶栏先退下去，球从上面掉进空出来的屏幕，撞满了字再回来，读到哪里不变。
/// 所以不用给正文让位，也不改滚动。
public enum StoryHealSpot {
    public enum Cause: Equatable, Sendable { case hp, sta }

    /// 球半径 15。390 宽的屏幕上从 (230, 190) 掉下来，宽度不同就按比例挪。
    public static let radius = 15.0
    public static func start(width: Double) -> (x: Double, y: Double) { (230 * width / 390, 190) }

    /// 字退下去 0.35 秒，球那一层进来出去各 0.4 秒。
    public static let textFade = 0.35, ballFade = 0.4
    /// 还忙着的时候每 0.3 秒看一次；体力归零最多等 60 秒。
    public static let retry = 0.3, patience = 60.0

    /// 两样都归零只来一次，按心的来。
    public static func cause(_ zero: [StatKind]) -> Cause? { zero.contains(.hp) ? .hp : zero.contains(.sta) ? .sta : nil }

    /// 心归零：等心碎完，正在做题时碎得久一点。体力归零：等这一站收好、东西装好。
    public static func delay(_ cause: Cause, inQuestion: Bool, reduced: Bool) -> Double {
        switch cause {
        case .hp: inQuestion && !reduced ? 1.9 : 0.5
        case .sta: 1.7
        }
    }

    /// 等过了 `waited` 秒，现在能来吗。心归零不等别的；体力归零等题收起来、骰子掷完。
    public static func opens(_ cause: Cause, waited: Double, delay: Double, busy: Bool) -> Bool {
        waited >= delay && (cause == .hp || !busy || waited >= patience)
    }
}

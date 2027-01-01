import Foundation
import SRCore

/// 离开这一局：要不要先问，左边缘往右滑算不算数。
public enum StoryLeave {
    public enum Stage: Equatable, Sendable { case notStarted, running, finished }
    public enum Edge: Equatable, Sendable { case off, ask, leave }

    /// 有掷骰的主题看服务器的 phase。没有掷骰的主题看不出开没开始，只要没结束就当在进行。
    public static func stage(_ run: StoryRunSnapshot) -> Stage {
        if run.finished { return .finished }
        if run.phase == .start { return .notStarted }
        return .running
    }

    public static func asks(_ run: StoryRunSnapshot) -> Bool { stage(run) == .running }

    public static func edge(_ run: StoryRunSnapshot, dragging: Bool) -> Edge {
        if dragging { return .off }
        return asks(run) ? .ask : .leave
    }

    /// 松手时：横向为主，位置加上 0.2 秒的惯性过了半屏才算（和 App 外壳的边缘返回同一条规则）。
    public static func swipeCommits(x: Double, y: Double, velocity: Double, width: Double) -> Bool {
        width > 0 && x > 0 && x > abs(y) && x + velocity * 0.2 > width * 0.5
    }
}

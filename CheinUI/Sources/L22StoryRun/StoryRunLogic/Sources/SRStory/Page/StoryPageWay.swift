import Foundation
import SRCore

/// 一章到底接着滑：升起多少、停稳没有、能不能进。时间由外面传进来，单位秒。
/// 停稳：到底、手指离开、0.17 秒没再动，而且 1.8 秒内是手滑下来的（自动滚到底不算）。
public struct StoryPageWay: Equatable, Sendable {
    public enum Touch: Equatable, Sendable { case none, finger, coast }
    public enum Outcome: Equatable, Sendable { case enter, blocked(Int) }

    public static let still = 0.17, handWindow = 1.8, burstGap = 0.35, retry = 1.5

    /// 下一章的名字升起了几成，0...1。
    public private(set) var progress = 0.0
    /// 已经到底，正在等停稳。界面据此每隔几十毫秒 `tick` 一次。
    public private(set) var waiting = false
    /// 已经让主机换章，等它把下一章送来。
    public private(set) var left = false

    private var pending: Int?
    private var openedAt: Double
    private var hand = -Double.infinity, burst = -Double.infinity
    private var moved = -Double.infinity, leftAt = -Double.infinity
    private var y = 0.0
    private var low = false, told = false

    public init(openedAt: Double, pending: Int?) { self.openedAt = openedAt; self.pending = pending }

    /// 新的一章来了。这之前那一串连滑，手没停过就不算新的，所以一次只进一章。
    public mutating func open(at now: Double, pending: Int?) {
        let old = self
        self = StoryPageWay(openedAt: now, pending: pending)
        hand = old.hand; burst = old.burst
    }

    public mutating func setPending(_ id: Int?) { if id != pending { pending = id; told = false } }

    public mutating func scrolled(offset: Double, progress p: Double, atBottom: Bool, touch: Touch, at now: Double) {
        if abs(offset - y) > 0.5 { moved = now; y = offset }
        note(touch, now)
        progress = min(1, max(0, p))
        if progress < 0.9 {
            low = true; told = false
            if left, burst > leftAt { left = false } // 主机没换成，读者又往回翻：可以再来一次
        }
        waiting = progress > 0.98 && atBottom && low && !left && !told
    }

    /// 到底以后定时问一次。`auto` 为假（旁白开着、盖着别的东西）时只能点，不会自己进。
    public mutating func tick(touch: Touch, auto: Bool, at now: Double) -> Outcome? {
        note(touch, now)
        guard waiting, auto, touch == .none, burst > openedAt, now - moved >= Self.still, now - hand < Self.handWindow else { return nil }
        waiting = false
        if let pending { told = true; return .blocked(pending) }
        left = true; leftAt = now
        return .enter
    }

    public mutating func tap(at now: Double) -> Outcome? {
        if let pending { return .blocked(pending) }
        guard !left || now - leftAt > Self.retry else { return nil }
        waiting = false; left = true; leftAt = now
        return .enter
    }

    private mutating func note(_ touch: Touch, _ now: Double) {
        guard touch != .none else { return }
        if now - hand > Self.burstGap { burst = now }
        hand = now
    }
}

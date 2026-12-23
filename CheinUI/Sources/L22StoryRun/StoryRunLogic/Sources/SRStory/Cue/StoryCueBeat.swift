import Foundation
import SRCore

/// 示范的节奏。时间全部由外面传进来（秒，单调递增），自己不看钟。
/// 出现示范一次；五秒没动再示范一次；手一碰就停；碰过它自己、或者做完了，就不再示范；看不见或被弹层挡住时暂停。
public struct StoryCueBeat: Equatable, Sendable {
    public enum Pause: Hashable, Sendable { case hidden, covered }
    public enum Look: Equatable, Sendable {
        case plain              // 不强调
        case resting            // 是当前要做的事，此刻不动
        case moving(Double)     // 正在示范，0..<1
        case still              // 减弱动态：一直用静态的亮暗、粗细
    }

    public static let rest: TimeInterval = 5
    /// 出现后先让画面站稳再示范。
    public static let lead: TimeInterval = 0.4

    public let length: TimeInterval
    public private(set) var reduced: Bool
    private var wait = StoryCueBeat.lead
    private var running: TimeInterval?
    private var clock: TimeInterval?
    private var pauses: Set<Pause> = []
    private var held = false
    private var finished = false
    /// 手碰过这件东西了，知道怎么动，不用再教。
    private var learned = false

    public init(kind: StoryCueKind, reduced: Bool = false) {
        length = StoryCuePose.length(kind)
        self.reduced = reduced
    }

    private var live: Bool { clock != nil && !finished && pauses.isEmpty }

    public var look: Look {
        guard live else { return .plain }
        if reduced { return .still }
        return running.map { .moving($0 / length) } ?? .resting
    }

    public var isMoving: Bool { if case .moving = look { true } else { false } }

    /// 离下一次开始或结束还有多久；nil 表示不用等（停着、做完、减弱动态）。
    public var nextChange: TimeInterval? {
        guard live, !reduced, !held, !learned else { return nil }
        return running.map { max(0, length - $0) } ?? wait
    }

    public mutating func appear(at now: TimeInterval) {
        guard clock == nil else { return advance(to: now) }
        clock = now
    }

    public mutating func advance(to now: TimeInterval) {
        guard let before = clock else { return }
        clock = max(before, now)
        guard live, !reduced, !held, !learned else { return }
        // 一整圈一整圈地跳过，长时间没人叫醒也不会空转。
        var left = max(0, now - before)
        while left > 0 {
            if let done = running {
                if left < length - done { running = done + left; return }
                left -= length - done; running = nil; wait = Self.rest
                left = left.truncatingRemainder(dividingBy: Self.rest + length)
            } else {
                if left < wait { wait -= left; return }
                left -= wait; wait = 0; running = 0
            }
        }
    }

    /// 手碰到屏幕：正在示范的立刻停，手没抬起来之前不计时。`onTarget`：碰的就是它，之后不再示范。
    public mutating func touch(at now: TimeInterval, onTarget: Bool = false) {
        advance(to: now)
        guard live else { return }
        if onTarget { learned = true }
        held = true; running = nil; wait = Self.rest
    }

    /// 手抬起（或被系统打断）：从这一刻重新数五秒。
    public mutating func release(at now: TimeInterval) {
        advance(to: now)
        guard held else { return }
        held = false; wait = Self.rest
    }

    /// 暂停时剩下的秒数留着；示范到一半被打断的，回来后重新示范。
    public mutating func pause(_ reason: Pause, at now: TimeInterval) {
        advance(to: now)
        if running != nil { running = nil; wait = Self.lead }
        if held { held = false; wait = Self.rest }
        pauses.insert(reason)
    }

    public mutating func resume(_ reason: Pause, at now: TimeInterval) {
        advance(to: now)
        pauses.remove(reason)
    }

    public mutating func setReduced(_ on: Bool, at now: TimeInterval) {
        advance(to: now)
        guard on != reduced else { return }
        reduced = on
        if running != nil { running = nil; wait = Self.rest }
    }

    /// 动作完成，之后再也不示范。
    public mutating func finish() { finished = true; running = nil; held = false }
}

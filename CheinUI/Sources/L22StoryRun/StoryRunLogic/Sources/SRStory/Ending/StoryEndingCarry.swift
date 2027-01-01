import Foundation
import SRCore

/// 结局开头：先把那句话写给玩家看，写完停一下，再慢慢往下带；玩家一碰就不带了。
/// 时间由外面传进来，方便测。
public struct StoryEndingCarry: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case waiting                  // 空一拍，再开始写
        case writing
        case resting(since: Double)   // 写完，停着让人看
        case carrying(since: Double)
        case over                     // 带到了，或者交给玩家了
    }
    public static let lead = 0.9, rest = 2.4, travel = 2.6
    /// 离开开头这么远就不带了，已经自己往下滑了。
    static let slack = 6.0, hurryAt = 360.0

    public private(set) var phase: Phase
    public private(set) var touched = false
    /// 那句话该直接写完了（点了一下，或者已经滑过去了）。
    public private(set) var hurry = false
    public var isWritten: Bool { switch phase { case .waiting, .writing: false; default: true } }

    /// `still`：减弱动态或正在用旁白，全部直接写好，不自动滚。
    public init(hasSaid: Bool, still: Bool) {
        phase = hasSaid && !still ? .waiting : .over
        hurry = still
    }

    public mutating func beginWriting() { if phase == .waiting { phase = .writing } }

    public mutating func wrote(at now: Double) {
        guard !isWritten else { return }
        phase = touched ? .over : .resting(since: now)
    }

    /// 手指碰到屏幕。
    public mutating func touch() {
        touched = true
        switch phase { case .resting, .carrying: phase = .over; default: break }
    }

    /// 点一下：正在写就直接写完。
    public mutating func tap() {
        touch()
        if !isWritten { hurry = true; phase = .over }
    }

    /// 自己滑远了，剩下的字也不等了。
    public mutating func scrolled(to offset: Double) {
        if offset > Self.hurryAt, !isWritten { hurry = true; phase = .over }
    }

    /// 这一刻页面该在哪里；nil 是不管，由玩家滑。
    public mutating func offset(at now: Double, current: Double, target: Double) -> Double? {
        switch phase {
        case .resting(let since):
            guard now - since >= Self.rest else { return nil }
            guard current <= Self.slack, target > current else { phase = .over; return nil }
            phase = .carrying(since: now)
            return 0
        case .carrying(let since):
            let u = min(1, max(0, (now - since) / Self.travel))
            if u >= 1 { phase = .over }
            return target * Self.ease(u)
        default: return nil
        }
    }

    static func ease(_ u: Double) -> Double { u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2 }
}

/// 结局到底以后去看纪念卡：到底停稳了，再滑一下才走；停在那里不会自己走，也只走一次。
public struct StoryEndingGate: Equatable, Sendable {
    static let settle = 0.6, pull = 24.0, near = 3.0
    private var bottomSince: Double?, armed = false
    public private(set) var fired = false
    public init() {}

    /// 手指落下。到底停够了，这一下才算数。
    public mutating func press(at now: Double) { armed = bottomSince.map { now - $0 >= Self.settle } ?? false }

    /// `below`：离底还有多远，负数是拉过头。返回 true 时去看纪念卡。
    public mutating func moved(below: Double, dragging: Bool, at now: Double) -> Bool {
        if below > Self.near { bottomSince = nil; armed = false } else if bottomSince == nil { bottomSince = now }
        guard armed, dragging, !fired, below <= -Self.pull else { return false }
        fired = true
        return true
    }

    /// 直接点那行字。
    public mutating func open() -> Bool { defer { fired = true }; return !fired }
}

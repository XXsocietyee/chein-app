import Foundation
import SRCore

/// 点「到了」之后：这一站自己的话接在正文后面，停一会儿，然后进题。
/// 点一下就不等；不管点几下、到没到时间，一次只进一次。数值照原型 run.js 的 playStop。
public struct StoryArrival: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case idle, telling(Int), entered(Int) }
    public enum Outcome: Equatable, Sendable { case ignored, telling, enter(Int) }

    /// 刚出现的这段时间里点不算，免得把点「到了」的那一下当成跳过。
    public static let deafness: TimeInterval = 0.5
    /// 停好位置到进题之间的一小下。
    public static let settle: TimeInterval = 0.06
    public static let lineFade: TimeInterval = 0.6
    public static let lineGap: TimeInterval = 0.26
    /// 最后一句停在屏幕的这个高度（原型 844 高里的 520）。
    public static let rest: Double = 520.0 / 844.0

    public private(set) var phase: Phase = .idle
    private var armedAt: TimeInterval = 0
    /// nil：不自己往下走，等玩家点（旁白开着的时候）。
    private var dueAt: TimeInterval?

    public init() {}

    /// 1200 + 每字 62 毫秒，最多 9 秒。换行不算字。
    public static func stay(_ lines: [String]) -> TimeInterval {
        let n = lines.reduce(0) { $0 + $1.filter { !$0.isNewline }.count }
        return Double(min(9000, 1200 + n * 62)) / 1000
    }
    public static func spoken(_ lines: [String]) -> [String] {
        lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// 已经有一站在走，就什么都不做。这一站没有话，直接进。
    public mutating func begin(stop: Int, lines: [String], waitsForTap: Bool = false, at now: TimeInterval) -> Outcome {
        guard phase == .idle else { return .ignored }
        let said = Self.spoken(lines)
        guard !said.isEmpty else { phase = .entered(stop); return .enter(stop) }
        phase = .telling(stop)
        armedAt = now + Self.deafness
        dueAt = waitsForTap ? nil : now + Self.stay(said)
        return .telling
    }
    public mutating func tap(at now: TimeInterval) -> Outcome {
        guard case .telling(let stop) = phase, now >= armedAt else { return .ignored }
        phase = .entered(stop)
        return .enter(stop)
    }
    /// 收起来又点开的那一站：话已经说过，马上进。
    public mutating func enter() -> Outcome {
        guard case .telling(let stop) = phase else { return .ignored }
        phase = .entered(stop)
        return .enter(stop)
    }
    public mutating func tick(at now: TimeInterval) -> Outcome {
        guard case .telling(let stop) = phase, let dueAt, now >= dueAt else { return .ignored }
        phase = .entered(stop)
        return .enter(stop)
    }
    /// 题收起来了，或玩家离开了这一页：下一次点「到了」重新算。
    public mutating func reset() { self = StoryArrival() }
}

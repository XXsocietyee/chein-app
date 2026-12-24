/// 进场走到第几毫秒。切后台不走，回来接着；底下那一屏没备好就停在 `hold`，不往下露。
public struct StoryEntranceTime: Equatable, Sendable {
    public let length: Double, hold: Double
    public private(set) var ms = 0.0
    public var isDone: Bool { ms >= length }
    public var isHeld: Bool { ms >= hold }
    public init(length: Double, hold: Double) { self.length = length; self.hold = hold }
    /// 卡了一下、从后台回来，都只当过了一帧。
    public mutating func pass(_ seconds: Double, canReveal: Bool) {
        let next = ms + min(0.05, max(0, seconds)) * 1000
        ms = min(length, canReveal || ms > hold ? next : min(next, hold))
    }
}

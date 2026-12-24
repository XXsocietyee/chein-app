/// 进场走到第几毫秒。切后台不走，回来接着；底下那一屏没备好就越走越慢，不过 `hold`，不往下露，也不硬停。
public struct StoryEntranceTime: Equatable, Sendable {
    /// 离 `hold` 这么近才开始放慢。
    public static let brake = 600.0
    /// 从停着到走回原速要几秒。
    static let regain = 0.35
    public let length: Double, hold: Double
    public private(set) var ms = 0.0
    private var pace = 1.0
    public var isDone: Bool { ms >= length }
    /// 等到几乎不动了。
    public var isHeld: Bool { ms >= hold - 60 }
    public init(length: Double, hold: Double) { self.length = length; self.hold = hold }
    /// 卡了一下、从后台回来，都只当过了一帧。
    public mutating func pass(_ seconds: Double, canReveal: Bool) {
        let dt = min(0.05, max(0, seconds)), isFree = canReveal || ms > hold
        if isFree { pace = hold > 0 ? min(1, pace + dt / Self.regain) : 1 } else { pace = min(pace, max(0, hold - ms) / Self.brake) }
        ms = min(length, isFree ? ms + dt * 1000 * pace : min(ms + dt * 1000 * pace, hold))
    }
}

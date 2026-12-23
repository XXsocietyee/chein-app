import Foundation
import SRCore

/// 交给服务器的那一下现在怎么样了。`StoryStop.State` 里没有断网和失败这两种，由主机从提交队列里告诉卡片。
public enum StoryStopDelivery: Equatable, Sendable {
    case none
    /// 断网，已经记下，联网后由提交队列重交。这时再点不会再交一次。
    case waiting
    /// 没交成，可以重试。原因由服务器给，没有就是空字符串。
    case failed(String)
}

/// 还没做完的站此刻是哪一种样子。做完的站没有样子（nil），由 `StoryStopMark` 接手。
public struct StoryStopFace: Equatable, Sendable {
    public enum Kind: Equatable, Sendable, CaseIterable { case locked, open, arrived, checking, waiting, failed }
    /// 这一行的分量：下一步最显眼，等待次之，锁着的最轻。
    public enum Weight: Equatable, Sendable { case primary, busy, quiet }

    public let kind: Kind
    /// 服务器给的原因，去掉首尾空白；没有就是 nil。
    public let reason: String?

    public init?(state: StoryStop.State, delivery: StoryStopDelivery = .none) {
        func clean(_ s: String) -> String? {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        switch (state, delivery) {
        case (.done, _): return nil
        case (.locked(let why), _): kind = .locked; reason = clean(why)          // 锁着的站没有可交的东西
        case (.checking, _): kind = .checking; reason = nil                      // 服务器已经收到，旧的断网、失败都作废
        case (_, .waiting): kind = .waiting; reason = nil
        case (_, .failed(let why)): kind = .failed; reason = clean(why)
        case (.arrived, .none): kind = .arrived; reason = nil
        case (.open, .none): kind = .open; reason = nil
        }
    }

    public var canOpen: Bool { weight == .primary }

    public var weight: Weight {
        switch kind {
        case .open, .arrived, .failed: .primary
        case .checking, .waiting: .busy
        case .locked: .quiet
        }
    }

    /// 每种状态一个不同的图形，不只靠颜色分。
    public var symbol: String {
        switch kind {
        case .locked: "lock.fill"
        case .open: "mappin.and.ellipse"
        case .arrived: "checkmark.circle.fill"
        case .checking: "hourglass"
        case .waiting: "wifi.slash"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    /// 只有当前要做、而且点得动的站才示范。
    public func demonstrates(cued: Bool) -> Bool { cued && canOpen }
}

/// 连点只算一次：一次点按之后的 `interval` 秒内，再点不算。
public struct StoryTapGate: Equatable, Sendable {
    public static let interval: TimeInterval = 0.8
    private var last: TimeInterval?
    public init() {}
    public mutating func pass(at now: TimeInterval) -> Bool {
        if let last, now >= last, now - last < Self.interval { return false }
        last = now
        return true
    }
}

/// 示范的节奏：出现后先动一下，五秒没动再来一次。
public enum StoryStopNudgeRhythm {
    public static let lead: TimeInterval = 0.6
    public static let beat: TimeInterval = 0.7
    public static let idle: TimeInterval = 5
    /// 第 n 次示范（从 0 起）开始的时刻。
    public static func start(of n: Int) -> TimeInterval { lead + Double(max(0, n)) * (beat + idle) }
}

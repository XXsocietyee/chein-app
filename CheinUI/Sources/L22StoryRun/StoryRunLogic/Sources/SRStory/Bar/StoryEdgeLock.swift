import Foundation
import SRCore

/// 左边缘返回的锁。谁在拖，谁拿一张令牌；全部还回来才放开。
/// 令牌号只增不减：还过的、过期的再还一次什么都不发生，也不会误放别人的。
public struct StoryEdgeLock: Equatable, Sendable {
    public struct Token: Hashable, Sendable { fileprivate let number: Int }

    private var last = 0
    private var held: Set<Token> = []

    public init() {}

    public var isLocked: Bool { !held.isEmpty }
    public var count: Int { held.count }

    public mutating func grab() -> Token {
        last += 1
        let token = Token(number: last)
        held.insert(token)
        return token
    }

    /// 返回这张令牌这次是不是真的还掉了。
    @discardableResult
    public mutating func release(_ token: Token?) -> Bool {
        guard let token else { return false }
        return held.remove(token) != nil
    }

    /// 页面消失：全部作废。之后迟到的归还是空操作。
    public mutating func releaseAll() { held.removeAll() }
}

/// 一个拖动的东西手里那张令牌。`active` 由手势给，`alive` 是页面还在、程序还在前台。
/// 被打断后手势可能仍报 active：要等它先松开过一次，才能再拿新的。
public struct StoryEdgeGrip: Equatable, Sendable {
    public private(set) var token: StoryEdgeLock.Token?
    private var cutOff = false

    public init() {}

    public mutating func update(active: Bool, alive: Bool, lock: inout StoryEdgeLock) {
        if !active { cutOff = false }
        if !alive, active { cutOff = true }
        if active, alive, !cutOff {
            if token == nil { token = lock.grab() }
        } else {
            lock.release(token)
            token = nil
        }
    }
}

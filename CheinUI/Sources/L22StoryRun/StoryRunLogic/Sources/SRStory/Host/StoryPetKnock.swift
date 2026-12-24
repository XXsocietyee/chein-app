/// 顶上的宠物头像点了一下。宠物那一面还没备好就先记着，备好马上进；点几下都只进一次。
/// 等的时候开了题、去掷骰、离开故事，这一下就不算了。
public struct StoryPetKnock: Equatable, Sendable {
    public private(set) var isWaiting = false
    public init() {}

    /// 返回 true：现在就进。
    public mutating func tapped(isReady: Bool) -> Bool { isWaiting = !isReady; return isReady }
    /// 备好了。返回 true：刚才点过，马上进。
    public mutating func ready() -> Bool { defer { isWaiting = false }; return isWaiting }
    public mutating func drop() { isWaiting = false }
}

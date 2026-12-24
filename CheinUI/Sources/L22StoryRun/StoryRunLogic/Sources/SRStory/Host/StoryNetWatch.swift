import SRCore

/// 网断没断、什么时候又通了。只认「从断到通」那一下：一次断开只算一回，来回跳几次就几回。
public struct StoryNetWatch: Equatable, Sendable {
    /// 还没听到过是 nil。
    public private(set) var isOn: Bool?
    public init() {}

    /// 系统报来一次。返回 true：刚从断到通。
    public mutating func heard(_ now: Bool) -> Bool {
        defer { isOn = now }
        return isOn == false && now
    }

    /// 切回前台：在后台断过、通过都不一定报，通着就当刚通。
    public mutating func returned(_ now: Bool) -> Bool { isOn = now; return now }

    /// 网通了以后替玩家做哪一件。别的都不自己发：到站、提示、分点等玩家再点。
    public enum Duty: Equatable, Sendable { case none, enter, answer }
    /// - isBlank: 这一局还没读出来。
    public static func duty(_ snapshot: RunSnapshot?, isBlank: Bool) -> Duty {
        if case .off? = snapshot { return .none }   // 没开掷骰的主题照旧，什么都不多做
        return isBlank ? .enter : .answer
    }
}

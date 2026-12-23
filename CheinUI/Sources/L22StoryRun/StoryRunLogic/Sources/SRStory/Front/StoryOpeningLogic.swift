import Foundation

// 开场那两行大字的节奏（网页 run.css 的 .dz__lead、@keyframes dzl），和出发前宠物说话的打字节奏（base.html charStage.say）。时间都是秒。

/// 一个字一个字从糊到清：先从下面带着斜、拉长着冲上来，过头一点，再落稳。
public enum StoryOpeningMove {
    /// 一个字这一刻的样子。`rise` 是字高的几倍，往下为正。
    public struct Pose: Equatable, Sendable {
        public var opacity: Double, blur: Double, rise: Double, skew: Double, stretch: Double
        public static let still = Pose(opacity: 1, blur: 0, rise: 0, skew: 0, stretch: 1)
    }

    /// 字号 34、行高 1.24，离安全区底 44。
    public static let fontSize = 34.0, lineHeight = 1.24, bottom = 44.0, side = 24.0
    public static let wait = 0.45, step = 0.042, length = 0.96
    /// 收走：先淡掉，同时往下落 26。
    public static let leaveFade = 0.22, leaveDrop = 0.3, leaveBy = 26.0
    static let curve = StoryFrontCurve(0.16, 1, 0.3, 1)
    static let frames: [(at: Double, pose: Pose)] = [
        (0, Pose(opacity: 0, blur: 12, rise: 1.08, skew: 12, stretch: 1.42)),
        (0.58, Pose(opacity: 1, blur: 1.6, rise: -0.09, skew: -4, stretch: 0.92)),
        (0.78, Pose(opacity: 1, blur: 0.4, rise: 0.035, skew: 1.5, stretch: 1.04)),
        (1, .still),
    ]

    /// 第 `line` 行第 `index` 个字什么时候开始。下一行比上一行晚五个字。
    public static func start(line: Int, index: Int) -> Double { wait + Double(index + line * 5) * step }

    /// 最后一个字落稳的时刻。
    public static func end(_ lines: [String]) -> Double {
        lines.enumerated().filter { !$0.element.isEmpty }.map { start(line: $0.offset, index: $0.element.count - 1) + length }.max() ?? 0
    }

    public static func pose(_ time: Double, line: Int, index: Int) -> Pose {
        let p = min(1, max(0, (time - start(line: line, index: index)) / length))
        guard p < 1, let next = frames.firstIndex(where: { $0.at > p }) else { return .still }
        let a = frames[next - 1], b = frames[next]
        // CSS 的曲线是每两格之间各走一遍，不是整段走一遍。
        let k = curve.at((p - a.at) / (b.at - a.at))
        func mix(_ part: KeyPath<Pose, Double>) -> Double { a.pose[keyPath: part] + (b.pose[keyPath: part] - a.pose[keyPath: part]) * k }
        return Pose(opacity: mix(\.opacity), blur: mix(\.blur), rise: mix(\.rise), skew: mix(\.skew), stretch: mix(\.stretch))
    }
}

/// 宠物说话：一个字一个字出来，标点后面多停一会儿。
public enum StoryGreetPace {
    public static let wait = 0.35, letter = 0.042, pause = 0.14
    private static let stops = Set("，。！？、,.!?")

    static func hold(_ letter: Character) -> Double { stops.contains(letter) ? pause : Self.letter }

    /// 这一刻已经出来几个字。
    public static func shown(_ text: String, at time: Double) -> Int {
        var next = wait, count = 0
        for letter in text {
            guard time + 1e-9 >= next else { break }
            count += 1; next += hold(letter)
        }
        return count
    }

    /// 说完的时刻。
    public static func end(_ text: String) -> Double { text.reduce(wait) { $0 + hold($1) } }
}

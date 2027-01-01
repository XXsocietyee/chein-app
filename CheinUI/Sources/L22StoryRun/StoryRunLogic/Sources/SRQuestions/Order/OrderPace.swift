import Foundation

/// 一帧隔了多久，就往前走多久：隔得久的拆成几小步，每步不超过 0.05 秒。
/// 原型的进场、示范都按真的钟走（kind.js 里 T - G.t）；只把一帧截到 0.05 秒的话，卡的时候示范会比网页晚。
public enum QZOrderPace {
    /// 切到后台再回来，不补那一大段。
    public static let longest = 0.5
    public static func slices(_ elapsed: Double) -> [Double] {
        let all = min(longest, max(0.001, elapsed)), n = max(1, Int((all / 0.05 - 1e-9).rounded(.up)))
        return Array(repeating: all / Double(n), count: n)
    }
}

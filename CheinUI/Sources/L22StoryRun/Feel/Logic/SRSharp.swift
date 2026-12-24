import Foundation

/// 画面画几倍清楚。默认跟着屏幕走；连着两秒不到 50 帧就降一档，记在这台手机上，下次直接用。
struct SRSharp: Equatable {
    static let steps = [3.0, 2.4, 2.0], least = 50.0
    private(set) var step: Int
    private var start: Double?, last = 0.0, frames = 0.0, slow = 0

    init(step: Int = 0) { self.step = min(Self.steps.count - 1, max(0, step)) }
    func scale(_ screen: Double) -> Double { min(screen, Self.steps[step]) }

    /// 画面在动的时候每帧叫一次，now 是秒。返回 true：刚降了一档。
    mutating func frame(at now: Double) -> Bool {
        defer { last = now }
        // 刚开始，或者中间停过（切后台、上一段演完），重新数。
        guard let from = start, now > last, now - last < 0.5 else { start = now; frames = 0; slow = 0; return false }
        frames += 1
        guard now - from >= 1 else { return false }
        slow = frames / (now - from) < Self.least ? slow + 1 : 0
        start = now; frames = 0
        guard slow >= 2, step + 1 < Self.steps.count else { return false }
        step += 1; slow = 0
        return true
    }
}

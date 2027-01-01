import Foundation

/// 松手以后那一段：抛物线，落地算一次。里面按固定小步走，和帧率无关。
struct SRPetFlight: Equatable, Sendable {
    static func gravity(floats: Bool) -> Double { floats ? 18 : 34 }
    private(set) var spot: DGGround, height: Double, peak: Double
    private var side: Double, away: Double, up: Double, left = 0.0
    private let gravity: Double

    /// floats：星尘里轻，落得慢。
    init(from spot: DGGround, height: Double, side: Double, away: Double, up: Double, floats: Bool) {
        self.spot = spot; self.height = max(0, height); peak = max(0, height); self.side = side; self.away = away; self.up = up; gravity = Self.gravity(floats: floats)
    }
    /// 返回 true：这一下落地了。
    mutating func step(_ dt: Double) -> Bool {
        guard dt.isFinite, dt > 0 else { return false }
        left += min(dt, 0.25)
        let h = 1 / 240.0
        while left >= h - 1e-12 {
            left -= h
            spot.x += side * h; spot.distance += away * h
            up -= gravity * h; height += up * h; peak = max(peak, height)
            if height <= 0 { height = 0; left = 0; return true }
        }
        return false
    }
    /// 落下来演什么：从高处砸在跟前是摔疼了，落得远是飞出去了，别的是站稳了。
    static func landing(peak: Double, fromHome: Double) -> SRPetTopic { fromHome > 5 ? .fly : peak > 6 ? .drop : .land }
    /// 离家多远才算要自己走回来。网页一落地就走，不等那一下演完。
    static let strays = 1.6
    static func show(_ topic: SRPetTopic) -> (clip: DGPetClip, seconds: Double) { topic == .drop ? (.sad, 1.1) : (.poke, 0.9) }
}

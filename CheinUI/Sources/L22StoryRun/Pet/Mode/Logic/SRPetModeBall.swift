import Foundation

/// 抛出去的球。手在宠物身上、宠物被扔出去那两份规则在宠物本体里：SRPetTouch、SRPetFlight。
public struct SRPetModeBall: Equatable, Sendable {
    public static let radius = 0.62
    public private(set) var spot = DGGround(distance: 7, x: 0), height = 3.4, turn = 0.0
    private var side: Double, away: Double, up: Double
    private let gravity: Double
    /// 手指甩多快，点每毫秒。
    public init(side vx: Double, up vy: Double, floats: Bool) {
        let s = min(2.6, max(0.3, vy)), x = min(1.4, max(-1.4, vx))
        away = 13 + s * 11; side = x * 6; up = 8 + s * 3.4; gravity = floats ? 9 : 26
    }
    /// 返回砸地多重，没砸是 0。
    public mutating func step(_ dt: Double) -> Double {
        up -= gravity * dt
        spot.distance = min(90, spot.distance + away * dt); spot.x += side * dt; height += up * dt; turn += dt * 7
        guard height < Self.radius else { return 0 }
        height = Self.radius
        let hit = up < -3 ? -up : 0
        up = abs(up) > 3 ? -up * 0.5 : 0; side *= 0.7; away *= 0.7
        return hit
    }
    /// 甩得够不够算扔：点一下也算。
    public static func isThrow(tapped: Bool, rise: Double) -> Bool { tapped || rise > 40 }
}

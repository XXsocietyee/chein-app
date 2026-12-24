import Foundation

/// 喂饼干：点下去就少一块，它在远处就先走回来，走到跟前才吃；递到嘴边的当场吃。
/// 正被手拎着、在玩小游戏，都先欠着，放下来、玩完了接着吃，不白扣。
struct SRPetModeSnack: Equatable, Sendable {
    /// 离平时站的地方这么近，就算在跟前（和它自己溜达回来用的是同一个数）。
    static let near = 1.6
    /// 走回来多快。
    static let speed = 28.0
    private(set) var owed = 0

    static func isNear(_ spot: DGGround, _ home: DGGround) -> Bool { hypot(spot.x - home.x, spot.distance - home.distance) <= near }
    /// 喂了一块。返回 true 就现在吃，不然走回来再吃。
    mutating func fed(at spot: DGGround, home: DGGround, atMouth: Bool, isInHand: Bool) -> Bool {
        guard !isInHand, owed == 0, atMouth || Self.isNear(spot, home) else { owed += 1; return false }
        return true
    }
    /// 走到了：吃一块。没欠着就是 false。
    mutating func arrived() -> Bool { guard owed > 0 else { return false }; owed -= 1; return true }
}

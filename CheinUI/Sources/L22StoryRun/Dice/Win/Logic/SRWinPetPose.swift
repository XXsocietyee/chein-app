import Foundation

/// 宠物这一刻在地上立成什么样：影子和身上的光都拿它去图里取那一点。
/// 光只有三个单位高，照出来的影子只有腿和肚子那一截，所以每只的宽窄、抬没抬脚一眼看得出。
struct SRWinPetPose: Equatable, Sendable {
    /// 一格图（放宽的那种，SRPetCell.wide）多宽多高（单位），离地多高，压扁拉高、头往旁边歪多少，翻没翻过来。
    var width: Double, height: Double, tall: Double, lift = 0.0, scaleX = 1.0, scaleY = 1.0, tilt = 0.0, flipped = false

    /// scale 是宠物站的地方一个单位有几个点。
    static func make(place: SRPetPlace, tall: Double, scale: Double, flipped: Bool) -> SRWinPetPose {
        let k = max(0.001, scale), foot = place.cell.y + place.cell.height * (1 - SRPetPlace.foot)
        return SRWinPetPose(width: place.cell.width * SRPetCell.wide.across / k, height: place.cell.height * SRPetCell.wide.up / k, tall: tall, lift: max(0, (place.ground.y - foot) / k),
                            scaleX: place.scaleX, scaleY: place.scaleY, tilt: place.shear, flipped: flipped)
    }

    /// 离脚横着 dx、离地 up 的那一点，在一格图的哪里：u 从左到右，v 从下到上。着色器里的 petAt 是同一条算式。
    func at(dx: Double, up: Double) -> (u: Double, v: Double) {
        let rest = (up - lift) / max(0.01, scaleY), high = min(1.1, max(0, rest / max(0.01, tall) + 0.02))
        return ((dx - tilt * high * high * tall) / max(0.01, width * scaleX) * (flipped ? -1 : 1) + 0.5, rest / max(0.01, height) + SRPetCell.wide.foot)
    }

    /// 图还没到时拿身材顶一下：一个身子、两只脚，宽窄高矮照 SRPetShape。返回一格图里的几个椭圆（中心、半径，都是比例，v 从下到上）。
    static func stand(_ shape: SRPetShape) -> [(u: Double, v: Double, ru: Double, rv: Double)] {
        let tall = SRPetPlace.cellHeight * SRPetCell.wide.up, wide = SRPetPlace.cellHeight * SRPetPlace.cellAspect * SRPetCell.wide.across
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> (u: Double, v: Double, ru: Double, rv: Double) { (0.5 + x / wide, y / tall + SRPetCell.wide.foot, rx / wide, ry / tall) }
        let half = shape.half, body = shape.tall * 0.47
        return [oval(0, shape.tall - body, half * 0.94, body), oval(-half * 0.42, 0.05, half * 0.36, 0.06), oval(half * 0.42, 0.05, half * 0.36, 0.06)]
    }
}

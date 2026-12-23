import Foundation

/// 宠物画在屏幕哪里。图的一格里脚离底边有一点空，头顶到脚是 tall 个单位。
struct SRPetPlace: Equatable, Sendable {
    struct Box: Equatable, Sendable { var x: Double, y: Double, width: Double, height: Double }
    /// 一格图：高是身高的 508/330，脚在离底边 38/508 的地方。
    static let cellHeight = 508.0 / 330, cellAspect = 480.0 / 508, foot = 38.0 / 508
    /// 脚踩的点；跳起来时这一点不动，影子留在这儿。
    var ground: (x: Double, y: Double)
    var cell: Box, shadow: Box, shadowAlpha: Double
    var scaleX: Double, scaleY: Double, shear: Double
    /// 头顶。气泡跟着它。
    var head: (x: Double, y: Double)
    /// 手指点得到的一块，再小也有 44。
    var touch: Box

    /// hover：星尘里它浮着，离地一点点，地上也没有影子。
    static func make(camera: DGCamera, spot: DGGround, tall: Double, body: SRPetBody, shape: SRPetShape, hover: Double = 0) -> SRPetPlace {
        let at = camera.project(spot), up = (body.height + hover) * at.scale, h = tall * at.scale
        let cell = Box(x: at.x - h * cellHeight * cellAspect / 2, y: at.y - up - h * cellHeight * (1 - foot), width: h * cellHeight * cellAspect, height: h * cellHeight)
        // 跳得越高影子越小越淡。
        let left = 1 / (1 + body.height / max(1, tall) * 1.6), near = camera.project(DGGround(distance: spot.distance - 0.27 * tall * left, x: spot.x)), far = camera.project(DGGround(distance: spot.distance + 0.27 * tall * left, x: spot.x))
        let half = min(0.62, shape.half + 0.12) * h * left   // 瘦的影子也瘦
        let top = body.place(x: 0, y: shape.tall), headX = at.x + top.x * h, headY = at.y - up - top.y * h
        let w = max(44, h * min(0.56, shape.half * 1.1) * 2), t = max(44, h * shape.tall)   // 网页点得到的是中间左右各一半多身高
        return SRPetPlace(ground: (at.x, at.y), cell: cell, shadow: Box(x: at.x - half, y: far.y, width: half * 2, height: max(2, near.y - far.y)), shadowAlpha: hover > 0 ? 0 : 0.55 * left,
                          scaleX: body.scaleX, scaleY: body.scaleY, shear: body.tilt, head: (headX, headY), touch: Box(x: at.x - w / 2, y: at.y - up - t, width: w, height: t))
    }
    static func == (a: Self, b: Self) -> Bool { a.cell == b.cell && a.shadow == b.shadow && a.scaleX == b.scaleX && a.scaleY == b.scaleY && a.shear == b.shear && a.head == b.head }

    /// 气泡中间放在哪：跟着头，但不出屏；尾巴再往回挪，始终指着头。
    static func bubble(head: (x: Double, y: Double), width: Double, height: Double, screen: Double, top: Double) -> (x: Double, y: Double, tail: Double) {
        let margin = 14.0, x = min(max(head.x + 18, width / 2 + margin), max(width / 2 + margin, screen - width / 2 - margin))
        let reach = max(0, width / 2 - 24)
        return (x, max(top + height / 2, head.y - 10 - height / 2), min(reach, max(-reach, head.x - x)))
    }
}

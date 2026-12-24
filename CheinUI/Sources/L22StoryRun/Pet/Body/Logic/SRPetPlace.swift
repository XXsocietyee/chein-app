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
    /// 头顶，跟着身子歪、压扁。
    var head: (x: Double, y: Double)
    /// 气泡指着的点：和网页一样，永远是整一个身高，只跟着跳，不跟着晃。
    var speech: (x: Double, y: Double)
    /// 手指点得到的一块，再小也有 44。
    var touch: Box

    /// hover：星尘里它浮着，离地一点点，地上也没有影子。
    static func make(camera: DGCamera, spot: DGGround, tall: Double, body: SRPetBody, shape: SRPetShape, hover: Double = 0) -> SRPetPlace {
        let at = camera.project(spot), up = (body.height + hover) * at.scale, h = tall * at.scale
        let cell = Box(x: at.x - h * cellHeight * cellAspect / 2, y: at.y - up - h * cellHeight * (1 - foot), width: h * cellHeight * cellAspect, height: h * cellHeight)
        // 跳得越高影子越小、收得越紧，深浅不变，和网页一样；软边由画的那层管。
        let left = min(1, max(0.45, 1 - body.height / (1.8 * max(1, tall)))), near = camera.project(DGGround(distance: spot.distance - 0.27 * tall * left, x: spot.x)), far = camera.project(DGGround(distance: spot.distance + 0.27 * tall * left, x: spot.x))
        let half = min(0.62, shape.half + 0.12) * h * left   // 瘦的影子也瘦
        let top = body.place(x: 0, y: shape.tall), headX = at.x + top.x * h, headY = at.y - up - top.y * h
        let w = max(44, h * min(0.56, shape.half * 1.1) * 2), t = max(44, h * shape.tall)   // 网页点得到的是中间左右各一半多身高
        return SRPetPlace(ground: (at.x, at.y), cell: cell, shadow: Box(x: at.x - half, y: far.y, width: half * 2, height: max(2, near.y - far.y)), shadowAlpha: hover > 0 ? 0 : 0.55,
                          scaleX: body.scaleX, scaleY: body.scaleY, shear: body.tilt, head: (headX, headY), speech: (at.x, at.y - up - h), touch: Box(x: at.x - w / 2, y: at.y - up - t, width: w, height: t))
    }
    /// 四套主题地上影子的颜色，照网页；星尘里浮着，没有影子。
    static func shade(_ look: DGLook) -> String {
        switch look { case .paper: "#4a3110"; case .survival: "#2c4664"; case .cyber, .stardust: "#000000" }
    }
    /// 头顶那张纸的中心有几个身高；五只个头不同，都跟着自己的头顶走，毛被按下去它也下去一点。
    static func paperHeight(shape: SRPetShape, body: SRPetBody) -> Double { shape.tall + 0.985 - SRPetShape.of(.peng).tall + body.fur.v * 0.3 }
    /// 纸慢慢晃，身子荡过去它反着歪一点。顺时针为正。
    static func paperTilt(body: SRPetBody, time: Double) -> Double { body.swing * 0.3 - sin(time / 0.7) * 0.04 }
    static func == (a: Self, b: Self) -> Bool { a.cell == b.cell && a.shadow == b.shadow && a.scaleX == b.scaleX && a.scaleY == b.scaleY && a.shear == b.shear && a.head == b.head && a.speech == b.speech }

    /// 气泡中间放在哪：跟着头，但不出屏；尾巴再往回挪，始终指着头。
    /// 屏幕窄、矮的时候气泡缩一号，网页同一套尺寸。letter 字多大，line 一行多高，above、side 是字到边，most 是字最宽多少，top 是最高到哪。
    struct Say: Equatable, Sendable { var letter = 16.0, line = 24.0, above = 13.0, side = 18.0, most = 234.0, top = 112.0 }
    static func say(width: Double, height: Double) -> Say {
        let narrow = width < 350, low = height < 620, side = narrow || low ? 14.0 : 18, most = min(270, width - 28) - side * 2
        if low { return Say(letter: 13, line: 18, above: 6, side: side, most: most, top: 98) }
        return narrow ? Say(letter: 14, line: 21, above: 9, side: side, most: most) : Say(most: most)
    }

    static func bubble(head: (x: Double, y: Double), width: Double, height: Double, screen: Double, top: Double, shift: Double = 18, gap: Double = 12) -> (x: Double, y: Double, tail: Double) {
        let margin = 14.0, x = min(max(head.x + shift, width / 2 + margin), max(width / 2 + margin, screen - width / 2 - margin))
        let reach = max(0, width / 2 - 22)
        return (x, max(top + height / 2, head.y - gap - height / 2), min(reach, max(-reach, head.x - x)))
    }
}

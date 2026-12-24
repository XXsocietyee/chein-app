import Foundation

/// 宠物头顶那张纸在哪、歪多少。它挂在宠物身上：个子高它就高，毛被按下去它跟着下去一点，身子荡过去它反着歪回来一点。
struct SRPetArtCap: Equatable, Sendable {
    /// 从脚底量，按身高算：往右、往上为正。
    var x: Double, y: Double
    /// 纸自己相对身子歪多少；画到屏幕上一共歪多少。弧度，顺时针为正。
    var lean: Double, angle: Double

    /// 网页是 0.985 个身高，那是阿蓬；它的头顶在 0.98，所以别的几只都比自己的头顶高这么一点。
    static let above = 0.985 - 0.98
    /// 横的 1.95 × 1.3，竖的 1.26 × 1.7，再缩到两成身高；在头后面一点点，下沿被毛挡住。
    static let scale = 0.2, behind = 0.02
    /// 拎着晃的时候绕着这儿转，五只一样。
    static let grip = 0.82

    /// tall 是这一只从脚到头顶（SRPetShape.tall），fur 是毛被按得往上（正）往下（负）挪了多少，swing 是身子荡过去多少（脚往右为正）。
    static func place(tall: Double, fur: Double = 0, swing: Double = 0, time: Double = 0, still: Bool = false) -> SRPetArtCap {
        let high = tall + above + fur * 0.3, s = sin(swing), c = cos(swing)
        let lean = swing * 0.3 - (still ? 0 : sin(time / 0.7) * 0.04)
        return SRPetArtCap(x: (grip - high) * s, y: high * c + grip * (1 - c), lean: lean, angle: lean - swing)
    }

    /// 摆成一样东西。size 是这一只现在多高（SRPetController.tall），lift 是它离地多高，mark 是盖的第几个章，0 是没盖。
    func item(_ code: String, at spot: DGGround, size: Double, lift: Double = 0, mark: Int = 0) -> SRPetArtItem {
        SRPetArtItem(code, at: DGGround(distance: spot.distance + Self.behind, x: spot.x + x * size), height: y * size + lift, scale: Self.scale * size, angle: angle, mark: mark)
    }
}

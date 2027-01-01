import Foundation

/// 小游戏里那颗骰子怎么翻。点数由规则给，这里只管从抛起到停住每一刻的朝向，同一刻算出来永远一样。
/// 二十面的形状、几号在哪、怎么平放，用掷骰那颗的 SRDieGeometry；六面的在这里。
struct SRPetPlayDie: Equatable, Sendable {
    let sides: Int
    /// 上一次停在哪一面，这一次从那里翻起。
    var from: Int, face: Int
    static let settle = 1.2, axis = SRDieMath.unit(DGVec3(11.5, 3, 9.5)), spin = 15.2

    init(sides: Int, from: Int, face: Int) { self.sides = sides; self.from = from; self.face = face }
    var radius: Double { sides == 20 ? 2.35 : 1.5 }
    /// 停稳时中心离地多高。
    var rest: Double { sides == 20 ? radius * SRDieGeometry.inner : radius }

    /// 一共转了多少：每磕一下慢到 0.62。
    static func turned(_ age: Double) -> Double {
        var t = max(0, age), hang = 1.0, w = spin, sum = 0.0
        while t > hang, hang > 0.05 { sum += w * hang; t -= hang; hang *= 0.42; w *= 0.62 }
        return sum + w * min(t, hang)
    }
    static func target(sides: Int, face: Int) -> SRQuat {
        if sides == 20 { return SRDieGeometry.rest(face: face, azimuth: 0) }
        return SRQuat(axis: DGVec3(0, 1, 0), angle: 0.35) * up(face)
    }
    /// 把六面骰的这一面转到朝天。
    static func up(_ face: Int) -> SRQuat {
        let x = DGVec3(1, 0, 0), z = DGVec3(0, 0, 1)
        switch face {
        case 6: return SRQuat(axis: x, angle: .pi)
        case 2: return SRQuat(axis: x, angle: -.pi / 2)
        case 5: return SRQuat(axis: x, angle: .pi / 2)
        case 3: return SRQuat(axis: z, angle: .pi / 2)
        case 4: return SRQuat(axis: z, angle: -.pi / 2)
        default: return .identity
        }
    }
    func turn(_ age: Double) -> SRQuat {
        let start = Self.target(sides: sides, face: from), end = Self.target(sides: sides, face: face)
        if age >= SRPetModeDie.length { return end }
        let rolled = (SRQuat(axis: Self.axis, angle: Self.turned(min(age, Self.settle))) * start).normalized
        return age <= Self.settle ? rolled : rolled.slerp(to: end, 1 - exp(-(age - Self.settle) * 12))
    }
    /// 二十面那颗一上来是从天上掉下来的，不是凭空出现。t 是开局几秒了。
    static func drop(_ t: Double) -> Double {
        let g = 17.0, first = (15 / g).squareRoot()
        if t < first { return 15 - g * t * t }
        var left = t - first, v = 2 * g * first * 0.42
        for _ in 0..<3 { let hang = v / g; if left < hang { return v * left - g * left * left }; left -= hang; v *= 0.42 }
        return 0
    }
    /// 磕了几下：每一下震一次。
    static func bounces(_ age: Double) -> Int { age < 1 ? 0 : age < 1.42 ? 1 : age < 1.6 ? 2 : 3 }

    struct Side: Equatable, Sendable { var number: Int, corners: [DGVec3], normal: DGVec3, right: DGVec3, up: DGVec3 }
    /// 六面骰的六个面，点数和网页贴图一样：对面相加是七。
    static let cube: [Side] = {
        let faces: [(Int, DGVec3, DGVec3)] = [(3, DGVec3(1, 0, 0), DGVec3(0, 1, 0)), (4, DGVec3(-1, 0, 0), DGVec3(0, 1, 0)), (1, DGVec3(0, 1, 0), DGVec3(0, 0, -1)), (6, DGVec3(0, -1, 0), DGVec3(0, 0, 1)), (2, DGVec3(0, 0, 1), DGVec3(0, 1, 0)), (5, DGVec3(0, 0, -1), DGVec3(0, 1, 0))]
        return faces.map { number, n, u in
            let r = SRDieMath.cross(u, n)
            func corner(_ a: Double, _ b: Double) -> DGVec3 { SRDieMath.add(SRDieMath.add(n, r, a), u, b) }
            return Side(number: number, corners: [corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1)], normal: n, right: r, up: u)
        }
    }()
    static let ico: [Side] = SRDieGeometry.faces.map { f in
        Side(number: f.number, corners: f.corners.map { SRDieGeometry.vertices[$0] }, normal: f.normal, right: SRDieMath.cross(f.up, f.normal), up: f.up)
    }
    var shape: [Side] { sides == 20 ? Self.ico : Self.cube }
}

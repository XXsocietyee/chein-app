import Foundation

/// 点数还没回来时接着滚的那一段。物理和 SRDiePlan 是同一套，只是每次落地补一口气，所以停不下来；
/// 任何时候都能从当时的位置、速度、转速接到一份计划上。
struct SRDieLoop: Sendable {
    /// 等超过这么久，外面该叫 returnToHand 了。
    static let patience = 6.0
    /// 最多准备这么长；没人来收，到头也得有个交代。
    static let longest = 12.0

    let hits: [(time: Double, strength: Double, wall: Bool)]
    let power: Double
    private let camera: DGCamera
    private let count: Int
    private let track: [Double], motion: [Double]

    init(throwing: SRDieThrow, camera: DGCamera, seed: UInt64) {
        var rng = DGRandom(seed: seed)
        let yard = SRDieYard(camera: camera), launch = SRDieLaunch(throwing, yard: yard, random: &rng)
        var body = SRDieRigid(launch: launch, walls: yard.walls)
        body.bounce = 0.74 + 0.1 * (launch.power - 0.4)
        body.seconds = Self.longest
        body.keepAlive = DGVec3(0, 0, -yard.middle)
        let paper = SRDieScratch(seconds: Self.longest), end = body.run(seed: rng.next(), into: paper)
        self.camera = camera
        power = launch.power
        count = end.count
        track = Array(UnsafeBufferPointer(start: paper.track, count: end.count * 7))
        motion = Array(UnsafeBufferPointer(start: paper.motion, count: end.count * 6))
        hits = paper.hits.filter { $0.time > 0.05 }.map { ($0.time, SRDieMath.clamp($0.force / 26, 0.06, 1), $0.plane > 0) }
    }

    func pose(at t: Double) -> (position: DGVec3, rotation: SRQuat) {
        let x = SRDieMath.clamp(t / SRDieRigid.frame, 0, Double(count - 1)), i = min(count - 2, Int(x)), k = x - Double(i), a = i * 7, b = a + 7
        return (DGVec3(track[a] + (track[b] - track[a]) * k, track[a + 1] + (track[b + 1] - track[a + 1]) * k, track[a + 2] + (track[b + 2] - track[a + 2]) * k),
                quat(i).slerp(to: quat(i + 1), k))
    }

    /// 当时的速度和转速（弧度/秒）。
    func motion(at t: Double) -> (velocity: DGVec3, spin: DGVec3) {
        let o = index(t) * 6
        return (DGVec3(motion[o], motion[o + 1], motion[o + 2]), DGVec3(motion[o + 3], motion[o + 4], motion[o + 5]))
    }

    /// 从 after 起最近的一个腾空的时刻接上去（最多晚三分之一秒）：正磕着地的那一格两边速度本来就不一样。返回接缝在第几秒，和从那一刻开始放的计划。
    func land(on face: Int, after t: Double, avoid: [(x: Double, y: Double, radius: Double)], tense: Double, seed: UInt64) -> (at: Double, plan: SRDiePlan) {
        var i = index(t)
        let stop = min(count - 1, i + 40)
        while i < stop && track[i * 7 + 1] < SRDieGeometry.radius + 0.35 { i += 1 }
        let at = Double(i) * SRDieRigid.frame, m = motion(at: at), o = i * 7
        let launch = SRDieLaunch(position: DGVec3(track[o], track[o + 1], track[o + 2]), rotation: quat(i), velocity: m.velocity, spin: m.spin, power: power)
        return (at, SRDiePlan.make(face: face, launch: launch, yard: SRDieYard(camera: camera), camera: camera, avoid: avoid, tense: tense, elapsed: at, seed: seed))
    }

    private func index(_ t: Double) -> Int { min(count - 1, max(0, Int((t / SRDieRigid.frame - 1e-9).rounded(.up)))) }
    private func quat(_ i: Int) -> SRQuat { let o = i * 7; return SRQuat(x: track[o + 3], y: track[o + 4], z: track[o + 5], w: track[o + 6]) }
}

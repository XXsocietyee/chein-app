import Foundation

/// 点数还没回来时接着滚的那一段。物理和 SRDiePlan 是同一套，只是每次落地补一口气，所以停不下来；
/// 任何时候都能从当时的位置、速度、转速接到一份计划上。
/// 结果多久没来就滚多久：头一段掷出去时算好，快放完了再往后接一段，每一段都是新算的，不重复。
struct SRDieLoop: Sendable {
    /// 自己不收：什么时候停、什么时候回手里，都由外面说。
    static let longest = Double.infinity
    /// 头一段算多长；后面每次接多长。
    static let first = 12.0, more = 3.0

    let power: Double
    private let camera: DGCamera
    private let tape: SRDieTape

    init(throwing: SRDieThrow, camera: DGCamera, seed: UInt64) {
        var rng = DGRandom(seed: seed)
        let yard = SRDieYard(camera: camera), launch = SRDieLaunch(throwing, yard: yard, random: &rng)
        self.camera = camera
        power = launch.power
        tape = SRDieTape(launch: launch, yard: yard, random: rng)
    }

    /// 到现在为止算好的磕碰，只会往后加。
    var hits: [(time: Double, strength: Double, wall: Bool)] { tape.reel(upTo: 0).hits }

    func pose(at t: Double) -> (position: DGVec3, rotation: SRQuat) {
        let x = max(0, t / SRDieRigid.frame), i = Int(x), k = x - Double(i), r = tape.reel(upTo: i + 1), p = r.position(i), q = r.position(i + 1)
        return (DGVec3(p.x + (q.x - p.x) * k, p.y + (q.y - p.y) * k, p.z + (q.z - p.z) * k), r.rotation(i).slerp(to: r.rotation(i + 1), k))
    }

    /// 当时的速度和转速（弧度/秒）。
    func motion(at t: Double) -> (velocity: DGVec3, spin: DGVec3) {
        let i = index(t)
        return tape.reel(upTo: i).motion(i)
    }

    /// 从 after 起最近的一个腾空的时刻接上去（最多晚三分之一秒）：正磕着地的那一格两边速度本来就不一样。返回接缝在第几秒，和从那一刻开始放的计划。
    func land(on face: Int, after t: Double, avoid: [(x: Double, y: Double, radius: Double)], tense: Double, seed: UInt64) -> (at: Double, plan: SRDiePlan) {
        var i = index(t)
        let stop = i + 40, r = tape.reel(upTo: stop)
        while i < stop && !r.isAloft(i) { i += 1 }
        let at = Double(i) * SRDieRigid.frame, m = r.motion(i)
        let launch = SRDieLaunch(position: r.position(i), rotation: r.rotation(i), velocity: m.velocity, spin: m.spin, power: power)
        return (at, SRDiePlan.make(face: face, launch: launch, yard: SRDieYard(camera: camera), camera: camera, avoid: avoid, tense: tense, elapsed: at, seed: seed))
    }

    private func index(_ t: Double) -> Int { max(0, Int((t / SRDieRigid.frame - 1e-9).rounded(.up))) }
}

/// 滚过的每一格，和怎么往后接。画面那条线和后台都会来读，用锁挡着。
private final class SRDieTape: @unchecked Sendable {
    /// 算好的那些格：位置三个、朝向四个；同一刻的速度、转速。
    struct Reel {
        var count = 0, track: [Double] = [], speeds: [Double] = [], hits: [(time: Double, strength: Double, wall: Bool)] = []

        func position(_ i: Int) -> DGVec3 { let o = i * 7; return DGVec3(track[o], track[o + 1], track[o + 2]) }
        func rotation(_ i: Int) -> SRQuat { let o = i * 7; return SRQuat(x: track[o + 3], y: track[o + 4], z: track[o + 5], w: track[o + 6]) }
        func motion(_ i: Int) -> (velocity: DGVec3, spin: DGVec3) {
            let o = i * 6
            return (DGVec3(speeds[o], speeds[o + 1], speeds[o + 2]), DGVec3(speeds[o + 3], speeds[o + 4], speeds[o + 5]))
        }
        func isAloft(_ i: Int) -> Bool { track[i * 7 + 1] >= SRDieGeometry.radius + 0.35 }
    }

    private let lock = NSLock(), yard: SRDieYard, power: Double
    private var reel = Reel(), rng: DGRandom

    init(launch: SRDieLaunch, yard: SRDieYard, random: DGRandom) {
        self.yard = yard; power = launch.power; rng = random
        add(from: launch, seconds: SRDieLoop.first)
    }

    /// 至少算到第 frame 格。不够就从最后一格接着算。
    func reel(upTo frame: Int) -> Reel {
        lock.lock()
        defer { lock.unlock() }
        while reel.count <= frame {
            let i = reel.count - 1, m = reel.motion(i)
            add(from: SRDieLaunch(position: reel.position(i), rotation: reel.rotation(i), velocity: m.velocity, spin: m.spin, power: power), seconds: SRDieLoop.more)
        }
        return reel
    }

    private func add(from launch: SRDieLaunch, seconds: Double) {
        var body = SRDieRigid(launch: launch, walls: yard.walls)
        body.bounce = 0.74 + 0.1 * (launch.power - 0.4)
        body.seconds = seconds
        body.keepAlive = DGVec3(0, 0, -yard.middle)
        let paper = SRDieScratch(seconds: seconds), end = body.run(seed: rng.next(), into: paper)
        let keep = seam(paper, count: end.count), isFirst = reel.count == 0, skip = isFirst ? 0 : 1, start = isFirst ? 0 : Double(reel.count - 1) * SRDieRigid.frame
        // 接上去的第一格就是上一段的最后一格，不记两遍
        reel.track += UnsafeBufferPointer(start: paper.track + skip * 7, count: (keep + 1 - skip) * 7)
        reel.speeds += UnsafeBufferPointer(start: paper.motion + skip * 6, count: (keep + 1 - skip) * 6)
        reel.count += keep + 1 - skip
        let last = Double(keep) * SRDieRigid.frame
        for h in paper.hits where h.time <= last && (!isFirst || h.time > 0.05) {
            reel.hits.append((start + h.time, SRDieMath.clamp(h.force / 26, 0.06, 1), h.plane > 0))
        }
    }

    /// 这一段留到第几格：最后一个正往上走、十来格里什么也不碰的时刻。
    /// 刚体每一段的头二十步不弹、不补气，接在半空里才看不出来。
    private func seam(_ s: SRDieScratch, count: Int) -> Int {
        let clear = 12
        var i = count - 1 - clear
        while i > count / 2 {
            let t = Double(i) * SRDieRigid.frame, until = t + Double(clear) * SRDieRigid.frame
            if s.track[i * 7 + 1] >= SRDieGeometry.radius + 0.35, s.motion[i * 6 + 1] > 4, !s.hits.contains(where: { $0.time > t && $0.time <= until }) { return i }
            i -= 1
        }
        return count - 1
    }
}

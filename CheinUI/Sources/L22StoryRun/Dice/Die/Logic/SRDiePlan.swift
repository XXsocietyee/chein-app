import Foundation

/// 松手那一下：手指速度（点/毫秒，屏幕坐标，往上是负）、骰子在哪、什么朝向。
struct SRDieThrow: Equatable, Sendable {
    var velocityX: Double, velocityY: Double, start: DGVec3, rotation: SRQuat
}

/// 一把滚完的全程，先算好再照着放。
/// 点数不参与物理：二十面体转一个对称角度外形完全一样，算完以后换一套等价的编号，朝玩家那一面就是 face。
struct SRDiePlan: Sendable {
    /// 第几秒停稳。
    private(set) var duration = 0.0
    /// 每磕一下：第几秒、多重（0…1）、是不是撞边。
    private(set) var hits: [(time: Double, strength: Double, wall: Bool)] = []
    /// 从这一刻起放慢：最后一次翻棱之前。
    private(set) var slowAt = 0.0
    /// 最后在争的几个数，最末一个是 face。
    private(set) var near: [Int] = []
    let face: Int
    /// 第一次磕地。换编号藏在这一下里，见 shown(at:)。
    private(set) var firstHit = 0.0
    /// 试了几种地面才挑中，只给测试和排查看。
    private(set) var tries = 0
    private(set) var score = 0.0, slide = 0.0

    private var track: [Double] = []         // 每一格 7 个数
    private var clock: [Double] = []         // 每一格在第几秒放
    private var turns: [Double] = []         // 每一格离停稳还要转多少弧度
    private var relabel = SRQuat.identity
    private var yaw = 0.0, shift = DGVec3(0, 0, 0), blendFrom = 0.0, blendTo = 1.0
    private var fixAxis = DGVec3(1, 0, 0), fixAngle = 0.0, simEnd = 0.0, floor = 0.0

    static let shortest = 2.0, longest = 3.45

    /// avoid 是屏幕上别的骰子（点，和 DGDieHandle.onScreen 同一个坐标）。
    static func make(face: Int, throwing: SRDieThrow, camera: DGCamera, avoid: [(x: Double, y: Double, radius: Double)],
                     tense: Double, seed: UInt64) -> SRDiePlan {
        var rng = DGRandom(seed: seed)
        let yard = SRDieYard(camera: camera), launch = SRDieLaunch(throwing, yard: yard, random: &rng)
        return make(face: face, launch: launch, yard: yard, camera: camera, avoid: avoid, tense: tense, elapsed: 0, seed: rng.next())
    }

    /// elapsed：等点数已经滚了多久，算进总长里。length：指定大概滚多久。
    static func make(face: Int, launch: SRDieLaunch, yard: SRDieYard, camera: DGCamera, avoid: [(x: Double, y: Double, radius: Double)],
                     tense: Double, elapsed: Double, seed: UInt64, radius: Double = SRDieGeometry.radius, length: Double? = nil) -> SRDiePlan {
        let t = tense.isFinite ? SRDieMath.clamp(tense, 0, 1) : 0
        let want = length ?? max(1.3, 1.7 + 1.3 * launch.power + 0.45 * t - elapsed)
        var body = SRDieRigid(launch: launch, radius: radius, walls: yard.walls)
        body.bounce = 0.74 + 0.1 * (launch.power - 0.4)
        let judge = SRDieJudge(yard: yard, camera: camera, avoid: avoid, radius: radius, power: launch.power, length: want)
        let paper = SRDieScratch(seconds: body.seconds)
        var best: SRDieJudge.Verdict?, tries = 0
        // 起手定了，只有地面那点不平在换。够好就停；次数有上限，手机上摊得完。
        while tries < 140 && (best == nil || best!.score > 0.4) {
            let end = body.run(seed: seed &+ UInt64(tries) &* 7919, into: paper)
            tries += 1
            if let v = judge.look(end, paper, beat: best?.score) { best = v }
        }
        var i = 1.0
        while best == nil && i < 12 {
            var heavy = body
            heavy.roll += i * 0.5
            heavy.bounce -= i * 0.04
            for j in 0..<40 where best == nil {
                let end = heavy.run(seed: seed &+ UInt64(i) &* 99_991 &+ UInt64(j) &* 7919, into: paper)
                tries += 1
                best = judge.look(end, paper, beat: nil)
            }
            i += 1
        }
        let total = length != nil ? 0.9...2.2 : max(1.2, 2.04 - elapsed)...max(2.1, 3.42 - elapsed)
        var plan = SRDiePlan(face: min(20, max(1, face)))
        plan.tries = tries
        if let best { plan.fill(best, radius: radius, total: total) } else { plan.fall(launch, judge: judge, radius: radius) }
        return plan
    }

    private init(face: Int) { self.face = face }

    private mutating func fill(_ b: SRDieJudge.Verdict, radius: Double, total: ClosedRange<Double>) {
        typealias M = SRDieMath
        let F = SRDieRigid.frame, n = b.count
        track = b.track
        floor = SRDieGeometry.inner * radius
        simEnd = Double(n - 1) * F
        let hitAt = b.hits.first { $0.time > 0.084 }?.time ?? min(0.3, simEnd / 3)

        // 歪掉的角度、出去的那一截：从第一次磕地起趁转得快一点点摊进去，慢下来之前摊完。
        yaw = b.yaw
        score = b.score
        slide = SRDieMath.length(b.shift)
        shift = b.shift
        blendFrom = hitAt
        blendTo = min(max(hitAt + 0.35, min(Double(b.turn - 50) * F, simEnd - 0.5)), simEnd - 0.3)
        if blendTo < blendFrom + 0.15 { blendFrom = max(0, min(blendFrom, simEnd - 0.4)); blendTo = simEnd - 0.02 }

        // 换一套等价的编号；三种转法里挑数字最正的。
        let f = SRDieGeometry.byNumber[b.face], mine = SRDieGeometry.byNumber[face]
        let upright = (0..<3).map { SRQuat(axis: f.normal, angle: Double($0) * 2 * .pi / 3) * f.frame }
            .max { (b.rotation * $0).rotate(DGVec3(0, 1, 0)).y < (b.rotation * $1).rotate(DGVec3(0, 1, 0)).y }!
        relabel = (upright * mine.frame.inverse).normalized

        // 差一点点没贴平的，摊到最后四分之一秒里。
        let down = SRDieGeometry.faces.map { b.rotation.rotate($0.normal) }.min { $0.y < $1.y }!
        let ax = M.cross(down, DGVec3(0, -1, 0)), s = M.length(ax)
        if s > 1e-9 { fixAxis = M.unit(ax); fixAngle = asin(min(1, s)) }

        // 最后一次翻棱前后放慢，慢到看得清是哪几个数在争。
        var rate = [Double](repeating: 1, count: n)
        for i in 0..<n {
            let d = Double(i - b.turn) * F, win = M.ease(d < 0 ? (d + 0.34) / 0.2 : (0.12 - d) / 0.1)
            if win > 0 {
                let j = max(0, min(n - 2, i)), w = quat(j).angle(to: quat(j + 1)) / F
                rate[i] = 1 - win * (1 - M.clamp(1.7 / max(0.4, w), 0.3, 0.7))
            }
        }
        var sums = [0.0]
        for r in rate { sums.append(sums[sums.count - 1] + r) }
        var smooth = rate
        for i in 0..<n {
            let a = max(0, i - 9), z = min(n - 1, i + 9)
            // 头几格保持原速，从等待那一段接过来才没有缝。
            smooth[i] = 1 + ((sums[z + 1] - sums[a]) / Double(z - a + 1) - 1) * min(1, Double(i) / 20)
        }
        // 总长不对就在第一次磕地以后整体快一点或慢一点，慢慢换挡，看不出来。
        let h0 = hitAt / F
        func gear(_ i: Int, _ k: Double) -> Double { 1 + (k - 1) * M.clamp((Double(i) - h0) / 30, 0, 1) }
        func sum(_ k: Double) -> Double { var t = 0.0; for i in 0..<(n - 1) { t += F / (smooth[i] * gear(i, k)) }; return t }
        let all = sum(1), aim = M.clamp(all, total.lowerBound, total.upperBound)
        var k = 1.0
        if abs(all - aim) > 0.005 {
            var lo = 0.45, hi = 2.0
            for _ in 0..<18 { let m = (lo + hi) / 2; if sum(m) > aim { lo = m } else { hi = m } }
            k = lo
        }
        clock = [0]
        clock.reserveCapacity(n)
        for i in 0..<(n - 1) { clock.append(clock[i] + F / (smooth[i] * gear(i, k))) }
        duration = clock[n - 1]
        measure()
        firstHit = time(ofSim: hitAt)
        slowAt = time(ofSim: max(0.1, Double(b.turn - 36) * F))
        hits = b.hits.filter { $0.time > 0.05 }.map { (time(ofSim: $0.time), M.clamp($0.force / 26, 0.06, 1), $0.plane > 0) }

        func names(_ i: Int) -> [Int] { SRDieGeometry.facing(quat(max(0, i)) * relabel, eye: b.eye) }
        let a = names(b.turn - 14), m = names(b.turn)
        for x in [a[0], m[0], m[1]] where x != face && !near.contains(x) && near.count < 2 { near.append(x) }
        near.append(face)
    }

    /// 几百种地面都停不稳时的退路：从手里划一道弧落到场地中间。没见它发生过，但不能没有。
    private mutating func fall(_ l: SRDieLaunch, judge: SRDieJudge, radius: Double) {
        typealias M = SRDieMath
        floor = SRDieGeometry.inner * radius
        let spot = judge.place(x: 0, distance: judge.yard.middle), end = DGVec3(spot.x, floor, -spot.d)
        let to = SRDieGeometry.rest(face: face, azimuth: atan2(-spot.x, spot.d)), n = Int(2.2 / SRDieRigid.frame) + 1
        for i in 0..<n {
            let u = Double(i) / Double(n - 1), e = 1 - pow(1 - u, 2), p = M.mix(l.position, end, e)
            let q = SRQuat(axis: DGVec3(-1, 0, 0), angle: 4 * .pi * (1 - e)) * l.rotation.slerp(to: to, e)
            let y = max(p.y + sin(u * .pi) * 2, floor + (SRDieGeometry.drop(q) * radius - floor))
            track += [p.x, y, p.z, q.x, q.y, q.z, q.w]
            clock.append(Double(i) * SRDieRigid.frame)
        }
        simEnd = clock[n - 1]
        duration = simEnd
        blendFrom = simEnd - 0.2
        blendTo = simEnd
        slowAt = duration * 0.7
        near = [face]
        measure()
    }

    private mutating func measure() {
        turns = [Double](repeating: 0, count: clock.count)
        for i in stride(from: clock.count - 2, through: 0, by: -1) { turns[i] = turns[i + 1] + quat(i).angle(to: quat(i + 1)) }
    }
    /// 第 at 秒离停稳还要转多少弧度。
    func left(at t: Double) -> Double { let g = grid(at: t); return turns[g.low] + (turns[g.high] - turns[g.low]) * g.part }

    /// 第 at 秒在哪两格中间、走了几成。
    private func grid(at t: Double) -> (low: Int, high: Int, part: Double) {
        let at = t.isFinite ? SRDieMath.clamp(t, 0, duration) : 0
        var lo = 0, hi = clock.count - 1
        while hi - lo > 1 { let m = (lo + hi) / 2; if clock[m] <= at { lo = m } else { hi = m } }
        let span = clock[hi] - clock[lo]
        return (lo, hi, span > 0 ? (at - clock[lo]) / span : 1)
    }

    private func quat(_ i: Int) -> SRQuat { let o = i * 7; return SRQuat(x: track[o + 3], y: track[o + 4], z: track[o + 5], w: track[o + 6]) }

    private func time(ofSim t: Double) -> Double {
        let x = SRDieMath.clamp(t / SRDieRigid.frame, 0, Double(clock.count - 1)), i = min(clock.count - 2, Int(x))
        return clock[i] + (clock[i + 1] - clock[i]) * (x - Double(i))
    }

    /// 第 at 秒在哪、什么朝向。编号从头到尾是换好的那一套，所以中间没有任何跳。
    func pose(at t: Double) -> (position: DGVec3, rotation: SRQuat) {
        let r = raw(at: t)
        return (r.position, r.rotation * relabel)
    }

    /// 画面上用这个：第一次磕地以前还是手里那套编号，磕的那一下转得最快，换过去看不见。外形完全一样，只有数字换了位置。
    func shown(at t: Double) -> (position: DGVec3, rotation: SRQuat) { t < firstHit ? raw(at: t) : pose(at: t) }

    private func raw(at t: Double) -> (position: DGVec3, rotation: SRQuat) {
        typealias M = SRDieMath
        let (lo, hi, k) = grid(at: t), a = lo * 7, b = hi * 7
        var p = DGVec3(track[a] + (track[b] - track[a]) * k, track[a + 1] + (track[b + 1] - track[a + 1]) * k, track[a + 2] + (track[b + 2] - track[a + 2]) * k)
        var q = quat(lo).slerp(to: quat(hi), k)
        let sim = (Double(lo) + k) * SRDieRigid.frame, u = M.ease((sim - (simEnd - 0.25)) / 0.25)
        if u > 0 {
            if fixAngle > 0 { q = SRQuat(axis: fixAxis, angle: fixAngle * u) * q }
            p.y += (floor - p.y) * u
        }
        let c = M.ease((sim - blendFrom) / (blendTo - blendFrom))
        if c > 0 {
            q = SRQuat(axis: DGVec3(0, 1, 0), angle: yaw * c) * q
            p.x += shift.x * c
            p.z += shift.z * c
        }
        return (p, q.normalized)
    }
}

/// 给滚完的一把打分：歪了几度、出界多少、压到别人多少、收得好不好看。分低的好。
struct SRDieJudge {
    let yard: SRDieYard, camera: DGCamera, avoid: [(x: Double, y: Double, radius: Double)]
    let radius: Double, power: Double, length: Double

    struct Verdict {
        var score: Double, face: Int, turn: Int, yaw: Double, shift: DGVec3, eye: DGVec3
        var count: Int, hits: [SRDieHit], rotation: SRQuat, track: [Double]
    }

    private func overlap(_ x: Double, _ d: Double) -> Double {
        var m = 0.0
        for a in avoid {
            let s = camera.project(DGGround(distance: d, x: x), height: SRDieGeometry.inner * radius)
            let gap = ((s.x - a.x) * (s.x - a.x) + (s.y - a.y) * (s.y - a.y)).squareRoot()
            m = max(m, a.radius + radius * s.scale + 6 - gap)
        }
        return m
    }

    /// 离原处最近、整颗在画面里、又不压着别人的一处。
    func place(x: Double, distance: Double) -> (x: Double, d: Double) {
        typealias M = SRDieMath
        let nearest = yard.near + radius, d0 = M.clamp(distance, nearest, max(nearest, yard.far)), h0 = max(0, yard.half(d0, radius: radius)), x0 = M.clamp(x, -h0, h0)
        guard overlap(x0, d0) > 0 else { return (x0, d0) }
        var best = 1e9, out = (x0, d0)
        for j in 0...20 {
            let d = nearest + max(0, yard.far - nearest) * Double(j) / 20, h = max(0, yard.half(d, radius: radius))
            for i in 0...20 {
                let p = -h + 2 * h * Double(i) / 20, dx = p - x, dz = d - distance
                let m = (dx * dx + dz * dz).squareRoot() + overlap(p, d) * 9
                if m < best { best = m; out = (p, d) }
            }
        }
        return out
    }

    func look(_ end: SRDieRigid.End, _ s: SRDieScratch, beat: Double?) -> Verdict? {
        guard end.calm else { return nil }
        typealias M = SRDieMath
        let F = SRDieRigid.frame, dist = -end.position.z, spot = place(x: end.position.x, distance: dist)
        let shift = DGVec3(spot.x - end.position.x, 0, dist - spot.d), out = M.length(shift), lap = overlap(spot.x, spot.d)
        let base = lap * 0.06 + out * 0.5 + abs(end.time - length) * 1.1
        if let beat, base >= beat { return nil }        // 已经比不过了，后面的不用算
        let az = atan2(-spot.x, spot.d)
        var e = 9.0, face = 0, top = 0, high = -9.0
        for f in SRDieGeometry.faces {
            let n = end.rotation.rotate(f.normal)
            if n.y > high { high = n.y; top = f.number }
            if abs(n.y - 1 / 3.0) > 0.05 { continue }
            let raw = atan2(n.x, n.z) - az, d = atan2(sin(raw), cos(raw))
            if abs(d) < abs(e) { e = d; face = f.number }
        }
        guard face > 0 else { return nil }
        let yaw = M.clamp(e, -0.2, 0.2) - e
        // 最后一次翻倒：朝天那一面最后一次换人是在哪一刻、翻过棱的时候多慢。
        let up = DGVec3(0, 1, 0), topNormal = SRDieGeometry.byNumber[top].normal
        var turn = 0, i = end.count - 2
        while i > 0 {
            // 朝天那面还明显朝天就不用挨个比，省掉大半。
            let q = s.rotation(i)
            if q.rotate(topNormal).y < 0.94 && SRDieGeometry.facing(q, eye: up)[0] != top { turn = i; break }
            i -= 1
        }
        var slowest = 99.0
        i = max(1, turn - 8)
        while i < min(end.count - 2, turn + 9) { slowest = min(slowest, s.rotation(i).angle(to: s.rotation(i + 1)) / F); i += 1 }
        let T = Double(turn) * F, eye = DGVec3(sin(az) * cos(SRDieGeometry.gaze), sin(SRDieGeometry.gaze), cos(az) * cos(SRDieGeometry.gaze))
        let before = SRDieGeometry.facing(s.rotation(max(0, turn - 26)), eye: eye)[0]
        var mess = 0.0, bump = 0.0, h = 2
        while h < min(6, s.hits.count) {
            let a = s.hits[h].time - s.hits[h - 1].time, b = s.hits[h - 1].time - s.hits[h - 2].time
            if a > b * 1.3 { mess += 1 }
            h += 1
        }
        for hit in s.hits where hit.plane == 3 { bump += hit.force * 0.03 }
        var score = base + abs(yaw) * 0.9 + abs(e) * 0.5 + M.clamp((slowest - 1.2) * 0.16, 0, 0.7) + mess * 0.24
        score += max(0, end.time - T - 0.55) * 0.9 + max(0, 1.05 + 0.45 * power - T) * 0.9 + bump
        score += (s.hits.count < 5 ? 0.3 : 0) + (before == face ? 0.25 : 0)
        if let beat, score >= beat { return nil }
        return Verdict(score: score, face: face, turn: turn, yaw: yaw, shift: shift, eye: eye, count: end.count, hits: s.hits, rotation: end.rotation,
                       track: Array(UnsafeBufferPointer(start: s.track, count: end.count * 7)))
    }
}

import Foundation

/// 松手那一下：手指速度（点/毫秒，屏幕坐标，往上是负）、骰子在哪、什么朝向。
struct SRDieThrow: Equatable, Sendable {
    var velocityX: Double, velocityY: Double, start: DGVec3, rotation: SRQuat
}

/// 一把从出手到停的全程，先算好再照着放。放的速度恒为 1：第几秒就是算的时候的第几秒，不快不慢，也不挪不拧。
struct SRDieTrack: Sendable {
    /// 每磕一下：第几秒、力（第一下 1，后面只会更小）、是不是撞边、撞上去多快、在哪。
    struct Hit: Equatable, Sendable { var time: Double, strength: Double, wall: Bool, speed: Double, x: Double, z: Double }

    let launch: SRDieLaunch
    /// 第几秒停稳。
    private(set) var duration = 0.0
    private(set) var hits: [Hit] = []
    /// 每次飞起来的最高点：第几秒、比平放时高几颗骰子。
    private(set) var peaks: [(time: Double, height: Double)] = []
    /// 第一次磕地；最高点。
    private(set) var firstHit = 0.0, apex = 0.0
    /// 立着转的那一把：第几秒歪过了、快倒。没立起来是 0。
    private(set) var fall = 0.0
    /// 朝天那一面最后一次换人以前一点：还在争的那几面。
    private(set) var tenseAt = 0.0
    /// 只给测试和排查看：试了几把、几分、是不是样样都在范围里。
    fileprivate(set) var tries = 0
    private(set) var score = 0.0, fits = false

    private var frames: [Double] = []         // 每一格 7 个数
    private var turns: [Double] = []          // 每一格离停稳还要转多少弧度
    private var eye = DGVec3(0, 0, 1)

    fileprivate init(_ launch: SRDieLaunch, _ end: SRDieRigid.End, _ s: SRDieScratch, _ v: SRDieJudge.Verdict, die: Double) {
        self.launch = launch
        duration = end.time
        fall = end.fall
        score = v.score; fits = v.fits; eye = v.eye
        frames = Array(UnsafeBufferPointer(start: s.track, count: end.count * 7))
        let real = s.hits.filter { $0.time > 0.05 && $0.time <= end.time }, most = max(1, real.first { $0.plane == 0 }?.force ?? 1)
        var last = 1.0
        for h in real {
            last = min(last, h.force / most)
            hits.append(Hit(time: h.time, strength: last, wall: h.plane > 0, speed: h.speed, x: h.x, z: h.z))
        }
        peaks = s.peaks.map { (time: $0.time, height: $0.height / die) }
        firstHit = real.first { $0.plane == 0 }?.time ?? duration
        apex = peaks.first?.time ?? 0
        turns = [Double](repeating: 0, count: end.count)
        for i in stride(from: end.count - 2, through: 0, by: -1) { turns[i] = turns[i + 1] + quat(i).angle(to: quat(i + 1)) }
        // 朝天那一面最后一次换人是在哪一刻。
        let up = DGVec3(0, 1, 0), top = SRDieGeometry.facing(end.rotation, eye: up)[0], normal = SRDieGeometry.byNumber[top].normal
        var i = end.count - 2
        while i > 0 {
            let q = quat(i)
            if q.rotate(normal).y < 0.94 && SRDieGeometry.facing(q, eye: up)[0] != top { break }
            i -= 1
        }
        tenseAt = max(firstHit, Double(i) * SRDieRigid.frame - 0.3)
    }

    /// 几面在争：最后一次翻过去以前、翻的那一刻、停稳以后，朝着人的是哪几面（没换编号以前的号）。
    fileprivate var rivals: [Int] {
        let i = Int((tenseAt + 0.3) / SRDieRigid.frame)
        return [i - 14, i].flatMap { SRDieGeometry.facing(quat(min(turns.count - 1, max(0, $0))), eye: eye) }
    }

    private func quat(_ i: Int) -> SRQuat { let o = i * 7; return SRQuat(x: frames[o + 3], y: frames[o + 4], z: frames[o + 5], w: frames[o + 6]) }
    private func grid(_ t: Double) -> (low: Int, part: Double) {
        let x = t.isFinite ? SRDieMath.clamp(t, 0, duration) / SRDieRigid.frame : 0, i = max(0, min(turns.count - 2, Int(x)))
        return (i, SRDieMath.clamp(x - Double(i), 0, 1))
    }
    /// 第 t 秒离停稳还要转多少弧度。
    func left(at t: Double) -> Double { let g = grid(t); return turns[g.low] + (turns[g.low + 1] - turns[g.low]) * g.part }

    /// 第 t 秒在哪、什么朝向。停稳以后永远是最后那一格。
    func pose(at t: Double) -> (position: DGVec3, rotation: SRQuat) {
        let g = grid(t), a = g.low * 7, b = a + 7, k = g.part
        return (DGVec3(frames[a] + (frames[b] - frames[a]) * k, frames[a + 1] + (frames[b + 1] - frames[a + 1]) * k, frames[a + 2] + (frames[b + 2] - frames[a + 2]) * k),
                quat(g.low).slerp(to: quat(g.low + 1), k))
    }
}

/// 点数到了：这一把加上「朝玩家那一面是几」。
/// 点数不参与物理：二十面体转一个对称角度外形完全一样，换一套等价的编号，停下来朝玩家那一面就是 face。
struct SRDiePlan: Sendable {
    let track: SRDieTrack, face: Int
    /// 从第几秒起用新编号。空中就到的，藏在第一次磕地那一下；立着转的时候才到的，当时正转得最快，马上换。
    let since: Double
    private let relabel: SRQuat
    /// 最后在争的几个数，最末一个是 face。
    let near: [Int]

    init(track: SRDieTrack, face number: Int, now: Double = 0) {
        let face = min(20, max(1, number)), end = track.pose(at: track.duration), up = DGVec3(0, 1, 0)
        self.track = track
        self.face = face
        since = max(track.firstHit, now)
        // 三种转法里挑数字最正的。
        let f = SRDieGeometry.byNumber[SRDieJudge.front(end.rotation, at: end.position)], mine = SRDieGeometry.byNumber[face]
        let upright = (0..<3).map { SRQuat(axis: f.normal, angle: Double($0) * 2 * .pi / 3) * f.frame }
            .max { (end.rotation * $0).rotate(up).y < (end.rotation * $1).rotate(up).y }!
        let change = (upright * mine.frame.inverse).normalized
        relabel = change
        // 老号上的那一面，换完以后写的是几。
        var list: [Int] = []
        for old in track.rivals {
            let n = change.inverse.rotate(SRDieGeometry.byNumber[old].normal)
            let new = SRDieGeometry.faces.max { SRDieMath.dot($0.normal, n) < SRDieMath.dot($1.normal, n) }!.number
            if new != face && !list.contains(new) && list.count < 2 { list.append(new) }
        }
        near = list + [face]
    }

    var duration: Double { track.duration }
    /// 换好编号的样子，从头到尾同一套。
    func pose(at t: Double) -> (position: DGVec3, rotation: SRQuat) { let r = track.pose(at: t); return (r.position, (r.rotation * relabel).normalized) }
    /// 画面上用这个：since 以前还是手里那套编号。外形完全一样，只有数字换了位置。
    func shown(at t: Double) -> (position: DGVec3, rotation: SRQuat) { t < since ? track.pose(at: t) : pose(at: t) }
}

/// 给滚完的一把打分：弹得高不高、停多久、停在哪、朝人那一面偏多少、压没压到别人。分低的好。
struct SRDieJudge: Sendable {
    let yard: SRDieYard, camera: DGCamera, avoid: [(x: Double, y: Double, radius: Double)]
    let radius: Double, heft: SRDieHeft
    /// 从出手到停几秒算好；nil 是不管弹多高、滚多久（宠物那颗原地滚）。
    var length: ClosedRange<Double>?

    struct Verdict: Sendable { var score: Double, fits: Bool, eye: DGVec3 }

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

    /// 平放在 position 的骰子，朝着人的是几。人的高度看过去的那一圈侧面里，正对着的那一面。
    static func front(_ q: SRQuat, at p: DGVec3) -> Int {
        let az = atan2(-p.x, -p.z)
        return SRDieGeometry.facing(q, eye: DGVec3(sin(az) * cos(SRDieGeometry.gaze), sin(SRDieGeometry.gaze), cos(az) * cos(SRDieGeometry.gaze)))[0]
    }

    func look(_ end: SRDieRigid.End, _ s: SRDieScratch, standing: Bool) -> Verdict {
        typealias M = SRDieMath
        func off(_ v: Double, _ r: ClosedRange<Double>) -> Double { max(0, max(r.lowerBound - v, v - r.upperBound)) }
        let x = end.position.x, d = -end.position.z, az = atan2(-x, d), die = 2 * radius
        let eye = DGVec3(sin(az) * cos(SRDieGeometry.gaze), sin(SRDieGeometry.gaze), cos(az) * cos(SRDieGeometry.gaze))
        // 一样都不能差的：停稳、不压别人、整颗在画面里、在场地里、后一下比前一下低。
        let lap = max(0, overlap(x, d)), side = max(0, abs(x) - max(0, yard.half(d, radius: radius)))
        let front = yard.near + SRDieGeometry.inner * radius - 0.1 - d, back = d - yard.far - heft.spare, deep = max(0, max(front, back))
        var worse = 0.0, i = 1
        while i < s.peaks.count { if s.peaks[i].height >= s.peaks[i - 1].height { worse += 1 }; i += 1 }
        // 朝人的那一面偏多少。
        let n = end.rotation.rotate(SRDieGeometry.byNumber[Self.front(end.rotation, at: end.position)].normal), raw = atan2(n.x, n.z) - az, skew = abs(atan2(sin(raw), cos(raw)))
        var bad = lap * 0.1 + side + deep * 0.5 + worse * 6 + max(0, skew - heft.skew) * 4
        if lap > 0 { bad += 0.5 }
        if !end.calm { bad += 9 }
        if abs(n.y - 1 / 3.0) > 0.05 { bad += 3 }
        if standing {
            bad += end.fall > 0 ? off(end.fall, heft.spell) : 3
        } else if let length {
            let second = s.peaks.count > 1 ? s.peaks[1].height / die : 0, third = s.peaks.count > 2 ? s.peaks[2].height / die : 0
            bad += off(end.time + heft.push, length) * 1.5 + off(second, heft.second) * 5 + off(third, heft.third) * 5
        }
        let walls = s.hits.filter { $0.plane > 0 }.count
        return Verdict(score: bad + skew * 0.4 + Double(walls) * 0.1, fits: bad == 0, eye: eye)
    }
}

/// 算好多把，挑一把自己就停得好的。各把的差别只在出手那一点点。
struct SRDieSeek: Sendable {
    let thrown: SRDieThrow, camera: DGCamera, avoid: [(x: Double, y: Double, radius: Double)]
    var heft = SRDieHeft.standard

    /// 离手那一刻的样子：起点换成推完以后的位置、朝向，挑的都从那儿出发。
    static func leaving(_ push: SRDiePush, _ t: SRDieThrow) -> SRDieThrow {
        let at = push.pose(at: push.seconds)
        return SRDieThrow(velocityX: t.velocityX, velocityY: t.velocityY, start: at.position, rotation: at.rotation)
    }

    var yard: SRDieYard {
        var y = SRDieYard(camera: camera)
        y.walls[2].offset = -y.far - 1.8 - heft.spare      // 远处那条边往后让一点，靠自己停住，不靠撞
        if !avoid.isEmpty {
            // 场地中间那一排，不压着对手的地方在哪，就往哪儿落。
            y.lane = SRDieJudge(yard: y, camera: camera, avoid: avoid, radius: SRDieGeometry.radius, heft: heft, length: nil).place(x: 0, distance: y.middle).x
        }
        return y
    }
    /// 说的是不是同一下：起手、镜头、别的骰子都没变，先算好的那一把才能用。
    func matches(_ o: SRDieSeek?) -> Bool {
        guard let o, camera == o.camera, avoid.count == o.avoid.count, thrown.velocityX == o.thrown.velocityX, thrown.velocityY == o.thrown.velocityY else { return false }
        return SRDieMath.length(SRDieMath.sub(thrown.start, o.thrown.start)) < 1e-6 && thrown.rotation.angle(to: o.thrown.rotation) < 1e-6
            && zip(avoid, o.avoid).allSatisfy { abs($0.x - $1.x) < 1 && abs($0.y - $1.y) < 1 && abs($0.radius - $1.radius) < 1 }
    }
    /// 现在几点，纳秒。
    static func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }

    /// 出手：最多试 tries 把；until 是到这个时刻就交卷（纳秒）。
    func toss(seed: UInt64, tries: Int, until: UInt64? = nil) -> SRDieTrack {
        let yard = self.yard, thrown = self.thrown, heft = self.heft
        let judge = SRDieJudge(yard: yard, camera: camera, avoid: avoid, radius: SRDieGeometry.radius, heft: heft, length: heft.length)
        return Self.search(judge, seed: seed, tries: tries, until: until) { SRDieLaunch(thrown, yard: yard, heft: heft, random: &$0) }
    }

    /// 松手那一刻叫：后台几条线程马上开始找，主线程不等。手还推着的那几十毫秒里找，离手以前定下来，
    /// 所以空中这一段从头到尾就是定下来的那一把，不会再变。
    func hunt(seed: UInt64) -> SRDieHunt {
        let until = Self.now() + UInt64(max(0, heft.push * 0.95) * 1_000_000_000), box = SRDieHunt(), seek = self
        for i in 0..<4 {
            DispatchQueue.global(qos: .userInteractive).async {
                // 一小份一小份地找，找着更好的就交，随时都拿得走。
                var part: UInt64 = 0
                while !box.isDone, Self.now() < until {
                    box.keep(seek.toss(seed: seed &+ UInt64(i) &* 1_000_003 &+ part &* 15_485_863, tries: 40, until: until))
                    part += 1
                }
            }
        }
        return box
    }

    /// 当场就要：主线程最多占 3 毫秒。
    func quick(seed: UInt64) -> SRDieTrack { toss(seed: seed, tries: 200, until: Self.now() + 2_500_000) }

    /// 结果没到：空中这一段和 track 一模一样，磕地以后立起来转的一把。
    func standing(after track: SRDieTrack, seed: UInt64, tries: Int, until: UInt64? = nil) -> SRDieTrack {
        let yard = self.yard, heft = self.heft, at = track.pose(at: track.firstHit).position
        let judge = SRDieJudge(yard: yard, camera: camera, avoid: avoid, radius: SRDieGeometry.radius, heft: heft, length: nil)
        let paper = SRDieScratch(seconds: 6)
        var body = SRDieRigid(launch: track.launch, walls: yard.walls), best: SRDieTrack?, i = 0
        body.heft = heft
        body.seconds = 6
        while i < tries && (best == nil || !best!.fits || best!.score > heft.fine) {
            if best != nil, let until, Self.now() > until { break }
            var r = DGRandom(seed: seed &+ UInt64(i) &* 7919)
            func u() -> Double { Double.random(in: 0..<1, using: &r) * 2 - 1 }
            let way = u() < 0 ? -1.0 : 1
            body.top = SRDieTop(spin: way * heft.top * (1 + u() * 0.08), turns: 3, x: SRDieMath.clamp(-at.x * 0.4, -1.5, 1.5) + u(), z: SRDieMath.clamp(-yard.middle - at.z, -2, 2) + u())
            let end = body.run(paper), v = judge.look(end, paper, standing: true)
            if best == nil || v.score < best!.score { body.fill(paper); best = SRDieTrack(track.launch, end, paper, v, die: 2 * SRDieGeometry.radius) }
            i += 1
        }
        best!.tries = i
        return best!
    }

    /// 六把里五把只要样样都在范围里的，弹得不对刚离地就扔掉，不往下算；另一把放宽一点，找不到好的时候有得用。
    static func search(_ judge: SRDieJudge, seed: UInt64, tries: Int, until: UInt64? = nil, seconds: Double = 4, launch: (inout DGRandom) -> SRDieLaunch) -> SRDieTrack {
        var first = DGRandom(seed: seed)
        let heft = judge.heft, paper = SRDieScratch(seconds: seconds), die = 2 * judge.radius
        var body = SRDieRigid(launch: launch(&first), radius: judge.radius, walls: judge.yard.walls), best: SRDieTrack?, i = 0
        body.heft = heft
        body.seconds = seconds
        let strict = (second: heft.second, third: heft.third)
        let loose = (second: heft.second.lowerBound * 0.5...heft.second.upperBound * 1.3, third: heft.third.lowerBound * 0.3...heft.third.upperBound * 1.5)
        while i < tries && (best == nil || !best!.fits || best!.score > heft.fine) {
            if i % 8 == 7, let until, now() > until { break }
            var r = DGRandom(seed: seed &+ UInt64(i) &* 7919)
            body.launch = launch(&r)
            if judge.length != nil { body.guide = i % 6 == 5 ? loose : strict }
            i += 1
            let end = body.run(paper)
            guard end.calm else { continue }
            let v = judge.look(end, paper, standing: false)
            if best == nil || v.score < best!.score { body.fill(paper); best = SRDieTrack(body.launch, end, paper, v, die: die) }
        }
        // 一把都没找着（算得太慢）：不挑弹多高，停得稳就行。
        body.guide = nil
        var j = 0
        while best == nil || j < 12 && !best!.fits && best!.score > 2 {
            var r = DGRandom(seed: seed &+ UInt64(j) &* 104_729)
            body.launch = launch(&r)
            j += 1
            let end = body.run(paper), v = judge.look(end, paper, standing: false)
            if best == nil || v.score < best!.score { body.fill(paper); best = SRDieTrack(body.launch, end, paper, v, die: die) }
        }
        best!.tries = i + j
        return best!
    }
}

/// 几条线程找到的放一处，留最好的。
final class SRDieHunt: @unchecked Sendable {
    private let lock = NSLock()
    private var best: SRDieTrack?, taken = false
    fileprivate func keep(_ t: SRDieTrack) {
        lock.lock(); defer { lock.unlock() }
        if best == nil || t.score < best!.score { best = t }
    }
    /// 够好了，或者已经拿走了，别再找。
    fileprivate var isDone: Bool {
        lock.lock(); defer { lock.unlock() }
        return taken || best.map { $0.fits && $0.score < 0.12 } == true
    }
    /// 拿走到现在为止最好的一把；一把都还没有是 nil。
    func take() -> SRDieTrack? {
        lock.lock(); defer { lock.unlock() }
        taken = true
        return best
    }
}

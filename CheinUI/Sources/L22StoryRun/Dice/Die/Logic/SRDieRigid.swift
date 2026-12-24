import Foundation

/// 场地：能停在离镜头多远到多远，四条看不见的边，撞上会弹回来。
struct SRDieYard: Sendable {
    struct Wall: Sendable { var x: Double, z: Double, offset: Double }
    var focal: Double, width: Double, horizon: Double, near: Double, far: Double
    var walls: [Wall]
    /// 第一下最多落到多靠右：右边站着对手那颗时往左让。
    var lane = 1e9

    init(camera: DGCamera, near: Double? = nil, far: Double? = nil) {
        let f = camera.focal, hz = camera.horizon, eye = DGCamera.eye
        focal = f
        width = camera.width
        horizon = hz
        self.near = near ?? eye * f / max(20, camera.line(0.885) - hz)
        self.far = far ?? (eye - 1.4) * f / max(20, camera.line(0.655) - hz)
        let k = (camera.width / 2 - 12) / f, l = (1 + k * k).squareRoot()
        walls = [Wall(x: 1 / l, z: -k / l, offset: 0), Wall(x: -1 / l, z: -k / l, offset: 0),
                 Wall(x: 0, z: 1, offset: -self.far - 1.8), Wall(x: 0, z: -1, offset: self.near)]
    }

    var middle: Double { (near + SRDieGeometry.radius + far) / 2 }
    /// 这么远的地方，中心最多能偏到多左多右，整颗还在画面里（多留 16 点）。
    func half(_ d: Double, radius: Double) -> Double { width / 2 * d / focal - radius - 16 * d / focal }
    /// 这么远的地方，中心最高能到多高，整颗还在 brow 那一行以下。
    func ceiling(_ d: Double, radius: Double, brow: Double) -> Double { DGCamera.eye - (brow - horizon) * d / focal - radius * 1.04 }
}

/// 一下磕碰：第几秒、冲量、磕的是哪一面（0 是地）、撞上去多快、中心在哪。
struct SRDieHit: Equatable, Sendable { var time: Double, force: Double, plane: Int, speed: Double, x: Double, z: Double }

/// 起手：位置、朝向、速度、转速、力气。随机只在这里有。
struct SRDieLaunch: Sendable {
    var position: DGVec3, rotation: SRQuat, velocity: DGVec3, spin: DGVec3, power: Double

    /// 手指的速度（点/毫秒）决定抛多高、往哪边；几乎没动就当点了一下按钮。random 只管那一点点差别。
    init(_ t: SRDieThrow, yard: SRDieYard, heft: SRDieHeft = .standard, random r: inout DGRandom) {
        typealias M = SRDieMath
        func u() -> Double { Double.random(in: 0..<1, using: &r) * 2 - 1 }
        let ok = t.velocityX.isFinite && t.velocityY.isFinite
        let fx = ok ? t.velocityX : 0, fy = ok ? t.velocityY : 0, speed = (fx * fx + fy * fy).squareRoot(), tap = speed < 0.12
        let R = SRDieGeometry.radius, floor = SRDieGeometry.inner * R, g = heft.g
        var p = t.start
        if p.y < floor { p.y = floor }
        let pw = tap ? 0.45 : M.clamp(speed / 2.6, 0.08, 1)
        // 往前：第一下落在场地里，还留着往前滚的地方。先按大约一秒的空中估，多高定了再细算。
        let eager = tap ? 1.0 : 0.6 + 0.6 * M.clamp(-fy / 2.6, 0, 1)
        let fwd = eager * heft.fwd * (1 + u() * heft.vary)
        let to = M.clamp(-p.z + fwd, yard.near + R * 0.5, yard.middle), wide = max(0.5, yard.half(to, radius: R)) * 0.7
        // 要到多高：点按钮照 up，甩的看力气；手已经举高了就少抛一点，再高也不压到屏幕最上面。
        let button = p.y + heft.up * heft.up / (2 * g), swung = floor + 2 * R * (heft.low + (heft.high - heft.low) * pw)
        let want = (tap ? button : swung) + u() * heft.vary * R * 0.3
        let half = yard.ceiling((to - p.z) / 2, radius: R, brow: heft.brow), full = yard.ceiling(to, radius: R, brow: heft.brow), most = floor + 2 * R * heft.high
        let top = min(min(want, most), min(half, full))
        let lift = (2 * g * max(R * 0.3, top - p.y)).squareRoot()
        let air = (lift + (lift * lift + 2 * g * max(0, p.y - R)).squareRoot()) / g
        let side = tap ? -p.x * 0.5 : fx * heft.swing
        let x = M.clamp(p.x + (side + u() * heft.vary * heft.fwd) * air, -wide, max(-wide, min(wide, yard.lane)))
        velocity = DGVec3((x - p.x) / air, lift, -(to + p.z) / air)
        // 滚的方向跟走的方向对得上：转轴横在走的方向上，再歪一点点。
        let along = M.unit(DGVec3(velocity.z, 0, -velocity.x)), stray = DGVec3(u(), u(), u())
        let axis = M.unit(M.add(M.length(along) > 0 ? along : DGVec3(-1, 0, 0), stray, heft.stray))
        spin = M.scale(axis, heft.spin * (0.9 + 0.25 * pw) * (1 + u() * heft.vary))
        position = p
        rotation = t.rotation.normalized
        power = pw
    }

    init(position: DGVec3, rotation: SRQuat, velocity: DGVec3, spin: DGVec3, power: Double) {
        self.position = position; self.rotation = rotation; self.velocity = velocity; self.spin = spin; self.power = power
    }
}

/// 手推的那一小会儿：从手里这一刻的位置、速度、转速，匀匀地加到出手的速度，不顿一下也不跳一下。
/// 放开手指就开始推，推完才离手；这几十毫秒后台正好把好多把算完、挑好。
struct SRDiePush: Sendable {
    let from: SRDieLaunch, velocity: DGVec3, spin: DGVec3, seconds: Double

    /// from 是手里这一刻的样子（velocity、spin 是手带着它走的）；thrown 是手指甩的力。离手时该多快，和离手时在哪互相牵着，来回几遍就准了。
    init(from: SRDieLaunch, thrown: SRDieThrow, yard: SRDieYard, heft: SRDieHeft = .standard) {
        var calm = heft, r = DGRandom(seed: 0), at = thrown
        calm.stray = 0; calm.vary = 0
        let T = heft.push
        var go = SRDieLaunch(at, yard: yard, heft: calm, random: &r)
        for _ in 0..<6 {
            at.start = SRDieMath.add(from.position, SRDieMath.add(from.velocity, go.velocity), T / 2)
            go = SRDieLaunch(at, yard: yard, heft: calm, random: &r)
        }
        self.from = from; velocity = go.velocity; spin = go.spin; seconds = T; power = go.power
    }
    let power: Double

    /// 推到第 t 秒在哪、什么朝向。
    func pose(at t: Double) -> (position: DGVec3, rotation: SRQuat) {
        typealias M = SRDieMath
        let u = M.clamp(t, 0, seconds), gain = M.sub(velocity, from.velocity), more = M.sub(spin, from.spin), h = 1 / SRDieRigid.rate
        let position = M.add(M.add(from.position, from.velocity, u), gain, u * u / (2 * seconds))
        var q = from.rotation, s = 0.0
        while s < u - 1e-9 {
            let d = min(h, u - s), w = M.add(from.spin, more, (s + d / 2) / seconds), l = M.length(w)
            if l > 1e-9 { q = SRQuat(axis: M.scale(w, 1 / l), angle: l * d) * q }
            s += d
        }
        return (position, q.normalized)
    }
}

/// 结果没到的时候，第一下磕地换成「角咬住地」：弹起来矮矮一下，横着的转劲收成立着的，落下来那个角正好朝下。
/// 只在磕地这一刻换，前后的能量只少不多；之后照样一步步算，没有别的手脚。
struct SRDieTop: Equatable, Sendable {
    /// 立着转多快（正负是方向）；弹起来那一下里转半圈的单数倍。
    var spin: Double, turns: Int
    /// 走的速度留多少，往场地中间带。
    var x: Double, z: Double
}

/// 算刚体用的一块草稿纸。一次计划里反复用，不来回要内存；只在算的那条线程里用。
final class SRDieScratch {
    static let stride = 7
    let limit: Int
    let track: UnsafeMutablePointer<Double>      // 每两步记一次：位置三个、朝向四个
    let motion: UnsafeMutablePointer<Double>     // 同一刻的速度、转速，只给测试查能量用
    /// 这一刻的样子：位置 3、速度 3、转速 3、朝向 4；was 是找碰上那一刻时的底子。
    fileprivate let x = UnsafeMutablePointer<Double>.allocate(capacity: 13), was = UnsafeMutablePointer<Double>.allocate(capacity: 13)
    fileprivate let corners = UnsafeMutablePointer<Double>.allocate(capacity: 36), world = UnsafeMutablePointer<Double>.allocate(capacity: 36)
    fileprivate let planes = UnsafeMutablePointer<Double>.allocate(capacity: 20), open = UnsafeMutablePointer<Bool>.allocate(capacity: 5)
    fileprivate var sides = 1
    /// 碰着的角：哪一面、哪个角、要弹到多快；三个方向攒下的冲量。
    fileprivate let side = UnsafeMutablePointer<Int>.allocate(capacity: 60), corner = UnsafeMutablePointer<Int>.allocate(capacity: 60)
    fileprivate let goal = UnsafeMutablePointer<Double>.allocate(capacity: 60), gaps = UnsafeMutablePointer<Double>.allocate(capacity: 60)
    fileprivate let push = UnsafeMutablePointer<Double>.allocate(capacity: 60), rubA = UnsafeMutablePointer<Double>.allocate(capacity: 60), rubB = UnsafeMutablePointer<Double>.allocate(capacity: 60)
    var hits: [SRDieHit] = []
    /// 每次离地飞起来的最高点：第几秒、中心比平放时高多少。
    var peaks: [(time: Double, height: Double)] = []

    init(seconds: Double) {
        limit = Int(seconds * SRDieRigid.rate) / SRDieRigid.every + 4
        track = .allocate(capacity: limit * Self.stride)
        motion = .allocate(capacity: limit * 6)
        track.initialize(repeating: 0, count: limit * Self.stride)
        motion.initialize(repeating: 0, count: limit * 6)
        x.initialize(repeating: 0, count: 13); was.initialize(repeating: 0, count: 13)
        world.initialize(repeating: 0, count: 36); planes.initialize(repeating: 0, count: 20); open.initialize(repeating: true, count: 5)
        side.initialize(repeating: 0, count: 60); corner.initialize(repeating: 0, count: 60)
        goal.initialize(repeating: 0, count: 60); gaps.initialize(repeating: 0, count: 60)
        push.initialize(repeating: 0, count: 60); rubA.initialize(repeating: 0, count: 60); rubB.initialize(repeating: 0, count: 60)
        for (i, v) in SRDieGeometry.vertices.enumerated() {
            (corners + i * 3).initialize(to: v.x)
            (corners + i * 3 + 1).initialize(to: v.y)
            (corners + i * 3 + 2).initialize(to: v.z)
        }
        hits.reserveCapacity(64)
        peaks.reserveCapacity(32)
    }

    deinit {
        for p in [track, motion, x, was, corners, world, planes, goal, gaps, push, rubA, rubB] { p.deallocate() }
        side.deallocate(); corner.deallocate(); open.deallocate()
    }

    func rotation(_ i: Int) -> SRQuat {
        let t = track + i * Self.stride
        return SRQuat(x: t[3], y: t[4], z: t[5], w: t[6])
    }
}

/// 正二十面体刚体，算法照网页 die.js（小程序 sim.js 同一份）的 run、solve：一格 1/240 秒，空中是精确的抛物线和不变的角速度，碰到的那一刻精确找出来。
/// 碰撞：几个角一起解，法向只推不拉，摩擦不超过 mu 倍，弹性只看撞得多快；滚动阻力、立着转的阻力都和压在地上的力成正比，所以是连续的。
/// 每一格算完核一次总能量（动 + 转 + 高度），多出来的一律扣掉。里面没有随机：同一个起手滚出来永远一样。
/// 用指针和局部变量来写：这一段一次计划要跑好多遍，没优化的测试包也得在一分钟里跑完。
struct SRDieRigid {
    static let rate = 240.0, every = 2, frame = Double(every) / rate
    typealias Row = UnsafeMutablePointer<Double>

    var launch: SRDieLaunch
    var radius = SRDieGeometry.radius
    var walls: [SRDieYard.Wall]
    var heft = SRDieHeft.standard
    var seconds = 4.0
    /// 有值就在第一下磕地时立起来转。
    var top: SRDieTop?
    /// 挑的时候用：第二下、第三下弹多高（几颗高）不在这里面的，刚离地就看得出来，不往下算了。
    var guide: (second: ClosedRange<Double>, third: ClosedRange<Double>)?

    /// fall：立着转的那一把第几秒歪过了、快倒；没立起来是 0。
    struct End { var count: Int, calm: Bool, position: DGVec3, rotation: SRQuat, time: Double, fall: Double }

    // MARK: 几步小的

    static func energy(_ x: Row, _ I: Double, _ g: Double) -> Double {
        let go = x[3] * x[3] + x[4] * x[4] + x[5] * x[5], turn = x[6] * x[6] + x[7] * x[7] + x[8] * x[8]
        return 0.5 * (go + turn * I) + g * x[1]
    }

    /// 绕着现在的转轴转 t 秒。
    static func turn(_ x: Row, _ t: Double) {
        let wx = x[6], wy = x[7], wz = x[8], m = (wx * wx + wy * wy + wz * wz).squareRoot()
        if m < 1e-9 { return }
        let f = sin(m * t / 2) / m, a = wx * f, b = wy * f, c = wz * f, d = cos(m * t / 2), X = x[9], Y = x[10], Z = x[11], W = x[12]
        let q0 = d * X + a * W + b * Z - c * Y, q1 = d * Y - a * Z + b * W + c * X
        let q2 = d * Z + a * Y - b * X + c * W, q3 = d * W - a * X - b * Y - c * Z
        let l = 1 / (q0 * q0 + q1 * q1 + q2 * q2 + q3 * q3).squareRoot()
        x[9] = q0 * l; x[10] = q1 * l; x[11] = q2 * l; x[12] = q3 * l
    }

    /// 空中 t 秒：抛物线，角速度不变。
    static func fly(_ x: Row, _ g: Double, _ t: Double) {
        x[0] += x[3] * t
        x[1] += x[4] * t - g * t * t / 2
        x[2] += x[5] * t
        x[4] -= g * t
        turn(x, t)
    }

    /// 十二个角这一刻离中心多远。
    static func corners(_ s: SRDieScratch, _ R: Double) {
        let x = s.x, V = s.corners, w = s.world, X = x[9], Y = x[10], Z = x[11], W = x[12]
        var i = 0
        while i < 36 {
            let a = V[i] * R, b = V[i + 1] * R, d = V[i + 2] * R
            let tx = 2 * (Y * d - Z * b), ty = 2 * (Z * a - X * d), tz = 2 * (X * b - Y * a)
            w[i] = a + W * tx + Y * tz - Z * ty
            w[i + 1] = b + W * ty + Z * tx - X * tz
            w[i + 2] = d + W * tz + X * ty - Y * tx
            i += 3
        }
    }

    /// 最深的那个角离面多远，陷进去是负的。先叫 corners。
    static func depth(_ s: SRDieScratch, _ R: Double) -> Double {
        let x = s.x, w = s.world, L = s.planes
        var c = 0, low = 9.0
        while c < s.sides {
            let o = c * 4, nx = L[o], ny = L[o + 1], nz = L[o + 2], gap = nx * x[0] + ny * x[1] + nz * x[2] - L[o + 3], usable = s.open[c]
            c += 1
            if !usable || gap > R { continue }
            var i = 0
            while i < 36 {
                let d = gap + nx * w[i] + ny * w[i + 1] + nz * w[i + 2]
                if d < low { low = d }
                i += 3
            }
        }
        return low
    }

    /// 多出来的能量从速度里扣回去。
    static func damp(_ x: Row, _ I: Double, _ g: Double, _ more: Double) {
        if more <= 0 { return }
        let K = energy(x, I, g) - g * x[1]
        if K <= 0 { return }
        let k = max(0, 1 - more / K).squareRoot()
        x[3] *= k; x[4] *= k; x[5] *= k; x[6] *= k; x[7] *= k; x[8] *= k
    }

    /// 撞上去 u 快，弹回几成：只看撞得多快。
    func bounce(_ u: Double, _ plane: Int) -> Double {
        if plane > 0 { return heft.wall }
        let e = heft.e0 + (heft.e1 - heft.e0) * min(1, u / 45)
        return max(0, e) * min(1, max(0, (u - heft.vth) / heft.eu))
    }

    /// 碰着的 n 个角一起解。mu 是这一刻的摩擦。返回最大的一下法向冲量。
    func solve(_ s: SRDieScratch, _ n: Int, _ mu: Double) -> Double {
        let x = s.x, w = s.world, L = s.planes, I = 0.2894 * radius * radius, N = s.push, A = s.rubA, B = s.rubB, kr = heft.kr, ks = heft.ks
        // 滚得慢，阻力跟着小：不会卡在棱上。
        let slow = min(1, (x[6] * x[6] + x[8] * x[8]).squareRoot() / 3)
        var c = 0, big = 0.0, RX = 0.0, RY = 0.0, RZ = 0.0, it = 0
        while c < n { N[c] = 0; A[c] = 0; B[c] = 0; c += 1 }
        while it < 12 {
            it += 1
            c = 0
            while c < n {
                let o = s.side[c] * 4, i = s.corner[c] * 3, nx = L[o], ny = L[o + 1], nz = L[o + 2], rx = w[i], ry = w[i + 1], rz = w[i + 2]
                let cx = ry * nz - rz * ny, cy = rz * nx - rx * nz, cz = rx * ny - ry * nx
                var ux = x[3] + x[7] * rz - x[8] * ry, uy = x[4] + x[8] * rx - x[6] * rz, uz = x[5] + x[6] * ry - x[7] * rx
                let un = ux * nx + uy * ny + uz * nz, kn = 1 + (cx * cx + cy * cy + cz * cz) / I
                let old = N[c], want = (s.goal[c] - un) / kn, fresh = max(0, old + want), d = fresh - old
                N[c] = fresh
                x[3] += nx * d; x[4] += ny * d; x[5] += nz * d
                x[6] += cx * d / I; x[7] += cy * d / I; x[8] += cz * d / I
                // 摩擦：两个切向一起收在圆锥里。地上是 x、z 两个方向，边上是横着和竖着。
                ux = x[3] + x[7] * rz - x[8] * ry; uy = x[4] + x[8] * rx - x[6] * rz; uz = x[5] + x[6] * ry - x[7] * rx
                let ground = ny > 0.5, a0 = ground ? 1 : nz, a2 = ground ? 0 : -nx, b1 = ground ? 0.0 : 1.0, b2 = ground ? 1.0 : 0.0
                let ua = ux * a0 + uz * a2, ub = uy * b1 + uz * b2
                let ex = ry * a2, ey = rz * a0 - rx * a2, ez = -ry * a0, fx = ry * b2 - rz * b1, fy = -rx * b2, fz = rx * b1
                let ka = 1 + (ex * ex + ey * ey + ez * ez) / I, kb = 1 + (fx * fx + fy * fy + fz * fz) / I
                var pa = A[c] - ua / ka, pb = B[c] - ub / kb
                let m = (pa * pa + pb * pb).squareRoot(), most = mu * fresh
                if m > most { let k = most / m; pa *= k; pb *= k }
                let da = pa - A[c], db = pb - B[c]
                A[c] = pa; B[c] = pb
                x[3] += a0 * da; x[5] += a2 * da + b2 * db; x[4] += b1 * db
                x[6] += (ex * da + fx * db) / I; x[7] += (ey * da + fy * db) / I; x[8] += (ez * da + fz * db) / I
                c += 1
            }
            // 滚动的阻力、立着转的阻力：都跟压在地上的力走。
            var sum = 0.0
            c = 0
            while c < n { if s.side[c] == 0 { sum += N[c] }; c += 1 }
            if sum > 0 {
                var a = RX - x[6] * I, b = RZ - x[8] * I
                let m = (a * a + b * b).squareRoot(), most = kr * sum * slow
                if m > most { let k = most / m; a *= k; b *= k }
                x[6] += (a - RX) / I; x[8] += (b - RZ) / I
                RX = a; RZ = b
                let y = max(-ks * sum, min(ks * sum, RY - x[7] * I))
                x[7] += (y - RY) / I
                RY = y
            }
        }
        c = 0
        while c < n { big = max(big, N[c]); c += 1 }
        return big
    }

    /// 停了：剩下那不到千分之几弧度的歪去掉，速度清零。以后一位小数都不变。
    func lay(_ x: Row) {
        let q = SRQuat(x: x[9], y: x[10], z: x[11], w: x[12]), down = SRDieGeometry.faces.map { q.rotate($0.normal) }.min { $0.y < $1.y }!
        let flat = (SRQuat(from: down, to: DGVec3(0, -1, 0)) * q).normalized
        x[9] = flat.x; x[10] = flat.y; x[11] = flat.z; x[12] = flat.w
        x[1] = SRDieGeometry.inner * radius
        x[3] = 0; x[4] = 0; x[5] = 0; x[6] = 0; x[7] = 0; x[8] = 0
    }

    /// 第一段空中能一步跨过去几步（双数）。
    func skipped() -> Int {
        let vy = launch.velocity.y, g = heft.g, high = launch.position.y - radius - 0.7, room = vy * vy + 2 * g * high
        if vy <= 0 && high <= 0 || room <= 0 { return 0 }
        let n = max(0, min(Int((vy + room.squareRoot()) / g * Self.rate), Int(Self.rate * seconds)))
        return n - n % Self.every
    }

    /// 起手的样子写进 x。
    func load(_ x: Row) {
        let p = launch.position, v = launch.velocity, w = launch.spin, q = launch.rotation
        x[0] = p.x; x[1] = p.y; x[2] = p.z; x[3] = v.x; x[4] = v.y; x[5] = v.z; x[6] = w.x; x[7] = w.y; x[8] = w.z
        x[9] = q.x; x[10] = q.y; x[11] = q.z; x[12] = q.w
    }

    /// 记一格。
    static func note(_ s: SRDieScratch, _ k: Int) {
        let x = s.x, t = k * 7, m = k * 6, P = s.track, M = s.motion
        P[t] = x[0]; P[t + 1] = x[1]; P[t + 2] = x[2]; P[t + 3] = x[9]; P[t + 4] = x[10]; P[t + 5] = x[11]; P[t + 6] = x[12]
        M[m] = x[3]; M[m + 1] = x[4]; M[m + 2] = x[5]; M[m + 3] = x[6]; M[m + 4] = x[7]; M[m + 5] = x[8]
    }

    /// run 一步跨过去的那几格补上。挑的时候只有留下来的那一把才补。
    func fill(_ s: SRDieScratch) {
        let n = skipped() / Self.every, x = s.x
        var i = 0
        while i < n {
            load(x)
            Self.fly(x, heft.g, Double(i) * Self.frame)
            Self.note(s, i)
            i += 1
        }
    }

    // MARK: 从出手算到停

    func run(_ s: SRDieScratch) -> End {
        let R = radius, g = heft.g, I = 0.2894 * R * R, h = 1 / Self.rate, vth = heft.vth, every = Self.every, floor = SRDieGeometry.inner * R, die = 2 * R
        let x = s.x, was = s.was, w = s.world, L = s.planes, on = s.open, SI = s.side, CO = s.corner, GO = s.goal, GA = s.gaps
        let picky = guide != nil, lo2 = guide?.second.lowerBound ?? 0, hi2 = guide?.second.upperBound ?? 0, lo3 = guide?.third.lowerBound ?? 0, hi3 = guide?.third.upperBound ?? 0
        let catches = top != nil, tw = top?.spin ?? 0, tn = Double(top?.turns ?? 1), tx0 = top?.x ?? 0, tz0 = top?.z ?? 0, lean = cos(heft.tilt)
        var calm = 0, last = -99, caught = false, standing = false, steady = false, fall = 0.0, over = false, air = 0, high = 0.0, highAt = 0.0
        s.hits.removeAll(keepingCapacity: true)
        s.peaks.removeAll(keepingCapacity: true)
        // 第一段在空中，谁也不碰它：一步算到快落地。
        load(x)
        let ahead = skipped()
        var step = ahead, k = ahead / every
        if ahead > 0 {
            let vy = max(0, x[4])
            air = ahead; highAt = vy / g; high = x[1] + vy * vy / (2 * g)
            Self.fly(x, g, Double(ahead) * h)
        }
        s.sides = walls.count + 1
        L[0] = 0; L[1] = 1; L[2] = 0; L[3] = 0
        on[0] = true
        var c = 0
        while c < walls.count {
            let o = (c + 1) * 4, line = walls[c]
            L[o] = line.x; L[o + 1] = 0; L[o + 2] = line.z; L[o + 3] = line.offset
            on[c + 1] = line.x * x[0] + line.z * x[2] >= line.offset + R       // 起手在边外面的，进来以后才算数
            c += 1
        }
        let steps = min(Int(Self.rate * seconds), (s.limit - 2) * every)
        while step < steps && !over {
            if step % every == 0 { Self.note(s, k); k += 1 }
            var rem = h, pass = 0, flat = 0, J = 0.0, plane = 0, V0 = 0.0, touch = false
            while pass < 6 && rem > 1e-7 {
                pass += 1
                var near = false
                c = 0
                while c < s.sides {
                    let o = c * 4, nx = L[o], ny = L[o + 1], nz = L[o + 2], d = nx * x[0] + ny * x[1] + nz * x[2] - L[o + 3]
                    if !on[c] { if d >= R { on[c] = true } } else {
                        let along = nx * x[3] + ny * x[4] + nz * x[5], toward = max(0, -along)
                        if d < R + 0.1 + toward * rem { near = true }
                    }
                    c += 1
                }
                if !near { Self.fly(x, g, rem); break }
                Self.corners(s, R)
                var m = 0, resting = 0, struck = 0
                flat = 0
                c = 0
                while c < s.sides {
                    let o = c * 4, nx = L[o], ny = L[o + 1], nz = L[o + 2], d = nx * x[0] + ny * x[1] + nz * x[2] - L[o + 3], usable = on[c], side = c
                    c += 1
                    if !usable || d > R + 0.2 { continue }
                    var i = 0
                    while i < 12 {
                        let a = i * 3, rx = w[a], ry = w[a + 1], rz = w[a + 2], gap = d + nx * rx + ny * ry + nz * rz
                        let ux = x[3] + x[7] * rz - x[8] * ry, uy = x[4] + x[8] * rx - x[6] * rz, uz = x[5] + x[6] * ry - x[7] * rx
                        let un = ux * nx + uy * ny + uz * nz
                        if side == 0 && gap < 0.004 { flat += 1 }
                        if gap <= 0.024 + max(0, -un) * rem * 1.1 {
                            SI[m] = side; CO[m] = i; GO[m] = un; GA[m] = gap
                            if gap < 0.004 && un < -vth { struck += 1 } else if gap < 0.004 && un < vth { resting += 1 }
                            m += 1
                        }
                        i += 1
                    }
                }
                if resting == 0 || struck > 0 {
                    // 一个都没挨着：飞到碰上为止。已经碰着、正撞上去的，就地算这一撞。
                    if struck == 0 {
                        c = 0
                        while c < 13 { was[c] = x[c]; c += 1 }
                        Self.fly(x, g, rem)
                        Self.corners(s, R)
                        if Self.depth(s, R) >= -1e-9 || pass > 5 { break }
                        var lo = 0.0, hi = rem, t = 0
                        while t < 13 {
                            let half = (lo + hi) / 2
                            c = 0
                            while c < 13 { x[c] = was[c]; c += 1 }
                            Self.fly(x, g, half)
                            Self.corners(s, R)
                            if Self.depth(s, R) < 0 { hi = half } else { lo = half }
                            t += 1
                        }
                        c = 0
                        while c < 13 { x[c] = was[c]; c += 1 }
                        Self.fly(x, g, lo)
                        Self.corners(s, R)
                        rem = lo == 0 && pass > 4 ? 0 : rem - lo
                    }
                    m = 0
                    var first = 0
                    c = 0
                    while c < s.sides {
                        let o = c * 4, nx = L[o], ny = L[o + 1], nz = L[o + 2], d = nx * x[0] + ny * x[1] + nz * x[2] - L[o + 3], usable = on[c], side = c
                        c += 1
                        if !usable || d > R + 0.2 { continue }
                        var i = 0
                        while i < 12 {
                            let a = i * 3, rx = w[a], ry = w[a + 1], rz = w[a + 2], gap = d + nx * rx + ny * ry + nz * rz
                            if gap <= 0.004 {
                                let ux = x[3] + x[7] * rz - x[8] * ry, uy = x[4] + x[8] * rx - x[6] * rz, uz = x[5] + x[6] * ry - x[7] * rx
                                let un = ux * nx + uy * ny + uz * nz
                                SI[m] = side; CO[m] = i; GO[m] = un < -vth && !standing ? -un * bounce(-un, side) : 0
                                if un < V0 { V0 = un; plane = side; first = i }
                                m += 1
                            }
                            i += 1
                        }
                    }
                    if catches && !caught && plane == 0 && V0 < 0 {
                        // 角咬住地：绕「现在朝下的角」和「正下方」中间那根轴转单数个半圈，落下来它就正朝下。能量只少不多，多了照扣。
                        caught = true; standing = true
                        let a = first * 3, bx = w[a] / R, by = w[a + 1] / R - 1, bz = w[a + 2] / R, bl = (bx * bx + by * by + bz * bz).squareRoot()
                        // 摔下来的劲只有这么多：转不了那么快就转慢一点。
                        let vy = x[4], before = Self.energy(x, I, g), room = 0.92 * (before - g * x[1]), rise = g * tn * Double.pi / abs(tw) / 2
                        let need = 0.5 * (tw * tw * I + rise * rise), spin = need > room ? tw * (room / need).squareRoot() : tw, hop = tn * Double.pi / abs(spin)
                        x[6] = -spin * bx / bl; x[7] = -spin * by / bl; x[8] = -spin * bz / bl
                        x[3] = tx0; x[5] = tz0; x[4] = (R - x[1]) / hop + g * hop / 2
                        Self.damp(x, I, g, Self.energy(x, I, g) - before)
                        J = max(J, x[4] - vy)
                        continue
                    }
                    if standing && !steady && plane == 0 && V0 < 0 {
                        // 尖角落地站住：横着的那点转劲被地吃掉，只留一点晃。
                        steady = true
                        x[6] *= heft.wob; x[8] *= heft.wob
                    }
                    let before = Self.energy(x, I, g), j = solve(s, m, standing ? heft.tip : heft.mu)
                    Self.damp(x, I, g, Self.energy(x, I, g) - before)
                    J = max(J, j)
                    continue
                }
                // 挨着地：先算这一小段的重力，再解，解完匀速走。
                touch = true
                let before = Self.energy(x, I, g)
                x[4] -= g * rem
                c = 0
                while c < m {
                    let u = GO[c], gap = GA[c]
                    if u < V0 { V0 = u; plane = SI[c] }
                    if standing && SI[c] == 0 && gap < 0.004 && -w[CO[c] * 3 + 1] < lean * R { standing = false; fall = Double(step) * h }
                    if u < -vth && gap + u * rem < 0.001 { GO[c] = standing ? 0 : -u * bounce(-u, SI[c]) } else { GO[c] = -gap / rem * (gap < 0 ? 0.3 : 1) }
                    c += 1
                }
                let j = solve(s, m, standing ? heft.tip : heft.mu)
                J = max(J, j)
                Self.damp(x, I, g, Self.energy(x, I, g) + g * x[4] * rem - before)
                x[0] += x[3] * rem; x[1] += x[4] * rem; x[2] += x[5] * rem
                Self.turn(x, rem)
                break
            }
            let now = Double(step + 1) * h
            if !touch && J == 0 {
                air += 1
                if x[1] > high { high = x[1]; highAt = now }
                let n = s.peaks.count
                if air == 3 && picky && n > 0 {
                    // 刚离地就看得出这一下能弹多高。
                    let jump = max(0, x[4]), rise = x[1] - floor + jump * jump / (2 * g), tall = rise / die
                    if n == 1 && (tall < lo2 || tall > hi2) { break }
                    if n == 2 && (tall < lo3 || tall > hi3) { break }
                    if rise > s.peaks[n - 1].height { break }
                }
            } else {
                if air > 6 && high - floor > 0.07 * R { s.peaks.append((time: highAt, height: high - floor)) }
                air = 0; high = 0
            }
            if J > 2.4 && V0 < -2.4 && step - last > 5 { s.hits.append(SRDieHit(time: now, force: J, plane: plane, speed: -V0, x: x[0], z: x[2])); last = step }
            let go = x[3] * x[3] + x[4] * x[4] + x[5] * x[5], spin = x[6] * x[6] + x[7] * x[7] + x[8] * x[8]
            if flat >= 3 && go + spin * R * R < 0.004 {
                calm += 1
                if calm > 5 { over = true; lay(x) }
            } else { calm = 0 }
            step += 1
        }
        if over { Self.note(s, k); k += 1 }
        let t = max(0, k - 1), P = s.track, o = t * 7
        return End(count: k, calm: over, position: DGVec3(P[o], P[o + 1], P[o + 2]), rotation: s.rotation(t), time: Double(t) * Self.frame, fall: fall)
    }
}

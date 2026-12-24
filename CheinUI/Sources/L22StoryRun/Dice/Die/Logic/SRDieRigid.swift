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
        let side = tap ? -p.x * 0.5 : fx * 6.5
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
    fileprivate let corners = UnsafeMutablePointer<Double>.allocate(capacity: 36)
    fileprivate let world = UnsafeMutablePointer<Double>.allocate(capacity: 36)
    fileprivate let active = UnsafeMutablePointer<Int>.allocate(capacity: 12)
    fileprivate let goal = UnsafeMutablePointer<Double>.allocate(capacity: 12)
    fileprivate let push = UnsafeMutablePointer<Double>.allocate(capacity: 12)
    fileprivate let planes = UnsafeMutablePointer<Double>.allocate(capacity: 20)
    fileprivate let open = UnsafeMutablePointer<Bool>.allocate(capacity: 5)
    var hits: [SRDieHit] = []
    /// 每次离地飞起来的最高点：第几秒、中心比平放时高多少。
    var peaks: [(time: Double, height: Double)] = []

    init(seconds: Double) {
        limit = Int(seconds * SRDieRigid.rate) / SRDieRigid.every + 2
        track = .allocate(capacity: limit * Self.stride)
        motion = .allocate(capacity: limit * 6)
        track.initialize(repeating: 0, count: limit * Self.stride)
        motion.initialize(repeating: 0, count: limit * 6)
        world.initialize(repeating: 0, count: 36)
        active.initialize(repeating: 0, count: 12)
        goal.initialize(repeating: 0, count: 12)
        push.initialize(repeating: 0, count: 12)
        planes.initialize(repeating: 0, count: 20)
        open.initialize(repeating: true, count: 5)
        for (i, v) in SRDieGeometry.vertices.enumerated() {
            (corners + i * 3).initialize(to: v.x)
            (corners + i * 3 + 1).initialize(to: v.y)
            (corners + i * 3 + 2).initialize(to: v.z)
        }
        hits.reserveCapacity(64)
        peaks.reserveCapacity(32)
    }

    deinit {
        track.deallocate(); motion.deallocate(); corners.deallocate(); world.deallocate()
        active.deallocate(); goal.deallocate(); push.deallocate(); planes.deallocate(); open.deallocate()
    }

    func rotation(_ i: Int) -> SRQuat {
        let t = track + i * Self.stride
        return SRQuat(x: t[3], y: t[4], z: t[5], w: t[6])
    }
}

/// 正二十面体刚体，固定步长 1/240 秒，十二个角逐个碰地、碰边。里面没有随机：同一个起手滚出来永远一样。
/// 空中照抛物线走，角速度不变；要陷进地里的那一步，先退回刚碰到的那一刻再算碰撞；每一步结束总能量不许比开头多。
/// 用一串局部变量和指针来写：这一段一次计划要跑好多遍，没优化的测试包也得在一分钟里跑完。
struct SRDieRigid {
    static let rate = 240.0, every = 2, frame = Double(every) / rate
    /// 角离地这么近算碰着。
    static let skin = 0.004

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

    /// 第一段空中能一步跨过去几步（双数）。
    var skipped: Int {
        let vy = launch.velocity.y, g = heft.g, high = launch.position.y - radius - 0.7, room = vy * vy + 2 * g * high
        if vy <= 0 && high <= 0 || room <= 0 { return 0 }
        let n = max(0, min(Int((vy + room.squareRoot()) / g * Self.rate), Int(Self.rate * seconds)))
        return n - n % Self.every
    }

    /// 空中 t 秒以后的朝向：角速度不变，绕同一根轴匀速转。
    func spun(_ t: Double, spin: Double) -> SRQuat {
        let a = launch.rotation
        if spin < 1e-9 { return a }
        let f = sin(spin * t / 2) / spin, bx = launch.spin.x * f, by = launch.spin.y * f, bz = launch.spin.z * f, bw = cos(spin * t / 2)
        return SRQuat(x: bw * a.x + bx * a.w + by * a.z - bz * a.y, y: bw * a.y - bx * a.z + by * a.w + bz * a.x,
                      z: bw * a.z + bx * a.y - by * a.x + bz * a.w, w: bw * a.w - bx * a.x - by * a.y - bz * a.z)
    }

    /// run 一步跨过去的那几格补上。挑的时候只有留下来的那一把才补。
    func fly(into s: SRDieScratch) {
        let P = s.track, M = s.motion, p = launch.position, v = launch.velocity, w = launch.spin, g = heft.g
        let n = skipped / Self.every, spin = (w.x * w.x + w.y * w.y + w.z * w.z).squareRoot()
        var i = 0
        while i < n {
            let t = Double(i) * Self.frame, q = spun(t, spin: spin), a = i * 7, b = i * 6
            P[a] = p.x + v.x * t; P[a + 1] = p.y + v.y * t - g * t * t / 2; P[a + 2] = p.z + v.z * t
            P[a + 3] = q.x; P[a + 4] = q.y; P[a + 5] = q.z; P[a + 6] = q.w
            M[b] = v.x; M[b + 1] = v.y - g * t; M[b + 2] = v.z; M[b + 3] = w.x; M[b + 4] = w.y; M[b + 5] = w.z
            i += 1
        }
    }

    func run(into s: SRDieScratch) -> End {
        let R = radius, g = heft.g, I = 0.2894 * R * R, h = 1 / Self.rate, skin = Self.skin, every = Self.every
        let e0 = heft.e, soft = heft.soft, hush = heft.hush, ring = heft.ring, mu = heft.mu, roll = 1 - heft.roll * h, drag = 1 - heft.drag * h, wall = heft.wall, tip = heft.tip, wob = heft.wob, lean = cos(heft.tilt)
        let P = s.track, M = s.motion, VX = s.corners, VW = s.world, ACT = s.active, GO = s.goal, PU = s.push, PL = s.planes, on = s.open
        let floor = SRDieGeometry.inner * R, catches = top != nil, picky = guide != nil, die = 2 * R
        let lo2 = guide?.second.lowerBound ?? 0, hi2 = guide?.second.upperBound ?? 0, lo3 = guide?.third.lowerBound ?? 0, hi3 = guide?.third.upperBound ?? 0
        let tw = top?.spin ?? 0, tn = Double(top?.turns ?? 1), tx0 = top?.x ?? 0, tz0 = top?.z ?? 0
        var px = launch.position.x, py = launch.position.y, pz = launch.position.z
        var vx = launch.velocity.x, vy = launch.velocity.y, vz = launch.velocity.z
        var wx = launch.spin.x, wy = launch.spin.y, wz = launch.spin.z
        var qx = launch.rotation.x, qy = launch.rotation.y, qz = launch.rotation.z, qw = launch.rotation.w
        var k = 0, calm = 0, last = -99, caught = false, standing = false, steady = false, fall = 0.0, flying = false, peak = 0.0, peakAt = 0.0
        s.hits.removeAll(keepingCapacity: true)
        s.peaks.removeAll(keepingCapacity: true)
        // 第一段在空中，谁也不碰它：一步算到快落地，那几格照同一个式子补，见 fly(into:)。
        let ahead = skipped
        if ahead > 0 {
            let t = Double(ahead) * h, spin = (wx * wx + wy * wy + wz * wz).squareRoot(), q = spun(t, spin: spin)
            flying = true
            peakAt = max(0, vy) / g; peak = py + max(0, vy) * max(0, vy) / (2 * g) - floor
            px += vx * t; py += vy * t - g * t * t / 2; pz += vz * t; vy -= g * t
            qx = q.x; qy = q.y; qz = q.z; qw = q.w
            k = ahead / every
        }
        let planeCount = walls.count + 1
        PL[0] = 0; PL[1] = 1; PL[2] = 0; PL[3] = 0
        on[0] = true
        var w = 0
        while w < walls.count {
            let o = (w + 1) * 4, line = walls[w]
            PL[o] = line.x; PL[o + 1] = 0; PL[o + 2] = line.z; PL[o + 3] = line.offset
            on[w + 1] = line.x * px + line.z * pz >= line.offset + R       // 起手在边外面的，进来以后才算数
            w += 1
        }
        let steps = min(Int(Self.rate * seconds), (s.limit - 1) * every)
        var step = ahead
        while step <= steps {
            if step % every == 0 {
                let t = k * 7, m = k * 6
                P[t] = px; P[t + 1] = py; P[t + 2] = pz; P[t + 3] = qx; P[t + 4] = qy; P[t + 5] = qz; P[t + 6] = qw
                M[m] = vx; M[m + 1] = vy; M[m + 2] = vz; M[m + 3] = wx; M[m + 4] = wy; M[m + 5] = wz
                k += 1
            }
            let speed2 = vx * vx + vy * vy + vz * vz, spin2 = wx * wx + wy * wy + wz * wz, energy = 0.5 * (speed2 + spin2 * I) + g * py
            var left = h, pass = 0, touch = 0, flat = 0, solved = false, big = 0.0, bigPlane = 0, bigSpeed = 0.0
            while left > 1e-9 && pass < 6 {
                pass += 1
                vy -= g * left
                // 这一刻碰着的角：先看有没有哪一面近到要算。
                var near = false, c = 0
                while c < planeCount {
                    let o = c * 4, gap = PL[o] * px + PL[o + 1] * py + PL[o + 2] * pz - PL[o + 3]
                    if !on[c] { if gap >= R { on[c] = true } } else if gap < R + 0.6 { near = true }
                    c += 1
                }
                var pushed = false
                if near {
                    var i = 0
                    while i < 36 {
                        let ax = VX[i] * R, ay = VX[i + 1] * R, az = VX[i + 2] * R
                        let ux = 2 * (qy * az - qz * ay), uy = 2 * (qz * ax - qx * az), uz = 2 * (qx * ay - qy * ax)
                        VW[i] = ax + qw * ux + qy * uz - qz * uy
                        VW[i + 1] = ay + qw * uy + qz * ux - qx * uz
                        VW[i + 2] = az + qw * uz + qx * uy - qy * ux
                        i += 3
                    }
                    c = 0
                    while c < planeCount {
                        let o = c * 4, nx = PL[o], ny = PL[o + 1], nz = PL[o + 2], gap = nx * px + ny * py + nz * pz - PL[o + 3], plane = c
                        c += 1
                        if !on[plane] || gap > R + skin { continue }
                        var na = 0, close = 0, worst = 0.0, first = 0
                        i = 0
                        while i < 12 {
                            let a = i * 3, dp = gap + nx * VW[a] + ny * VW[a + 1] + nz * VW[a + 2]
                            if dp < 0.03 { close += 1 }
                            if dp <= skin {
                                let rx = VW[a], ry = VW[a + 1], rz = VW[a + 2]
                                let ux = vx + wy * rz - wz * ry, uy = vy + wz * rx - wx * rz, uz = vz + wx * ry - wy * rx
                                let un = ux * nx + uy * ny + uz * nz
                                // 弹性只跟撞上去的速度走。
                                var e = 0.0
                                if -un > hush {
                                    let ramp = SRDieMath.ease((-un - hush) / (ring - hush))
                                    e = plane > 0 ? wall * ramp : e0 * (1 - soft * min(1, -un / 45)) * ramp
                                }
                                if un < worst { worst = un; first = i }
                                ACT[na] = i; GO[na] = standing ? 0 : -e * min(0, un); PU[na] = 0
                                na += 1
                            }
                            i += 1
                        }
                        if plane == 0 { flat = close; touch = na }
                        if na == 0 { continue }
                        pushed = true
                        if worst >= 0 { continue }
                        solved = true
                        if standing && !steady && plane == 0 {
                            // 尖角落地站住：横着的那点转劲被地吃掉，只留一点晃。
                            steady = true
                            wx *= wob; wz *= wob
                        }
                        if standing && plane == 0 && -VW[first * 3 + 1] < lean * R { standing = false; fall = Double(step) * h }
                        if catches && !caught && plane == 0 {
                            // 角咬住地：绕「现在朝下的角」和「正下方」中间那根轴转单数个半圈，落下来它就正朝下。
                            caught = true; standing = true
                            let a = first * 3, bx = VW[a] / R, by = VW[a + 1] / R - 1, bz = VW[a + 2] / R, bl = (bx * bx + by * by + bz * bz).squareRoot()
                            let hop = tn * Double.pi / abs(tw), rise = R - py, was = vy
                            wx = -tw * bx / bl; wy = -tw * by / bl; wz = -tw * bz / bl
                            vx = tx0; vz = tz0; vy = rise / hop + g * hop / 2
                            big = vy - was; bigPlane = 0; bigSpeed = -worst
                            continue
                        }
                        var it = 0
                        let rounds = na > 1 ? 5 : 1
                        while it < rounds {
                            var ii = 0
                            while ii < na {
                                let a = ACT[ii] * 3, rx = VW[a], ry = VW[a + 1], rz = VW[a + 2]
                                let ux = vx + wy * rz - wz * ry, uy = vy + wz * rx - wx * rz, uz = vz + wx * ry - wy * rx
                                let un = ux * nx + uy * ny + uz * nz
                                let cx = ry * nz - rz * ny, cy = rz * nx - rx * nz, cz = rx * ny - ry * nx
                                let kn = 1 + (cx * cx + cy * cy + cz * cz) / I, old = PU[ii]
                                let sum = max(0, old + (GO[ii] - un) / kn), J = sum - old
                                PU[ii] = sum
                                ii += 1
                                vx += nx * J; vy += ny * J; vz += nz * J
                                wx += cx * J / I; wy += cy * J / I; wz += cz * J / I
                                if sum <= 0 { continue }
                                let sx = vx + wy * rz - wz * ry, sy = vy + wz * rx - wx * rz, sz = vz + wx * ry - wy * rx
                                let sn = sx * nx + sy * ny + sz * nz, tx = sx - sn * nx, ty = sy - sn * ny, tz = sz - sn * nz
                                let sl = (tx * tx + ty * ty + tz * tz).squareRoot()
                                if sl > 1e-7 {
                                    let ax = tx / sl, ay = ty / sl, az = tz / sl
                                    let ex = ry * az - rz * ay, ey = rz * ax - rx * az, ez = rx * ay - ry * ax
                                    let rub = standing ? tip : mu, load = it == 0 ? J : sum / Double(rounds)
                                    let stick = sl / (1 + (ex * ex + ey * ey + ez * ez) / I), F = -max(0, min(rub * load, stick))
                                    vx += ax * F; vy += ay * F; vz += az * F
                                    wx += ex * F / I; wy += ey * F / I; wz += ez * F / I
                                }
                            }
                            it += 1
                        }
                        var sum = 0.0
                        i = 0
                        while i < na { sum += PU[i]; i += 1 }
                        if sum > big { big = sum; bigPlane = plane; bigSpeed = -worst }
                    }
                }
                // 往前走 left 这么久；有角要陷进去就只走到刚碰到的那一刻，剩下的下一圈再走。
                let ox = px, oy = py, oz = pz, ax = qx, ay = qy, az = qz, aw = qw, spin = (wx * wx + wy * wy + wz * wz).squareRoot()
                var go = left, lo = 0.0, hi = left, tries = 0
                while true {
                    px = ox + vx * go; pz = oz + vz * go
                    let drop = pushed ? 0 : g * go * (left - go / 2)
                    py = oy + vy * go + drop
                    if spin > 1e-9 {
                        let half = spin * go / 2, f = sin(half) / spin, bx = wx * f, by = wy * f, bz = wz * f, bw = cos(half)
                        qx = bw * ax + bx * aw + by * az - bz * ay
                        qy = bw * ay - bx * az + by * aw + bz * ax
                        qz = bw * az + bx * ay - by * ax + bz * aw
                        qw = bw * aw - bx * ax - by * ay - bz * az
                    } else { qx = ax; qy = ay; qz = az; qw = aw }
                    if !near && py > R + 0.3 { break }
                    var low = 1.0
                    c = 0
                    while c < planeCount {
                        let o = c * 4, nx = PL[o], ny = PL[o + 1], nz = PL[o + 2], gap = nx * px + ny * py + nz * pz - PL[o + 3], usable = on[c]
                        c += 1
                        if !usable || gap > R { continue }
                        // 法线转进骰子自己的坐标里，十二个角直接点乘。
                        let ux = 2 * (qz * ny - qy * nz), uy = 2 * (qx * nz - qz * nx), uz = 2 * (qy * nx - qx * ny)
                        let mx = nx + qw * ux + uy * qz - uz * qy, my = ny + qw * uy + uz * qx - ux * qz, mz = nz + qw * uz + ux * qy - uy * qx
                        var i = 0
                        while i < 36 {
                            let sx = VX[i] * mx, sy = VX[i + 1] * my, sz = VX[i + 2] * mz
                            let d = gap + (sx + sy + sz) * R
                            if d < low { low = d }
                            i += 3
                        }
                    }
                    if tries == 0 && low >= -skin || tries == 9 { break }
                    if tries > 0 { if low < -skin { hi = go } else { lo = go } }
                    tries += 1
                    go = tries == 9 ? lo : (lo + hi) / 2
                }
                // 少走的那一截重力退回去。
                vy += g * (left - go)
                left -= go
            }
            // 最后还陷着一点的，推出来；推高了的那点能量从速度里扣，见下面。
            if touch > 0 || solved {
                let ux = 2 * qz, uz = -2 * qx, mx = qw * ux - uz * qy, my = 1 + uz * qx - ux * qz, mz = qw * uz + ux * qy
                var i = 0, low = 0.0
                while i < 36 {
                    let sx = VX[i] * mx, sy = VX[i + 1] * my, sz = VX[i + 2] * mz
                    let d = py + (sx + sy + sz) * R
                    if d < low { low = d }
                    i += 3
                }
                py -= low
                wx *= roll; wy *= roll; wz *= roll; vx *= drag; vz *= drag
            }
            let go2 = vx * vx + vy * vy + vz * vz, turn2 = wx * wx + wy * wy + wz * wz, moving = 0.5 * (go2 + turn2 * I)
            if solved || touch > 0 {
                let most = energy - g * py
                if moving > most { let f = moving > 0 ? (max(0, most) / moving).squareRoot() : 0; vx *= f; vy *= f; vz *= f; wx *= f; wy *= f; wz *= f }
            }
            let now = Double(step + 1) * h
            if big > 1.6 && step - last > 7 { s.hits.append(SRDieHit(time: now, force: big, plane: bigPlane, speed: bigSpeed, x: px, z: pz)); last = step }
            // 离地飞着的时候记最高点。
            if touch == 0 && !solved {
                if !flying {
                    flying = true; peak = 0; peakAt = now
                    let n = s.peaks.count
                    if picky && n > 0 {
                        let jump = max(0, vy), rise = py - floor + jump * jump / (2 * g), tall = rise / die
                        if n == 1 && (tall < lo2 || tall > hi2) { break }
                        if n == 2 && (tall < lo3 || tall > hi3) { break }
                        if n > 2 && rise > s.peaks[n - 1].height { break }
                    }
                }
                if py - floor > peak { peak = py - floor; peakAt = now }
            } else if flying {
                flying = false
                if now - peakAt > 0.02 { s.peaks.append((time: peakAt, height: peak)) }
            }
            if flat >= 3 && moving < 0.004 { calm += 1; if calm > 14 { break } } else { calm = 0 }
            step += 1
        }
        // 交出去的是最后记下的那一格，不是最后算的那一步：放的时候放到的就是它。
        let t = (k - 1) * 7
        return End(count: k, calm: calm > 14, position: DGVec3(P[t], P[t + 1], P[t + 2]), rotation: s.rotation(k - 1), time: Double(k - 1) * Self.frame, fall: fall)
    }
}

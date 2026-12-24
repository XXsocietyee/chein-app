import Foundation

/// 场地：能停在离镜头多远到多远，四条看不见的边，撞上会弹回来。
struct SRDieYard: Sendable {
    struct Wall: Sendable { var x: Double, z: Double, offset: Double }
    var focal: Double, width: Double, near: Double, far: Double
    var walls: [Wall]

    init(camera: DGCamera, near: Double? = nil, far: Double? = nil) {
        let f = camera.focal, hz = camera.horizon, eye = DGCamera.eye
        focal = f
        width = camera.width
        self.near = near ?? eye * f / max(20, camera.line(0.885) - hz)
        self.far = far ?? (eye - 1.4) * f / max(20, camera.line(0.655) - hz)
        let k = (camera.width / 2 - 12) / f, l = (1 + k * k).squareRoot()
        walls = [Wall(x: 1 / l, z: -k / l, offset: 0), Wall(x: -1 / l, z: -k / l, offset: 0),
                 Wall(x: 0, z: 1, offset: -self.far - 1.8), Wall(x: 0, z: -1, offset: self.near)]
    }

    var middle: Double { (near + SRDieGeometry.radius + far) / 2 }
    /// 这么远的地方，中心最多能偏到多左多右，整颗还在画面里（多留 16 点）。
    func half(_ d: Double, radius: Double) -> Double { width / 2 * d / focal - radius - 16 * d / focal }
}

/// 一次磕碰：第几秒、多重、磕的是哪一面（0 是地）。
struct SRDieHit: Equatable, Sendable { var time: Double, force: Double, plane: Int }

/// 起手：位置、朝向、速度、转速、力气。
struct SRDieLaunch: Sendable {
    var position: DGVec3, rotation: SRQuat, velocity: DGVec3, spin: DGVec3, power: Double

    /// 手指的速度（点/毫秒）决定抛多高、转多快、滚多久；几乎没动就当点了一下按钮。
    init(_ t: SRDieThrow, yard: SRDieYard, random r: inout DGRandom) {
        typealias M = SRDieMath
        func u() -> Double { Double.random(in: 0..<1, using: &r) }
        let ok = t.velocityX.isFinite && t.velocityY.isFinite
        let fx = ok ? t.velocityX : 0, fy = ok ? t.velocityY : 0, speed = (fx * fx + fy * fy).squareRoot(), tap = speed < 0.12
        let R = SRDieGeometry.radius
        var p = t.start
        if p.y < SRDieGeometry.inner * R { p.y = SRDieGeometry.inner * R }
        let pw = tap ? 0.34 + u() * 0.22 : M.clamp(speed / 2.6, 0.08, 1)
        let sx = tap ? (u() - 0.5) * 1.1 : fx
        let fwd = tap ? pw : M.clamp(-fy / 2.6, 0, 1) * 0.8 + pw * 0.2
        let fw = M.clamp(yard.middle + p.z, -4, 7) * 0.55 + 5 * fwd
        let side = M.clamp(sx * 6.5, -13, 13) - (tap ? p.x * 0.5 : 0)
        let lift = (p.y > R * 2 ? 6 : 13) + 9 * pw - max(0, p.y - R * 3) * 0.8
        let k = 1.1 + 1.5 * pw + 0.8 * (u() - 0.5)
        position = p
        rotation = t.rotation.normalized
        // 从场地外面往外甩的，第一下也得落在场地里：网页没管，结果停稳以后要横着拖一大截回来。只收方向，不动高低。
        let fall = p.y - R, air = (lift + (lift * lift + 100 * max(0, fall)).squareRoot()) / 50
        let to = M.clamp(-p.z + fw * air, yard.near + R * 0.5, yard.far), wide = max(0.5, yard.half(to, radius: R))
        let vx = M.clamp(p.x + side * air, -wide, wide) / air - p.x / air
        velocity = DGVec3(vx, lift, -(to + p.z) / air)
        spin = DGVec3(-fw / R * k - (u() - 0.3) * 8 * pw, (u() - 0.5) * 9, -side / R * k - (u() - 0.5) * 10)
        power = pw
    }

    init(position: DGVec3, rotation: SRQuat, velocity: DGVec3, spin: DGVec3, power: Double) {
        self.position = position; self.rotation = rotation; self.velocity = velocity; self.spin = spin; self.power = power
    }
}

/// 算刚体用的一块草稿纸。一次计划里反复用，不来回要内存；只在算的那条线程里用。
final class SRDieScratch {
    static let stride = 7
    let limit: Int
    let track: UnsafeMutablePointer<Double>      // 每两步记一次：位置三个、朝向四个
    let motion: UnsafeMutablePointer<Double>     // 同一刻的速度、转速，只有循环那一段用
    fileprivate let corners = UnsafeMutablePointer<Double>.allocate(capacity: 36)
    fileprivate let world = UnsafeMutablePointer<Double>.allocate(capacity: 36)
    fileprivate let active = UnsafeMutablePointer<Int>.allocate(capacity: 12)
    fileprivate let planes = UnsafeMutablePointer<Double>.allocate(capacity: 20)
    fileprivate let open = UnsafeMutablePointer<Bool>.allocate(capacity: 5)
    var hits: [SRDieHit] = []

    init(seconds: Double) {
        limit = Int(seconds * SRDieRigid.rate) / SRDieRigid.every + 2
        track = .allocate(capacity: limit * Self.stride)
        motion = .allocate(capacity: limit * 6)
        track.initialize(repeating: 0, count: limit * Self.stride)
        motion.initialize(repeating: 0, count: limit * 6)
        world.initialize(repeating: 0, count: 36)
        active.initialize(repeating: 0, count: 12)
        planes.initialize(repeating: 0, count: 20)
        open.initialize(repeating: true, count: 5)
        for (i, v) in SRDieGeometry.vertices.enumerated() {
            (corners + i * 3).initialize(to: v.x)
            (corners + i * 3 + 1).initialize(to: v.y)
            (corners + i * 3 + 2).initialize(to: v.z)
        }
        hits.reserveCapacity(64)
    }

    deinit {
        track.deallocate(); motion.deallocate(); corners.deallocate(); world.deallocate()
        active.deallocate(); planes.deallocate(); open.deallocate()
    }

    func rotation(_ i: Int) -> SRQuat {
        let t = track + i * Self.stride
        return SRQuat(x: t[3], y: t[4], z: t[5], w: t[6])
    }
}

/// 正二十面体刚体，固定步长 1/240 秒，十二个角逐个碰地、碰边。
/// 用一串局部变量和指针来写：这一段一次计划要跑上百遍，没优化的测试包也得在一分钟里跑完。
struct SRDieRigid {
    static let rate = 240.0, every = 2, frame = Double(every) / rate

    var launch: SRDieLaunch
    var radius = SRDieGeometry.radius
    var walls: [SRDieYard.Wall]
    var gravity = 50.0, bounce = 0.74, friction = 0.28, roll = 0.25
    var seconds = 3.0
    /// 有值就一直不让它停：每次落地补一口气，往 (x, z) 靠。
    var keepAlive: DGVec3?

    struct End { var count: Int, calm: Bool, position: DGVec3, rotation: SRQuat, time: Double }

    func run(seed: UInt64, into s: SRDieScratch) -> End {
        var rng = DGRandom(seed: seed)
        @inline(__always) func rnd() -> Double { Double(rng.next() >> 11) * 0x1p-53 }
        let R = radius, g = gravity, I = 0.2894 * R * R, h = 1 / Self.rate
        let P = s.track, M = s.motion, VX = s.corners, VW = s.world, ACT = s.active, PL = s.planes, on = s.open
        var px = launch.position.x, py = launch.position.y, pz = launch.position.z
        var vx = launch.velocity.x, vy = launch.velocity.y, vz = launch.velocity.z
        var wx = launch.spin.x, wy = launch.spin.y, wz = launch.spin.z
        var qx = launch.rotation.x, qy = launch.rotation.y, qz = launch.rotation.z, qw = launch.rotation.w
        var k = 0, calm = 0, last = -9, lift = -99
        let alive = keepAlive != nil, homeX = keepAlive?.x ?? 0, homeZ = keepAlive?.z ?? 0
        s.hits.removeAll(keepingCapacity: true)
        let planeCount = walls.count + 1
        PL[0] = 0; PL[1] = 1; PL[2] = 0; PL[3] = 0
        on[0] = true
        for (i, w) in walls.enumerated() {
            let o = (i + 1) * 4
            PL[o] = w.x; PL[o + 1] = 0; PL[o + 2] = w.z; PL[o + 3] = w.offset
            on[i + 1] = w.x * px + w.z * pz >= w.offset + R       // 起手在边外面的，进来以后才算数
        }
        let steps = min(Int(Self.rate * seconds), (s.limit - 1) * Self.every)
        var step = 0
        while step <= steps {
            if step % Self.every == 0 {
                let t = P + k * 7
                t[0] = px; t[1] = py; t[2] = pz; t[3] = qx; t[4] = qy; t[5] = qz; t[6] = qw
                if alive { let m = M + k * 6; m[0] = vx; m[1] = vy; m[2] = vz; m[3] = wx; m[4] = wy; m[5] = wz }
                k += 1
            }
            vy -= g * h; px += vx * h; py += vy * h; pz += vz * h
            let a = h / 2
            let dx = (wx * qw + wy * qz - wz * qy) * a, dy = (wy * qw + wz * qx - wx * qz) * a
            let dz = (wz * qw + wx * qy - wy * qx) * a, dw = (-wx * qx - wy * qy - wz * qz) * a
            qx += dx; qy += dy; qz += dz; qw += dw
            let l = 1 / (qx * qx + qy * qy + qz * qz + qw * qw).squareRoot()
            qx *= l; qy *= l; qz *= l; qw *= l
            var made = false, touch = 0, flat = 0, c = 0
            while c < planeCount {
                let o = PL + c * 4, nx = o[0], ny = o[1], nz = o[2], gap = nx * px + ny * py + nz * pz - o[3], plane = c
                c += 1
                if !on[plane] { if gap >= R { on[plane] = true }; continue }
                if gap > R { continue }
                if !made {
                    made = true
                    var i = 0
                    while i < 36 {
                        let ax = VX[i] * R, ay = VX[i + 1] * R, az = VX[i + 2] * R
                        let tx = 2 * (qy * az - qz * ay), ty = 2 * (qz * ax - qx * az), tz = 2 * (qx * ay - qy * ax)
                        VW[i] = ax + qw * tx + qy * tz - qz * ty
                        VW[i + 1] = ay + qw * ty + qz * tx - qx * tz
                        VW[i + 2] = az + qw * tz + qx * ty - qy * tx
                        i += 3
                    }
                }
                var pen = 0.0, big = 0.0, na = 0, i = 0
                while i < 12 {
                    let v = VW + i * 3, dp = gap + nx * v[0] + ny * v[1] + nz * v[2]
                    if dp < 0.03 {
                        if plane == 0 { flat += 1 }
                        if dp <= 0.004 {
                            ACT[na] = i; na += 1
                            if plane == 0 { touch += 1 }
                            if dp < pen { pen = dp }
                        }
                    }
                    i += 1
                }
                if na == 0 { continue }
                let rounds = na > 1 ? 5 : 1
                var it = 0
                while it < rounds {
                    var ii = 0
                    while ii < na {
                        let r = VW + ACT[ii] * 3, rx = r[0], ry = r[1], rz = r[2]
                        ii += 1
                        let ux = vx + wy * rz - wz * ry, uy = vy + wz * rx - wx * rz, uz = vz + wx * ry - wy * rx
                        let un = ux * nx + uy * ny + uz * nz
                        if un >= 0 { continue }
                        let cx = ry * nz - rz * ny, cy = rz * nx - rx * nz, cz = rx * ny - ry * nx
                        let kn = 1 + (cx * cx + cy * cy + cz * cz) / I
                        var e = 0.0
                        if un < -2.2 && it == 0 && step > 20 {
                            if plane > 0 { e = 0.5 } else {
                                let soft = -un / 40 < 1 ? -un / 40 : 1
                                e = bounce * (1 - 0.35 * soft) * (0.88 + 0.24 * rnd())
                            }
                        }
                        let J = -(1 + e) * un / kn
                        if J > big { big = J }
                        vx += nx * J; vy += ny * J; vz += nz * J
                        wx += cx * J / I; wy += cy * J / I; wz += cz * J / I
                        let sx = vx + wy * rz - wz * ry, sy = vy + wz * rx - wx * rz, sz = vz + wx * ry - wy * rx
                        let sn = sx * nx + sy * ny + sz * nz, tx = sx - sn * nx, ty = sy - sn * ny, tz = sz - sn * nz
                        let sl = (tx * tx + ty * ty + tz * tz).squareRoot()
                        if sl > 1e-5 {
                            let ax = tx / sl, ay = ty / sl, az = tz / sl
                            let ex = ry * az - rz * ay, ey = rz * ax - rx * az, ez = rx * ay - ry * ax
                            let grip = friction * J, stick = sl / (1 + (ex * ex + ey * ey + ez * ez) / I), F = -(grip < stick ? grip : stick)
                            vx += ax * F; vy += ay * F; vz += az * F
                            wx += ex * F / I; wy += ey * F / I; wz += ez * F / I
                        }
                    }
                    it += 1
                }
                if pen < -0.004 { let f = -(pen + 0.003) * 0.5; px += nx * f; py += ny * f; pz += nz * f }
                if big > 1.6 && step - last > 7 {
                    if big > 5 && step > 20 {
                        // 地面那点不平：同一个起手，差别只在这里。
                        let push = 0.5 + big * 0.11, j = push < 3.2 ? push : 3.2
                        wx = wx * (0.86 + 0.28 * rnd()) + (rnd() - 0.5) * j
                        wy = wy * (0.8 + 0.4 * rnd()) + (rnd() - 0.5) * j
                        wz = wz * (0.86 + 0.28 * rnd()) + (rnd() - 0.5) * j
                        vx += (rnd() - 0.5) * j * 0.4
                        vz += (rnd() - 0.5) * j * 0.4
                    }
                    s.hits.append(SRDieHit(time: Double(step) * h, force: big, plane: plane))
                    last = step
                }
            }
            if alive {
                // 点数还没到：快没劲的时候落地补一口气，转速不够也补上，方向往场地中间带。
                if touch > 0 && step - lift > 30 && step > 20 {
                    lift = step
                    let hop = 9.5 + 2.5 * rnd()
                    if vy < hop { vy = hop }
                    vx += (SRDieMath.clamp((homeX - px) * 1.3, -5, 5) - vx) * 0.6
                    vz += (SRDieMath.clamp((homeZ - pz) * 1.3, -5, 5) - vz) * 0.6
                    let w = (wx * wx + wy * wy + wz * wz).squareRoot(), want = 8 + 2 * rnd()
                    if w < 0.5 { wx = -want } else if w < want { let m = want / w; wx *= m; wy *= m; wz *= m }
                }
            } else {
                let sp = vx * vx + vy * vy + vz * vz + (wx * wx + wy * wy + wz * wz) * I
                if touch > 0 {
                    let d = 1 - (roll + (flat >= 3 && sp < 14 ? 16 : 0)) * h, e = 1 - 0.4 * h
                    wx *= d; wy *= d; wz *= d; vx *= e; vz *= e
                }
                if flat >= 3 && sp < 0.3 { calm += 1; if calm > 14 { break } } else { calm = 0 }
            }
            step += 1
        }
        // 交出去的是最后记下的那一格，不是最后算的那一步：放的时候放到的就是它。
        let t = P + (k - 1) * 7
        return End(count: k, calm: calm > 14, position: DGVec3(t[0], t[1], t[2]), rotation: s.rotation(k - 1),
                   time: Double(k - 1) * Self.frame)
    }
}

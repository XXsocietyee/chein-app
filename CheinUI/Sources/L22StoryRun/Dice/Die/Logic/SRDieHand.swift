import Foundation

/// 手指这一边：摸没摸到、拎到哪、甩出去多快、什么时候该震一下。屏幕坐标是点，时间是秒，都从外面传进来。
struct SRDieHand: Sendable {
    /// 骰子周围这么大都算摸到。
    static let reach = 96.0
    private var samples: [(x: Double, y: Double, t: Double)] = []
    private var travel = 0.0, nextShake = 40.0
    private var start: (x: Double, y: Double, t: Double)?
    /// 松手那一下慢过这么多点/毫秒算没甩；离按下的地方不到这么多点、按得比这么久还长，才是「放回去」。
    static let still = 0.12, near = 70.0, long = 0.32
    /// 摇得多用力，0…1.1；松了会慢慢落。
    private(set) var charge = 0.0

    static func touches(x: Double, y: Double, die: (x: Double, y: Double, radius: Double)) -> Bool {
        hypot(x - die.x, y - die.y) < max(reach, die.radius)
    }

    /// 跳着的时候从原处到半空这一整段都算：离「脚下」到「现在」那条线够近就行。foot 是它正下方落地时画在哪。
    static func touches(x: Double, y: Double, die: (x: Double, y: Double, radius: Double), foot: (x: Double, y: Double, radius: Double)) -> Bool {
        let dx = die.x - foot.x, dy = die.y - foot.y, long = dx * dx + dy * dy
        let u = long > 0 ? SRDieMath.clamp(((x - foot.x) * dx + (y - foot.y) * dy) / long, 0, 1) : 1
        return touches(x: x, y: y, die: (foot.x + dx * u, foot.y + dy * u, max(die.radius, foot.radius)))
    }

    /// 屏幕上这一点对应手里那颗该在哪：在站的地方那一竖面上移动，不钻地、不出边。
    static func hold(x: Double, y: Double, camera: DGCamera, distance d: Double) -> DGVec3 {
        let k = camera.scale(at: d), side = max(40, camera.width / 2 - 45) / k
        return DGVec3(SRDieMath.clamp((x - camera.width / 2) / k, -side, side) + camera.pan,
                      SRDieMath.clamp(DGCamera.eye - (y - camera.horizon) / k, SRDieGeometry.inner * SRDieGeometry.radius, 9), -d)
    }

    mutating func begin(x: Double, y: Double, at t: Double) { self = SRDieHand(); samples = [(x, y, t)]; start = (x, y, t) }

    /// 返回这一下走了多远，和要不要震一下（每走四十来点一次）。
    mutating func move(x: Double, y: Double, at t: Double) -> (dx: Double, dy: Double, shake: Bool) {
        guard let last = samples.last else { begin(x: x, y: y, at: t); return (0, 0, false) }
        let dx = x - last.x, dy = y - last.y, m = hypot(dx, dy)
        travel += m
        charge = min(1.1, charge + m / 620)
        samples.append((x, y, t))
        if samples.count > 6 { samples.removeFirst() }
        let shake = travel > nextShake
        if shake { nextShake = travel + 46 }
        return (dx, dy, shake)
    }

    mutating func decay(_ dt: Double) { charge *= exp(-dt * 1.1) }

    /// 松手时的速度，点/毫秒。停了一会儿才松手的不算甩。
    func velocity(at t: Double) -> (x: Double, y: Double) {
        guard let a = samples.first, let b = samples.last, t - b.t < 0.12 else { return (0, 0) }
        let ms = max(16, (b.t - a.t) * 1000)
        return ((b.x - a.x) / ms, (b.y - a.y) / ms)
    }

    /// 拎着停稳了才松手：放回去，不算掷。只是点一下、甩出去、拎远了松开，都还是掷。
    func putsBack(x: Double, y: Double, at t: Double) -> Bool {
        guard let start else { return false }
        let v = velocity(at: t)
        return Self.putsBack(speed: hypot(v.x, v.y), distance: hypot(x - start.x, y - start.y), held: t - start.t)
    }
    static func putsBack(speed: Double, distance: Double, held: Double) -> Bool { speed < still && distance < near && held > long }
}

/// 拎着的时候：像用一根有劲的皮筋吊着，手先走、骰子后到，停手还会晃两下。
struct SRDieCarry: Sendable {
    var position: DGVec3, rotation: SRQuat
    /// 这一刻走多快、转多快：松手以后从这儿接着推。
    private(set) var velocity = DGVec3(0, 0, 0), spin = DGVec3(0, 0, 0)
    private var held = 0.0
    /// 里面的光随力气和时间升起来。
    private(set) var heat = 0.0

    init(position: DGVec3, rotation: SRQuat) { self.position = position; self.rotation = rotation }

    mutating func push(dx: Double, dy: Double) {
        spin.y += dx * 0.3
        spin.x += dy * 0.3
        let l = SRDieMath.length(spin)
        if l > 13 { spin = SRDieMath.scale(spin, 13 / l) }
    }

    mutating func step(toward to: DGVec3, dt: Double) {
        let n = max(1, Int((dt / 0.008).rounded(.up))), s = dt / Double(n), before = velocity, floor = SRDieGeometry.inner * SRDieGeometry.radius
        for _ in 0..<n {
            velocity = SRDieMath.add(velocity, SRDieMath.sub(SRDieMath.scale(SRDieMath.sub(to, position), 190), SRDieMath.scale(velocity, 19)), s)
            position = SRDieMath.add(position, velocity, s)
        }
        if position.y < floor { position.y = floor; velocity.y = max(0, velocity.y) }
        spin.z -= (velocity.x - before.x) * 0.35
        spin.x -= (velocity.y - before.y) * 0.22
        held += dt
        let want = SRDieMath.clamp(0.62 * (1 - exp(-held / 1.1)) + SRDieMath.clamp(SRDieMath.length(velocity) / 34, 0, 1) * 0.55, 0, 1)
        heat += (want - heat) * (1 - exp(-dt * 7))
        let l = SRDieMath.length(spin)
        if l > 0.01 { rotation = (SRQuat(axis: SRDieMath.scale(spin, 1 / l), angle: l * dt) * rotation).normalized }
        spin = SRDieMath.scale(spin, exp(-dt * 2.4))
    }
}

/// 手里那颗自己的镜头和大小，照小程序 run-die/engine 的 view.js（level）、die.js（hand）、body.js（sink）。
/// 正对着它、退到几倍远、视角跟着收窄：中心还在原处，只是不再上小下大。只管画，滚和碰都不知道。
struct SRDieLens: Sendable {
    /// 占屏宽几成；正着看骰子有几个半径宽；退到几倍远。
    static let share = 0.33, wide = 1.9, pull = 4.0
    /// 扔出去几秒里换成场景的镜头，回到手里几秒换回来。
    static let out = 0.7, back = 0.45
    private var turned = 1.0
    /// 用几成手里那套镜头：1 是在手里，0 是和场景同一套。
    var near: Double { SRDieMath.ease(turned) }

    /// away：在滚、停着。
    mutating func step(_ dt: Double, away: Bool) { turned = SRDieMath.clamp(away ? 0 : 1, turned - dt / Self.out, turned + dt / Self.back) }
    mutating func snap(away: Bool) { turned = away ? 0 : 1 }
    func isMoving(away: Bool) -> Bool { turned != (away ? 0 : 1) }

    /// 手里那套画多大；本来就没这么大的小屏不放大。z 是骰子的位置。
    static func small(_ camera: DGCamera, z: Double) -> Double {
        min(1, share * camera.width * max(4, -z - camera.push) / (wide * SRDieGeometry.radius * camera.focal))
    }
    /// 此刻画多大。
    func size(_ camera: DGCamera, z: Double) -> Double { 1 - (1 - Self.small(camera, z: z)) * near }

    /// 画小了要往下挪多少才还贴着地：离地两个单位以上就不挪。
    static func sink(size: Double, y: Double) -> Double {
        let flat = SRDieGeometry.inner * SRDieGeometry.radius
        return flat * (1 - size) * (1 - SRDieMath.ease((y - flat) / 2))
    }

    /// 眼睛退到哪儿：顺着原来的视线往后。
    static func eye(_ eye: DGVec3, at p: DGVec3, near: Double) -> DGVec3 { SRDieMath.add(p, SRDieMath.sub(eye, p), 1 + (pull - 1) * near) }

    /// 投影 × 镜头的四列。near 是 0 就是 DGCamera.project 那一套；不是 0 时两套都按「中心那一点的 w 是 1」对齐再混，中间每一刻中心都不动。
    static func matrix(_ camera: DGCamera, at p: DGVec3, near u: Double) -> [SIMD4<Double>] {
        typealias M = SRDieMath
        let eye = DGVec3(camera.pan, DGCamera.eye + camera.lift, -camera.push)
        // 深浅只用来裁掉太近太远的；进场时它在一两百个单位外。
        let a = 2 * camera.focal / camera.width, b = 2 * camera.focal / camera.height, s = 1 - 2 * camera.horizon / camera.height, deep = 1000 / 999.0
        let x3 = -a * eye.x, y3 = s * eye.z - b * eye.y, z3 = deep * (eye.z - 1)
        let scene: [SIMD4<Double>] = [SIMD4<Double>(a, 0, 0, 0), SIMD4<Double>(0, b, 0, 0), SIMD4<Double>(0, -s, -deep, -1), SIMD4<Double>(x3, y3, z3, eye.z)]
        guard u > 0 else { return scene }
        let D = eye.z - p.z, e = M.sub(eye, p), far = M.length(e), c = M.unit(e), n = hypot(c.x, c.z)
        let right = DGVec3(c.z / n, 0, -c.x / n), up = M.cross(c, right)
        let center = clip(scene, p), midX = center.x / D, midY = center.y / D, kx = a / D, ky = b / D
        /// 收平的那一套，一列：w 是离镜头多远（中心是 1），x、y 是在它身上往右、往上多少。
        func column(_ w: Double, _ x: Double, _ y: Double, _ shift: Double) -> SIMD4<Double> {
            let cx = midX * w + kx * x, cy = midY * w + ky * y
            return SIMD4<Double>(cx, cy, deep * w + shift, w)
        }
        let back = pull * far
        let flat: [SIMD4<Double>] = [column(-c.x / back, right.x, up.x, 0), column(-c.y / back, right.y, up.y, 0), column(-c.z / back, right.z, up.z, 0),
                    column(1 + M.dot(c, p) / back, -M.dot(right, p), -M.dot(up, p), -deep / D)]
        let k = (1 - u) / D
        return (0..<4).map { (i: Int) -> SIMD4<Double> in
            let one: SIMD4<Double> = scene[i] * k, two: SIMD4<Double> = flat[i] * u
            return one + two
        }
    }
    /// 四列乘一个点。
    static func clip(_ m: [SIMD4<Double>], _ v: DGVec3) -> SIMD4<Double> {
        var c = m[3]
        c += m[0] * v.x
        c += m[1] * v.y
        c += m[2] * v.z
        return c
    }
    /// 世界里这一点画在屏幕上哪里。
    static func project(_ m: [SIMD4<Double>], _ v: DGVec3, camera: DGCamera) -> (x: Double, y: Double) {
        let c = clip(m, v)
        return ((c.x / c.w + 1) / 2 * camera.width, (1 - c.y / c.w) / 2 * camera.height)
    }
}

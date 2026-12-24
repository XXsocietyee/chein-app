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
    private var velocity = DGVec3(0, 0, 0), spin = DGVec3(0, 0, 0), held = 0.0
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

/// 等着被拎起来时的示范：自己抬起来、左右晃两下、落回去，像在说「拎我」。
enum SRDieBeckon {
    static let length = 1.15
    /// 返回抬多高、绕着看的方向歪多少。头尾都是零，手随时能打断。
    static func pose(at t: Double) -> (lift: Double, tilt: Double) {
        let u = SRDieMath.clamp(t / length, 0, 1)
        guard u > 0, u < 1 else { return (0, 0) }
        let up = SRDieMath.ease(u / 0.28) * (1 - SRDieMath.ease((u - 0.74) / 0.26))
        return (up * 1.1, up * 0.3 * sin(u * 5 * .pi))
    }
}

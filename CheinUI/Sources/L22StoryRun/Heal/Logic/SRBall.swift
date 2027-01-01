import Foundation

/// playrun/run-ball 的一场。新服每场只补一项，旧服两项共用一个序号。
struct SRBallJob: Equatable, Sendable {
    let what: String, seq: Int, wait: Double, fresh: Bool
    let session: String?, hpBefore: Int, staBefore: Int
    var resumeKey: String? {
        guard let session, !session.isEmpty else { return nil }
        return "story.ball.\(session):\(what):\(seq)"
    }
    func healed(hp: Bool, sta: Bool, healsHP: Int, healsSta: Int) -> Bool {
        (what == "sta" || hp || healsHP > hpBefore) && (what == "hp" || sta || healsSta > staBefore)
    }
    init?(hp: Bool, sta: Bool, preferStamina: Bool, healsHP: Int, healsSta: Int, waitSeconds: Int?, session: String? = nil) {
        guard hp || sta else { return nil }
        self.session = session
        hpBefore = healsHP
        staBefore = healsSta
        fresh = waitSeconds != nil
        if hp && sta && !fresh { what = "all"; seq = healsHP + healsSta }
        else if sta && (!hp || preferStamina) { what = "sta"; seq = healsSta }
        else { what = "hp"; seq = healsHP }
        wait = waitSeconds.map { Double(max(0, min(60, $0))) + 0.5 } ?? 0
    }
}

/// 坐标以球心为准，固定 120 Hz。按键和加速度都只给初速度。
struct SRBall {
    let width: Double, height: Double
    static let radius = 15.0
    var pet: (x: Double, y: Double, radius: Double)? {
        width >= 200 && height >= 240 ? (width - 55, height - 55, 40) : nil
    }
    private(set) var left: Int, x: Double, y: Double, vx = 0.0, vy = 0.0
    private(set) var seconds = 0.0
    private var acc = 0.0, last = -1.0, tapped = -1.0
    private var armed = [true, true, true, true]
    struct Bit { var x: Double, y: Double, born: Double }
    private(set) var bits: [Bit] = []
    private var seed: UInt64

    init(width: Double, height: Double, left: Int = 60, seed: UInt64 = 1) {
        self.width = max(100, width)
        self.height = max(100, height)
        self.left = (1...60).contains(left) ? left : 60
        self.seed = seed
        x = self.width / 2
        y = self.height * 0.7
        for i in 0..<3 { seat(i, born: 0.3 + Double(i) * 0.14) }
    }

    private mutating func random() -> Double {
        seed = seed &* 6364136223846793005 &+ 1
        return Double(seed >> 32) / 4294967296
    }

    private mutating func seat(_ index: Int, born: Double) {
        var best = Bit(x: 44, y: 50, born: born), far = -1.0
        for _ in 0..<30 {
            let px = 44 + random() * (width - 88), py = 50 + random() * max(1, height - 190)
            // 中央留给计数。
            if abs(px - width / 2) < 101 && abs(py - height / 2) < 71 { continue }
            var gap = hypot(px - x, py - y)
            if let pet { gap = min(gap, hypot(px - pet.x, py - pet.y) - pet.radius + 20) }
            for i in bits.indices where i != index { gap = min(gap, hypot(px - bits[i].x, py - bits[i].y)) }
            if gap > far { best = Bit(x: px, y: py, born: born); far = gap }
        }
        if index == bits.count { bits.append(best) } else { bits[index] = best }
    }

    mutating func tap() {
        guard left > 0, seconds - tapped >= 0.16 else { return }
        tapped = seconds
        let live = vx != 0 || vy != 0
        vx = (live ? vx >= 0 : x < width / 2) ? 1250 : -1250
        vy = (live ? vy >= 0 : y < height / 2) ? 640 : -640
    }

    mutating func shake(x: Double, y: Double, dt: Double) {
        let m = hypot(x, y)
        guard left > 0, m.isFinite, m > 3.5, dt.isFinite else { return }
        let k = 520 * min(0.06, max(0.004, dt)) / (1 + m / 9) * (vy * y - vx * x < 0 ? 0.4 : 1)
        vx -= x * k
        vy += y * k
        let scale = min(1, 2300 / hypot(vx, vy))
        vx *= scale
        vy *= scale
    }

    mutating func advance(_ dt: Double) {
        acc += min(0.08, max(0, dt))
        let step = 1.0 / 120
        while acc >= step {
            acc -= step
            seconds += step
            guard left > 0, vx != 0 || vy != 0 else { continue }
            vx *= exp(-0.78 * step)
            vy *= exp(-0.78 * step)
            let n = max(1, Int(ceil(hypot(vx, vy) * step / 9)))
            for _ in 0..<n where left > 0 {
                x += vx * step / Double(n)
                y += vy * step / Double(n)
                let r = Self.radius
                if x < r || x > width - r {
                    hit(x < r ? 0 : 1, speed: abs(vx))
                    x = max(r, min(width - r, x))
                    vx *= -0.93
                }
                if y < r || y > height - r {
                    hit(y < r ? 2 : 3, speed: abs(vy))
                    y = max(r, min(height - r, y))
                    vy *= -0.93
                }
                if let pet, left > 0 {
                    let dx = x - pet.x, dy = y - pet.y, distance = hypot(dx, dy)
                    let reach = pet.radius + r
                    if distance > 0, distance < reach {
                        let ux = dx / distance, uy = dy / distance
                        let inward = -(vx * ux + vy * uy)
                        x = max(r, min(width - r, pet.x + ux * reach))
                        y = max(r, min(height - r, pet.y + uy * reach))
                        if inward > 0 {
                            vx += 1.9 * inward * ux
                            vy += 1.9 * inward * uy
                        }
                    }
                }
                for i in bits.indices where left > 0 && seconds >= bits[i].born && hypot(x - bits[i].x, y - bits[i].y) <= r + 21 {
                    left = max(0, left - 2)
                    last = seconds
                    seat(i, born: seconds + 0.16)
                }
            }
            let away = Self.radius + 22
            if x > away { armed[0] = true }
            if x < width - away { armed[1] = true }
            if y > away { armed[2] = true }
            if y < height - away { armed[3] = true }
            if left == 0 || hypot(vx, vy) < 26 { vx = 0; vy = 0 }
        }
    }

    private mutating func hit(_ edge: Int, speed: Double) {
        if speed > 80 && armed[edge] && seconds - last >= 0.12 && left > 0 {
            left -= 1
            last = seconds
        }
        armed[edge] = false
    }
}

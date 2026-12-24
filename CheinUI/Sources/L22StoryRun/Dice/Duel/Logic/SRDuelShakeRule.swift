import Foundation

/// 晃手机算不算一掷，往哪边、多大力。只管判定：读传感器在 SRDuelShake，时间和读数都从外面传进来。
/// 晃一下就是一掷：方向和力气取自最先那一下，后面往回甩的不算。
struct SRDuelShakeRule: Sendable {
    /// 网页那种读数，米每二次方秒，手往哪边推就往哪边正。
    typealias Push = (x: Double, y: Double, z: Double)
    /// 这一下听出了什么。slosh 是肚子里那盏灯多出来的速度；toss 是和手指甩出去同一种速度，点/毫秒。
    struct Heard: Equatable, Sendable {
        struct Speed: Equatable, Sendable { var x: Double, y: Double }
        var slosh: Speed?, toss: Speed?
    }

    /// 过了 gate 才算掷，过了 sway 灯就跟着晃；等 gather 秒取最大的一下；掷完 rest 秒里不再认。
    static let sway = 1.2, gate = 12.0, gather = 0.06, rest = 0.7, lean = 0.05
    private var best: (x: Double, y: Double, force: Double, since: Double)?, quietUntil = -Double.infinity

    /// 系统报的单位是 g，方向和手真正推的相反。
    static func push(gX x: Double, gY y: Double, gZ z: Double) -> Push { (-x * 9.81, -y * 9.81, -z * 9.81) }

    /// 每来一次读数叫一回。listening：正等着玩家掷，而且手里没拎着。
    mutating func hear(_ v: Push, at now: Double, listening: Bool) -> Heard {
        guard listening else { best = nil; return Heard() }
        if let b = best, now >= b.since + Self.gather - 1e-9 {
            best = nil
            quietUntil = b.since + Self.gather + Self.rest
            return Heard(toss: Self.toss(x: b.x, y: b.y, force: b.force))
        }
        let force = (v.x * v.x + v.y * v.y + v.z * v.z).squareRoot()
        guard force.isFinite else { return Heard() }
        let heard = Heard(slosh: force > Self.sway ? Heard.Speed(x: -v.x * Self.lean, y: -v.y * Self.lean) : nil)
        if now < quietUntil { return heard }
        if let b = best {
            if force > b.force, v.x * b.x + v.y * b.y > 0 { best = (v.x, v.y, force, b.since) }
        } else if force > Self.gate { best = (v.x, v.y, force, now) }
        return heard
    }

    /// 总是往前扔，左右跟着手；越用力越远。
    static func toss(x: Double, y: Double, force: Double) -> Heard.Speed {
        let flat = hypot(x, y), l = flat > 0 ? flat : 1, power = min(1, max(0.12, (force - 10) / 24))
        return .init(x: x / l * (0.35 + 1.35 * power) * min(1, abs(x) / l + 0.15), y: -(0.75 + 1.75 * power))
    }
}

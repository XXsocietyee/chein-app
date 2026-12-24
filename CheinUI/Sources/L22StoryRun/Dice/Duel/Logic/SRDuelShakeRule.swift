import Foundation

/// 摇手机算不算掷，往哪边、多大力。只管算：读传感器在 SRDuelShake，时间和读数都从外面传进来。
/// 来回两次以上、每一下都够用力才算；停手 rest 毫秒才掷，方向和力气取最大那一下。
/// 和小程序 run-duel/engine/shake.js、run-ball/engine/sense.js 一步一步一样，数也一样；真机上要调只调这里。
struct SRDuelShakeRule: Sendable {
    /// 带着重力的读数，单位 g。手往哪边推，那一边就是正。
    typealias Push = (x: Double, y: Double, z: Double)
    struct Speed: Equatable, Sendable { var x: Double, y: Double }
    /// 听出了什么。begin 开始摇，move 正在摇，x、y 是这一刻手给的力（米/秒²）；
    /// end 没摇够就停了；toss 掷出去，和手指甩出去同一种速度，点/毫秒。
    enum Heard: Equatable, Sendable { case begin(x: Double, y: Double), move(x: Double, y: Double), end, toss(Speed) }

    /// 一下要多猛（米/秒²，已去重力）。跑的时候人腾空，往下那半拍最多 9.8，加上滤波的偏差也到不了这里。
    static let hit = 13.0
    /// 和上一下反着多少才算换了方向（两个方向的余弦）。
    static let flip = -0.4
    /// 两下之间隔多久（毫秒）：太近是磕碰的余震，太远就断了，从头数。
    static let near = 45.0, far = 420.0
    /// 第几下起骰子跟着晃；几下算来回两次。
    static let on = 2, need = 4
    /// 小于 calm 算停手，停够 rest 才掷。
    static let calm = 4.5, rest = 180.0
    /// 边走边摇停不干净：这么久没有像样的一下，也算停手。
    static let long = 520.0

    private struct Hit { var x: Double, y: Double, force: Double, at: Double, first: Double }
    private var gravity: Push?, last = 0.0, loud = 0.0
    private(set) var count = 0
    private var now: Hit?, best: Hit?

    /// 系统报的方向和手真正推的相反。
    static func push(gX x: Double, gY y: Double, gZ z: Double) -> Push { (-x, -y, -z) }

    /// 从头数；重力还记着。
    mutating func reset() { count = 0; now = nil; best = nil }

    /// 每来一次读数叫一回，ms 是这次读数的时刻，毫秒。
    mutating func feed(_ a: Push, at ms: Double) -> Heard? {
        guard a.x.isFinite, a.y.isFinite, let q = shed(a, at: ms) else { return nil }
        let x = q.force > 1.5 ? q.x : 0, y = q.force > 1.5 ? q.y : 0, m = q.force, was = count >= Self.on
        if m > Self.calm { loud = ms }
        if let s = now, count < Self.need, ms - s.at > Self.far { reset(); if was { return .end } }
        if m > Self.hit {
            let turned = now.map { (x * $0.x + y * $0.y) / (m * $0.force) < Self.flip } ?? false
            if now == nil || turned && ms - now!.first >= Self.near {
                keepBest()
                count += 1
                now = Hit(x: x, y: y, force: m, at: ms, first: ms)
            } else if !turned {
                if m > now!.force { now!.x = x; now!.y = y; now!.force = m }
                now!.at = ms
            }
        }
        if count >= Self.need, let s = now, ms - loud >= Self.rest || ms - s.at >= Self.long {
            keepBest()
            let v = Self.toss(x: best!.x, y: best!.y, force: best!.force)
            reset()
            return .toss(v)
        }
        return count < Self.on ? nil : was ? .move(x: x, y: y) : .begin(x: x, y: y)
    }

    /// 这一下比记着的更猛就换成它；一样猛的留先来的。
    private mutating func keepBest() { if let now, now.force > best?.force ?? 0 { best = now } }

    /// 不管往哪摇，骰子总往前滚，左右跟着最猛的那一下。
    static func toss(x: Double, y: Double, force: Double) -> Speed {
        let power = min(2.2, max(0.8, force / 14))
        return Speed(x: x / force * power * 0.8, y: -max(0.5, abs(y / force)) * power)
    }

    /// 慢慢变的那部分是重力，减掉剩下的才是手给的力。头一次只记下重力。
    private mutating func shed(_ a: Push, at ms: Double) -> (x: Double, y: Double, force: Double)? {
        let z = a.z.isFinite ? a.z : 0
        guard var g = gravity else { gravity = (a.x, a.y, z); last = ms; return nil }
        let k = 1 - exp(-min(60, max(5, ms - last)) / 1000 * 5)
        last = ms
        g.x += (a.x - g.x) * k; g.y += (a.y - g.y) * k; g.z += (z - g.z) * k
        gravity = g
        let x = (a.x - g.x) * 9.80665, y = (a.y - g.y) * 9.80665
        return (x, y, hypot(x, y))
    }
}

extension SRDuelShakeRule {
    /// 摇着的时候骰子在手里跟着晃：先拎高 lift 点，一份力挪 sway 点，最多挪 most 点。手往哪边，它往另一边落后一点。
    static let lift = 44.0, sway = 4.0, most = 60.0
    static func swayed(x: Double, y: Double, from: (x: Double, y: Double)) -> (x: Double, y: Double) {
        func off(_ v: Double) -> Double { min(most, max(-most, v * sway)) }
        return (from.x - off(x), from.y + off(y))
    }
}

extension SRDuelShakeRule {
    /// 还没到掷的力气：骰子肚子里那盏灯跟着荡一下。v 是去掉重力以后手给的力，单位 g；太轻就是 nil。
    static let stir = 1.2, lean = 0.05
    static func rocked(_ v: Push) -> Speed? {
        let x = v.x * 9.81, y = v.y * 9.81, z = v.z * 9.81, force = (x * x + y * y + z * z).squareRoot()
        return force.isFinite && force > stir ? Speed(x: -x * lean, y: -y * lean) : nil
    }
}

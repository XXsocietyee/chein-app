import Foundation

/// 一件东西上能单独动的一块。
enum SRPetPlayPart: String, CaseIterable, Sendable {
    case still, whole
    case crank, disc, horn, lever, lamp, bell, minute, hour, board, doorLeft, doorRight, crown
    case dial, handle, roller, rope, bucket, red, knob, needle, cloth, smokeA, smokeB, smokeC, stamp
    case head, eyes, armLeft, armRight, key, reel, reelBack, beam
}

/// 这一块现在挪到哪、转多少、多大、多透。角度逆时针为正，和网页一样；pivot 写在画法里。
struct SRPetPlayPose: Equatable, Sendable {
    var x = 0.0, y = 0.0, angle = 0.0, scaleX = 1.0, scaleY = 1.0, alpha = 1.0
}

/// 路尽头那件东西怎么动。数字照 props.js 每一件的 run、hit、open、lift、tick 抄；绕竖轴、横轴转的，在正面看是压扁再展开。
struct SRPetPlayRig: Equatable, Sendable {
    let thing: SRPetModeThing
    private(set) var time = 0.0, turned = 0.0, speed = 0.0
    private(set) var disc = 0.0, handle = 0.0, reel = 0.0, eyes = 0.15, beam = 0.0
    private(set) var isDown = false, swing = 0.0, knock = 0.0, press = 0.0, door = 0.0, lifted = 0.0, hop = 0.0
    /// 正在说话还剩几秒。
    private(set) var talking = 0.0
    /// 大钟的两根针，弧度，顺时针为正。
    private(set) var minute = 0.0, hour = 0.0

    init(_ thing: SRPetModeThing) { self.thing = thing }

    /// 摇：每秒转 v 弧度。
    mutating func turn(_ v: Double, _ dt: Double) {
        guard thing.size.spin != nil else { return }   // 没有能转的地方：东西一动不动
        speed = v; turned += v * dt
        switch thing {
        case .gramo: disc -= v * dt * 0.7
        case .safe: handle += v * dt * 0.3
        case .meter: disc += v * dt
        case .projector: reel -= v * dt; beam += (min(1, abs(v) / 8) * 0.34 - beam) * ease(0.08, dt)
        case .robot: eyes += (0.15 + min(1, abs(v) / 7) * 1.1 - eyes) * ease(0.1, dt)
        default: break
        }
    }
    /// 网页每一帧挪这么多，按六十帧换成和帧率无关的。
    private func ease(_ perFrame: Double, _ dt: Double) -> Double { 1 - pow(1 - perFrame, dt * 60) }

    /// 按下、松开；敲中了算按一下。
    mutating func hit(_ on: Bool) {
        isDown = on
        switch thing {
        case .projector: beam = on ? 0.34 : 0
        case .clock: swing = 1
        case .seal: press = 1
        case .gate: if on { knock = 1 }
        case .robot: eyes = 1.2
        default: break
        }
    }
    /// 敲中一下以后松开：只收回按下去的样子，不再响一次。
    mutating func release() { isDown = false; if thing == .projector { beam = 0 } }
    mutating func open(_ u: Double) {
        let u = min(1, max(0, u))
        switch thing { case .gate: door = u; case .robot: eyes = 1.2; case .projector: beam = 0.3; default: break }
    }
    /// 水桶升到几成。
    mutating func lift(_ u: Double) { if thing == .well { lifted = min(1, max(0, u)) } }
    /// 整件一缩：投中了、敲中了。
    mutating func bump(_ amount: Double = 1) { hop = amount }
    mutating func talk(_ seconds: Double) { talking = max(0, seconds); hop = 0.6 }
    mutating func point(minute m: Double, hour h: Double) { minute = m; hour = h }
    /// 平时走真的时间。
    mutating func point(clock hours: Double) {
        guard hours.isFinite else { return }
        let h = hours.truncatingRemainder(dividingBy: 12), m = (h - h.rounded(.down)) * 60
        minute = m * .pi / 30; hour = h * .pi / 6
    }
    /// still：减弱动态，不自己晃，敲中、投中也不弹，只跟着手和结果变。
    mutating func step(_ dt: Double, still: Bool = false) {
        guard dt > 0 else { return }
        if still { swing = 0; knock = 0; press = 0; hop = 0; talking = 0; return }
        time += dt
        swing *= exp(-dt * 1.4); knock *= exp(-dt * 12); press *= exp(-dt * 6); hop *= exp(-dt * 7)
        talking = max(0, talking - dt)
    }

    /// 整件东西：一缩、说话时摇一摇跳一跳、船在晃。
    var whole: SRPetPlayPose {
        var p = SRPetPlayPose()
        p.scaleX = 1 + hop * 0.08; p.scaleY = 1 - hop * 0.1
        if talking > 0 { p.angle = sin(time / 0.09) * 0.045; p.y = abs(sin(time / 0.13)) * 0.22 }
        switch thing {
        case .boat: p.angle += sin(time * 1.1) * 0.02
        case .doll: p.angle += sin(time * 1.3) * 0.025
        case .gate: p.scaleX *= 1 - knock * 0.012; p.scaleY *= 1 - knock * 0.012   // 往后一震，正面看就是小一点点
        default: break
        }
        return p
    }

    func pose(_ part: SRPetPlayPart) -> SRPetPlayPose {
        var p = SRPetPlayPose()
        let run = min(1, abs(speed) / 4), tremble = sin(time / 0.07) * 0.012 * min(2, abs(speed) / 4)
        switch part {
        case .still: break
        case .whole: return whole
        case .crank, .key: p.scaleY = squash(cos(turned))
        case .roller: p.scaleY = squash(cos(turned))
        case .board: p.scaleX = squash(cos(turned))
        case .dial, .knob: p.angle = -turned
        case .handle: p.angle = handle
        case .disc: p.x = 1.75 * cos(disc); p.y = -0.24 * sin(disc)
        case .horn: p.scaleX = 1 + tremble; p.scaleY = 1 + tremble
        case .lever: p.angle = isDown ? -0.075 : 0.05
        case .lamp: p.alpha = isDown ? 1 : 0.15
        case .bell: p.angle = sin(time * 9) * 0.55 * swing
        case .minute: p.angle = -minute
        case .hour: p.angle = -hour
        case .doorLeft, .doorRight: p.scaleX = cos(door * 1.3)
        case .crown: p.angle = sin(time * 0.9) * 0.012
        case .bucket: p.y = lifted * 4.4
        case .rope: p.scaleY = max(0.1, 5.1 - lifted * 4.4) / 5.1   // 绳头在辘轳上，越卷越短
        case .red: p.x = 1.75 * sin(disc); p.alpha = cos(disc) > -0.1 ? 1 : 0
        case .needle: p.x = sin(turned * -0.5) * 1.7
        case .cloth:
            let s = isDown ? 1.1 : 1 + sin(time / 0.06) * 0.03 * run
            p.scaleX = s; p.scaleY = s
        case .smokeA, .smokeB, .smokeC:
            let i = part == .smokeA ? 0.0 : part == .smokeB ? 1 : 2, u = (time * 0.3 + i / 3).truncatingRemainder(dividingBy: 1)
            p.x = -u * 2.6; p.y = u * 3.6; p.scaleX = 0.4 + u; p.scaleY = p.scaleX; p.alpha = 0.55 * (1 - u)
        case .stamp: p.y = sin(press * .pi) * 3.4
        case .head: p.scaleX = cos(sin(time / 0.42) * robot * 0.4); p.x = sin(sin(time / 0.42) * robot * 0.4) * 0.7
        case .eyes: p.alpha = min(1, eyes)
        case .armLeft: p.scaleY = cos(sin(time / 0.16) * robot * 0.7)
        case .armRight: p.scaleY = cos(sin(time / 0.16 + .pi) * robot * 0.7)
        case .reel, .reelBack: p.angle = part == .reel ? -turned : reel
        case .beam: p.alpha = beam
        }
        return p
    }
    private var robot: Double { min(1, abs(speed) / 7) }
    /// 正好侧过去时也留一条边，不会整块不见。
    private func squash(_ c: Double) -> Double { abs(c) < 0.06 ? (c < 0 ? -0.06 : 0.06) : c }
}

import Foundation

/// 归零以后那颗球要撞满什么。stats 是每一格各是哪一种：两样都归零时一次撞满，心和闪电都在。
struct SRHealConfig: Equatable, Sendable {
    var stats: [DGStat], hits: Int, width: Double, height: Double
    var count: Int { stats.count }

    /// 回几颗、每颗撞几下由服务器给（合同的 healTo）。
    static func standard(_ stats: [DGStat], width: Double, height: Double, hp: Int = 2, stamina: Int = 3, hits: Int = 3) -> SRHealConfig {
        let list = [DGStat.hp, .stamina].filter(stats.contains).flatMap { stat in Array(repeating: stat, count: min(5, max(1, stat == .hp ? hp : stamina))) }
        return SRHealConfig(stats: list, hits: min(6, max(1, hits)), width: width, height: height)
    }
}

enum SRHealInput: Equatable, Sendable {
    case none
    /// 手机歪了多少（-1…1，y 正是正常拿着），shake 是去掉重力以后的加速度，米每二次方秒。
    case tilt(x: Double, y: Double, shake: DGVec3)
    /// 手指这一帧挪了多少点。
    case finger(dx: Double, dy: Double)
    /// 点一下：把球往反方向推。
    case poke(x: Double, y: Double)
    /// 旁白、方向键：直接往那边推一把。网页一下是 680，往上是它的 1.3 倍。
    case shove(x: Double, y: Double)
}

enum SRHealEvent: Equatable, Sendable { case wall(Double), hit(target: Int, strength: Double), filled(Int), kick, done }

struct SRHealBall: Equatable, Sendable { var x: Double, y: Double, velocityX = 60.0, velocityY = 0.0, turn = 0.0 }
struct SRHealTarget: Equatable, Sendable { var stat: DGStat, x: Double, y: Double, hits = 0, isFull = false; fileprivate var touchedAt = -1.0 }

/// 一颗球在屏幕里弹，把空着的几格撞满。没有时间、没有输：球停下来，宠物就过去踢一脚，不动手也过得去。
struct SRHealWorld: Sendable {
    static let ballRadius = 15.0, gravity = 620.0, fastest = 1650.0, top = 172.0, petRadius = 54.0
    static let step = 1 / 240.0
    /// 这么久没碰，宠物踢的那一脚就多算一下。
    static let assistAfter = 4.0
    /// 这么久没撞到一下，球就自己往空着的那格偏，越久偏得越多。网页没有这一条：一直同一个姿势晃，偶尔会永远绕着走。
    static let driftAfter = 6.0

    let config: SRHealConfig
    /// 心和闪电画多大（形状本来是 24 × 24），撞到多近算数。
    let size: Double
    let pet: (x: Double, y: Double)
    private(set) var ball: SRHealBall
    private(set) var targets: [SRHealTarget]
    private(set) var time = 0.0
    /// 最近撞上的那一下：碰在哪、往哪边压扁（弧度）。圈从这里荡开。
    private(set) var contact = (x: 0.0, y: 0.0, angle: 0.0)
    var filled: Int { targets.filter(\.isFull).count }
    var finished: Bool { !targets.contains { !$0.isFull } }

    private var random: DGRandom
    private var left = 0.0, idle = 0.0, lastInput = -100.0, kickedAt = -100.0, restingSince: Double?, wallAt = -1.0, scoredAt = 0.0
    private var fingerX = 0.0, fingerY = 0.0
    private var bottom: Double { config.height - 28 }

    init(config: SRHealConfig, seed: UInt64) {
        self.config = config
        random = DGRandom(seed: seed)
        size = config.count < 3 ? 5.1 : config.count < 4 ? 4.4 : config.count < 6 ? 3.6 : 3
        pet = (config.width - 78, config.height - 92)
        let kx = config.width / 390, ky = (config.height - 200) / 644
        targets = zip(config.stats, Self.places(config.count)).map { SRHealTarget(stat: $0, x: $1.0 * kx, y: Self.top + ($1.1 - Self.top) * ky) }
        ball = SRHealBall(x: 230 * kx, y: 190)
    }

    /// 390 × 844 上摆在哪里。一次最多十格（两样都归零、作者都调到 5）。
    private static func places(_ count: Int) -> [(Double, Double)] {
        switch count {
        case 1: [(190, 350)]
        case 2: [(112, 310), (272, 455)]
        case 3: [(94, 290), (292, 350), (128, 505)]
        case 4: [(90, 280), (292, 292), (104, 480), (282, 500)]
        case 5: [(82, 270), (306, 280), (194, 385), (84, 515), (300, 520)]
        default:
            (0..<count).map { i -> (Double, Double) in
                let column = i % 3
                let x = 78.0 + Double(column) * 117
                let y = 262.0 + Double(i / 3) * 104
                return (x, y + (column == 1 ? 40 : 0))
            }
        }
    }

    /// 走一帧。里面按固定小步算，60 帧、120 帧结果一样；切后台回来的一大段时间直接丢掉。
    mutating func step(_ dt: Double, input: SRHealInput) -> [SRHealEvent] {
        guard dt.isFinite, dt > 0, !finished else { return [] }
        let span = min(dt, 0.1)
        var events: [SRHealEvent] = [], tilt: (x: Double, y: Double)?, shake = DGVec3(0, 0, 0), finger: (x: Double, y: Double)?
        func safe(_ v: Double, _ limit: Double) -> Double { v.isFinite ? min(limit, max(-limit, v)) : 0 }
        switch input {
        case .none: break
        case .tilt(let x, let y, let s):
            tilt = (safe(x, 1), safe(y, 1)); shake = DGVec3(safe(s.x, 60), safe(s.y, 60), 0)
            if abs(safe(x, 1)) > 0.12 || hypot(shake.x, shake.y) > 1.5 { lastInput = time }
            if hypot(shake.x, shake.y) <= 1.5 { shake = DGVec3(0, 0, 0) }   // 手抖不算摇
        case .finger(let dx, let dy):
            finger = (safe(dx, 200) / span, safe(dy, 200) / span)
            if hypot(dx, dy) > 0.5 { lastInput = time }
        case .poke(let x, let y):
            let dx = safe(x, 5000) - ball.x, dy = safe(y, 5000) - ball.y, d = max(1, hypot(dx, dy))
            push(dx / d * 560, dy / d * 560 - 120); lastInput = time
        case .shove(let x, let y): push(safe(x, 2) * 680, safe(y, 2) * 680); lastInput = time
        }
        if finger == nil { fingerX = 0; fingerY = 0 }
        left += span
        while left >= Self.step - 1e-12, !finished {
            left -= Self.step
            tick(Self.step, tilt: tilt, shake: shake, finger: finger, events: &events)
        }
        return events
    }

    /// 还差几下。
    var hitsLeft: Int { targets.reduce(0) { $0 + config.hits - $1.hits } }
    /// 「帮我」：让宠物现在就踢一脚。
    mutating func help() -> [SRHealEvent] {
        guard !finished, time - kickedAt > 0.42 else { return [] }
        var events: [SRHealEvent] = []
        lastInput = -100
        kick(pullX: 0, pullY: Self.gravity, &events)
        return events
    }

    private mutating func push(_ x: Double, _ y: Double) {
        ball.velocityX += x; ball.velocityY += y
        let speed = hypot(ball.velocityX, ball.velocityY)
        if speed > Self.fastest { ball.velocityX *= Self.fastest / speed; ball.velocityY *= Self.fastest / speed }
    }

    private mutating func tick(_ h: Double, tilt: (x: Double, y: Double)?, shake: DGVec3, finger: (x: Double, y: Double)?, events: inout [SRHealEvent]) {
        let R = Self.ballRadius
        time += h
        let grounded = ball.y > bottom - R - 2
        // 没有传感器，或者手机放在桌上没人动：停在地上的球自己滚到宠物那儿。
        let alone = grounded && (tilt == nil || time - lastInput > Self.assistAfter && abs(tilt!.x) < 0.12)
        let pullX = alone ? min(1, max(-1, pet.x - 30 - ball.x)) * 420 : (tilt?.x ?? 0) * 900
        let pullY = Self.gravity * (tilt.map { min(1, max(-0.6, 0.55 + $0.y * 0.6)) } ?? 1)
        var dx = pullX * h - shake.x * h * 210, dy = pullY * h + shake.y * h * 210
        if let finger {   // 手往右猛地一带，球就往左跑
            let k = 1 - exp(-h / 0.03), nx = fingerX + (finger.x - fingerX) * k, ny = fingerY + (finger.y - fingerY) * k
            dx -= (nx - fingerX) * 0.8; dy -= (ny - fingerY) * 0.8
            fingerX = nx; fingerY = ny
        }
        let late = min(1, max(0, (time - scoredAt - Self.driftAfter) / 4))
        if late > 0, time - kickedAt > 0.6, let near = targets.filter({ !$0.isFull }).min(by: { hypot($0.x - ball.x, $0.y - ball.y) < hypot($1.x - ball.x, $1.y - ball.y) }) {
            let d = max(1, hypot(near.x - ball.x, near.y - ball.y))
            dx += (near.x - ball.x) / d * 1100 * late * h; dy += (near.y - ball.y) / d * 1100 * late * h
        }
        push(dx, dy)
        ball.velocityX *= exp(-h * (grounded ? 0.5 : 0.16)); ball.velocityY *= exp(-h * 0.16)
        ball.x += ball.velocityX * h; ball.y += ball.velocityY * h
        bounce(&events)
        if time > 0.52 { touchTargets(&events) }
        if finished { events.append(.done); return }
        touchPet(pullX: pullX, pullY: pullY, &events)
        ball.turn = (ball.turn + ball.velocityX * h / R).truncatingRemainder(dividingBy: 2 * .pi)
        if hypot(ball.velocityX, ball.velocityY) < 30 {
            idle += h
            if idle > 2.4 { kick(pullX: pullX, pullY: pullY, &events) }
        } else { idle = 0 }
    }

    private mutating func bounce(_ events: inout [SRHealEvent]) {
        let R = Self.ballRadius, x0 = 16 + R, x1 = config.width - 16 - R, y0 = Self.top + R, y1 = bottom - R
        var force = 0.0
        let side = ball.x < x0 ? 1.0 : ball.x > x1 ? -1.0 : 0, up = ball.y < y0 ? 1.0 : ball.y > y1 ? -1.0 : 0
        let wall = atan2(up, side)
        if ball.x < x0 { ball.x = x0; force = -ball.velocityX; ball.velocityX = abs(ball.velocityX) * 0.76 }
        else if ball.x > x1 { ball.x = x1; force = ball.velocityX; ball.velocityX = -abs(ball.velocityX) * 0.76 }
        if ball.y < y0 { ball.y = y0; force = max(force, -ball.velocityY); ball.velocityY = abs(ball.velocityY) * 0.76 }
        else if ball.y > y1 { ball.y = y1; force = max(force, ball.velocityY); ball.velocityY = abs(ball.velocityY) < 46 ? 0 : -abs(ball.velocityY) * 0.6 }
        guard force > 90 else { return }
        contact = (ball.x, ball.y, wall)
        if time - wallAt > 0.06 { events.append(.wall(min(1, force / Self.fastest))) }
        wallAt = time
    }

    private mutating func touchTargets(_ events: inout [SRHealEvent]) {
        let reach = size * 9 + Self.ballRadius
        for i in targets.indices where !targets[i].isFull {
            let dx = ball.x - targets[i].x, dy = ball.y - targets[i].y, d = max(hypot(dx, dy), 0.001)
            guard d < reach else { continue }
            let ux = dx / d, uy = dy / d, into = -(ball.velocityX * ux + ball.velocityY * uy)
            ball.x = targets[i].x + ux * reach; ball.y = targets[i].y + uy * reach
            guard into > 0 else { continue }
            ball.velocityX += 1.86 * into * ux; ball.velocityY += 1.86 * into * uy
            contact = (ball.x - ux * Self.ballRadius, ball.y - uy * Self.ballRadius, atan2(uy, ux))
            guard into >= 150, time - targets[i].touchedAt >= 0.19 else { continue }
            targets[i].touchedAt = time; scoredAt = time
            let helped = time - lastInput > Self.assistAfter && time - kickedAt < 0.9
            targets[i].hits = min(config.hits, targets[i].hits + (helped ? 2 : 1))
            events.append(.hit(target: i, strength: min(1, into / Self.fastest)))
            if targets[i].hits == config.hits { targets[i].isFull = true; events.append(.filled(i)) }
        }
    }

    private mutating func touchPet(pullX: Double, pullY: Double, _ events: inout [SRHealEvent]) {
        guard time - kickedAt > 0.42 else { return }
        let reach = Self.petRadius + Self.ballRadius, dx = ball.x - pet.x, dy = ball.y - pet.y, d = max(hypot(dx, dy), 0.001)
        guard d < reach else { return }
        let ux = dx / d, uy = dy / d, into = -(ball.velocityX * ux + ball.velocityY * uy)
        ball.x = pet.x + ux * reach; ball.y = pet.y + uy * reach
        if into > 0 { ball.velocityX += 1.5 * into * ux; ball.velocityY += 1.5 * into * uy }
        guard time - kickedAt > (time - lastInput > Self.assistAfter ? 0.7 : 0.9) else { return }
        let since = restingSince ?? time
        restingSince = since
        if into > 240 || time - since > 0.34 { kick(pullX: pullX, pullY: pullY, &events) }
    }

    /// 踢向一格还空着的。算上手机此刻歪着的重力，歪着也踢得准。
    private mutating func kick(pullX: Double, pullY: Double, _ events: inout [SRHealEvent]) {
        guard let target = targets.filter({ !$0.isFull }).randomElement(using: &random) else { return }
        restingSince = nil; idle = 0; kickedAt = time
        let flight = 0.46, aim = target.x + Double.random(in: -20...20, using: &random)
        ball.velocityX = (aim - ball.x) / flight - 0.5 * pullX * flight
        ball.velocityY = (target.y + 26 - ball.y) / flight - 0.5 * pullY * flight
        push(0, 0)
        contact = (ball.x, ball.y, atan2(ball.velocityY, ball.velocityX))
        events.append(.kick)
    }
}

/// 时间和样子里不靠画布就能算的那几样，照 ball.js。
enum SRHealBeat {
    /// 一句话留多久：字越多留得越久。
    static func talk(_ words: String) -> Double { 1.9 + Double(words.count) * 0.12 }
    /// 落进那一格：2 倍，缩到 0.85，再回来，一共 0.34 秒。
    static let pop = 0.34
    static func pop(_ age: Double) -> Double {
        guard age >= 0, age < pop else { return 1 }
        let t = SRFeelEase.out(age / pop)
        return t < 0.6 ? 2 - 1.15 * t / 0.6 : 0.85 + 0.15 * (t - 0.6) / 0.4
    }
    /// 撞上一格时整页抖一下，0.22 秒：0、1、-0.7、0.35、0，横 5 竖 3。
    static let jolt = 0.22
    static func jolt(_ age: Double) -> Double {
        guard age >= 0, age < jolt else { return 0 }
        let keys = [0, 1, -0.7, 0.35, 0], at = age / jolt * 4, i = min(3, Int(at)), t = at - Double(i)
        // 没写快慢的那种默认是匀的。
        return keys[i] + (keys[i + 1] - keys[i]) * t
    }
    /// 墙要多重才震、才荡开一圈。
    static let wallFelt = 420 / SRHealWorld.fastest, ringSeen = 260 / SRHealWorld.fastest
    /// 一下都没碰过、手机也没动过，到 4.6 秒说最省事的玩法。
    static let hintAt = 4.6
}

/// 末世黄、红、蓝的天顶偏亮，返回和上面那排心背后压一层暗，字才看得清。数照 ball.js 的 HIGH。
enum SRHealShade {
    /// 从屏幕顶上起一共多高；到 solid 为止一样浓，再往下淡没。
    static let height = 230.0, solid = 165.0
    static func high(look: DGLook, palette: DGPalette) -> Double {
        guard look == .survival else { return 0 }
        return switch palette { case .yellow: 0.22; case .red: 0.34; case .blue: 0.46; case .standard, .white: 0 }
    }
}

import Foundation

/// 骰子身上的灯。每一盏有目标值和快慢，改目标，它自己走过去。时间从外面传进来。
struct SRDieBody: Sendable {
    /// 肚子里、朝人那面、棱缝、那面的底、别的面暗下去、发白的金、金面、灰掉、翻盘的金、掷出 20 压黑的那一面、滚的时候烧着的字（要停的那一面、别的面）。
    enum Lamp: Int, CaseIterable, Sendable { case heat, lit, seam, fill, dim, gold, gild, ash, lucky, twenty, blaze, blazeRest }
    private struct Step: Sendable { var wait: Double, wants: [(Lamp, Double, Double)], tint: String?, kick: Double }

    let skin: SRDieSkin
    /// 玩家那颗：从头到尾都是暗刻字，只有停稳后朝人那面亮。宠物那颗一直亮着。
    let isOwn: Bool
    /// 离地几颗高（一颗 = 直径），贴着地是 0，拎在手里也算。影子跟着它。
    var lift = 0.0
    private var value = [Double](repeating: 0, count: 12), goal = [Double](repeating: 0, count: 12)
    private var rate: [Double] = [6, 9, 9, 4, 5, 5, 5, 16, 9, 30, 9, 9]
    private var steps: [Step] = [], kicked = 0.0
    private(set) var clock: Double
    /// 朝人的那一面是几号。
    private(set) var face = 20

    // 输赢的颜色从数字往外漫。
    private var glow: SIMD3<Double>, result: SIMD3<Double>, front = -0.4, frontSpeed = 0.0

    // 幸运
    private(set) var luck = 0
    private var warmth = 0.0, burn = 0.0, luckFrom = 0.0, luckAge = 0.0, luckTime = 0.0, burning = false

    // 面上换字
    private(set) var text: String?
    private(set) var oldText: String?
    private var morph = 1.0, morphTime = 0.0

    /// 灯吊在肚子里，骰子一停一转它才跟上来。
    private var swing = Swing()
    /// 掷出 20 时扫过棱的那道亮，走完停在 1。
    private var sweep = 0.0
    /// 灯在哪儿，骰子自己的方向。
    private(set) var lamp = DGVec3(0, 0, 0)

    /// 现在朝人那面亮的是什么颜色，静态画法用。
    private(set) var tone: String

    // 颜色先换成数，每一帧不再拆字符串。
    private let base: SIMD3<Double>, ink: SIMD3<Double>, edge: SIMD3<Double>, gold: SIMD3<Double>, shade: SIMD3<Double>, warms: [SIMD3<Double>], cool: Double

    init(skin: SRDieSkin, clock: Double = 0, isOwn: Bool = false) {
        self.skin = skin
        self.isOwn = isOwn
        self.clock = clock
        tone = skin.glow
        base = SRDieSkin.rgb(skin.base); ink = SRDieSkin.rgb(skin.ink); edge = SRDieSkin.rgb(skin.edge)
        gold = SRDieSkin.rgb(skin.gold); shade = SRDieSkin.rgb(skin.shade); warms = skin.luck.map(SRDieSkin.rgb)
        glow = SRDieSkin.rgb(skin.glow); result = glow
        // 原来就偏黄的数字让一让，把暖色留给幸运。
        cool = SRDieMath.clamp((ink.x - ink.z) * 1.6, 0, 1) * 0.85
        value[Lamp.gild.rawValue] = 1; goal[Lamp.gild.rawValue] = 1
        value[Lamp.dim.rawValue] = 0.85; goal[Lamp.dim.rawValue] = 0.85
    }

    subscript(_ l: Lamp) -> Double { value[l.rawValue] }

    mutating func want(_ l: Lamp, _ v: Double, _ r: Double? = nil) { goal[l.rawValue] = v; if let r { rate[l.rawValue] = r } }
    private mutating func want(_ all: [(Lamp, Double, Double)]) { for (l, v, r) in all { want(l, v, r) } }
    mutating func kick(_ v: Double) { kicked = min(1, max(kicked, v)) }

    /// 掷之前的暗刻字：末世、纸本提亮一成，站在路上也看得见；一掷出去就回平常。
    mutating func attend() { if isOwn, let v = Self.waiting[skin.kind] { want(.dim, v) } }
    mutating func thrown() { if isOwn, Self.waiting[skin.kind] != nil { value[Lamp.dim.rawValue] = 0.85; goal[Lamp.dim.rawValue] = 0.85 } }
    /// 1 是纸本，2 是末世。
    private static let waiting = [1: 0.45, 2: 0.60]

    mutating func turn(to number: Int) { face = min(20, max(1, number)) }

    /// 只有末世：滚的时候数字甩着火。出手 0.15 秒从暗刻里烧起来，最后半圈越慢火越小，停住以前别的面已经暗好，只剩要停的那一面。
    /// age 是滚了几秒；left 是离停稳还要转多少弧度，点数还没回来就是 nil。
    mutating func blaze(age: Double, left: Double?, number: Int?) {
        guard skin.kind == 2 else { return }
        let up = SRDieMath.ease(age / 0.15), rest = min(up, SRDieMath.ease(((left ?? 9) - 0.06) / 0.44))
        blazing = number ?? 0
        for (l, v) in [(Lamp.blaze, up), (.blazeRest, rest)] { value[l.rawValue] = v; goal[l.rawValue] = v }
        if rest < up { want(.heat, 0.22 + 0.28 * rest, 6) }
    }
    private var blazing = 0

    /// 末世以外的三套滚着不烧：离停稳还剩半秒，要停的那一面开始压暗、数字先亮，剩 0.1 秒已经点满；停稳那一刻不再换。left 是还剩几秒。
    mutating func early(left: Double, number: Int) {
        guard isOwn, skin.kind != 2, left < 0.5 else { return }
        let u = left <= 0 ? 1 : SRDieMath.ease((0.5 - left) / 0.4)
        turn(to: number)
        value[Lamp.lit.rawValue] = u; goal[Lamp.lit.rawValue] = u
    }

    /// 停稳以后亮起来：先棱缝，再数字，再整面。
    mutating func settle(quick: Bool) {
        steps = []
        want([(.ash, 0, 16), (.blazeRest, 0, 30)])
        if quick { want([(.blaze, 0, 30), (.seam, 0.55, 30), (.lit, 1, 30), (.fill, 0.7, 30), (.dim, 0.8, 30), (.heat, 0.3, 30)]); return }
        want([(.heat, 0.22, 5), (.seam, 1, 8), (.dim, 0.85, 5)])
        steps = [Step(wait: 0.05, wants: [(.lit, 1, 11)], tint: nil, kick: 0), Step(wait: 0.12, wants: [(.blaze, 0, 12)], tint: nil, kick: 0), Step(wait: 0.43, wants: [(.fill, 0.8, 5)], tint: nil, kick: 0),
                 Step(wait: 0.62, wants: [(.seam, 0.55, 3), (.heat, 0.34, 3)], tint: nil, kick: 0)]
    }

    mutating func darken() {
        steps = []
        want([(.ash, 0, 16), (.lucky, 0, 7), (.gild, 1, 5), (.gold, 0, 5), (.seam, 0, 7), (.lit, 0, 7), (.fill, 0, 6), (.dim, 0.85, 5), (.heat, 0, 4), (.twenty, 0, 9), (.blaze, 0, 30), (.blazeRest, 0, 30)])
        sweep = 0
        tint(nil, 0)
        text = nil; oldText = nil; morph = 1
    }

    mutating func light(_ outcome: DGDieLight, quick: Bool) {
        steps = []
        want([(.blaze, 0, 12), (.blazeRest, 0, 30)])
        switch outcome {
        case .none:
            want([(.ash, 0, 16), (.lucky, 0, 8), (.gild, 1, 7), (.gold, 0, 5)])
            tint(nil, 0)
        case .lucky:
            // 翻盘那一刻：先灰一下（不超过 150 毫秒），金和地上的光一起亮。
            let up: [(Lamp, Double, Double)] = [(.ash, 0, 18), (.gold, 1, 14), (.lucky, 1, 12), (.gild, 1, 12), (.lit, 1, 14), (.fill, 1, 12), (.heat, 0.5, 12), (.seam, 0.85, 12)]
            let calm = Step(wait: quick ? 0.9 : 1.02, wants: [(.heat, 0.32, 2), (.seam, 0.6, 2)], tint: nil, kick: 0)
            if quick { want(up); tint(skin.luckGlow, 0.34); kick(1); steps = [calm]; return }
            want([(.ash, 0.9, 26), (.lit, 0.5, 20), (.fill, 0, 24), (.heat, 0, 24), (.seam, 0, 24)])
            steps = [Step(wait: 0.12, wants: up, tint: skin.luckGlow, kick: 1), calm]
        case .passed, .failed, .critical:
            let good = outcome != .failed, crit = outcome == .critical
            want([(.ash, 0, 16), (.lucky, 0, 8), (.gild, crit ? 1 : 0.1, 7), (.lit, 1, 9), (.gold, crit ? 1 : 0, 5),
                  (.fill, good ? 0.9 : 0.45, 5), (.heat, good ? 0.34 : 0.12, 4), (.seam, good ? 0.7 : 0.28, 4)])
            tint(crit ? skin.critical : good ? skin.passed : skin.failed, good ? 0.56 : 0.9)
            kick(good ? 1 : 0.35)
            if crit, isOwn, !quick { sweep = 0.01 }
        }
    }

    private mutating func tint(_ hex: String?, _ time: Double) {
        tone = hex ?? skin.glow
        guard let hex else { glow = SRDieSkin.rgb(skin.glow); result = glow; front = -0.4; frontSpeed = 0; return }
        if front > 1.9 { glow = result }
        result = SRDieSkin.rgb(hex)
        front = -0.1
        frontSpeed = 2.6 / max(0.05, time)
    }

    /// 幸运变成 n 颗，一颗一颗亮；burn 是一次烧光。
    mutating func setLuck(_ n: Int, duration: Double, burn fire: Bool) {
        let to = min(5, max(0, n))
        if luckTime > 0 { warmth = Double(luck); luckTime = 0; burn = 0 }
        luckFrom = warmth
        luck = to
        if duration <= 0 || warmth == Double(to) { warmth = Double(to); return }
        luckAge = 0
        luckTime = max(0.08, duration)
        burning = fire && Double(to) < warmth
        if burning { kicked = 1 }
    }

    /// 旧的字边沿先烧化，再长成新的。
    mutating func setText(_ new: String?, duration: Double) {
        if new == text { return }
        oldText = text ?? String(face)
        text = new
        morph = duration <= 0 ? 1 : 0
        morphTime = max(0.05, duration)
        if new == nil && duration <= 0 { oldText = nil }
        kick(0.7)
    }

    /// 减弱动态、快进：所有灯直接到位。
    mutating func finish() {
        for s in steps { want(s.wants); if let c = s.tint { tint(c, 0.05) } }
        steps = []; kicked = 0
        for i in value.indices { value[i] = goal[i] }
        if frontSpeed > 0 { front = 2.6; frontSpeed = 0 }
        warmth = Double(luck); luckTime = 0; burn = 0; morph = 1
    }

    /// 还有哪盏灯没走到。
    var moving: Bool {
        if swing.isMoving || sweep > 0 && sweep < 1 { return true }
        if !steps.isEmpty || kicked > 0.01 || luckTime > 0 || morph < 1 || frontSpeed > 0 { return true }
        // 等着的时候里面的光慢慢呼吸，差的那一点不算在动，不然一直按最快的画。
        for i in value.indices where abs(value[i] - goal[i]) > (i == Lamp.heat.rawValue ? 0.03 : 0.004) { return true }
        return false
    }

    mutating func tick(_ dt: Double) {
        clock += dt
        var i = 0
        while i < steps.count {
            steps[i].wait -= dt
            if steps[i].wait <= 0 {
                let s = steps.remove(at: i)
                want(s.wants)
                if let c = s.tint { tint(c, 0.34) }
                if s.kick > 0 { kick(s.kick) }
            } else { i += 1 }
        }
        kicked *= exp(-dt * 5.5)
        for i in value.indices {
            let extra = i == Lamp.heat.rawValue ? kicked * 0.55 : i == Lamp.seam.rawValue ? kicked * 0.35 : i == Lamp.fill.rawValue ? kicked * 0.5 : 0
            value[i] += (goal[i] + extra - value[i]) * (1 - exp(-dt * rate[i]))
        }
        if luckTime > 0 {
            luckAge += dt
            let u = min(1, luckAge / luckTime)
            if burning { burn = u } else { warmth = luckFrom + (Double(luck) - luckFrom) * u }
            if u >= 1 { luckTime = 0; burn = 0; warmth = Double(luck) }
        }
        if morph < 1 { morph = min(1, morph + dt / morphTime); if morph >= 1 && text == nil { oldText = nil } }
        if frontSpeed > 0 { front += dt * frontSpeed; if front > 2.5 { frontSpeed = 0 } }
        if sweep > 0 { sweep = min(1, sweep + dt * 1.9) }
    }

    /// 灯跟着骰子晃一步。每一帧在 tick 后面叫；still 是减弱动态，直接到位。
    mutating func sway(_ dt: Double, position: DGVec3, rotation: SRQuat, still: Bool = false) {
        let home = goal[Lamp.lit.rawValue] > 0 ? rotation.rotate(SRDieMath.scale(SRDieGeometry.byNumber[face].normal, 0.34)) : nil
        swing.step(dt, position: position, rotation: rotation, home: home, clock: clock, still: still)
        lamp = rotation.inverse.rotate(swing.at)
    }

    /// 它照在宠物身上的那束光：什么颜色、多亮。照在地上的颜色一样，亮要另算，见 groundShine。
    var floorLight: (color: SIMD3<Double>, shine: Double) {
        let au = SRDieMath.ease((warmth - 4.25) / 0.75)
        var floor = glow + (gold - glow) * (au * self[.gild] * (1 - burn) * 0.8)
        floor += (result - floor) * SRDieMath.clamp(front - 0.5, 0, 1)
        return (floor, SRDieMath.clamp(self[.heat] * 0.35 + self[.lit] * 0.32 + self[.seam] * 0.2 + self[.fill] * 0.25, 0, 1.3))
    }

    /// 照在地上有多亮。料是实的，肚子里的光漏不出来，只剩数字和棱照下来的。
    var groundShine: Double { SRDieMath.clamp(self[.heat] * 0.12 + self[.lit] * 0.32 + self[.seam] * 0.2 + self[.fill] * 0.25, 0, 1.3) }

    /// 交给着色器的那一包。slot：把一个字换成贴图里第几格，负数是没有。
    /// near 是用几成手里那套镜头；height 是骰子离地多高（画小了往下挪过的不算），不给就按 position 算。
    func uniform(position p: DGVec3, rotation q: SRQuat, scale s: Double, camera: DGCamera, near: Double = 0, height: Double? = nil, slot: (String) -> Int) -> SRDieUniform {
        typealias M = SRDieMath
        func f4(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { SIMD4(Float(a), Float(b), Float(c), Float(d)) }
        func f4(_ v: SIMD3<Double>, _ d: Double) -> SIMD4<Float> { f4(v.x, v.y, v.z, d) }
        let eye = SRDieLens.eye(DGVec3(camera.pan, DGCamera.eye + camera.lift, -camera.push), at: p, near: near), k = max(0.01, s)
        let see = SRDieLens.matrix(camera, at: p, near: near).map { SIMD4<Float>($0) }
        let look = M.scale(q.inverse.rotate(M.sub(eye, p)), 1 / k), n = SRDieGeometry.byNumber[face].normal
        // 颜色一颗比一颗暖，刻线一颗比一颗长，第五颗才变金。
        let i = min(5, Int(warmth)), u = warmth - Double(i), a = warms[min(4, max(0, i - 1))], b = warms[min(4, i)]
        let warm = a + (b - a) * (i > 0 ? u : 0), carve = Self.carve[i] + (Self.carve[min(5, i + 1)] - Self.carve[i]) * u, au = M.ease((warmth - 4.25) / 0.75)
        let floor = floorLight.color
        let new = text ?? String(face), swapping = oldText != nil && morph < 1
        let slotB = text == nil && !swapping ? -1 : slot(new), slotA = swapping ? slot(oldText ?? new) : slotB
        return SRDieUniform(place: f4(p.x, p.y, p.z, s), turn: f4(q.x, q.y, q.z, q.w), seeX: see[0], seeY: see[1], seeZ: see[2], seeW: see[3],
                            eye: f4(eye.x, eye.y, eye.z, clock), look: f4(look.x, look.y, look.z, Double(face)), front: f4(n.x, n.y, n.z, Double(skin.kind)),
                            base: f4(base, skin.dim), ink: f4(ink, self[.heat]), edge: f4(edge, self[.lit]), glow: f4(glow, self[.seam]), result: f4(result, self[.fill]),
                            warm: f4(warm, front), gold: f4(gold, self[.dim]), lamps: f4(self[.gold], self[.gild], self[.ash], self[.lucky]),
                            luck: f4(warmth, carve, au, burn), text: f4(M.clamp(warmth, 0, 1) * cool, M.ease(morph), Double(slotA), Double(slotB)),
                            shade: f4(shade, skin.shadeStrength), floor: f4(floor, groundShine),
                            ground: f4(max(0, height ?? p.y - SRDieGeometry.inner * k) / k, skin.floorLift, self[.twenty], sweep),
                            core: f4(lamp.x, lamp.y, lamp.z, isOwn ? 1 : 0),
                            blaze: f4(self[.blaze], self[.blazeRest], Double(blazing), skin.trim))
    }

    /// 肚子里吊着的那盏灯：骰子一停一转，它才甩过去再荡回来。
    private struct Swing: Sendable {
        private(set) var at = DGVec3(0, 0, 0)
        private var speed = DGVec3(0, 0, 0), was: (position: DGVec3, rotation: SRQuat, speed: DGVec3)?

        var isMoving: Bool { SRDieMath.length(speed) > 0.02 }

        /// home 是朝人那面亮着时它靠住的地方；没亮就垂在底下，转得越快荡得越开。
        mutating func step(_ dt: Double, position: DGVec3, rotation: SRQuat, home: DGVec3?, clock: Double, still: Bool) {
            typealias M = SRDieMath
            if still { at = home ?? DGVec3(0, -0.10, 0); speed = DGVec3(0, 0, 0); was = nil; return }
            let gap = max(0.004, dt), old = was ?? (position, rotation, DGVec3(0, 0, 0))
            var now = M.scale(M.sub(position, old.position), 1 / gap)
            // 一下子挪很远是摆位置，不是甩。
            let isJump = M.length(now) > 160
            if isJump { now = DGVec3(0, 0, 0) } else {
                speed.x -= (now.x - old.speed.x) * 0.09
                speed.y -= (now.y - old.speed.y) * 0.075
                speed.z -= (now.z - old.speed.z) * 0.09
            }
            let a = old.rotation, b = rotation, dot = abs(a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w), turning = 2 * acos(min(1, dot)) / gap
            was = (position, rotation, now)
            let wide = min(0.42, turning * 0.028), phase = clock * 7.3
            let goal = home ?? DGVec3(cos(phase) * wide, -0.10 - wide * 0.3, sin(phase * 1.31) * wide)
            let pull = home == nil ? 95.0 : 130, drag = home == nil ? 6.5 : 13, count = max(1, Int((dt / 0.008).rounded(.up))), s = dt / Double(count)
            for _ in 0..<count {
                speed.x += ((goal.x - at.x) * pull - speed.x * drag) * s
                speed.y += ((goal.y - at.y) * pull - speed.y * drag) * s
                speed.z += ((goal.z - at.z) * pull - speed.z * drag) * s
                at = DGVec3(at.x + speed.x * s, at.y + speed.y * s, at.z + speed.z * s)
            }
            let far = M.length(at)
            if far > 0.66 { at = M.scale(at, 0.66 / far); speed = M.scale(speed, 0.6) }
        }
    }

    private static let carve = [0, 0.22, 0.42, 0.62, 0.82, 1.1]
}

/// 和着色器里的 U 一格对一格。全用四个一组，两边的对齐才不会错。
struct SRDieUniform: Sendable {
    var place: SIMD4<Float>, turn: SIMD4<Float>, seeX: SIMD4<Float>, seeY: SIMD4<Float>, seeZ: SIMD4<Float>, seeW: SIMD4<Float>
    var eye: SIMD4<Float>, look: SIMD4<Float>, front: SIMD4<Float>
    var base: SIMD4<Float>, ink: SIMD4<Float>, edge: SIMD4<Float>, glow: SIMD4<Float>, result: SIMD4<Float>, warm: SIMD4<Float>, gold: SIMD4<Float>
    var lamps: SIMD4<Float>, luck: SIMD4<Float>, text: SIMD4<Float>, shade: SIMD4<Float>, floor: SIMD4<Float>, ground: SIMD4<Float>, core: SIMD4<Float>, blaze: SIMD4<Float>
}

import Foundation

/// 输赢那一下，某一刻画面上全部的数。照 win.js 的 s.tick 翻：收、放、退、幸运四段。时刻一律从 SRWinPlan 取。
/// 距离的单位和场景一样，亮度大多 0…1，放开那一瞬会过 1。
struct SRWinLight: Equatable, Sendable {
    /// 全场暗多少；你那颗、宠物那颗脚下多亮。
    var dim = 0.0, mineFloor = 0.0, petFloor = 0.0
    /// 放开以后过了几秒；光走了多远、多亮；从骰子走到天边要几秒。
    var since = 0.0, reach = 0.0, lit = 0.0, spread = SRWinLight.fullSpread
    /// 骰子周围的光晕；rim 小于 1 时光晕让出骰子自己；veil 是放开那一下的一层白。
    var core = 0.0, rim = 1.0, veil = 0.0
    /// 赢了贴着地漫开的那一圈：走多远、多亮；掷出 20 走两圈，second 是后一圈。afterglow：走过的地方留一点，慢慢退。
    var ring = Ring(), second = Ring(), afterglow = 0.0
    struct Ring: Equatable, Sendable { var reach = 0.0, bright = 0.0 }
    /// 幸运时缝里的金：多亮、走到多远；满五颗再来一道（没有就是 -99）。isFull 为真才铺满。
    var gold = 0.0, goldReach = 0.0, goldWave = -99.0, isFull = false
    /// 格子：从你这边亮到第几格、从对面亮回来几格、第几格往后是差的、差的有多红、多亮、透明度。
    var head = 0.0, back = 0.0, missingFrom = 99.0, ember = 0.0, bright = 1.0, steps = 0.0
    /// 你那颗肚子里、宠物那颗肚子里的光；宠物那颗被压灭了没有。
    var dieHeat = 0.0, rivalHeat = 0.0, isRivalOut = false
    /// 宠物身上：你的光照到多少、它自己那颗映着多少、被推开几个单位。
    var petLight = 0.0, petWarm = 0.0, petSlide = 0.0
    /// 镜头要凑到几倍；凑向哪：0 是两颗中间，1 是你那颗。
    var zoom = 1.0, focus = 0.0
    /// 掷出 20：光从骰子边上往外散，画在骰子后面，不盖数字；漫开的两圈和那一串格子都是金的。
    var isTwenty = false
    /// 刚好够到：宠物那颗不灭，跟着一起亮。
    var isRivalLit = false
    /// 整片光都换成金色。只有落在幸运面，从光倒着流回来那一刻起。
    var isGold = false

    /// 宠物身上暗多少：被照着的地方不暗。
    var petDim: Double { dim * (1 - min(1, petLight * 0.55 + petWarm * 0.5)) }

    static let fullSpread = 0.62, far = 150.0

    static func at(_ time: Double, plan: SRWinPlan, kind: DGRollKind, full: Bool, distance: Double, look: DGLook = .stardust, pale: Double = 0) -> SRWinLight {
        let t = time.isFinite ? max(0, time) : 0, tier = plan.tier, full = full && tier == .lucky
        var l: SRWinLight
        if plan.reduced { l = settled(plan, full: full) }
        else if tier == .lucky, t < plan.release { l = pulling(t, plan, full: full) }
        else if t < plan.release { l = gathering(t, plan) }
        else if tier.passed { l = freed(t, plan, kind: kind, full: full, distance: distance, look: look, pale: min(1, max(0, pale))) }
        else {
            l = ebbing(t, plan, kind: kind)
            // 网页从「够」接到「退」会闪一下（掷得越少闪得越明显），这里八十毫秒接上。
            let k = SRWinPlan.smooth((t - plan.release) / 0.08)
            if k < 1 {
                let a = gathering(plan.release, plan)
                func mix(_ p: Double, _ q: Double) -> Double { p + (q - p) * k }
                l.dim = mix(a.dim, l.dim); l.mineFloor = mix(a.mineFloor, l.mineFloor); l.petFloor = mix(a.petFloor, l.petFloor); l.core = mix(a.core, l.core)
                l.dieHeat = mix(a.dieHeat, l.dieHeat); l.rivalHeat = mix(a.rivalHeat, l.rivalHeat); l.petWarm = mix(a.petWarm, l.petWarm)
            }
        }
        l.spread = spread(plan); l.isFull = full; l.isTwenty = tier == .crit
        if !tier.passed {
            l.missingFrom = Double(plan.reached)
            if !plan.reduced { l.dim = min(l.dim, softly(t, plan)) }
        }
        return l
    }

    // MARK: 四段

    /// 减弱动态：光已经铺开，或者停在差的那几格。
    private static func settled(_ plan: SRWinPlan, full: Bool) -> SRWinLight {
        let passed = plan.tier.passed, lucky = plan.tier == .lucky, edge = plan.tier == .edge
        var l = SRWinLight()
        l.dim = passed ? 0 : 0.45; l.mineFloor = passed ? 0.5 : 0.16; l.petFloor = edge ? 0.6 : passed ? 0 : 0.7; l.petWarm = passed ? 0 : 0.9
        l.steps = 1; l.head = Double(plan.reached); l.ember = passed ? 0 : 1
        l.dieHeat = passed ? 1 : 0.2; l.rivalHeat = passed ? 0 : 0.5; l.isRivalOut = passed && !edge; l.isRivalLit = edge
        if passed { l.since = 9; l.reach = 60; l.lit = 0.22; l.petLight = 0.7; l.core = 0.3 }
        if passed { l.afterglow = plan.tier == .crit ? 0.2 : 0.22 }
        if lucky { l.isGold = true; l.gold = full ? 1.3 : 1; l.goldReach = 90; l.back = Double(plan.cells) }
        return l
    }

    /// 收：只剩两颗骰子和中间那条路。赢的在光走到头那一刻把对面压灭；刚好够到的不灭，两颗一起亮。
    private static func gathering(_ t: Double, _ plan: SRWinPlan) -> SRWinLight {
        let passed = plan.tier.passed, crit = plan.tier == .crit, edge = plan.tier == .edge
        let u = smooth(0, max(0.2, plan.touch * 0.8), t), dead = passed ? smooth(plan.touch, plan.touch + 0.07, t) * (edge ? 0.25 : 1) : 0
        // 伸手去够的那半格只画在格子上，不算进亮度。
        let lit = plan.lit(at: t), share = min(lit, Double(plan.reached)) / Double(plan.cells)
        var l = SRWinLight()
        l.steps = smooth(0, 0.12, t); l.head = lit; l.bright = 1 - 0.8 * dead
        l.dim = (0.5 + 0.12 * u + (crit ? 0.1 : 0) + 0.1 * dead) * u
        l.mineFloor = (0.26 + 0.3 * share) * (1 - 0.72 * dead); l.petFloor = 0.5 * u * (1 - dead); l.petWarm = 0.55 * u * (1 - dead)
        l.core = (0.3 + 0.3 * share) * (1 - 0.62 * dead); l.dieHeat = (0.35 + 0.3 * share) * (1 - 0.55 * dead)
        l.rivalHeat = (edge ? 0.7 + 0.3 * dead : (0.6 + 0.1 * sin(t / 0.06)) * (1 - dead)) * 0.5; l.isRivalOut = dead >= 1
        // 够不着时手在抖。
        if !passed, plan.last > 0, t > plan.touch, (t - plan.touch) / max(plan.reach, 1e-6) < 0.85 { l.head += 0.05 * sin((t - plan.touch) / 0.018) }
        l.zoom = Self.zoom(t, plan, full: false)
        return l
    }

    /// 落在幸运面：先输掉，光走不了几格就灭；然后对面那颗的光倒着流回来，流到你那颗里变成金的。
    private static func pulling(_ t: Double, _ plan: SRWinPlan, full: Bool) -> SRWinLight {
        let flip = plan.touch + plan.lose, home = flip + plan.pull
        let u = smooth(0, 0.26, t), gone = smooth(plan.touch, flip, t), f = min(1, max(0, (t - flip) / max(plan.pull, 1e-6)))
        let pull = f * f * (1.6 - 0.6 * f), got = smooth(home, home + 0.09, t), left = 1 - pull
        var l = SRWinLight()
        l.steps = u * (1 - 0.75 * got); l.head = t < flip ? plan.lit(at: t) : 0; l.back = t < flip ? 0 : plan.lit(at: t); l.bright = 0.55 + 0.75 * smooth(0, 0.1, f)
        l.dim = (0.6 + 0.1 * gone + 0.12 * got) * u
        l.mineFloor = 0.2 * (1 - gone) + 0.62 * pull * (1 - 0.55 * got); l.core = 0.16 * (1 - gone) + 0.62 * pull * (1 - 0.35 * got)
        l.dieHeat = 0.12 * (1 - gone) + 0.8 * pull
        l.petFloor = 0.72 * left; l.petWarm = 0.85 * left; l.isRivalOut = f >= 1; l.rivalHeat = f < 1 ? (0.6 * left + 0.02) * 0.5 : 0
        l.isGold = t >= flip
        l.zoom = Self.zoom(t, plan, full: full); l.focus = smooth(flip, flip + 0.16, t)
        return l
    }

    /// 放：定一下，然后光从你那颗里放开，照到它、照到地、照到整个画面。
    private static func freed(_ t: Double, _ plan: SRWinPlan, kind: DGRollKind, full: Bool, distance: Double, look: DGLook, pale: Double) -> SRWinLight {
        let tier = plan.tier, lucky = tier == .lucky, edge = tier == .edge, loud = loudness(plan, kind: kind, full: full), e = t - plan.release - plan.stop
        var l = SRWinLight()
        l.isRivalOut = !edge; l.isRivalLit = edge; l.isGold = lucky; l.focus = lucky ? 1 : 0; l.zoom = Self.zoom(t, plan, full: full)
        l.head = lucky ? 0 : Double(plan.cells); l.back = lucky ? Double(plan.cells) : 0; l.bright = lucky ? 1.3 : edge ? 0.8 : 0.2
        guard e >= 0 else {
            l.dim = 0.78; l.rim = 0.86; l.petFloor = edge ? 0.375 : 0; l.petWarm = edge ? 0.4125 : 0; l.core = 1.35 * loud; l.mineFloor = 1; l.dieHeat = 1; l.steps = 0.6
            return l
        }
        let spread = Self.spread(plan), arrive = spread * pow(max(0, distance) / far, 0.4545)
        // 亮一秒里就退下去，只留骰子脚边和光走过的那一段。
        let life = exp(-max(0, e - 0.16) * 2.6), keep = 0.2 + 0.8 * life
        l.since = e; l.reach = min(far * 1.7, far * pow(e / spread, 2.2) * (tier == .big ? 1.35 : 1))
        l.lit = min(1.1, max(0.7, loud)) * keep; l.dim = 0.72 * (1 - smooth(0.1, 0.8, e))
        l.petLight = smooth(arrive - 0.03, arrive + 0.05, e) * keep * loud
        l.core = 0.62 * ((look == .stardust ? 0.5 - 0.24 * smooth(0.25, 0.9, e) : 0.5) + 1.15 * exp(-e * 6)) * loud
        l.rim = 0.86 + 0.14 * smooth(0.05, 0.34, e)
        let puff = (e - 0.13) / 0.1
        l.veil = 0.8 * loud * exp(-puff * puff)
        l.mineFloor = 0.26 + 0.5 * life; l.petFloor = edge ? 0.55 : 0; l.dieHeat = min(1, 0.8 + 0.2 * life + 0.05 * sin(t / 0.26)); l.steps = lucky ? 0.85 : 1; l.bright = 1
        if lucky {   // 地还是暗的，金在缝里走。满五颗再来一道，铺得更远
            let q = smooth(0.5, 1.7, e)
            l.lit *= full ? 0.3 : 0.16; l.dim = 0.74 + 0.12 * pale - 0.2 * q * (1 - 0.8 * pale)
            l.gold = (full ? 1.5 : 1.12) * (1 - 0.22 * q); l.goldReach = (full ? 118 : 74) * (1 - exp(-e * 2.3)) + 2
            if full, e > 0.5 { l.goldWave = 100 * (1 - exp(-(e - 0.5) * 2.1)) }
        }
        l.ring = ring(e, loud * (tier == .crit ? 0.9 : 1.05))
        if tier == .crit { l.second = ring(e - ringGap, loud * 0.75) }
        l.afterglow = (tier == .crit ? 0.16 : 0.22) * min(1, loud) * smooth(0.1, 0.5, e) * (0.25 + 0.75 * exp(-max(0, e - 0.6) * 1.1))
        // 走到它脚边，它跟着亮一下。
        let near = (e - arrive) / 0.15
        l.petLight = max(l.petLight, min(1.1, l.ring.bright) * exp(-near * near))
        let push = min(1, max(0, (e - arrive) / 0.26))
        l.petSlide = 1.7 * loud * (1 - pow(1 - push, 3)) * (1 - 0.35 * smooth(0.9, 1.5, e))
        return l
    }

    /// 退：光断在走到的地方，不退；前面差几点就空着几格。还能重掷就留一点，一明一暗。
    private static func ebbing(_ t: Double, _ plan: SRWinPlan, kind: DGRollKind) -> SRWinLight {
        let again = plan.keepsGlow, u = min(1, max(0, (t - plan.release) / max(plan.ebb, 1e-6))), b = 1 - SRWinPlan.smooth(u)
        let hold = again ? 0.42 : 0.14, breath = again ? 0.5 + 0.5 * sin((t - plan.release) / 0.42 - .pi / 2) : 0
        var l = SRWinLight()
        var warm = 0.0
        l.steps = 1
        if let gift = Self.gift(plan, kind: kind), t > gift.walks {   // 走过来，把它那点光分你
            warm = smooth(gift.warms, gift.warms + 0.5, t)
            l.steps = max(0, 1 - 1.3 * SRWinPlan.smooth((min(t, gift.warms) - gift.walks) * 2.1))
        }
        l.head = plan.lit(at: t); l.ember = smooth(0, 0.35, u); l.bright = 0.55 + 0.45 * b
        l.mineFloor = 0.10 + 0.30 * b + 0.16 * breath * (1 - b) + 0.5 * warm; l.core = 0.12 + 0.3 * b + 0.1 * breath + 0.3 * warm
        l.dieHeat = min(1, hold + (0.55 - hold) * b + 0.1 * breath + 0.5 * warm); l.rivalHeat = (0.7 + 0.3 * u) * 0.5
        l.petFloor = 0.5 + 0.45 * smooth(0.2, 1, u) + 0.25 * warm; l.petWarm = 0.55 + 0.4 * smooth(0.2, 1, u)
        l.dim = 0.62 - 0.34 * smooth(0.3, 1, u) - 0.1 * warm
        return l
    }

    // MARK: 零件

    /// 一圈光多久走到画面边、走多远；掷出 20 的第二圈晚多久。
    static let ringTime = 0.9, ringFar = 62.0, ringGap = 0.42
    static func ring(_ e: Double, _ loud: Double) -> Ring {
        guard e > 0 else { return Ring() }
        return Ring(reach: ringFar * pow(e / ringTime, 1.6), bright: min(1.3, loud) * smooth(0, 0.07, e) * (1 - smooth(ringTime * 0.72, ringTime * 1.2, e)))
    }

    /// 输的时候慢慢暗，不砸你一下：一秒最多暗 1.1。从变得太快的那一点起，按这个快慢画一条直线拦着。
    private static func softly(_ t: Double, _ plan: SRWinPlan) -> Double {
        let span = max(0.2, plan.touch * 0.8)
        var a = 0.0, b = 0.5
        for _ in 0..<24 {
            let x = (a + b) / 2, slope = (0.5 + 0.24 * SRWinPlan.smooth(x)) * 6 * x * (1 - x) / span
            if slope < 1.1 { a = x } else { b = x }
        }
        let u = SRWinPlan.smooth(a)
        return t <= a * span ? 1 : (0.5 + 0.12 * u) * u + 1.1 * (t - a * span)
    }

    /// 结尾输了：宠物几时走过来、几时把光分过来。和 SRWinPetCue 用同一个算法，测试钉着两边一样。
    static func gift(_ plan: SRWinPlan, kind: DGRollKind) -> (walks: Double, warms: Double)? {
        guard kind == .end, !plan.tier.passed, !plan.keepsGlow, !plan.reduced else { return nil }
        let z = min(1, (plan.duration - plan.release) / 2.05)
        return (plan.release + 1.29 * z, plan.release + 1.72 * z)
    }

    /// 留着看的时间被前面挤短了，光也走快一点，走完才算赢。平时就是网页的 0.62 秒。
    static func spread(_ plan: SRWinPlan) -> Double { min(fullSpread, plan.tail * 0.75) }

    static func loudness(_ plan: SRWinPlan, kind: DGRollKind, full: Bool) -> Double {
        let base = switch kind { case .first: 0.72; case .mid: 0.9; case .end: 1.12 }
        let grow = switch plan.tier { case .edge: 1.12; case .win: 0.92; case .big: 0.86; case .crit: 1.3; case .lucky: 1.1; case .near, .far: 1.0 }
        return base * grow * (full && plan.tier == .lucky ? 1.18 : 1)
    }

    static func zoom(_ t: Double, _ plan: SRWinPlan, full: Bool) -> Double {
        guard !plan.reduced, t < plan.release + plan.stop else { return 1 }
        switch plan.tier {
        case .crit: return plan.tier.zoom * (t > plan.touch ? 1.03 : 1)
        case .lucky: return plan.tier.zoom * (full && t >= plan.touch + plan.lose ? 1.05 : 1)
        default: return plan.tier.zoom
        }
    }

    /// 收场：暗的亮的一起收掉。k 从 1 走到 0。
    func faded(_ k: Double) -> SRWinLight {
        var l = self
        l.dim *= k; l.mineFloor *= k; l.petFloor *= k; l.lit *= k; l.core *= k; l.veil *= k; l.gold *= k; l.steps *= k; l.ring.bright *= k; l.second.bright *= k; l.afterglow *= k
        l.petLight *= k; l.petWarm *= k; l.zoom = 1
        return l
    }

    private static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { SRWinPlan.smooth((x - a) / (b - a)) }
}

/// 光的颜色。a 是亮处，f 是本色；平常是绿的，幸运才是金。
struct SRWinInk: Equatable, Sendable {
    var bright: SRGroundRGB, base: SRGroundRGB
    static let gold = SRWinInk(bright: SRGroundRGB(hex: "#ffe3a0"), base: SRGroundRGB(hex: "#ffb21c"))
    /// 宠物那颗的光、差的那几格。
    static let rival = SRGroundRGB(hex: "#ffdf9a"), missing = SRGroundRGB(hex: "#ff4a32")

    static func make(_ look: DGLook) -> SRWinInk {
        switch look {
        case .stardust: SRWinInk(bright: SRGroundRGB(hex: "#f1fff6"), base: SRGroundRGB(hex: "#6df0a8"))
        case .paper: SRWinInk(bright: SRGroundRGB(hex: "#fff2c4"), base: SRGroundRGB(hex: "#59b873"))
        case .survival: SRWinInk(bright: SRGroundRGB(hex: "#ffe9b4"), base: SRGroundRGB(hex: "#ffc766"))
        case .cyber: SRWinInk(bright: SRGroundRGB(hex: "#d9ffe6"), base: SRGroundRGB(hex: "#27e08a"))
        }
    }

    /// 赢了漫开的那一圈，照小程序 run-win/engine/skin.js 的 r。掷出 20、落在幸运面是金的，用 gold.base。
    static func ring(_ look: DGLook) -> SRGroundRGB {
        switch look { case .stardust: SRGroundRGB(hex: "#a9f5cb"); case .paper: SRGroundRGB(hex: "#ffd27a"); case .survival: SRGroundRGB(hex: "#ff9a4a"); case .cyber: SRGroundRGB(hex: "#27e08a") }
    }

    /// 网页的地面亮色。
    static func ground(_ tone: SRGroundTone) -> SRGroundRGB {
        let low = SRGroundRGB(hex: tone.ground)
        return tone.isLight ? low.mixed(.white, 0.5) : low.mixed(SRGroundRGB(hex: tone.ink), 0.34)
    }
    /// 铺了场景图的，看图上那块地真的有多亮。
    static func light(_ floor: SRGroundRGB) -> Double { (0.3 * floor.r + 0.59 * floor.g + 0.11 * floor.b) / 255 }
    static func pale(floor: SRGroundRGB) -> Double { SRWinPlan.smooth((light(floor) - 0.3) / 0.45) }
    /// 地本来有多白：越白，加上去的光越要收着，不然一片惨白。
    static func pale(_ tone: SRGroundTone) -> Double {
        let up = ground(tone)
        return pale(floor: up)
    }
}

/// 镜头凑近是一根弹簧：放开那一下往后弹，再震一下。
struct SRWinLens: Equatable, Sendable {
    private(set) var zoom = 1.0, kick = 0.0
    private var speed = 0.0

    /// 从 a 秒走到 b 秒。固定小步，和帧率无关；预览停在某一刻时从头走一遍也一样。
    mutating func step(from a: Double, to b: Double, plan: SRWinPlan, kind: DGRollKind, full: Bool) {
        guard !plan.reduced, b > a else { return }
        let go = plan.release + plan.stop, loud = SRWinLight.loudness(plan, kind: kind, full: full)
        let second: (at: Double, kick: Double)? = plan.tier == .crit ? (go + 0.62, -0.014) : plan.tier == .lucky && full ? (go + 0.5, -0.012) : nil
        var t = a
        while t < b - 1e-9 {
            let next = min(b, t + 1 / 240.0)
            if plan.tier.passed, t < go, next >= go { speed = -2.4 * loud; kick = -0.02 * loud }
            if let second, t < second.at, next >= second.at { kick = second.kick }
            relax(next - t, toward: SRWinLight.zoom(next, plan, full: full))
            t = next
        }
    }
    mutating func relax(_ dt: Double, toward target: Double) {
        speed += ((target - zoom) * 95 - speed * (target > 1.001 ? 15 : 10)) * dt
        zoom += speed * dt; kick *= exp(-dt * 11)
    }
    var isResting: Bool { abs(zoom - 1) < 0.0005 && abs(speed) < 0.005 && abs(kick) < 0.0005 }
    mutating func reset() { self = SRWinLens() }
}

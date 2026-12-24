import Foundation

/// 分点那一屏的节奏，秒。照小程序 run-points 的 flow.js 和 dust.js。
enum SRDuelDealTime {
    /// 骰子亮一下就碎；能拖以后再等多久按钮才出来。
    static let crack = 0.13, soon = 0.32
    /// 碎开以后第几秒第一颗蹦出来、隔多久下一颗、弹多久、它的点数多久数完。
    static let first = 0.27, next = 0.12, pop = 0.2, tally = 0.12
    /// 条第几秒开始长、长多久、每格长多久；光飞多久。
    static let bar = 0.54, grow = 0.22, cell = 0.12, fly = 0.24
    /// 拨过以后滑过去、胀一下、出发时飘走，各多久。
    static let slide = 0.16, beat = 0.22, away = 0.26
    /// 两根把手一起晃多久、隔多久没人碰再晃、最多晃几次。
    static let sway = 0.56, idle = 4.0, shows = 2
    /// 宠物张手拍一下、接着看着你说话、那句话留多久。
    static let clap = 0.93, chat = 1.3, said = 2.8
}

/// 按钮上的两种字；进来不管输赢，宠物说的那一句，照小程序 core/pet-words.js 的 deal，只抄不改。
enum SRDuelDealWords {
    static let go = "出发", retry = "再试一次"
    static func line(_ pet: DGPet) -> String {
        switch pet {
        case .peng: "挑你的开局点数吧！"
        case .douya: "挑你的开局点数吧，我帮你看着！"
        case .gudu: "挑你的开局点数吧，我给你打灯！"
        case .mashu: "挑你的开局点数吧，随你分！"
        case .mian: "挑你的开局点数吧，慢慢挑！"
        }
    }
}

/// 上面三列、下面一根条怎么摆。条填满整行，一点一格，两根把手站在交界，各占 gap；三列各站在自己那一段正中，挨得太近就互相让。
struct SRDuelBar: Equatable, Sendable {
    /// 把手那一条多高，里面的条多粗，两格中间的细缝；数字那一排的上沿比把手那一条高多少，图形的正中在那一排里多低。
    static let gap = 32.0, height = 76.0, thick = 30.0, seam = 2.0, rise = 94.0, middle = 26.0
    /// 条和把手的一格材质几点；把手几格宽、几格高、圆角几格。
    static let grid = 1.9, knobWide = 13.6, knobTall = 29.0, knobRadius = 5.0
    /// 这一屏镜头往前推多少。
    static let push = 1.2
    /// 把手那一条的上沿到「出发」的下沿。
    static let under = 162.0
    var points: Int, width: Double

    init(points: Int, available: Double) { self.points = points; width = max(120, min(342, available)) }

    /// 一格多宽，连细缝。
    var unit: Double { (width - 2 * Self.gap) / Double(max(1, points)) }
    /// 屏幕不到 350 宽。
    var isSlim: Bool { width < 302 }
    /// 图形、数字多大，中间隔多远。
    var icon: Double { isSlim ? 34 : 40 }
    var figure: Double { isSlim ? 44 : 52 }
    var space: Double { isSlim ? 7 : 10 }

    /// 第几点那一格的正中间。
    func center(_ i: Int, _ stats: DGStats) -> Double {
        (Double(i) + 0.5) * unit + (i >= stats.hp ? Self.gap : 0) + (i >= stats.hp + stats.stamina ? Self.gap : 0)
    }
    func handles(_ stats: DGStats) -> (first: Double, second: Double) {
        (first: Double(stats.hp) * unit + Self.gap / 2, second: Double(stats.hp + stats.stamina) * unit + Self.gap * 1.5)
    }
    /// 把手中心在 x 处：它左边一共几点。
    func value(at x: Double, handle: Int) -> Int { Int(((x - Self.gap * (Double(handle) + 0.5)) / unit).rounded()) }
    func nearest(to x: Double, stats: DGStats) -> Int {
        let h = handles(stats)
        return abs(x - h.first) <= abs(x - h.second) ? 0 : 1
    }
    /// 第几个把手往那边还动不动得了。
    func canMove(_ handle: Int, by step: Int, _ stats: DGStats) -> Bool {
        SRDeal.move(handle: handle, to: (handle == 0 ? stats.hp : stats.hp + stats.stamina) + step, stats: stats, points: points) != stats
    }
    /// 二十点只有一种分法，两根都动不了。
    func isStuck(_ stats: DGStats) -> Bool { ![0, 1].contains { j in canMove(j, by: -1, stats) || canMove(j, by: 1, stats) } }

    /// 数字从那一列的左边多远开始。
    var figureAt: Double { icon + space }
    /// 三列：正中间在哪、多宽（图形、空、数字）。
    func columns(_ stats: DGStats) -> [(center: Double, width: Double)] {
        let a = Double(stats.hp) * unit, b = Self.gap + Double(stats.hp + stats.stamina) * unit
        let q = DGStat.allCases.map { stat in icon + space + figure * (stats[stat] > 9 ? 1.24 : 0.66) }
        let near = (q[0] + q[1]) / 2 + 14, far = (q[1] + q[2]) / 2 + 14
        var c = [a / 2, (a + Self.gap + b) / 2, (b + Self.gap + width) / 2]
        c[0] = max(c[0], q[0] / 2)
        c[1] = max(c[1], c[0] + near)
        c[2] = max(c[2], c[1] + far)
        c[2] = min(c[2], width - q[2] / 2)
        c[1] = min(c[1], c[2] - far)
        c[0] = min(c[0], c[1] - near)
        return [(center: c[0], width: q[0]), (center: c[1], width: q[1]), (center: c[2], width: q[2])]
    }

    /// 能拖以后过了 t 秒，两根把手往同一边偏多少。点数不变。
    static func sway(_ t: Double) -> Double {
        let round = SRDuelDealTime.sway + SRDuelDealTime.idle
        guard t > 0, t < round * Double(SRDuelDealTime.shows) else { return 0 }
        let p = t.truncatingRemainder(dividingBy: round) / SRDuelDealTime.sway
        return p < 1 ? 6 * sin(p * .pi * 2) * sin(p * .pi) : 0
    }

    /// 宠物站正中；矮屏往后让，脚不踩到那排数字。foot 是按钮离屏幕底多高。
    static func stand(home: DGGround, camera: DGCamera, foot: Double) -> DGGround {
        var spot = DGGround(distance: home.distance - 0.4, x: 0), level = camera
        level.push = push
        level.pan = 0
        let top = camera.height - foot - under - rise - 6
        while level.project(spot).y > top, spot.distance < 200 { spot.distance += 0.5 }
        return spot
    }
}

/// 从 from 滑到 to，start 那一刻开始。一次到位，不冲过头。
struct SRDuelGlide: Equatable, Sendable {
    var from: Double, to: Double, start: Double = -9
    func at(_ age: Double) -> Double { from + (to - from) * SRDuelLead.curve((age - start) / SRDuelDealTime.slide, 0.3, 0.7, 0.2, 1) }
    func isMoving(_ age: Double) -> Bool { age - start < SRDuelDealTime.slide }
    mutating func go(to next: Double, age: Double, isStill: Bool) {
        guard to != next else { return }
        from = isStill ? next : at(age)
        to = next
        start = age
    }
}

/// 骰子碎成的光，飞进心、闪电、星三颗图形；下面一根分三段的实心条，一点一格。光飞到就没了，落定以后只有图形和条。
/// 落定一次到位：不来回摆，停了以后位置不变，只有三颗图形自己轻轻地动。横着的位置都从那一条的左边量起。
struct SRDuelGrains: Sendable {
    /// 一粒光，屏幕坐标。
    struct Grain: Sendable {
        var head: Int, stat: DGStat, x: Double, y: Double, vx: Double, vy: Double, size: Double, end: Double
        var from: (x: Double, y: Double)?
    }
    /// 一颗图形：站在哪、第几秒蹦出来、数到几；拨过以后胀（1）还是缩（-1），从什么时候开始。
    struct Head: Sendable {
        var stat: DGStat, place: SRDuelGlide, at: Double, counted = 0, isOn = false, beat = 0.0, beatAt = -9.0
    }
    /// 条里的一格。过线当场换色，不调中间色。
    struct Cell: Sendable { var stat: DGStat, place: SRDuelGlide, at: Double }

    static let sparks = 48

    let bar: SRDuelBar, look: DGLook, isLight: Bool
    private(set) var stats: DGStats
    /// 那一条的左上角在屏幕哪里。
    var origin = (x: 0.0, y: 0.0)
    /// 减弱动态：什么都不动。
    var isStill = false
    private(set) var grains: [Grain] = [], heads: [Head] = [], cells: [Cell] = [], knobs: [SRDuelGlide] = []
    /// 正拎着哪个把手、它现在在哪儿。
    private(set) var held: Int?, heldX = 0.0
    private(set) var isBroken = false
    /// 全停稳了，能拨了。
    private(set) var isLive = false
    /// 交上了，散掉多少。
    private(set) var gone = 0.0, isLeaving = false
    /// 交出去了在等；上一次没交成。
    private(set) var isSent = false, hasFailed = false
    /// 碎开以后几秒；现在这一段过了几秒（停稳那一刻重新数）。
    private(set) var time = -1.0, age = 0.0
    /// 从这一屏打开算起，真的过了几秒：快进也不快。
    private(set) var opened = 0.0
    private var touched = false, squeezed: DGStat?, squeezedAt = -9.0, stuck = 0, random: DGRandom

    init(bar: SRDuelBar, stats: DGStats, look: DGLook, isLight: Bool, seed: UInt64) {
        self.bar = bar
        self.stats = stats
        self.look = look
        self.isLight = isLight
        random = DGRandom(seed: seed)
        let h = bar.handles(stats)
        knobs = [SRDuelGlide(from: h.first, to: h.first), SRDuelGlide(from: h.second, to: h.second)]
        for (j, stat) in DGStat.allCases.enumerated() {
            let x = Self.spot(j, stats, bar)
            heads.append(Head(stat: stat, place: SRDuelGlide(from: x, to: x), at: SRDuelDealTime.first + SRDuelDealTime.next * Double(j)))
        }
        for i in 0..<bar.points {
            let x = bar.center(i, stats)
            cells.append(Cell(stat: Self.kind(i, stats), place: SRDuelGlide(from: x, to: x), at: SRDuelDealTime.bar + SRDuelDealTime.grow * Double(i) / Double(bar.points)))
        }
    }

    /// 第几点归哪一样。
    static func kind(_ i: Int, _ stats: DGStats) -> DGStat { i < stats.hp ? .hp : i < stats.hp + stats.stamina ? .stamina : .luck }
    /// 第几颗图形的正中间。
    private static func spot(_ j: Int, _ stats: DGStats, _ bar: SRDuelBar) -> Double {
        let c = bar.columns(stats)[j]
        return c.center - c.width / 2 + bar.icon / 2
    }
    private mutating func roll() -> Double { Double.random(in: 0..<1, using: &random) }
    private static func hump(_ u: Double) -> Double { u <= 0 || u >= 1 ? 0 : pow(sin(.pi * u), 2) }
    private static func out(_ u: Double) -> Double { 1 - pow(1 - min(1, max(0, u)), 3) }

    // MARK: 现在怎样

    /// 光还在飞：点一下可以赶路。
    var isPouring: Bool { isBroken && !isLive }
    /// 有东西在走，画面不能省着跑。只剩三颗自己轻轻动时不算。
    var isBusy: Bool { isBroken && (isMoving || held != nil || sway != 0) }
    private var isMoving: Bool {
        if isStill { return false }
        if !isLive || isLeaving && gone < 1 || age < 0.25 || age - squeezedAt < SRDuelDealTime.beat { return true }
        return heads.contains { h in h.place.isMoving(age) || age - h.beatAt < SRDuelDealTime.beat } || cells.contains { c in c.place.isMoving(age) } || knobs.contains { k in k.isMoving(age) }
    }
    /// 三个数各数到几。
    var counted: DGStats { DGStats(hp: heads[0].counted, stamina: heads[1].counted, luck: heads[2].counted) }
    /// 没人碰过：两根把手一起往一边偏多少。二十点动不了，不晃。
    var sway: Double { isLive && !touched && !isStill && !bar.isStuck(stats) ? SRDuelBar.sway(age) : 0 }
    /// 把手的中心。示范的那一下不算在里面。
    func handleX(_ j: Int) -> Double { held == j ? heldX : knobs[j].at(age) }
    /// 出发时往上飘多高。
    var lift: Double { -34 * gone * gone }

    /// 一颗图形：在哪、多大、转多少、亮起来多少、多不透明。
    func figure(_ j: Int) -> (x: Double, scale: Double, radians: Double, flash: Double, opacity: Double) {
        let h = heads[j], x = h.place.at(age), full = stats[h.stat] > 0
        let shown = !isLive && !h.isOn ? 0 : (1 - gone) * (full ? 1 : 0.45)
        guard !isStill else { return (x: x, scale: 1, radians: 0, flash: 0, opacity: shown) }
        // 停稳以后自己轻轻动：心原地跳，闪电亮一下，星转一点再回来。一点都没有的不动。
        let every = h.stat == .hp ? 1.1 : h.stat == .stamina ? 2.7 : 3.4, last = h.stat == .hp ? 0.34 : h.stat == .stamina ? 0.3 : 2.2
        let w = isLive && !isLeaving && full ? Self.hump((age + every - 0.3).truncatingRemainder(dividingBy: every) / last) : 0
        let grown = time > 90 ? 1 : Self.out((time - h.at) / SRDuelDealTime.pop)
        let size = grown * (1 + h.beat * 0.15 * Self.hump((age - h.beatAt) / SRDuelDealTime.beat))
        let burst = Self.hump((time - h.at) / 0.4) * 0.8
        return (x: x, scale: h.stat == .hp ? size * (1 + w * 0.07) : size, radians: h.stat == .luck ? w * 0.24 : 0,
                flash: max(burst, h.stat == .stamina ? w * 0.5 : 0), opacity: shown)
    }
    /// 条里的一格：左边在哪、多宽、压到几成高、多不透明。
    func block(_ i: Int) -> (left: Double, width: Double, tall: Double, opacity: Double) {
        let c = cells[i], wide = bar.unit - SRDuelBar.seam, grown = isStill || time > 90 ? 1 : Self.out((time - c.at) / SRDuelDealTime.cell)
        let tall = c.stat == squeezed && !isStill ? 1 - 0.14 * Self.hump((age - squeezedAt) / SRDuelDealTime.beat) : 1
        return (left: c.place.at(age) - wide / 2, width: wide * grown, tall: tall, opacity: grown > 0 ? 1 - gone : 0)
    }

    // MARK: 往下走

    /// 不碎，直接摆好。
    mutating func settle() {
        isBroken = true
        isLive = true
        time = 99
        age = 0
        grains = []
        for j in heads.indices {
            heads[j].isOn = true
            heads[j].counted = stats[heads[j].stat]
        }
    }

    /// 骰子在这儿碎开。一点都没有的那颗没有光飞过去。
    mutating func burst(x: Double, y: Double, radius: Double) {
        isBroken = true
        time = 0
        grains = []
        for j in heads.indices where stats[heads[j].stat] > 0 {
            for _ in 0..<Self.sparks {
                let a = roll() * 2 * .pi, r = roll().squareRoot() * radius * 0.9, speed = 90 + 330 * roll()
                let size = 1 + roll() * 1.6, end = heads[j].at + (roll() - 0.6) * 0.1
                grains.append(Grain(head: j, stat: heads[j].stat, x: x + cos(a) * r, y: y + sin(a) * r, vx: cos(a) * speed, vy: sin(a) * speed * 0.8 - 130, size: size, end: end, from: nil))
            }
        }
    }

    /// 真的过了几秒；交出来这一下是不是正好到 mark。
    mutating func pass(_ dt: Double, mark: Double) -> Bool {
        let before = opened
        opened += dt
        return before < mark && opened >= mark
    }

    /// 往下走 dt 秒，交出来这一下蹦出来几颗。
    mutating func step(_ dt: Double) -> Int {
        guard isBroken else { return 0 }
        age += dt
        time += dt
        flyOn(dt)
        var popped = 0
        if !isLive { popped = pourOn() }
        if isLeaving { gone = min(1, gone + dt / SRDuelDealTime.away) }
        return popped
    }

    private mutating func flyOn(_ dt: Double) {
        guard !grains.isEmpty else { return }
        let now = time, slow = exp(-dt * 4.4), y = origin.y - SRDuelBar.rise + SRDuelBar.middle
        grains.removeAll { g in now >= g.end }
        for k in grains.indices {
            let u = (now - grains[k].end + SRDuelDealTime.fly) / SRDuelDealTime.fly
            if u < 0 {
                grains[k].vx *= slow
                grains[k].vy = grains[k].vy * slow + 60 * dt
                grains[k].x += grains[k].vx * dt
                grains[k].y += grains[k].vy * dt
                continue
            }
            let from = grains[k].from ?? (x: grains[k].x, y: grains[k].y), x = origin.x + heads[grains[k].head].place.at(age)
            grains[k].from = from
            grains[k].x = from.x + (x - from.x) * (u * (2 - u) * 0.55 + u * u * 0.45)
            grains[k].y = from.y + (y - from.y) * u * u
        }
    }

    /// 一颗接一颗蹦出来，数跟着数上去；全停稳了就能拨。
    private mutating func pourOn() -> Int {
        var popped = 0, isDone = time >= SRDuelDealTime.bar + SRDuelDealTime.grow + SRDuelDealTime.cell && grains.isEmpty
        for j in heads.indices {
            let want = stats[heads[j].stat], at = heads[j].at
            if time >= at, !heads[j].isOn {
                heads[j].isOn = true
                popped += 1
            }
            while heads[j].isOn, heads[j].counted < want, time >= at + SRDuelDealTime.tally * Double(heads[j].counted + 1) / Double(want) { heads[j].counted += 1 }
            if time < at + SRDuelDealTime.pop || heads[j].counted < want { isDone = false }
        }
        if isDone {
            isLive = true
            age = 0
        }
        return popped
    }

    // MARK: 拨

    /// 分的数变了：换了样的格换色，图形跟着自己那段走，涨的胀一下、少的缩一下。
    mutating func deal(_ next: DGStats) {
        guard next != stats else { return }
        let old = stats
        stats = next
        for i in cells.indices {
            cells[i].stat = Self.kind(i, next)
            cells[i].place.go(to: bar.center(i, next), age: age, isStill: isStill)
        }
        for j in heads.indices {
            let stat = heads[j].stat
            heads[j].place.go(to: Self.spot(j, next, bar), age: age, isStill: isStill)
            if isLive, next[stat] != old[stat] {
                heads[j].beat = next[stat] > old[stat] ? 1 : -1
                heads[j].beatAt = age
                heads[j].counted = next[stat]
            }
        }
        let h = bar.handles(next)
        knobs[0].go(to: h.first, age: age, isStill: isStill)
        knobs[1].go(to: h.second, age: age, isStill: isStill)
    }

    /// 手拿着第 j 个，手指要它去 x：最多偏开大半格；到头了只让出一点点，那一段压一下。先 deal 再叫这个。
    mutating func hold(_ j: Int, at x: Double) {
        if held != j { stuck = 0 }
        touched = true
        held = j
        let h = bar.handles(stats), k = j == 0 ? h.first : h.second, way = x > k ? 1 : x < k ? -1 : 0
        let isWall = way != 0 && !bar.canMove(j, by: way, stats), most = isWall ? 4 : bar.unit * 0.62
        heldX = max(k - most, min(k + most, x))
        let now = isWall && abs(x - k) > max(6, bar.unit * 0.5) ? way : 0
        if now != 0, now != stuck {
            squeezed = DGStat.allCases[j + (way < 0 ? 1 : 0)]
            squeezedAt = age
        }
        stuck = now
    }
    /// 松手：滑到格上。
    mutating func letGo() {
        guard let j = held else { return }
        let from = heldX, to = knobs[j].to
        held = nil
        stuck = 0
        knobs[j] = SRDuelGlide(from: isStill ? to : from, to: to, start: isStill || from == to ? -9 : age)
    }
    /// 键盘、读屏拨的：示范也停。
    mutating func touch() { touched = true }

    // MARK: 出发

    /// 交出去了：东西都留在原处等。
    mutating func send() {
        touched = true
        isSent = true
    }
    /// 没交成：拨好的还在，能再点。
    mutating func fail() {
        isSent = false
        hasFailed = true
    }
    /// 交上了：往上飘着淡掉。
    mutating func leave() {
        isLeaving = true
        isSent = false
        grains = []
        if isStill { gone = 1 }
    }
}

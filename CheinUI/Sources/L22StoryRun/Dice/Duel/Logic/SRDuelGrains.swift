import Foundation

/// 点数排成一条：一点是一个小图形，心、闪电、星各占一段，两段之间空着放把手。
struct SRDuelBar: Equatable, Sendable {
    static let gap = 42.0, height = 76.0
    var points: Int, width: Double

    init(points: Int, available: Double) { self.points = points; width = max(120, min(342, available)) }

    var unit: Double { max(1, min((width - 2 * Self.gap) / Double(max(1, points)), 34)) }
    var left: Double { (width - Double(points) * unit - 2 * Self.gap) / 2 }
    /// 一个小图形多大；点多了排不开，就一上一下错开。
    var figure: Double { min(30, unit * 1.56) }
    var isStaggered: Bool { unit < 26 }
    /// 一个小图形由几粒光拼成、每粒多大。
    var grains: Int { figure < 18 ? 26 : points > 14 ? 40 : 46 }
    func grain(isLight: Bool) -> Double { min(isLight ? 2.2 : 3.1, figure * 0.13) }

    func handles(_ stats: DGStats) -> (first: Double, second: Double) {
        (left + Double(stats.hp) * unit + Self.gap / 2, left + Self.gap * 1.5 + Double(stats.hp + stats.stamina) * unit)
    }
    /// 把手中心在 x 处：它左边一共几点。
    func value(at x: Double, handle: Int) -> Int { Int(((x - left - Self.gap * (Double(handle) + 0.5)) / unit).rounded()) }
    func nearest(to x: Double, stats: DGStats) -> Int { let h = handles(stats); return x < (h.first + h.second) / 2 ? 0 : 1 }

    /// 三个数字各站在自己那一段的正上方；挨得太近就互相让一让。
    func tags(_ stats: DGStats) -> [Double] {
        let a = left + Double(stats.hp) * unit, b = left + Self.gap + Double(stats.hp + stats.stamina) * unit, apart = min(92, width / 3)
        var c = [(left + a) / 2, (a + Self.gap + b) / 2, (b + Self.gap + width - left) / 2]
        c[0] = SRDuelLayout.clamp(c[0], 34, width - 34 - 2 * apart)
        c[2] = SRDuelLayout.clamp(c[2], 34 + 2 * apart, width - 34)
        c[1] = SRDuelLayout.clamp(c[1], c[0] + apart, c[2] - apart)
        if c[1] - c[0] < apart { c[0] = c[1] - apart }
        return c
    }

    /// 第几点那个小图形的正中间。
    func center(_ i: Int, _ stats: DGStats) -> (x: Double, y: Double) {
        let x = left + (Double(i) + 0.5) * unit + (i >= stats.hp ? Self.gap : 0) + (i >= stats.hp + stats.stamina ? Self.gap : 0)
        return (x, Self.height / 2 + (isStaggered ? (i % 2 == 0 ? -1 : 1) * min(13, figure * 0.42) : 0))
    }
    static func stat(_ i: Int, _ stats: DGStats) -> DGStat { i < stats.hp ? .hp : i < stats.hp + stats.stamina ? .stamina : .luck }

    /// 没人动它，把手自己左右挪一下给你看：t 是能拨以后过了几秒。
    static func sway(_ t: Double) -> Double {
        guard t >= 0.5 else { return 0 }
        let p = (t - 0.5).truncatingRemainder(dividingBy: 4.2)
        return p < 1.3 ? sin(p / 1.3 * .pi * 2) * 9 * sin(p / 1.3 * .pi) : 0
    }
}

/// 一个小图形里撒一把点：彼此离得尽量远，三分之二落在边上，点少也认得出是心、是闪电、是星。
enum SRDuelGlyph {
    /// inside：48 格见方里，这一格在不在图形里。交出来的点以图形中心为零，长的那一边是一。
    static func points(_ count: Int, inside: (Int, Int) -> Bool) -> [(x: Double, y: Double)] {
        let n = 48
        var all: [(Int, Int)] = [], set = Set<Int>()
        for i in 0..<(n * n) where inside(i % n, i / n) { all.append((i % n, i / n)); set.insert(i) }
        guard let first = all.first else { return Array(repeating: (0, 0), count: count) }
        let rim = all.filter { p in [(1, 0), (-1, 0), (0, 1), (0, -1)].contains { !set.contains(p.0 + $0.0 + (p.1 + $0.1) * n) } }
        var seed = 7, out: [(Int, Int)] = []
        func random() -> Double { seed = seed * 16807 % 2147483647; return Double(seed) / 2147483647 }
        while out.count < count {
            let from = Double(out.count) < Double(count) * 0.66 ? rim : all
            var best = first, far = -1
            for _ in 0..<40 {
                let p = from[min(from.count - 1, Int(random() * Double(from.count)))]
                let near = out.map { point -> Int in
                    let dx = point.0 - p.0, dy = point.1 - p.1
                    return dx * dx + dy * dy
                }.min() ?? Int.max
                if near > far { far = near; best = p }
            }
            out.append(best)
        }
        let xs = all.map(\.0), ys = all.map(\.1), a = Double(xs.min()!), b = Double(xs.max()!), e = Double(ys.min()!), f = Double(ys.max()!), size = max(1, b - a, f - e)
        return out.map { ((Double($0.0) - (a + b) / 2) / size, (Double($0.1) - (e + f) / 2) / size) }
    }
}

/// 骰子碎成的光点。先炸开，再一点一点落成一条；手拨到哪儿，那儿的光点就散开，流过去，重新拼成另一样。
struct SRDuelGrains: Sendable {
    enum State: Sendable { case waiting, flying, resting }
    struct Grain: Sendable {
        var point: Int, index: Int, stat: DGStat
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, state = State.waiting
        /// 大小、闪到哪儿、弹簧多硬、晚多久才被拉回去、什么时候往下落、落多久。
        var size: Double, phase: Double, pull: Double, lag = 0.0, leaves = 0.0, fall = 0.0
        var from: (x: Double, y: Double)?
    }

    let bar: SRDuelBar, isLight: Bool
    private(set) var grains: [Grain] = []
    private(set) var stats: DGStats
    /// 那一条的左上角在屏幕哪里。
    var origin = (x: 0.0, y: 0.0)
    /// 正拎着哪个把手、它现在在哪儿；没拎的跟着数字走。
    private(set) var held: Int?, heldX = 0.0
    private(set) var sway = 0.0
    /// 第几点已经拼好、三个数各数到几。
    private(set) var isFormed: [Bool], counted = DGStats(hp: 0, stamina: 0, luck: 0)
    /// 亮底上那圈墨洇出来多少。
    private(set) var ink: [Double]
    /// 全落定了，能拨了。
    private(set) var isLive = false
    /// 按了「出发」，散掉多少。
    private(set) var gone = 0.0
    private(set) var isLeaving = false, isBroken = false
    private var arrived: [Int], time = 0.0, live = 0.0, touched = false, stirred = 0.0, random: DGRandom
    private let shapes: [DGStat: [(x: Double, y: Double)]]

    init(bar: SRDuelBar, stats: DGStats, isLight: Bool, shapes: [DGStat: [(x: Double, y: Double)]], seed: UInt64) {
        self.bar = bar; self.stats = stats; self.isLight = isLight; self.shapes = shapes
        random = DGRandom(seed: seed)
        isFormed = Array(repeating: false, count: bar.points); ink = Array(repeating: 0, count: bar.points); arrived = Array(repeating: 0, count: bar.points)
        for i in 0..<bar.points { for j in 0..<bar.grains {
            grains.append(Grain(point: i, index: j, stat: SRDuelBar.stat(i, stats), size: 0.75 + roll() * 0.5, phase: roll() * 2 * .pi, pull: 170 + roll() * 120))
        } }
    }

    private mutating func roll() -> Double { Double.random(in: 0..<1, using: &random) }

    /// 光点还在动，画面不能省着跑。
    var isBusy: Bool { isBroken && !isLive || held != nil || sway != 0 || isLeaving && gone < 1 || time < stirred }
    /// 光点正往下落：点一下可以赶路。
    var isPouring: Bool { isBroken && !isLive }

    /// 减弱动态：一出来就摆好了。
    mutating func settle() {
        isBroken = true; isLive = true; counted = stats; touched = true
        isFormed = isFormed.map { _ in true }; ink = ink.map { _ in 1 }
        for k in grains.indices { grains[k].state = .resting }
        place()
    }

    /// 骰子在这儿碎开。
    mutating func burst(x: Double, y: Double, radius: Double) {
        isBroken = true; time = 0
        for k in grains.indices {
            let a = roll() * 2 * .pi, far = roll().squareRoot() * radius * 0.9, way = (a / (2 * .pi) * 10).rounded() / 10 * 2 * .pi, speed = 90 + 330 * roll()
            grains[k].x = x + cos(a) * far; grains[k].y = y + sin(a) * far
            grains[k].vx = cos(way * 0.2 + a * 0.8) * speed; grains[k].vy = sin(way * 0.2 + a * 0.8) * speed * 0.8 - 130
            grains[k].leaves = 0.20 + 0.56 * pow(Double(grains[k].point) / Double(bar.points), 0.85) + roll() * 0.12
            grains[k].fall = 0.34 + roll() * 0.12
            grains[k].state = .flying; grains[k].from = nil
        }
    }

    /// 往下走 dt 秒，交出来这一下拼好了几点。
    mutating func step(_ dt: Double) -> Int {
        guard isBroken else { return 0 }
        time += dt
        var formed = 0
        let enough = Int((Double(bar.grains) * 0.7).rounded(.up))
        for k in grains.indices {
            switch grains[k].state {
            case .waiting: break
            case .flying:
                if time < grains[k].leaves {
                    grains[k].vx *= exp(-dt * 4.4); grains[k].vy = grains[k].vy * exp(-dt * 4.4) + 60 * dt
                    grains[k].x += grains[k].vx * dt; grains[k].y += grains[k].vy * dt
                    continue
                }
                let from = grains[k].from ?? (x: grains[k].x, y: grains[k].y), to = home(grains[k])
                grains[k].from = from
                let m = min(1, (time - grains[k].leaves) / grains[k].fall), e = m * (2 - m) * 0.55 + m * m * 0.45
                grains[k].x = from.x + (to.x - from.x) * e; grains[k].y = from.y + (to.y - from.y) * m * m
                guard m >= 1 else { continue }
                grains[k].state = .resting; grains[k].vx = 0; grains[k].vy = 0
                let i = grains[k].point
                arrived[i] += 1
                if arrived[i] == enough { isFormed[i] = true; formed += 1; switch grains[k].stat { case .hp: counted.hp += 1; case .stamina: counted.stamina += 1; case .luck: counted.luck += 1 } }
            case .resting:
                if grains[k].lag > 0 {
                    grains[k].lag -= dt
                    grains[k].x += grains[k].vx * dt * 0.5; grains[k].y += grains[k].vy * dt * 0.5
                    continue
                }
                let to = home(grains[k]), w = grains[k].pull, c = 2 * w.squareRoot() * 0.72
                grains[k].vx += ((to.x - grains[k].x) * w - grains[k].vx * c) * dt; grains[k].vy += ((to.y - grains[k].y) * w - grains[k].vy * c) * dt
                grains[k].x += grains[k].vx * dt; grains[k].y += grains[k].vy * dt
            }
        }
        for i in ink.indices where isFormed[i] { ink[i] = min(1, ink[i] + dt * 5.4) }
        if !isLive, isFormed.allSatisfy({ $0 }) { isLive = true; live = time; stirred = time + 0.6 }
        sway = isLive && !touched ? SRDuelBar.sway(time - live) : 0
        if isLeaving { gone = min(1, gone + dt / 0.26) }
        return formed
    }

    /// 这一粒该待在哪儿：把手过来就往两边让。
    func home(_ g: Grain) -> (x: Double, y: Double) {
        let c = bar.center(g.point, stats), list = shapes[g.stat] ?? [], q = list.isEmpty ? (x: 0.0, y: 0.0) : list[g.index % list.count]
        var x = c.x + q.x * bar.figure
        for j in 0..<2 { let d = x - handleX(j); if abs(d) < 17 { x += (d < 0 ? -1 : 1) * (17 - abs(d)) * 0.8 } }
        return (origin.x + x, origin.y + c.y + q.y * bar.figure)
    }
    /// 亮底上垫在光点底下的那个实心小图形在哪儿。
    func seat(_ i: Int) -> (x: Double, y: Double) {
        var c = bar.center(i, stats)
        let room = bar.figure * 0.5 + 9
        if held != nil { let d = c.x - heldX; if abs(d) < room { c.x += (d < 0 ? -1 : 1) * (room - abs(d)) } }
        return (origin.x + c.x, origin.y + c.y)
    }
    /// 把手的中心，从那一条的左边量起。
    func handleX(_ j: Int) -> Double {
        if held == j { return heldX }
        let h = bar.handles(stats)
        return j == 0 ? h.first + sway : h.second - sway
    }

    /// 分的数变了：换了边的光点散开，流过去。
    mutating func deal(_ next: DGStats, isStill: Bool) {
        guard next != stats else { return }
        stats = next
        if isLive { counted = next }
        for k in grains.indices {
            let stat = SRDuelBar.stat(grains[k].point, next), old = grains[k].stat
            guard stat != old else { continue }
            grains[k].stat = stat
            guard grains[k].state == .resting, !isStill else { continue }
            let way: Double = Self.order(stat) > Self.order(old) ? 1 : -1
            grains[k].vx -= way * (60 + roll() * 120); grains[k].vy -= 60 + roll() * 190; grains[k].lag = roll() * 0.11
        }
        if isStill { place() }
        stirred = time + 0.9
    }
    private static func order(_ stat: DGStat) -> Int { switch stat { case .hp: 0; case .stamina: 1; case .luck: 2 } }

    mutating func hold(_ j: Int, at x: Double) { touched = true; sway = 0; held = j; heldX = x }
    mutating func letGo() { held = nil; stirred = time + 0.6 }
    /// 键盘、读屏拨的：示范也停。
    mutating func touch() { touched = true; sway = 0 }
    /// 没有逐帧跑的时候，光点直接站到该站的地方。
    mutating func place() { for k in grains.indices { let p = home(grains[k]); grains[k].x = p.x; grains[k].y = p.y } }

    /// 按了「出发」：光点往上一蹿就散。
    mutating func leave(isStill: Bool) {
        isLeaving = true; touched = true; sway = 0
        if isStill { gone = 1; return }
        for k in grains.indices { grains[k].vy -= 260 + roll() * 260; grains[k].lag = 0.4 }
    }
    /// 没交成：再拼回来。
    mutating func comeBack() { isLeaving = false; gone = 0; stirred = time + 0.9 }

    /// 这一粒现在多亮、多大。
    func look(_ g: Grain, at now: Double, isStill: Bool) -> (opacity: Double, radius: Double) {
        ((isStill ? 1 : 0.80 + 0.20 * sin(now * 2.2 + g.phase)) * (1 - gone), bar.grain(isLight: isLight) * g.size * (g.state == .flying ? 1.25 : 1))
    }
}

import Foundation

typealias SRDuelPoint = (x: Double, y: Double)

/// 这一场的几何：谁站哪、镜头退多远、纸条怎么推过来、光怎么落成横杠。屏幕单位是点，都从外面传进来，不碰界面。
enum SRDuelLayout {
    static func clamp(_ v: Double, _ low: Double, _ high: Double) -> Double { min(high, max(low, v)) }
    static func ease(_ u: Double) -> Double { let u = clamp(u, 0, 1); return u * u * (3 - 2 * u) }

    /// 宠物平常站的地方。
    static func home(_ camera: DGCamera) -> DGGround {
        let d = camera.distance(atScreenY: camera.line(0.40))
        return DGGround(distance: d, x: -camera.width * d / camera.focal * 0.1)
    }

    /// 屏幕上一颗东西在地上的哪里；height 是它的中心离地多高。
    static func ground(x: Double, y: Double, height: Double, camera: DGCamera) -> DGGround {
        let k = max(0.5, (y - camera.horizon) / max(0.5, DGCamera.eye - height))
        return DGGround(distance: camera.focal / k + camera.push, x: (x - camera.width / 2) / k + camera.pan)
    }

    /// 走得比自己那颗还近时往左让开，不挡它。
    static func clear(_ spot: DGGround, rival: DGGround, rivalRadius: Double, camera: DGCamera) -> DGGround {
        guard spot.distance <= rival.distance + 2 else { return spot }
        let k = min(1, (rival.distance + 2 - spot.distance) / 2)
        let edge = camera.pan + (spot.distance - camera.push) * (rival.x - rivalRadius - 0.4 - camera.pan) / max(0.5, rival.distance - camera.push) - 6.6
        return spot.x > edge ? DGGround(distance: spot.distance, x: spot.x + (edge - spot.x) * k) : spot
    }

    /// 镜头退到骰子整颗在 top 以上，纸条、横杠、按钮谁也盖不着它。
    static func pullBack(camera: DGCamera, dieDistance: Double, dieRadius: Double, top: Double, least: Double = 0) -> Double {
        var back = least
        while back < 18, camera.horizon + (DGCamera.eye + dieRadius * 0.35) * camera.focal / (dieDistance + back) > top - 14 { back += 0.5 }
        return back
    }

    /// 问要不要重掷时宠物走到多近：离自己那颗够远，不压着它。
    static func creep(home: DGGround, rival: (x: Double, y: Double, radius: Double)?, camera: DGCamera) -> DGGround {
        let d = home.distance - 5.7
        guard let rival else { return DGGround(distance: d, x: home.x) }
        return DGGround(distance: d, x: min(home.x, (rival.x - rival.radius - 120 - camera.width / 2) * d / camera.focal))
    }

    /// 宠物挪到一处，网页是越远越快地贴过去；换成走路要的速度。
    static func pace(_ quick: Double, distance: Double) -> Double { quick * (1 + max(0, distance)) }

    /// 结尾输了，它把自己那颗推到你那颗旁边：能推多近推多近，两颗在屏幕上不压着。没地方推就是 nil。
    /// rivalRadius、dieRadius 是场景单位；isRight 是它那颗在它右手边，推的时候也往那边偏一点，绕开宠物。
    static func pushed(rival: DGGround, rivalRadius: Double, isRight: Bool, die: DGGround, dieRadius: Double, camera: DGCamera) -> DGGround? {
        func seen(_ spot: DGGround, _ radius: Double) -> (x: Double, y: Double, radius: Double) {
            let h = SRDieGeometry.inner * radius, p = camera.project(spot, height: h)
            let far = max(0.5, spot.distance - camera.push), drop = h - DGCamera.eye, side = spot.x - camera.pan
            return (p.x, p.y, radius * camera.focal / (far * far + drop * drop + side * side).squareRoot())
        }
        let mine = seen(die, dieRadius), room = mine.radius + seen(rival, rivalRadius).radius * 1.25
        var u = 0.5
        while u > 0.02 {
            let spot = DGGround(distance: rival.distance + (die.distance - rival.distance) * u, x: rival.x + (die.x - rival.x) * u + (isRight ? 2.4 : -2.4) * u)
            let p = seen(spot, rivalRadius)
            if hypot(p.x - mine.x, p.y - mine.y) > room { return spot }
            u -= 0.04
        }
        return nil
    }
    /// 推这一下要几秒。
    static let pushTime = 1 / 2.1

    /// 拎着的时候，摇得越凶里面越亮。
    static func heldHeat(charge: Double) -> Double { 0.14 + 0.7 * clamp(charge, 0, 1) }

    /// 等你决定的时候它一步一步过来：第 n 次（从 0 数）之前等多久、走到五步里的第几步。
    static func creepBeat(_ n: Int) -> (wait: Double, step: Int) { (n >= 5 ? 1.5 : 0.7, min(5, n + 1)) }

    /// 按下「出发」它跳一下，至少等这么久再退下；等服务器用掉的算在里面。
    static func farewell(since pressed: Double?, now: Double) -> Double { max(0, 0.26 - (pressed.map { now - $0 } ?? 0)) }

    /// 飞过去的路上多大：中间鼓一点，到头缩成 end。
    static func flightScale(_ u: Double, end: Double) -> Double { 1 + sin(u * .pi) * 0.22 - (1 - end) * u * u * u }

    /// 从故事里飞过来的那颗。返回中心、大小、转几度；大小以 140 点为 1。
    static func arrive(_ u: Double, from: (x: Double, y: Double, width: Double), to: SRDuelPoint) -> (x: Double, y: Double, scale: Double, degrees: Double) {
        let e = ease(u), s = max(0.1, from.width / 140)
        return (from.x + (to.x - from.x) * e, from.y + (to.y - from.y) * e - sin(u * .pi) * 74, s + (1 - s) * u * u, u * u * 380)
    }
    /// 掷完飞回原来那个字后面。
    static func depart(_ u: Double, from: (x: Double, y: Double, radius: Double), to: (x: Double, y: Double, width: Double)) -> (x: Double, y: Double, scale: Double, degrees: Double) {
        let e = ease(u), s0 = from.radius / 66, s1 = to.width / 140
        return (from.x + (to.x - from.x) * e, from.y + (to.y - from.y) * e - sin(u * .pi) * 40, s0 + (s1 - s0) * e, e * -360)
    }

    /// 没掷完按返回：飞进来那条路倒着走，从骰子现在的大小起。
    static func retreat(_ u: Double, from: (x: Double, y: Double, radius: Double), to: (x: Double, y: Double, width: Double)) -> (x: Double, y: Double, scale: Double, degrees: Double) {
        let p = arrive(1 - u, from: to, to: (from.x, from.y)), grown = 1 + (from.radius / 66 - 1) * (1 - u) * (1 - u)
        return (p.x, p.y, p.scale * grown, p.degrees)
    }

    /// 骰子头上那支箭头现在在哪、多大。radius 是骰子在屏幕上的半径，它量的是斜着的距离；网页往上飘按平着的距离算，这里先换回来。
    /// 骰子自己弹起来示范的时候箭头不跟着弹。u 0…1 是飘到第几成。
    static func arrow(_ u: Double, die: (x: Double, y: Double, radius: Double), camera: DGCamera) -> (x: Double, y: Double, size: Double) {
        let across = (die.x - camera.width / 2) / camera.focal, down = (die.y - camera.horizon) / camera.focal
        let far = SRDieGeometry.radius * camera.focal / max(1, die.radius) / (1 + across * across + down * down).squareRoot()
        let below = DGCamera.eye - SRDieGeometry.inner * SRDieGeometry.radius - 2.6, slant = (far * far * (1 + across * across) + below * below).squareRoot()
        return (die.x, camera.horizon + (below - u * 2.4) * camera.focal / far, 62 * slant / far)
    }
    /// 箭头亮起来、收掉各要几秒。
    static let arrowIn = 1.0 / 3, arrowOut = 0.2
    /// 整场进来：先空一拍，再亮起来。
    static let enterWait = 0.2, enterFade = 0.34
    /// 网页进来以后先空这么久才开始数后面的每一拍。
    static let enterLag = 0.06

    /// 刚进来时镜头还没收好：1 是刚进来，0 是收好了。
    static func entry(_ t: Double) -> Double {
        let left = exp(-4.5 * max(0, t - enterLag))
        return left < 0.004 ? 0 : left
    }
    /// 没收好的时候，站在地上的东西都低这么多点。
    static func entryDrop(_ entry: Double, height: Double) -> Double { (height - 350) * 0.1 * entry }
    /// 没收好的时候，宠物有它平常的几成大。tall 是平常的身高，场景单位。
    static func entryScale(_ entry: Double, height: Double, tall: Double) -> Double {
        let small = 232 * clamp(height / 844, 0.62, 1.05) * DGCamera.eye / (0.79 * max(1, height - 350))
        return 1 + (small / max(1, tall) - 1) * entry
    }

    /// 加成那一排每格多宽：放不下时宽的让得多，谁也不窄过 28。
    static func rowWidths(_ natural: [Double], gap: Double, available: Double) -> [Double] {
        let least = 28.0, room = available - gap * Double(max(0, natural.count - 1))
        guard natural.reduce(0, +) > room else { return natural }
        var out = natural, open = Set(natural.indices)
        while !open.isEmpty {
            let fixed = natural.indices.filter { !open.contains($0) }.reduce(0) { $0 + out[$1] }
            let base = open.reduce(0) { $0 + natural[$1] }, k = max(0, room - fixed) / max(1, base)
            let tight = open.filter { natural[$0] * k < least }
            if tight.isEmpty { for i in open { out[i] = natural[i] * k }; break }
            for i in tight { out[i] = least }
            open.subtract(tight)
        }
        return out
    }

    /// 停下来的骰子离中间三分之一还差多远；在里面就是零。
    static func astray(x: Double, width: Double) -> Double { x - clamp(x, width / 3, width * 2 / 3) }

    /// 示范时把手自己往旁边挪一下又回来；头尾都是零。
    static let hintLength = 1.15
    static func hintSlide(_ t: Double) -> Double {
        let u = clamp(t / hintLength, 0, 1)
        return sin(u * 2 * .pi) * 16 * (1 - u * 0.35)
    }
}

/// 宠物把纸条推过来：纸躺在它脚前，跟着它走，最后一把推到你手里立起来。
struct SRDuelCluePath: Equatable, Sendable {
    /// 镜头退多远、横着挪多少。
    var back: Double, pan: Double
    /// 走到的两处。
    var first: DGGround, second: DGGround
    private var camera: DGCamera, die: DGGround, dieRadius: Double, paperWidth: Double, landing: Double, endY: Double

    init(camera: DGCamera, home: DGGround, from: DGGround, die: DGGround, dieRadius: Double, paper: (width: Double, height: Double), endY: Double) {
        var level = camera
        level.push = 0; level.pan = 0
        self.camera = level; self.die = die; self.dieRadius = dieRadius; self.endY = endY
        paperWidth = max(1, paper.width)
        back = SRDuelLayout.pullBack(camera: level, dieDistance: die.distance, dieRadius: dieRadius, top: endY - paper.height / 2, least: 4)
        let near = home.distance - 12, f = level.focal, middle = level.width / 2, cz = back
        let gap = 3.2 * f / (near - 3.2 + cz) + dieRadius * 1.2 * f / (die.distance + cz) + 10
        // 骰子太靠左、纸条过不去，镜头就往左挪一点。
        landing = max(middle + die.x * f / (die.distance + cz), gap + 2.7 * f / (near - 3.2 + cz))
        pan = min(0, die.x - (landing - middle) * (die.distance + cz) / f)
        first = home; second = home
        let x1 = side(near - 3.2, 9) + 0.5
        first = DGGround(distance: near + 6.5, x: (from.x + x1) / 2)
        second = DGGround(distance: near, x: x1)
    }

    /// 纸条不许压到你那颗骰子。
    private func side(_ distance: Double, _ x: Double) -> Double {
        let f = camera.focal, z = max(1, distance + back)
        let gap = 3.2 * f / z + dieRadius * 1.2 * f / (die.distance + back) + 10
        return min(x, (landing - gap - camera.width / 2) * z / f + pan)
    }

    /// 宠物走到 pet、纸推了 push（0…1）的时候，纸在屏幕哪里、多大、躺着几度、歪几度。
    func pose(pet: DGGround, push u: Double, camera now: DGCamera) -> (x: Double, y: Double, scale: Double, tilt: Double, degrees: Double) {
        let d = pet.distance - 3.2, q = now.project(DGGround(distance: d, x: side(d, pet.x - 0.5)))
        let s = q.scale * 6.4 / paperWidth, middle = camera.width / 2
        return (q.x + (middle - q.x) * u * u, q.y + (endY - q.y) * u, s + (1 - s) * u * u, 63 * (1 - u), -7 * (1 - u) - 1.2 * u)
    }
}

/// 第 5 层的字和格子，都是 390 宽里的点；字号放大时跟着放大。
enum SRDuelType {
    /// 网页的行高是字号的几倍。按钮、大数字、「+2」都是一倍。
    static let lead = 1.24, clue = 1.6, slip = 1.45
    /// 系统排出来的一行比网页的高（矮），上下各补多少。
    static func slack(size: Double, ratio: Double, natural: Double) -> Double { (size * ratio - natural) / 2 }
    /// 上下两块隔多远；问要不要重掷那一格高 88，网页把它往上提了 24，和上一块叠着，加成那一排才不会被顶起来。
    static let gap = 10.0, askLift = -24.0
    /// 加成那一排：多到八件以上就挤紧一点、图也小一点。
    static func rowGap(_ count: Int) -> Double { count > 8 ? 2 : 7 }
    static func rowPiece(_ kind: DGBonus.Kind, count: Int, hasSlip: Bool) -> Double {
        switch kind { case .hp: 28; case .clue where hasSlip: 46; default: count > 8 ? 36 : 42 }
    }
}

/// 点数落成横杠：格子多宽、把手在哪、光一颗颗什么时候落下来。
struct SRDuelBar: Equatable, Sendable {
    var points: Int, width: Double
    var unit: Double { min(width / Double(max(1, points)), 38) }
    var left: Double { (width - Double(points) * unit) / 2 }
    static let flight = 0.33

    init(points: Int, available: Double) { self.points = points; width = max(120, min(342, available)) }

    /// 两个把手至少隔 26 点，不叠在一起。
    func handles(_ stats: DGStats) -> (first: Double, second: Double) {
        let a = left + Double(stats.hp) * unit, b = left + Double(stats.hp + stats.stamina) * unit
        guard b - a < 26 else { return (a, b) }
        let m = SRDuelLayout.clamp((a + b) / 2, 13, width - 13)
        return (m - 13, m + 13)
    }
    /// 手指在横杠上 x 处：把手左边一共几点。
    func value(at x: Double) -> Int { Int(((x - left) / unit).rounded()) }
    func nearest(to x: Double, stats: DGStats) -> Int { let h = handles(stats); return abs(x - h.first) <= abs(x - h.second) ? 0 : 1 }

    func leaves(_ i: Int) -> Double { 0.06 + 0.56 * pow(Double(i) / Double(max(1, points)), 0.72) }
    var pourTime: Double { leaves(points - 1) + Self.flight }
    func landed(at t: Double) -> Int { (0..<points).filter { leaves($0) + Self.flight <= t + 1e-9 }.count }
    /// dx、dy 是这一格离骰子多远。nil 是还没出来。
    func pose(_ i: Int, at t: Double, dx: Double, dy: Double) -> (x: Double, y: Double, scaleX: Double, scaleY: Double)? {
        let start = leaves(i)
        guard t >= start else { return nil }
        let u = SRDuelLayout.clamp((t - start) / Self.flight, 0, 1)
        if u >= 1 { return (0, 0, 1, 1) }
        let r = 1 - SRDuelLayout.ease(u)
        return (dx * r + sin(u * .pi) * (dx > 0 ? 22 : -22), dy * (1 - u * u), 1 + r * (12 / max(6, unit - 2) - 1), 1 - r * 0.57)
    }
    static func stat(_ i: Int, _ stats: DGStats) -> DGStat { i < stats.hp ? .hp : i < stats.hp + stats.stamina ? .stamina : .luck }
    /// 落下来 count 颗时，三个数各是几。
    static func counted(_ count: Int, _ stats: DGStats) -> DGStats {
        DGStats(hp: min(count, stats.hp), stamina: min(max(0, count - stats.hp), stats.stamina), luck: min(max(0, count - stats.hp - stats.stamina), stats.luck))
    }
}

/// 开局那两行大字，一个字一个字弹起来。
enum SRDuelLead {
    static let length = 0.96
    static func delay(line: Int, index: Int) -> Double { 0.45 + Double(index + line * 5) * 0.042 }
    /// y 是几个字高；skew 是度。t 从这个字该动的那一刻算起。
    static func pose(at t: Double) -> (opacity: Double, blur: Double, y: Double, skew: Double, scaleY: Double) {
        let keys: [(at: Double, value: [Double])] = [(0, [0, 12, 1.08, 12, 1.42]), (0.58, [1, 1.6, -0.09, -4, 0.92]), (0.78, [1, 0.4, 0.035, 1.5, 1.04]), (1, [1, 0, 0, 0, 1])]
        let u = SRDuelLayout.clamp(t / length, 0, 1), i = u < 0.58 ? 0 : u < 0.78 ? 1 : 2
        let a = keys[i], b = keys[i + 1], k = curve((u - a.at) / (b.at - a.at))
        let v = zip(a.value, b.value).map { $0 + ($1 - $0) * k }
        return (v[0], v[1], v[2], v[3], v[4])
    }
    /// 用掉的加成弹回原处。
    static func back(_ x: Double) -> Double { curve(x, 0.2, 0.8, 0.3, 1) }
    /// cubic-bezier；不给数就是大字用的那条。
    static func curve(_ x: Double, _ x1: Double = 0.16, _ y1: Double = 1, _ x2: Double = 0.3, _ y2: Double = 1) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        func axis(_ s: Double, _ p: Double, _ q: Double) -> Double { let r = 1 - s; return 3 * r * r * s * p + 3 * r * s * s * q + s * s * s }
        var low = 0.0, high = 1.0
        for _ in 0..<30 { let m = (low + high) / 2; if axis(m, x1, x2) < x { low = m } else { high = m } }
        return axis((low + high) / 2, y1, y2)
    }
}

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
    /// 掷完、没掷完按了返回，都飞回原来那个字后面。先往上、贴着边绕开，再收进字里：宠物正从左上往右下走，骰子不从它脸前面过。
    /// 停在左边的从左边绕，其余从右边绕。wide 是屏幕多宽。
    static func depart(_ u: Double, from: (x: Double, y: Double, radius: Double), to: (x: Double, y: Double, width: Double), wide: Double) -> (x: Double, y: Double, scale: Double, degrees: Double) {
        let e = ease(u), s0 = from.radius / 66, s1 = to.width / 140, along = ease(pow(u, 1.8)), up = 1 - pow(1 - u, 2.2)
        let middle = from.x + (to.x - from.x) * 0.2, bow = from.x < wide * 0.36 ? min(-30, wide * 0.12 - middle) : max(40, wide * 0.8 - middle)
        // 起点、终点本来就贴边的，也要停在原处。
        let x = clamp(from.x + (to.x - from.x) * along + sin(u * .pi) * bow, min(34, from.x, to.x), max(wide - 34, from.x, to.x))
        return (x, from.y + (to.y - from.y) * up - sin(u * .pi) * 24, s0 + (s1 - s0) * e, e * -360)
    }

    /// 骰子头上那支箭头现在在哪、多大。radius 是骰子在屏幕上的半径，它量的是斜着的距离；网页往上飘按平着的距离算，这里先换回来。
    /// 图画着的那一截在中心上 23、下 26：在宠物脚底和骰子头顶中间那一段里升，两头各让 6；地方不够就缩小，再不够就不出。
    /// foot 是宠物脚底在屏幕上的高。u 0…1 是飘到第几成。
    static func arrow(_ u: Double, die: (x: Double, y: Double, radius: Double), foot: Double, camera: DGCamera) -> (x: Double, y: Double, size: Double)? {
        let top = die.y - die.radius, room = top - foot - 12, fit = min(1, (room - 4) / 49)
        guard fit >= 0.4 else { return nil }
        let across = (die.x - camera.width / 2) / camera.focal, down = (die.y - camera.horizon) / camera.focal
        let far = SRDieGeometry.radius * camera.focal / max(1, die.radius) / (1 + across * across + down * down).squareRoot()
        let below = DGCamera.eye - SRDieGeometry.inner * SRDieGeometry.radius - 2.6, slant = (far * far * (1 + across * across) + below * below).squareRoot()
        return (die.x, top - 6 - 26 * fit - u * clamp(room - 49 * fit, 0, 56), 62 * fit * slant / far)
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

    /// 停下来的骰子离中间三分之一还差多远；在里面就是零。
    static func astray(x: Double, width: Double) -> Double { x - clamp(x, width / 3, width * 2 / 3) }

    /// 示范一下走多久。
    static let hintLength = 1.15
}

/// 宠物把纸条推过来：纸躺在它脚前，跟着它走，最后一把推到你手里立起来。
struct SRDuelCluePath: Equatable, Sendable {
    /// 镜头退多远、横着挪多少。
    var back: Double, pan: Double
    /// 走到的两处。
    var first: DGGround, second: DGGround
    private var camera: DGCamera, die: DGGround, dieRadius: Double, paperWidth: Double, landing: Double, endY: Double

    init(camera: DGCamera, home: DGGround, from: DGGround, die: DGGround, dieRadius: Double, paper: (width: Double, height: Double), endY: Double, petHalf: Double = 0) {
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
        // 宠物半个身子不出屏，离屏边至少 8 点；纸条照旧停在骰子左边。
        let k = f / (near + cz), x1 = max(side(near - 3.2, 9) + 0.5, pan + (petHalf * k + 8 - middle) / k)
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
    /// 上下两块隔多远。
    static let gap = 10.0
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

/// 摆出来的一样东西。几颗心合成一样，点数是几颗的和；服务器给的 DGBonus 不改。
struct SRDuelPiece: Equatable, Sendable {
    var kind: DGBonus.Kind, value: Int, count: Int, spoken: String, art: String?

    /// 心、做成的事、线索、支线；同一种照原来的先后。
    static func merge(_ bonuses: [DGBonus]) -> [SRDuelPiece] {
        var out: [SRDuelPiece] = []
        for b in bonuses {
            if b.kind == .hp, let i = out.firstIndex(where: { $0.kind == .hp }) { out[i].value += b.value; out[i].count += 1 }
            else { out.append(SRDuelPiece(kind: b.kind, value: b.value, count: 1, spoken: b.spoken, art: b.art)) }
        }
        for i in out.indices where out[i].kind == .hp { out[i].spoken = "\(out[i].count) 颗心，加 \(out[i].value)" }
        return out.enumerated().sorted { ($0.element.kind.rank, $0.offset) < ($1.element.kind.rank, $1.offset) }.map(\.element)
    }
}

/// 加成那一排摆哪、怎么飞、「+N」跟在骰子哪边。数照网页 dice.js 的 seat、lob、dock、put、pop、merge。
enum SRDuelRowRule {
    typealias Die = (x: Double, y: Double, radius: Double)
    /// 图底下那块小方底多大，隔多远，「+N」一行多高。
    static let box = 46.0, gap = 5.0, line = 17.0
    static var height: Double { box + gap + line }

    /// 一格多宽：放不下就一起收窄，不出屏。
    static func slot(count: Int, width: Double) -> Double { min(width < 350 ? 52 : 58, width / Double(max(1, count))) }
    /// 九样以上格子比小方底还窄了，才跟着缩。网页到这时会叠着、两头出屏。
    static func shrink(slot: Double) -> Double { min(1, slot / box) }

    /// 那一排的上沿：骰子放好以后的下沿再往下 22。按它放稳的地方算，刚落下来还在弹的时候不跟着弹。
    static func seat(width: Double, height: Double) -> Double {
        let camera = DGCamera(width: width, height: height), d = camera.distance(atScreenY: camera.line(0.93)), h = SRDieGeometry.inner * SRDieGeometry.radius
        let drop = h - DGCamera.eye, radius = SRDieGeometry.radius * camera.focal / (d * d + drop * drop).squareRoot()
        return seat(centre: camera.project(DGGround(distance: d, x: 0), height: h).y, radius: radius, height: height)
    }
    static func seat(centre: Double, radius: Double, height: Double) -> Double { min(height - 92, centre + max(58, radius) + 22) }

    /// 等你掷的时候底下要留给引导那一句，这一排挪到它上面。bottom 是屏幕底下系统占的那一条。
    static func perch(height h: Double, bottom: Double) -> Double { SRDuelGuidePlace.middle(height: h, bottom: bottom) - SRDuelGuidePlace.half - 8 - height }
    /// 这一排挪上来以后，镜头退多远骰子才不压着它；掷出去再回来。
    static func shy(camera: DGCamera, bottom: Double) -> Double {
        let far = camera.distance(atScreenY: camera.line(0.93)), top = perch(height: camera.height, bottom: bottom) - 8
        var back = 0.0
        while back < 40, camera.horizon + 10.02 * camera.focal / (far + back) > top { back += 0.25 }
        return back
    }

    /// 「+N」挂在骰子右上角。
    static func dock(_ die: Die, width: Double) -> SRDuelPoint { (SRDuelLayout.clamp(die.x + die.radius * 1.02, 40, width - 40), die.y - die.radius * 0.92) }
    /// 飞到哪：比「+N」再偏右一点。
    static func target(_ die: Die, width: Double) -> SRDuelPoint { let p = dock(die, width: width); return (min(width - 30, p.x + 14), p.y) }
    /// 「+N」钻进骰子，走到第几成时在哪。
    static func plus(_ die: Die, width: Double, inward k: Double) -> SRDuelPoint { let p = dock(die, width: width); return (p.x + (die.x - p.x) * k, p.y + (die.y - p.y) * k) }
    /// 到了一颗，「+N」弹一下。
    static func pop(_ u: Double) -> Double { 1 + 0.28 * sin(u * .pi) }
    static func merge(_ u: Double) -> (inward: Double, scale: Double, opacity: Double) {
        let k = u * u * (2.2 - 1.2 * u)
        return (k, 1 - 0.55 * k, 1 - max(0, u - 0.8) * 5)
    }

    /// 飞过去的一路：先往旁边走再往上，绕开骰子，不从数字前面过。四套主题四种走法。
    static func flight(_ look: DGLook, _ u: Double, dx: Double, dy: Double) -> (x: Double, y: Double, scale: Double, opacity: Double) {
        (SRDuelPath.offset(look, t: 1 - pow(1 - u, 2.4), dx: dx, dy: dy).x, SRDuelPath.offset(look, t: pow(u, 1.7), dx: dx, dy: dy).y,
         SRDuelLayout.flightScale(u, end: 0.45), 1 - max(0, u - 0.72) * 3)
    }
}

/// 从落定到交给输赢，那一排每一拍等多久。秒，没替减弱动态缩过，缩由钟来管。落在幸运面上的不走这里。
struct SRDuelRowPlan: Equatable, Sendable {
    /// bare：没有加成。twenty：掷出 20，那一排退掉不飞。
    enum Course: Equatable, Sendable { case bare, twenty, fly }
    var course: Course, count: Int
    /// 不靠加成就过了；靠加成越过门槛。
    var isSure: Bool, crosses: Bool
    /// 落定以后先停多久；一样和一样隔多久；一样飞多久；到齐以后等多久再往下；最后交出去之前等多久。
    var hold: Double, step: Double, flight: Double, gather: Double, ending: Double
    /// 会越过门槛：停的一口气，里面转头那一下。
    static let breath = 0.4, glance = 0.24
    static let pop = 0.17, merge = 0.23, face = 0.26, shown = 0.3

    init(receipt: DGReceipt, count: Int, need: Int, kind: DGRollKind) {
        // 先都算成局部的：东西没齐之前，&& 右边不许碰 self。
        let gap = receipt.total - need, tense = SRDuelTimeline.tense(receipt: receipt, need: need), isFirst = kind == .first
        let sure = receipt.natural >= need, near = !sure && abs(gap) < 3, way: Course = count == 0 ? .bare : receipt.critical ? .twenty : .fly
        let over = way == .fly && !sure && gap >= 0
        course = way; self.count = count; isSure = sure; crosses = over
        step = count > 3 ? 0.14 : 0.16
        flight = (sure ? 0.22 : near || gap >= 0 ? 0.25 : 0.23) + 0.06
        gather = sure ? 0.2 : over ? 0.06 : 0.26
        ending = !sure && gap < 0 && near && !isFirst ? 0.16 : isFirst ? 0 : 0.09
        hold = switch way {
        case .bare: 0.18 + 0.12 * (isFirst ? 0 : tense)
        case .twenty: 0.26
        case .fly: 0.18 + 0.12 * (sure ? 0.2 : tense)
        }
    }

    /// 每一样出发、到的时刻，「+N」开始钻、骰子换成总数、交给输赢的时刻。
    func times(reduced: Bool) -> (go: [Double], land: [Double], merge: Double?, total: Double?, handoff: Double) {
        func wait(_ s: Double) -> Double { reduced ? min(s, 0.12) : s }
        func move(_ s: Double) -> Double { reduced ? 0 : s }
        switch course {
        case .twenty: return ([], [], nil, nil, wait(hold))
        case .bare: return ([], [], nil, nil, wait(hold) + wait(ending))
        case .fly:
            let go = (0..<count).map { wait(hold) + wait(Double($0) * step) }, land = go.map { $0 + move(flight) }
            let start = land[count - 1] + wait(gather) + (crosses ? wait(Self.breath) : 0), total = start + move(Self.merge)
            return (go, land, start, total, total + wait(Self.shown) + wait(ending))
        }
    }
}

/// 引导那一句摆哪，照小程序 run-duel/index.wxss 的 .dz__guide：正中离屏幕底多高，矮屏另一个；一行有多高的一半。
enum SRDuelGuidePlace {
    static let size = 34.0, thinSize = 30.0, line = 42.0, half = 24.0
    static func middle(height: Double, bottom: Double) -> Double { height - bottom - (height < 620 ? 68 : 86) }
    static func size(width: Double) -> Double { width < 350 ? thinSize : size }
}

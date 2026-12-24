import Foundation

/// 某一刻整张画面的样子：镜头、几张纸、光、影子、背景。只跟毫秒有关，同一个毫秒算出来的都一样。
struct SRPassportPose: Equatable {
    /// 贴在上页的一样东西（两张照片、一张贴纸）离它该在的地方多远。x、y 是页宽的几倍，z 是点。
    struct Drop: Equatable {
        var x = 0.0, y = 0.0, z = 0.0, turn = 0.0, scale = 1.0, opacity = 1.0
        static let landed = Drop(), hidden = Drop(opacity: 0)
        /// 纸本：越落越快，碰到纸轻轻弹一下。
        static func falling(_ high: Double, _ opacity: Double) -> Drop { Drop(y: -high * 0.2, z: high * 260, opacity: opacity) }
    }
    /// 盖章的那个章：离印的中心多远、离纸多高、多大（印的几倍）。
    struct Tool: Equatable { var x = 0.0, y = 0.0, z = 0.0, size = 1.0, opacity = 0.0, shadow = 0.0, high = 0.0
        /// 木章、铁章抬了多高（网页 tool.set 的那个数，柄跟着歪）；星尘的刻线烧得多亮。
        var lift = 0.0, hot = 0.0 }

    // 镜头
    /// 镜头 0 是合着的样子，1 是摊开的样子。
    var view = 1.0
    /// 上片几度：180 合着，7 摊开。软封皮外沿比中缝多转 bend 度。
    var lid = SRPassportCamera.tilt, bend = 0.0
    /// 整本挪一挪。
    var x = 0.0, y = 0.0, zoom = 1.0
    /// 还在半空：x、y、转了多少、离桌多高、往后仰多少。
    var fall: Fall?
    struct Fall: Equatable { var x: Double, y: Double, turn: Double, high: Double, lean: Double }

    // 纸
    var leaves: [SRPassportLeaf] = [], low = 0, top = 0
    var drops = [Drop.landed, .landed, .landed]
    /// 清点走到第几毫秒（从 0 算）；nil 是还没轮到。
    var tally: Double?

    // 光
    var sweep = 0.36, shine = 0.34, rain = 0.15, flash = 9.0, dim = 0.0, dark = 0.0
    /// 城市那本边上一圈灯。
    var lamp = 1.0
    /// 碰到纸那一下箔有多亮（星尘）。
    var burst = 0.0

    // 印
    var isStamped = true, ink = 99.0, wet = 0.0, tool = Tool()
    /// 墨吃进纸里几成（1 是晾干了）；碰到纸那一下还剩多少：末世是纸陷下去的一圈，城市是边上的灯。
    var soak = 1.0, dent = 0.0

    // 背景：落下、合到底以后过了几毫秒，没到是 nil；那口气走到哪。
    var landed: Double? = 1e6, closed: Double?, breath = 0.0

    // 标题
    var heading = 1.0
}

/// 整条护照照毫秒走。四套掀开、盖章各有自己的曲线，抄自 book.js、book-stardust.js、book-survival.js、book-cyber.js。
struct SRPassportScript {
    typealias E = SRPassportEase
    typealias T = SRPassportTimes
    let look: DGLook, camera: SRPassportCamera

    /// 跨页的号：前面六张是负的，0 是照片和印，1、2 是翻过去的空页，3 是清点。
    static let first = -T.Pass.flips.count, last = T.Tally.flips.count
    /// 一个跨页的上页或下页是第几面。中间那两页没给就用最后一页垫着。
    static func face(_ spread: Int, low: Bool, count: Int) -> Int {
        let start = spread >= last ? count - 2 : min((spread - first) * 2, count - 2)
        return max(0, start + (low ? 1 : 0))
    }
    /// 硬卡片，翻的时候不弯。
    var isStiff: Bool { look == .cyber }
    private var page: (width: Double, height: Double) { (camera.width, camera.height) }

    func pose(_ ms: Double) -> SRPassportPose {
        let (part, t) = T.part(ms)
        switch part {
        case .pass: return pass(t)
        case .press: return press(t)
        case .tally: return tally(t)
        case .home: return home(t)
        }
    }

    // MARK: 飞进来、掀开、连翻

    private func pass(_ t: Double) -> SRPassportPose {
        let P = T.Pass.self, (su, cu) = beats
        var p: SRPassportPose
        if t < P.flipped {
            p = open(su * E.part(t, P.cover))
            if t >= P.cover.to {
                let c = open(cu), k = E.part(t, P.cover.to, P.rest.from)
                p.sweep = E.mix(p.sweep, c.sweep, k); p.shine = E.mix(p.shine, c.shine, k); p.rain = E.mix(p.rain, c.rain, k)
            }
            riffle(&p, t, P.flips, first: Self.first)
            p.drops = [.hidden, .hidden, .hidden]
            // 第一张落平以前，上片贴着的是第一页。
            p.top = p.leaves.first?.isResting == true ? 0 : Self.first
        } else {
            let v = t < P.rest.from ? cu : E.mix(cu, 1, E.part(t, P.rest))
            p = open(v)
            if v < su { let flat = open(su); p.lid = flat.lid; p.bend = flat.bend; p.view = flat.view; p.zoom = flat.zoom; p.y = flat.y }
        }
        p.isStamped = false
        p.heading = E.out2(E.part(t, P.rest.from - 260, P.rest.from + 40))
        p.landed = t > P.land ? t - P.land : nil
        guard t < P.open.from else { return p }
        p.fall = Self.drop(t)
        let j = E.jolt(t, at: P.land, 55)
        p.y += 5 * j * cos((t - P.land) / 22); p.zoom *= 1 - 0.007 * j
        return p
    }

    /// 从半空落下来：先有影子，再看见书，越落越快，碰到桌面顿一下。book-bg.js 的 drop。
    static func drop(_ t: Double) -> SRPassportPose.Fall {
        let from = T.Pass.shade + 90, u = E.clamp((t - from) / (T.Pass.land - from)), g = t - T.Pass.land
        let w = min(1, u / 0.84), p = pow(1 - w, 1.7), s = u < 0.84 ? 0 : (u - 0.84) / 0.16, near = (1 - s) * (u < 1 ? 1 : 0), up = min(1, w * 3)
        let high: Double, shiver: Double
        if g > 0 { high = g < 90 ? 4.5 * sin(g / 90 * .pi) : 0; shiver = 0.006 * exp(-g / 40) * sin(g / 14) } else { high = 700 * p + 74 * (1 - s * s) * up; shiver = 0 }
        return .init(x: 330 * p - 240 * p * (1 - p), y: -560 * p, turn: 0.92 * p + 0.035 * near + shiver, high: high, lean: 0.5 * p + 0.1 * near * up)
    }

    /// 连着翻几张。
    private func riffle(_ p: inout SRPassportPose, _ t: Double, _ flips: [T.Flip], first: Int) {
        let all = flips.enumerated().map { n, flip -> (u: Double, leaf: SRPassportLeaf) in
            let u = E.clamp((t - flip.at) / flip.long), m = SRPassportCamera.top * E.lift(u)
            let b = isStiff ? 0 : SRPassportLeaf.bend(1.15 * sin(2 * .pi * pow(u, 0.9)), turn: m)
            return (u, SRPassportLeaf(front: first + n, back: first + n + 1, turn: m, bend: b, twist: (n % 2 == 0 ? -0.10 : 0.12) * sin(u * .pi), isResting: u >= 1))
        }
        let moving = all.filter { $0.u > 0 && $0.u < 1 && $0.leaf.turn > 0.02 }.map(\.leaf)
        // 先画翻过去的，再从下往上画还没过半的。
        if let done = all.last(where: { $0.u >= 1 }) { p.leaves = [done.leaf] }
        p.leaves += moving.filter { $0.turn >= 90 }
        p.leaves += moving.filter { $0.turn < 90 }.reversed()
        p.low = first + (all.firstIndex { $0.u <= 0 || $0.leaf.turn <= 0.02 } ?? flips.count)
    }

    /// 各套掀开那条曲线走到几成算掀到底、几成第一张照片才动。
    private var beats: (open: Double, card: Double) {
        switch look {
        case .paper: (1140 / 2350, 955 / 2350)
        case .stardust: (1480 / 2400, 1288 / 2400)
        case .survival: (1090 / 2160, 996 / 2160)
        case .cyber: (1220 / 2535, 808 / 2535)
        }
    }

    private func open(_ u: Double) -> SRPassportPose {
        switch look {
        case .paper: paper(u * 2350)
        case .stardust: stardust(u * 2400)
        case .survival: survival(400 + u * 2160)
        case .cyber: cyber(480 + u * 2535)
        }
    }
    private func lid(_ q: Double) -> Double { E.mix(180, SRPassportCamera.tilt, q) }

    private func paper(_ t: Double) -> SRPassportPose {
        var p = SRPassportPose()
        p.lid = lid(E.lift((t - 120) / 960)); p.view = E.smooth(0, 1, (t - 40) / 1060)
        p.drops = [960.0, 1110, 1300].map { a in
            let u = (t - a) / 340, v = (u - 0.66) / 0.34
            return .falling(u <= 0 ? 1 : u < 0.66 ? 1 - pow(u / 0.66, 2) : u < 1 ? 0.2 * v * (1 - v) : 0, E.smooth(0, 0.16, u))
        }
        if t < 620 { p.sweep = E.mix(1.35, -0.1, E.clamp(t / 620)); p.shine = 0.3; p.rain = 0.3; return p }
        let k = E.smooth(0, 1, (t - 1050) / 1250), f = E.part(t, 1500, 2450)
        p.sweep = E.mix(0.95, 0.36, k); p.shine = E.mix(0.5, 0.34, k); p.rain = E.mix(0.45, 0.15, k)
        p.flash = f > 0 && f < 1 ? E.mix(0.98, -0.98, f) : 9; p.dim = min(1, 4 * f * (1 - f))
        return p
    }

    private func stardust(_ t: Double) -> SRPassportPose {
        var p = SRPassportPose()
        let z = E.part(t, 1190, 1480), q = E.part(t, 1330, 2560), up = E.ease5(E.part(t, 120, 640)) * (1 - E.ease5(E.part(t, 1000, 1460))), isFirst = t < 860
        p.lid = E.mix(180, SRPassportCamera.tilt, E.smooth(500, 1210, t)) + sin(z * .pi) * (1 - z) * 3.2
        p.view = E.ease5(E.part(t, 420, 1330))
        p.zoom = (1 + 0.03 * up) * (1 - 0.075 * sin(E.ease5(E.part(t, 420, 1420)) * .pi)); p.y = -15 * up
        func fly(_ from: Double, _ long: Double, _ x: Double, _ y: Double, _ z: Double, _ turn: Double) -> SRPassportPose.Drop {
            let u = E.part(t, from, from + long), w = 1 - (u < 0.8 ? E.out3(u / 0.8) * 0.94 : 0.94 + 0.06 * pow((u - 0.8) / 0.2, 2))
            return u > 0 ? .init(x: x * w, y: y * w, z: z * w, turn: turn * w, opacity: E.smooth(0, 0.13, u)) : .hidden
        }
        p.drops = [fly(1290, 480, -0.16, -0.34, 230, 0.30), fly(1610, 480, 0.16, -0.34, 230, -0.32), fly(1960, 420, 0.20, 0.06, 170, 0.4)]
        p.sweep = isFirst ? E.mix(1.05, -0.62, E.smooth(0, 860, t)) : E.mix(1.45, 0.3, q * q * (3 - 2 * q))
        p.shine = isFirst ? 0.95 : E.mix(1, 0.62, E.smooth(0.55, 1, q)); p.rain = 0
        return p
    }

    private func survival(_ t: Double) -> SRPassportPose {
        var p = SRPassportPose()
        let up = 400.0, half = 790.0, hit = 1100.0, d = max(0, t - hit)
        var q = 0.0
        if t < half {
            let u = E.part(t, up, half)
            q = 0.58 * (u < 0.5 ? 2 * u * u : 1 - 1.4 * (1 - u) * (1 - u) - 0.3 * (1 - u))
            p.bend = -20 * sin(.pi * E.clamp((t - up) / 130))
        } else if t < hit { let u = (t - half) / (hit - half); q = 0.58 + 0.42 * (0.32 * u + 0.68 * pow(u, 2.2)) } else { q = 1 - (d < 380 ? 0.035 * abs(sin(d / 95 * .pi / 2)) * exp(-d / 90) : 0) }
        p.lid = lid(q)
        if t > up + 130 { p.bend = min(88 * E.smooth(up + 130, half - 40, t) * (1 - E.smooth(hit - 130, hit + 80, t)), 176 - p.lid) }
        p.view = E.smooth(0, 1, (t - up + 40) / (hit - up)) + (d > 0 ? 0.016 * sin(d / 38) * exp(-d / 80) : 0)
        // 拍到纸上：近的大、远的小，不是飘。
        p.drops = [1400.0, 1570, 2010].map { a in
            let n = E.clamp((t - a) / 170), e = 1 - n * n
            return n > 0 ? .init(y: -e * 0.05, scale: 1 + e * 0.42, opacity: E.clamp(n * 4)) : .hidden
        }
        p.shine = 0.16; p.rain = 0
        return p
    }

    private func cyber(_ t: Double) -> SRPassportPose {
        var p = SRPassportPose()
        func bell(_ a: Double, _ w: Double) -> Double { exp(-pow((t - a) / w, 2)) }
        let z = t - 1330, isLate = t > 1100, b = E.part(t, 1790, 2060) - 1
        p.lid = lid(E.inOut(E.part(t, 520, 1330)) + (z > 0 ? -0.022 * exp(-z / 75) * sin(z / 34) : 0)); p.view = E.inOut(E.part(t, 470, 1360))
        p.lamp = 0.3 + 0.7 * E.smooth(240, 560, t) + 0.8 * bell(560, 130) + 0.45 * bell(1400, 120)
        p.sweep = isLate ? E.mix(-1.15, 1.35, E.part(t, 2050, 3050)) : t > 760 ? -1.15 : E.mix(-0.7, 0.95, E.part(t, 40, 740))
        p.shine = isLate ? E.smooth(2050, 2160, t) * (1 - E.smooth(2840, 3050, t)) * E.smooth(3015, 2888, t) : 1 - E.smooth(600, 740, t); p.rain = 0
        // 两张卡从口子插进去，贴纸按上。
        p.drops = [(1290.0, 1620.0), (1430, 1760)].map { a, z in .init(y: 0.14 * (1 - E.out3(E.part(t, a, z))), opacity: E.smooth(a, a + 80, t)) }
        let pop = b <= -1 ? 0 : 1 + 2.2 * b * b * b + 1.2 * b * b
        p.drops.append(.init(scale: E.mix(1.28, 1, pop), opacity: E.clamp(pop * 3)))
        return p
    }

    /// 停稳的样子。
    private var rest: SRPassportPose {
        var p = SRPassportPose()
        switch look {
        case .paper: break
        case .stardust: p.sweep = 0.3; p.shine = 0.62; p.rain = 0
        case .survival: p.shine = 0.16; p.rain = 0
        case .cyber: p.sweep = 3; p.shine = 0; p.rain = 0
        }
        return p
    }

    // MARK: 盖章

    /// 影子先落在纸上，章后到；抬起来以后墨从章底下洇开，先湿后干。
    private func press(_ t: Double) -> SRPassportPose {
        var p = rest
        let hit = T.Press.hit(look), gone = T.Press.gone(look), up = hit + 80, g = t - hit, isHit = g >= 0
        p.isStamped = isHit
        switch look {
        case .paper, .survival:
            let small = look == .paper ? 1.0 / 3 : 1.16 / 3
            let f = pow(E.part(t, 230, hit), 3), l = E.part(t, up, gone), away = l * l * (1.7 - 0.7 * l), j = E.jolt(t, at: hit, 85), c = isHit ? j * cos(g / 27) : 0
            p.tool.high = isHit ? away * 1.4 : 1 - pow(E.part(t, 0, hit), 2)
            if isHit {
                p.tool.lift = g < 60 ? 0 : 2.8 * away
                p.tool.x = 30 * away; p.tool.y = 7 * c - 420 * away; p.tool.size = small * (1 + 0.45 * away)
                p.tool.opacity = away < 1 ? 1 - E.part(away, 0.6, 1) : 0; p.tool.shadow = t < gone ? 0.95 * (1 - away) : 0
            } else {
                p.tool.lift = 2.2 * (1 - f)
                p.tool.x = 40 * (1 - f); p.tool.y = -330 * (1 - f); p.tool.size = small * E.mix(1.5, 1, f)
                p.tool.opacity = E.part(t, 230, 300); p.tool.shadow = E.part(t, 0, 200) * E.mix(0.62, 0.95, 1 - p.tool.high)
            }
            // 压下去：整本往下一沉，上半页弹一下，照片跟着跳。
            if isHit {
                p.lid += 5 * abs(j * sin(g / 24))
                p.drops = (0..<3).map { .falling(0.11 * abs(j * sin(g / (30 + Double($0) * 5))), 1) }
                if look == .paper {
                    if t < gone + 60 { p.ink = E.mix(small, 1.25, E.out2(E.part(t, hit + 40, hit + 300))) }
                    p.wet = 1 - E.inOut(E.part(t, 1000, 1660))
                } else {
                    p.ink = E.mix(small, 1.35, E.out2(E.part(g, 60, 360))); p.wet = 1 - E.smooth(380, 890, g)
                    if g < 890 { p.soak = 0.12 + 0.87 * E.out2(E.part(g, 60, 700)); p.dent = exp(-max(0, g - 130) / 170) }
                }
            }
            p.y = 8 * c * (look == .survival ? 1.5 : 1); p.zoom = 1 - 0.016 * j
            if look == .survival, isHit { p.x = 2.4 * E.jolt(t, at: hit, 70) * sin(g / 15) }
        case .stardust:
            let f = pow(E.part(t, 300, hit), 2.2), away = pow(E.part(t, hit + 110, gone), 2), j = max(0, g) / 1000, J = isHit ? exp(-j * 17) : 0
            let far = camera.width * camera.open.scale, off = isHit ? away : 1 - f
            p.tool.x = far * 1.05 * off; p.tool.y = far * (isHit ? 0.2 : 0.22) * off; p.tool.z = 1 + 260 * off; p.tool.opacity = t < 300 || t > gone ? 0 : 1
            p.tool.shadow = isHit ? 1 - E.smooth(0.2, 1, away) : E.smooth(0, 200, t); p.tool.high = isHit ? min(1.1, away * 2.2) : 1 - pow(E.part(t, 0, hit), 2)
            p.burst = isHit ? exp(-pow(j / 0.27, 1.5)) : 0; p.tool.hot = isHit ? exp(-j * 9) : 0.25 * f
            p.x = sin(j * 95) * 1.6 * J; p.y = cos(j * 80) * 4.2 * J; p.zoom = 1 - 0.011 * J
        case .cyber:
            if isHit {
                let away = pow(E.part(g, 80, 330), 2), left = 1 - E.smooth(150, 330, g)
                p.tool.z = 90 * away; p.tool.high = 0.75 * away; p.tool.opacity = left; p.tool.shadow = left
            } else {
                p.tool.z = 420 * (1 - pow(E.part(t, 210, hit), 2.1)); p.tool.high = 0.7 * (1 - pow(E.part(t, 0, hit), 2))
                p.tool.opacity = E.smooth(210, 330, t); p.tool.shadow = E.smooth(0, 150, t) * (1.45 - 0.45 * E.part(t, 0, hit))
            }
            if isHit { p.wet = 1 - E.smooth(120, 800, g); p.dent = exp(-g / 90); p.y = 4.5 * exp(-g / 65) * cos(g / 17) }
        }
        return p
    }

    // MARK: 再翻、清点

    private func tally(_ t: Double) -> SRPassportPose {
        var p = rest
        guard t > T.Tally.turn.from else { return p }
        if t < T.Tally.turn.to { riffle(&p, t, T.Tally.flips, first: 0) } else { settle(&p); p.tally = t - T.Tally.turn.to }
        return p
    }
    private func settle(_ p: inout SRPassportPose) {
        p.leaves = [.init(front: 0, back: Self.last, turn: SRPassportCamera.top, isResting: true)]; p.low = Self.last
    }
    /// 停住归手翻的时候：纸在哪由手说了算，光和背景照停稳的样子。
    func held(_ hand: SRPassportHand) -> SRPassportPose {
        var p = rest
        p.lid += hand.book; p.leaves = hand.shown; p.low = hand.low; p.tally = .infinity
        return p
    }

    // MARK: 合上

    /// 封面越盖越快，碰到底弹起一点点，压出一口气，停住半拍再退到票的背后。
    private func home(_ t: Double) -> SRPassportPose {
        let H = T.Home.self
        var p = rest
        let c = E.part(t, 0, H.shut), q = 1 - pow(c, 2.3) * (1.45 - 0.45 * c), g = t - H.shut, j = E.jolt(t, at: H.shut, 75), go = E.inOut(E.part(t, H.go))
        let ticket = camera.ticket, s = E.mix(1, ticket.width / camera.screen.width, go)
        p.view = 1 - E.inOut(E.part(t, 0, H.shut + 40)); p.lid = lid(q) - (g > 0 ? 2.2 * sin(E.part(g, 0, 150) * .pi) : 0)
        var leaf = SRPassportLeaf(front: 0, back: Self.last, turn: 180 - p.lid - 0.6)
        var shown = 1 - E.smooth(12, 70, p.lid)
        if look == .survival, q < 1, q > 0 {
            // 软布面：外沿慢半拍才跟过来。
            p.bend = -min(p.lid - 3, 58 * sin(.pi * E.clamp(1 - q))) * (1 - E.smooth(120, 168, p.lid))
            leaf.bend = -p.bend * SRPassportCamera.radian; leaf.turn -= p.bend / 2; shown = 1 - E.smooth(42, 78, p.lid)
        }
        p.leaves = [leaf]; p.low = Self.last; p.drops = Array(repeating: .init(opacity: shown), count: 3); p.tally = .infinity
        p.sweep = E.mix(p.sweep, 1.35 - 0.9 * go, 1 - q); if look == .paper { p.rain = E.mix(0.15, 0.3, 1 - q) }
        if look == .cyber {
            p.lamp = E.mix(0.45, 1, q) + 0.8 * exp(-pow((t - H.shut) / 80, 2)); p.sweep = E.mix(-0.9, 1.2, E.part(t, H.shut - 50, H.go.to))
            p.shine = 0.8 * E.smooth(H.shut - 50, H.shut + 50, t) * (1 - E.smooth(H.go.to - 200, H.go.to, t))
        }
        p.x = (ticket.x + ticket.width / 2 - camera.screen.width / 2 - camera.shut.x) * go
        p.y = (ticket.y + ticket.height * 0.4 - camera.screen.height / 2 - camera.shut.y * s) * go + 8 * j * cos(max(0, g) / 26)
        p.zoom = s * (1 - 0.012 * j); p.dark = go
        p.closed = g > 0 ? g : nil; p.breath = E.part(t, H.breath); p.heading = 1 - E.part(t, 0, 160)
        return p
    }
}

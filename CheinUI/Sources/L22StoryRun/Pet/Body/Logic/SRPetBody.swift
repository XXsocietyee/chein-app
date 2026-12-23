import Foundation

/// 五只的身材和毛色。图都装在一样大的格子里，个头差很多：咕嘟、麻薯只到阿蓬的七成多。
/// 数是从真图里量的（站着那张的头顶、半边宽），按阿蓬从头到脚是 1。
struct SRPetShape: Equatable, Sendable {
    enum Part: String, CaseIterable, Sendable { case head, belly, foot }
    var tall: Double, half: Double
    /// 摸的时候飞出来的那一撮。阿蓬用网页的，别的四只从图里取最多的那片颜色，同样提亮一点。
    var fur: String

    static func of(_ pet: DGPet) -> SRPetShape {
        switch pet {
        case .peng: SRPetShape(tall: 0.98, half: 0.53, fur: "#ff9a3c")
        case .douya: SRPetShape(tall: 1.02, half: 0.28, fur: "#f5c53a")
        case .gudu: SRPetShape(tall: 0.76, half: 0.44, fur: "#5fe0d2")
        case .mashu: SRPetShape(tall: 0.73, half: 0.51, fur: "#f9bcc1")
        case .mian: SRPetShape(tall: 0.82, half: 0.41, fur: "#f4efe6")
        }
    }
    /// v 是离脚多高。网页的 0.74、0.2 本来就是按它自己从脚到头顶算的，不是按一格图。
    func part(at v: Double) -> Part { v > 0.74 * tall ? .head : v < 0.2 * tall ? .foot : .belly }
}

/// 软身子：压扁、拉高、弯、跳、晃，和被手指带歪的那一块毛，都是弹簧。里面按固定小步走，和帧率无关。
/// 长度都按身高算：脚下是 (0, 0)，往右、往上是正。
struct SRPetBody: Equatable, Sendable {
    /// 离地多高，和场景同一个单位。
    private(set) var height = 0.0
    private(set) var stretch = 0.0, shear = 0.0
    /// 手指按在哪，那一块被带着挪了多少。
    private(set) var touch = (u: 0.0, v: 0.6), fur = (u: 0.0, v: 0.0)
    /// 拎着时左右晃，弧度；脚往右甩是正。
    private(set) var swing = 0.0
    private var heightSpeed = 0.0, stretchSpeed = 0.0, shearSpeed = 0.0, furSpeed = (u: 0.0, v: 0.0), swingSpeed = 0.0, left = 0.0
    private var goal = (u: 0.0, v: 0.0), isPressed = false, isStill = true
    /// 有人拿着它，离地多高归别人说了算。
    private(set) var isHeld = false
    /// 扔出去还没落地：没人捏着了，身子自己荡回来。
    private(set) var isFlying = false
    /// 星尘里轻，跳起来落得慢。
    var isLight = false
    /// 头往手指那边偏多少，按身高的比例。
    private(set) var gaze = 0.0

    var scaleY: Double { 1 + min(0.35, max(-0.4, stretch)) }
    var scaleX: Double { 1 - min(0.35, max(-0.4, stretch)) * 0.7 }
    /// 头顶往旁边歪多少，按身高的比例。
    var tilt: Double { min(0.6, max(-0.6, shear)) }
    var isResting: Bool {
        !isHeld && !isPressed && gaze == 0 && height == 0 && heightSpeed == 0 && abs(stretch) + abs(shear) + abs(fur.u) + abs(fur.v) + abs(swing) < 0.002
            && abs(stretchSpeed) + abs(shearSpeed) + abs(furSpeed.u) + abs(furSpeed.v) + abs(swingSpeed) < 0.02
    }

    mutating func hop(_ amount: Double) {
        guard amount.isFinite, !isHeld else { return }
        stretchSpeed += 2.2
        heightSpeed = 8 + min(4, max(0, amount)) * 1.7   // 在半空再戳一下就再往上蹦，和网页一样
    }
    mutating func squash(_ amount: Double) { if amount.isFinite { stretchSpeed = min(14, max(-14, stretchSpeed + amount)) } }
    mutating func lean(_ amount: Double) { if amount.isFinite { shearSpeed += min(6, max(-6, amount)) * 2.4 } }
    /// 减弱动态，或者换了一屏：立刻站好。
    mutating func settle() { let light = isLight; self = SRPetBody(); isLight = light }

    // MARK: 手

    /// 手指按上来：那一块往下陷一点。
    mutating func press(u: Double, v: Double) {
        guard u.isFinite, v.isFinite else { return }
        isPressed = true; isStill = true; touch = (u, v)
    }
    /// 手指在身上挪：那一块毛跟着歪，越靠近手指歪得越多。du、dv 是这一下挪了多少。
    mutating func stroke(u: Double, v: Double, du: Double, dv: Double) {
        guard isPressed, u.isFinite, v.isFinite, du.isFinite, dv.isFinite else { return }
        isStill = false
        touch.u += (u - touch.u) * 0.35; touch.v += (v - touch.v) * 0.35
        goal = (min(0.16, max(-0.16, du * 3.2)), min(0.12, max(-0.12, dv * 3.2)))
    }
    /// 看着手指：u 是手指离它中间多远，nil 是不看了。
    mutating func look(toward u: Double?) { gaze = u.map { $0.isFinite ? min(0.07, max(-0.07, $0 * 0.16)) : 0 } ?? 0 }
    /// 松手：弹回来。
    mutating func release() { isPressed = false; goal = (0, 0); gaze = 0 }
    /// 戳一下：头往下一缩，肚子往旁边一推，脚痒得跳起来。right 是戳在右半边。
    mutating func poke(_ part: SRPetShape.Part, u: Double, v: Double, right: Bool, times: Int) {
        release()
        if u.isFinite, v.isFinite { touch = (u, v) }
        switch part {
        case .head: furSpeed.v -= 5; squash(-3.4)
        case .foot: hop(2)
        case .belly:
            furSpeed.u += right ? -4 : 4; shearSpeed += right ? -2.2 : 2.2
            squash(-1.6); hop(times > 2 ? 3 : 0)
        }
    }
    /// 被拎起来。gently：减弱动态，不拉长。
    mutating func lift(gently: Bool = false) { release(); isHeld = true; isFlying = false; heightSpeed = 0; if !gently { squash(4) } }
    /// 拎着：现在离地多高，这一下横着挪得多快（每秒几个单位）。
    mutating func carry(height value: Double, sideSpeed: Double, dt: Double) {
        guard isHeld, value.isFinite, sideSpeed.isFinite, dt > 0 else { return }
        height = max(0, value)
        swingSpeed -= min(60, max(-60, sideSpeed)) * 2.2 * min(dt, 0.1)
    }
    /// 扔出去以后：离地多高照抛物线来。
    mutating func fly(height value: Double) { guard isHeld, value.isFinite else { return }; isFlying = true; height = max(0, value) }
    /// 落地：墩一下。
    mutating func land() { isHeld = false; isFlying = false; height = 0; heightSpeed = 0; squash(-7) }

    mutating func step(_ dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        left += min(dt, 0.25)
        let h = 1 / 240.0
        while left >= h - 1e-12 {
            left -= h
            shearSpeed += ((gaze - shear) * 150 - shearSpeed * 8) * h; shear += shearSpeed * h
            stretchSpeed += (-stretch * 210 - stretchSpeed * 11) * h; stretch += stretchSpeed * h
            if isPressed { goal.u *= exp(-h * 8); goal.v = isStill ? -0.07 : goal.v * exp(-h * 8) }
            furSpeed.u += ((goal.u - fur.u) * 260 - furSpeed.u * 13) * h; fur.u += furSpeed.u * h
            furSpeed.v += ((goal.v - fur.v) * 260 - furSpeed.v * 13) * h; fur.v += furSpeed.v * h
            swingSpeed += (isHeld && !isFlying ? -swing * 60 - swingSpeed * 3.4 : -swing * 120 - swingSpeed * 9) * h
            swing = min(0.7, max(-0.7, swing + swingSpeed * h))
            guard !isHeld, height > 0 || heightSpeed > 0 else { continue }
            heightSpeed -= SRPetFlight.gravity(floats: isLight) * h
            height += heightSpeed * h
            if height <= 0 { stretchSpeed += heightSpeed * 0.22; height = 0; heightSpeed = 0 }
        }
        if isResting { stretch = 0; shear = 0; stretchSpeed = 0; shearSpeed = 0; fur = (0, 0); furSpeed = (0, 0); swing = 0; swingSpeed = 0 }
    }

    // MARK: 样子

    /// 图上 (x, y) 那一点现在在哪。先被手指带歪，再压扁拉高、往上越弯越多，最后绕着被拎住的地方晃。
    func place(x: Double, y: Double) -> (x: Double, y: Double) {
        let near = exp(-((x - touch.u) * (x - touch.u) + (y - touch.v) * (y - touch.v)) / 0.1), up = min(1.1, max(0, y + 0.02))
        let a = (x + fur.u * near) * scaleX + tilt * up * up, b = (y + fur.v * near * min(1, up * 2)) * scaleY
        guard swing != 0 else { return (a, b) }
        let top = 0.82, s = sin(swing), c = cos(swing)
        return (a * c - b * s + s * top, a * s + b * c + top * (1 - c))
    }

    static func == (a: Self, b: Self) -> Bool {
        a.height == b.height && a.stretch == b.stretch && a.shear == b.shear && a.touch == b.touch && a.fur == b.fur && a.swing == b.swing && a.isHeld == b.isHeld && a.isFlying == b.isFlying && a.isLight == b.isLight && a.gaze == b.gaze && a.isPressed == b.isPressed
            && a.heightSpeed == b.heightSpeed && a.stretchSpeed == b.stretchSpeed && a.shearSpeed == b.shearSpeed && a.furSpeed == b.furSpeed && a.swingSpeed == b.swingSpeed
    }
}

/// 一格图铺成 14×14 的网，网上每一点跟着身子挪。从左下往右上数，和 SpriteKit 的顺序一样；数是一格图里的比例。
enum SRPetMesh {
    static let count = 14
    static func points(_ body: SRPetBody, flipped: Bool = false) -> [SIMD2<Float>] {
        let high = SRPetPlace.cellHeight, wide = high * SRPetPlace.cellAspect, foot = high * SRPetPlace.foot, turn = flipped ? -1.0 : 1.0
        var out: [SIMD2<Float>] = []
        out.reserveCapacity((count + 1) * (count + 1))
        for j in 0...count {
            for i in 0...count {
                let x = (Double(i) / Double(count) - 0.5) * wide, y = Double(j) / Double(count) * high - foot
                let p = body.place(x: x * turn, y: y)   // 翻过来画的图，位移也要翻
                out.append(SIMD2(Float(p.x * turn / wide + 0.5), Float((p.y + foot) / high)))
            }
        }
        return out
    }
    static let rest: [SIMD2<Float>] = points(SRPetBody())
}

/// 摸下来的毛、落地扬的灰：一团软的，散开、变淡，0.6 秒没。
struct SRPetPuffs: Equatable, Sendable {
    struct One: Equatable, Sendable { var x: Double, y: Double, distance: Double, vx: Double, vy: Double, vd: Double, age: Double, size: Double, color: String }
    static let life = 0.6, limit = 24
    private(set) var all: [One] = []
    var isEmpty: Bool { all.isEmpty }

    /// height 是从多高的地方飞出来；摸下来的毛小一半。
    mutating func add(_ count: Int, at spot: DGGround, height: Double, small: Bool, color: String, using random: inout some RandomNumberGenerator) {
        for _ in 0..<max(0, count) {
            all.append(One(x: spot.x + .random(in: -0.75...0.75, using: &random), y: height + 0.3, distance: spot.distance + .random(in: -0.5...0.5, using: &random),
                           vx: .random(in: -2.5...2.5, using: &random), vy: .random(in: 1.5...3.9, using: &random), vd: .random(in: -2...2, using: &random), age: 0, size: small ? 0.5 : 1, color: color))
        }
        if all.count > Self.limit { all.removeFirst(all.count - Self.limit) }
    }
    mutating func step(_ dt: Double) {
        guard dt.isFinite, dt > 0, !all.isEmpty else { return }
        for i in all.indices {
            all[i].age += dt; all[i].vy -= 7 * dt
            all[i].x += all[i].vx * dt; all[i].y = max(0.2, all[i].y + all[i].vy * dt); all[i].distance += all[i].vd * dt
        }
        all.removeAll { $0.age > Self.life }
    }
    /// 在屏幕哪里、多宽、多浓。
    static func look(_ one: One, camera: DGCamera) -> (x: Double, y: Double, width: Double, alpha: Double) {
        let p = camera.project(DGGround(distance: one.distance, x: one.x), height: one.y)
        return (p.x, p.y, (0.8 + one.age * 2.6) * one.size * p.scale, min(1, max(0, 0.7 - one.age * 1.2)))
    }
}

/// 从一处走到另一处。先提速，快到了慢下来，到了停。
struct SRPetWalk: Sendable {
    private(set) var spot: DGGround
    private(set) var clip = DGPetClip.idle
    /// 侧着走和回头走的图只有朝左的，往右就翻过来。
    private(set) var isFlipped = false
    private(set) var speed = 0.0
    private(set) var target: DGGround?
    private var limit = 0.0, heldFor = 1.0, left = 0.0, isHoming = false

    init(at spot: DGGround) { self.spot = spot }
    var isWalking: Bool { target != nil }
    /// 脚迈多快只看走多快，和地面用同一个步子，每秒 8 个单位以内脚不打滑；再快就是跑，腿最多放到 2.4 倍。
    var rate: Double { min(2.4, max(0.5, SRGroundScroll.rate(forSpeed: speed))) }

    /// 走回家和网页一步步对上：每秒 max(20, 离家 × 2.6)，越近越慢，没有起步。
    mutating func goHome(to spot: DGGround) { go(to: spot, speed: 40); isHoming = target != nil }

    mutating func go(to spot: DGGround, speed: Double) {
        guard spot.x.isFinite, spot.distance.isFinite, speed > 0 else { return }
        slide = nil
        if target == nil { heldFor = 1 }
        target = spot; limit = min(40, speed); isHoming = false
    }
    mutating func jump(to spot: DGGround) { self = SRPetWalk(at: spot) }

    /// 较量里换位置：越远越快地滑过去，不迈步，动作照旧。网页一帧挪 dt × quick × (1 + 还差多远)。
    private(set) var slide: (to: DGGround, quick: Double)?
    mutating func slide(to spot: DGGround, quick: Double) {
        guard spot.x.isFinite, spot.distance.isFinite, quick > 0 else { return }
        self = SRPetWalk(at: self.spot); slide = (spot, quick)
    }
    mutating func stepSlide(_ dt: Double) {
        guard let s = slide, dt.isFinite, dt > 0 else { return }
        let away = s.to.distance - spot.distance, side = s.to.x - spot.x, d = hypot(away, side)
        if d <= 0.02 { slide = nil; return }
        let move = min(d, min(dt, 0.05) * s.quick * (1 + d))
        spot.distance += away / d * move; spot.x += side / d * move
    }

    mutating func step(_ dt: Double) {
        guard dt.isFinite, dt > 0, target != nil else { return }
        left += min(dt, 0.25)
        let h = 1 / 240.0
        while left >= h - 1e-12, let goal = target {
            left -= h; heldFor += h
            let away = goal.distance - spot.distance, side = goal.x - spot.x, d = hypot(away, side)
            if isHoming { speed = max(20, d * 2.6) } else { speed += (min(limit, d * 3.4 + 1) - speed) * (1 - exp(-h * 7)) }
            if d < 0.25 { spot = goal; target = nil; speed = 0; clip = .idle; isFlipped = false; left = 0; return }
            let move = min(d, speed * h)
            spot.distance += away / d * move; spot.x += side / d * move
            guard heldFor > 0.17 else { continue }   // 方向在边上来回时不闪
            let (next, flip) = Self.facing(away: away, side: side)
            if next != clip || flip != isFlipped { clip = next; isFlipped = flip; heldFor = 0 }
        }
    }

    /// 往哪走就用哪张：背对着走远、斜着走远、横着、斜着走近、正对着走近。
    static func facing(away: Double, side: Double) -> (DGPetClip, Bool) {
        let degrees = abs(atan2(side, away)) * 180 / .pi, right = side > 0
        switch degrees {
        case ..<24: return (.walkb, false)
        case ..<66: return (.walkq, right)
        case ..<112: return (.walks, right)
        case ..<154: return (right ? .walkr : .walk, false)
        default: return (.walkf, false)
        }
    }
}

/// 解好的图最多留两张：正在用的，和叠化时退下去的那张。一张整图能有十几兆，留多了就爆。
struct SRPetCache: Equatable, Sendable {
    static let limit = 2, budget = 40_000_000
    private(set) var pet: DGPet
    /// 最近用的排最后。
    private(set) var held: [DGPetClip] = []
    private let cellBytes: Int

    /// cell 是一格多大。
    init(pet: DGPet, cellWidth: Int = 360, cellHeight: Int = 381) { self.pet = pet; cellBytes = cellWidth * cellHeight * 4 }

    var bytes: Int { held.reduce(0) { $0 + size($1) } }
    func size(_ clip: DGPetClip) -> Int { let s = SRPetSheet.info(clip); return s.rows * SRPetSheet.columns * cellBytes }

    mutating func want(_ clip: DGPetClip) -> (load: DGPetClip?, evict: [DGPetClip]) {
        if let i = held.firstIndex(of: clip) { held.append(held.remove(at: i)); return (nil, []) }
        held.append(clip)
        var out: [DGPetClip] = []
        while held.count > Self.limit || held.count > 1 && bytes > Self.budget { out.append(held.removeFirst()) }
        return (clip, out)
    }
    /// 收到内存警告：只留正在用的。
    mutating func trim() -> [DGPetClip] { let out = Array(held.dropLast()); held = held.suffix(1); return out }
    /// 换宠物：旧的全放掉。
    mutating func change(to pet: DGPet) -> [DGPetClip] {
        guard pet != self.pet else { return [] }
        let out = held
        self.pet = pet; held = []
        return out
    }
}

/// 一句话在气泡里怎么断：放得下就一行；放不下先在「！？。」后面断；没有就别让末一行只剩一两个字。
extension SRPetWords {
    static func width(_ text: some StringProtocol) -> Double { text.unicodeScalars.reduce(0) { $0 + ($1.value > 0x2E7F || $1.value == 0x2026 ? 1 : 0.55) } }

    /// room 是一行放得下几个字。
    static func fold(_ text: String, room: Double) -> String {
        let all = Array(text)
        guard room >= 4, !text.contains("\n"), width(text) > room else { return text }
        let ends = all.indices.dropLast().filter { "！？。…!?".contains(all[$0]) && !"！？。…!?」』”）".contains(all[$0 + 1]) }
        func longer(_ i: Int) -> Double { max(width(String(all[...i])), width(String(all[(i + 1)...]))) }
        if let i = ends.min(by: { longer($0) < longer($1) }), longer(i) <= room { return String(all[...i]) + "\n" + String(all[(i + 1)...]) }
        guard width(text) <= room * 2, width(text) - room.rounded(.down) <= 2 else { return text }
        let half = all.count / 2, near = all.indices.dropLast(2).filter { $0 >= 1 && longer($0) <= room && !"，。！？、：；…」』”）,.!?".contains(all[$0 + 1]) }
        guard let i = near.min(by: { (all[$0] == "，" ? 0 : 4) + abs($0 + 1 - half) < (all[$1] == "，" ? 0 : 4) + abs($1 + 1 - half) }) else { return text }
        return String(all[...i]) + "\n" + String(all[(i + 1)...])
    }
}

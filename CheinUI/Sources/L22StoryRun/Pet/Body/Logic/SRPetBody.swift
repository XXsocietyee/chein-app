import Foundation

/// 软身子：压扁、拉高、歪、跳，都是弹簧。里面按固定小步走，和帧率无关。
struct SRPetBody: Equatable, Sendable {
    /// 离地多高，和场景同一个单位。
    private(set) var height = 0.0
    private(set) var stretch = 0.0, shear = 0.0
    private var heightSpeed = 0.0, stretchSpeed = 0.0, shearSpeed = 0.0, left = 0.0

    var scaleY: Double { 1 + min(0.35, max(-0.4, stretch)) }
    var scaleX: Double { 1 - min(0.35, max(-0.4, stretch)) * 0.7 }
    /// 头顶往旁边歪多少，按身高的比例。
    var tilt: Double { min(0.6, max(-0.6, shear)) }
    var isResting: Bool { height == 0 && heightSpeed == 0 && abs(stretch) + abs(shear) < 0.002 && abs(stretchSpeed) + abs(shearSpeed) < 0.02 }

    mutating func hop(_ amount: Double) {
        guard amount.isFinite else { return }
        stretchSpeed += 2.2
        if height < 1.2 { heightSpeed = 8 + min(4, max(0, amount)) * 1.7 }   // 已经在半空就不再往上加，连点不会飞走
    }
    mutating func squash(_ amount: Double) { if amount.isFinite { stretchSpeed = min(14, max(-14, stretchSpeed + amount)) } }
    mutating func lean(_ amount: Double) { if amount.isFinite { shearSpeed += min(6, max(-6, amount)) * 2.4 } }
    /// 减弱动态，或者换了一屏：立刻站好。
    mutating func settle() { self = SRPetBody() }

    mutating func step(_ dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        left += min(dt, 0.25)
        let h = 1 / 240.0
        while left >= h - 1e-12 {
            left -= h
            shearSpeed += (-shear * 150 - shearSpeed * 8) * h; shear += shearSpeed * h
            stretchSpeed += (-stretch * 210 - stretchSpeed * 11) * h; stretch += stretchSpeed * h
            guard height > 0 || heightSpeed > 0 else { continue }
            heightSpeed -= 34 * h
            height += heightSpeed * h
            if height <= 0 { stretchSpeed += heightSpeed * 0.22; height = 0; heightSpeed = 0 }
        }
        if isResting { stretch = 0; shear = 0; stretchSpeed = 0; shearSpeed = 0 }
    }
}

/// 从一处走到另一处。先提速，快到了慢下来，到了停。
struct SRPetWalk: Equatable, Sendable {
    private(set) var spot: DGGround
    private(set) var clip = DGPetClip.idle
    /// 侧着走和回头走的图只有朝左的，往右就翻过来。
    private(set) var isFlipped = false
    private(set) var speed = 0.0
    private(set) var target: DGGround?
    private var limit = 0.0, heldFor = 1.0, left = 0.0

    init(at spot: DGGround) { self.spot = spot }
    var isWalking: Bool { target != nil }
    /// 脚迈多快只看走多快，和地面用同一个步子，每秒 8 个单位以内脚不打滑；再快就是跑，腿最多放到 2.4 倍。
    var rate: Double { min(2.4, max(0.5, SRGroundScroll.rate(forSpeed: speed))) }

    mutating func go(to spot: DGGround, speed: Double) {
        guard spot.x.isFinite, spot.distance.isFinite, speed > 0 else { return }
        if target == nil { heldFor = 1 }
        target = spot; limit = min(40, speed)
    }
    mutating func jump(to spot: DGGround) { self = SRPetWalk(at: spot) }

    mutating func step(_ dt: Double) {
        guard dt.isFinite, dt > 0, target != nil else { return }
        left += min(dt, 0.25)
        let h = 1 / 240.0
        while left >= h - 1e-12, let goal = target {
            left -= h; heldFor += h
            let away = goal.distance - spot.distance, side = goal.x - spot.x, d = hypot(away, side)
            speed += (min(limit, d * 3.4 + 1) - speed) * (1 - exp(-h * 7))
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

import Foundation

/// 地上砸出来的一圈波。born 是秒，和画面用同一个钟（CACurrentMediaTime）。
public struct SRGroundRipple: Equatable, Sendable {
    public var spot: DGGround, strength: Double, born: Double
    public init(spot: DGGround, strength: Double, born: Double) { self.spot = spot; self.strength = strength; self.born = born }

    /// 骰子落地那一下有多快，决定波有多亮；太轻就没有波。
    public static func strength(fallSpeed: Double) -> Double? { fallSpeed > 2.5 ? min(1, max(0.25, fallSpeed / 24)) : nil }
    /// 0 刚砸下去，1 散完了。
    public func age(now: Double) -> Double { max(0, now - born) * 0.95 }
}

/// 地面要知道的光：骰子在哪、宠物在哪、刚砸了哪几下。
public struct SRGroundLight: Equatable, Sendable {
    public var die: DGGround?, pet: DGGround
    /// 骰子在画面上有多亮；nil 用这一格量好的数。
    public var dieLuminance: Double?
    /// 骰子还拎在手里时不垫脚下那一摊。
    public var dieRests = true
    /// 输赢那一下暗场，纸本远处的城跟着暗下去多少。
    public var townDim = 0.0
    /// 宠物模式里空中飘的尘和雪。掷骰时没有。
    public var air = false
    /// 远处宠物那颗：在哪、半径几个单位、自己多亮（0…1）。没有就是 nil。只有铺了场景图的地用它。
    public private(set) var rival: Lamp?
    public struct Lamp: Equatable, Sendable {
        public var spot: DGGround, size: Double, shine: Double
        public init(spot: DGGround, size: Double, shine: Double) { self.spot = spot; self.size = size; self.shine = shine }
    }
    public private(set) var ripples: [SRGroundRipple] = []

    public init(die: DGGround? = DGGround(distance: 14.1, x: 0), pet: DGGround = DGGround(distance: 39, x: -2.5), dieLuminance: Double? = nil, air: Bool = false) {
        self.die = die; self.pet = pet; self.dieLuminance = dieLuminance; self.air = air
    }

    /// 它肚子里的光一直在轻轻地呼吸。差得不多就不改，免得整块地跟着一直重画；真亮了、真灭了才换。
    public mutating func shine(rival next: Lamp?) {
        guard var next, next.size > 0.01 else { rival = nil; return }
        next.shine = min(1, max(0, next.shine))
        if let now = rival, next.shine > 0.02 || now.shine == 0, abs(now.shine - next.shine) < 0.12 { next.shine = now.shine }
        if next.shine <= 0.02 { next.shine = 0 }
        rival = next
    }

    /// 同时最多四圈，再多就顶掉最早的。
    public mutating func ripple(_ ripple: SRGroundRipple) {
        ripples.append(ripple)
        if ripples.count > 4 { ripples.removeFirst(ripples.count - 4) }
    }

    /// 落一下只出一圈：同一刻砸出来的几圈只留头一圈。场景图上用。
    public var rings: [SRGroundRipple] { ripples.enumerated().filter { i, r in !ripples[..<i].contains { $0.born == r.born } }.map(\.element) }

    /// 末世那一页拍到地上，溅两圈。
    public mutating func pageLanded(now: Double) {
        ripple(SRGroundRipple(spot: DGGround(distance: 28, x: 0), strength: 1, born: now))
        ripple(SRGroundRipple(spot: DGGround(distance: 34, x: -3), strength: 0.6, born: now))
    }
}

/// 光跟着骰子走，慢半拍，不是贴死的。和帧率无关。
public struct SRGroundFollow: Equatable, Sendable {
    public var x: Double, distance: Double, patch: Double
    public init(x: Double = 0, distance: Double = 29, patch: Double = 0) { self.x = x; self.distance = distance; self.patch = patch }

    /// 返回 true 是还在挪，要接着画。
    public mutating func step(_ dt: Double, die: DGGround?, patch target: Double) -> Bool {
        let e = 1 - exp(-max(0, dt) * 6), goal = die ?? DGGround(distance: distance, x: x)
        x += (goal.x - x) * e; distance += (goal.distance - distance) * e; patch += (target - patch) * e
        if abs(goal.x - x) < 0.005, abs(goal.distance - distance) < 0.005, abs(target - patch) < 0.002 {
            x = goal.x; distance = goal.distance; patch = target
            return false
        }
        return true
    }
}

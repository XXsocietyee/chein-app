import Foundation

/// 小游戏里跟着输赢冒出来的那些：脚下荡一圈、扬一团、溅水花、东西一缩。
enum SRPetPlayEffect: Equatable, Sendable {
    enum Dust: String, Sendable { case ground, water }
    /// 东西一颤，脚下扩一大圈。
    case shock
    case bump
    case puff(DGGround, height: Double, count: Int, dust: Dust)

    /// 规则走了一步，前后一比就知道刚才发生了什么。规则不用为画面多写一个字。
    static func between(_ old: any SRPetModeRound, _ new: any SRPetModeRound) -> [SRPetPlayEffect] {
        if let a = old as? SRPetModeStrike, let b = new as? SRPetModeStrike { return b.hits > a.hits ? [.shock] : [] }
        if let a = old as? SRPetModeFit, let b = new as? SRPetModeFit { return b.done > a.done ? [.shock] : [] }
        if let a = old as? SRPetModeD20, let b = new as? SRPetModeD20 {
            var out = bounced(a.die, b.die, b.items.first?.spot ?? b.start)
            if b.ring > a.ring + 0.5 { out.append(.shock) }
            return out
        }
        if let a = old as? SRPetModeToss, let b = new as? SRPetModeToss, let f = a.flight, b.flight == nil {
            let isIn = b.landed > a.landed, puff = SRPetPlayEffect.puff(DGGround(distance: a.far, x: f.side), height: isIn ? mouth(a.source) * 0.95 : 0.3, count: 3, dust: .ground)
            return isIn ? [.bump, puff] : [puff]
        }
        if let a = old as? SRPetModeCatch, let b = new as? SRPetModeCatch {
            let left = Set(b.falling.filter(\.isDrop).map(\.x0)), me = b.base.pet.x
            return a.falling.filter { $0.isDrop && !left.contains($0.x0) }.map { q in
                let hit = abs(q.x - me) < min(2.1, a.limit * 0.48)   // 在它头顶上的，一定先砸着它
                return .puff(DGGround(distance: a.far - 0.4, x: q.x), height: hit ? 4 : 0.3, count: hit ? 4 : 2, dust: .water)
            }
        }
        if let a = old as? SRPetModeDice, let b = new as? SRPetModeDice { return bounced(a.die, b.die, DGGround(distance: b.base.board.far(0.72), x: 0)) }
        return []
    }
    static func mouth(_ prop: SRPetModeProp) -> Double { (prop.size.mouth ?? prop.size.height * 0.7) * prop.size.scale }
    static func bounced(_ a: SRPetModeDie, _ b: SRPetModeDie, _ at: DGGround) -> [SRPetPlayEffect] {
        b.age < SRPetModeDie.length && b.age > a.age && SRPetPlayDie.bounces(b.age) > SRPetPlayDie.bounces(a.age) ? [.puff(at, height: 0.3, count: 1, dust: .ground)] : []
    }
}

/// 一团灰。飘起来，落下去，0.6 秒散完。
struct SRPetPlayPuff: Equatable, Sendable {
    var spot: DGGround, height: Double, side: Double, away: Double, rise: Double, small: Bool, dust: SRPetPlayEffect.Dust, age = 0.0
    var isOver: Bool { age > 0.6 }
    var size: Double { (0.8 + age * 2.6) * (small ? 0.5 : 1) }
    var alpha: Double { min(1, max(0, 0.7 - age * 1.2)) }
    mutating func step(_ dt: Double) {
        age += dt; rise -= 7 * dt
        spot.x += side * dt; spot.distance += away * dt; height = max(0.2, height + rise * dt)
    }
    static func make(_ e: SRPetPlayEffect, using random: inout DGRandom) -> [SRPetPlayPuff] {
        guard case .puff(let spot, let height, let count, let dust) = e else { return [] }
        return (0..<count).map { _ in
            func r(_ k: Double) -> Double { (Double.random(in: 0..<1, using: &random) - 0.5) * k }
            return SRPetPlayPuff(spot: DGGround(distance: spot.distance + r(1), x: spot.x + r(1.5)), height: height, side: r(5), away: r(4), rise: 2.7 + r(2.4), small: height > 1, dust: dust)
        }
    }
}

/// 立在地上的大字：从地上弹起来，用完了往后倒。
struct SRPetPlayWord: Equatable, Sendable {
    var text: String, spot: DGGround, scale: Double, glow: Double
    private(set) var angle = 0.0, speed = 0.0, isDown = false, age = 0.0
    init(_ text: String, _ spot: DGGround, scale: Double, glow: Double) { self.text = text; self.spot = spot; self.scale = scale; self.glow = glow }
    /// 高剩几成：1 是立直了。
    var tall: Double { max(0, min(1, sin(angle))) }
    var isOver: Bool { isDown && (angle <= 0.02 || age > 0.7) }
    mutating func fall(_ v: Double) { guard !isDown else { return }; isDown = true; speed = v; age = 0 }
    mutating func step(_ dt: Double, still: Bool) {
        age += dt
        if still { angle = isDown ? 0 : .pi / 2; return }
        if isDown { speed -= (26 * cos(angle) + 5) * dt; angle = max(0, angle + speed * dt) } else {
            speed += ((.pi / 2 - angle) * 90 - speed * 11) * dt; angle = min(2, max(0, angle + speed * dt))
        }
    }
}
/// 台上现在有哪几个大字。规则只说该有哪几个，起来和倒下归这里。
struct SRPetPlayWords: Equatable, Sendable {
    private(set) var all: [SRPetPlayWord] = []
    mutating func sync(_ items: [SRPetModeItem], push: Double) {
        var seen: Set<Int> = []
        for item in items {
            guard case .word(let text) = item.art else { continue }
            let key = Int((item.spot.x * 10).rounded())
            if let i = all.indices.first(where: { !all[$0].isDown && all[$0].text == text && Int((all[$0].spot.x * 10).rounded()) == key }) {
                all[i].spot = item.spot; all[i].scale = max(all[i].scale, item.scale); all[i].glow = item.glow; seen.insert(i)
            } else { all.append(SRPetPlayWord(text, item.spot, scale: item.scale, glow: item.glow)); seen.insert(all.count - 1) }
        }
        for i in all.indices where !seen.contains(i) { all[i].fall(push) }
    }
    mutating func step(_ dt: Double, still: Bool) {
        for i in all.indices { all[i].step(dt, still: still) }
        all.removeAll { $0.isOver }
    }
}

/// 长短条亮的那一下胀大，再慢慢缩回去。
struct SRPetPlayDashes: Equatable, Sendable {
    private(set) var size: [Double] = []
    private var glow: [Double] = []
    init() {}
    mutating func step(_ dt: Double, glow now: [Double]) {
        if now.count != glow.count { size = now.map { _ in 1 }; glow = now.map { _ in 0 } }
        for i in now.indices {
            size[i] += (1 - size[i]) * min(1, dt * 9)
            if now[i] > glow[i] { size[i] = 1.35 }
        }
        glow = now
    }
}

/// 赢了：随身那张纸从远处飞到眼前，0.85 秒盖上章，往后顿一下。
enum SRPetPlayStamp {
    static let hit = 0.85, fly = 0.55
    static func pose(_ t: Double) -> (distance: Double, height: Double, scale: Double, angle: Double, isMarked: Bool) {
        let u = min(1, max(0, t / fly)), e = 1 - pow(1 - u, 3), b = t >= hit ? exp(-(t - hit) * 9) : 0
        return (12 - 3 * e, 4.2 + 3.3 * e, (0.8 + 1.5 * e) * (1 - 0.1 * b), 0.05 + 0.12 * b, t >= hit)
    }
    /// 飞过来的纸最宽不出屏：窄屏上按比例收小。
    static func fit(width: Double, camera: DGCamera) -> Double {
        let k = camera.scale(at: 9) * 2.3 * width
        return min(1, (camera.width - 40) / max(1, k))
    }
}

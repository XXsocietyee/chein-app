import Foundation

/// 手指在宠物身上：点哪儿、摸、拎起来、扔出去。u 是离它中间多远，v 是从脚往上多高，都按身高算。
public struct SRPetModeHand: Equatable, Sendable {
    public enum Zone: String, Sendable { case head, belly, foot }
    public enum Act: Equatable, Sendable {
        case tap(Zone, times: Int, right: Bool), rubBegan, rubbed, rubPurr, rubEnded, lifted
        /// 横着、往远处、往上各多快，单位每秒。
        case dropped(side: Double, away: Double, up: Double)
    }
    static let holdToLift = 0.33, still = 10.0
    private struct Track: Equatable, Sendable { var x: Double, y: Double, at: Double }
    private var began: Track?, last = Track(x: 0, y: 0, at: 0), moved = 0.0, rub = 0.0, nextRub = 200.0, isRubbing = false, hasPurred = false
    private var trail: [Track] = [], times = 0, tappedAt = -9.0
    public private(set) var isLifted = false
    public var isDown: Bool { began != nil }
    public var point: (x: Double, y: Double) { (last.x, last.y) }
    public init() {}

    public mutating func down(_ x: Double, _ y: Double, now: Double) {
        let t = Track(x: x, y: y, at: now)
        began = t; last = t; moved = 0; rub = 0; nextRub = 200; isRubbing = false; hasPurred = false; isLifted = false; trail = [t]
    }
    /// inside：手指还在它身上。
    public mutating func move(_ x: Double, _ y: Double, inside: Bool, now: Double) -> [Act] {
        guard let b = began else { return [] }
        let t = Track(x: x, y: y, at: now), d = hypot(x - last.x, y - last.y)
        moved = max(moved, hypot(x - b.x, y - b.y)); last = t; trail.append(t); if trail.count > 6 { trail.removeFirst() }
        guard !isLifted, inside else { return [] }
        rub += d
        var out: [Act] = []
        if rub > 90, !isRubbing { isRubbing = true; out.append(.rubBegan) }
        if rub > nextRub { nextRub = rub + 150; out.append(.rubbed) }
        if rub > 620, !hasPurred { hasPurred = true; out.append(.rubPurr) }
        return out
    }
    /// 按住不动一会儿就拎起来了。
    public mutating func hold(now: Double) -> [Act] {
        guard let b = began, !isLifted, !isRubbing, moved < Self.still, now - b.at > Self.holdToLift else { return [] }
        isLifted = true
        return [.lifted]
    }
    /// scale：它站的地方一个单位有几个点。
    public mutating func up(u: Double, v: Double, scale: Double, now: Double) -> [Act] {
        guard began != nil else { return [] }
        defer { began = nil; isLifted = false; isRubbing = false }
        if isLifted, let a = trail.first, let b = trail.last {
            let t = max(0.03, b.at - a.at), side = (b.x - a.x) / t / max(1, scale), up = -(b.y - a.y) / t / max(1, scale)
            return [.dropped(side: min(14, max(-14, side)), away: min(26, max(0, up * 0.9)), up: min(22, max(-4, up * 0.7)))]
        }
        if isRubbing { return [.rubEnded] }
        guard moved < 12 else { return [] }
        times = now - tappedAt < 1.6 ? times + 1 : 1; tappedAt = now
        return [.tap(v > 0.74 ? .head : v < 0.2 ? .foot : .belly, times: times, right: u > 0)]
    }
    public mutating func cancel() -> [Act] {
        let was = isLifted
        began = nil; isLifted = false; isRubbing = false
        return was ? [.dropped(side: 0, away: 0, up: 0)] : []
    }
    /// 肚子被戳：第一下、第二三下、再戳就不理你。
    public static func topic(_ zone: Zone, times: Int) -> SRPetModeTopic {
        switch zone { case .head: .head; case .foot: .foot; case .belly: times <= 1 ? .poke : times < 4 ? .again : .lots }
    }
}

/// 被扔出去的宠物，和抛出去的球：各走各的抛物线。
public struct SRPetModeFlight: Equatable, Sendable {
    public private(set) var spot: DGGround, height: Double, peak: Double
    private var side: Double, away: Double, up: Double
    private let gravity: Double
    /// 星尘里轻，落得慢。
    public init(from spot: DGGround, height: Double, side: Double, away: Double, up: Double, floats: Bool) {
        self.spot = spot; self.height = height; peak = height; self.side = side; self.away = away; self.up = up; gravity = floats ? 18 : 34
    }
    /// 返回 true：落地了。
    public mutating func step(_ dt: Double) -> Bool {
        spot.x += side * dt; spot.distance = min(60, max(6, spot.distance + away * dt))
        up -= gravity * dt; height += up * dt; peak = max(peak, height)
        guard height <= 0 else { return false }
        height = 0
        return true
    }
    /// 落下来说什么：摔重了、飞远了、站稳了。
    public static func landing(peak: Double, fromHome: Double) -> SRPetModeTopic { peak > 6 && fromHome <= 5 ? .drop : fromHome > 5 ? .fly : .land }
}

public struct SRPetModeBall: Equatable, Sendable {
    public static let radius = 0.62
    public private(set) var spot = DGGround(distance: 7, x: 0), height = 3.4, turn = 0.0
    private var side: Double, away: Double, up: Double
    private let gravity: Double
    /// 手指甩多快，点每毫秒。
    public init(side vx: Double, up vy: Double, floats: Bool) {
        let s = min(2.6, max(0.3, vy)), x = min(1.4, max(-1.4, vx))
        away = 13 + s * 11; side = x * 6; up = 8 + s * 3.4; gravity = floats ? 9 : 26
    }
    /// 返回砸地多重，没砸是 0。
    public mutating func step(_ dt: Double) -> Double {
        up -= gravity * dt
        spot.distance = min(90, spot.distance + away * dt); spot.x += side * dt; height += up * dt; turn += dt * 7
        guard height < Self.radius else { return 0 }
        height = Self.radius
        let hit = up < -3 ? -up : 0
        up = abs(up) > 3 ? -up * 0.5 : 0; side *= 0.7; away *= 0.7
        return hit
    }
    /// 甩得够不够算扔：点一下也算。
    public static func isThrow(tapped: Bool, rise: Double) -> Bool { tapped || rise > 40 }
}

/// 故事页右下角那只：读到哪、手停了多久、离下一站多远，它就做什么。
public struct SRPetModeCorner: Equatable, Sendable {
    public struct Pose: Equatable, Sendable { public var clip: DGPetClip, seconds: Double?, topic: SRPetModeTopic? }
    public static let width = 150.0, height = 159.0, scale = 0.9, right = -6.0, bottom = 10.0, sleepAfter = 22.0, walkFor = 0.42, swipe = 26.0
    private var scrolledAt = -99.0, quietSince: Double, said: Set<String> = [], isAsleep = false, busyUntil = -1.0
    public init(now: Double) { quietSince = now }
    public mutating func scrolled(now: Double) { scrolledAt = now; quietSince = now }
    /// 碰了一下屏幕。睡着的会醒，返回该说的话题。
    public mutating func touched(now: Double) -> SRPetModeTopic? { quietSince = now; defer { isAsleep = false }; return isAsleep ? .wake : nil }
    /// 从宠物那一面回来：说过的还算说过，别的从头数。
    public func rested(now: Double) -> SRPetModeCorner { var next = SRPetModeCorner(now: now); next.said = said; return next }
    /// 正在做一个有时长的动作，先别换。
    public mutating func busy(until: Double) { busyUntil = until }
    /// stop 是第几站，每一站各说一次。收着、安静的站返回 nil。
    public mutating func tick(now: Double, stop: Int, metersLeft: Int?, metersTotal: Int?, isTucked: Bool, isQuiet: Bool) -> Pose? {
        guard !isTucked, !isQuiet, now >= busyUntil else { return nil }
        if let m = metersLeft {
            if m <= 20 { if said.insert("\(stop)c").inserted { return act(.cheer, 1.9, .here, now) } }
            else if m <= 90 { if said.insert("\(stop)b").inserted { return act(.sniff, 3.2, .near, now) } }
            else if let total = metersTotal, Double(m) < Double(total) * 0.5, said.insert("\(stop)a").inserted { return act(.talk, 1.9, .walk, now) }
        }
        if now - scrolledAt < Self.walkFor { isAsleep = false; return Pose(clip: .walk, seconds: nil, topic: nil) }
        if now - quietSince > Self.sleepAfter { isAsleep = true; return Pose(clip: .sleep, seconds: nil, topic: nil) }
        return Pose(clip: metersLeft.map { $0 <= 90 && $0 > 20 } ?? false ? .sniff : .idle, seconds: nil, topic: nil)
    }
    private mutating func act(_ clip: DGPetClip, _ seconds: Double, _ topic: SRPetModeTopic, _ now: Double) -> Pose { busyUntil = now + seconds; isAsleep = false; return Pose(clip: clip, seconds: seconds, topic: topic) }
    /// 横着划过多少算收起来、叫出来。
    public static func swiped(_ dx: Double) -> Bool? { abs(dx) > swipe ? dx > 0 : nil }
}

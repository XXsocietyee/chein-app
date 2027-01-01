import Foundation

/// 掷骰收场：台上那只从它站的地方走到右下角、变小，到了就是右下角那只。一屏只有一只。数照网页 dice.js 的 hand。
struct SRPetModeHand: Equatable, Sendable {
    /// 台上那只的整张图在屏幕哪里；整屏多大。
    var from: SRPetPlace.Box, width: Double, height: Double
    /// 走多久、迈步多久、到了以后「收起」那个小箭头几秒淡进来。
    static let seconds = 0.62, step = 0.56, fold = 0.18

    /// 右下角那只的整张图站好以后在哪里。
    var rest: SRPetPlace.Box {
        let w = SRPetModeCorner.width * SRPetModeCorner.scale, h = SRPetModeCorner.height * SRPetModeCorner.scale
        return .init(x: width - SRPetModeCorner.right - w, y: height - SRPetModeCorner.bottom - h, width: w, height: h)
    }
    /// 一开始要把站好的那只放多大、挪多远，才和台上那只叠在一起。
    var start: (scaleX: Double, scaleY: Double, x: Double, y: Double) {
        let r = rest
        return (from.width / r.width, from.height / r.height, from.x + from.width / 2 - r.x - r.width / 2, from.y + from.height / 2 - r.y - r.height / 2)
    }
}

/// 故事页右下角那只：读到哪、手停了多久、离下一站多远，它就做什么。
public struct SRPetModeCorner: Equatable, Sendable {
    public struct Pose: Equatable, Sendable { public var clip: DGPetClip, seconds: Double?, topic: SRPetModeTopic? }
    public static let width = 150.0, height = 159.0, scale = 0.9, right = -6.0, bottom = 10.0, sleepAfter = 22.0, walkFor = 0.42
    private var scrolledAt = -99.0, quietSince: Double, said: Set<String> = [], isAsleep = false, busyUntil = -1.0
    public init(now: Double) { quietSince = now }
    public mutating func scrolled(now: Double) { scrolledAt = now; quietSince = now; isAsleep = false }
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
            if m <= SRPetModeMachine.arriveMeters { if said.insert("\(stop)c").inserted { return act(.cheer, 1.9, .here, now) } }
            else if m <= 90 { if said.insert("\(stop)b").inserted { return act(.sniff, 3.2, .near, now) } }
            else if let total = metersTotal, Double(m) < Double(total) * 0.5, said.insert("\(stop)a").inserted { return act(.talk, 1.9, .walk, now) }
        }
        if now - scrolledAt < Self.walkFor { isAsleep = false; return Pose(clip: .walk, seconds: nil, topic: nil) }
        if now - quietSince >= Self.sleepAfter { isAsleep = true; return Pose(clip: .sleep, seconds: nil, topic: nil) }
        return Pose(clip: metersLeft.map { $0 <= 90 && $0 > SRPetModeMachine.arriveMeters } ?? false ? .sniff : .idle, seconds: nil, topic: nil)
    }
    private mutating func act(_ clip: DGPetClip, _ seconds: Double, _ topic: SRPetModeTopic, _ now: Double) -> Pose { busyUntil = now + seconds; isAsleep = false; return Pose(clip: clip, seconds: seconds, topic: topic) }
    /// 横着划过多少算收起来、叫出来。多远算一把，和宠物本体用同一个数。
    public static func swiped(_ dx: Double) -> Bool? { abs(dx) > SRPetTouch.swipeReach ? dx > 0 : nil }
}

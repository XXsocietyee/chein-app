import Foundation

/// 没人碰它的时候：五秒后不时往前溜达一圈，闻一下再回来；四十秒就打瞌睡，碰一下才醒。
struct SRPetRoam: Equatable, Sendable {
    enum Act: Equatable, Sendable { case walk(to: DGGround, speed: Double), sniff(seconds: Double), sleep }
    static let wanderAfter = 5.0, sleepAfter = 40.0, chance = 0.12, sniffFor = 1.3
    private enum Step: Equatable, Sendable { case home, going, sniffing }
    private var step = Step.home, idleSince: Double, waitUntil = 0.0
    private(set) var isAsleep = false

    init(now: Double) { idleSince = now }

    /// 手碰到了：手里的事放下，从头数。返回 true：刚才睡着。
    mutating func touched(now: Double) -> Bool { defer { isAsleep = false; step = .home; idleSince = now }; return isAsleep }
    /// 正在做一个有时长的动作，做完再说。
    mutating func busy(until: Double) { waitUntil = max(waitUntil, until) }

    /// 每一帧问一次，手在它身上、飞着的时候不问。home 是它该站的地方。
    mutating func tick(now: Double, dt: Double, spot: DGGround, home: DGGround, isWalking: Bool, reduced: Bool, using random: inout some RandomNumberGenerator) -> Act? {
        guard now >= waitUntil, !isWalking else { return nil }
        switch step {
        case .going:
            step = .sniffing; waitUntil = now + Self.sniffFor
            return .sniff(seconds: Self.sniffFor)
        case .sniffing: step = .home
        case .home: break
        }
        let gap = hypot(spot.x - home.x, spot.distance - home.distance)
        if gap > 1.6 { return .walk(to: home, speed: max(20, gap * 2.6)) }
        guard !isAsleep else { return nil }
        if now - idleSince > Self.sleepAfter { isAsleep = true; return .sleep }
        guard !reduced, now - idleSince > Self.wanderAfter, Double.random(in: 0..<1, using: &random) < dt * Self.chance else { return nil }
        step = .going
        return .walk(to: DGGround(distance: home.distance + 3 + .random(in: 0..<12, using: &random), x: .random(in: -4.5..<4.5, using: &random)), speed: 24)
    }
}

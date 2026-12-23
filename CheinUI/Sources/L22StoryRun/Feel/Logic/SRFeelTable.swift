import Foundation

/// 一次震动：几下、每下多重多脆、多长。duration 0 是一下，大于 0 是连着震。
struct SRFeelPattern: Equatable, Sendable {
    struct Beat: Equatable, Sendable { var time: Double, intensity: Double, sharpness: Double, duration: Double }
    var beats: [Beat]
    init(_ beats: [(Double, Double, Double, Double)]) { self.beats = beats.map { Beat(time: $0.0, intensity: $0.1, sharpness: $0.2, duration: $0.3) } }
    var length: Double { beats.map { $0.time + max($0.duration, 0.02) }.max() ?? 0 }
    /// 一共多重：用来排轻重。
    var weight: Double { beats.reduce(0) { $0 + $1.intensity * (1 + $1.duration * 4) } }
}

/// 所有震动只在这一张表里定。网页的震动只有长短，这里按同一处换成轻重。
enum SRFeelTable {
    /// strength 0…1，只对力度会变的几种有用：骰子每磕一下、扔出去、球撞一下。
    static func pattern(_ name: DGFeel, strength: Double = 1) -> SRFeelPattern {
        let k = strength.isFinite ? min(1, max(0, strength)) : 1
        switch name {
        case .tap: return SRFeelPattern([(0, 0.35, 0.6, 0)])
        case .dieGrab: return SRFeelPattern([(0, 0.4, 0.5, 0)])
        case .dieShake: return SRFeelPattern([(0, 0.12 + 0.14 * k, 0.75, 0)])
        case .dieThrow: return SRFeelPattern([(0, 0.35 + 0.15 * k, 0.4, 0)])
        case .dieBounce: return SRFeelPattern([(0, 0.2 + 0.45 * k, 0.8 - 0.3 * k, 0)])
        case .dieSettle: return SRFeelPattern([(0, 0.8, 0.45, 0)])
        case .bonusIn: return SRFeelPattern([(0, 0.35, 0.7, 0)])
        case .bonusLeap: return SRFeelPattern([(0, 0.6, 0.5, 0), (0.05, 0.75, 0.6, 0)])
        case .win: return SRFeelPattern([(0, 0.8, 0.6, 0)])
        case .winLucky: return SRFeelPattern([(0, 0.5, 0.6, 0), (0.06, 0.65, 0.6, 0), (0.15, 0.9, 0.5, 0.09)])
        case .crit: return SRFeelPattern([(0, 0.8, 0.7, 0), (0.08, 0.6, 0.8, 0), (0.16, 0.8, 0.7, 0), (0.24, 0.65, 0.8, 0), (0.32, 1, 0.5, 0.24)])
        case .lose: return SRFeelPattern([(0, 0.45, 0.2, 0)])
        case .luckBurn: return SRFeelPattern((0..<6).map { (Double($0) * 0.07, 0.6 - Double($0) * 0.1, 0.35, 0) })
        case .heartLost: return SRFeelPattern([(0, 0.65, 0.15, 0), (0.06, 0.9, 0.1, 0.06)])
        case .lastHeart: return SRFeelPattern([(0, 0.6, 0.1, 0), (0.16, 0.45, 0.1, 0)])
        case .gain: return SRFeelPattern([(0, 0.55, 0.9, 0)])
        case .answerRight: return SRFeelPattern([(0, 0.4, 0.7, 0), (0.08, 0.7, 0.7, 0)])
        case .answerWrong: return SRFeelPattern([(0, 0.5, 0.25, 0), (0.07, 0.6, 0.2, 0)])
        case .petHop: return SRFeelPattern([(0, 0.3, 0.3, 0)])
        case .healKick: return SRFeelPattern([(0, 0.45, 0.4, 0)])
        case .healHit: return SRFeelPattern([(0, 0.25 + 0.4 * k, 0.65, 0)])
        case .healFull: return SRFeelPattern([(0, 0.5, 0.8, 0), (0.05, 0.75, 0.8, 0)])
        case .healDone: return SRFeelPattern([(0, 0.5, 0.7, 0), (0.08, 0.6, 0.7, 0), (0.16, 0.8, 0.6, 0)])
        }
    }

    /// 抢起来谁让谁。重要的不会被轻的挤掉。
    static func rank(_ name: DGFeel) -> Int {
        switch name {
        case .dieShake, .dieBounce, .petHop, .tap: 0
        case .dieGrab, .dieThrow, .bonusIn, .healKick, .healHit, .gain, .lastHeart: 1
        case .bonusLeap, .answerRight, .answerWrong, .luckBurn, .healFull, .lose: 2
        case .dieSettle, .win, .heartLost, .healDone: 3
        case .winLucky, .crit: 4
        }
    }
}

/// 该不该震。关了就一下都不震；太密的合成一下，重的先走。
struct SRFeelGate: Sendable {
    /// 同一种两下之间最少隔多久。磕碰和拎着抖最密，隔得也最短。
    static func gap(_ name: DGFeel) -> Double { SRFeelTable.rank(name) == 0 ? 0.05 : 0.08 }
    private var last: [DGFeel: Double] = [:], busy = (until: -1.0, rank: -1)

    mutating func allow(_ name: DGFeel, at now: Double, enabled: Bool) -> Bool {
        guard enabled, now.isFinite else { return false }
        if let before = last[name], now - before < Self.gap(name), now >= before { return false }
        let rank = SRFeelTable.rank(name)
        if now < busy.until, rank < busy.rank { return false }
        last[name] = now
        busy = (now + SRFeelTable.pattern(name).length, rank)
        return true
    }
}

/// 声音这一版不做，口子先留着：名字和震动一样。
protocol SRFeelSoundSink: AnyObject { func sound(_ name: DGFeel, strength: Double) }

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

/// 网页里每一处震动，照原来的毫秒抄：震、停、震、停……所以三个数是两下，五个数是三下。
/// 名字后面写的是它在哪。共用的 DGFeel 只有二十几个名字，几处不一样的震动挤在一个名字里，就在这里分开。
enum SRFeelBuzz: String, CaseIterable, Sendable {
    // dice.js
    case button, sitDown, arrive, arriveEnd, grab, shake, settle, settleTwenty, bonusIn, bonusLeap, luckBurn
    // open.js、run.js、echo.js、stage.js
    case clueKeep, clueGive, clueBack, share, barStep, barDrip, dieBreak, sideOpen, sideDone, echoTurn, stageLand
    // win.js
    case winPlain, winEdge, winTwenty, winLucky, secondTwenty, secondLucky, lose, reducedWin, reducedLose
    case step, stepLast, pull, flip, pulled, snuff, startle, petPoke, giveWarm
    // ball.js、feel.js
    case healKick, healHit, healFull, healLand, healWall, healTap, heartHit, heartBreak, gain

    var milliseconds: [Int] {
        switch self {
        case .button: [8]
        case .sitDown: [45]
        case .arrive: [12]
        case .arriveEnd: [26]
        case .grab: [10]
        case .shake: [3]
        case .settle: [26]
        case .settleTwenty: [40, 40, 40, 40, 90]
        case .bonusIn: [8]
        case .bonusLeap: [46]
        case .luckBurn: [12, 30, 24]
        case .clueKeep: [14]
        case .clueGive: [20]
        case .clueBack: [22]
        case .share: [8]
        case .barStep: [5]
        case .barDrip: [4]
        case .dieBreak: [24]
        case .sideOpen: [10]
        case .sideDone: [20, 40, 60]
        case .echoTurn: [12]
        case .stageLand: [8]
        case .winPlain: [45]
        case .winEdge: [70, 40, 40]
        case .winTwenty: [50, 40, 40, 40, 110]
        case .winLucky: [30, 30, 60, 30, 90]
        case .secondTwenty: [30]
        case .secondLucky: [26]
        case .lose: [16]
        case .reducedWin: [40]
        case .reducedLose: [20]
        case .step: [4]
        case .stepLast: [9]
        case .pull: [5]
        case .flip: [14]
        case .pulled: [8]
        case .snuff: [6]
        case .startle: [10]
        case .petPoke: [8]
        case .giveWarm: [8]
        case .healKick: [14]
        case .healHit: [16]
        case .healFull: [20, 30, 40]
        case .healLand: [16]
        case .healWall: [6]
        case .healTap: [8]
        case .heartHit: [30, 30, 60]
        case .heartBreak: [40]
        case .gain: [16]
        }
    }
    /// 网页没有脆不脆，这里按那一下是什么东西定：骰子和格子脆，身子和地面闷。
    var sharpness: Double {
        switch self {
        case .shake, .bonusIn, .share, .barStep, .barDrip, .step, .stepLast, .pull, .pulled, .secondTwenty, .healFull, .healLand, .gain: 0.75
        case .button, .grab, .bonusLeap, .winPlain, .winEdge, .winTwenty, .winLucky, .secondLucky, .reducedWin, .sideDone, .sideOpen, .healHit, .flip: 0.6
        case .settle, .settleTwenty, .arrive, .arriveEnd, .clueKeep, .echoTurn, .luckBurn, .healKick, .healTap, .healWall, .snuff, .giveWarm: 0.45
        case .dieBreak: 0.8
        case .sitDown, .clueGive, .clueBack, .stageLand, .lose, .reducedLose, .startle, .petPoke, .heartHit: 0.25
        case .heartBreak: 0.12
        }
    }
    /// 抢起来谁让谁。重要的不会被轻的挤掉。
    var rank: Int {
        switch self {
        case .shake, .step, .stepLast, .pull, .barStep, .barDrip, .healWall, .snuff, .button, .healTap: 0
        case .arrive, .grab, .bonusIn, .clueKeep, .share, .sideOpen, .echoTurn, .stageLand, .flip, .pulled, .startle, .petPoke, .giveWarm, .healKick, .healHit, .healLand, .gain: 1
        case .dieBreak, .sitDown, .arriveEnd, .bonusLeap, .luckBurn, .clueGive, .clueBack, .lose, .reducedLose, .healFull, .secondTwenty, .secondLucky, .heartBreak: 2
        case .settle, .winPlain, .winEdge, .reducedWin, .sideDone, .heartHit: 3
        case .settleTwenty, .winTwenty, .winLucky: 4
        }
    }
    /// 别的收震动的一头不认得这些，就报最近的那个名字。
    var nearest: DGFeel {
        switch self {
        case .button, .clueKeep, .sideOpen, .echoTurn, .arrive, .flip, .pulled, .snuff, .startle, .petPoke, .giveWarm, .healTap, .secondTwenty, .secondLucky: .tap
        case .sitDown, .clueGive, .clueBack, .stageLand: .petHop
        case .grab: .dieGrab
        case .shake, .barStep, .barDrip, .step, .stepLast, .pull: .dieShake
        case .settle, .settleTwenty, .arriveEnd, .dieBreak: .dieSettle
        case .bonusIn, .share: .bonusIn
        case .bonusLeap: .bonusLeap
        case .luckBurn: .luckBurn
        case .sideDone: .healDone
        case .winPlain, .winEdge, .reducedWin: .win
        case .winTwenty: .crit
        case .winLucky: .winLucky
        case .lose, .reducedLose: .lose
        case .healKick: .healKick
        case .healHit: .healHit
        case .healFull: .healFull
        case .healWall: .dieBounce
        case .healLand, .gain: .gain
        case .heartHit, .heartBreak: .heartLost
        }
    }
    var pattern: SRFeelPattern { .web(milliseconds, sharpness: sharpness) }
}

extension SRFeelPattern {
    /// 网页马达只有开和关：短的是轻轻一下，长的才震得满。四十毫秒起手指分得出长短，就真的连着震那么久。
    static func strength(_ milliseconds: Int) -> Double { min(1, 0.15 + 0.025 * Double(max(0, milliseconds))) }
    static let longEnough = 40

    static func web(_ milliseconds: [Int], sharpness: Double) -> SRFeelPattern {
        var at = 0, beats: [(Double, Double, Double, Double)] = []
        for (i, ms) in milliseconds.enumerated() {
            if i % 2 == 0 { beats.append((Double(at) / 1000, strength(ms), sharpness, ms >= longEnough ? Double(ms) / 1000 : 0)) }
            at += ms
        }
        return SRFeelPattern(beats)
    }
}

/// 所有震动只在这一张表里定。网页有的照网页的毫秒；网页没有、App 自己加的写在下面。
enum SRFeelTable {
    /// 这个名字在网页里是哪一处；nil 是网页没有。
    static func web(_ name: DGFeel) -> SRFeelBuzz? {
        switch name {
        case .tap: .button
        case .dieGrab: .grab
        case .dieShake: .shake
        case .dieSettle: .settle
        case .bonusIn: .bonusIn
        case .bonusLeap: .bonusLeap
        case .win: .winPlain
        case .winLucky: .winLucky
        case .crit: .winTwenty
        case .lose: .lose
        case .luckBurn: .luckBurn
        case .heartLost: .heartHit
        case .gain: .gain
        case .petHop: .clueGive
        case .healKick: .healKick
        case .healHit: .healHit
        case .healFull: .healFull
        case .healDone: .sideDone
        case .dieThrow, .dieBounce, .lastHeart, .answerRight, .answerWrong: nil
        }
    }

    /// strength 0…1，只对 App 自己加的磕碰、扔出去有用，和宠物轻轻动一下。网页的那些每次一样重。
    static func pattern(_ name: DGFeel, strength: Double = 1) -> SRFeelPattern {
        let k = strength.isFinite ? min(1, max(0, strength)) : 1
        switch name {
        case .dieThrow: return SRFeelPattern([(0, 0.35 + 0.15 * k, 0.4, 0)])
        case .dieBounce: return SRFeelPattern([(0, 0.2 + 0.45 * k, 0.8 - 0.3 * k, 0)])
        case .lastHeart: return SRFeelPattern([(0, 0.6, 0.1, 0), (0.16, 0.45, 0.1, 0)])
        case .answerRight: return SRFeelPattern([(0, 0.4, 0.7, 0), (0.08, 0.7, 0.7, 0)])
        case .answerWrong: return SRFeelPattern([(0, 0.5, 0.25, 0), (0.07, 0.6, 0.2, 0)])
        case .petHop:
            var p = SRFeelBuzz.clueGive.pattern
            p.beats[0].intensity *= 0.4 + 0.6 * k
            return p
        default: return web(name)?.pattern ?? SRFeelPattern([(0, 0.35, 0.6, 0)])
        }
    }

    static func rank(_ name: DGFeel) -> Int {
        if name == .petHop { return 0 }
        return web(name)?.rank ?? (name == .dieBounce ? 0 : name == .answerRight || name == .answerWrong ? 2 : 1)
    }
}

/// 该不该震。关了就一下都不震；太密的合成一下，重的先走。
struct SRFeelGate: Sendable {
    /// 同一种两下之间最少隔多久。磕碰和拎着抖最密，隔得也最短。
    static func gap(rank: Int) -> Double { rank == 0 ? 0.05 : 0.08 }
    private var last: [String: Double] = [:], busy = (until: -1.0, rank: -1)

    mutating func allow(_ name: DGFeel, at now: Double, enabled: Bool) -> Bool {
        allow(name.rawValue, rank: SRFeelTable.rank(name), length: SRFeelTable.pattern(name).length, at: now, enabled: enabled)
    }
    mutating func allow(_ buzz: SRFeelBuzz, at now: Double, enabled: Bool) -> Bool {
        // 前面加个点：两张名单里有重名的，各算各的。
        allow("." + buzz.rawValue, rank: buzz.rank, length: buzz.pattern.length, at: now, enabled: enabled)
    }
    private mutating func allow(_ key: String, rank: Int, length: Double, at now: Double, enabled: Bool) -> Bool {
        guard enabled, now.isFinite else { return false }
        if let before = last[key], now - before < Self.gap(rank: rank), now >= before { return false }
        if now < busy.until, rank < busy.rank { return false }
        last[key] = now
        busy = (now + length, rank)
        return true
    }
}

/// 声音这一版不做，口子先留着：名字和震动一样。
protocol SRFeelSoundSink: AnyObject { func sound(_ name: DGFeel, strength: Double) }

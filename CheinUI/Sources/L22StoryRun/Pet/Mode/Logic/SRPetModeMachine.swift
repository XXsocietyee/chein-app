import Foundation

/// 这一段路：前面立着什么、路上缺哪块、到了怎么玩、还有多远。没有定位时两个米数是 nil，当作已经到了。
public struct SRPetModeLeg: Equatable, Codable, Sendable {
    public var hasGame: Bool, object: String?, part: String?, game: String?, metersLeft: Int?, metersTotal: Int?
    public init(hasGame: Bool, object: String? = nil, part: String? = nil, game: String? = nil, metersLeft: Int? = nil, metersTotal: Int? = nil) {
        self.hasGame = hasGame; self.object = object; self.part = part; self.game = game
        self.metersLeft = metersLeft; self.metersTotal = metersTotal
    }
    /// 作者配了、而且是认识的玩法，才算有游戏。写错了名字当没配，不会冒出一个空游戏。
    public var playable: SRPetModeGame? { hasGame ? game.flatMap(SRPetModeGame.init(rawValue:)) : nil }
}

public enum SRPetModePhase: String, CaseIterable, Codable, Sendable { case story, pet, carrying, arrived, playing, solved, stowed }

/// pick 在路上是「把刨到的那块收下」，到了是「装上去，开始玩」。
public enum SRPetModeEvent: Equatable, Sendable {
    case open, close, stow, unstow, distance(Int), pick, tapPet, throwBall, feed, arrive, gameSolved, leave
}

public enum SRPetModeEffect: Equatable, Sendable {
    /// 去宠物那一面；回故事那一面。
    case enter, exit
    /// 停回原来读到的地方。
    case restoreReading(String?)
    case tuck, untuck
    case say(SRPetModeTopic), sayNear(String)
    case sniff, cheer, dig, takePart, touched, throwBall, eat
    case startGame(SRPetModeGame), stopGame
    /// 这一站第一次赢：告诉服务器，只发一次。
    case sendDeed
}

/// 故事和宠物之间来回走的那张表。只管走到哪一步；画面、时间、说到第几句都不在这里。
public struct SRPetModeMachine: Equatable, Sendable {
    public private(set) var phase: SRPetModePhase
    public private(set) var leg: SRPetModeLeg
    /// 故事页读到哪了，由故事页定写法，这里只存、只还，不看里面。
    public var readingAnchor: String?
    public private(set) var cookies: Int
    public private(set) var hasPart: Bool, isDone: Bool
    /// 今天见过它了：第二次进来不再自我介绍。
    public private(set) var hasMet = false

    /// 只在这一次进来里有用的，出去就清掉。
    private struct Visit: Equatable, Sendable { var anchor: String?, isHere = false, near = false, chatted = false, dug = false }
    private var visit = Visit()

    public static let arriveMeters = 50, nearMeters = 90, startCookies = 3

    public init(leg: SRPetModeLeg, readingAnchor: String? = nil, cookies: Int = startCookies, hasPart: Bool = false, isDone: Bool = false, isStowed: Bool = false) {
        self.leg = leg; self.readingAnchor = readingAnchor; self.cookies = max(0, cookies)
        self.hasPart = hasPart || leg.part == nil; self.isDone = isDone
        phase = isStowed ? .stowed : .story
    }

    /// 到了：站在跟前、正在玩、玩成了都算。
    public var isArrived: Bool { phase == .arrived || phase == .playing || phase == .solved }
    public var isInside: Bool { phase != .story && phase != .stowed }
    /// 到了、有得玩、还没玩成：装上去是现在唯一要做的事。
    public var canStart: Bool { phase == .arrived && leg.playable != nil }
    public var hasLocation: Bool { leg.metersLeft != nil }
    /// 0 刚出发，1 到了。没有定位、也没立东西的就停在半路上。
    public var walked: Double {
        if visit.isHere { return 1 }
        guard let left = leg.metersLeft else { return 0.6 }
        let total = max(1, leg.metersTotal ?? left)
        return min(1, max(0, 1 - Double(left) / Double(total)))
    }

    /// 正文先领取，或重新进入已有零件的局。
    public mutating func restorePart() {
        if !isInside, leg.part != nil { hasPart = true }
    }

    public mutating func send(_ event: SRPetModeEvent) -> [SRPetModeEffect] {
        if case .distance(let meters) = event, leg.metersTotal == nil { leg.metersTotal = max(1, meters) }
        switch (phase, event) {
        case (.story, .open): return goIn()
        case (.story, .stow): phase = .stowed; return [.tuck]
        case (.stowed, .unstow): phase = .story; return [.untuck, .say(.on)]
        // 收着、读着故事的时候只记米数，它不出来也不说话。
        case (.story, .distance(let m)), (.stowed, .distance(let m)): leg.metersLeft = max(0, m); return []
        case (.story, _), (.stowed, _): return []

        case (_, .close): return goOut()
        case (_, .tapPet): return visit.dug && !hasPart ? take() : [.touched]

        case (.pet, .distance(let m)), (.carrying, .distance(let m)): return walk(to: max(0, m))
        // 到了就是到了，定位再抖也不退回去。
        case (_, .distance(let m)): leg.metersLeft = max(0, m); return []

        case (.pet, .pick), (.carrying, .pick), (.arrived, .pick), (.solved, .pick): return pick()
        case (.pet, .arrive), (.carrying, .arrive): return arrive()
        case (.pet, .throwBall), (.carrying, .throwBall), (.arrived, .throwBall): return [.throwBall]
        case (.pet, .feed), (.carrying, .feed), (.arrived, .feed): return feed()

        case (.playing, .gameSolved):
            phase = .solved; cookies += 1
            guard !isDone else { return [.say(.done)] }
            isDone = true
            return [.say(.done), .sendDeed]
        case (.playing, .leave), (.solved, .leave): phase = .arrived; return [.stopGame]
        default: return []
        }
    }

    /// 换到下一段路。人还在宠物这一面就接着走，不用出去再进来。
    public mutating func move(to leg: SRPetModeLeg, hasPart: Bool = false, isDone: Bool = false) -> [SRPetModeEffect] {
        let anchor = visit.anchor
        self.leg = leg; self.hasPart = hasPart || leg.part == nil; self.isDone = isDone
        visit = Visit(anchor: anchor)
        guard isInside else { return [] }
        phase = self.hasPart && leg.part != nil ? .carrying : .pet
        return isHereAtOnce ? arrive() : []
    }

    /// 开局以后不要求定位，没给米数就当到了。这一站什么都没立的不算，它只是陪着。
    private var isHereAtOnce: Bool { leg.metersLeft.map { $0 <= Self.arriveMeters } ?? (leg.object != nil || leg.playable != nil) }

    private mutating func goIn() -> [SRPetModeEffect] {
        visit = Visit(anchor: readingAnchor)
        phase = hasPart && leg.part != nil ? .carrying : .pet
        var out: [SRPetModeEffect] = [.enter]
        if isHereAtOnce { hasMet = true; return out + arrive() }
        out.append(.say(hasMet ? .back : .hello)); hasMet = true
        return out + digIfDue()
    }

    private mutating func goOut() -> [SRPetModeEffect] {
        let was = phase
        readingAnchor = visit.anchor
        phase = .story; visit = Visit()
        return (was == .playing || was == .solved ? [.stopGame] : []) + [.exit, .restoreReading(readingAnchor)]
    }

    private mutating func walk(to m: Int) -> [SRPetModeEffect] {
        leg.metersLeft = m
        if m <= Self.arriveMeters { return arrive() }
        var out = digIfDue()
        if m <= Self.nearMeters {
            if !visit.near { visit.near = true; out.append(.sniff); if let object = leg.object { out.append(.sayNear(object)) } }
        } else if !visit.chatted, Double(m) < Double(leg.metersTotal ?? m) * 0.8 { visit.chatted = true; out.append(.say(.walk)) }
        return out
    }

    /// 走过一小半，它就刨到缺的那块。没有定位的一进来就刨。
    private mutating func digIfDue() -> [SRPetModeEffect] {
        guard !hasPart, !visit.dug else { return [] }
        if let m = leg.metersLeft, !visit.isHere, Double(m) > Double(leg.metersTotal ?? m) * 0.55 { return [] }
        visit.dug = true
        return [.dig]
    }

    /// 点它、拎它：只把顶着的那块收下。到了也一样，装上去要另点一下，和网页一样。
    private mutating func take() -> [SRPetModeEffect] {
        hasPart = true
        if phase == .pet { phase = .carrying }
        return [.takePart]
    }

    private mutating func pick() -> [SRPetModeEffect] {
        switch phase {
        case .pet, .carrying:
            guard visit.dug, !hasPart else { return [] }
            hasPart = true; phase = .carrying
            return [.takePart]
        case .arrived, .solved:
            // 还没收下就先收下，再装上去，一下就够。
            var out: [SRPetModeEffect] = phase == .solved ? [.stopGame] : []
            if !hasPart { hasPart = true; out.append(.takePart) }
            guard let game = leg.playable else { return out }
            phase = .playing
            return out + [.startGame(game)]
        default: return []
        }
    }

    private mutating func arrive() -> [SRPetModeEffect] {
        visit.isHere = true; phase = .arrived
        return [.cheer, .say(.here)] + digIfDue()
    }

    private mutating func feed() -> [SRPetModeEffect] {
        guard cookies > 0 else { return [.say(.full)] }
        cookies -= 1
        return [.eat]
    }
}

/// 服务器说这一站给了什么。n 是 0：幸运已经满了，没加上。
public struct SRPetModeGift: Equatable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable { case hint, luck }
    public var stop: Int, k: Kind, n: Int
    public init(stop: Int, k: Kind, n: Int) { self.stop = stop; self.k = k; self.n = n }
    /// 没加上就不说加了。
    public var words: String? { n <= 0 ? nil : k == .hint ? "提示 +\(n)" : "幸运 +\(n)" }
}

/// 赢了怎么跟服务器说。每站一次；断网先取状态，不重发。
public struct SRPetModeDeed: Equatable, Sendable {
    public enum Phase: String, Sendable { case idle, sending, checking, waiting, settled }
    public enum Effect: Equatable, Sendable { case submit(stop: Int), refetchState, show(SRPetModeGift?) }
    public let stop: Int
    public private(set) var phase: Phase
    /// 玩家自己点了再试：问清楚没记上，才再发这一次。
    private var isAsked = false

    public init(stop: Int, isRecorded: Bool = false) { self.stop = stop; phase = isRecorded ? .settled : .idle }

    public mutating func won() -> [Effect] {
        guard phase == .idle else { return [] }
        phase = .sending
        return [.submit(stop: stop)]
    }
    /// 发出去没有回音：不知道服务器收没收到，先问。问也问不到，就等玩家点。
    public mutating func failed() -> [Effect] {
        switch phase {
        case .sending: phase = .checking; return [.refetchState]
        case .checking: phase = .waiting; isAsked = false; return []
        default: return []
        }
    }
    /// 拿到整份状态：发成功的回信，或者重新取的。
    public mutating func received(deeds: [Int], gifts: [SRPetModeGift]) -> [Effect] {
        guard phase != .settled else { return [] }
        if deeds.contains(stop) {
            let was = phase
            phase = .settled
            return was == .idle ? [] : [.show(gifts.last { $0.stop == stop })]
        }
        guard phase == .checking, isAsked else { if phase != .idle { phase = .waiting }; return [] }
        isAsked = false; phase = .sending
        return [.submit(stop: stop)]
    }
    public mutating func retry() -> [Effect] {
        guard phase == .waiting else { return [] }
        phase = .checking; isAsked = true
        return [.refetchState]
    }
}

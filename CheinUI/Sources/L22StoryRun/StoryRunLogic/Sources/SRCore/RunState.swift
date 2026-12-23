import Foundation

/// 服务器给的一局状态，只读。字段和 contract/dice-run/README.md 第 2 节一字不差。
/// 没开掷骰时服务器只回 `{"v":1,"enabled":false}`，解出来是 `.off`：照今天的样子玩。
public enum RunSnapshot: Decodable, Equatable, Sendable {
    case off
    case on(RunState)

    private enum Key: String, CodingKey { case enabled }
    public init(from decoder: Decoder) throws {
        let enabled = try decoder.container(keyedBy: Key.self).decode(Bool.self, forKey: .enabled)
        self = enabled ? .on(try RunState(from: decoder)) : .off
    }
    public var run: RunState? { if case .on(let run) = self { run } else { nil } }
}

public enum RunPhase: String, Codable, Sendable {
    case start = "START", points = "POINTS", play = "PLAY", ask = "ASK", done = "DONE"
}

public enum StatKind: String, Codable, CaseIterable, Sendable { case hp, sta, luck }

public struct RunStats: Codable, Equatable, Sendable {
    public var hp: Int, sta: Int, luck: Int
    public init(hp: Int, sta: Int, luck: Int) { self.hp = hp; self.sta = sta; self.luck = luck }
    public subscript(kind: StatKind) -> Int {
        get { switch kind { case .hp: hp; case .sta: sta; case .luck: luck } }
        set { switch kind { case .hp: hp = newValue; case .sta: sta = newValue; case .luck: luck = newValue } }
    }
}

/// 掷哪一颗。
public enum RollSpot: String, Codable, Sendable { case start, mid, end }

public struct RunBonus: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case hp, deed, clue, side }
    public var k: Kind
    public var n: Int
    public var stop: Int?
    public init(k: Kind, n: Int, stop: Int? = nil) { self.k = k; self.n = n; self.stop = stop }
}

public struct DieResult: Codable, Equatable, Sendable {
    public struct First: Codable, Equatable, Sendable {
        public var n: Int, total: Int, luck: Int
        public init(n: Int, total: Int, luck: Int) { self.n = n; self.total = total; self.luck = luck }
    }
    public var kind: RollSpot
    public var n: Int, need: Int, total: Int
    public var ok: Bool, crit: Bool, lucky: Bool
    /// 掷的那一刻有几颗幸运，1～luck 是幸运面。开局没有。
    public var luck: Int?
    public var bonus: [RunBonus]
    public var canReroll: Bool, final: Bool
    public var rerolled: Bool?
    public var first: First?
    /// 只有开局有：宠物补了几点、一共可以分几点。
    public var extra: Int?, base: Int?

    public init(kind: RollSpot, n: Int, need: Int, total: Int, ok: Bool, crit: Bool = false, lucky: Bool = false, luck: Int? = nil, bonus: [RunBonus] = [],
                canReroll: Bool = false, final: Bool = true, rerolled: Bool? = nil, first: First? = nil, extra: Int? = nil, base: Int? = nil) {
        self.kind = kind; self.n = n; self.need = need; self.total = total; self.ok = ok; self.crit = crit; self.lucky = lucky; self.luck = luck; self.bonus = bonus
        self.canReroll = canReroll; self.final = final; self.rerolled = rerolled; self.first = first; self.extra = extra; self.base = base
    }
}

/// 小游戏赢了给什么。n=0：幸运已经满了，没加上。
public struct RunGift: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case hint, luck }
    public var stop: Int, k: Kind, n: Int
    public init(stop: Int, k: Kind, n: Int) { self.stop = stop; self.k = k; self.n = n }
}

public struct RunState: Codable, Equatable, Sendable {
    public struct Heals: Codable, Equatable, Sendable { public var hp: Int, sta: Int }
    public struct HealTo: Codable, Equatable, Sendable { public var hp: Int, sta: Int, hits: Int }
    public struct Need: Codable, Equatable, Sendable { public var start: Int, mid: Int, end: Int }
    public struct Place: Codable, Equatable, Sendable { public var afterStop: Int, afterLine: Int, quiet: [Int], noBall: [Int] }
    public struct Say: Codable, Equatable, Sendable { public var lead: String, start: String, mid: String, end: String }
    public struct Echo: Codable, Equatable, Sendable { public var stop: Int, text: String }
    public struct Card: Codable, Equatable, Sendable { public var serial: String, completedAt: String }
    public struct Side: Codable, Equatable, Sendable {
        public var title: String, lines: [String], tries: Int, done: Bool
        public var question: SideQuestion?
        public var reply: String?, gift: String?
    }
    public struct Ending: Codable, Equatable, Sendable {
        public enum Version: String, Codable, Sendable { case whole, regret, plain }
        public var version: Version, endingId: String?, replace: Bool, lines: [String]
    }

    public var v: Int
    public var pet: Pet?
    public var sessionId: String?
    public var stateVersion: Int
    public var phase: RunPhase
    /// "" | "mid" | "end"
    public var canRoll: String
    public var stat: RunStats?
    public var caps: RunStats
    public var zero: [StatKind]
    public var heals: Heals
    public var healTo: HealTo
    public var need: Need
    public var place: Place
    public var start: DieResult?
    public var suggest: RunStats?
    public var mid: DieResult?
    public var end: DieResult?
    public var deeds: [Int]
    public var gifts: [RunGift]
    public var say: Say
    public var clue: String?
    public var miss: String?
    public var side: Side?
    public var ending: Ending?
    public var echo: [Echo]
    public var card: Card?

    public var rollable: RollSpot? { RollSpot(rawValue: canRoll) }
    public func die(_ spot: RollSpot) -> DieResult? {
        switch spot { case .start: start; case .mid: mid; case .end: end }
    }
}

/// 支线的题：和现有玩法的下发格式一样，答案已经去掉。
public struct SideQuestion: Codable, Equatable, Sendable {
    public var kind: QuestionKind, kit: String, config: JSONValue
}

public enum QuestionKind: String, Codable, CaseIterable, Sendable {
    case choice, image, spell, order, match, sorting, story
}

public enum JSONValue: Codable, Equatable, Sendable {
    case null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }
}

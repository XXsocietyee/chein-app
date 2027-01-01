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

/// 做成的一件事对着的东西：`thing` 立着的物件，没有就是 `word` 那几个字，`part` 零件。那一站没配就只有站号。
public struct RunMade: Codable, Equatable, Sendable {
    public var stop: Int, thing: String?, word: String?, part: String?
    public init(stop: Int, thing: String? = nil, word: String? = nil, part: String? = nil) { self.stop = stop; self.thing = thing; self.word = word; self.part = part }
}

public struct RunBonus: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case hp, deed, clue, side, touch, luck, thought, mod }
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
    public var rerolls: Int?, nudges: Int?, canNudge: Bool?
    public var pendingDecision: Bool { !ok && !final && (rerolls != nil || canReroll) }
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

/// 一次答对送的东西。`in == .wait`：背包满了，先放着。
public struct RunItem: Codable, Equatable, Sendable {
    public enum Place: String, Codable, Sendable { case bag, wait }
    public var stop: Int, id: String, `in`: Place, name: String
    /// nil：纪念品，不能用
    public var stat: StatKind?
    public var d: Int
    /// "ask"：问话送的，名字和图是作者写的；nil：答对送的。同一站两种都可能有，要连这个一起认。
    public var from: String?
    public var img: String?
    public init(stop: Int, id: String, in place: Place, name: String, stat: StatKind?, d: Int) { self.stop = stop; self.id = id; self.in = place; self.name = name; self.stat = stat; self.d = d }
}

public struct RunLog: Codable, Equatable, Sendable {
    public var k: StatKind, n: Int, why: String, stop: Int?, id: String?, text: String?
    /// 用的是问话送的东西才有。
    public var name: String?
    public init(k: StatKind, n: Int, why: String, stop: Int? = nil, id: String? = nil, text: String? = nil) { self.k = k; self.n = n; self.why = why; self.stop = stop; self.id = id; self.text = text }
}

/// 逐项判题判到哪了（连线、分类、排序、选字）。重进、换手机照 `done` 摆回来。
public struct RunJudge: Codable, Equatable, Sendable {
    public enum Result: String, Codable, Sendable {
        case step, solved, wrong
        /// 重新来过以后还没判过：`seq` 留着，`bad` 是空的。
        case cleared = ""
    }
    public var stop: Int, kind: QuestionKind, seq: Int, result: Result
    /// 错的是哪几项：连线、分类、排序是 id，选字是第几个字（从 0 数）。
    public var bad: [JSONValue]
    /// 连线 `{pairs}`，分类 `{placement}`，排序 `{order}`，选字 `{text}`。
    public var done: JSONValue
    /// 排序填了大词、这一次又排错了才有：`{text, at}`，`at` 只写每一截头一条该在第几（从 0 数），后面的顺着往下数。
    public var peek: JSONValue?
    /// 判错时作者写的那一句，没写就没有。
    public var text: String?
    public init(stop: Int, kind: QuestionKind, seq: Int, result: Result, bad: [JSONValue], done: JSONValue) { self.stop = stop; self.kind = kind; self.seq = seq; self.result = result; self.bad = bad; self.done = done }

    public var badIds: [String] { bad.compactMap { if case .string(let v) = $0 { v } else { nil } } }
    public var badIndexes: [Int] { bad.compactMap { if case .number(let v) = $0 { Int(v) } else { nil } } }
}

/// 现在该去的那一站立着什么、玩什么。代号见合同第 6 节 petStops。
public struct RunLeg: Codable, Equatable, Sendable {
    public struct Ask: Codable, Equatable, Sendable {
        public struct Back: Codable, Equatable, Sendable { public var t: String, say: String }
        public struct Item: Codable, Equatable, Sendable { public var q: String, say: String, back: [Back]? }
        // items 写在前面：这个编译器遇到「一行里可空的在前、不可空的在最后」会误报没有初始化
        public var items: [Item], open: String?, more: String?
    }
    public var stop: Int
    /// 立着的东西；没有就是 word 那几个字。
    public var thing: String?, word: String?
    public var part: String?, play: String?, count: Int?, item: String?, cover: String?, dc: Int?
    public var ask: Ask?
    public var paper: String?
    /// 这一站的小游戏赢了有没有奖励：有得玩就有，每站一次。
    public var rewards: Bool { play != nil }
}

/// 没配过宠物模式的主题没有 `leg` 这个字段，配过但这一站没有是 null，意思不一样，要分开。
public enum RunLegSlot: Codable, Equatable, Sendable {
    /// 主题没配过，照旧。
    case unset
    /// 配过，这一站没有、安静，或者走完了。
    case empty
    case at(RunLeg)

    public var leg: RunLeg? { if case .at(let leg) = self { leg } else { nil } }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        self = c.decodeNil() ? .empty : .at(try c.decode(RunLeg.self))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        if let leg { try c.encode(leg) } else { try c.encodeNil() }
    }
}
// RunState 自动生成的编解码会挑中这两个，字段没有时才不会报错、也不会写成 null
extension KeyedDecodingContainer {
    func decode(_ type: RunLegSlot.Type, forKey key: Key) throws -> RunLegSlot {
        guard contains(key) else { return .unset }
        return try decodeNil(forKey: key) ? .empty : .at(decode(RunLeg.self, forKey: key))
    }
}
extension KeyedEncodingContainer {
    mutating func encode(_ value: RunLegSlot, forKey key: Key) throws {
        switch value {
        case .unset: break
        case .empty: try encodeNil(forKey: key)
        case .at(let leg): try encode(leg, forKey: key)
        }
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
    public struct HealTo: Codable, Equatable, Sendable {
        public struct Ball: Codable, Equatable, Sendable { public var wait: Int? }
        public var hp: Int, sta: Int, hits: Int
        public var ball: Ball?
    }
    public struct Memory: Codable, Equatable, Sendable { public var lost: String?, won: String? }
    public struct Lines: Codable, Equatable, Sendable { public var roadLose: String?, roadWin: String? }
    public var memo: Memory?, authorLines: Lines?
    public struct Need: Codable, Equatable, Sendable { public var start: Int, mid: Int, end: Int }
    /// 骰子长在第几站之后、哪一段的末尾。`afterKey` 是正文段落的 key，有就用它，空着才数第几段。
    /// 段落 key 只在一章里不重复，要和 afterChapter 一起认；没写章，就只在这一站到下一站之间找。
    public struct Place: Codable, Equatable, Sendable { public var afterStop: Int, afterLine: Int, afterChapter: String, afterKey: String, quiet: [Int], noBall: [Int]
        /// `afterKey` 那一块里的第几段，从 1 数，空行不算。没写就是最后一段。
        public var afterPara: Int?
    }
    /// 作者没写结尾那句就没有 `end`，读成空的，画面上用宠物自己的话。
    public struct Say: Codable, Equatable, Sendable { public var lead: String, start: String, mid: String, end: String
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            lead = try c.decode(String.self, forKey: .lead); start = try c.decode(String.self, forKey: .start)
            mid = try c.decode(String.self, forKey: .mid); end = try c.decodeIfPresent(String.self, forKey: .end) ?? ""
        }
    }
    /// 选过的话。after 是选完以后已经给他看过的那几段；支线的 stop 是 0。
    public struct Echo: Codable, Equatable, Sendable { public var stop: Int, text: String, after: [String] }
    /// 该去第几站；over = 走到终点站了，这时 now 是 0。站号是这一站在全部站里的固定序号，不要自己数。
    /// nodeId、chapterId 是「接着上次」要回到的那一站和那一章。
    public struct Road: Codable, Equatable, Sendable { public var now: Int, over: Bool, nodeId: String?, chapterId: String?
        public init(now: Int, over: Bool, nodeId: String? = nil, chapterId: String? = nil) { self.now = now; self.over = over; self.nodeId = nodeId; self.chapterId = chapterId }
    }
    /// 已经走完的一站，玩家当时交的那份，回看用。跳过的、没存到的 payload 是 .null。
    public struct Answer: Codable, Equatable, Sendable {
        public var clean: Bool?, misses: Int?
        public var stop: Int, nodeId: String, kind: String, payload: JSONValue
        public init(stop: Int, nodeId: String, kind: String, payload: JSONValue) { self.stop = stop; self.nodeId = nodeId; self.kind = kind; self.payload = payload }
    }
    public struct Word: Codable, Equatable, Sendable { public var stop: Int, text: String
        public init(stop: Int, text: String) { self.stop = stop; self.text = text }
    }
    public struct Tally: Codable, Equatable, Sendable { public var first: Int, wrong: Int, act: Int }
    public struct Card: Codable, Equatable, Sendable { public var serial: String, completedAt: String }
    public struct Side: Codable, Equatable, Sendable {
        public var title: String, lines: [String], tries: Int, done: Bool
        public var question: SideQuestion?
        public var reply: String?, gift: String?
        /// 看过的提示、还有几条没看。要下一条发 `.hint(stop: 0, seq: hints.count)`，不扣东西。
        public var hints: [String], hintLeft: Int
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
    /// 每件做成的事是哪一站的什么东西，和 `deeds` 一样长。老服务器没有这一项。
    public var made: [RunMade]?
    public var gifts: [RunGift]
    public struct LostItem: Codable, Equatable, Sendable {
        public let id: String?
        private enum CodingKeys: CodingKey { case id }
        public init(from decoder: Decoder) throws {
            let data = try decoder.container(keyedBy: CodingKeys.self)
            id = (try? data.decode(String.self, forKey: .id)) ?? (try? data.decode(Int.self, forKey: .id)).map(String.init)
        }
    }
    public var lostItem: LostItem?
    public var items: [RunItem]
    public var leg: RunLegSlot
    public var road: Road
    public var answers: [Answer]
    /// 站号 → 还有几条免费提示没看。
    public var passes: [String: Int]
    /// 用幸运换过几次，也是下一次 `.hint` 的 seq。
    public var swaps: Int
    public var judge: RunJudge?
    /// 每一站判到哪了，键是站号，支线是 "0"。重进、换手机、主线支线来回，都照这里摆回来。
    public var judges: [String: RunJudge]
    /// 排序拼出来的大词，答对才有。
    public var words: [Word]
    /// 最近 12 次变化，新的在前。
    public var log: [RunLog]
    public var tally: Tally
    /// 站号 → 答错过几次，支线是 "0"。没有就是没错过。
    public var misses: [String: Int]
    public var say: Say
    public var clue: String?
    public var miss: String?
    public var side: Side?
    public var ending: Ending?
    public var echo: [Echo]
    public var card: Card?

    public var rollable: RollSpot? { RollSpot(rawValue: canRoll) }
    /// 有没有一局没走完。出发页「接着上次」就看它。
    public var unfinished: Bool { sessionId != nil && (!road.over || phase != .done) }

    public func die(_ spot: RollSpot) -> DieResult? {
        switch spot { case .start: start; case .mid: mid; case .end: end }
    }
}

/// 支线的题：和现有玩法的下发格式一样，答案已经去掉。
public struct SideQuestion: Codable, Equatable, Sendable {
    public var kind: QuestionKind, kit: String, config: JSONValue
    public init(kind: QuestionKind, kit: String, config: JSONValue) { self.kind = kind; self.kit = kit; self.config = config }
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

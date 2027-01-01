#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import SRCore

// 故事页、顶栏、文字、回声、纪念卡共用的只读数据。只有组长改这一份；各代理只读。
// 数值全部来自服务器；这里没有任何一处能算出点数、输赢或结局。
// 主题、配色、宠物、三个数、骰子结果用 SRCore 的；服务器的一局从 RunSnapshot 取，只在这一份里换一次。

/// 骰子上要写的数：开局是骰面，路上和结尾是含加成的总数。
public extension DieResult {
    var shown: Int { kind == .start ? n : total }
    /// 只给样例和测试用：按要写的那个数摆一颗。
    init(shown: Int, need: Int, ok: Bool, lucky: Bool, kind: RollSpot = .mid) {
        self.init(kind: kind, n: shown, need: need, total: shown, ok: ok, crit: shown == 20 && ok && !lucky, lucky: lucky)
    }
}

/// 故事页要看的那几样，从 `RunSnapshot` 取出来。`phase == nil` 表示这个主题没有掷骰配置：右上角空着，什么都不画。
/// 分点以前 `vitals` 也是 nil。
public struct StoryRunSnapshot: Equatable, Sendable {
    public var phase: RunPhase?
    public var vitals: RunStats?
    public var start: DieResult?, mid: DieResult?, end: DieResult?
    /// 此刻能掷哪一颗。只听服务器的 canRoll，不自己数站数。
    public var rollable: RollSpot?
    /// 句尾那颗小骰子点得动：路上可以掷；开局或者重掷问到一半收起来了，点了接着。
    public var canOpenDie: Bool { rollable == .mid || phase == .start || phase == .points || phase == .ask }
    /// nil：服务器没给（没有掷骰的主题）。
    public var road: RunState.Road?
    public var finished: Bool
    public var pet: Pet

    public init(vitals: RunStats?, start: DieResult? = nil, mid: DieResult? = nil, end: DieResult? = nil, finished: Bool = false, pet: Pet = .peng,
                phase: RunPhase? = nil, rollable: RollSpot? = nil, road: RunState.Road? = nil) {
        self.vitals = vitals; self.start = start; self.mid = mid; self.end = end; self.finished = finished; self.pet = pet
        self.phase = phase ?? (finished && vitals != nil ? .done : vitals == nil ? nil : .play); self.rollable = rollable; self.road = road
    }

    /// `finished` 只在没有掷骰时听主机的；有掷骰时看服务器的 phase。
    public init(_ snapshot: RunSnapshot, picked: String?, finished: Bool) {
        let run = snapshot.run
        self.init(vitals: run?.stat, start: run?.start, mid: run?.mid, end: run?.end, finished: run.map { $0.phase == .done } ?? finished,
                  pet: .current(run: run, picked: picked), phase: run?.phase, rollable: run?.rollable, road: run?.road)
    }

    /// 这一站挡不挡着往下走。服务器说了该去第几站就听它的；没说就是没做完的都挡。
    public func holds(_ stop: StoryStop) -> Bool {
        if case .done = stop.state { return false }
        guard let road else { return true }
        return !road.over && road.now == stop.id
    }
}

/// 剧情选择里写过的一句：原话、当时的字号、断行、每段停了多久（0...9）、写完后面接的正文。
public struct StorySaid: Codable, Equatable, Sendable {
    public var text: String, after: String, fontSize: Double?, lines: [String]?, dwell: [Int]
    public init(text: String, after: String = "", fontSize: Double? = nil, lines: [String]? = nil, dwell: [Int] = []) {
        self.text = text; self.after = after; self.fontSize = fontSize; self.lines = lines; self.dwell = dwell
    }
}

public enum StoryAnswer: Equatable, Sendable {
    case none
    case text(String)
    case image(URL)
    case said([StorySaid])
}

/// `id` 是这一站在全部站里的固定序号，和服务器的 road.now、deeds、echo 对得上。
public struct StoryStop: Identifiable, Equatable, Sendable {
    /// 走别的分支、这一局到不了的站（HIDDEN）不放进 blocks，由主机去掉。
    public enum State: Equatable, Sendable { case locked(String), open, arrived, checking, done(StoryAnswer) }
    public let id: Int
    public var name: String, state: State
    public var review: [String] = []
    public init(id: Int, name: String, state: State) { self.id = id; self.name = name; self.state = state }
}

/// 支线：正文里的一行字。
public struct StorySide: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String, lines: [String], gift: String, done: Bool, answer: StoryAnswer
    public init(id: String, name: String, lines: [String], gift: String = "", done: Bool = false, answer: StoryAnswer = .none) {
        self.id = id; self.name = name; self.lines = lines; self.gift = gift; self.done = done; self.answer = answer
    }
}

/// 一章从上到下的内容。`id` 在同一主题里不变，用来记住读到哪里。
public struct StoryBlock: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case text(String)
        case image(URL?, alt: String, aspect: Double)
        case stop(StoryStop)
        case side(StorySide)
        case roll(DieResult)          // 掷过的骰子，跟在句尾
        case rollEntry(label: String) // 句尾那颗还没掷的小骰子
    }
    public let id: String
    public var kind: Kind
    public var events: [StoryBagBlock] = []
    public var pickupIDs: Set<String> = []
    public init(id: String, kind: Kind) { self.id = id; self.kind = kind }
}

public struct StoryChapter: Identifiable, Equatable, Sendable {
    public let id: String
    public var number: Int, name: String, blocks: [StoryBlock]
    /// Server permission for the read-only history, independent of a stop being reachable.
    public var readable = true
    public init(id: String, number: Int, name: String, blocks: [StoryBlock]) { self.id = id; self.number = number; self.name = name; self.blocks = blocks }
}

public struct StoryEnding: Equatable, Sendable {
    public let id: String
    public var name: String, blocks: [StoryBlock]
    /// 服务器说的：true 圆满版，false 遗憾版，nil 没有掷骰配置。
    public var perfect: Bool?
    public init(id: String, name: String, blocks: [StoryBlock], perfect: Bool?) { self.id = id; self.name = name; self.blocks = blocks; self.perfect = perfect }
}

/// 故事页要主机做的事。页面自己不发请求，不改数值。
public enum StoryEvent: Equatable, Sendable {
    case leave                 // 已经问过，或不需要问
    case openMenu              // 打开现有的游玩菜单
    case openStop(Int)         // 还没到：去核对到没到。已经到了：打开题。到了以后这一站自己的话由页面先说，说完页面再发一次
    case findRoll              // 路上那颗还没掷、又不在这一章里：带玩家回到它那里
    case openSide(String)
    case roll(blockID: String, from: CGRect? = nil) // 点了句尾那颗骰子；from 是它在屏幕上的位置
    case nextChapter(from: CGRect? = nil) // 一章到底；最后一章之后由主机决定掷结尾还是进结局
    case openCard              // 结局之后，看纪念卡
    case feel(String)
}

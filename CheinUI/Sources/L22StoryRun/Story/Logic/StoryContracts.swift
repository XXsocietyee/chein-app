import Foundation

// 故事页、顶栏、文字、回声、纪念卡共用的只读数据。只有组长改这一份；各代理只读。
// 数值全部来自服务器；这里没有任何一处能算出点数、输赢或结局。
// 底座（Core/、Skins/）定名之后由组长在这里做一次适配，各处不用跟着改。

public enum StoryLook: String, CaseIterable, Sendable { case stardust, paper, survival, cyber }
public enum StoryPal: String, CaseIterable, Sendable { case `default`, red, yellow, blue, white }

/// 这一局带的宠物。开局时由服务器定下，中途不变；名字一律用 `name`，不写死。
public enum StoryPet: String, Codable, CaseIterable, Sendable {
    case peng, douya, gudu, mashu, mian
    public var name: String {
        switch self {
        case .peng: "阿蓬"
        case .douya: "豆芽"
        case .gudu: "咕嘟"
        case .mashu: "麻薯"
        case .mian: "绵绵"
        }
    }
}

/// 生命、体力、幸运。上限 5 / 10 / 5。
public struct StoryVitals: Equatable, Sendable {
    public static let maxHP = 5, maxStamina = 10, maxLuck = 5
    public var hp: Int, stamina: Int, luck: Int
    public init(hp: Int, stamina: Int, luck: Int) { self.hp = hp; self.stamina = stamina; self.luck = luck }
}

/// 服务器定下来的一次掷骰。`shown` 是要写在骰子上的数（开局是骰面，路上和结尾是含加成的总数）。
public struct StoryRoll: Equatable, Sendable {
    public var shown: Int, need: Int, ok: Bool, lucky: Bool
    public init(shown: Int, need: Int, ok: Bool, lucky: Bool) { self.shown = shown; self.need = need; self.ok = ok; self.lucky = lucky }
}

/// 一局的状态，只读。`vitals == nil` 表示这个主题没有掷骰配置：右上角空着，什么都不画。
public struct StoryRunSnapshot: Equatable, Sendable {
    public var vitals: StoryVitals?
    public var start: StoryRoll?, mid: StoryRoll?, end: StoryRoll?
    public var finished: Bool
    public var pet: StoryPet
    public init(vitals: StoryVitals?, start: StoryRoll? = nil, mid: StoryRoll? = nil, end: StoryRoll? = nil, finished: Bool = false, pet: StoryPet = .peng) {
        self.vitals = vitals; self.start = start; self.mid = mid; self.end = end; self.finished = finished; self.pet = pet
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

public struct StoryStop: Identifiable, Equatable, Sendable {
    public enum State: Equatable, Sendable { case locked(String), open, arrived, checking, done(StoryAnswer) }
    public let id: Int
    public var name: String, state: State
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
        case roll(StoryRoll)          // 掷过的骰子，跟在句尾
        case rollEntry(label: String) // 句尾那颗还没掷的小骰子
    }
    public let id: String
    public var kind: Kind
    public init(id: String, kind: Kind) { self.id = id; self.kind = kind }
}

public struct StoryChapter: Identifiable, Equatable, Sendable {
    public let id: String
    public var number: Int, name: String, blocks: [StoryBlock]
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
    case openStop(Int)
    case openSide(String)
    case roll(blockID: String) // 点了句尾那颗骰子
    case nextChapter           // 一章到底；最后一章之后由主机决定掷结尾还是进结局
    case openCard              // 结局之后，看纪念卡
    case feel(String)
}

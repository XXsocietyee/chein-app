import Foundation

// 七种题共用的口子。只有组长改这个文件，各代理只读。
// 对错全部由服务器定：这里没有任何一处能算出对错，题面里也没有答案。
// Core/ 和 Skins/ 定稿以后，名字对照只写在这里一处。

public enum QZLook: String, CaseIterable, Codable, Sendable { case stardust, paper, survival, cyber }
public enum QZPalette: String, CaseIterable, Codable, Sendable { case standard = "default", red, yellow, blue, white }

/// 这一局带的宠物。名字一律用 `name`，不写死。
public enum QZPet: String, CaseIterable, Codable, Sendable {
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

public enum QZKind: String, CaseIterable, Codable, Sendable { case choice, image, spell, order, match, sorting, story }

/// 选择题的两种样子，由主题定，发布者不能选。
public enum QZChoiceStyle: String, CaseIterable, Sendable {
    /// 圆形句号（choice-dot）：星尘、末世。
    case dot
    /// 竹简（choice）：纸本、城市。
    case bamboo
    public init(look: QZLook) { self = look == .stardust || look == .survival ? .dot : .bamboo }
}

// MARK: - 题面（服务器下发，已去掉答案）

/// 一个选项、一条句子、一个类：服务器给的 id 加文字，选图时带图。
public struct QZItem: Identifiable, Equatable, Codable, Sendable {
    public var id: String, text: String, image: URL?
    public init(id: String, text: String, image: URL? = nil) { self.id = id; self.text = text; self.image = image }
}

/// 匾上的一格。`index` 是服务器给的格号，交卷用它。
public struct QZSlot: Equatable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable { case blank = "BLANK", filled = "FILLED", prefilled = "PREFILLED", separator = "SEPARATOR" }
    public var index: Int, kind: Kind, char: String
    public init(index: Int, kind: Kind, char: String = "") { self.index = index; self.kind = kind; self.char = char }
    public var isFillable: Bool { kind == .blank || kind == .filled }
}

/// 剧情选择的一段。选完以后下一段由服务器给。
public struct QZStoryStep: Equatable, Codable, Sendable {
    public var id: String, text: String, options: [QZItem], terminal: Bool
    public init(id: String, text: String, options: [QZItem], terminal: Bool = false) {
        self.id = id; self.text = text; self.options = options; self.terminal = terminal
    }
}

public enum QZBody: Equatable, Sendable {
    case choice([QZItem])
    case image([QZItem])
    case spell(slots: [QZSlot], pool: [String])
    /// `word`：排好以后捋出来的词。现有配置还没有这个字段，nil 时按没有词来演。
    case order([QZItem], word: String?)
    case match(left: [QZItem], right: [QZItem])
    case sorting(bins: [QZItem], items: [QZItem])
    case story(QZStoryStep)

    public var kind: QZKind {
        switch self {
        case .choice: .choice
        case .image: .image
        case .spell: .spell
        case .order: .order
        case .match: .match
        case .sorting: .sorting
        case .story: .story
        }
    }
}

public struct QZQuestion: Identifiable, Equatable, Sendable {
    public var id: String, title: String, body: QZBody, canHint: Bool
    /// 连线、分类逐项判：服务器已经认下的那部分。杀掉重进也靠它摆回原样。
    public var confirmed: QZPayload?
    public init(id: String, title: String, body: QZBody, canHint: Bool = false, confirmed: QZPayload? = nil) {
        self.id = id; self.title = title; self.body = body; self.canHint = canHint; self.confirmed = confirmed
    }
}

// MARK: - 交上去的（和现有玩法逐字段一致，只报玩家做了什么，不报对错）

public enum QZPayload: Equatable, Sendable {
    /// 选择、选图：qa pick `{mode:"pick",index,optionId}`
    case pick(index: Int, optionID: String)
    /// 选字：hangman `{slots:{"格号":"字"}}`
    case slots([Int: String])
    /// 排序：sort `{order:[id]}`
    case order([String])
    /// 连线：match `{pairs:[[左id,右id]]}`。逐对交，一次只放刚推上去的那一对。
    case pairs([QZPair])
    /// 分类：classify `{placement:{条目id:类id}}`。一轮交一次，放这一轮划开的那些。
    case placement([String: String])
    /// 剧情选择：branch `{index,optionId}`
    case branch(index: Int, optionID: String)

    public var json: [String: Any] {
        switch self {
        case let .pick(index, id): ["mode": "pick", "index": index, "optionId": id]
        case let .slots(map): ["slots": Dictionary(uniqueKeysWithValues: map.map { (String($0.key), $0.value) })]
        case let .order(ids): ["order": ids]
        case let .pairs(list): ["pairs": list.map { [$0.left, $0.right] }]
        case let .placement(map): ["placement": map]
        case let .branch(index, id): ["index": index, "optionId": id]
        }
    }
}

public struct QZPair: Equatable, Codable, Sendable {
    public var left: String, right: String
    public init(left: String, right: String) { self.left = left; self.right = right }
}

// MARK: - 服务器的回执

public struct QZVerdict: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        case right
        case wrong
        /// 连线、分类：这一对（这一轮）对了，还没做完。
        case step
        /// 剧情选择：写完这一句，接下一段。
        case next(QZStoryStep)
        /// 剧情选择走到头，没有对错。
        case ended
    }
    public var outcome: Outcome
    /// 服务器给的回应，原样显示；空就不显示。
    public var reply: String
    /// 错的是哪几条（条目 id）。分类靠它拽住分错的那句。服务器没说就是 nil，画面不许自己猜。
    public var wrongIDs: [String]?
    /// 多少秒以后才能再交。
    public var cooldown: Double
    public init(_ outcome: Outcome, reply: String = "", wrongIDs: [String]? = nil, cooldown: Double = 0) {
        self.outcome = outcome; self.reply = reply; self.wrongIDs = wrongIDs; self.cooldown = cooldown
    }
}

// MARK: - 题和外壳之间

/// 一种题的画面只收这些。题自己不发请求、不震动、不管返回。
public struct QZContext: Equatable, Sendable {
    public var look: QZLook, palette: QZPalette, pet: QZPet, reduced: Bool
    /// 题面底边到「继续」按钮上沿，题只能画在这一块里（点）。
    public var width: Double, top: Double, bottom: Double
    public init(look: QZLook, palette: QZPalette = .standard, pet: QZPet = .peng, reduced: Bool = false,
                width: Double = 390, top: Double = 150, bottom: Double = 800) {
        self.look = look; self.palette = palette; self.pet = pet; self.reduced = reduced
        self.width = width; self.top = top; self.bottom = bottom
    }
}

public enum QZEvent: Equatable, Sendable {
    /// 玩家动了手：答错以后靠它回到可以再答。
    case touched
    /// 正在拖。外壳据此锁住左边缘返回。
    case dragging(Bool)
    case submit(QZPayload)
    case hint
    /// 答对（或剧情走完）的收尾演完了，外壳可以显示回应和「继续」。
    case settled
    /// 震动只报名字：tap grab drop snap refuse right wrong
    case feel(String)
}

/// 宠物在这一种题里说什么、等多久再出来。台词里的 {pet} 由外壳换成名字。
public struct QZPetCue: Equatable, Sendable {
    public var right: [String], rightAfterMiss: [String], wrong: [String], waitRight: Double, waitWrong: Double
    public init(right: [String], rightAfterMiss: [String], wrong: [String], waitRight: Double = 1.3, waitWrong: Double = 1.75) {
        self.right = right; self.rightAfterMiss = rightAfterMiss; self.wrong = wrong
        self.waitRight = waitRight; self.waitWrong = waitWrong
    }
}

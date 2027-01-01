import Foundation
import SRCore
import SRSkins

// 七种题共用的口子。只有组长改这个文件，各代理只读。
// 对错全部由服务器定：这里没有任何一处能算出对错，题面里也没有答案。
// 主题、配色、宠物、震动用 SRCore 的，颜色用 SRSkins 的，不另起名字。

public enum QZKind: String, CaseIterable, Codable, Sendable { case choice, image, spell, order, match, sorting, story }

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
    /// 空格子露在缺口外面的那几笔。没有就画一个空缺口。
    public var stub: QZStub?
    public init(index: Int, kind: Kind, char: String = "", stub: QZStub? = nil) { self.index = index; self.kind = kind; self.char = char; self.stub = stub }
    public var isFillable: Bool { kind == .blank || kind == .filled }
}

/// 选字的残字：只有轮廓，没有字。单位是千分之一个字，y 朝下，0 是基线。
public struct QZStub: Equatable, Codable, Sendable {
    /// 整个字的框（左、上、右、下）；缺口往哪边偏；一圈一个数组 x y x y…，奇偶填充。
    public let box: [Double], o: [Double], d: [[Double]]
    /// 个数不对、有不是数的、框是反的：当没有。
    public init?(box: [Double], o: [Double], d: [[Double]]) {
        let fine: (Double) -> Bool = { $0.isFinite && abs($0) < 100_000 }
        guard box.count == 4, o.count == 2, box.allSatisfy(fine), box[2] > box[0], box[3] > box[1], o.allSatisfy({ $0.isFinite && abs($0) < 0.5 }),
              d.allSatisfy({ $0.count >= 6 && $0.count % 2 == 0 && $0.allSatisfy(fine) }) else { return nil }
        self.box = box; self.o = o; self.d = d
    }
}

/// 剧情选择的一段。选完以后下一段由服务器给。
public struct QZStoryStep: Equatable, Codable, Sendable {
    /// `title`：这一段的小标题（合同里的 title），多半是空的。
    public var id: String, title: String, text: String, options: [QZItem], terminal: Bool
    public init(id: String, title: String = "", text: String, options: [QZItem], terminal: Bool = false) {
        self.id = id; self.title = title; self.text = text; self.options = options; self.terminal = terminal
    }
}

public enum QZBody: Equatable, Sendable {
    case choice([QZItem])
    case image([QZItem])
    case spell(slots: [QZSlot], pool: [String])
    /// `word`：排好以后捋出来的词。打开时多半是 nil，判对以后由 `QZVerdict.word` 补上；一直没有就按没有词来演。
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

/// 选择题带的证据表。行和选项同一个次序、同一个 id，交卷仍是选了第几个。字段照小程序 contract.js 的 `tableOf()`。
public struct QZTable: Equatable, Codable, Sendable {
    public struct Row: Equatable, Codable, Sendable {
        public var id: String, cells: [String]
        public init(id: String, cells: [String]) { self.id = id; self.cells = cells }
    }
    /// 一条规则：编号和正文。
    public struct Rule: Equatable, Codable, Sendable {
        public var k: String, t: String
        public init(k: String, t: String) { self.k = k; self.t = t }
    }
    public var columns: [String], rows: [Row], rules: [Rule]
    /// 划掉的行按它记着；哪个账号的哪一局由外壳另给。
    public var memo: String
    /// 以前选错的是哪一行、违反了第几条规则（从 1 数，0 是没说）。服务器给的，重进时照它标出来。
    public var wrongID: String?, wrongRule: Int
    public init(columns: [String], rows: [Row], rules: [Rule] = [], memo: String = "", wrongID: String? = nil, wrongRule: Int = 0) {
        self.columns = columns; self.rows = rows; self.rules = rules; self.memo = memo; self.wrongID = wrongID; self.wrongRule = wrongRule
    }
}

public struct QZQuestion: Identifiable, Equatable, Sendable {
    public var id: String, title: String, body: QZBody, canHint: Bool
    /// 连线、分类逐项判：服务器已经认下的那部分。杀掉重进也靠它摆回原样。
    public var confirmed: QZPayload?
    /// 分类做完了几轮（空的类也算一轮）。
    public var rounds: Int
    /// 排序答错过以后服务器给的。杀掉重进也靠它再露出来。
    public var peek: QZPeek?
    /// 排序：作者填了大词。没填就不画大词，右边让给字。
    public var hasWord = true
    /// 多选：选好几个再一起交。只有选择题用。
    public var isMulti = false
    public var checkSteps = true
    public var revision = ""
    public var lead = ""
    /// 限时：拿到题那一刻还剩几秒，能动手了才开始走。不限就是 nil。
    public var limit: Double?
    /// 选择题带证据表。没有就是普通的选择题。
    public var table: QZTable?
    public init(id: String, title: String, body: QZBody, canHint: Bool = false, confirmed: QZPayload? = nil, rounds: Int = 0, peek: QZPeek? = nil) {
        self.id = id; self.title = title; self.body = body; self.canHint = canHint; self.confirmed = confirmed; self.rounds = rounds; self.peek = peek
    }
}

/// 排序答错过以后，每一条右边露出它那一截大字：整个词，和每一条该露第几截（从 0 数）。只有服务器给，手机不推。
public struct QZPeek: Equatable, Sendable {
    public var text: String, at: [String: Int]
    public init(text: String, at: [String: Int]) { self.text = text; self.at = at }
    /// 有字，而且每一条都有、都在范围里，才算数。
    public func fits(_ ids: [String]) -> Bool {
        !text.allSatisfy(\.isWhitespace) && !ids.isEmpty && ids.allSatisfy { id in at[id].map { ids.indices.contains($0) } ?? false }
    }
}

// MARK: - 交上去的（和现有玩法逐字段一致，只报玩家做了什么，不报对错）

public enum QZPayload: Equatable, Sendable {
    /// 选择、选图：qa pick `{mode:"pick",index,optionId}`
    case pick(index: Int, optionID: String)
    /// 多选：qa pick `{mode:"pick",optionIds:[id]}`，按选项的顺序。
    case picks([String])
    /// 选字：hangman `{slots:{"格号":"字"}}`
    case slots([Int: String])
    /// 排序：sort `{order:[id]}`
    case order([String])
    /// 连线：match `{pairs:[[左id,右id]]}`。逐对交，一次只放刚推上去的那一对。
    case pairs([QZPair])
    /// 分类：classify `{placement:{条目id:类id}}`，整份。
    case placement([String: String])
    /// 分类的一轮：这一轮的类、画面从上到下还剩的每一条、划到这一类的。按类的顺序一轮一轮来，最后两类一次分完。
    case round(bin: String, rows: [String], inside: [String])
    /// 剧情选择：branch `{index,optionId}`
    case branch(index: Int, optionID: String)

    public var json: [String: Any] {
        switch self {
        case let .pick(index, id): ["mode": "pick", "index": index, "optionId": id]
        case let .picks(ids): ["mode": "pick", "optionIds": ids]
        case let .slots(map): ["slots": Dictionary(uniqueKeysWithValues: map.map { (String($0.key), $0.value) })]
        case let .order(ids): ["order": ids]
        case let .pairs(list): ["pairs": list.map { [$0.left, $0.right] }]
        case let .placement(map): ["placement": map]
        case let .round(bin, rows, inside): ["cat": bin, "rows": rows, "in": inside]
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
    /// 逐项判：服务器判到第几次、已经认下的全部。有它就以它为准，手机不自己拼。
    public var seq: Int?
    public var confirmed: QZPayload?, rounds: Int?
    /// 排序：答错以后露的字；答对以后的大词。都是服务器给了才有。
    public var peek: QZPeek?, word: String?
    /// 证据表：选错的那一行违反了第几条规则，从 1 数。0 是服务器没说。
    public var rule = 0
    public init(_ outcome: Outcome, reply: String = "", wrongIDs: [String]? = nil, cooldown: Double = 0, seq: Int? = nil, confirmed: QZPayload? = nil, rounds: Int? = nil,
                peek: QZPeek? = nil, word: String? = nil) {
        self.outcome = outcome; self.reply = reply; self.wrongIDs = wrongIDs; self.cooldown = cooldown; self.seq = seq; self.confirmed = confirmed; self.rounds = rounds
        self.peek = peek; self.word = word
    }
}

// MARK: - 题和外壳之间

/// 一种题的画面只收这些。题自己不发请求、不震动、不管返回。
public struct QZContext: Equatable, Sendable {
    public var look: Look, palette: Palette, pet: Pet, reduced: Bool
    /// 题面底边到「继续」按钮下沿，题只能画在这一块里（点）；做题时按钮还没出来。
    public var width: Double, top: Double, bottom: Double
    /// 交上来没收的次数（冷却没完、服务器没收）。变了就放开正在等的那份（各题的 `release()`），不算错。
    public var refusals = 0
    /// 杀掉重进时找回来的那一份选的是第几项。只有选择题用：回执来了坏在那一项上。没有就是 nil。
    public var lastPick: Int?
    /// 同上，多选找回来的那几项。
    public var lastPicks: [String] = []
    public init(look: Look, palette: Palette = .standard, pet: Pet = .peng, reduced: Bool = false,
                width: Double = 390, top: Double = 150, bottom: Double = 800) {
        self.look = look; self.palette = palette; self.pet = pet; self.reduced = reduced
        self.width = width; self.top = top; self.bottom = bottom
    }
    public var skin: Skin { .of(look, palette) }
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
    /// 震动只报名字，怎么震由 Feel/ 那张表定。
    case feel(FeelCue)
}

/// 宠物在这一种题里说什么、等多久再出来。台词里的 {pet} 由外壳换成名字。
public struct QZPetCue: Equatable, Sendable {
    public var right: [String], rightAfterMiss: [String], wrong: [String], waitRight: Double, waitWrong: Double
    public init(right: [String], rightAfterMiss: [String], wrong: [String], waitRight: Double = 1.3, waitWrong: Double = 1.75) {
        self.right = right; self.rightAfterMiss = rightAfterMiss; self.wrong = wrong
        self.waitRight = waitRight; self.waitWrong = waitWrong
    }
}

// MARK: - 题目多用的三种颜色（原型 core.js 的 theme()、各题的 NEON）

public extension Skin {
    /// 比正文更深（浅底）或更亮（深底）的墨。
    var deep: RGBA { isLight ? ink.mixed(RGBA(0x0c0a08), 0.55) : ink.mixed(RGBA(0xffffff), 0.25) }
    var gold: RGBA { isLight ? RGBA(0xB8842B) : RGBA(0xEDBB5C) }
    /// 城市主题的灯管色，跟配色走。
    var neon: RGBA {
        switch palette {
        case .standard: RGBA(0xff4a63)
        case .white: RGBA(0xff5a4a)
        case .blue: RGBA(0xff4f8b)
        case .red: RGBA(0xffb03a)
        case .yellow: RGBA(0xff6a3d)
        }
    }
}

public extension RGBA {
    func mixed(_ other: RGBA, _ t: Double) -> RGBA {
        var c = self
        c.r += (other.r - r) * t; c.g += (other.g - g) * t; c.b += (other.b - b) * t; c.a += (other.a - a) * t
        return c
    }
}

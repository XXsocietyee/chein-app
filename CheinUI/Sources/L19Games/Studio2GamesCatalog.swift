import CheinDesign
import Foundation

// studio2-games · the 42 games an author can add to a chapter, in six groups, and the rows each one is written with.
// Names, hints and groups follow handoff/ui2-1222/r2-phones.html #gp. The form is data: every game lists its row
// types and limits here, so the write page is one form, not 42 screens.

/// One row of the writing form.
public struct Studio2GamesRow: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case question, answer, options, order, pairs, groups, number, count, window, picture, none
    }

    public var kind: Kind
    /// `question`: false when the line is optional.
    public var required = true
    /// Items for options / order / pairs / groups, characters for answer, the value for count.
    public var range: ClosedRange<Int> = 0...0
    /// `options`: how many must be marked correct (0 = none are).
    public var correct = 0
    /// `options`: fixed labels the author cannot change (true / false).
    public var fixed: [CheinCopy] = []
    /// `answer`: the letters the player picks from (spelling game), distinct characters.
    public var pool: ClosedRange<Int>?
    /// `count`: the unit and the starting value.
    public var unit: CheinCopy?
    public var start = 0
    /// `pairs`: the right side is a level instead of text (mixer).
    public var levels: ClosedRange<Int>?
    /// `answer`: what the answer is called on this game; `options`: the section title.
    public var label: CheinCopy?
    /// `options`: every choice has its own result line (选了之后), at most 300 characters.
    public var outcomes = false
    /// `options`: the way through for players who cannot be on site (到不了现场也能过关).
    public var offsite = false
    /// `pairs`: two lists of the same length with one right item on each side (barter).
    public var pick = false
    /// `answer`: a fixed prefix; the author types the ending (scan: `CHEIN-`).
    public var code: String?
    /// `count`: the value is one of these labels (photoCheck).
    public var choices: [CheinCopy] = []

    static let question = Studio2GamesRow(kind: .question)
    static let note = Studio2GamesRow(kind: .question, required: false)
    static let nothing = Studio2GamesRow(kind: .none)
    static let window = Studio2GamesRow(kind: .window)
    static let number = Studio2GamesRow(kind: .number, range: 0...999_999)
    static let picture = Studio2GamesRow(kind: .picture)
    static let offsite = Studio2GamesRow(
        kind: .options, range: 2...2, correct: 1,
        label: CheinCopy(zh: "到不了现场也能过关", en: "For players who cannot be there"), offsite: true
    )

    static func outcomes(_ range: ClosedRange<Int>) -> Self {
        Studio2GamesRow(kind: .options, range: range, outcomes: true)
    }

    static func options(_ range: ClosedRange<Int>, correct: Int, fixed: [CheinCopy] = []) -> Self {
        Studio2GamesRow(kind: .options, range: range, correct: correct, fixed: fixed)
    }

    static func order(_ range: ClosedRange<Int>) -> Self { Studio2GamesRow(kind: .order, range: range) }
    static func groups(_ range: ClosedRange<Int>) -> Self { Studio2GamesRow(kind: .groups, range: range) }

    static func pairs(_ range: ClosedRange<Int>, levels: ClosedRange<Int>? = nil, pick: Bool = false) -> Self {
        Studio2GamesRow(kind: .pairs, range: range, levels: levels, pick: pick)
    }

    static func answer(_ range: ClosedRange<Int>, pool: ClosedRange<Int>? = nil, label: CheinCopy? = nil, code: String? = nil) -> Self {
        Studio2GamesRow(kind: .answer, range: range, pool: pool, label: label, code: code)
    }

    static func count(_ range: ClosedRange<Int>, _ unit: CheinCopy, start: Int, choices: [CheinCopy] = []) -> Self {
        Studio2GamesRow(kind: .count, range: range, unit: unit, start: start, choices: choices)
    }
}

public struct Studio2GamesGame: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: CheinCopy
    public let hint: CheinCopy
    /// SF Symbol for the icon tile.
    public let symbol: String
    public let rows: [Studio2GamesRow]

    /// The row the game is about (the first one that is not the question).
    public var main: Studio2GamesRow { rows.first { $0.kind != .question } ?? rows[0] }
    public func row(_ kind: Studio2GamesRow.Kind) -> Studio2GamesRow? { rows.first { $0.kind == kind } }
}

public struct Studio2GamesPicture: Identifiable, Equatable, Sendable {
    public let id: String
    public let symbol: String
    public let name: CheinCopy
}

public struct Studio2GamesGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: CheinCopy
    public let games: [Studio2GamesGame]
}

public enum Studio2GamesCatalog {
    private static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }
    private static let seconds = c("秒", "s")
    private static func g(_ id: String, _ zh: String, _ en: String, _ hz: String, _ he: String, _ symbol: String, _ rows: [Studio2GamesRow]) -> Studio2GamesGame {
        Studio2GamesGame(id: id, name: c(zh, en), hint: c(hz, he), symbol: symbol, rows: rows)
    }

    public static let groups: [Studio2GamesGroup] = [
        Studio2GamesGroup(id: "random", title: c("随机与计时", "Chance and timing"), games: [
            g("coinFlip", "抛硬币", "Coin flip", "", "", "centsign.circle", [.nothing]),
            g("diceRoll", "掷骰子", "Roll the dice", "", "", "die.face.5", [.nothing]),
            g("reaction", "反应挑战", "Reaction", "", "", "bolt", [.note, .count(300...10_000, c("毫秒", "ms"), start: 1_000)]),
            g("ballShake", "摇动挑战", "Shake", "摇够次数就过关", "Shake enough times to pass", "iphone.radiowaves.left.and.right", [.note, .count(3...24, c("次", "times"), start: 10)]),
            g("quietHold", "静止保持", "Hold still", "拿稳几秒，不要动", "Hold steady for a few seconds", "hand.raised", [.note, .count(2...15, seconds, start: 5)]),
            g("countdown", "倒计时", "Countdown", "时间到之前按下去", "Press before time runs out", "hourglass", [.note, .count(3...30, seconds, start: 10)]),
            g("stopwatch", "秒表", "Stopwatch", "凭感觉停在指定的秒数", "Stop on the second by feel", "stopwatch", [.note, .count(2...30, seconds, start: 5)]),
            g("random", "随机抽取", "Random draw", "从你写的几项里抽一个", "Draw one of the items you write", "shuffle", [.note, .options(2...8, correct: 0)]),
        ]),
        Studio2GamesGroup(id: "quiz", title: c("问答与剧情", "Questions and story"), games: [
            g("qa", "知识问答", "Quiz", "2 到 8 个选项，一个对的", "2 to 8 options, one right", "text.bubble", [.question, .options(2...8, correct: 1)]),
            g("branch", "剧情分支", "Story branch", "每个选择有自己的结果", "Each choice has its own result", "arrow.triangle.branch", [.question, .outcomes(2...4)]),
            g("trueFalse", "判断题", "True or false", "真的还是假的", "True or not", "checkmark.circle", [.question, .options(2...2, correct: 1, fixed: [c("对", "True"), c("错", "False")])]),
            g("typeIn", "输入短答", "Short answer", "打出一样的字才算对", "Type the same words to pass", "character.cursor.ibeam", [.question, .answer(1...20)]),
            g("estimate", "数字估算", "Estimate", "猜一个数，差一点也算", "Guess a number, close counts", "chart.bar", [.question, .number]),
            g("predict", "结果预测", "Predict", "猜猜接下来会怎样", "Guess what happens next", "lightbulb", [.question, .options(2...8, correct: 1)]),
            g("blindTaste", "盲猜风味", "Taste guess", "看线索，猜味道", "Guess the flavour from clues", "cup.and.saucer", [.question, .options(2...6, correct: 1)]),
            g("profile", "偏好画像", "Preferences", "选你喜欢的，给一段话", "Pick what you like, get a line", "person.crop.circle", [.question, .outcomes(2...6)]),
            g("note", "封存短笺", "Sealed note", "写一张，只有自己看", "Write one only you will see", "envelope", [.question]),
            g("diyName", "自由命名", "Name it", "给它起个名字", "Give it a name", "pencil", [.question]),
            g("musicCorner", "音乐角", "Music corner", "听一段，认出来", "Listen and name it", "music.note", [.question, .options(3...8, correct: 1)]),
        ]),
        Studio2GamesGroup(id: "order", title: c("排序、配对与交换", "Order, pairs and swaps"), games: [
            g("sort", "顺序排列", "Put in order", "", "", "arrow.up.arrow.down", [.question, .order(2...8)]),
            g("match", "左右配对", "Match pairs", "左边连右边", "Join left to right", "point.3.connected.trianglepath.dotted", [.question, .pairs(2...4)]),
            g("classify", "双组分类", "Two groups", "每样东西放进一组", "Put each thing in a group", "square.split.2x1", [.question, .groups(2...8)]),
            g("compare", "比较双选", "Pick two", "挑出符合的两项", "Pick the two that fit", "chart.bar.xaxis", [.question, .options(3...8, correct: 2)]),
            g("pricePair", "价格配对", "Price pair", "找出对的两个价签", "Find the two right price tags", "tag", [.question, .options(3...8, correct: 2)]),
            g("silentOrder", "默契排序", "Silent order", "不说话，一起排好", "Put it in order without talking", "list.number", [.question, .order(2...8)]),
            g("barter", "物品交换", "Swap", "用一件换一件", "Trade one thing for another", "arrow.left.arrow.right", [.question, .pairs(2...4, pick: true)]),
        ]),
        Studio2GamesGroup(id: "image", title: c("图像与文字", "Pictures and words"), games: [
            g("scratchCard", "刮刮卡", "Scratch card", "", "", "rectangle.dashed", [.answer(1...16, label: c("刮开后的字", "Under the scratch"))]),
            g("jigsaw", "九宫格拼图", "Nine-tile puzzle", "把九块拼回去", "Put the nine tiles back", "square.grid.3x3", [.picture]),
            g("bingo", "九宫格连线", "Bingo", "连成三格就过关", "Three in a row to pass", "circle.grid.3x3", [.note, .options(9...9, correct: 0)]),
            g("hiddenObject", "寻找目标", "Find it", "在一堆里找到它", "Find it in the crowd", "magnifyingglass", [.question, .options(3...8, correct: 1)]),
            g("imageGuess", "看图猜物", "Guess the picture", "看一眼，说是什么", "One look, say what it is", "photo", [.question, .picture, .options(2...6, correct: 1)]),
            g("hangman", "猜字拼词", "Spell it", "一个字一个字猜", "Guess one letter at a time", "textformat.abc", [.note, .answer(2...8, pool: 5...16)]),
        ]),
        Studio2GamesGroup(id: "explore", title: c("探索与档案", "Explore and record"), games: [
            g("scan", "扫指定码", "Scan a code", "扫到贴在现场的码", "Scan the code on site", "qrcode.viewfinder", [.answer(3...24, label: c("码", "Code"), code: "CHEIN-"), .offsite]),
            g("walk", "距离探索", "Walk a distance", "走够 10 到 300 米", "Walk 10 to 300 metres", "figure.walk", [.note, .count(10...300, c("米", "m"), start: 50), .offsite]),
            g("photoCheck", "图像识别", "Photo match", "拍到指定的东西", "Take a photo of the right thing", "camera", [
                .question,
                .count(0...2, c("", ""), start: 0, choices: [c("矩形", "Rectangle"), c("文字", "Text"), c("条码", "Barcode")]),
                .offsite,
            ]),
            g("compass", "方向探索", "Face a direction", "转到对的方向", "Turn to the right direction", "safari", [.note, .count(0...359, c("度", "°"), start: 90), .offsite]),
            g("steps", "步数", "Steps", "走够 5 到 300 步", "Walk 5 to 300 steps", "shoeprints.fill", [.note, .count(5...300, c("步", "steps"), start: 30), .offsite]),
        ]),
        Studio2GamesGroup(id: "create", title: c("创作与时段", "Make and time"), games: [
            g("timeWindow", "限时开放", "Open hours", "只在这段时间能答", "Answer only in this window", "clock", [.question, .window, .offsite]),
            g("slowTask", "慢动作任务", "Slow task", "慢慢做，做满几秒", "Take it slow for a few seconds", "tortoise", [.question, .count(2...30, seconds, start: 8)]),
            g("shout", "发声挑战", "Shout", "喊出来，或者点四下", "Shout it, or tap four times", "megaphone", [.note]),
            g("mixer", "声音混合", "Mixer", "推到对的位置", "Push to the right level", "slider.vertical.3", [.note, .pairs(2...4, levels: 0...3)]),
            g("dailySign", "每日签到", "Daily check-in", "来一次，盖一次", "Come once, stamp once", "calendar.badge.checkmark", [.nothing]),
        ]),
    ]

    public static let all: [Studio2GamesGame] = groups.flatMap(\.games)

    /// The ten built-in pictures for 九宫格拼图 and 看图猜物 (ids as the studio engine reads them).
    public static let pictures: [Studio2GamesPicture] = [
        Studio2GamesPicture(id: "moon", symbol: "moon.fill", name: c("月亮", "Moon")),
        Studio2GamesPicture(id: "sun", symbol: "sun.max.fill", name: c("太阳", "Sun")),
        Studio2GamesPicture(id: "star", symbol: "star.fill", name: c("星星", "Star")),
        Studio2GamesPicture(id: "leaf", symbol: "leaf.fill", name: c("叶子", "Leaf")),
        Studio2GamesPicture(id: "key", symbol: "key.fill", name: c("钥匙", "Key")),
        Studio2GamesPicture(id: "boat", symbol: "sailboat.fill", name: c("帆船", "Boat")),
        Studio2GamesPicture(id: "bird", symbol: "bird.fill", name: c("鸟", "Bird")),
        Studio2GamesPicture(id: "clock", symbol: "clock.fill", name: c("时钟", "Clock")),
        Studio2GamesPicture(id: "door", symbol: "door.left.hand.closed", name: c("门", "Door")),
        Studio2GamesPicture(id: "bell", symbol: "bell.fill", name: c("铃铛", "Bell")),
    ]

    public static func picture(_ id: String) -> Studio2GamesPicture? { pictures.first { $0.id == id } }

    public static func game(_ id: String) -> Studio2GamesGame? { all.first { $0.id == id } }

    public static func group(of id: String) -> Studio2GamesGroup? { groups.first { $0.games.contains { $0.id == id } } }

    /// Matches the name and the hint in both languages, never the group title. Empty text lists everything.
    public static func search(_ text: String) -> [Studio2GamesGroup] {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return groups }
        func hit(_ copy: CheinCopy) -> Bool {
            copy.zh.localizedCaseInsensitiveContains(q) || copy.en.localizedCaseInsensitiveContains(q)
        }
        return groups.compactMap { group in
            let games = group.games.filter { hit($0.name) || hit($0.hint) }
            return games.isEmpty ? nil : Studio2GamesGroup(id: group.id, title: group.title, games: games)
        }
    }

    /// Ids that break the catalog (duplicates, no rows). Empty in a good build; the page shows its error state otherwise.
    public static var problems: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for game in all {
            if !seen.insert(game.id).inserted || game.rows.isEmpty { out.append(game.id) }
        }
        return out
    }
}

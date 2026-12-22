import CheinDesign
import Foundation

// studio2-games · what the author types, the value handed back to the chapter, the checks for every row type and the
// shuffle used by 试一下. Answers stay on the author's device: every type here hides its content from descriptions,
// mirrors and logs.

public struct Studio2GamesPair: Codable, Equatable, Sendable {
    public var left: String
    public var right: String
    /// The mixer's level for this track.
    public var level: Int

    public init(left: String = "", right: String = "", level: Int = 0) {
        self.left = left
        self.right = right
        self.level = level
    }
}

public struct Studio2GamesBin: Codable, Equatable, Sendable {
    public var name: String
    public var items: [String]

    public init(name: String = "", items: [String] = [""]) {
        self.name = name
        self.items = items
    }
}

/// Everything typed for one game. Only the fields of the game's rows are used.
public struct Studio2GamesContent: Codable, Equatable, Sendable {
    public var answer = ""
    public var pool = ""
    public var options: [String] = []
    /// branch / profile: what happens after each choice, in the order of `options`.
    public var outcomes: [String] = []
    /// Indexes into `options` that are right. barter: the right row on each side, `[left, right]`.
    public var correct: [Int] = []
    /// In the right order.
    public var order: [String] = []
    public var pairs: [Studio2GamesPair] = []
    public var bins: [Studio2GamesBin] = []
    /// Typed as text so a half-typed number is kept as it is.
    public var number = ""
    public var tolerance = ""
    /// estimate: the unit of the number, for example 分钟.
    public var unit = ""
    /// jigsaw / imageGuess: one of `Studio2GamesCatalog.pictures`.
    public var picture = ""
    public var count = 0
    /// Minutes after midnight.
    public var windowStart = 9 * 60
    public var windowEnd = 18 * 60

    public init() {}

    /// The empty form for a game: the minimum number of rows, the count's starting value, fixed labels filled in.
    public static func blank(for game: Studio2GamesGame, lang: CheinLang = .zh) -> Studio2GamesContent {
        var content = Studio2GamesContent()
        for row in game.rows {
            switch row.kind {
            case .options:
                content.options = row.fixed.isEmpty ? Array(repeating: "", count: row.range.lowerBound) : row.fixed.map { $0.text(lang) }
                if row.outcomes { content.outcomes = Array(repeating: "", count: row.range.lowerBound) }
            case .order:
                content.order = Array(repeating: "", count: row.range.lowerBound)
            case .pairs:
                content.pairs = (0..<row.range.lowerBound).map { i in
                    Studio2GamesPair(level: row.levels.map { min($0.upperBound, $0.lowerBound + 1 + i) } ?? 0)
                }
            case .groups:
                content.bins = [Studio2GamesBin(), Studio2GamesBin()]
            case .count:
                content.count = row.start
            default:
                break
            }
        }
        return content
    }
}

extension Studio2GamesContent: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "Studio2GamesContent(hidden)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:], displayStyle: .struct) }
}

/// The finished game handed back to the chapter.
public struct Studio2GamesPick: Codable, Equatable, Sendable {
    public var gameID: String
    public var question: String
    public var content: Studio2GamesContent

    public init(gameID: String, question: String, content: Studio2GamesContent) {
        self.gameID = gameID
        self.question = question
        self.content = content
    }
}

extension Studio2GamesPick: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "Studio2GamesPick(\(gameID), hidden)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["gameID": gameID], displayStyle: .struct) }
}

/// What is wrong with a form. The first issue of a row shows under that row.
public enum Studio2GamesIssue: Equatable, Sendable {
    case questionMissing
    case answerMissing
    case answerLength(ClosedRange<Int>)
    case poolRepeats
    case poolCount(ClosedRange<Int>)
    case poolMissesAnswer
    case emptyItem
    case tooFew(Int)
    case tooMany(Int)
    case repeated
    case noCorrect
    case onlyOneCorrect
    case needTwoCorrect
    case pairIncomplete
    case levelRange(ClosedRange<Int>)
    case groupUnnamed
    case groupEmpty
    case groupTotal(ClosedRange<Int>)
    case numberMissing
    case numberRange(ClosedRange<Int>)
    case toleranceInvalid
    case countRange(ClosedRange<Int>)
    case windowSame
    case textTooLong(Int)
    case outcomeMissing
    case codeMissing
    case codeInvalid(ClosedRange<Int>)
    case optionShowsCode
    case markBothSides
    case pictureMissing
    case unitMissing

    public var copy: CheinCopy {
        switch self {
        case .questionMissing: CheinCopy(zh: "写一个问题", en: "Write a question")
        case .answerMissing: CheinCopy(zh: "写答案", en: "Write the answer")
        case .answerLength(let r): CheinCopy(zh: "答案 \(r.lowerBound) 到 \(r.upperBound) 个字", en: "Answer: \(r.lowerBound) to \(r.upperBound) characters")
        case .poolRepeats: CheinCopy(zh: "备选字有重复", en: "Letters repeat")
        case .poolCount(let r): CheinCopy(zh: "备选字 \(r.lowerBound) 到 \(r.upperBound) 个", en: "\(r.lowerBound) to \(r.upperBound) letters")
        case .poolMissesAnswer: CheinCopy(zh: "备选字里要有答案的每个字", en: "Letters must include the whole answer")
        case .emptyItem: CheinCopy(zh: "有空的项", en: "An item is empty")
        case .tooFew(let n): CheinCopy(zh: "至少 \(n) 项", en: "At least \(n)")
        case .tooMany(let n): CheinCopy(zh: "最多 \(n) 项", en: "At most \(n)")
        case .repeated: CheinCopy(zh: "有重复的项", en: "Two items are the same")
        case .noCorrect: CheinCopy(zh: "还没选对的一项", en: "Mark the right one")
        case .onlyOneCorrect: CheinCopy(zh: "只能有一个对的", en: "Only one can be right")
        case .needTwoCorrect: CheinCopy(zh: "选两个对的", en: "Mark two right ones")
        case .pairIncomplete: CheinCopy(zh: "每对两边都要写", en: "Fill both sides of each pair")
        case .levelRange(let r): CheinCopy(zh: "位置 \(r.lowerBound) 到 \(r.upperBound)", en: "Level \(r.lowerBound) to \(r.upperBound)")
        case .groupUnnamed: CheinCopy(zh: "两组都要起名", en: "Name both groups")
        case .groupEmpty: CheinCopy(zh: "两组都要放东西", en: "Put something in both groups")
        case .groupTotal(let r): CheinCopy(zh: "一共 \(r.lowerBound) 到 \(r.upperBound) 样", en: "\(r.lowerBound) to \(r.upperBound) things in all")
        case .numberMissing: CheinCopy(zh: "写一个整数", en: "Write a whole number")
        case .numberRange(let r): CheinCopy(zh: "\(r.lowerBound) 到 \(r.upperBound)", en: "\(r.lowerBound) to \(r.upperBound)")
        case .toleranceInvalid: CheinCopy(zh: "误差写一个整数", en: "Tolerance must be a whole number")
        case .countRange(let r): CheinCopy(zh: "\(r.lowerBound) 到 \(r.upperBound)", en: "\(r.lowerBound) to \(r.upperBound)")
        case .windowSame: CheinCopy(zh: "开始和结束不能相同", en: "Start and end must differ")
        case .textTooLong(let n): CheinCopy(zh: "每项最多 \(n) 字，不能有 | 或换行", en: "One line, at most \(n) characters, no |")
        case .outcomeMissing: CheinCopy(zh: "每个选择都要写选了之后", en: "Write what happens after each choice")
        case .codeMissing: CheinCopy(zh: "写码的结尾", en: "Write the end of the code")
        case .codeInvalid(let r): CheinCopy(zh: "结尾 \(r.lowerBound) 到 \(r.upperBound) 个字母或数字", en: "\(r.lowerBound) to \(r.upperBound) letters or digits")
        case .optionShowsCode: CheinCopy(zh: "选项里不能有码", en: "Options must not show the code")
        case .markBothSides: CheinCopy(zh: "两边各标一个对的", en: "Mark one right item on each side")
        case .pictureMissing: CheinCopy(zh: "选一张图", en: "Choose a picture")
        case .unitMissing: CheinCopy(zh: "写单位", en: "Write the unit")
        }
    }
}

public enum Studio2GamesValidator {
    private static func clean(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    private static func hasRepeats(_ items: [String]) -> Bool {
        let filled = items.map(clean).filter { !$0.isEmpty }
        return Set(filled).count != filled.count
    }

    /// The studio engine's limit for every option, item and label, and for a branch outcome.
    public static let textLimit = 80
    public static let outcomeLimit = 300

    /// One line, at most `limit` characters (Unicode scalars, as the engine counts), no "|" (the engine's separator).
    static func badText(_ s: String, limit: Int = textLimit) -> Bool {
        let t = clean(s)
        return t.unicodeScalars.count > limit || s.contains("|")
            || s.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) || CharacterSet.newlines.contains($0) }
    }

    /// Plain whole number without a leading zero ("0", "12"), as the engine reads it.
    static func whole(_ s: String) -> Int? {
        let t = clean(s)
        guard !t.isEmpty, t.count <= 6, t.allSatisfy({ $0.isASCII && $0.isNumber }), t == "0" || t.first != "0" else { return nil }
        return Int(t)
    }

    /// The scan code's ending in capitals, or nil when it is not 3–24 letters or digits.
    static func codeEnding(_ s: String, range: ClosedRange<Int>) -> String? {
        let t = clean(s).uppercased()
        guard range.contains(t.count), t.allSatisfy({ $0.isASCII && ($0.isUppercase || $0.isNumber) }) else { return nil }
        return t
    }

    /// Plain non-negative decimal, as typed ("12", "3.5").
    static func decimal(_ s: String) -> Double? {
        let t = clean(s)
        guard !t.isEmpty, t.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }), t.filter({ $0 == "." }).count <= 1,
              t.first != ".", t.last != "." else { return nil }
        return Double(t)
    }

    /// The first issue of one row, nil when the row is right.
    public static func issue(_ row: Studio2GamesRow, question: String, content c: Studio2GamesContent) -> Studio2GamesIssue? {
        switch row.kind {
        case .question:
            return row.required && clean(question).isEmpty ? .questionMissing : nil
        case .none:
            return nil
        case .answer:
            if row.code != nil {
                if clean(c.answer).isEmpty { return .codeMissing }
                return codeEnding(c.answer, range: row.range) == nil ? .codeInvalid(row.range) : nil
            }
            let answer = Array(clean(c.answer))
            if answer.isEmpty { return .answerMissing }
            if !row.range.contains(answer.count) { return .answerLength(row.range) }
            if badText(c.answer) { return .textTooLong(textLimit) }
            if let poolRange = row.pool {
                let pool = Array(c.pool.filter { !$0.isWhitespace && !",，、".contains($0) })
                if Set(pool).count != pool.count { return .poolRepeats }
                if !poolRange.contains(pool.count) { return .poolCount(poolRange) }
                if pool.contains(where: { $0 == "|" || $0.unicodeScalars.count != 1 }) { return .textTooLong(textLimit) }
                if answer.contains(where: { !pool.contains($0) }) { return .poolMissesAnswer }
            }
            return nil
        case .options:
            if c.options.contains(where: { clean($0).isEmpty }) { return .emptyItem }
            if c.options.count < row.range.lowerBound { return .tooFew(row.range.lowerBound) }
            if c.options.count > row.range.upperBound { return .tooMany(row.range.upperBound) }
            if c.options.contains(where: { badText($0) }) { return .textTooLong(textLimit) }
            if hasRepeats(c.options) { return .repeated }
            if row.outcomes {
                if c.outcomes.count != c.options.count || c.outcomes.contains(where: { clean($0).isEmpty }) { return .outcomeMissing }
                if c.outcomes.contains(where: { badText($0, limit: outcomeLimit) }) { return .textTooLong(outcomeLimit) }
            }
            if row.offsite, !clean(c.answer).isEmpty {
                let code = clean(c.answer).uppercased()
                if c.options.contains(where: { $0.uppercased().contains(code) }) { return .optionShowsCode }
            }
            let marked = Set(c.correct.filter { c.options.indices.contains($0) }).count
            switch row.correct {
            case 1 where marked == 0: return .noCorrect
            case 1 where marked > 1: return .onlyOneCorrect
            case 2 where marked != 2: return .needTwoCorrect
            default: return nil
            }
        case .order:
            let filled = c.order.map(clean).filter { !$0.isEmpty }
            if filled.count < row.range.lowerBound { return .tooFew(row.range.lowerBound) }
            if filled.count > row.range.upperBound { return .tooMany(row.range.upperBound) }
            if c.order.contains(where: { clean($0).isEmpty }) { return .emptyItem }
            if c.order.contains(where: { badText($0) }) { return .textTooLong(textLimit) }
            if hasRepeats(filled) { return .repeated }
            return nil
        case .pairs:
            if c.pairs.count < row.range.lowerBound { return .tooFew(row.range.lowerBound) }
            if c.pairs.count > row.range.upperBound { return .tooMany(row.range.upperBound) }
            if let levels = row.levels {
                if c.pairs.contains(where: { clean($0.left).isEmpty }) { return .pairIncomplete }
                if c.pairs.contains(where: { !levels.contains($0.level) }) { return .levelRange(levels) }
                if c.pairs.contains(where: { badText($0.left) }) { return .textTooLong(textLimit) }
                if hasRepeats(c.pairs.map(\.left)) { return .repeated }
            } else {
                if c.pairs.contains(where: { clean($0.left).isEmpty || clean($0.right).isEmpty }) { return .pairIncomplete }
                if c.pairs.contains(where: { badText($0.left) || badText($0.right) }) { return .textTooLong(textLimit) }
                // The engine needs every text unique across both columns.
                if hasRepeats(c.pairs.map(\.left) + c.pairs.map(\.right)) { return .repeated }
            }
            if row.pick {
                guard c.correct.count == 2, c.pairs.indices.contains(c.correct[0]), c.pairs.indices.contains(c.correct[1]) else { return .markBothSides }
            }
            return nil
        case .groups:
            guard c.bins.count == 2 else { return .groupEmpty }
            if c.bins.contains(where: { clean($0.name).isEmpty }) { return .groupUnnamed }
            let items = c.bins.map { $0.items.map(clean).filter { !$0.isEmpty } }
            if items.contains(where: \.isEmpty) { return .groupEmpty }
            if !row.range.contains(items[0].count + items[1].count) { return .groupTotal(row.range) }
            if c.bins.contains(where: { badText($0.name) || $0.items.contains(where: { badText($0) }) }) { return .textTooLong(textLimit) }
            if hasRepeats(items[0] + items[1]) { return .repeated }
            return nil
        case .number:
            let digits = clean(c.number)
            guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }), digits == "0" || digits.first != "0" else { return .numberMissing }
            guard let value = whole(digits), row.range.contains(value) else { return .numberRange(row.range) }
            if !clean(c.tolerance).isEmpty, whole(c.tolerance) == nil { return .toleranceInvalid }
            if clean(c.unit).isEmpty { return .unitMissing }
            if badText(c.unit) { return .textTooLong(textLimit) }
            return nil
        case .count:
            return row.range.contains(c.count) ? nil : .countRange(row.range)
        case .window:
            // The window may run past midnight; only the same start and end is wrong.
            return c.windowEnd == c.windowStart ? .windowSame : nil
        case .picture:
            return Studio2GamesCatalog.picture(c.picture) == nil ? .pictureMissing : nil
        }
    }

    /// Every issue, in row order, with the row it belongs to.
    public static func issues(_ game: Studio2GamesGame, question: String, content: Studio2GamesContent) -> [(kind: Studio2GamesRow.Kind, issue: Studio2GamesIssue)] {
        game.rows.compactMap { row in issue(row, question: question, content: content).map { (row.kind, $0) } }
    }

    public static func isReady(_ game: Studio2GamesGame, question: String, content: Studio2GamesContent) -> Bool {
        issues(game, question: question, content: content).isEmpty
    }

    /// 试一下 for 数字估算: within the tolerance counts.
    public static func guessCounts(_ guess: String, content c: Studio2GamesContent) -> Bool {
        guard let g = decimal(guess), let target = decimal(c.number) else { return false }
        return abs(g - target) <= (decimal(c.tolerance) ?? 0)
    }

    /// 试一下 for a typed answer: the same characters, spaces at the ends ignored.
    public static func answerMatches(_ guess: String, content c: Studio2GamesContent) -> Bool {
        let g = clean(guess)
        return !g.isEmpty && g == clean(c.answer)
    }
}

public enum Studio2GamesShuffle {
    /// A shuffled copy that is never the given order when there are 2 or more different items.
    public static func shuffled<T: Equatable, G: RandomNumberGenerator>(_ items: [T], using rng: inout G) -> [T] {
        var out = items
        out.shuffle(using: &rng)
        let distinct = items.contains(where: { $0 != items[0] })
        if distinct, out == items {
            // Rotating by one changes the order unless every item is equal.
            out.append(out.removeFirst())
        }
        return out
    }

    public static func shuffled<T: Equatable>(_ items: [T]) -> [T] {
        var rng = SystemRandomNumberGenerator()
        return shuffled(items, using: &rng)
    }
}

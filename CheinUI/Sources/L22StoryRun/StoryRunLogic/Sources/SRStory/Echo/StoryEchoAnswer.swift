import Foundation
import SRCore

/// 做完的一站，记号后面跟什么。只整理已经做完的题里现成的内容，不判断对错。
/// 照原型 echo.js 的 `answer`。剧情选择不走这里，走 `StoryEchoScript`。
public enum StoryEchoPuzzle: Equatable, Sendable {
    case image(URL?)                                   // 圈出的那一张
    case spell(answer: String)
    case order(word: String, items: [String])          // 排好以后拼出的词；没有就用最后一项
    case match(pairs: [Pair])
    case sorting(items: [Sorted])                      // 分类：取放进第一格的几样
    case choice(right: String?)
    case other

    public struct Pair: Equatable, Sendable {
        public var left: String, right: String
        public init(_ left: String, _ right: String) { self.left = left; self.right = right }
    }
    public struct Sorted: Equatable, Sendable {
        public var name: String, bin: Int
        public init(_ name: String, bin: Int) { self.name = name; self.bin = bin }
    }
}

public enum StoryEchoAnswer {
    static let joinLimit = 30
    private static let verbs = ["答对", "选了", "选择", "圈对了", "分好了", "分对了"]
    private static let empty: Set<String> = ["已完成", "已跳过", "对", ""]

    /// `result` 是这一站记下来的结果，例如「选了 · 她以为带子没送到」。
    public static func answer(_ puzzle: StoryEchoPuzzle, result: String) -> StoryAnswer {
        let said = strip(result), none = empty.contains(said)
        let text: String
        switch puzzle {
        case .image(let url): return url.map(StoryAnswer.image) ?? .none
        case .spell(let answer): text = answer
        case .order(let word, let items): text = word.isEmpty ? items.last ?? "" : word
        case .match(let pairs): text = join(pairs.map(\.right))
        case .sorting(let items): text = join(items.filter { $0.bin == 0 }.map(\.name))
        case .choice(let right): text = none ? right ?? "" : said
        case .other: text = none ? "" : said
        }
        let clean = trimEnd(text)
        return clean.isEmpty ? .none : .text(clean)
    }

    /// 去掉「选了 · 」这类开头。
    static func strip(_ result: String) -> String {
        let text = result.trimmingCharacters(in: .whitespacesAndNewlines)
        for verb in verbs where text.hasPrefix(verb) {
            let rest = text.dropFirst(verb.count).drop(while: \.isWhitespace)
            if rest.first == "·" { return String(rest.dropFirst().drop(while: \.isWhitespace)) }
        }
        return text
    }

    /// 用顿号连起来，满 30 个字就停；第一项再长也留着。
    static func join(_ items: [String]) -> String {
        var out = ""
        for item in items where !item.isEmpty {
            if (out + item).count > joinLimit { break }
            out += (out.isEmpty ? "" : "、") + item
        }
        return out.isEmpty ? items.first ?? "" : out
    }

    private static func trimEnd(_ text: String) -> String {
        guard let last = text.last, "。；".contains(last) else { return text }
        return String(text.dropLast())
    }
}

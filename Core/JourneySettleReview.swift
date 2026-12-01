import Foundation

/// wave2 settle rate step (MP `subpackageJourney/pages/settle/index.js` `DEFAULT_DIMS`, `pickStar`, `pickDimStar`,
/// `_reviewText`): three quick dimension ratings plus a spoiler flag, encoded as prefix tokens in front of the review
/// body. `POST /api/comment/add` is unchanged; the tokens are data the server and other clients read, so they stay
/// Chinese in every locale.
public struct JourneySettleReview: Equatable, Sendable {
    public enum Dimension: String, CaseIterable, Sendable {
        /// 故事氛围
        case story
        /// 互动玩法
        case play
        /// 路线实景
        case route
    }

    public static let maxLength = 500

    public private(set) var stars = 0
    /// 0 = not rated; 1…5 otherwise.
    public private(set) var dims: [Dimension: Int] = [:]
    public var spoiler = false

    public init() {}

    public func value(_ dimension: Dimension) -> Int { dims[dimension] ?? 0 }

    /// MP `pickStar`: the overall star also fills every dimension still at 0; rated dimensions keep their value.
    public mutating func pickStar(_ n: Int) {
        guard (1...5).contains(n) else { return }
        stars = n
        for dimension in Dimension.allCases where value(dimension) <= 0 { dims[dimension] = n }
    }

    /// MP `pickDimStar`: sets one dimension; a 0 or out-of-range tap is ignored.
    public mutating func pickDim(_ dimension: Dimension, _ n: Int) {
        guard (1...5).contains(n) else { return }
        dims[dimension] = n
    }

    /// MP `_reviewText`: main = tags joined by `，` and the trimmed text, joined by `。`; empty main → "".
    /// Prefix `[剧透]` when flagged, then `[氛围s/玩法p/实景r]` only when all three are above 0; joined by one
    /// space; the whole string sliced to 500 characters.
    public func contents(tags: [String], text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let main = [tags.joined(separator: "，"), trimmed].filter { !$0.isEmpty }.joined(separator: "。")
        guard !main.isEmpty else { return "" }
        var parts: [String] = []
        if spoiler { parts.append("[剧透]") }
        let story = value(.story), play = value(.play), route = value(.route)
        if story > 0 && play > 0 && route > 0 { parts.append("[氛围\(story)/玩法\(play)/实景\(route)]") }
        parts.append(main)
        return String(parts.joined(separator: " ").prefix(Self.maxLength))
    }
}

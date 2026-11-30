import Foundation

/// The display-only review preview in an allowed topic detail response.
/// No author identifiers or review-writing capability are inferred from these rows.
public struct TopicReview: Decodable, Equatable {
    public let authorName: String?
    public let createTime: String?
    public let rating: Int?
    public let contents: String?
    /// MP wave2 `pages/topic/utils/review-view.js` decorateComment: text with the 【剧透】/[氛围/玩法/实景]/[标签:] markers removed.
    public let displayText: String?
    /// Folded behind 「含剧透 · 点击展开」 until the reader taps it.
    public let isSpoiler: Bool
    /// 「已实走通关」 badge beside the author.
    public let verified: Bool
    /// e.g. 「氛围 5」; the backend `dimensions` map wins over the inline marker.
    public let dimensions: [String]
    public let tags: [String]
    private enum Keys: String, CodingKey {
        case memberNickname, createTime, rating, contents, displayContent, spoiler, verifiedPlayer, verified, verifiedCompletion, isCompleted, completed, ownerType, dimensions, tags
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        authorName = Self.nonempty(try values.decodeIfPresent(String.self, forKey: .memberNickname))
        createTime = Self.nonempty(try values.decodeIfPresent(String.self, forKey: .createTime))
        contents = Self.nonempty(try values.decodeIfPresent(String.self, forKey: .contents))
        let score = try? values.decode(Int.self, forKey: .rating)
        rating = score.flatMap { (1...5).contains($0) ? $0 : nil }
        func flag(_ key: Keys) -> Bool { (try? values.decode(Bool.self, forKey: key)) == true }
        func number(_ key: Keys) -> Int? { (try? values.decode(Int.self, forKey: key)) ?? (try? values.decode(String.self, forKey: key)).flatMap(Int.init) }
        let decorated = TopicReviewText.decorate(contents: contents ?? "", spoilerFlag: flag(.spoiler))
        let server = Self.nonempty(try? values.decodeIfPresent(String.self, forKey: .displayContent))?.trimmingCharacters(in: .whitespacesAndNewlines)
        displayText = server ?? Self.nonempty(decorated.text) ?? contents
        isSpoiler = decorated.isSpoiler
        verified = flag(.verifiedPlayer) || flag(.verified) || flag(.verifiedCompletion) || number(.isCompleted) == 1 || flag(.completed) || number(.ownerType) == 2
        let backendDimensions: [String]
        if let map = try? values.decode([String: Double].self, forKey: .dimensions) {
            backendDimensions = map.keys.sorted().compactMap { key in
                guard let value = map[key], value.isFinite, value > 0, !key.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
                return key.trimmingCharacters(in: .whitespaces) + " " + (value == value.rounded() ? String(Int(value)) : String(value))
            }
        } else if let list = try? values.decode([String].self, forKey: .dimensions) {
            backendDimensions = list.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        } else { backendDimensions = [] }
        dimensions = backendDimensions.isEmpty ? decorated.dimensions : backendDimensions
        let backendTags: [String]
        if let list = try? values.decode([String].self, forKey: .tags) {
            backendTags = list.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        } else if let raw = try? values.decode(String.self, forKey: .tags) {
            backendTags = TopicReviewText.splitTags(raw)
        } else { backendTags = [] }
        tags = backendTags.isEmpty ? decorated.tags : backendTags
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }
}

/// Port of MP wave2 `pages/topic/utils/review-view.js` decorateComment (markers written by encodeReviewContents).
public enum TopicReviewText {
    public struct Decorated: Equatable { public let text: String; public let isSpoiler: Bool; public let dimensions: [String]; public let tags: [String] }

    public static func decorate(contents: String, spoilerFlag: Bool = false) -> Decorated {
        var text = contents
        let isSpoiler = spoilerFlag || text.contains("[剧透]") || text.contains("【剧透】")
        text = text.replacingOccurrences(of: "[剧透]", with: "").replacingOccurrences(of: "【剧透】", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        var dimensions: [String] = []
        if let match = text.range(of: #"\[氛围(\d)/玩法(\d)/实景(\d)\]\s*"#, options: .regularExpression) {
            let digits = text[match].filter(\.isNumber).map(String.init)
            if digits.count == 3 { dimensions = ["氛围 " + digits[0], "玩法 " + digits[1], "实景 " + digits[2]] }
            text.removeSubrange(match)
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var tags: [String] = []
        let tagPattern = #"[\[【]\s*(?:标签|[Tt][Aa][Gg][Ss]?)\s*[:：]\s*([^\]】]+)[\]】]\s*"#
        while let match = text.range(of: tagPattern, options: .regularExpression) {
            var inner = String(text[match])
            inner = inner.replacingOccurrences(of: #"^[\[【]\s*(?:标签|[Tt][Aa][Gg][Ss]?)\s*[:：]\s*"#, with: "", options: .regularExpression)
            inner = inner.replacingOccurrences(of: #"[\]】]\s*$"#, with: "", options: .regularExpression)
            for tag in splitTags(inner) where !tags.contains(tag) { tags.append(tag) }
            text.removeSubrange(match)
        }
        return Decorated(text: text.trimmingCharacters(in: .whitespacesAndNewlines), isSpoiler: isSpoiler, dimensions: dimensions, tags: tags)
    }

    static func splitTags(_ raw: String) -> [String] {
        raw.components(separatedBy: CharacterSet(charactersIn: ",，;；、")).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

public struct TopicReviews: Decodable, Equatable {
    public let averageRating: Double?
    /// The server total is separate from the bounded preview and can be unavailable.
    public let commentCount: Int?
    public let preview: [TopicReview]
    public var hasConfirmedNoReviews: Bool { commentCount == 0 && preview.isEmpty }
    private enum Keys: String, CodingKey { case averageRating, commentCount, commentList }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let average = try? values.decode(Double.self, forKey: .averageRating)
        averageRating = average.flatMap { $0.isFinite && (0...5).contains($0) ? $0 : nil }
        let count = try? values.decode(Int.self, forKey: .commentCount)
        commentCount = count.flatMap { $0 >= 0 ? $0 : nil }
        preview = try values.decodeIfPresent([TopicReview].self, forKey: .commentList) ?? []
        // The existing detail service returns at most five visible, nondeleted review rows.
        // Malformed list shapes and oversized previews must not become empty success.
        guard preview.count <= 5 else { throw APIError.malformedResponse }
    }
}

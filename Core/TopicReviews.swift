import Foundation

/// The display-only review preview in an allowed topic detail response.
/// No author identifiers or review-writing capability are inferred from these rows.
public struct TopicReview: Decodable, Equatable {
    /// The comment id, for 举报评价 (`POST api/comment/report {id}`, MP wave2 content-report.js). Nil when absent.
    public let id: Int?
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
    /// MP wave2 review-view.js parsePhotos: `imgList`, else `imgArr` split on 「;」. Shown once the review is revealed.
    public let photos: [String]
    private enum Keys: String, CodingKey {
        case memberNickname, createTime, rating, contents, displayContent, spoiler, verifiedPlayer, verified, verifiedCompletion, isCompleted, completed, ownerType, dimensions, tags, id, imgList, imgArr
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let rawID = (try? values.decode(Int.self, forKey: .id)) ?? (try? values.decode(String.self, forKey: .id)).flatMap(Int.init)
        id = rawID.flatMap { $0 > 0 ? $0 : nil }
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
        let listed = ((try? values.decode([String].self, forKey: .imgList)) ?? []).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let joined = ((try? values.decode(String.self, forKey: .imgArr)) ?? "").split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        photos = listed.isEmpty ? joined : listed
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
    /// MP wave2 `ratingDistribution` {"1".."5": count}; empty when the server did not send it.
    public let ratingDistribution: [Int: Int]
    public var hasConfirmedNoReviews: Bool { commentCount == 0 && preview.isEmpty }
    public struct RatingBar: Equatable { public let star: Int; public let count: Int; public let percent: Int }
    /// MP review-view.js buildRatingBars: 5…1, percent = round(count / max(sum, commentCount, 1) × 100), 0 when sum is 0.
    public var ratingBars: [RatingBar] {
        guard !ratingDistribution.isEmpty else { return [] }
        let counts = (1...5).reversed().map { (star: $0, count: max(0, ratingDistribution[$0] ?? 0)) }
        var sum = 0
        for entry in counts { sum += entry.count }
        let denominator = max(sum, commentCount ?? 0, 1)
        return counts.map { RatingBar(star: $0.star, count: $0.count, percent: sum > 0 ? Int((Double($0.count) / Double(denominator) * 100).rounded()) : 0) }
    }
    private enum Keys: String, CodingKey { case averageRating, commentCount, commentList, ratingDistribution }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let average = try? values.decode(Double.self, forKey: .averageRating)
        averageRating = average.flatMap { $0.isFinite && (0...5).contains($0) ? $0 : nil }
        let count = try? values.decode(Int.self, forKey: .commentCount)
        commentCount = count.flatMap { $0 >= 0 ? $0 : nil }
        preview = try values.decodeIfPresent([TopicReview].self, forKey: .commentList) ?? []
        var distribution: [Int: Int] = [:]
        if let raw = try? values.decodeIfPresent([String: Double].self, forKey: .ratingDistribution) {
            for (key, value) in raw { if let star = Int(key), (1...5).contains(star), value.isFinite, value >= 0 { distribution[star] = Int(value) } }
        }
        ratingDistribution = distribution
        // The existing detail service returns at most five visible, nondeleted review rows.
        // Malformed list shapes and oversized previews must not become empty success.
        guard preview.count <= 5 else { throw APIError.malformedResponse }
    }
}

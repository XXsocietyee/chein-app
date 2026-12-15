import SwiftUI

/// Prototype post data lasts only for the current signed-in session.
public struct CheinLocalPost: Identifiable, Sendable {
    public let id: String
    public var text: String
    public let topic: String
    public let place: String
    public let photos: [String]
    public let visibility: Int
    public let review: Bool

    public init(id: String, text: String, topic: String, place: String, photos: [String], visibility: Int, review: Bool) {
        self.id = id
        self.text = text
        self.topic = topic
        self.place = place
        self.photos = photos
        self.visibility = visibility
        self.review = review
    }
}

@Observable public final class CheinPostSession {
    public private(set) var items: [CheinLocalPost] = []
    public private(set) var edits: [String: String] = [:]
    public private(set) var removed: Set<String> = []

    public init() {}

    public func post(id: String) -> CheinLocalPost? {
        items.first { $0.id == id }
    }

    public func save(_ post: CheinLocalPost) {
        guard !removed.contains(post.id), self.post(id: post.id) == nil else { return }
        items.insert(post, at: 0)
    }

    public func edit(id: String, text: String) {
        guard !removed.contains(id) else { return }
        if let index = items.firstIndex(where: { $0.id == id }) {
            items[index].text = text
        } else {
            edits[id] = text
        }
    }

    public func remove(id: String) {
        removed.insert(id)
        edits[id] = nil
        items.removeAll { $0.id == id }
    }
}

private struct CheinPostsKey: EnvironmentKey {
    static let defaultValue: CheinPostSession? = nil
}

extension EnvironmentValues {
    public var cheinPosts: CheinPostSession? {
        get { self[CheinPostsKey.self] }
        set { self[CheinPostsKey.self] = newValue }
    }
}

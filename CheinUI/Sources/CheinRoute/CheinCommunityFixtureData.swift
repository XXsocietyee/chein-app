#if DEBUG
import Foundation
import CheinDesign

/// F11 fixture world: community post writes (like, comment, own-post delete) over the social fixture
/// (`handoff/fixtures/fixture-social-1224.json`). Every write succeeds locally and is remembered here; nothing is sent.
/// Debug only.
@MainActor
public final class CheinCommunityFixtureData: CheinCommunityData {
    public let viewerID: Int?
    /// Post ids the viewer liked (seeded from the fixture's `liked` posts).
    public private(set) var likedPostIDs: Set<Int>
    /// Comments sent in this launch, by post id.
    public private(set) var sentComments: [Int: [String]] = [:]
    public private(set) var deletedPostIDs: Set<Int> = []

    public init(_ doc: CheinFixtureNode) {
        let id = doc["viewer"]?.int("id") ?? 0
        viewerID = id > 0 ? id : nil
        likedPostIDs = Set(doc.list("posts").filter { $0.bool("liked") }.map { $0.int("id") })
    }

    public func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult {
        guard postID > 0 else { return .failed(message: nil) }
        if liked { likedPostIDs.insert(postID) } else { likedPostIDs.remove(postID) }
        return .done
    }

    public func comment(postID: Int, text: String) async -> CheinSafetyResult {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard postID > 0, !body.isEmpty else { return .failed(message: nil) }
        sentComments[postID, default: []].append(body)
        return .done
    }

    public func delete(postID: Int) async -> CheinSafetyResult {
        guard postID > 0 else { return .failed(message: nil) }
        deletedPostIDs.insert(postID)
        return .done
    }
}
#endif

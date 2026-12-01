import XCTest
@testable import QuestifyCore

/// MP wave2 959a0ea7 (club/detail `placeClubPostPin`): a confirmed pin moves only that post, no feed re-read.
final class ClubCommunityPinPlacementTests: XCTestCase {
    private func post(_ id: Int, pinned: Bool = false, version: Int = 3) throws -> ClubCommunityPost {
        try ClubCommunityPost(json: ["id": id, "clubId": 9, "type": 2, "version": version, "isPinned": pinned ? 1 : 0, "content": "p\(id)"])
    }
    private func snapshot(_ posts: [ClubCommunityPost]) -> ClubCommunitySnapshot {
        ClubCommunitySnapshot(posts: posts, comments: [], history: [], clubCount: nil)
    }

    func testPinMovesThePostToTheFrontAndBumpsVersion() throws {
        let value = snapshot([try post(10, pinned: true), try post(9), try post(7), try post(5)])
        let patched = try XCTUnwrap(value.applyingPin(postID: 5, pinned: true))
        XCTAssertEqual(patched.feedItems.map(\.post.id), [5, 10, 9, 7])
        XCTAssertEqual(patched.feedItems.first?.post.pinned, true)
        XCTAssertEqual(patched.feedItems.first?.post.version, 4)
        XCTAssertEqual(patched.posts.first { $0.id == 5 }?.pinned, true)
    }

    func testUnpinGoesBackBeforeTheFirstOlderUnpinnedPost() throws {
        let value = snapshot([try post(8, pinned: true), try post(10, pinned: true), try post(9), try post(7), try post(5)])
        let patched = try XCTUnwrap(value.applyingPin(postID: 8, pinned: false))
        XCTAssertEqual(patched.feedItems.map(\.post.id), [10, 9, 8, 7, 5])
        XCTAssertNil(value.applyingPin(postID: 99, pinned: true))
    }
}

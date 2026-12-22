#if DEBUG
import Foundation
import Testing
@testable import CheinRoute

@MainActor
@Suite struct CheinCommunityFixtureDataTests {
    static func doc(_ role: CheinFixtureRole) throws -> CheinFixtureNode {
        // Tests/CheinRouteTests/<file> → Tests → CheinUI → repo root.
        let root: URL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data: Data = try Data(contentsOf: root.appendingPathComponent("handoff/fixtures/fixture-social-1224.json"))
        return try CheinFixtureWorld.document(json: data, role: role)
    }

    @Test func viewerFollowsTheRoleAndWritesSucceed() async throws {
        #expect(CheinCommunityFixtureData(try Self.doc(.member)).viewerID == 9001)
        #expect(CheinCommunityFixtureData(try Self.doc(.merchant)).viewerID == 9004)
        let data = CheinCommunityFixtureData(try Self.doc(.member))
        #expect(data.likedPostIDs.contains(7101))
        #expect(await data.setLike(postID: 7102, liked: true) == .done)
        #expect(data.likedPostIDs.contains(7102))
        #expect(await data.setLike(postID: 7101, liked: false) == .done)
        #expect(!data.likedPostIDs.contains(7101))
        #expect(await data.comment(postID: 7101, text: "测试评论") == .done)
        #expect(await data.comment(postID: 7101, text: "  ") == .failed(message: nil))
        #expect(data.sentComments[7101] == ["测试评论"])
        #expect(await data.delete(postID: 7103) == .done)
        #expect(data.deletedPostIDs.contains(7103))
    }
}
#endif

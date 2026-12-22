#if DEBUG
import CheinRoute
import Foundation
import Testing
@testable import L02Discover

@MainActor
@Suite struct L02DiscoverSocialFixtureDataTests {
    static func doc(_ name: String, _ role: CheinFixtureRole) throws -> CheinFixtureNode {
        // Tests/L02DiscoverTests/<file> → Tests → CheinUI → repo root.
        let root: URL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data: Data = try Data(contentsOf: root.appendingPathComponent("handoff/fixtures/fixture-\(name)-1224.json"))
        return try CheinFixtureWorld.document(json: data, role: role)
    }

    static func provider(_ role: CheinFixtureRole) throws -> L02DiscoverSocialFixtureData {
        L02DiscoverSocialFixtureData(social: try doc("social", role), notifications: try doc("notifications", role))
    }

    @Test func squareReadsNewestAndByID() async throws {
        let data = try Self.provider(.member)
        #expect(data.isSignedIn)
        guard case .loaded(let first) = await data.squarePost(id: nil) else { Issue.record("no newest post"); return }
        #expect(first.id == "7101")
        #expect(first.comments.count == 3)
        #expect(first.comments.contains { $0.removed })
        #expect(first.comments.contains { $0.mine })
        #expect(!first.when.isEmpty)
        guard case .loaded(let mine) = await data.squarePost(id: "7103") else { Issue.record("7103"); return }
        #expect(mine.mine)
        #expect(mine.commentsFailed)
        guard case .failed = await data.squarePost(id: "7199") else { Issue.record("closed post readable"); return }
        guard case .failed = await data.squarePost(id: "1") else { Issue.record("unknown post readable"); return }
    }

    @Test func squareWritesChangeTheFixture() async throws {
        let data = try Self.provider(.member)
        #expect(await data.squareLike(postID: "7102", on: true) == .done)
        #expect(await data.squareComment(postID: "7102", text: "测试评论") == .done)
        #expect(await data.squareComment(postID: "7102", text: " ") != .done)
        guard case .loaded(let post) = await data.squarePost(id: "7102") else { Issue.record("7102"); return }
        #expect(post.liked)
        #expect(post.likes == 57)
        #expect(post.commentTotal == 13)
        #expect(post.comments.last?.text == "测试评论")
    }

    @Test func savedListsAndUnsaves() async throws {
        let data = try Self.provider(.member)
        guard case .loaded(let saved) = await data.saved() else { Issue.record("saved"); return }
        #expect(saved.posts.count == 2)
        #expect(saved.topics.count == 2)
        #expect(await data.unsave(kind: "post", id: "7101") == .done)
        #expect(await data.unsave(kind: "post", id: "7102") == .done)
        #expect(await data.unsave(kind: "topic", id: "t-fx-1") == .done)
        #expect(await data.unsave(kind: "topic", id: "t-fx-2") == .done)
        guard case .empty = await data.saved() else { Issue.record("saved not empty"); return }
    }

    @Test func noticesCoverEveryTabAndRoleDiffers() async throws {
        let member = try Self.provider(.member)
        guard case .loaded(let rows) = await member.notices() else { Issue.record("member notices"); return }
        #expect(rows.count == 11)
        #expect(Set(rows.map(\.kind)) == [1, 2, 3])
        #expect(rows.contains { $0.unread } && rows.contains { !$0.unread })
        #expect(rows.allSatisfy { $0.bodyEN != nil && $0.whenEN != nil && $0.page != "merchant-intro" })
        #expect(member.mutedParams.contains("conv-5004"))
        #expect(!rows.contains { $0.page == "withdraw-history" })

        let leader = try Self.provider(.leader)
        guard case .loaded(let leaderRows) = await leader.notices() else { Issue.record("leader notices"); return }
        #expect(leaderRows.count == 12)
        #expect(leaderRows.contains { $0.page == "club-join-requests" })

        let director = try Self.provider(.director)
        guard case .loaded(let directorRows) = await director.notices() else { Issue.record("director notices"); return }
        #expect(directorRows.count == 13)

        let merchant = try Self.provider(.merchant)
        guard case .loaded(let merchantRows) = await merchant.notices() else { Issue.record("merchant notices"); return }
        #expect(merchantRows.count == 7)
        #expect(merchantRows.contains { $0.page == "withdraw-history" })
        #expect(merchantRows.contains { $0.page == "income-detail" })
        #expect(!merchantRows.contains { $0.page == "ticket-detail" })
    }

    @Test func noticeWritesUpdateMemory() async throws {
        let data = try Self.provider(.member)
        #expect(await data.noticeRead(param: "7103") == .done)
        #expect(await data.noticeMute(param: "club-fx-1") == .done)
        #expect(await data.noticeHide(param: "sys-fx-1") == .done)
        #expect(await data.noticeRead(param: "nope") != .done)
        guard case .loaded(let rows) = await data.notices() else { Issue.record("notices"); return }
        #expect(rows.count == 10)
        #expect(rows.first { $0.param == "7103" }?.unread == false)
        #expect(data.mutedParams.contains("club-fx-1"))
        #expect(!rows.contains { $0.param == "sys-fx-1" })
    }

    @Test func missingDocsReadEmptyAndDeviceStubsAnswer() async throws {
        let data = L02DiscoverSocialFixtureData(social: nil, notifications: nil)
        guard case .empty = await data.notices() else { Issue.record("notices not empty"); return }
        guard case .empty = await data.squarePost(id: nil) else { Issue.record("square not empty"); return }
        guard case .empty = await data.saved() else { Issue.record("saved not empty"); return }
        #expect(await data.pushStatus() == .allowed)
        #expect(await data.requestPush() == .allowed)
        guard case .invalid = data.scan("https://example.com/unknown") else { Issue.record("scan not invalid"); return }
    }
}
#endif

#if DEBUG
import CheinRoute
import Foundation
import Testing
@testable import L06Messages

@MainActor
@Suite struct L06MessagesFixtureDataTests {
    static func doc(_ role: CheinFixtureRole) throws -> CheinFixtureNode {
        // Tests/L06MessagesTests/<file> → Tests → CheinUI → repo root.
        let root: URL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data: Data = try Data(contentsOf: root.appendingPathComponent("handoff/fixtures/fixture-social-1224.json"))
        return try CheinFixtureWorld.document(json: data, role: role)
    }

    @Test func memberSeesEveryConversationKind() async throws {
        let data = L06MessagesFixtureData(try Self.doc(.member))
        #expect(data.isSignedIn)
        #expect(data.viewerName == "测试玩家A")
        guard case .loaded(let list) = await data.conversations() else { Issue.record("conversations not loaded"); return }
        #expect(list.count == 9)
        let kinds: [L06LiveConversationKind] = list.map(\.kind)
        #expect(kinds.contains(.direct))
        #expect(kinds.contains(.group))
        #expect(kinds.contains(.system))
        #expect(kinds.contains(.merchant))
        #expect(kinds.contains(.other))
        #expect(list.contains { $0.isRequest })
        #expect(list.contains { $0.muted })
        #expect(list.contains { $0.unread > 0 })
        #expect(list.allSatisfy { $0.lastAt != nil })
        #expect(data.chatDestination(conversationID: 5001) == nil)
    }

    @Test func rolesAddTheirOwnConversations() async throws {
        var counts: [CheinFixtureRole: Int] = [:]
        for role in CheinFixtureRole.allCases {
            let data = L06MessagesFixtureData(try Self.doc(role))
            guard case .loaded(let list) = await data.conversations() else { Issue.record("\(role) not loaded"); continue }
            counts[role] = list.count
        }
        #expect(counts == [.member: 9, .leader: 11, .director: 12, .merchant: 12])
        let leader = L06MessagesFixtureData(try Self.doc(.leader))
        guard case .loaded(let leaderList) = await leader.conversations() else { return }
        #expect(leaderList.contains { $0.title.contains("管理员频道") })
        let merchant = L06MessagesFixtureData(try Self.doc(.merchant))
        #expect(merchant.viewerName == "Fixture 店长")
        guard case .loaded(let merchantList) = await merchant.conversations() else { return }
        #expect(merchantList.filter { $0.title.hasPrefix("顾客") }.count == 3)
    }

    @Test func postDetailCoversLoadedClosedAndMissing() async throws {
        let data = L06MessagesFixtureData(try Self.doc(.member))
        guard case .loaded(let detail) = await data.postDetail(id: 7101, community: true) else { Issue.record("7101"); return }
        #expect(detail.post.liked)
        #expect(!detail.post.mine)
        // The removed comment is not listed.
        #expect(detail.comments.count == 2)
        #expect(detail.post.comments == 2)
        #expect(!detail.commentsFailed)
        guard case .loaded(let mine) = await data.postDetail(id: 7103, community: true) else { Issue.record("7103"); return }
        #expect(mine.post.mine)
        #expect(mine.commentsFailed)
        guard case .loaded(let blank) = await data.postDetail(id: 7104, community: false) else { Issue.record("7104"); return }
        #expect(blank.post.likes == nil)
        #expect(blank.post.comments == nil)
        guard case .failed(.closed) = await data.postDetail(id: 7199, community: true) else { Issue.record("7199 not closed"); return }
        guard case .failed(.missing) = await data.postDetail(id: 1, community: true) else { Issue.record("1 not missing"); return }
    }

    @Test func ownPostIsEditableAndComposeSucceeds() async throws {
        let data = L06MessagesFixtureData(try Self.doc(.member))
        guard case .loaded(let body) = await data.editablePost(id: 7103) else { Issue.record("own post not editable"); return }
        #expect(body.contains("断桥"))
        guard case .failed = await data.editablePost(id: 7101) else { Issue.record("someone else's post editable"); return }

        guard case .invalid = await data.preparePost(body: "  ", visibility: .everyone, editingPostID: nil, images: []) else {
            Issue.record("empty draft accepted"); return
        }
        guard case .ready(let guideline) = await data.preparePost(body: "测试新帖", visibility: .followers, editingPostID: nil, images: []) else {
            Issue.record("draft not ready"); return
        }
        #expect(guideline != nil)
        guard case .published = await data.confirmPost(acceptGuideline: true) else { Issue.record("not published"); return }
        guard case .loaded(let created) = await data.postDetail(id: 7200, community: true) else { Issue.record("new post missing"); return }
        #expect(created.post.body == "测试新帖")
        #expect(created.post.mine)

        guard case .ready = await data.preparePost(body: "改过的", visibility: .onlyMe, editingPostID: 7103, images: []) else {
            Issue.record("edit not ready"); return
        }
        data.cancelPost()
        guard case .stale = await data.confirmPost(acceptGuideline: true) else { Issue.record("cancelled draft published"); return }
    }

    @Test func merchantPublishGoesToReview() async throws {
        let data = L06MessagesFixtureData(try Self.doc(.merchant))
        guard case .ready = await data.preparePost(body: "店长测试", visibility: .everyone, editingPostID: nil, images: []) else {
            Issue.record("not ready"); return
        }
        guard case .underReview = await data.confirmPost(acceptGuideline: true) else { Issue.record("not under review"); return }
        guard case .loaded(let own) = await data.editablePost(id: 7107) else { Issue.record("merchant's own post"); return }
        #expect(own.contains("店长"))
    }
}
#endif

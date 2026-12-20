import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 14): the club post
/// routes of MP `pages/club/detail/index` (posts tab: list / discover feed / comments / edit history, the
/// post and comment writes, the like readback and the pending-operation receipt). Drives the real
/// `ClubCommunityService`, `PlayerGapService` and `ClubCommunityHTTPPendingOutcomeQuery` through a recording
/// transport. No money route; dummy tokens only; writes go through the reviewed-injection grant used by tests.
@MainActor final class K60ClubPostContractTests: XCTestCase {
    private final class ClubPostRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }
    private let clubPostBase = URL(string: "https://clubpost.example.test")!
    private let clubPostToken = "k60-club-post-test-token"
    private let viewer = ClubReadIdentity(accountID: 5, epoch: 1)

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }
    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
    private func session() throws -> ClubCommunitySession {
        try ClubCommunitySession(identity: viewer, token: clubPostToken)
    }
    private func readService(_ t: ClubPostRecorder) -> ClubCommunityService {
        ClubCommunityService(baseURL: clubPostBase, transport: t)
    }
    private func writeService(_ t: ClubPostRecorder) -> ClubCommunityService {
        ClubCommunityService(dormantBaseURL: clubPostBase, transport: t, grant: .reviewedInjection)
    }
    private func fixturePost(_ changes: [String: Any] = [:]) throws -> ClubCommunityPost {
        var value: [String: Any] = ["id": 20, "clubId": 10, "authorMemberId": 5, "content": "Sunday loop done", "version": 2, "type": 1]
        value.merge(changes) { _, new in new }
        return try ClubCommunityPost(json: value)
    }
    private func fixtureEvidence(post: ClubCommunityPost? = nil, comment: ClubCommunityComment? = nil, admin: Bool = false) -> ClubCommunityEvidence {
        ClubCommunityEvidence(identity: viewer, clubID: 10, joined: true, owner: false, administrator: admin, post: post, comment: comment)
    }
    private func sendWrite(_ operation: ClubCommunityOperation, evidence: ClubCommunityEvidence) async throws -> URLRequest {
        let t = ClubPostRecorder()
        let review = try ClubCommunityReview(operation: operation, evidence: evidence)
        try await writeService(t).submit(review, session: try session(), check: {})
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), clubPostToken)
        return request
    }

    // MARK: reads

    func testPostListIsPostJSONWithClubIDAndLimitAndDecodesCardAndRepostFields() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"{"rows":[{"id":31,"clubId":10,"authorMemberId":6,"memberId":6,"isPinned":1,"type":2,"version":4,"content":"Saturday route moved to the riverside","images":"https://img.example.test/a.jpg;https://img.example.test/b.jpg","nickname":"Captain Wu","createTime":"2026-11-28 09:12","likeCount":12,"commentCount":3,"isLiked":1,"viewerReposted":true,"repostCount":2,"isFollowTheUser":0,"viewerCanManage":false,"edited":1},{"id":24,"clubId":10,"authorMemberId":5,"isPinned":0,"type":1,"version":1,"content":"","images":"","nickname":"Me","createTime":"2026-11-27 18:40","refType":1,"refId":880,"sportTopicId":7701,"sportName":"Bund night walk","sportCover":"https://img.example.test/c.jpg","likeCount":0,"commentCount":0},{"itemType":"repost","id":502,"repostId":502,"reposterMemberId":8,"reposterNick":"Lin","repostTime":"2026-11-28 10:00","post":{"id":19,"clubId":10,"authorMemberId":9,"isPinned":0,"content":"Old post","nickname":"Zhou","createTime":"2026-11-20 08:00"}}]}"#)
        let snapshot = try await readService(t).read(.posts(clubID: 10, beforeID: nil, limit: 20), session: try session(), check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/list")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), clubPostToken)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "limit"])
        XCTAssertEqual(body["clubId"] as? Int, 10)
        XCTAssertEqual(body["limit"] as? Int, 20)
        XCTAssertEqual(snapshot.posts.map(\.id), [31, 24, 19])
        let notice = try XCTUnwrap(snapshot.posts.first)
        XCTAssertEqual(notice.type, 2)
        XCTAssertTrue(notice.pinned)
        XCTAssertTrue(notice.liked)
        XCTAssertTrue(notice.edited)
        XCTAssertTrue(notice.reposted)
        XCTAssertEqual(notice.repostCount, 2)
        XCTAssertEqual(notice.likeCount, 12)
        XCTAssertEqual(notice.commentCount, 3)
        XCTAssertEqual(notice.images.count, 2)
        XCTAssertEqual(notice.nickname, "Captain Wu")
        XCTAssertEqual(notice.followsAuthor, false)
        XCTAssertEqual(notice.followMemberID, 6)
        let record = snapshot.posts[1]
        XCTAssertEqual(record.refType, 1)
        XCTAssertEqual(record.refID, 880)
        XCTAssertEqual(record.navigableTopicID, 7701)
        XCTAssertEqual(record.sportName, "Bund night walk")
        XCTAssertTrue(record.hasContent)
        let repost = try XCTUnwrap(snapshot.feedItems.last)
        XCTAssertTrue(repost.isRepost)
        XCTAssertEqual(repost.id, "r502")
        XCTAssertEqual(repost.reposterName, "Lin")
        XCTAssertEqual(repost.reposterMemberID, 8)
        XCTAssertEqual(snapshot.postPage?.unpinnedIDs, [24])
    }

    /// QA-103: a member's repost of a post on the same page embeds the feed-query original, which adds `clubName`.
    func testPostListKeepsAPostRepostedOnTheSamePage() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"[{"itemType":"repost","repostId":602,"reposterMemberId":null,"reposterNick":"Lin","repostTime":"2026-12-19 10:00:00","post":{"id":24,"clubId":10,"authorMemberId":5,"isPinned":0,"content":"Bund loop","nickname":"Me","clubName":"城瘾跑团"}},{"id":24,"clubId":10,"authorMemberId":5,"isPinned":0,"content":"Bund loop","nickname":"Me"}]"#)
        let snapshot = try await readService(t).read(.posts(clubID: 10, beforeID: nil, limit: 20), session: try session(), check: {})
        XCTAssertEqual(snapshot.feedItems.map(\.id), ["r602", "p24"])
        XCTAssertEqual(snapshot.posts.map(\.id), [24])
    }

    func testPostListStillRefusesConflictingCopiesOfOnePost() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"[{"itemType":"repost","repostId":602,"reposterMemberId":8,"post":{"id":24,"clubId":10,"isPinned":0,"content":"Bund loop","likeCount":3}},{"id":24,"clubId":10,"isPinned":0,"content":"Bund loop","likeCount":2}]"#)
        do {
            _ = try await readService(t).read(.posts(clubID: 10, beforeID: nil, limit: 20), session: try session(), check: {})
            XCTFail("conflicting copies must not pick one version")
        } catch let failure as ClubCommunityFailure {
            XCTAssertEqual(failure, .stale)
        }
    }

    func testPostListSendsBeforeIDOnlyForALaterPage() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"{"rows":[{"id":18,"clubId":10,"isPinned":0,"content":"Earlier","nickname":"Zhou","createTime":"2026-11-19 08:00"}]}"#)
        let snapshot = try await readService(t).read(.posts(clubID: 10, beforeID: 24, limit: 20), session: try session(), check: {})
        let request = try XCTUnwrap(t.requests.first)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "limit", "beforeId"])
        XCTAssertEqual(body["beforeId"] as? Int, 24)
        XCTAssertEqual(snapshot.posts.map(\.id), [18])
    }

    func testPostFeedIsPostJSONWithScopeAllLimitBeforeIDAndDecodesClubCountAndHasMore() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"{"clubCount":3,"hasMore":true,"rows":[{"id":44,"clubId":12,"clubName":"Night Walkers","authorMemberId":6,"isPinned":0,"content":"Bridge loop tonight","nickname":"Captain Wu","createTime":"2026-11-28 20:00","likeCount":5,"commentCount":1},{"id":41,"clubId":10,"clubName":"Riverside Runners","authorMemberId":7,"isPinned":0,"content":"Photos","images":"https://img.example.test/d.jpg","nickname":"Ann","createTime":"2026-11-28 19:00"}]}"#)
        let snapshot = try await readService(t).read(.feed(limit: 20, beforeID: 300), session: try session(), check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/feed")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["scope", "limit", "beforeId"])
        XCTAssertEqual(body["scope"] as? String, "all")
        XCTAssertEqual(body["limit"] as? Int, 20)
        XCTAssertEqual(body["beforeId"] as? Int, 300)
        XCTAssertEqual(snapshot.clubCount, 3)
        XCTAssertTrue(snapshot.feedHasMore)
        XCTAssertEqual(snapshot.feedRequestedBeforeID, 300)
        XCTAssertEqual(snapshot.feedNextBeforeID, 41)
        XCTAssertEqual(snapshot.posts.map(\.clubName), ["Night Walkers", "Riverside Runners"])
        XCTAssertEqual(snapshot.posts.map(\.clubID), [12, 10])
    }

    func testCommentListIsPostJSONWithPostIDAndDecodesAuthorRows() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"[{"id":301,"postId":20,"memberId":6,"content":"See you there","nickname":"Captain Wu","createTime":"2026-11-28 09:30"},{"id":302,"postId":20,"memberId":5,"content":"Count me in","nickname":"Me","createTime":"2026-11-28 09:31"}]"#)
        let snapshot = try await readService(t).read(.comments(postID: 20, page: 1), session: try session(), check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/comment/list")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["postId"])
        XCTAssertEqual(body["postId"] as? Int, 20)
        XCTAssertEqual(snapshot.comments.map(\.id), [301, 302])
        XCTAssertEqual(snapshot.comments.first?.memberID, 6)
        XCTAssertEqual(snapshot.comments.first?.nickname, "Captain Wu")
        XCTAssertEqual(snapshot.comments.last?.content, "Count me in")
        XCTAssertEqual(snapshot.comments.last?.createTime, "2026-11-28 09:31")
    }

    func testPostHistoryIsPostJSONWithIDAndDecodesRevisionSnapshots() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"[{"id":71,"snapshotVersion":1,"content":"Saturday route","images":"https://img.example.test/a.jpg","createTime":"2026-11-27 08:00"},{"id":72,"snapshotVersion":2,"content":"Saturday route moved","images":"","createTime":"2026-11-28 09:00"}]"#)
        let snapshot = try await readService(t).read(.history(postID: 20), session: try session(), check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/history")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 20)
        XCTAssertEqual(snapshot.history.map(\.snapshotVersion), [1, 2])
        XCTAssertEqual(snapshot.history.first?.images, ["https://img.example.test/a.jpg"])
        XCTAssertEqual(snapshot.history.last?.content, "Saturday route moved")
    }

    func testLikeStateIsPostJSONWithIDAndClubIDAndDecodesLikedAndCount() async throws {
        let t = ClubPostRecorder()
        t.reply = envelope(#"{"id":20,"clubId":10,"isLiked":true,"likeCount":13}"#)
        let gap = PlayerGapService(baseURL: URL(string: "https://gap.example.test/")!, accountID: 5, token: { "k60-gap-test-token" }, transport: t)
        let state = await gap.clubPostLikeState(postID: 20, clubID: 10)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/like-state")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "clubId"])
        XCTAssertEqual(body["id"] as? Int, 20)
        XCTAssertEqual(body["clubId"] as? Int, 10)
        XCTAssertEqual(state?.isLiked, true)
        XCTAssertEqual(state?.likeCount, 13)
    }

    // MARK: post writes

    func testPostCreateIsPostJSONWithClubContentImagesAndPlayRecordRef() async throws {
        let ref = ClubPostRefOption(refType: 1, refID: 880, title: "Bund night walk")
        let request = try await sendWrite(.create(content: "Join us Saturday", images: ["https://img.example.test/a.jpg", "https://img.example.test/b.jpg"], ref: ref), evidence: fixtureEvidence())
        XCTAssertEqual(request.url?.path, "/api/club/post/create")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "content", "images", "refType", "refId"])
        XCTAssertEqual(body["clubId"] as? Int, 10)
        XCTAssertEqual(body["content"] as? String, "Join us Saturday")
        XCTAssertEqual(body["images"] as? String, "https://img.example.test/a.jpg;https://img.example.test/b.jpg")
        XCTAssertEqual(body["refType"] as? Int, 1)
        XCTAssertEqual(body["refId"] as? Int, 880)
    }

    func testPostCreateNoticeAddsTypeTwoForAdministrators() async throws {
        let request = try await sendWrite(.create(content: "Route change", images: [], notice: true), evidence: fixtureEvidence(admin: true))
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "content", "type"])
        XCTAssertEqual(body["type"] as? Int, 2)
    }

    func testPostUpdateIsPostJSONWithIDContentImagesVersionAndRequestID() async throws {
        let request = try await sendWrite(.update(content: "Sunday loop done, 12 km", images: ["https://img.example.test/a.jpg"], requestID: "k60-edit-20"), evidence: fixtureEvidence(post: try fixturePost()))
        XCTAssertEqual(request.url?.path, "/api/club/post/update")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "content", "images", "version", "requestId"])
        XCTAssertEqual(body["id"] as? Int, 20)
        XCTAssertEqual(body["version"] as? Int, 2)
        XCTAssertEqual(body["requestId"] as? String, "k60-edit-20")
        XCTAssertEqual(body["images"] as? String, "https://img.example.test/a.jpg")
    }

    func testPostPinIsPostJSONWithIDPinnedVersionAndRequestIDForNotices() async throws {
        let notice = try fixturePost(["type": 2, "authorMemberId": 6])
        let request = try await sendWrite(.pin(true, requestID: "k60-pin-20"), evidence: fixtureEvidence(post: notice, admin: true))
        XCTAssertEqual(request.url?.path, "/api/club/post/pin")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "pinned", "version", "requestId"])
        XCTAssertEqual(body["pinned"] as? Bool, true)
        XCTAssertEqual(body["version"] as? Int, 2)
    }

    func testPostDeleteIsPostJSONWithIDOnly() async throws {
        let request = try await sendWrite(.delete, evidence: fixtureEvidence(post: try fixturePost()))
        XCTAssertEqual(request.url?.path, "/api/club/post/delete")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 20)
    }

    func testPostReportIsPostJSONWithIDOnlyForSomeoneElsesPost() async throws {
        let request = try await sendWrite(.report, evidence: fixtureEvidence(post: try fixturePost(["authorMemberId": 6])))
        XCTAssertEqual(request.url?.path, "/api/club/post/report")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 20)
    }

    func testPostLikeIsPostJSONWithPostIDAndIdempotentLikedTarget() async throws {
        let request = try await sendWrite(.toggleLike, evidence: fixtureEvidence(post: try fixturePost(["isLiked": 1])))
        XCTAssertEqual(request.url?.path, "/api/club/post/like")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["postId", "liked"])
        XCTAssertEqual(body["postId"] as? Int, 20)
        XCTAssertEqual(body["liked"] as? Bool, false)
    }

    func testPostRepostIsPostJSONWithPostIDOnly() async throws {
        let request = try await sendWrite(.repost(true), evidence: fixtureEvidence(post: try fixturePost(["authorMemberId": 6])))
        XCTAssertEqual(request.url?.path, "/api/club/post/repost")
        XCTAssertEqual(ClubPostRepostToggle.Endpoint.repost.rawValue, "api/club/post/repost")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["postId"])
        XCTAssertEqual(body["postId"] as? Int, 20)
    }

    func testPostRepostUndoIsPostJSONWithPostIDOnly() async throws {
        let request = try await sendWrite(.repost(false), evidence: fixtureEvidence(post: try fixturePost(["authorMemberId": 6, "viewerReposted": true])))
        XCTAssertEqual(request.url?.path, "/api/club/post/repost/undo")
        XCTAssertEqual(ClubPostRepostToggle.Endpoint.undo.rawValue, "api/club/post/repost/undo")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["postId"])
    }

    func testPostWriteRejectedCodeSurfacesAsRejected() async throws {
        let t = ClubPostRecorder()
        t.reply = Data(#"{"code":403,"msg":"not a member","data":null}"#.utf8)
        let review = try ClubCommunityReview(operation: .toggleLike, evidence: fixtureEvidence(post: try fixturePost()))
        do {
            try await writeService(t).submit(review, session: try session(), check: {})
            XCTFail("a 403 business code must not count as sent")
        } catch {
            XCTAssertEqual(error as? ClubCommunityFailure, .rejected(403))
        }
        XCTAssertEqual(t.requests.first?.url?.path, "/api/club/post/like")
    }

    // MARK: comment writes

    func testCommentCreateIsPostJSONWithPostIDAndContent() async throws {
        let request = try await sendWrite(.comment("Count me in"), evidence: fixtureEvidence(post: try fixturePost()))
        XCTAssertEqual(request.url?.path, "/api/club/post/comment/create")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["postId", "content"])
        XCTAssertEqual(body["postId"] as? Int, 20)
        XCTAssertEqual(body["content"] as? String, "Count me in")
    }

    func testCommentDeleteIsPostJSONWithCommentIDOnly() async throws {
        let mine = try ClubCommunityComment(json: ["id": 302, "postId": 20, "memberId": 5, "content": "Count me in"])
        let request = try await sendWrite(.deleteComment, evidence: fixtureEvidence(post: try fixturePost(), comment: mine))
        XCTAssertEqual(request.url?.path, "/api/club/post/comment/delete")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 302)
    }

    func testCommentReportIsPostJSONWithCommentIDOnlyForSomeoneElsesComment() async throws {
        let theirs = try ClubCommunityComment(json: ["id": 301, "postId": 20, "memberId": 6, "content": "See you there"])
        let request = try await sendWrite(.reportComment, evidence: fixtureEvidence(post: try fixturePost(), comment: theirs))
        XCTAssertEqual(request.url?.path, "/api/club/post/comment/report")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 301)
    }

    // MARK: pending receipt

    func testOperationReceiptIsPostJSONWithTheSevenSelectorKeysAndDecodesStatus() async throws {
        let t = ClubPostRecorder()
        let operationID = UUID(uuidString: "6F1C2B3A-1111-4222-8333-944455556666")!
        let target = try ClubCommunityPendingTarget(accountID: 5, clubID: 10, postID: 20)
        let record = try ClubCommunityPendingRecord(target: target, operationID: operationID, operationKind: "edit", phase: .unknownLocked, requestID: "k60-edit-20", postVersion: 2)
        t.reply = envelope(#"{"operationId":"6F1C2B3A-1111-4222-8333-944455556666","clubId":10,"postId":20,"commentId":0,"requestId":"k60-edit-20","status":"ACKNOWLEDGED"}"#)
        let query = ClubCommunityHTTPPendingOutcomeQuery(dormantBaseURL: clubPostBase, transport: t, enabled: true)
        let result = try await query.queryOutcome(for: record, session: try session(), check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/operation/receipt")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), clubPostToken)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "postId", "commentId", "operationId", "operationKind", "requestId", "version"])
        XCTAssertEqual(body["operationId"] as? String, operationID.uuidString)
        XCTAssertEqual(body["operationKind"] as? String, "edit")
        XCTAssertEqual(body["version"] as? Int, 2)
        XCTAssertEqual(result, .resolved(.acknowledged(operationID: operationID)))

        t.reply = envelope(#"{"operationId":"6F1C2B3A-1111-4222-8333-944455556666","clubId":10,"postId":20,"commentId":0,"requestId":"k60-edit-20","status":"REJECTED","rejectedCode":409}"#)
        let rejected = try await query.queryOutcome(for: record, session: try session(), check: {})
        XCTAssertEqual(rejected, .resolved(.rejected(operationID: operationID, code: 409)))
    }
}

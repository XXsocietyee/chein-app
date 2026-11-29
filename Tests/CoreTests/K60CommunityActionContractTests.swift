import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// K60-B slice 18: the reviewed `/api/v1/community` writer (`SquareCommunityActionAccess`) for the MP
/// `pages/square/detail` row: 桃心 (like), 收藏 (bookmark), 评论 / 回复 (comment, reply) and comment 点赞.
/// Every write goes through the real request builder and approval check, then one recording transport.
private final class K60CommunityActionWire: HTTPTransport {
    var requests: [URLRequest] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(#"{"code":200,"msg":"ok","data":{}}"#.utf8), 200)
    }
}

@MainActor private final class K60CommunityActionReader: SocialActionAccess {
    let identity = SocialAccountIdentity(accountID: 7, epoch: 1, role: "player")
    let availability: SocialActionAvailability = .disabled
    var performed = 0
    func snapshot(target: SocialActionTarget) async throws -> SocialActionSnapshot { SocialActionSnapshot(target: target) }
    func perform(_ command: SocialActionCommand, snapshot: SocialActionSnapshot, expectedIdentity: SocialAccountIdentity) async throws -> SocialActionReceipt {
        performed += 1
        throw SocialActionWriteFailure.notSent
    }
}

@MainActor final class K60CommunityActionContractTests: XCTestCase {
    private let k60ActionBase = URL(string: "https://friend.test/native")!

    private func k60ActionContext() throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: k60ActionBase, role: "player",
            session: try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-community-action", token: "synthetic-community-7", role: "player"))
    }

    private func k60ActionPost() throws -> SquarePost {
        let json = #"{"post":{"id":705,"authorId":82,"version":6,"lifecycle":"PUBLISHED","body":"周末西湖夜徒步","authorNickname":"湖边漫步者","likeCount":12,"commentCount":3,"viewerLiked":false,"viewerBookmarked":true,"audience":"PUBLIC","commentPolicy":"EVERYONE"},"viewerCanComment":true,"media":[],"references":[]}"#
        return try JSONDecoder().decode(SquarePost.self, from: Data(json.utf8)).qualified(as: .communityV1)
    }

    private func k60ActionComment() throws -> SquareComment {
        let json = #"{"id":912,"post_id":705,"author_id":83,"version":1,"body":"几点集合？","lifecycle":"PUBLISHED","author_approval_state":"VISIBLE","author_nickname":"路人甲","like_count":2,"viewer_liked":false}"#
        return try JSONDecoder().decode(SquareComment.self, from: Data(json.utf8)).qualified(as: .communityV1)
    }

    /// Sends one command and returns the single request plus its JSON body.
    private func k60ActionSend(_ command: SocialActionCommand, target: SocialActionTarget) async throws -> (URLRequest, [String: Any]) {
        let wire = K60CommunityActionWire(), reader = K60CommunityActionReader()
        let context = try k60ActionContext()
        let approval = try SquareCommunityWriteApproval(context: context, expiresAt: Date().addingTimeInterval(600))
        let access = SquareCommunityActionAccess(base: reader, configuration: try APIConfiguration(baseURL: k60ActionBase), transport: wire,
                                                 approval: { approval }, current: { context })
        let post = try k60ActionPost()
        let comment = try k60ActionComment()
        let snapshot = SocialActionSnapshot(target: target, post: post, comment: target.commentID == nil ? nil : comment)
        let receipt = try await access.perform(command, snapshot: snapshot, expectedIdentity: reader.identity)
        XCTAssertFalse(receipt.synthetic)
        XCTAssertEqual(reader.performed, 0, "v1 writes never fall back to the base access")
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-community-7")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let data = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return (request, body)
    }

    func testPostLikeIsPostActionsWithTypeRequestIDAndAppSquareSource() async throws {
        let (request, body) = try await k60ActionSend(.postAction(.like, enabled: true, requestID: "k60-like-705-000001"), target: .post(705))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/v1/community/posts/705/actions")
        XCTAssertEqual(Set(body.keys), ["actionType", "requestId", "source"])
        XCTAssertEqual(body["actionType"] as? String, "LIKE")
        XCTAssertEqual(body["requestId"] as? String, "k60-like-705-000001")
        XCTAssertEqual(body["source"] as? String, "APP_SQUARE")
    }

    func testPostUnlikeIsDeleteOnActionsLikeWithRequestIDOnly() async throws {
        let (request, body) = try await k60ActionSend(.postAction(.like, enabled: false, requestID: "k60-unlike-705-00001"), target: .post(705))
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.path, "/native/api/v1/community/posts/705/actions/LIKE")
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual(body["requestId"] as? String, "k60-unlike-705-00001")
    }

    func testBookmarkAddIsPostActionsAndRemoveIsDeleteOnActionsBookmark() async throws {
        let (add, addBody) = try await k60ActionSend(.postAction(.bookmark, enabled: true, requestID: "k60-save-705-0000001"), target: .post(705))
        XCTAssertEqual(add.httpMethod, "POST")
        XCTAssertEqual(add.url?.path, "/native/api/v1/community/posts/705/actions")
        XCTAssertEqual(addBody["actionType"] as? String, "BOOKMARK")
        XCTAssertEqual(addBody["source"] as? String, "APP_SQUARE")

        let (remove, removeBody) = try await k60ActionSend(.postAction(.bookmark, enabled: false, requestID: "k60-unsave-705-00001"), target: .post(705))
        XCTAssertEqual(remove.httpMethod, "DELETE")
        XCTAssertEqual(remove.url?.path, "/native/api/v1/community/posts/705/actions/BOOKMARK")
        XCTAssertEqual(Set(removeBody.keys), ["requestId"])
        XCTAssertEqual(removeBody["requestId"] as? String, "k60-unsave-705-00001")
    }

    func testCommentIsPostCommentsWithTrimmedBodyAndClientRequestIDAndReplyCarriesParentID() async throws {
        let (root, rootBody) = try await k60ActionSend(.communityComment(text: "  七点断桥见  ", requestID: "k60-comment-705-0001"), target: .post(705))
        XCTAssertEqual(root.httpMethod, "POST")
        XCTAssertEqual(root.url?.path, "/native/api/v1/community/posts/705/comments")
        XCTAssertEqual(Set(rootBody.keys), ["body", "clientRequestId"])
        XCTAssertEqual(rootBody["body"] as? String, "七点断桥见")
        XCTAssertEqual(rootBody["clientRequestId"] as? String, "k60-comment-705-0001")

        let (reply, replyBody) = try await k60ActionSend(.communityComment(text: "收到", requestID: "k60-reply-912-000001"), target: .comment(postID: 705, commentID: 912))
        XCTAssertEqual(reply.httpMethod, "POST")
        XCTAssertEqual(reply.url?.path, "/native/api/v1/community/posts/705/comments")
        XCTAssertEqual(Set(replyBody.keys), ["body", "clientRequestId", "parentId"])
        XCTAssertEqual(replyBody["parentId"] as? Int, 912)
    }

    func testCommentLikeIsPostCommentActionsAndUnlikeIsDeleteOnActionsLike() async throws {
        let (like, likeBody) = try await k60ActionSend(.communityCommentLike(enabled: true, requestID: "k60-clike-912-000001"), target: .comment(postID: 705, commentID: 912))
        XCTAssertEqual(like.httpMethod, "POST")
        XCTAssertEqual(like.url?.path, "/native/api/v1/community/comments/912/actions")
        XCTAssertEqual(Set(likeBody.keys), ["requestId"])
        XCTAssertEqual(likeBody["requestId"] as? String, "k60-clike-912-000001")

        let (unlike, unlikeBody) = try await k60ActionSend(.communityCommentLike(enabled: false, requestID: "k60-cunlike-912-0001"), target: .comment(postID: 705, commentID: 912))
        XCTAssertEqual(unlike.httpMethod, "DELETE")
        XCTAssertEqual(unlike.url?.path, "/native/api/v1/community/comments/912/actions/LIKE")
        XCTAssertEqual(Set(unlikeBody.keys), ["requestId"])
    }
}

import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// K60-B slice 18: versioned community reads in `SquareService` (square feed, my posts / bookmarks,
/// post comment thread). MP `pages/square/detail` (body, 桃心+数, 评论+数, 收藏, comment rows with reply name),
/// `pages/mylike/mylike` (收藏) and the Me 推文 tab read the same fields.
private final class K60CommunityFeedWire: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [String: String] = [:]
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard let path = request.url?.path, let json = replies[path] else { throw URLError(.badURL) }
        return (Data(json.utf8), 200)
    }
}

@MainActor final class K60CommunityFeedContractTests: XCTestCase {
    private let k60FeedToken = "synthetic-feed-token"

    private func k60FeedService(_ wire: K60CommunityFeedWire) throws -> SquareService {
        SquareService(configuration: try APIConfiguration(baseURL: URL(string: "https://friend.test")!), transport: wire)
    }

    private func k60FeedQuery(_ request: URLRequest?) -> [String: String] {
        guard let url = request?.url, let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return [:] }
        var values: [String: String] = [:]
        for item in items { values[item.name] = item.value ?? "" }
        return values
    }

    private let k60FeedPostJSON = #"{"post":{"id":705,"authorId":82,"version":6,"lifecycle":"PUBLISHED","body":"周末西湖夜徒步","authorNickname":"湖边漫步者","authorAvatar":"avatars/82.jpg","likeCount":12,"commentCount":3,"viewerLiked":true,"viewerBookmarked":true,"publishedAt":"2026-11-28T20:15:00+08:00","poiName":"西湖·断桥","cityCode":"330100","audience":"PUBLIC","commentPolicy":"EVERYONE"},"media":[{"media_type":"IMAGE","derived_object_key":"square/705/1.jpg"},{"media_type":"IMAGE","derived_object_key":"square/705/2.jpg"}],"references":[{"reference_type":"ACTIVITY","reference_id":"3301","snapshot_json":"{\"title\":\"西湖夜徒步\",\"cover_url\":\"activity/3301.jpg\"}"}],"viewerCanComment":true}"#

    func testFeedIsGetOnModeWithLimitCursorScoreAndCityAndDecodesPostCard() async throws {
        let wire = K60CommunityFeedWire()
        wire.replies["/api/v1/community/feeds/NEARBY"] = #"{"code":200,"data":{"items":["# + k60FeedPostJSON + #"],"hasMore":true,"nextCursor":704,"nextCursorScore":88}}"#
        let page = try await k60FeedService(wire).feed(query: SquareQuery(mode: .nearby, keyword: "夜徒步", cityCode: "330100"),
                                                       cursor: SquareCursor(id: 710, score: 91), token: k60FeedToken, limit: 20)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/v1/community/feeds/NEARBY")
        XCTAssertEqual(k60FeedQuery(request), ["limit": "20", "cursor": "710", "cursorScore": "91", "keyword": "夜徒步", "cityCode": "330100"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60FeedToken)

        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextCursor, SquareCursor(id: 704, score: 88))
        let post = try XCTUnwrap(page.items.first)
        XCTAssertEqual(post.generation, .communityV1)
        XCTAssertEqual(post.id, 705)
        XCTAssertEqual(post.version, 6)
        XCTAssertEqual(post.memberID, 82)
        XCTAssertEqual(post.contents, "周末西湖夜徒步")
        XCTAssertEqual(post.nickname, "湖边漫步者")
        XCTAssertEqual(post.avatar, "avatars/82.jpg")
        XCTAssertEqual(post.likeCount, 12)
        XCTAssertEqual(post.commentCount, 3)
        XCTAssertEqual(post.isLiked, 1)
        XCTAssertEqual(post.isBookmarked, 1)
        XCTAssertEqual(post.images, ["square/705/1.jpg", "square/705/2.jpg"])
        XCTAssertEqual(post.address, "西湖·断桥")
        XCTAssertEqual(post.cityCode, "330100")
        XCTAssertEqual(post.createTime, "2026-11-28T20:15:00+08:00")
        XCTAssertEqual(post.referenceType, "ACTIVITY")
        XCTAssertEqual(post.referenceID, 3301)
        XCTAssertEqual(post.referenceTitle, "西湖夜徒步")
        XCTAssertEqual(post.dataType, 1)
        XCTAssertEqual(post.dataID, 3301)
        XCTAssertTrue(post.viewerCanComment)
    }

    func testMyPostsIsGetWithLimitAndCursorAndRequiresBooleanHasMore() async throws {
        let wire = K60CommunityFeedWire()
        wire.replies["/api/v1/community/me/posts"] = #"{"code":200,"data":{"items":["# + k60FeedPostJSON + #"],"hasMore":false,"nextCursor":null}}"#
        let page = try await k60FeedService(wire).mine(.posts, cursor: SquareCursor(id: 720), pageSize: 20, token: k60FeedToken)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/v1/community/me/posts")
        XCTAssertEqual(k60FeedQuery(request), ["limit": "20", "cursor": "720"])
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
        XCTAssertEqual(page.items.map(\.id), [705])
        XCTAssertEqual(page.items.first?.generation, .communityV1)

        let broken = K60CommunityFeedWire()
        broken.replies["/api/v1/community/me/posts"] = #"{"code":200,"data":{"items":[]}}"#
        do {
            _ = try await k60FeedService(broken).mine(.posts, token: k60FeedToken)
            XCTFail("a page without a boolean hasMore is malformed")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
    }

    func testMyBookmarksIsGetWithLimitOnlyOnFirstPageAndDecodesSavedPost() async throws {
        let wire = K60CommunityFeedWire()
        wire.replies["/api/v1/community/me/bookmarks"] = #"{"code":200,"data":{"items":["# + k60FeedPostJSON + #"],"hasMore":true,"nextCursor":705}}"#
        let page = try await k60FeedService(wire).mine(.bookmarks, pageSize: 20, token: k60FeedToken)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/v1/community/me/bookmarks")
        XCTAssertEqual(k60FeedQuery(request), ["limit": "20"])
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextCursor, SquareCursor(id: 705, score: nil))
        XCTAssertEqual(page.items.first?.isBookmarked, 1)
        XCTAssertEqual(page.items.first?.nickname, "湖边漫步者")
    }

    func testPostCommentsIsGetWithLimitFiftyAndDecodesThreadReplyAndCounts() async throws {
        let wire = K60CommunityFeedWire()
        wire.replies["/api/v1/community/posts/705/comments"] = #"{"code":200,"data":{"items":[{"id":912,"post_id":705,"author_id":83,"version":1,"body":"几点集合？","lifecycle":"PUBLISHED","author_approval_state":"VISIBLE","author_nickname":"路人甲","author_avatar":"avatars/83.jpg","like_count":2,"viewer_liked":true,"create_time":"2026-11-28 21:02:00","parent_id":null},{"id":913,"post_id":705,"author_id":82,"version":0,"body":"七点断桥","lifecycle":"PUBLISHED","author_approval_state":"VISIBLE","author_nickname":"湖边漫步者","like_count":0,"viewer_liked":false,"create_time":"2026-11-28 21:05:00","parent_id":912,"root_id":912,"replied_to_member_id":83},{"id":910,"post_id":705,"author_id":84,"version":3,"body":"已报名","lifecycle":"PUBLISHED","author_approval_state":"VISIBLE","author_nickname":"小林","like_count":5,"create_time":"2026-11-28 20:40:00"}],"nextCursor":910}}"#
        let page = try await k60FeedService(wire).comments(route: SquareContentRoute(id: 705, generation: .communityV1), pageNumber: 1, token: k60FeedToken)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/v1/community/posts/705/comments")
        XCTAssertEqual(k60FeedQuery(request), ["limit": "50"])
        XCTAssertEqual(wire.requests.count, 1)

        XCTAssertFalse(page.hasMore, "two root threads are fewer than the 50-root page")
        XCTAssertEqual(page.items.map(\.id), [912, 913, 910])
        let first = page.items[0], reply = page.items[1]
        XCTAssertEqual(first.generation, .communityV1)
        XCTAssertEqual(first.communityPostID, 705)
        XCTAssertEqual(first.contents, "几点集合？")
        XCTAssertEqual(first.nickname, "路人甲")
        XCTAssertEqual(first.avatar, "avatars/83.jpg")
        XCTAssertEqual(first.likeCount, 2)
        XCTAssertEqual(first.isLiked, 1)
        XCTAssertEqual(first.createTime, "2026-11-28 21:02:00")
        XCTAssertEqual(first.version, 1)
        XCTAssertNil(first.parentID)
        XCTAssertEqual(reply.parentID, 912)
        XCTAssertEqual(reply.rootID, 912)
        XCTAssertEqual(reply.repliedToMemberID, 83)
        XCTAssertEqual(reply.likeCount, 0)
        XCTAssertEqual(reply.replyName(in: page.items), "路人甲")
    }
}

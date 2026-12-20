import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for own-account collections and the community feature flags (receipt
/// `docs/release/receipts/k60-contracts-r3.md`, slice 5). Drives `AccountCollectionService` (coupon/myrecvlist,
/// creativesquare/list favorites) and `SquareService` (config/features) through a recording transport.
final class K60AccountCollectionContractTests: XCTestCase {
    private actor Recorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private let reply: Data
        init(_ json: String) { reply = Data(json.utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let baseURL = URL(string: "https://8120.example.test/prod-api/")!
    private let token = "collection-k60-token"

    private func firstRequest(_ t: Recorder) async throws -> URLRequest {
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        return try XCTUnwrap(requests.first)
    }

    /// Field names of a multipart/form-data body built by `AuthRequestBuilder.makeFormRequest`.
    private func formNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func formBody(_ request: URLRequest) throws -> String {
        String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
    }

    private func collections(_ t: Recorder) throws -> AccountCollectionService {
        AccountCollectionService(configuration: try APIConfiguration(baseURL: baseURL), transport: t, legacyFavoritesList: true)
    }

    // MARK: api/coupon/myrecvlist

    func testMyReceivedCouponsIsPostFormWithKeywordAndDecodesCouponFields() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":[{"id":901,"couponId":44,"useStatus":0,"couponName":"夜走 9 折券","couponDescription":"","note":"限西湖夜走使用","getTime":"2026-11-20 10:00:00","useTime":null,"startTime":"2026-12-01 00:00:00","endTime":"2026-12-31 23:59:59","shopName":" 夜行小店 ","shopAddress":"杭州市西湖区北山街 8 号","shopLat":0,"shopLng":120.15},{"id":902,"useStatus":1,"couponName":"咖啡券","shopName":"  ","shopLat":"30.2"}]}"#)
        let coupons = try await collections(t).coupons(keyword: "夜走", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/coupon/myrecvlist")
        XCTAssertEqual(try formNames(request), ["keyword"])
        XCTAssertTrue(try formBody(request).contains("name=\"keyword\"\r\n\r\n夜走\r\n"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(coupons.map(\.id), [901, 902])
        let first = try XCTUnwrap(coupons.first), second = try XCTUnwrap(coupons.last)
        XCTAssertEqual(first.couponID, 44)
        XCTAssertEqual(first.status, .unused)
        XCTAssertEqual(first.name, "夜走 9 折券")
        XCTAssertEqual(first.displayDescription, "限西湖夜走使用")
        XCTAssertEqual(first.receivedTime, "2026-11-20 10:00:00")
        XCTAssertNil(first.usedTime)
        XCTAssertEqual(first.startTime, "2026-12-01 00:00:00")
        XCTAssertEqual(first.endTime, "2026-12-31 23:59:59")
        XCTAssertEqual(first.shopName, "夜行小店")
        XCTAssertEqual(first.shopAddress, "杭州市西湖区北山街 8 号")
        XCTAssertEqual(first.shopLatitude, 0)
        XCTAssertEqual(first.shopLongitude, 120.15)
        XCTAssertTrue(first.hasShopNavigation)
        XCTAssertEqual(second.status, .used)
        XCTAssertNil(second.shopName)
        XCTAssertNil(second.shopLatitude)
        XCTAssertFalse(second.hasShopNavigation)
    }

    func testMyReceivedCouponsWithoutKeywordSendsNoFields() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":[]}"#)
        let coupons = try await collections(t).coupons(token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.url?.path, "/prod-api/api/coupon/myrecvlist")
        XCTAssertEqual(try formNames(request), [])
        XCTAssertTrue(coupons.isEmpty)
    }

    // MARK: api/creativesquare/list (favorites)

    func testFavoritePostsIsPostFormWithFavoriteOnlyPageAndDecodesLegacyRows() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"rows":[{"id":3001,"memberId":102,"contents":"断桥的夜色","pics":"https://friend.test/p1.jpg,https://friend.test/p2.jpg","address":"断桥残雪","likeNum":12,"commentCount":0,"isLiked":1,"isBookmarked":1,"memberNickname":"小周","memberAvatar":"https://friend.test/a102.png","clubId":7,"clubName":"西湖夜行社","createTime":"2026-11-27 21:00:00"}],"total":1}}"#)
        let page = try await collections(t).favoritePosts(pageNumber: 1, pageSize: 10, token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creativesquare/list")
        XCTAssertEqual(AccountCollectionFavoritesPageModel.postsPath, "/api/creativesquare/list")
        XCTAssertEqual(try formNames(request), ["favorite_only", "pageNum", "pageSize"])
        XCTAssertTrue(try formBody(request).contains("name=\"favorite_only\"\r\n\r\n1\r\n"))
        XCTAssertEqual(page.pageNumber, 1)
        XCTAssertEqual(page.pageSize, 10)
        XCTAssertNotNil(page.rawPayload)
        XCTAssertFalse(page.hasMore)
        let post = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(post.id, 3001)
        XCTAssertEqual(post.generation, .legacySquare)
        XCTAssertEqual(post.memberID, 102)
        XCTAssertEqual(post.contents, "断桥的夜色")
        XCTAssertEqual(post.images, ["https://friend.test/p1.jpg", "https://friend.test/p2.jpg"])
        XCTAssertEqual(post.address, "断桥残雪")
        XCTAssertEqual(post.likeCount, 12)
        XCTAssertEqual(post.commentCount, 0)
        XCTAssertEqual(post.isLiked, 1)
        XCTAssertEqual(post.isBookmarked, 1)
        XCTAssertEqual(post.nickname, "小周")
        XCTAssertEqual(post.avatar, "https://friend.test/a102.png")
        XCTAssertEqual(post.clubID, 7)
        XCTAssertEqual(post.clubName, "西湖夜行社")
        XCTAssertEqual(post.createTime, "2026-11-27 21:00:00")
    }

    // MARK: api/config/features

    func testConfigFeaturesIsPostFormWithoutFieldsAndReadsLiteralTrueFlagsAndFilingNumber() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"communityPostRead":true,"communityPostWrite":1,"aigcFilingNo":" Zhejiang-AIGC-2026-0001 "}}"#)
        let square = SquareService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let flags = try await square.communityFeatures(token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/config/features")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), [])
        XCTAssertTrue(flags.read)
        XCTAssertFalse(flags.write)
        let filing = Recorder(#"{"code":200,"msg":"ok","data":{"aigcFilingNo":"Zhejiang-AIGC-2026-0001"}}"#)
        let number = try await SquareService(configuration: try APIConfiguration(baseURL: baseURL), transport: filing).aigcFilingNumber(token: token)
        let filingRequest = try await firstRequest(filing)
        XCTAssertEqual(filingRequest.url?.path, "/prod-api/api/config/features")
        XCTAssertEqual(number, "Zhejiang-AIGC-2026-0001")
    }
}

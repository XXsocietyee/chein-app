import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, slice 7 (receipt `docs/release/receipts/k60-contracts-r3.md`): the MP square detail
/// social routes (`pages/square/detail`): comment list/add/like/report (`api/comment/*`), post like/report/bookmark/delete
/// (`api/creativesquare/*`), plus the hidden legal reader route (`api/agreement/get`).
/// Each test drives the real Core service or the real Core request builder through a recording transport.
private final class K60SquareSocialRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [String: String] = [:]
    var fallback = #"{"code":200,"msg":"ok","data":null}"#
    var bookmarked = true
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        if path.hasSuffix("api/creativesquare/bookmark") { bookmarked = false }
        if path.hasSuffix("api/creativesquare/info") {
            return (Data("{\"code\":200,\"data\":{\"id\":701,\"isBookmarked\":\(bookmarked ? 1 : 0)}}".utf8), 200)
        }
        let key = replies.keys.first { path.hasSuffix($0) }
        return (Data((key.flatMap { replies[$0] } ?? fallback).utf8), 200)
    }
}

@MainActor private final class K60SquareSocialJournal: OperationPendingJournal {
    var value: OperationPendingRecord?
    func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? {
        guard let value, value.ownerKey == ownerKey, value.targetKey == targetKey else { return nil }
        return value
    }
    func write(_ record: OperationPendingRecord) throws { value = record }
    func clear(_ record: OperationPendingRecord) throws { if value == record { value = nil } }
}

@MainActor final class K60SquareSocialContractTests: XCTestCase {
    private let base = URL(string: "https://square.example.test/prod-api/")!
    private let squareToken = "k60-square-social-token"

    private func configuration() throws -> APIConfiguration { try APIConfiguration(baseURL: base) }

    private func formNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func formHas(_ request: URLRequest, _ field: String, _ value: String) throws -> Bool {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        return text.contains("name=\"\(field)\"\r\n\r\n\(value)\r\n")
    }

    private func assertMultipartPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/" + path)
        XCTAssertNil(request.url?.query)
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
    }

    private func onlyRequest(_ recorder: K60SquareSocialRecorder) throws -> URLRequest {
        XCTAssertEqual(recorder.requests.count, 1)
        return try XCTUnwrap(recorder.requests.first)
    }

    private func legacySnapshot(_ target: SocialActionTarget) throws -> SocialActionSnapshot {
        let post = try SquareSyntheticFixtures.post()
        let comment = try target.commentID.flatMap { id in try SquareSyntheticFixtures.comments().first { $0.id == id } }
        return SocialActionSnapshot(target: target, post: post, comment: comment)
    }

    // MARK: api/comment/list (SquareService, MP square detail comments)

    func testCommentListIsPostFormWithOwnerTypeThreeOwnerPageAndDecodesRows() async throws {
        let recorder = K60SquareSocialRecorder()
        recorder.replies["api/comment/list"] = #"{"code":200,"msg":"ok","data":{"rows":[{"id":801,"memberId":81,"contents":"夜里的断桥很安静","memberNickname":"阿青","memberAvatar":"https://cdn.example.test/a81.jpg","imgArr":"https://cdn.example.test/c1.jpg;https://cdn.example.test/c2.jpg","rating":0,"likeCount":3,"isLiked":1,"createTime":"2026-11-20 21:05:00"},{"id":802,"memberId":82,"contents":"同感","memberNickname":"Lin","createTime":"2026-11-21 08:00:00","reply_id":801,"replied_to_member_id":81}]}}"#
        let service = SquareService(configuration: try configuration(), transport: recorder)
        let page = try await service.comments(postID: 701, pageNumber: 1, pageSize: 20, token: squareToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/comment/list")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), squareToken)
        XCTAssertEqual(try formNames(request), ["owner_type", "owner_id", "pageNum", "pageSize"])
        XCTAssertTrue(try formHas(request, "owner_type", "3"))
        XCTAssertTrue(try formHas(request, "owner_id", "701"))
        XCTAssertTrue(try formHas(request, "pageSize", "20"))
        XCTAssertEqual(page.items.map(\.id), [801, 802])
        let first = try XCTUnwrap(page.items.first)
        XCTAssertEqual(first.memberID, 81)
        XCTAssertEqual(first.nickname, "阿青")
        XCTAssertEqual(first.avatar, "https://cdn.example.test/a81.jpg")
        XCTAssertEqual(first.contents, "夜里的断桥很安静")
        XCTAssertEqual(first.images.count, 2)
        XCTAssertEqual(first.likeCount, 3)
        XCTAssertEqual(first.isLiked, 1)
        XCTAssertEqual(first.createTime, "2026-11-20 21:05:00")
        XCTAssertEqual(first.generation, .legacySquare)
        XCTAssertNil(first.parentID)
        XCTAssertEqual(page.items[1].parentID, 801)
        XCTAssertEqual(page.items[1].repliedToMemberID, 81)
        XCTAssertNil(page.items[1].likeCount)
        XCTAssertEqual(page.items[1].replyName(in: page.items), "阿青")
    }

    // MARK: api/comment/add (RoamPlaceCommentClient, owner type 4 place review)

    func testCommentAddIsPostFormWithOwnerRatingContentsReplyAndRequestID() async throws {
        let recorder = K60SquareSocialRecorder()
        recorder.replies["api/comment/add"] = #"{"code":200,"msg":"评论成功","data":null}"#
        let client = RoamPlaceCommentClient(configuration: try configuration(), transport: recorder)
        let outcome = await client.publish(poiID: 31, stars: 4, text: "  适合夜走  ", requestID: "k60-review-0001", token: squareToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/comment/add")
        XCTAssertEqual(try formNames(request), ["owner_type", "owner_id", "rating", "contents", "reply_id", "requestId"])
        XCTAssertTrue(try formHas(request, "owner_type", "4"))
        XCTAssertTrue(try formHas(request, "owner_id", "31"))
        XCTAssertTrue(try formHas(request, "rating", "4"))
        XCTAssertTrue(try formHas(request, "contents", "适合夜走"))
        XCTAssertTrue(try formHas(request, "reply_id", "0"))
        XCTAssertEqual(outcome, .published)
    }

    func testCommentAddBusinessRefusalKeepsServerMessage() async throws {
        let recorder = K60SquareSocialRecorder()
        recorder.replies["api/comment/add"] = #"{"code":500,"msg":"评论包含敏感内容","data":null}"#
        let client = RoamPlaceCommentClient(configuration: try configuration(), transport: recorder)
        let outcome = await client.publish(poiID: 31, stars: 5, text: "好", requestID: "k60-review-0002", token: squareToken)
        XCTAssertEqual(outcome, .rejected("评论包含敏感内容"))
    }

    // MARK: api/comment/like and api/creativesquare/like (SocialActionRequestBuilder → recorder → receipt)

    func testCommentLikeIsPostFormWithIDOnlyAndAcknowledgesCode200() async throws {
        let recorder = K60SquareSocialRecorder()
        let target = SocialActionTarget.comment(postID: 701, commentID: 802)
        let builder = SocialActionRequestBuilder(configuration: try configuration())
        let built = try builder.make(.toggleCommentLike, snapshot: try legacySnapshot(target),
                                     identity: SocialAccountIdentity(accountID: 81, epoch: 1), token: squareToken)
        let (data, status) = try await recorder.send(built)
        let receipt = try SquareCommunityActionAccess.receipt(data: data, status: status)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/comment/like")
        XCTAssertEqual(try formNames(request), ["id"])
        XCTAssertTrue(try formHas(request, "id", "802"))
        XCTAssertFalse(receipt.synthetic)
    }

    func testPostLikeIsPostFormWithIDAndTypeOneAndAcknowledgesCode200() async throws {
        let recorder = K60SquareSocialRecorder()
        let builder = SocialActionRequestBuilder(configuration: try configuration())
        let built = try builder.make(.legacyPostLike, snapshot: try legacySnapshot(.post(701)),
                                     identity: SocialAccountIdentity(accountID: 81, epoch: 1), token: squareToken)
        let (data, status) = try await recorder.send(built)
        let receipt = try SquareCommunityActionAccess.receipt(data: data, status: status)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/creativesquare/like")
        XCTAssertEqual(try formNames(request), ["id", "type"])
        XCTAssertTrue(try formHas(request, "id", "701"))
        XCTAssertTrue(try formHas(request, "type", "1"))
        XCTAssertFalse(receipt.synthetic)
    }

    // MARK: api/comment/report and api/creativesquare/report (UGCContentSafetyHTTPService)

    func testCommentReportIsPostFormWithIDAndReasonAndKeepsServerMessage() async throws {
        let recorder = K60SquareSocialRecorder()
        recorder.replies["api/comment/report"] = #"{"code":200,"msg":"举报已提交，平台将审核","data":null}"#
        let service = UGCContentSafetyHTTPService(configuration: try configuration(), transport: recorder)
        let message = try await service.submitReport(target: .comment(id: 802), reason: UGCReportReasonOption(code: "SPAM", label: "垃圾广告"),
                                                     details: "", policyVersion: "v1", token: squareToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/comment/report")
        XCTAssertEqual(try formNames(request), ["id", "reason"])
        XCTAssertTrue(try formHas(request, "id", "802"))
        XCTAssertTrue(try formHas(request, "reason", "垃圾广告"))
        XCTAssertEqual(message, "举报已提交，平台将审核")
    }

    func testPostReportIsPostFormWithIDAndReasonAndSurfacesRefusal() async throws {
        let recorder = K60SquareSocialRecorder()
        recorder.replies["api/creativesquare/report"] = #"{"code":200,"msg":"举报成功","data":null}"#
        let service = UGCContentSafetyHTTPService(configuration: try configuration(), transport: recorder)
        let message = try await service.submitReport(target: .creativeSquarePost(id: 701), reason: UGCReportReasonOption(code: "PORN", label: "色情低俗"),
                                                     details: "", policyVersion: "v1", token: squareToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/creativesquare/report")
        XCTAssertEqual(try formNames(request), ["id", "reason"])
        XCTAssertTrue(try formHas(request, "id", "701"))
        XCTAssertTrue(try formHas(request, "reason", "色情低俗"))
        XCTAssertEqual(message, "举报成功")

        let refused = K60SquareSocialRecorder()
        refused.replies["api/creativesquare/report"] = #"{"code":500,"msg":"您已举报过该内容","data":null}"#
        let second = UGCContentSafetyHTTPService(configuration: try configuration(), transport: refused)
        do {
            _ = try await second.submitReport(target: .creativeSquarePost(id: 701), reason: UGCReportReasonOption(code: "PORN", label: "色情低俗"),
                                              details: "", policyVersion: "v1", token: squareToken)
            XCTFail("a refused report must throw")
        } catch let error as UGCContentSafetyError {
            XCTAssertEqual(error, .serverRejected("您已举报过该内容"))
        }
    }

    // MARK: api/creativesquare/bookmark (ProfileFavoriteRemovalController)

    func testBookmarkRemovalIsPostFormWithIDBookmarkZeroRequestIDAndRereadsInfo() async throws {
        let recorder = K60SquareSocialRecorder()
        recorder.replies["api/creativesquare/bookmark"] = #"{"code":200,"msg":"ok","data":null}"#
        let config = try configuration(), scope = UUID()
        let identity = SocialAccountIdentity(accountID: 7, epoch: 1, role: "player")
        let session = try ProfileFavoriteRemovalSession(identity: identity, namespace: "k60-square", collectionScope: scope, market: .china, token: squareToken)
        let endpoint = try OperationEndpointApproval(baseURL: config.baseURL, namespace: "k60-square", accountID: 7, paths: ProfileFavoriteRemovalApproval.paths)
        let grant = try ProfileFavoriteRemovalApproval(endpoint: endpoint, identity: identity, postID: 701, expiresAt: Date().addingTimeInterval(600))
        let journal = K60SquareSocialJournal()
        let controller = ProfileFavoriteRemovalController(configuration: config, approvals: [grant], transport: recorder, journal: journal, current: { session })
        let post = try JSONDecoder().decode(SquarePost.self, from: Data(#"{"id":701,"memberId":91,"contents":"Saved walk"}"#.utf8)).qualified(as: .legacySquare)
        let id = try XCTUnwrap(controller.begin(post: post, collectionScope: scope))
        await controller.prepare(id)
        let review = try XCTUnwrap(controller.review)
        await controller.confirm(review)
        XCTAssertEqual(controller.phase, .removed)
        XCTAssertNil(journal.value)
        let paths = recorder.requests.compactMap { $0.url?.path }
        XCTAssertEqual(paths, ["/prod-api/api/creativesquare/info", "/prod-api/api/creativesquare/info",
                               "/prod-api/api/creativesquare/bookmark", "/prod-api/api/creativesquare/info"])
        let write = try XCTUnwrap(recorder.requests.first { $0.url?.path.hasSuffix("/bookmark") == true })
        assertMultipartPost(write, path: "api/creativesquare/bookmark")
        XCTAssertEqual(try formNames(write), ["id", "bookmark", "request_id"])
        XCTAssertTrue(try formHas(write, "id", "701"))
        XCTAssertTrue(try formHas(write, "bookmark", "0"))
        let info = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(try formNames(info), ["id"])
    }

    // MARK: api/creativesquare/delete (CreativeSquareAuthorDeleteClient)

    func testPostDeleteIsPostFormWithIDThenRereadsOwnListWithIsMy() async throws {
        let recorder = K60SquareSocialRecorder()
        recorder.replies["api/creativesquare/delete"] = #"{"code":200,"msg":"删除成功","data":null}"#
        recorder.replies["api/creativesquare/list"] = #"{"code":200,"msg":"ok","data":{"rows":[{"id":702,"contents":"another walk"}],"total":1}}"#
        let client = CreativeSquareAuthorDeleteClient(configuration: try configuration(), transport: recorder)
        let command = try CreativeSquareAuthorDelete(postID: 701, authorMemberID: 81)
        let remaining = try await client.deleteOwnAndReread(command, viewerMemberID: 81, token: squareToken)
        XCTAssertEqual(recorder.requests.count, 2)
        let delete = try XCTUnwrap(recorder.requests.first)
        assertMultipartPost(delete, path: "api/creativesquare/delete")
        XCTAssertEqual(try formNames(delete), ["id"])
        XCTAssertTrue(try formHas(delete, "id", "701"))
        let list = try XCTUnwrap(recorder.requests.last)
        assertMultipartPost(list, path: "api/creativesquare/list")
        XCTAssertEqual(try formNames(list), ["is_my", "pageNum", "pageSize"])
        XCTAssertTrue(try formHas(list, "is_my", "1"))
        XCTAssertEqual(remaining, [702])
    }

    func testPostDeleteByNonAuthorIsNeverSent() async throws {
        let recorder = K60SquareSocialRecorder()
        let client = CreativeSquareAuthorDeleteClient(configuration: try configuration(), transport: recorder)
        let command = try CreativeSquareAuthorDelete(postID: 701, authorMemberID: 81)
        do {
            _ = try await client.deleteOwnAndReread(command, viewerMemberID: 82, token: squareToken)
            XCTFail("a non-author delete must throw")
        } catch let error as SocialActionBlock {
            XCTAssertEqual(error, .ownerRequired)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/agreement/get (hidden: the bundled legal reader never requests it)

    func testAgreementGetStaysHiddenAndUncataloged() {
        XCTAssertEqual(SettingsLegalAgreementPage.hiddenAgreementGetPath, "api/agreement/get")
        XCTAssertTrue(SettingsLegalAgreementPage.agreementGetStaysHidden)
        XCTAssertNil(ChinaReviewedRouteCapability.mark(for: "/api/agreement/get"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/agreement/get"))
    }
}

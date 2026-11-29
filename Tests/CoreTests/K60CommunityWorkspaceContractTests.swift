import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, slice 6 (receipt `docs/release/receipts/k60-contracts-r3.md`): the square composer
/// workspace. Drives the real `SquareWorkspaceService` through a recording transport for the community v1 routes
/// (`api/v1/community/guidelines/*`, `drafts`, `reference-options/{type}`, `media/register`, `posts*`), the
/// legacy square detail and publish (`api/creativesquare/info`, `api/creativesquare/action`) and the image upload
/// (`api/common/uploadOSS`). Pins method, query/body names and decoded fields. Nothing here opens a release switch.
private final class K60CommunityWorkspaceRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    /// Reply chosen by the longest matching path suffix, so `posts/9100/publish` never takes the `posts/9100` reply.
    var replies: [String: String] = [:]
    var fallback = #"{"code":200,"msg":"ok","data":null}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        let key = replies.keys.filter { path.hasSuffix($0) }.max { $0.count < $1.count }
        return (Data((key.flatMap { replies[$0] } ?? fallback).utf8), 200)
    }
}

@MainActor final class K60CommunityWorkspaceContractTests: XCTestCase {
    private let base = URL(string: "https://square.example.test/prod-api/")!
    private let squareToken = "k60-community-workspace-token"
    private let draftPostJSON = #"{"code":200,"msg":"ok","data":{"id":9100,"version":3,"lifecycle":"DRAFT","authorId":102,"body":"断桥的夜色"}}"#

    private func service(_ recorder: K60CommunityWorkspaceRecorder) throws -> SquareWorkspaceService {
        SquareWorkspaceService(configuration: try APIConfiguration(baseURL: base), transport: recorder)
    }

    private func onlyRequest(_ recorder: K60CommunityWorkspaceRecorder) throws -> URLRequest {
        XCTAssertEqual(recorder.requests.count, 1)
        return try XCTUnwrap(recorder.requests.first)
    }

    private func queryItems(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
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

    private func formHas(_ request: URLRequest, _ field: String, _ value: String) throws -> Bool {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        return text.contains("name=\"\(field)\"\r\n\r\n\(value)\r\n")
    }

    private func assertJSONCall(_ request: URLRequest, _ method: String, _ path: String) {
        XCTAssertEqual(request.httpMethod, method)
        XCTAssertEqual(request.url?.path, "/prod-api/" + path)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), squareToken)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertFalse(request.httpShouldHandleCookies)
    }

    private func draftPost() throws -> SquareWorkspacePost {
        let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(draftPostJSON.utf8)) as? [String: Any])
        let data = try JSONSerialization.data(withJSONObject: try XCTUnwrap(root["data"]), options: [.sortedKeys])
        return try SquareWorkspacePost(data: data)
    }

    // MARK: api/v1/community/guidelines/active

    func testGuidelineActiveIsGetWithoutBodyAndKeepsIDAndRawRules() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"id":4,"version":"2026.11","title":"社区公约","rules":["不发广告"]}}"#
        let guideline = try await service(recorder).guideline(token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "GET", "api/v1/community/guidelines/active")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(guideline.id, 4)
        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: guideline.raw) as? [String: Any])
        XCTAssertEqual(raw["title"] as? String, "社区公约")
        XCTAssertEqual((raw["rules"] as? [String])?.count, 1)
    }

    // MARK: api/v1/community/drafts

    func testDraftsIsGetWithLimitAndCursorAndDecodesDraftPosts() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"items":[{"id":9100,"version":3,"lifecycle":"DRAFT","authorId":102,"body":"断桥的夜色"}],"nextCursor":9099}}"#
        let page = try await service(recorder).drafts(cursor: 9200, token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "GET", "api/v1/community/drafts")
        XCTAssertEqual(queryItems(request), ["limit": "30", "cursor": "9200"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(page.items.map(\.id), [9100])
        let post = try XCTUnwrap(page.items.first)
        XCTAssertEqual(post.authorID, 102)
        XCTAssertEqual(post.version, 3)
        XCTAssertEqual(post.lifecycle, "DRAFT")
        XCTAssertEqual(post.lane, .communityV1)
        XCTAssertEqual(page.nextCursor, 9099)
        XCTAssertFalse(page.hasMore)
    }

    // MARK: api/v1/community/posts/{id}/revisions

    func testRevisionsIsGetOnPostPathAndReturnsTheRevisionArray() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":[{"version":2,"body":"旧文"},{"version":3,"body":"断桥的夜色"}]}"#
        let bytes = try await service(recorder).revisions(postID: 9100, token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "GET", "api/v1/community/posts/9100/revisions")
        XCTAssertNil(request.url?.query)
        let rows = try XCTUnwrap(try JSONSerialization.jsonObject(with: bytes) as? [[String: Any]])
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.last?["version"] as? Int, 3)
    }

    // MARK: api/v1/community/reference-options/{type}

    func testReferenceOptionsIsGetWithLimitAndDecodesNameAndEitherCityCodeSpelling() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":[{"id":12,"name":"西湖夜走线","city_code":"330100"},{"id":13,"name":"灵隐小径","cityCode":"330100"},{"id":14,"name":"无城市"}]}"#
        let options = try await service(recorder).options(type: "ROUTE", token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "GET", "api/v1/community/reference-options/ROUTE")
        XCTAssertEqual(queryItems(request), ["limit": "30"])
        XCTAssertEqual(options.map(\.id), [12, 13, 14])
        XCTAssertEqual(options.map(\.name), ["西湖夜走线", "灵隐小径", "无城市"])
        XCTAssertEqual(options[0].cityCode, "330100")
        XCTAssertEqual(options[1].cityCode, "330100")
        XCTAssertNil(options[2].cityCode)
        let refused = K60CommunityWorkspaceRecorder()
        do { _ = try await service(refused).options(type: "MERCHANT", token: squareToken); XCTFail("unknown type must not send") }
        catch { XCTAssertEqual(error as? SquareWorkspaceFailure, .invalid) }
        XCTAssertTrue(refused.requests.isEmpty)
    }

    // MARK: api/v1/community/posts/{id} (GET)

    func testCommunityPostDetailIsGetAndDecodesVersionLifecycleAuthor() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"post":{"id":9100,"version":3,"lifecycle":"PUBLISHED","memberId":102,"body":"断桥的夜色","poiName":"断桥","audience":"PUBLIC"},"media":[{"id":601,"mediaType":"IMAGE","derivedObjectKey":"https://cdn.example.test/m601.jpg"}],"references":[{"referenceType":"ROUTE","referenceId":12}]}}"#
        let post = try await service(recorder).detail(postID: 9100, token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "GET", "api/v1/community/posts/9100")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(post.id, 9100)
        XCTAssertEqual(post.authorID, 102)
        XCTAssertEqual(post.version, 3)
        XCTAssertEqual(post.lifecycle, "PUBLISHED")
        let draft = try post.editableDraft()
        XCTAssertEqual(draft.body, "断桥的夜色")
        XCTAssertEqual(draft.address, "断桥")
        XCTAssertEqual(draft.media.map(\.existingMediaID), [601])
        XCTAssertEqual(draft.reference, SquareWorkspaceReference(type: "ROUTE", id: 12))
    }

    // MARK: api/creativesquare/info

    func testLegacyInfoIsPostFormWithIDAndOnlyAcceptsApprovedRows() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"id":3001,"memberId":102,"contents":"断桥的夜色","pics":"https://cdn.example.test/p1.jpg;https://cdn.example.test/p2.jpg","address":"断桥残雪","dataId":12,"dataType":3,"status":1,"delFlag":0}}"#
        let post = try await service(recorder).detail(postID: 3001, lane: .legacy, token: squareToken)
        let request = try onlyRequest(recorder)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creativesquare/info")
        XCTAssertEqual(try formNames(request), ["id"])
        XCTAssertTrue(try formHas(request, "id", "3001"))
        XCTAssertEqual(post.lane, .legacy)
        XCTAssertEqual(post.authorID, 102)
        XCTAssertNil(post.version)
        XCTAssertNil(post.lifecycle)
        let draft = try post.editableDraft(lane: .legacy)
        XCTAssertEqual(draft.body, "断桥的夜色")
        XCTAssertEqual(draft.address, "断桥残雪")
        XCTAssertEqual(draft.media.map(\.objectKey), ["https://cdn.example.test/p1.jpg", "https://cdn.example.test/p2.jpg"])
        XCTAssertEqual(draft.reference, SquareWorkspaceReference(type: "ROUTE", id: 12))
        XCTAssertEqual(draft.legacySourceDigest?.count, 64)

        let pending = K60CommunityWorkspaceRecorder()
        pending.fallback = #"{"code":200,"msg":"ok","data":{"id":3002,"memberId":102,"contents":"审核中","status":0}}"#
        do { _ = try await service(pending).detail(postID: 3002, lane: .legacy, token: squareToken); XCTFail("status 0 is not a published legacy post") }
        catch { XCTAssertEqual(error as? SquareWorkspaceFailure, .malformed) }
    }

    // MARK: api/creativesquare/action

    func testLegacyActionCreateIsPostFormWithContentsPicsAddressRequestAndReference() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"已提交审核","data":{"lifecycle":"PUBLISHED"}}"#
        var draft = SquareWorkspaceDraft(workflowID: "wf-k60-legacy-0001", body: "  断桥的夜色  ")
        draft.media = [SquareWorkspaceMedia(objectKey: "square/p1.jpg"), SquareWorkspaceMedia(objectKey: "square/p2.jpg")]
        draft.address = "断桥残雪"
        draft.reference = SquareWorkspaceReference(type: "ROUTE", id: 12)
        let lifecycle = try await service(recorder).legacyPublishLifecycle(draft: draft, token: squareToken)
        let request = try onlyRequest(recorder)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creativesquare/action")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), squareToken)
        XCTAssertEqual(try formNames(request), ["contents", "pics", "address", "request_id", "data_id", "data_type"])
        XCTAssertTrue(try formHas(request, "contents", "断桥的夜色"))
        XCTAssertTrue(try formHas(request, "pics", "square/p1.jpg;square/p2.jpg"))
        XCTAssertTrue(try formHas(request, "address", "断桥残雪"))
        XCTAssertTrue(try formHas(request, "request_id", "wf-k60-legacy-0001"))
        XCTAssertTrue(try formHas(request, "data_id", "12"))
        XCTAssertTrue(try formHas(request, "data_type", "3"))
        XCTAssertEqual(lifecycle, "PUBLISHED")
    }

    func testLegacyActionEditSendsOnlyIDContentsAndReference() throws {
        var draft = SquareWorkspaceDraft(workflowID: "wf-k60-legacy-0002", postID: 3001, expectedVersion: nil, sourceLifecycle: nil, body: "改过的夜色")
        draft.sourceLane = .legacy
        draft.legacySourceDigest = String(repeating: "a", count: 64)
        draft.media = [SquareWorkspaceMedia(objectKey: "square/p1.jpg")]
        draft.address = "不随编辑发送"
        draft.reference = SquareWorkspaceReference(type: "ACTIVITY", id: 501)
        let recorder = K60CommunityWorkspaceRecorder()
        let request = try service(recorder).legacyRequest(draft: draft, token: squareToken)
        XCTAssertEqual(request.url?.path, "/prod-api/api/creativesquare/action")
        XCTAssertEqual(try formNames(request), ["contents", "id", "data_id", "data_type"])
        XCTAssertTrue(try formHas(request, "id", "3001"))
        XCTAssertTrue(try formHas(request, "data_type", "1"))
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/common/uploadOSS

    func testUploadOSSIsPostMultipartFileWithCommunityProofAndDecodesReceipt() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","url":"square/2026/11/m.jpg","byteSize":2048,"mimeType":"image/jpeg","uploadReceipt":"rcpt-k60-1"}"#
        let bytes = Data(repeating: 0xff, count: 2048)
        let media = try await service(recorder).upload(bytes: bytes, mimeType: "image/jpeg", communityProof: true, token: squareToken)
        let request = try onlyRequest(recorder)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/common/uploadOSS")
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary=Square-"))
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertTrue(text.contains("name=\"file\"; filename=\"image.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n"))
        XCTAssertTrue(text.contains("name=\"bizType\"\r\n\r\nCOMMUNITY_POST\r\n"))
        XCTAssertEqual(media.objectKey, "square/2026/11/m.jpg")
        XCTAssertEqual(media.byteSize, 2048)
        XCTAssertEqual(media.mimeType, "image/jpeg")
        XCTAssertEqual(media.uploadReceipt, "rcpt-k60-1")
        XCTAssertTrue(media.hasProof)
        let plain = try service(recorder).uploadRequest(bytes: bytes, mimeType: "image/png", communityProof: false, token: squareToken)
        let plainText = String(decoding: try XCTUnwrap(plain.httpBody), as: UTF8.self)
        XCTAssertTrue(plainText.contains("filename=\"image.png\""))
        XCTAssertFalse(plainText.contains("bizType"))
    }

    // MARK: api/v1/community/guidelines/ack

    func testGuidelineAckIsPostJSONWithVersionRequestIDAndScene() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        try await service(recorder).acknowledge(guidelineID: 4, workflowID: "wf-k60-0003", token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "POST", "api/v1/community/guidelines/ack")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["guidelineVersionId", "requestId", "scene"])
        XCTAssertEqual(body["guidelineVersionId"] as? Int, 4)
        XCTAssertEqual(body["requestId"] as? String, "guideline-4-wf-k60-0003")
        XCTAssertEqual(body["scene"] as? String, "PUBLISH")
    }

    // MARK: api/v1/community/media/register + api/v1/community/posts (POST)

    func testCreateRegistersMediaThenPostsJSONWithEveryComposerField() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.replies["api/v1/community/media/register"] = #"{"code":200,"msg":"ok","data":{"id":601}}"#
        recorder.replies["api/v1/community/posts"] = draftPostJSON
        var draft = SquareWorkspaceDraft(workflowID: "wf-k60-0004", body: " 断桥的夜色 ")
        draft.media = [SquareWorkspaceMedia(objectKey: "square/2026/11/m.jpg", byteSize: 2048, mimeType: "image/jpeg", uploadReceipt: "rcpt-k60-1")]
        draft.address = "断桥"
        draft.cityCode = "330100"
        draft.reference = SquareWorkspaceReference(type: "ROUTE", id: 12)
        let post = try await service(recorder).upsert(draft: draft, guidelineID: 4, publishing: false, token: squareToken)
        XCTAssertEqual(recorder.requests.count, 2)
        let register = try XCTUnwrap(recorder.requests.first)
        assertJSONCall(register, "POST", "api/v1/community/media/register")
        let media = try jsonBody(register)
        XCTAssertEqual(Set(media.keys), ["uploadRequestId", "mediaType", "objectKey", "uploadReceipt", "mimeType", "byteSize"])
        XCTAssertEqual(media["uploadRequestId"] as? String, "media-0-wf-k60-0004")
        XCTAssertEqual(media["mediaType"] as? String, "IMAGE")
        XCTAssertEqual(media["objectKey"] as? String, "square/2026/11/m.jpg")
        XCTAssertEqual(media["uploadReceipt"] as? String, "rcpt-k60-1")
        XCTAssertEqual(media["byteSize"] as? Int, 2048)
        let create = try XCTUnwrap(recorder.requests.last)
        assertJSONCall(create, "POST", "api/v1/community/posts")
        let body = try jsonBody(create)
        XCTAssertEqual(Set(body.keys), ["clientRequestId", "communityId", "postType", "body", "audience", "commentPolicy", "replyApprovalEnabled", "slowModeSeconds", "locationPrecision", "cityCode", "poiName", "disclosureType", "safetyLabels", "guidelineVersionId", "mediaIds", "topicCodes", "mentionedMemberIds", "references"])
        XCTAssertEqual(body["clientRequestId"] as? String, "post-wf-k60-0004")
        XCTAssertTrue(body["communityId"] is NSNull)
        XCTAssertEqual(body["postType"] as? String, "ROUTE_DISCOVERY")
        XCTAssertEqual(body["body"] as? String, "断桥的夜色")
        XCTAssertEqual(body["audience"] as? String, "PUBLIC")
        XCTAssertEqual(body["commentPolicy"] as? String, "EVERYONE")
        XCTAssertEqual(body["replyApprovalEnabled"] as? Int, 0)
        XCTAssertEqual(body["slowModeSeconds"] as? Int, 0)
        XCTAssertEqual(body["locationPrecision"] as? String, "CITY")
        XCTAssertEqual(body["cityCode"] as? String, "330100")
        XCTAssertEqual(body["poiName"] as? String, "断桥")
        XCTAssertEqual(body["disclosureType"] as? String, "NONE")
        XCTAssertEqual(body["guidelineVersionId"] as? Int, 4)
        XCTAssertEqual(body["mediaIds"] as? [Int], [601])
        XCTAssertEqual(body["topicCodes"] as? [String], [])
        XCTAssertEqual((body["safetyLabels"] as? [String])?.count, 0)
        XCTAssertEqual((body["mentionedMemberIds"] as? [Int])?.count, 0)
        let references = try XCTUnwrap(body["references"] as? [[String: Any]])
        XCTAssertEqual(references.count, 1)
        XCTAssertEqual(references.first?["referenceType"] as? String, "ROUTE")
        XCTAssertEqual(references.first?["referenceId"] as? Int, 12)
        XCTAssertEqual(references.first?["privacySnapshot"] as? String, "PUBLIC_SAFE")
        XCTAssertNil(body["expectedVersion"])
        XCTAssertEqual(post.id, 9100)
        XCTAssertEqual(post.version, 3)
        XCTAssertEqual(post.lifecycle, "DRAFT")
    }

    // MARK: api/v1/community/posts/{id} (PATCH)

    func testDraftUpdateIsPatchOnPostPathWithExpectedVersion() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = draftPostJSON
        var draft = SquareWorkspaceDraft(workflowID: "wf-k60-0005", postID: 9100, expectedVersion: 2, sourceLifecycle: "DRAFT", body: "断桥的夜色")
        draft.sourceLane = .communityV1
        draft.retainedMediaIDs = [601]
        let post = try await service(recorder).upsert(draft: draft, guidelineID: 4, publishing: false, token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "PATCH", "api/v1/community/posts/9100")
        let body = try jsonBody(request)
        XCTAssertEqual(body["expectedVersion"] as? Int, 2)
        XCTAssertEqual(body["mediaIds"] as? [Int], [601])
        XCTAssertEqual(body["postType"] as? String, "MOMENT")
        XCTAssertEqual(body["locationPrecision"] as? String, "NONE")
        XCTAssertEqual(body["clientRequestId"] as? String, "post-wf-k60-0005")
        XCTAssertEqual(post.id, 9100)
    }

    // MARK: api/v1/community/posts/{id}/publish

    func testPublishIsPostJSONWithExpectedVersionAndRequestID() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"id":9100,"version":4,"lifecycle":"PENDING_REVIEW","authorId":102}}"#
        let published = try await service(recorder).publish(post: try draftPost(), workflowID: "wf-k60-0006", token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "POST", "api/v1/community/posts/9100/publish")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["expectedVersion", "requestId"])
        XCTAssertEqual(body["expectedVersion"] as? Int, 3)
        XCTAssertEqual(body["requestId"] as? String, "publish-wf-k60-0006")
        XCTAssertEqual(published.version, 4)
        XCTAssertEqual(published.lifecycle, "PENDING_REVIEW")
    }

    // MARK: api/v1/community/posts/{id}/location

    func testLocationWithdrawIsDeleteJSONWithExpectedVersionAndPrefixedRequestID() async throws {
        let recorder = K60CommunityWorkspaceRecorder()
        try await service(recorder).withdrawLocation(post: try draftPost(), requestID: "location-withdraw-wf-k60-0007", token: squareToken)
        let request = try onlyRequest(recorder)
        assertJSONCall(request, "DELETE", "api/v1/community/posts/9100/location")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["expectedVersion", "requestId"])
        XCTAssertEqual(body["expectedVersion"] as? Int, 3)
        XCTAssertEqual(body["requestId"] as? String, "location-withdraw-wf-k60-0007")
        let refused = K60CommunityWorkspaceRecorder()
        do { try await service(refused).withdrawLocation(post: try draftPost(), requestID: "wf-k60-0007", token: squareToken); XCTFail("unprefixed request id must not send") }
        catch { XCTAssertEqual(error as? SquareWorkspaceFailure, .invalid) }
        XCTAssertTrue(refused.requests.isEmpty)
    }
}

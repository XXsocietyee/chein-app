import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 7: `api/media/asset/{id}/preview` and `/retry`
/// (MP `pages/privacy` 我的待审媒体: `previewOwnMedia`, `retryOwnMedia`). Receipt `docs/release/receipts/k60-contracts-c-r3.md`.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
private final class K60MediaRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data()
    var status = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
}

final class K60MediaAssetContractTests: XCTestCase {
    private let base = URL(string: "https://media.example.test")!
    private let token = "test-only-k60-media-token"
    private let origins: Set<String> = ["https://cdn.example.test"]

    private func previewReply() -> Data {
        Data(#"{"code":200,"msg":"ok","data":{"authorPreviewUrl":"https://cdn.example.test/private/4401/preview.m4a?sig=test-only"}}"#.utf8)
    }

    func testRetryIsPostWithoutBodyOrQueryAndAcceptsTheOkEnvelope() async throws {
        let recorder = K60MediaRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)
        let service = OwnMediaStatusService(configuration: try APIConfiguration(baseURL: base), transport: recorder)
        try await service.retry(id: 4401, token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.url?.path, "/api/media/asset/4401/retry")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(OwnMediaRetryRoute.assetID(request, baseURL: base), 4401)
    }

    func testRetryRejectionCodeSurfacesAsRejected() async throws {
        let recorder = K60MediaRecorder()
        recorder.reply = Data(#"{"code":409,"msg":"asset is not rejected"}"#.utf8)
        let service = OwnMediaStatusService(configuration: try APIConfiguration(baseURL: base), transport: recorder)
        do {
            try await service.retry(id: 4401, token: token)
            XCTFail("a non-200 envelope must not read as resubmitted")
        } catch let failure as OwnMediaReadFailure {
            XCTAssertEqual(failure, .rejected(code: 409))
        }
        XCTAssertEqual(recorder.requests.count, 1)
    }

    func testAudioPreviewIsGetWithoutBodyAndDecodesAuthorPreviewURL() throws {
        let request = try OwnMediaAudioPreviewRoute.request(baseURL: base, assetID: 4401, token: token)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.url?.path, "/api/media/asset/4401/preview")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertFalse(request.httpShouldHandleCookies)
        let url = try OwnMediaAudioPreviewRoute.decode(previewReply(), status: 200, origins: origins)
        XCTAssertEqual(url.host, "cdn.example.test")
        XCTAssertEqual(url.path, "/private/4401/preview.m4a")
    }

    func testModelPreviewIsTheSameGetAndRefusesAnUnapprovedOrigin() throws {
        let request = try OwnMediaModelPreviewRoute.request(baseURL: base, assetID: 4402, token: token)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.url?.path, "/api/media/asset/4402/preview")
        let url = try OwnMediaModelPreviewRoute.decode(previewReply(), status: 200, origins: origins)
        XCTAssertEqual(url.lastPathComponent, "preview.m4a")
        XCTAssertThrowsError(try OwnMediaModelPreviewRoute.decode(previewReply(), status: 200, origins: ["https://other.example.test"]))
        XCTAssertThrowsError(try OwnMediaAudioPreviewRoute.decode(previewReply(), status: 401, origins: origins))
    }

    // MARK: slice 10: own-media list and status (MP `pages/privacy` 我的待审媒体 `loadOwnMedia`, `checkOwnMedia`)

    func testListIsGetWithoutQueryAndDecodesStateReasonTypeAndUploadDate() async throws {
        let recorder = K60MediaRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"ok","data":[{"assetId":"4402","reviewState":"REJECTED","reviewReason":"  画面含联系方式  ","mediaType":"IMAGE","createdAt":"2026-11-20 09:30:00"},{"assetId":4401,"reviewState":"HOLD","mediaType":"AUDIO","createdAt":1764000000000},{"assetId":4400,"reviewState":"APPROVED","mediaType":"VIDEO"}]}"#.utf8)
        let page = try await OwnMediaService(configuration: try APIConfiguration(baseURL: base), transport: recorder).page(before: nil, token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/media/asset/list")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertTrue(OwnMediaReadRoute.accepts(request, baseURL: base))
        XCTAssertEqual(page.rows.count, 3)
        let first = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(first.id, 4402)
        XCTAssertEqual(first.reviewState, .rejected)
        XCTAssertEqual(first.reviewReason, "画面含联系方式")
        XCTAssertEqual(first.mediaType, .image)
        XCTAssertEqual(first.uploadDate(in: TimeZone(identifier: "Asia/Shanghai")!), "2026-11-20")  // a phone on Beijing time
        XCTAssertEqual(page.rows[1].reviewState, .hold)
        XCTAssertEqual(page.rows[1].mediaType, .audio)
        XCTAssertEqual(page.rows[1].uploadDate(in: TimeZone(identifier: "Asia/Shanghai")!), "2025-11-25")
        XCTAssertEqual(page.rows[2].mediaType, .other)
        XCTAssertEqual(page.rows[2].uploadDate(in: TimeZone(identifier: "Asia/Shanghai")!), "")
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
    }

    func testListOlderPageSendsOnlyBeforeIDAndRefusesRowsNotOlderThanTheCursor() async throws {
        let recorder = K60MediaRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"ok","data":[{"assetId":4500,"reviewState":"HOLD","mediaType":"IMAGE"}]}"#.utf8)
        let service = OwnMediaService(configuration: try APIConfiguration(baseURL: base), transport: recorder)
        do {
            _ = try await service.page(before: 4400, token: token)
            XCTFail("a row newer than the cursor was accepted")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/media/asset/list")
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.map(\.name), ["beforeId"])
        XCTAssertEqual(items.first?.value, "4400")
    }

    func testStatusIsGetByAssetIDAndDecodesTheSameRow() async throws {
        let recorder = K60MediaRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"ok","data":{"assetId":"4402","reviewState":"UNAVAILABLE","reviewReason":"原文件已失效","mediaType":"MODEL3D","createdAt":"2026-11-20T01:30:00Z"}}"#.utf8)
        let status = try await OwnMediaService(configuration: try APIConfiguration(baseURL: base), transport: recorder).status(id: 4402, token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/media/asset/4402")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(OwnMediaStatusRoute.assetID(request, baseURL: base), 4402)
        XCTAssertEqual(status.asset.id, 4402)
        XCTAssertEqual(status.asset.reviewState, .unavailable)
        XCTAssertEqual(status.asset.reviewReason, "原文件已失效")
        XCTAssertEqual(status.asset.mediaType, .model3D)
        XCTAssertEqual(status.asset.uploadDate(in: TimeZone(identifier: "Asia/Shanghai")!), "2026-11-20")  // a phone on Beijing time
    }

    func testStatusForAnotherAssetIsMalformed() async throws {
        let recorder = K60MediaRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"ok","data":{"assetId":"9","reviewState":"HOLD"}}"#.utf8)
        do {
            _ = try await OwnMediaService(configuration: try APIConfiguration(baseURL: base), transport: recorder).status(id: 4402, token: token)
            XCTFail("a row for another asset decoded")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
        XCTAssertEqual(recorder.requests.count, 1)
    }
}

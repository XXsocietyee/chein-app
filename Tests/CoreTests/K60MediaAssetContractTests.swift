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
}

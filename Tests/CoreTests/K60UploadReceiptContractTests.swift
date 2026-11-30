import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `GET api/common/uploadOSS/receipt` (`BusinessRuntimeFeature.imImageUploadReceipt`).
/// The MP reads the `uploadOSS` reply `url` only; the native IM image writer dropped receipt recovery
/// (`docs/release/receipts/mp-states-r3.md`). This pins the runtime route grant shape and that the real
/// `IMExpandedService.recoverImageUpload` sends nothing even with every gate open. Synthetic host and token only.
final class K60UploadReceiptContractTests: XCTestCase {
    private final class K60UploadReceiptRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(#"{"code":200,"data":{"state":"UPLOADED","url":"https://cdn.example.test/im/a.png"}}"#.utf8), 200)
        }
    }

    func testRuntimeRouteGrantIsExactGetUploadOSSReceipt() throws {
        let get = try BusinessRuntimeRoute(method: "GET", path: "api/common/uploadOSS/receipt")
        let post = try BusinessRuntimeRoute(method: "POST", path: "api/common/uploadOSS/receipt")
        let upload = try BusinessRuntimeRoute(method: "POST", path: "api/common/uploadOSS")
        let acceptsGet = BusinessRuntimeFeature.imImageUploadReceipt.accepts(get)
        let acceptsPost = BusinessRuntimeFeature.imImageUploadReceipt.accepts(post)
        let acceptsUpload = BusinessRuntimeFeature.imImageUploadReceipt.accepts(upload)
        XCTAssertTrue(acceptsGet)
        XCTAssertFalse(acceptsPost)
        XCTAssertFalse(acceptsUpload)
    }

    func testImageUploadRecoverySendsNoReceiptReadEvenWithAllGatesOpen() async throws {
        let t = K60UploadReceiptRecorder()
        let configuration = try APIConfiguration(baseURL: URL(string: "https://im.example.test/")!)
        let service = IMExpandedService(configuration: configuration, transport: t, approvedMediaOrigins: ["https://cdn.example.test"],
                                        writesEnabled: true, enabledPaths: ["api/common/uploadOSS", "api/common/uploadOSS/receipt"],
                                        imageUploadReceiptEnabled: true)
        let sha = String(repeating: "a", count: 64)
        do {
            _ = try await service.recoverImageUpload(requestID: UUID(), sourceSHA256: sha, token: "synthetic-im-token")
            XCTFail("uploadOSS/receipt has no native sender; recovery must stay unavailable")
        } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}

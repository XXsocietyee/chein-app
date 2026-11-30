import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// G2-wp-tail: MP `subpackageMember/market/gift/index.js` `redeemCode` keeps one `requestId` per code
/// (`this._reqId`), so a retry after `fail` resends the same id and the server answers with the original grant.
final class G2WPTailPlatformCodeRetryTests: XCTestCase {
    private final class FlakyTransport: HTTPTransport {
        var requests: [URLRequest] = []
        var failFirst = true
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            if failFirst { failFirst = false; throw URLError(.networkConnectionLost) }
            return (Data(#"{"code":200,"data":{"topicIds":[7],"replayed":true}}"#.utf8), 200)
        }
    }

    func testRetryAfterNetworkFailureResendsTheSameRequestID() async throws {
        let transport = FlakyTransport()
        let source = ChannelRedeemSource(configuration: try APIConfiguration(baseURL: URL(string: "https://redeem.example.test/")!),
                                         transport: transport, nowMillis: { Int64(Date().timeIntervalSince1970 * 1000) },
                                         entropy: { String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8)).lowercased() })
        let id = try XCTUnwrap(source.makePlatformCodeRequestID())
        XCTAssertTrue(ChannelRedeemSource.isPlatformCodeRequestID(id))
        let first = try await source.redeemPlatformCode(code: " ABC123 ", token: "synthetic-redeem-token", requestID: id)
        XCTAssertTrue(first.netFail)
        XCTAssertFalse(first.confirmed)
        let second = try await source.redeemPlatformCode(code: "ABC123", token: "synthetic-redeem-token", requestID: id)
        XCTAssertTrue(second.ok)
        XCTAssertEqual(transport.requests.count, 2)
        let ids = try transport.requests.map { request -> String in
            let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
            XCTAssertEqual(Set(body.keys), ["code", "requestId"])
            XCTAssertEqual(body["code"] as? String, "ABC123")
            return try XCTUnwrap(body["requestId"] as? String)
        }
        XCTAssertEqual(ids, [id, id])
    }

    func testRequestIDShapeMatchesMPAndRejectsForeignIDs() throws {
        let source = ChannelRedeemSource(configuration: try APIConfiguration(baseURL: URL(string: "https://redeem.example.test/")!),
                                         transport: FlakyTransport(), nowMillis: { 1_700_000_000_000 }, entropy: { "ab12cd34" })
        XCTAssertEqual(source.makePlatformCodeRequestID(), "code_1700000000000_ab12cd34")
        XCTAssertFalse(ChannelRedeemSource.isPlatformCodeRequestID("cred-1700000000000-ab12cd34"))
        XCTAssertFalse(ChannelRedeemSource.isPlatformCodeRequestID("code_1700000000000_ab12"))
        XCTAssertFalse(ChannelRedeemSource.isPlatformCodeRequestID("code__ab12cd34"))
        let bad = ChannelRedeemSource(configuration: try APIConfiguration(baseURL: URL(string: "https://redeem.example.test/")!),
                                      transport: FlakyTransport(), nowMillis: { 1 }, entropy: { "short" })
        XCTAssertNil(bad.makePlatformCodeRequestID())
    }
}

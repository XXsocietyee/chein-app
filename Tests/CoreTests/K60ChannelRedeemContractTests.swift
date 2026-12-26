import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for channel code redeem (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 10).
/// Drives `ChannelRedeemSource` through a recording transport. MP `market/gift` (mode=code) and `market/passes`.
/// The redeem body carries the code and a request id only; no amount or pay channel is ever sent.
final class K60ChannelRedeemContractTests: XCTestCase {
    private final class RedeemRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func redeemSource(_ t: RedeemRecorder) throws -> ChannelRedeemSource {
        ChannelRedeemSource(configuration: try APIConfiguration(baseURL: URL(string: "https://redeem.example.test/")!), transport: t,
                            nowMillis: { 1_700_000_000_000 }, entropy: { "k60abcd1" })
    }

    func testRedeemStatusIsGetWithoutQueryForGuestAndDecodesExactTrueOnly() async throws {
        let t = RedeemRecorder()
        t.replies = ["{\"code\":200,\"data\":{\"platformCodeEnabled\":true}}", "{\"code\":200,\"data\":{\"platformCodeEnabled\":1}}"]
        let source = try redeemSource(t)
        let enabled = try await source.status(token: nil)
        let numeric = try await source.status(token: "synthetic-redeem-token")
        XCTAssertEqual(t.requests.count, 2)
        let guest = t.requests[0]
        XCTAssertEqual(guest.httpMethod, "GET")
        XCTAssertEqual(guest.url?.path, "/api/channel/redeem/status")
        XCTAssertNil(guest.url?.query)
        XCTAssertNil(guest.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(t.requests[1].value(forHTTPHeaderField: "Authorization"), "synthetic-redeem-token")
        XCTAssertTrue(enabled)
        XCTAssertFalse(numeric)
    }

    private final class StatusReply: HTTPTransport, @unchecked Sendable {
        let body: String
        let status: Int
        var sent = 0
        init(_ body: String, status: Int) {
            self.body = body
            self.status = status
        }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            sent += 1
            return (Data(body.utf8), status)
        }
    }

    private func statusOf(_ body: String, http: Int) async throws -> Bool {
        let source = ChannelRedeemSource(configuration: try APIConfiguration(baseURL: URL(string: "https://redeem.example.test/")!),
                                         transport: StatusReply(body, status: http))
        return try await source.status(token: nil)
    }

    /// The status read is not the redeem write. A 5xx or an unreadable body is no answer: it throws, so the page keeps the
    /// field and says 仍在确认 instead of 兑换暂不可用. The server's own answer that is not exactly true is closed.
    func testRedeemStatusWithoutAnAnswerThrowsAndAnAnswerIsKept() async throws {
        for (body, http) in [("{\"code\":500,\"msg\":\"x\"}", 503), ("<html>gateway</html>", 200), ("", 200)] {
            do {
                _ = try await statusOf(body, http: http)
                XCTFail("no answer must not read as closed (\(http))")
            } catch {
                XCTAssertFalse(error is ChannelRedeemRefusal)
            }
        }
        let closed = try await statusOf("{\"code\":200,\"data\":{\"platformCodeEnabled\":false}}", http: 200)
        XCTAssertFalse(closed)
        let refused = try await statusOf("{\"code\":500,\"msg\":\"x\"}", http: 200)
        XCTAssertFalse(refused)
        let open = try await statusOf("{\"code\":200,\"data\":{\"platformCodeEnabled\":true}}", http: 200)
        XCTAssertTrue(open)
    }

    func testRedeemIsPostJSONWithCodeAndRequestIDOnlyAndDecodesSeatReceipt() async throws {
        let t = RedeemRecorder()
        t.replies = ["{\"code\":200,\"msg\":\"ok\",\"data\":{\"productName\":\"外滩灯谜夜游\",\"seatCount\":2,\"validFrom\":\"2026-12-01\",\"validTo\":\"2026-12-31\",\"registrationNo\":\"REG-2026-0042\",\"replayed\":false}}"]
        let source = try redeemSource(t)
        let envelope = try await source.redeem(code: " GIFT-7Q2K ", token: "synthetic-redeem-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/channel/redeem")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["code", "requestId"])
        XCTAssertEqual(body["code"] as? String, "GIFT-7Q2K")
        let requestID = try XCTUnwrap(body["requestId"] as? String)
        XCTAssertTrue(requestID.hasPrefix("cred-"))
        XCTAssertTrue(requestID.hasSuffix("-k60abcd1"))
        XCTAssertTrue(envelope.ok)
        guard case .redeemed(let receipt) = ChannelRedeemSource.presentation(envelope) else { return XCTFail("expected a redeemed receipt") }
        XCTAssertEqual(receipt.productName, "外滩灯谜夜游")
        XCTAssertEqual(receipt.seatCount, "2")
        XCTAssertEqual(receipt.validFrom, "2026-12-01")
        XCTAssertEqual(receipt.validTo, "2026-12-31")
        XCTAssertEqual(receipt.registrationNo, "REG-2026-0042")
        XCTAssertFalse(receipt.replayed)
    }
}

import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/native/blacklist/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real `NativeBlacklistService` through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60NativeBlacklistContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func context() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: URL(string: "https://blacklist.test/")!, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-blacklist", token: "test-token", role: "player"))
    }

    private func service(_ c: RuntimeDependencyContext, _ t: Recorder, settle: Bool = false) throws -> NativeBlacklistService {
        var paths = NativeBlacklistApproval.readPaths.union([NativeBlacklistApproval.unblockPath])
        if settle { paths.insert(NativeBlacklistApproval.settlePath) }
        let endpoint = try OperationEndpointApproval(baseURL: c.baseURL, namespace: c.session.namespace, accountID: c.session.accountID, paths: paths)
        let a = try NativeBlacklistApproval(endpoint: endpoint, expiresAt: Date().addingTimeInterval(600))
        return try NativeBlacklistService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func bodyKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func receiptJSON(_ command: NativeBlacklistCommand, outcome: String, reason: String) -> String {
        "{\"viewer_id\":2,\"peer_id\":\(command.peerID),\"expected_block_id\":\(command.expectedBlockID),\"request_id\":\"\(command.requestID.uuidString.lowercased())\",\"action\":\"UNBLOCK\",\"payload_hash\":\"\(command.fingerprint)\",\"outcome\":\"\(outcome)\",\"reason\":\"\(reason)\"}"
    }

    func testListIsGetWithCursorAndDecodesItemsAndWriteFlag() async throws {
        let c = try context(), t = Recorder()
        t.reply = envelope(#"{"viewer_id":2,"items":[{"block_id":4410,"peer_id":9,"nickname":"夜跑小林"},{"block_id":4402,"peer_id":31,"nickname":"阿哲"}],"has_more":false,"next_cursor":null,"write_enabled":true}"#)
        let value = try await service(c, t).page(cursor: 0)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/blacklist/list")
        XCTAssertEqual(queryNames(request), ["cursor"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.viewerID, 2)
        XCTAssertEqual(value.items.count, 2)
        XCTAssertEqual(value.items.first?.blockID, 4410)
        XCTAssertEqual(value.items.first?.peerID, 9)
        XCTAssertEqual(value.items.first?.nickname, "夜跑小林")
        XCTAssertEqual(value.items.last?.blockID, 4402)
        XCTAssertFalse(value.hasMore)
        XCTAssertNil(value.nextCursor)
        XCTAssertTrue(value.writeEnabled)
    }

    func testCurrentIsGetWithPeerIDAndDecodesBlockRow() async throws {
        let c = try context(), t = Recorder()
        t.reply = envelope(#"{"viewer_id":2,"peer_id":9,"blocked":true,"block_id":4401}"#)
        let value = try await service(c, t).current(peerID: 9)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/blacklist/current")
        XCTAssertEqual(queryNames(request), ["peer_id"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.viewerID, 2)
        XCTAssertEqual(value.peerID, 9)
        XCTAssertTrue(value.blocked)
        XCTAssertEqual(value.blockID, 4401)
    }

    func testUnblockIsPostWithExactBodyAndDecodesAppliedReceipt() async throws {
        let c = try context(), t = Recorder()
        let command = NativeBlacklistCommand(peerID: 9, expectedBlockID: 4401)
        t.reply = envelope(receiptJSON(command, outcome: "APPLIED", reason: "UNBLOCKED"))
        let receipt = try await service(c, t).unblock(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/blacklist/unblock")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try bodyKeys(request), ["peer_id", "expected_block_id", "request_id"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Audit-Log-Reason"), "SELF_CONFIRMED_UNBLOCK")
        XCTAssertEqual(receipt.viewerID, 2)
        XCTAssertEqual(receipt.peerID, 9)
        XCTAssertEqual(receipt.expectedBlockID, 4401)
        XCTAssertEqual(receipt.action, "UNBLOCK")
        XCTAssertEqual(receipt.payloadHash, command.fingerprint)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.reason, "UNBLOCKED")
    }

    func testReceiptIsGetWithPeerBlockAndRequestIDAndDecodesRejection() async throws {
        let c = try context(), t = Recorder()
        let command = NativeBlacklistCommand(peerID: 9, expectedBlockID: 4401)
        t.reply = envelope(receiptJSON(command, outcome: "REJECTED", reason: "BLOCK_CHANGED"))
        let receipt = try await service(c, t).receipt(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/blacklist/receipt")
        XCTAssertEqual(queryNames(request), ["peer_id", "expected_block_id", "request_id"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.outcome, "REJECTED")
        XCTAssertEqual(receipt.reason, "BLOCK_CHANGED")
        XCTAssertEqual(receipt.requestID, command.requestID.uuidString.lowercased())
    }

    func testSettleIsPostWithExactBodyOnlyWhenTheSettleGrantIsOpen() async throws {
        let c = try context(), closed = Recorder()
        let command = NativeBlacklistCommand(peerID: 9, expectedBlockID: 4401)
        do {
            _ = try await service(c, closed).settle(command)
            XCTFail("settle needs its own path grant")
        } catch { XCTAssertEqual(error as? NativeBlacklistFailure, .notSent) }
        XCTAssertTrue(closed.requests.isEmpty)
        let t = Recorder()
        t.reply = envelope(receiptJSON(command, outcome: "APPLIED", reason: "UNBLOCKED"))
        let receipt = try await service(c, t, settle: true).settle(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/blacklist/settle")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try bodyKeys(request), ["peer_id", "expected_block_id", "request_id"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Audit-Log-Reason"), "SELF_CONFIRMED_SETTLE")
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.expectedBlockID, 4401)
    }
}

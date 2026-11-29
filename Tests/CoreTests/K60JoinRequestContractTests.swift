import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/join-request/*` and `api/invite/revoke` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `ChannelAdmissionGovernanceClient` through a recording transport and pins the method,
/// the exact body keys and the response fields the admission validator reads back.
final class K60JoinRequestContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func client(_ t: Recorder) throws -> ChannelAdmissionGovernanceClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://admission.test/")!)
        let admission = try ChannelRulesAdmission(identity: try ChannelAccount4Identity(accountID: 7, epoch: 1), consentedVersion: 3)
        return try ChannelAdmissionGovernanceClient(configuration: configuration, transport: t, token: "test-token", admission: admission)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testApproveIsPostWithIDRemarkRequestIDAndDecodesApproved() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":"15","status":1,"request_id":"k60-approve-01","join_state":"JOINED"}"#)
        let value = try await client(t).approve(applicationID: 15, note: " welcome ", requestID: "k60-approve-01")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/join-request/approve")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["id", "remark", "request_id"])
        XCTAssertEqual(sent["remark"] as? String, "welcome")
        XCTAssertEqual(value["status"] as? Int, 1)
        XCTAssertEqual(value["id"] as? String, "15")
        XCTAssertEqual(value["join_state"] as? String, "JOINED")
    }

    func testRejectIsPostWithReasonCodeNoteRequestIDAndDecodesRejected() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":"15","status":2,"request_id":"k60-reject-01","join_state":"REJECTED"}"#)
        let value = try await client(t).reject(applicationID: 15, reasonCode: 9, note: "Team is full this week", requestID: "k60-reject-01")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/join-request/reject")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["id", "reject_reason_code", "reject_note", "request_id"])
        XCTAssertEqual(sent["reject_reason_code"] as? Int, 9)
        XCTAssertEqual(value["status"] as? Int, 2)
        XCTAssertEqual(value["join_state"] as? String, "REJECTED")
    }

    func testCancelIsPostWithIDAndRequestIDAndDecodesCancelled() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":"15","status":3,"request_id":"k60-cancel-01"}"#)
        let value = try await client(t).cancel(applicationID: 15, requestID: "k60-cancel-01")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/join-request/cancel")
        XCTAssertEqual(Set(try body(request).keys), ["id", "request_id"])
        XCTAssertEqual(value["status"] as? Int, 3)
        XCTAssertEqual(value["request_id"] as? String, "k60-cancel-01")
    }

    func testInviteRevokeIsPostWithInviteReasonRequestIDAndDecodesStatus() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"invite_id":"8","status":1,"request_id":"k60-revoke-01"}"#)
        let value = try await client(t).revokeInvite(inviteID: 8, reason: " replaced ", requestID: "k60-revoke-01")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/invite/revoke")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["invite_id", "reason", "request_id"])
        XCTAssertEqual(sent["reason"] as? String, "replaced")
        XCTAssertEqual(value["invite_id"] as? String, "8")
        XCTAssertEqual(value["status"] as? Int, 1)
    }

    func testRejectWithOtherReasonAndNoNoteIsNotSent() async throws {
        let t = Recorder()
        do {
            _ = try await client(t).reject(applicationID: 15, reasonCode: 9, note: "  ", requestID: "k60-reject-02")
            XCTFail("reason 9 needs a note")
        } catch { XCTAssertEqual(error as? ChannelAuthorizationError, .invalidCatalog) }
        XCTAssertTrue(t.requests.isEmpty)
    }

    private func catalog() throws -> ChannelCatalogEntry {
        try ChannelCatalogEntry(channelID: 21, conversationID: 12, kind: .group,
                                rules: try ChannelRulesCAS(publishedVersion: 3, pendingVersion: nil, expectedVersion: 3))
    }

    func testSubmitIsPostWithGuildKindIDRequestIDInviteMessageAndDecodesPending() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":"31","status":0,"request_id":"k60-submit-01","join_state":"PENDING","invite_id":"4"}"#)
        let value = try await client(t).submit(catalog: catalog(), kind: 1, spaceID: 12, inviteID: 4, message: "  周末一起夜跑  ", requestID: "k60-submit-01")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/join-request/submit")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["guild_kind", "guild_id", "request_id", "invite_id", "message"])
        XCTAssertEqual(sent["guild_kind"] as? Int, 1)
        XCTAssertEqual(sent["guild_id"] as? Int, 12)
        XCTAssertEqual(sent["invite_id"] as? Int, 4)
        XCTAssertEqual(sent["message"] as? String, "周末一起夜跑")
        XCTAssertEqual(value["id"] as? String, "31")
        XCTAssertEqual(value["status"] as? Int, 0)
        XCTAssertEqual(value["join_state"] as? String, "PENDING")
        XCTAssertEqual(value["request_id"] as? String, "k60-submit-01")
    }

    func testSubmitWithoutInviteOrMessageSendsOnlyKindIDRequestID() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":"32","status":0,"request_id":"k60-submit-02"}"#)
        _ = try await client(t).submit(catalog: catalog(), kind: 3, spaceID: 12, inviteID: nil, message: "   ", requestID: "k60-submit-02")
        let request = try XCTUnwrap(t.requests.first)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["guild_kind", "guild_id", "request_id"])
        XCTAssertEqual(sent["guild_kind"] as? Int, 3)
    }
}

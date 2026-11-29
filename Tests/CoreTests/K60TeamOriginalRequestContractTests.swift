import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/team/original-request` (friend team offer write + receipt recovery)
/// through the real `NativeFriendTeamInviteService`. Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 13.
@MainActor final class K60TeamOriginalRequestContractTests: XCTestCase {
    private final class OriginalRequestK60Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func originalRequestContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: URL(string: "https://team-original.test/")!, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-team-original", token: "test-token", role: "player"))
    }

    private func originalRequestService(_ c: RuntimeDependencyContext, _ t: OriginalRequestK60Recorder) throws -> NativeFriendTeamInviteService {
        let endpoint = try OperationEndpointApproval(baseURL: c.baseURL, namespace: c.session.namespace,
                                                     accountID: c.session.accountID, paths: NativeFriendTeamInviteApproval.paths)
        let approval = try NativeFriendTeamInviteApproval(endpoint: endpoint, mode: .team(77), allowWrites: true,
                                                          expiresAt: Date().addingTimeInterval(600))
        return try NativeFriendTeamInviteService(context: c, approval: approval, transport: t, current: { true }, unauthorized: {})
    }

    private func originalRequestOffer() throws -> NativeFriendTeamInviteCommand {
        let peers = [NativeFriendChannelInvitePeer(id: 9, version: 4), NativeFriendChannelInvitePeer(id: 12, version: 2)]
        return try NativeFriendTeamInviteCommand(action: "FRIEND_OFFER", body: .init(teamId: 77, peers: peers))
    }

    func testOriginalRequestWriteIsJSONPostWithEnvelopeAndDecodesIssuedOffers() async throws {
        let c = try originalRequestContext(), t = OriginalRequestK60Recorder()
        let command = try originalRequestOffer()
        let first = "0b7c1c3e-6a51-4c55-9e1a-0d6f1b2a3c41", second = "6f8e2d4a-1b3c-4d5e-8f90-a1b2c3d4e5f6"
        t.reply = Data(("{\"code\":200,\"msg\":\"ok\",\"data\":{\"contract\":\"ORIGINAL_TEAM_REQUEST_V1\",\"outcome\":\"APPLIED\",\"requestId\":\"\(command.requestID)\",\"action\":\"FRIEND_OFFER\",\"teamId\":77,\"targetKey\":\"friend-offer:77\",\"requestFingerprint\":\"\(command.fingerprint)\",\"friendOffer\":{\"offers\":[{\"offer_id\":\"\(first)\",\"peer_id\":\"9\"},{\"offer_id\":\"\(second)\",\"peer_id\":\"12\"}]}}}").utf8)
        let receipt = try await originalRequestService(c, t).write(command)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/original-request")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(request.httpBody, command.raw)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["requestId", "action", "expectedTeamId", "body"])
        XCTAssertEqual(body["action"] as? String, "FRIEND_OFFER")
        XCTAssertEqual((body["expectedTeamId"] as? NSNumber)?.int64Value, 77)
        let inner = try XCTUnwrap(body["body"] as? [String: Any])
        XCTAssertEqual(Set(inner.keys), ["teamId", "peers"])
        let sentPeers = try XCTUnwrap(inner["peers"] as? [[String: Any]])
        XCTAssertEqual(sentPeers.compactMap { ($0["id"] as? NSNumber)?.int64Value }, [9, 12])
        XCTAssertEqual(receipt.contract, "ORIGINAL_TEAM_REQUEST_V1")
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.requestId, command.requestID)
        XCTAssertEqual(receipt.teamId, 77)
        XCTAssertEqual(receipt.targetKey, "friend-offer:77")
        XCTAssertEqual(receipt.requestFingerprint, command.fingerprint)
        XCTAssertEqual(receipt.friendOffer?.offers?.map(\.peerID), ["9", "12"])
        XCTAssertEqual(receipt.friendOffer?.offers?.map(\.offerID), [first, second])
    }

    func testOriginalRequestRecoverIsGetWithRequestIDOnlyAndDecodesRejectedReceipt() async throws {
        let c = try originalRequestContext(), t = OriginalRequestK60Recorder()
        let command = try originalRequestOffer()
        t.reply = Data(("{\"code\":200,\"msg\":\"ok\",\"data\":{\"contract\":\"ORIGINAL_TEAM_REQUEST_V1\",\"outcome\":\"REJECTED\",\"requestId\":\"\(command.requestID)\",\"action\":\"FRIEND_OFFER\",\"teamId\":77,\"targetKey\":\"friend-offer:77\",\"requestFingerprint\":\"\(command.fingerprint)\",\"errorCode\":\"TEAM_FULL\"}}").utf8)
        let receipt = try await originalRequestService(c, t).recover(command)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/team/original-request")
        XCTAssertNil(request.httpBody)
        let url = try XCTUnwrap(request.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.map(\.name), ["requestId"])
        XCTAssertEqual(items.first?.value, command.requestID)
        XCTAssertEqual(receipt.outcome, "REJECTED")
        XCTAssertEqual(receipt.errorCode, "TEAM_FULL")
        XCTAssertNil(receipt.friendOffer)
    }
}

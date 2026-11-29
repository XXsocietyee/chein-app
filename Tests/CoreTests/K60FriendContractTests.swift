import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the friend domain (receipt `docs/release/receipts/k60-contracts-r3.md`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60FriendContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let fixtureHash = String(repeating: "a", count: 64)

    private func context() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: URL(string: "https://friend.test/")!, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-friend", token: "test-token", role: "player"))
    }

    private func endpoint(_ c: RuntimeDependencyContext, _ paths: Set<String>) throws -> OperationEndpointApproval {
        try .init(baseURL: c.baseURL, namespace: c.session.namespace, accountID: c.session.accountID, paths: paths)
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

    // MARK: NativeFriendService

    private func friendService(_ c: RuntimeDependencyContext, _ t: Recorder) throws -> NativeFriendService {
        let a = try NativeFriendApproval(endpoint: endpoint(c, NativeFriendApproval.readPaths.union(NativeFriendApproval.writePaths)),
                                         expiresAt: Date().addingTimeInterval(600))
        return try NativeFriendService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
    }

    func testRelationshipIsGetWithPeerIDAndDecodesConversation() async throws {
        let c = try context(), t = Recorder()
        t.reply = envelope(#"{"viewer_id":2,"peer_id":9,"state":1,"version":4,"conversation_id":77}"#)
        let value = try await friendService(c, t).relationship(peerID: 9)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/relationship")
        XCTAssertEqual(queryNames(request), ["peer_id"])
        XCTAssertEqual(value.viewerID, 2)
        XCTAssertEqual(value.peerID, 9)
        XCTAssertEqual(value.state, .friend)
        XCTAssertEqual(value.version, 4)
        XCTAssertEqual(value.conversationID, 77)
    }

    func testRejectIsPostWithExactBodyAndDecodesReceipt() async throws {
        let c = try context(), t = Recorder()
        let command = NativeFriendCommand(peerID: 9, action: .reject, expectedVersion: 4)
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"action\":\"reject\",\"request_id\":\"\(command.requestID)\",\"outcome\":\"APPLIED\",\"payload_hash\":\"\(command.originalIntentProof)\",\"relationship\":{\"viewer_id\":2,\"peer_id\":9,\"state\":0,\"version\":5}}")
        let receipt = try await friendService(c, t).write(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/reject")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try bodyKeys(request), ["peer_id", "request_id", "msg", "expected_version"])
        XCTAssertEqual(receipt.action, .reject)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.relationship?.state, NativeFriendRelation.none)
        XCTAssertEqual(receipt.relationship?.version, 5)
        XCTAssertNil(receipt.relationship?.conversationID)
    }

    func testReceiptIsGetWithPeerActionRequestIDAndDecodesReview() async throws {
        let c = try context(), t = Recorder(), requestID = UUID().uuidString
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"action\":\"reject\",\"request_id\":\"\(requestID)\",\"outcome\":\"UNKNOWN\"}")
        let receipt = try await friendService(c, t).receipt(peerID: 9, action: .reject, requestID: requestID)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/receipt")
        XCTAssertEqual(queryNames(request), ["peer_id", "action", "request_id"])
        XCTAssertEqual(receipt.outcome, "UNKNOWN")
        XCTAssertNil(receipt.payloadHash)
        XCTAssertNil(receipt.relationship)
    }

    // MARK: NativeFriendMetadataService

    private func metadataService(_ c: RuntimeDependencyContext, _ t: Recorder) throws -> NativeFriendMetadataService {
        let a = try NativeFriendMetadataApproval(endpoint: endpoint(c, NativeFriendMetadataApproval.allowedPaths),
                                                 expiresAt: Date().addingTimeInterval(600), allowsStarChanges: true,
                                                 allowsGroupChanges: true, allowsProgressChanges: true)
        return try NativeFriendMetadataService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
    }

    private let groupsJSON = #"{"viewer_id":2,"list":[{"id":null,"name":"","position":0,"version":0,"is_default":1,"friend_count":5},{"id":31,"name":"Climbers","position":1,"version":2,"is_default":0,"friend_count":3}]}"#

    func testMetadataIsGetWithPeerIDAndDecodesRemarkGroupStarAndScope() async throws {
        let c = try context(), t = Recorder()
        t.reply = envelope(#"{"viewer_id":2,"peer_id":9,"friend_version":3,"version":1,"remark":"阿青","group_id":31,"starred":1,"notification_effect":"NOT_CONNECTED","progress_scope":0}"#)
        let value = try await metadataService(c, t).read(peerID: 9)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/metadata")
        XCTAssertEqual(queryNames(request), ["peer_id"])
        XCTAssertEqual(value.friendVersion, 3)
        XCTAssertEqual(value.version, 1)
        XCTAssertEqual(value.remark, "阿青")
        XCTAssertEqual(value.groupID, 31)
        XCTAssertEqual(value.starred, 1)
        XCTAssertEqual(value.notificationEffect, "NOT_CONNECTED")
        XCTAssertEqual(value.progressScope, 0)
    }

    func testGroupListIsGetWithoutQueryAndDecodesDefaultAndCounts() async throws {
        let c = try context(), t = Recorder()
        t.reply = envelope(groupsJSON)
        let value = try await metadataService(c, t).groups()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/group/list")
        XCTAssertEqual(queryNames(request), [])
        XCTAssertEqual(value.list.count, 2)
        XCTAssertEqual(value.list[0].isDefault, 1)
        XCTAssertNil(value.list[0].id)
        XCTAssertEqual(value.list[0].friendCount, 5)
        XCTAssertEqual(value.list[1].id, 31)
        XCTAssertEqual(value.list[1].name, "Climbers")
        XCTAssertEqual(value.list[1].position, 1)
        XCTAssertEqual(value.list[1].version, 2)
        XCTAssertEqual(value.list[1].friendCount, 3)
    }

    func testGroupSaveIsPostWithExactBodyAndDecodesGroups() async throws {
        let c = try context(), t = Recorder()
        let command = NativeFriendMetadataCommand(action: .groupSave, targetID: 0, expectedVersion: 0, name: "Climbers", position: 1)
        let proof = try command.fingerprint()
        t.reply = envelope("{\"viewer_id\":2,\"request_id\":\"\(command.requestID.uuidString)\",\"action\":\"group_save\",\"target_id\":0,\"outcome\":\"APPLIED\",\"payload_hash\":\"\(proof)\",\"groups\":\(groupsJSON)}")
        let receipt = try await metadataService(c, t).write(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/group/save")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try bodyKeys(request), ["id", "name", "position", "expected_version", "request_id"])
        XCTAssertEqual(receipt.action, .groupSave)
        XCTAssertEqual(receipt.groups?.list.count, 2)
        XCTAssertNil(receipt.current)
    }

    func testGroupDeleteIsPostWithMoveTargetAndDecodesGroups() async throws {
        let c = try context(), t = Recorder()
        let command = NativeFriendMetadataCommand(action: .groupDelete, targetID: 31, expectedVersion: 2, groupID: nil)
        let proof = try command.fingerprint()
        let remaining = #"{"viewer_id":2,"list":[{"id":null,"name":"","position":0,"version":0,"is_default":1,"friend_count":8}]}"#
        t.reply = envelope("{\"viewer_id\":2,\"request_id\":\"\(command.requestID.uuidString)\",\"action\":\"group_delete\",\"target_id\":31,\"outcome\":\"APPLIED\",\"payload_hash\":\"\(proof)\",\"groups\":\(remaining)}")
        let receipt = try await metadataService(c, t).write(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/group/delete")
        XCTAssertEqual(try bodyKeys(request), ["id", "move_to_group_id", "expected_version", "request_id"])
        XCTAssertEqual(receipt.groups?.list.count, 1)
        XCTAssertEqual(receipt.groups?.list.first?.friendCount, 8)
    }

    func testMetadataReceiptIsGetWithActionTargetRequestIDAndDecodesCurrent() async throws {
        let c = try context(), t = Recorder(), requestID = UUID()
        t.reply = envelope("{\"viewer_id\":2,\"request_id\":\"\(requestID.uuidString)\",\"action\":\"remark\",\"target_id\":9,\"outcome\":\"APPLIED\",\"reason\":null,\"payload_hash\":\"\(fixtureHash)\",\"current\":{\"viewer_id\":2,\"peer_id\":9,\"friend_version\":3,\"version\":2,\"remark\":null,\"group_id\":null,\"starred\":0,\"notification_effect\":\"ORIGINAL_POLICY\"}}")
        let receipt = try await metadataService(c, t).receipt(action: .remark, targetID: 9, requestID: requestID)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/metadata/receipt")
        XCTAssertEqual(queryNames(request), ["action", "target_id", "request_id"])
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.payloadHash, fixtureHash)
        XCTAssertEqual(receipt.current?.version, 2)
        XCTAssertNil(receipt.current?.remark)
        XCTAssertNil(receipt.current?.progressScope)
        XCTAssertEqual(receipt.current?.notificationEffect, "ORIGINAL_POLICY")
    }

    func testMetadataSettleIsCatalogedButNeverSent() async throws {
        let c = try context(), t = Recorder()
        XCTAssertEqual(NativeFriendMetadataApproval.settlePath, "api/friend/metadata/settle")
        let spec = try XCTUnwrap(BackendIdempotentWriteRouteCatalog.idempotencySupport(for: "POST", path: "/api/friend/metadata/settle"))
        XCTAssertEqual(spec.mechanism, .jsonBodyKey("request_id"))
        do {
            _ = try await metadataService(c, t).settle(action: .remark, targetID: 9, requestID: UUID(), payloadHash: fixtureHash)
            XCTFail("settle has no formal writer")
        } catch { XCTAssertEqual(error as? NativeFriendFailure, .notSent) }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testRemovalSettleIsCatalogedWithRequestIDKey() throws {
        XCTAssertEqual(NativeFriendRemovalApproval.settlePath, "api/friend/removal/settle")
        let spec = try XCTUnwrap(BackendIdempotentWriteRouteCatalog.idempotencySupport(for: "POST", path: "/api/friend/removal/settle"))
        XCTAssertEqual(spec.method, "POST")
        XCTAssertEqual(spec.mechanism, .jsonBodyKey("request_id"))
        XCTAssertFalse(spec.isMoneyWrite)
    }

    // MARK: NativeFriendProgressService

    func testProgressIsGetWithPeerAndFriendVersionAndDecodesMeters() async throws {
        let c = try context(), t = Recorder()
        let a = try NativeFriendProgressApproval(endpoint: endpoint(c, [NativeFriendProgressApproval.path]), expiresAt: Date().addingTimeInterval(600))
        let friend = NativeFriendItem(peerID: 9, nickname: "阿青", state: .friend, version: 4, message: "", expiresAtMS: 0)
        let service = try NativeFriendProgressService(context: c, approval: a, friend: friend, currentApproval: { a }, transport: t,
                                                      current: { c }, relationshipCurrent: { true })
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"friend_version\":4,\"visible\":true,\"items\":[{\"id\":\"topic-12\",\"title\":\"West Lake Night Walk\",\"topicID\":12,\"activityID\":0,\"meter\":{\"visible\":true,\"subjectId\":9,\"topicId\":12,\"activityId\":0,\"required\":8,\"done\":3,\"percent\":37,\"completed\":false,\"asOf\":\"2026-11-28T10:00:00Z\",\"revision\":\"\(fixtureHash)\",\"visibility\":{\"aggregate\":\"FRIEND\",\"detail\":\"SELF\"}}}]}")
        let projection = try await service.friendProgressIndex()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/progress")
        XCTAssertEqual(queryNames(request), ["peer_id", "expected_friend_version"])
        guard case .visible(let items) = projection else { return XCTFail("expected a visible projection") }
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.title, "West Lake Night Walk")
        XCTAssertEqual(items.first?.topicID, 12)
        XCTAssertEqual(items.first?.meter.required, 8)
        XCTAssertEqual(items.first?.meter.done, 3)
        XCTAssertEqual(items.first?.meter.percent, 37)
        XCTAssertEqual(items.first?.meter.completed, false)
    }
}

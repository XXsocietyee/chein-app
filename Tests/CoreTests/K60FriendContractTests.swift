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

    // MARK: NativeFriendService pages (slice 4)

    func testListIsGetWithCursorLimitAndDecodesFriendsGroupsAndCursor() async throws {
        let c = try context(), t = Recorder()
        t.reply = envelope(#"{"viewer_id":2,"incoming":[],"outgoing":[],"friends":[{"peer_id":9,"nickname":"Qing","state":1,"version":4,"msg":"","expires_at_ms":0,"friend_remark":"阿青","group_id":31,"starred":1},{"peer_id":12,"nickname":"Lin","state":1,"version":2,"msg":"","expires_at_ms":0}],"has_more":1,"next_cursor":12,"groups":{"viewer_id":2,"list":[{"id":null,"name":"","position":0,"version":0,"is_default":1,"friend_count":1},{"id":31,"name":"Climbers","position":1,"version":2,"is_default":0,"friend_count":1}]}}"#)
        let page = try await friendService(c, t).page(requests: false, cursor: 0)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/list")
        XCTAssertEqual(queryNames(request), ["cursor", "limit"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(page.viewerID, 2)
        XCTAssertEqual(page.friends.count, 2)
        XCTAssertEqual(page.friends[0].peerID, 9)
        XCTAssertEqual(page.friends[0].nickname, "Qing")
        XCTAssertEqual(page.friends[0].friendRemark, "阿青")
        XCTAssertEqual(page.friends[0].displayName, "阿青")
        XCTAssertEqual(page.friends[0].groupID, 31)
        XCTAssertEqual(page.friends[0].starred, 1)
        XCTAssertEqual(page.friends[1].displayName, "Lin")
        XCTAssertNil(page.friends[1].groupID)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextCursor, 12)
        XCTAssertEqual(page.groups?.list.count, 2)
        XCTAssertNil(page.reviews)
    }

    func testRequestsIsGetWithCursorLimitAndDecodesIncomingOutgoingAndReviews() async throws {
        let c = try context(), t = Recorder(), reviewID = UUID().uuidString
        t.reply = envelope("{\"viewer_id\":2,\"incoming\":[{\"peer_id\":9,\"nickname\":\"Qing\",\"state\":3,\"version\":1,\"msg\":\"同队的阿青\",\"expires_at_ms\":1796000000000}],\"outgoing\":[{\"peer_id\":14,\"nickname\":\"Mo\",\"state\":2,\"version\":1,\"msg\":\"hi\",\"expires_at_ms\":1796000000000}],\"friends\":[],\"has_more\":false,\"next_cursor\":null,\"reviews\":[{\"id\":5,\"peer_id\":15,\"request_id\":\"\(reviewID)\",\"state\":\"PENDING_REVIEW\",\"version\":1,\"msg\":\"hello\",\"expires_at_ms\":1796000000000}],\"review_has_more\":0,\"review_next_cursor\":null}")
        let page = try await friendService(c, t).page(requests: true, cursor: 0)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/requests")
        XCTAssertEqual(queryNames(request), ["cursor", "limit"])
        XCTAssertEqual(page.incoming.count, 1)
        XCTAssertEqual(page.incoming.first?.state, .pendingIncoming)
        XCTAssertEqual(page.incoming.first?.message, "同队的阿青")
        XCTAssertEqual(page.incoming.first?.expiresAtMS, 1_796_000_000_000)
        XCTAssertEqual(page.outgoing.first?.state, .pendingOutgoing)
        XCTAssertEqual(page.outgoing.first?.peerID, 14)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
        XCTAssertEqual(page.reviews?.count, 1)
        XCTAssertEqual(page.reviews?.first?.id, 5)
        XCTAssertEqual(page.reviews?.first?.state, .pending)
        XCTAssertEqual(page.reviews?.first?.message, "hello")
        XCTAssertEqual(page.reviewHasMore, false)
    }

    func testRequestsReviewPageAddsReviewCursorOnly() async throws {
        let c = try context(), t = Recorder()
        t.reply = envelope(#"{"viewer_id":2,"incoming":[],"outgoing":[],"friends":[],"has_more":false,"reviews":[],"review_has_more":false}"#)
        let page = try await friendService(c, t).reviewPage(cursor: 7)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/requests")
        XCTAssertEqual(queryNames(request), ["cursor", "limit", "review_cursor"])
        XCTAssertEqual(page.reviews?.count, 0)
    }

    // MARK: NativeFriendDirectoryService (slice 4)

    func testDirectoryDetailIsGetWithPeerIDAndDecodesItemAndConversation() async throws {
        let c = try context(), t = Recorder()
        let a = try NativeFriendDirectoryApproval(endpoint: endpoint(c, NativeFriendDirectoryApproval.paths), expiresAt: Date().addingTimeInterval(600))
        let service = try NativeFriendDirectoryService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
        t.reply = envelope(#"{"viewer_id":2,"item":{"peer_id":9,"nickname":"Qing","state":1,"version":4,"msg":"","expires_at_ms":0,"friend_remark":"阿青","group_id":31,"starred":0},"conversation_id":77}"#)
        let detail = try await service.detail(peerID: 9)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/directory/detail")
        XCTAssertEqual(queryNames(request), ["peer_id"])
        XCTAssertEqual(detail.viewerID, 2)
        XCTAssertEqual(detail.item.peerID, 9)
        XCTAssertEqual(detail.item.nickname, "Qing")
        XCTAssertEqual(detail.item.friendRemark, "阿青")
        XCTAssertEqual(detail.item.groupID, 31)
        XCTAssertEqual(detail.item.starred, 0)
        XCTAssertEqual(detail.conversationID, 77)
    }

    // MARK: NativeFriendRemovalService (slice 4)

    func testRemovalReceiptIsGetWithPeerVersionRequestIDAndDecodesOutcome() async throws {
        let c = try context(), t = Recorder()
        let a = try NativeFriendRemovalApproval(endpoint: endpoint(c, NativeFriendRemovalApproval.readPaths), expiresAt: Date().addingTimeInterval(600))
        let service = try NativeFriendRemovalService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
        let command = NativeFriendRemovalCommand(peerID: 9, expectedVersion: 4)
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"expected_version\":4,\"request_id\":\"\(command.requestID.uuidString)\",\"action\":\"remove\",\"payload_hash\":\"\(command.fingerprint)\",\"outcome\":\"APPLIED\",\"reason\":\"REMOVED\",\"removed_version\":5,\"current_relationship\":{\"viewer_id\":2,\"peer_id\":9,\"state\":0,\"version\":5}}")
        let receipt = try await service.receipt(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/removal/receipt")
        XCTAssertEqual(queryNames(request), ["peer_id", "expected_version", "request_id"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.reason, "REMOVED")
        XCTAssertEqual(receipt.removedVersion, 5)
        XCTAssertEqual(receipt.action, "remove")
        XCTAssertEqual(receipt.currentRelationship?.state, NativeFriendRelation.none)
        XCTAssertEqual(receipt.currentRelationship?.version, 5)
    }
}

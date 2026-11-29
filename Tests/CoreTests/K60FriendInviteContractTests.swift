import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, slice 7 (receipt `docs/release/receipts/k60-contracts-r3.md`): friend writes
/// (`api/friend/request|accept|cancel|remark|remove`), the friend directory page (`api/friend/directory`),
/// the channel invite routes (`api/friend/channel-invite/*`) and the team invite reads (`api/friend/team-invite/*`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
private final class K60FriendInviteRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
}

@MainActor final class K60FriendInviteContractTests: XCTestCase {
    private let revisionHex = String(repeating: "a", count: 64)
    private let ruleHex = String(repeating: "b", count: 64)
    private let proofHex = String(repeating: "c", count: 64)
    private let groupsJSON = #"{"viewer_id":2,"list":[{"id":null,"name":"","position":0,"version":0,"is_default":1,"friend_count":1},{"id":31,"name":"Climbers","position":1,"version":2,"is_default":0,"friend_count":1}]}"#
    private let qingJSON = #"{"peer_id":9,"nickname":"Qing","state":1,"version":4,"msg":"","expires_at_ms":0,"friend_remark":"阿青","group_id":31,"starred":1}"#
    private let linJSON = #"{"peer_id":12,"nickname":"Lin","state":1,"version":2,"msg":"","expires_at_ms":0,"starred":0}"#

    private func context() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: URL(string: "https://friend.test/")!, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-friend-invite", token: "test-token", role: "player"))
    }

    private func endpoint(_ c: RuntimeDependencyContext, _ paths: Set<String>) throws -> OperationEndpointApproval {
        try .init(baseURL: c.baseURL, namespace: c.session.namespace, accountID: c.session.accountID, paths: paths)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ name: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first(where: { $0.name == name })?.value
    }

    private func bodyObject(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func onlyRequest(_ t: K60FriendInviteRecorder) throws -> URLRequest {
        XCTAssertEqual(t.requests.count, 1)
        return try XCTUnwrap(t.requests.first)
    }

    private func directoryJSON(section: String, total: Int, items: String, counts: String) -> String {
        "\"viewer_id\":2,\"section\":\"\(section)\",\"group_id\":null,\"starred_only\":false,\"revision\":\"\(revisionHex)\",\"groups\":\(groupsJSON),\"counts\":\(counts),\"total\":\(total),\"items\":\(items),\"has_more\":false,\"next_cursor\":null"
    }

    // MARK: NativeFriendService writes

    private func friendService(_ c: RuntimeDependencyContext, _ t: K60FriendInviteRecorder) throws -> NativeFriendService {
        let a = try NativeFriendApproval(endpoint: endpoint(c, NativeFriendApproval.readPaths.union(NativeFriendApproval.writePaths)),
                                         expiresAt: Date().addingTimeInterval(600))
        return try NativeFriendService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
    }

    func testFriendRequestIsPostWithMessageAndChannelSourceAndDecodesPendingReview() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let source = try NativeFriendChannelSource(channelID: 41)
        let command = NativeFriendCommand(peerID: 9, action: .request, message: "一起走西湖", source: source)
        let proof = command.originalIntentProof
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"action\":\"request\",\"request_id\":\"\(command.requestID)\",\"outcome\":\"PENDING_REVIEW\",\"payload_hash\":\"\(proof)\",\"relationship\":{\"viewer_id\":2,\"peer_id\":9,\"state\":0,\"version\":3},\"review\":{\"id\":55,\"peer_id\":9,\"request_id\":\"\(command.requestID)\",\"state\":\"PENDING_REVIEW\",\"version\":1,\"msg\":\"一起走西湖\",\"expires_at_ms\":1796000000000}}")
        let receipt = try await friendService(c, t).write(command)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/request")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["peer_id", "request_id", "msg", "source_type", "source_id"])
        XCTAssertEqual(body["msg"] as? String, "一起走西湖")
        XCTAssertEqual((body["source_type"] as? NSNumber)?.intValue, 1)
        XCTAssertEqual((body["source_id"] as? NSNumber)?.int64Value, 41)
        XCTAssertEqual(receipt.action, .request)
        XCTAssertEqual(receipt.outcome, "PENDING_REVIEW")
        XCTAssertEqual(receipt.relationship?.state, NativeFriendRelation.none)
        XCTAssertEqual(receipt.review?.id, 55)
        XCTAssertEqual(receipt.review?.state, .pending)
        XCTAssertEqual(receipt.review?.message, "一起走西湖")
        XCTAssertEqual(receipt.review?.expiresAtMS, 1_796_000_000_000)
    }

    func testFriendAcceptIsPostWithExpectedVersionAndDecodesFriendConversation() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let command = NativeFriendCommand(peerID: 9, action: .accept, expectedVersion: 3)
        let proof = command.originalIntentProof
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"action\":\"accept\",\"request_id\":\"\(command.requestID)\",\"outcome\":\"APPLIED\",\"payload_hash\":\"\(proof)\",\"relationship\":{\"viewer_id\":2,\"peer_id\":9,\"state\":1,\"version\":4,\"conversation_id\":77}}")
        let receipt = try await friendService(c, t).write(command)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/accept")
        XCTAssertNil(request.url?.query)
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["peer_id", "request_id", "msg", "expected_version"])
        XCTAssertEqual(body["msg"] as? String, "")
        XCTAssertEqual((body["expected_version"] as? NSNumber)?.int64Value, 3)
        XCTAssertEqual(receipt.action, .accept)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.relationship?.state, .friend)
        XCTAssertEqual(receipt.relationship?.version, 4)
        XCTAssertEqual(receipt.relationship?.conversationID, 77)
        XCTAssertNil(receipt.review)
    }

    func testFriendCancelIsPostWithReviewIDAndDecodesCancelledReview() async throws {
        let c = try context(), t = K60FriendInviteRecorder(), reviewRequest = UUID().uuidString
        let command = NativeFriendCommand(peerID: 9, action: .cancel, expectedVersion: 2, reviewID: 55)
        let proof = command.originalIntentProof
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"action\":\"cancel\",\"request_id\":\"\(command.requestID)\",\"outcome\":\"CANCELLED\",\"payload_hash\":\"\(proof)\",\"relationship\":{\"viewer_id\":2,\"peer_id\":9,\"state\":0,\"version\":3},\"review\":{\"id\":55,\"peer_id\":9,\"request_id\":\"\(reviewRequest)\",\"state\":\"CANCELLED\",\"version\":2,\"msg\":\"hi\",\"expires_at_ms\":1796000000000}}")
        let receipt = try await friendService(c, t).write(command)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/cancel")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["peer_id", "request_id", "msg", "expected_version", "review_id"])
        XCTAssertEqual((body["review_id"] as? NSNumber)?.int64Value, 55)
        XCTAssertEqual(receipt.action, .cancel)
        XCTAssertEqual(receipt.outcome, "CANCELLED")
        XCTAssertEqual(receipt.review?.id, 55)
        XCTAssertEqual(receipt.review?.state, .cancelled)
        XCTAssertEqual(receipt.relationship?.version, 3)
    }

    // MARK: NativeFriendMetadataService remark

    func testFriendRemarkIsPostWithRemarkStarAndVersionsAndDecodesCurrent() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let a = try NativeFriendMetadataApproval(endpoint: endpoint(c, NativeFriendMetadataApproval.allowedPaths),
                                                 expiresAt: Date().addingTimeInterval(600), allowsStarChanges: true,
                                                 allowsGroupChanges: true, allowsProgressChanges: true)
        let service = try NativeFriendMetadataService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
        let command = NativeFriendMetadataCommand(action: .remark, targetID: 9, expectedVersion: 1, expectedFriendVersion: 3, remark: "阿青", starred: 1)
        let proof = try command.fingerprint()
        t.reply = envelope("{\"viewer_id\":2,\"request_id\":\"\(command.requestID.uuidString)\",\"action\":\"remark\",\"target_id\":9,\"outcome\":\"APPLIED\",\"payload_hash\":\"\(proof)\",\"current\":{\"viewer_id\":2,\"peer_id\":9,\"friend_version\":3,\"version\":2,\"remark\":\"阿青\",\"group_id\":31,\"starred\":1,\"notification_effect\":\"NOT_CONNECTED\",\"progress_scope\":0}}")
        let receipt = try await service.write(command)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/remark")
        XCTAssertNil(request.url?.query)
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["peer_id", "request_id", "expected_version", "expected_friend_version", "remark", "starred"])
        XCTAssertEqual(body["remark"] as? String, "阿青")
        XCTAssertEqual(receipt.action, .remark)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.current?.version, 2)
        XCTAssertEqual(receipt.current?.remark, "阿青")
        XCTAssertEqual(receipt.current?.starred, 1)
        XCTAssertEqual(receipt.current?.groupID, 31)
        XCTAssertNil(receipt.groups)
    }

    // MARK: NativeFriendRemovalService remove

    func testFriendRemoveIsPostWithPeerVersionRequestIDAndDecodesRemovedVersion() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let a = try NativeFriendRemovalApproval(endpoint: endpoint(c, NativeFriendRemovalApproval.readPaths.union([NativeFriendRemovalApproval.removePath])),
                                                expiresAt: Date().addingTimeInterval(600))
        let service = try NativeFriendRemovalService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
        let command = NativeFriendRemovalCommand(peerID: 9, expectedVersion: 4)
        t.reply = envelope("{\"viewer_id\":2,\"peer_id\":9,\"expected_version\":4,\"request_id\":\"\(command.requestID.uuidString)\",\"action\":\"remove\",\"payload_hash\":\"\(command.fingerprint)\",\"outcome\":\"APPLIED\",\"reason\":\"REMOVED\",\"removed_version\":5,\"current_relationship\":{\"viewer_id\":2,\"peer_id\":9,\"state\":0,\"version\":5}}")
        let receipt = try await service.remove(command)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/remove")
        XCTAssertNil(request.url?.query)
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["peer_id", "expected_version", "request_id"])
        XCTAssertEqual((body["expected_version"] as? NSNumber)?.int64Value, 4)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.reason, "REMOVED")
        XCTAssertEqual(receipt.removedVersion, 5)
        XCTAssertEqual(receipt.currentRelationship?.state, NativeFriendRelation.none)
    }

    // MARK: NativeFriendDirectoryService page

    func testFriendDirectoryIsGetWithSectionStarredLimitCursorAndDecodesCountsGroupsRows() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let a = try NativeFriendDirectoryApproval(endpoint: endpoint(c, NativeFriendDirectoryApproval.paths), expiresAt: Date().addingTimeInterval(600))
        let service = try NativeFriendDirectoryService(context: c, approval: a, currentApproval: { a }, transport: t, current: { c })
        t.reply = envelope("{" + directoryJSON(section: "all", total: 2, items: "[\(qingJSON),\(linJSON)]", counts: #"{"all":2,"recent":1,"together":1}"#) + "}")
        let page = try await service.page(filter: NativeFriendDirectoryFilter(section: .all), cursor: "c1")
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/directory")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(queryNames(request), ["section", "starred", "limit", "cursor"])
        XCTAssertEqual(queryValue(request, "section"), "all")
        XCTAssertEqual(queryValue(request, "starred"), "false")
        XCTAssertEqual(queryValue(request, "limit"), "50")
        XCTAssertEqual(queryValue(request, "cursor"), "c1")
        XCTAssertEqual(page.section, .all)
        XCTAssertEqual(page.total, 2)
        XCTAssertEqual(page.counts["recent"], 1)
        XCTAssertEqual(page.counts["together"], 1)
        XCTAssertEqual(page.groups.list.count, 2)
        XCTAssertEqual(page.items.map(\.peerID), [9, 12])
        XCTAssertEqual(page.items[0].displayName, "阿青")
        XCTAssertEqual(page.items[0].starred, 1)
        XCTAssertEqual(page.items[1].displayName, "Lin")
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
    }

    // MARK: NativeFriendChannelInviteService

    private func channelService(_ c: RuntimeDependencyContext, _ t: K60FriendInviteRecorder, mode: NativeFriendChannelInviteMode,
                                writes: Bool = false) throws -> NativeFriendChannelInviteService {
        let paths = writes ? NativeFriendChannelInviteApproval.reads.union(NativeFriendChannelInviteApproval.writes) : NativeFriendChannelInviteApproval.reads
        let a = try NativeFriendChannelInviteApproval(endpoint: endpoint(c, paths), mode: mode, expiresAt: Date().addingTimeInterval(600))
        return try NativeFriendChannelInviteService(context: c, approval: a, transport: t, current: { true }, unauthorized: {})
    }

    private func batchJSON(requestID: String) -> String {
        "{\"viewer_id\":2,\"channel_id\":\"42\",\"request_id\":\"\(requestID)\",\"name\":\"West Lake walkers\",\"guild_kind\":1,\"invited\":2,\"joined\":1,\"pending\":1,\"closed\":0,\"items\":[{\"invite_id\":\"501\",\"peer_id\":\"9\",\"state\":\"JOINED\",\"friend\":\(qingJSON)},{\"invite_id\":\"502\",\"peer_id\":\"12\",\"state\":\"INVITED\",\"friend\":\(linJSON)}]}"
    }

    func testChannelInvitePickerIsGetWithChannelSectionAndDecodesDirectoryAndMembership() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let items = "[" + String(qingJSON.dropLast()) + ",\"already_member\":true}," + String(linJSON.dropLast()) + ",\"already_member\":false}]"
        t.reply = envelope("{" + directoryJSON(section: "recent", total: 2, items: items, counts: #"{"all":2,"recent":2,"together":0}"#) + ",\"channel_id\":\"42\",\"guild_id\":\"12\",\"guild_kind\":1,\"name\":\"West Lake walkers\"}")
        let picker = try await channelService(c, t, mode: .channel(42)).picker(channel: 42, section: .recent, cursor: nil)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/channel-invite/picker")
        XCTAssertEqual(queryNames(request), ["channel_id", "section"])
        XCTAssertEqual(queryValue(request, "channel_id"), "42")
        XCTAssertEqual(picker.channelID, "42")
        XCTAssertEqual(picker.guildID, "12")
        XCTAssertEqual(picker.guildKind, 1)
        XCTAssertEqual(picker.name, "West Lake walkers")
        XCTAssertNil(picker.targetChannel)
        XCTAssertEqual(picker.directory.section, .recent)
        XCTAssertEqual(picker.items.map(\.id), [9, 12])
        XCTAssertEqual(picker.items.map(\.alreadyMember), [true, false])
        XCTAssertEqual(picker.items[0].friend.displayName, "阿青")
    }

    func testChannelInviteBatchIsGetWithChannelAndRequestIDAndDecodesTallies() async throws {
        let c = try context(), t = K60FriendInviteRecorder(), requestID = UUID().uuidString
        t.reply = envelope(batchJSON(requestID: requestID))
        let batch = try await channelService(c, t, mode: .channel(42)).batch(channel: 42, request: requestID)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/channel-invite/batch")
        XCTAssertEqual(queryNames(request), ["channel_id", "request_id"])
        XCTAssertEqual(batch.name, "West Lake walkers")
        XCTAssertEqual(batch.invited, 2)
        XCTAssertEqual(batch.joined, 1)
        XCTAssertEqual(batch.pending, 1)
        XCTAssertEqual(batch.closed, 0)
        XCTAssertEqual(batch.items.map(\.id), ["501", "502"])
        XCTAssertEqual(batch.items.map(\.state), ["JOINED", "INVITED"])
        XCTAssertEqual(batch.items[1].friend.nickname, "Lin")
    }

    func testChannelInviteNoticeIsGetWithInviteIDAndDecodesTheSameBatch() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        t.reply = envelope(batchJSON(requestID: UUID().uuidString))
        let batch = try await channelService(c, t, mode: .invite(501, joinedNotice: true)).notice(invite: 501)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/channel-invite/notice")
        XCTAssertEqual(queryNames(request), ["invite_id"])
        XCTAssertEqual(queryValue(request, "invite_id"), "501")
        XCTAssertEqual(batch.channelID, "42")
        XCTAssertEqual(batch.items.first?.inviteID, "501")
    }

    func testChannelInviteLandingIsGetWithInviteIDAndDecodesSpaceRulesAndJoinState() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        t.reply = envelope("{\"viewer_id\":2,\"invite_id\":\"501\",\"guild_id\":\"12\",\"guild_kind\":1,\"join_state\":\"NOT_MEMBER\",\"space\":{\"name\":\"West Lake walkers\"},\"rules\":[{\"rule_key\":\"respect\",\"rule_hash\":\"\(ruleHex)\",\"title\":\"Be kind\",\"body\":\"No harassment in the space.\",\"required\":true,\"accepted\":false}],\"admission_scope\":\"SPACE\"}")
        let landing = try await channelService(c, t, mode: .invite(501, joinedNotice: false)).landing(invite: 501)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/channel-invite/landing")
        XCTAssertEqual(queryNames(request), ["invite_id"])
        XCTAssertEqual(landing.guildID, "12")
        XCTAssertEqual(landing.joinState, "NOT_MEMBER")
        XCTAssertEqual(landing.space?.name, "West Lake walkers")
        XCTAssertEqual(landing.rules.count, 1)
        XCTAssertEqual(landing.rules.first?.key, "respect")
        XCTAssertEqual(landing.rules.first?.title, "Be kind")
        XCTAssertEqual(landing.rules.first?.required, true)
        XCTAssertEqual(landing.rules.first?.accepted, false)
        XCTAssertFalse(landing.isTargetChannel)
    }

    func testChannelInviteMineIsGetWithBeforeAndDecodesRowsAndNextBefore() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        t.reply = envelope("{\"viewer_id\":2,\"items\":[{\"invite_id\":\"502\",\"channel_id\":\"42\",\"request_id\":\"\(UUID().uuidString)\"},{\"invite_id\":\"501\",\"channel_id\":\"42\",\"request_id\":\"\(UUID().uuidString)\"}],\"next_before\":\"501\"}")
        let mine = try await channelService(c, t, mode: .mine).mine()
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/channel-invite/mine")
        XCTAssertEqual(queryNames(request), ["before"])
        XCTAssertEqual(queryValue(request, "before"), "0")
        XCTAssertEqual(mine.items.map(\.inviteID), ["502", "501"])
        XCTAssertEqual(mine.items.first?.channelID, "42")
        XCTAssertEqual(mine.nextBefore, "501")
    }

    func testChannelInviteReceiptIsGetWithRequestIDOnlyAndDecodesOutcome() async throws {
        let c = try context(), t = K60FriendInviteRecorder(), requestID = UUID().uuidString
        t.reply = envelope("{\"viewer_id\":2,\"request_id\":\"\(requestID)\",\"outcome\":\"APPLIED\",\"action\":\"REVOKE\",\"object_id\":\"501\",\"payload_hash\":\"\(proofHex)\"}")
        let receipt = try await channelService(c, t, mode: .mine).receipt(request: requestID)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/channel-invite/receipt")
        XCTAssertEqual(queryNames(request), ["request_id"])
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.action, "REVOKE")
        XCTAssertEqual(receipt.objectID, "501")
        XCTAssertNil(receipt.errorCode)
    }

    func testChannelInviteCommandIsPostJSONWithSortedPeersAndDecodesApplied() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let peers = [NativeFriendChannelInvitePeer(id: 12, version: 2), NativeFriendChannelInvitePeer(id: 9, version: 4)]
        let command = try NativeFriendChannelInviteCommand(action: "CREATE", objectID: 42, peers: peers)
        t.reply = envelope("{\"viewer_id\":2,\"request_id\":\"\(command.requestID)\",\"outcome\":\"APPLIED\",\"action\":\"CREATE\",\"object_id\":\"42\",\"payload_hash\":\"\(command.proof)\"}")
        let receipt = try await channelService(c, t, mode: .channel(42), writes: true).write(command)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/friend/channel-invite/command")
        XCTAssertNil(request.url?.query)
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["action", "object_id", "request_id", "peers", "message", "accepted"])
        XCTAssertEqual(body["action"] as? String, "CREATE")
        let sentPeers = try XCTUnwrap(body["peers"] as? [[String: Any]])
        XCTAssertEqual(sentPeers.compactMap { ($0["id"] as? NSNumber)?.int64Value }, [9, 12])
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.objectID, "42")
    }

    func testBareInvitePrefixesAreNotRoutes() {
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/friend/channel-invite"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/friend/team-invite"))
        XCTAssertFalse(NativeFriendChannelInviteApproval.reads.contains("api/friend/channel-invite"))
        XCTAssertFalse(NativeFriendTeamInviteApproval.paths.contains("api/friend/team-invite"))
    }

    // MARK: NativeFriendTeamInviteService

    private func teamService(_ c: RuntimeDependencyContext, _ t: K60FriendInviteRecorder, mode: NativeFriendTeamInviteMode) throws -> NativeFriendTeamInviteService {
        let a = try NativeFriendTeamInviteApproval(endpoint: endpoint(c, NativeFriendTeamInviteApproval.paths), mode: mode, expiresAt: Date().addingTimeInterval(600))
        return try NativeFriendTeamInviteService(context: c, approval: a, transport: t, current: { true }, unauthorized: {})
    }

    func testTeamInvitePickerIsGetWithTeamSectionAndDecodesDirectoryAndTeamName() async throws {
        let c = try context(), t = K60FriendInviteRecorder()
        let items = "[" + String(qingJSON.dropLast()) + ",\"already_member\":false}]"
        t.reply = envelope("{" + directoryJSON(section: "together", total: 1, items: items, counts: #"{"all":2,"recent":1,"together":1}"#) + ",\"team_id\":\"77\",\"name\":\"Night owls\"}")
        let picker = try await teamService(c, t, mode: .team(77)).picker(team: 77, section: .together, cursor: nil)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/team-invite/picker")
        XCTAssertEqual(queryNames(request), ["team_id", "section"])
        XCTAssertEqual(queryValue(request, "section"), "together")
        XCTAssertEqual(picker.teamID, "77")
        XCTAssertEqual(picker.name, "Night owls")
        XCTAssertEqual(picker.items.map(\.id), [9])
        XCTAssertEqual(picker.items.first?.alreadyMember, false)
        XCTAssertEqual(picker.directory.total, 1)
    }

    func testTeamInviteLandingIsGetWithOfferIDAndDecodesInviterStateAndJoinMode() async throws {
        let c = try context(), t = K60FriendInviteRecorder(), offer = UUID().uuidString.lowercased()
        t.reply = envelope("{\"viewer_id\":2,\"offer_id\":\"\(offer)\",\"team_id\":\"77\",\"name\":\"Night owls\",\"state\":\"WAITING_CONFIRM\",\"recipient\":true,\"inviter\":\(qingJSON),\"can_act\":true,\"join_mode\":2}")
        let landing = try await teamService(c, t, mode: .offer(offer)).landing(offer: offer)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/team-invite/landing")
        XCTAssertEqual(queryNames(request), ["offer_id"])
        XCTAssertEqual(queryValue(request, "offer_id"), offer)
        XCTAssertEqual(landing.teamID, "77")
        XCTAssertEqual(landing.name, "Night owls")
        XCTAssertEqual(landing.state, "WAITING_CONFIRM")
        XCTAssertTrue(landing.recipient)
        XCTAssertTrue(landing.canAct)
        XCTAssertEqual(landing.joinMode, 2)
        XCTAssertEqual(landing.inviter?.displayName, "阿青")
    }

    func testTeamInviteMineIsGetWithBeforeAndDecodesSentOffers() async throws {
        let c = try context(), t = K60FriendInviteRecorder(), offer = UUID().uuidString.lowercased()
        t.reply = envelope("{\"viewer_id\":2,\"items\":[{\"viewer_id\":2,\"offer_id\":\"\(offer)\",\"team_id\":\"77\",\"name\":\"Night owls\",\"state\":\"PENDING_REVIEW\",\"recipient\":false,\"can_act\":false,\"join_mode\":1}],\"next_before\":\"0\"}")
        let mine = try await teamService(c, t, mode: .mine).mine()
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/friend/team-invite/mine")
        XCTAssertEqual(queryNames(request), ["before"])
        XCTAssertEqual(mine.items.count, 1)
        XCTAssertEqual(mine.items.first?.offerID, offer)
        XCTAssertEqual(mine.items.first?.state, "PENDING_REVIEW")
        XCTAssertEqual(mine.items.first?.recipient, false)
        XCTAssertNil(mine.items.first?.inviter)
        XCTAssertEqual(mine.nextBefore, "0")
    }
}

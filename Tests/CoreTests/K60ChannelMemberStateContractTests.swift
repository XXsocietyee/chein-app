import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B contract pins for the per-channel player flows that sit on `api/channels/{}`:
/// lifecycle op-log (`NativeChannelAuditFlow` `.lifecycle`), own member state
/// (`NativeChannelPersonalStateFlow`: detail `my_state`, `/member-state`, `member-state-requests/{requestId}`)
/// and the mention member list (`NativeChannelMentionTargets`, `/members`).
@MainActor private final class K60ChannelStateWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> (Data, Int) = { _ in (Data(), 200) }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return try answer(request)
    }
}

@MainActor private final class K60ChannelStateChannels: NativeChannelManagementIntegrationContextProviding {
    let captured: NativeChannelManagementIntegrationContext
    init(_ captured: NativeChannelManagementIntegrationContext) { self.captured = captured }
    func currentChannelContext(channelID: NativeChannelManagementID) async throws -> NativeChannelManagementIntegrationContext { captured }
    func contextIsCurrent(_ context: NativeChannelManagementIntegrationContext) -> Bool { context == captured }
}

@MainActor private final class K60ChannelStateStore: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor final class K60ChannelMemberStateContractTests: XCTestCase {
    private let fixedRequestID = UUID(uuidString: "6F1C2B4A-0D3E-4A5B-9C7D-1E2F3A4B5C6D")!

    private func envelope(_ data: [String: Any]) throws -> (Data, Int) {
        (try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data]), 200)
    }

    private func queryValues(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var result: [String: String] = [:]
        for item in parts.queryItems ?? [] { result[item.name] = item.value ?? "" }
        return result
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        let object = try JSONSerialization.jsonObject(with: data)
        return try XCTUnwrap(object as? [String: Any])
    }

    private func runtime() throws -> RuntimeDependencyContext {
        let api = try APIConfiguration(baseURL: URL(string: "https://friend.test/")!)
        return RuntimeDependencyContext(market: .china, baseURL: api.baseURL, role: "player",
            session: try PlayExperienceSession(accountID: 11, epoch: 3, namespace: "k60-channel-state", token: "k60-dummy-token"))
    }

    private func captured(_ context: RuntimeDependencyContext) async throws -> NativeChannelManagementIntegrationContext {
        let api = try APIConfiguration(baseURL: context.baseURL)
        let scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        let approval = try NativeChannelManagementApproval(context: context, viewerRevision: 2, scope: scope,
            operations: [.detail], expiresAt: Date().addingTimeInterval(60))
        let dispatcher = NativeChannelManagementDispatchTransport { _, _ in
            let row: [String: Any] = ["id": "9012", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1,
                "name": "活动频道", "position": 0, "is_default": 0, "status": 0, "version": "5", "perm_version": "8",
                "visibility": 1, "slowmode_sec": 0,
                "my_permissions_list": ["VIEW_CHANNEL", "READ_HISTORY", "VIEW_AUDIT", "MENTION_EVERYONE"]]
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": row]), 200)
        }
        let service = try NativeChannelManagementHTTPService(context: context, viewerRevision: 2, scope: scope,
            configuration: api, transport: dispatcher, current: { context }, viewer: { 2 }, selectedApproval: { approval })
        return try await service.currentChannelContext(channelID: .init("9012"))
    }

    // MARK: op-log

    func testOpLogIsGetWithLimitThenBeforeIDAndDecodesLifecycleRows() async throws {
        let context = try runtime(); let captured = try await captured(context); let wire = K60ChannelStateWire()
        wire.answer = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/api/channels/9012/op-log")
            XCTAssertNil(request.httpBody)
            let query = self.queryValues(request)
            if query["before_id"] == nil {
                XCTAssertEqual(query, ["limit": "50"])
                return try self.envelope(["has_more": true, "next_cursor": "29", "list": [
                    ["id": "30", "channel_id": "9012", "action": "ARCHIVE", "from_status": 0, "to_status": 1,
                     "operator_id": "55", "request_id": "k60-archive-01", "reason": "活动结束", "create_time": "2026-11-29 10:00:00"],
                    ["id": "29", "channel_id": "9012", "action": "CREATE", "from_status": NSNull(), "to_status": 0,
                     "operator_id": NSNull(), "create_time": 1764400000]]])
            }
            XCTAssertEqual(query, ["limit": "50", "before_id": "29"])
            return try self.envelope(["has_more": false, "list": [
                ["id": "12", "channel_id": "9012", "action": "RESTORE", "from_status": 3, "to_status": 1,
                 "operator_id": 56, "create_time": "2026-11-20 08:00:00"]]])
        }
        let flow = try NativeChannelAuditFlow(captured: captured, channels: K60ChannelStateChannels(captured), context: context,
            transport: wire, current: { true }, unauthorized: {}, source: .lifecycle)
        await flow.activate()
        XCTAssertEqual(flow.state, .ready)
        let first = flow.operations
        XCTAssertEqual(first.map(\.id), ["30", "29"])
        XCTAssertEqual(first[0].channelID, "9012"); XCTAssertEqual(first[0].action, "ARCHIVE")
        XCTAssertEqual(first[0].fromStatus, 0); XCTAssertEqual(first[0].toStatus, 1); XCTAssertEqual(first[0].operatorID, "55")
        XCTAssertEqual(first[0].requestID, "k60-archive-01"); XCTAssertEqual(first[0].reason, "活动结束")
        XCTAssertEqual(first[0].createdAt, "2026-11-29 10:00:00")
        XCTAssertNil(first[1].fromStatus); XCTAssertNil(first[1].operatorID); XCTAssertEqual(first[1].createdAt, "1764400000")
        XCTAssertTrue(flow.canLoadMore)
        await flow.more()
        let all = flow.operations
        XCTAssertEqual(all.map(\.id), ["30", "29", "12"]); XCTAssertEqual(all[2].operatorID, "56")
        XCTAssertFalse(flow.hasMore); XCTAssertEqual(wire.requests.count, 2)
    }

    func testOpLogRowFromAnotherChannelIsMalformed() async throws {
        let context = try runtime(); let captured = try await captured(context); let wire = K60ChannelStateWire()
        wire.answer = { _ in
            try self.envelope(["has_more": false, "list": [
                ["id": "30", "channel_id": "9013", "action": "ARCHIVE", "create_time": "2026-11-29 10:00:00"]]])
        }
        let flow = try NativeChannelAuditFlow(captured: captured, channels: K60ChannelStateChannels(captured), context: context,
            transport: wire, current: { true }, unauthorized: {}, source: .lifecycle)
        await flow.activate()
        XCTAssertEqual(flow.state, .unavailable); XCTAssertTrue(flow.operations.isEmpty)
    }

    // MARK: own member state

    private func stateFlow(_ wire: K60ChannelStateWire, _ store: K60ChannelStateStore,
                           _ context: RuntimeDependencyContext, _ captured: NativeChannelManagementIntegrationContext) throws -> NativeChannelPersonalStateFlow {
        let requestID = fixedRequestID
        return try NativeChannelPersonalStateFlow(captured: captured, channels: K60ChannelStateChannels(captured), context: context,
            transport: wire, storage: store, current: { true }, permits: { _, _ in true }, unauthorized: {}, makeRequestID: { requestID })
    }

    private func detailWithState(pinned: Int) -> [String: Any] {
        ["id": "9012", "name": "活动频道",
         "my_state": ["pinned": pinned, "hidden": 0, "muted": 1, "permanent_muted": true, "muted_until": NSNull()]]
    }

    private func appliedReceipt(_ id: String) -> [String: Any] {
        ["request_id": id, "status": "APPLIED", "channel_id": "9012", "member_id": "11",
         "pinned": 1, "hidden": 0, "muted": 1, "permanent_muted": true, "muted_until": NSNull()]
    }

    func testMemberStateReadsDetailThenPostsOneFieldWithRequestIDAndSettlesApplied() async throws {
        let context = try runtime(); let captured = try await captured(context)
        let wire = K60ChannelStateWire(); let store = K60ChannelStateStore()
        let id = fixedRequestID.uuidString.lowercased()
        var posted = false
        wire.answer = { request in
            if request.httpMethod == "GET" {
                XCTAssertEqual(request.url?.path, "/api/channels/9012")
                XCTAssertNil(request.url?.query)
                return try self.envelope(self.detailWithState(pinned: posted ? 1 : 0))
            }
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.path, "/api/channels/9012/member-state")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            let sent = try self.body(request)
            XCTAssertEqual(Set(sent.keys), ["request_id", "pinned"])
            XCTAssertEqual(sent["request_id"] as? String, id); XCTAssertEqual(sent["pinned"] as? Int, 1)
            posted = true
            return try self.envelope(self.appliedReceipt(id))
        }
        let flow = try stateFlow(wire, store, context, captured)
        await flow.activate()
        XCTAssertEqual(flow.state, .ready)
        let before = try XCTUnwrap(flow.currentState)
        XCTAssertFalse(before.pinned); XCTAssertFalse(before.hidden); XCTAssertTrue(before.muted)
        XCTAssertTrue(before.permanentMuted); XCTAssertNil(before.mutedUntil)
        flow.prepare(.pinned, value: true)
        XCTAssertEqual(flow.state, .reviewing)
        await flow.confirm()
        XCTAssertEqual(flow.state, .applied); XCTAssertFalse(flow.hasPending); XCTAssertTrue(store.rows.isEmpty)
        let after = try XCTUnwrap(flow.currentState)
        XCTAssertTrue(after.pinned)
        let methods = wire.requests.map { $0.httpMethod ?? "" }
        XCTAssertEqual(methods, ["GET", "POST", "GET"])
    }

    func testMemberStateReceiptIsBareGetOnRequestPathAfterATimedOutWrite() async throws {
        let context = try runtime(); let captured = try await captured(context)
        let wire = K60ChannelStateWire(); let store = K60ChannelStateStore()
        let id = fixedRequestID.uuidString.lowercased()
        wire.answer = { request in
            if request.httpMethod == "POST" { throw URLError(.timedOut) }
            if request.url?.path == "/api/channels/member-state-requests/" + id {
                XCTAssertNil(request.url?.query); XCTAssertNil(request.httpBody)
                return try self.envelope(self.appliedReceipt(id))
            }
            XCTAssertEqual(request.url?.path, "/api/channels/9012")
            return try self.envelope(self.detailWithState(pinned: 0))
        }
        let flow = try stateFlow(wire, store, context, captured)
        await flow.activate(); flow.prepare(.pinned, value: true); await flow.confirm()
        XCTAssertEqual(flow.state, .unknown); XCTAssertTrue(flow.hasPending); XCTAssertEqual(flow.originalRequestID, id)
        XCTAssertFalse(store.rows.isEmpty)
        await flow.retryOriginal()
        XCTAssertEqual(flow.state, .applied); XCTAssertFalse(flow.hasPending); XCTAssertTrue(store.rows.isEmpty)
        let receiptReads = wire.requests.filter { $0.url?.path == "/api/channels/member-state-requests/" + id }
        XCTAssertEqual(receiptReads.count, 1)
        let posts = wire.requests.filter { $0.httpMethod == "POST" }
        XCTAssertEqual(posts.count, 1)
    }

    // MARK: mention members

    func testMembersIsGetWithLimitThenCursorAndDecodesMemberIDAndNickname() async throws {
        let context = try runtime(); let captured = try await captured(context); let wire = K60ChannelStateWire()
        wire.answer = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/api/channels/9012/members")
            let query = self.queryValues(request)
            if query["cursor"] == nil {
                XCTAssertEqual(query, ["limit": "50"])
                return try self.envelope(["has_more": true, "next_cursor": "c2", "list": [
                    ["member_id": "55", "nickname": "阿青"], ["member_id": 56]]])
            }
            XCTAssertEqual(query, ["limit": "50", "cursor": "c2"])
            return try self.envelope(["has_more": false, "list": [["member_id": "57", "nickname": "小林"]]])
        }
        let binding = try NativeChannelMessageBinding(channelID: XCTUnwrap(NativeChannelMessageID(rawValue: "9012")),
            conversationID: XCTUnwrap(NativeChannelMessageID(rawValue: "880")), mappingRevision: "rev-1")
        let targets = try NativeChannelMentionTargets(binding: binding, captured: captured, channels: K60ChannelStateChannels(captured),
            context: context, transport: wire, current: { true }, permits: { _, _ in true }, unauthorized: {})
        XCTAssertTrue(targets.allowsEveryone)
        await targets.readMembers()
        let first = targets.members
        XCTAssertEqual(first.map(\.id.rawValue), ["55", "56"]); XCTAssertEqual(first.map(\.name), ["阿青", "56"])
        XCTAssertTrue(targets.canReadMore)
        await targets.readMembers(next: true)
        let all = targets.members
        XCTAssertEqual(all.map(\.name), ["阿青", "56", "小林"]); XCTAssertNil(targets.issue)
        XCTAssertFalse(targets.canReadMore)
    }

    func testMembersWithHasMoreButNoCursorIsDropped() async throws {
        let context = try runtime(); let captured = try await captured(context); let wire = K60ChannelStateWire()
        wire.answer = { _ in try self.envelope(["has_more": true, "list": [["member_id": "55", "nickname": "阿青"]]]) }
        let binding = try NativeChannelMessageBinding(channelID: XCTUnwrap(NativeChannelMessageID(rawValue: "9012")),
            conversationID: XCTUnwrap(NativeChannelMessageID(rawValue: "880")), mappingRevision: "rev-1")
        let targets = try NativeChannelMentionTargets(binding: binding, captured: captured, channels: K60ChannelStateChannels(captured),
            context: context, transport: wire, current: { true }, permits: { _, _ in true }, unauthorized: {})
        await targets.readMembers()
        XCTAssertTrue(targets.members.isEmpty); XCTAssertNotNil(targets.issue)
    }
}

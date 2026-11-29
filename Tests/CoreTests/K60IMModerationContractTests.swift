import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 11: club channel moderation
/// (`api/im/moderation/actions`, `timeout`, `kick`, `ban`, `{action}/revoke`) driven through the real
/// `NativeChannelModerationFlow` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Writes go out only after an explicit prepare → confirm; the flow journals the original command first.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
@MainActor private final class K60ModerationWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> Data = { _ in Data() }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (try answer(request), 200)
    }
}

@MainActor private final class K60ModerationChannels: NativeChannelManagementIntegrationContextProviding {
    let captured: NativeChannelManagementIntegrationContext
    init(_ captured: NativeChannelManagementIntegrationContext) { self.captured = captured }
    func currentChannelContext(channelID: NativeChannelManagementID) async throws -> NativeChannelManagementIntegrationContext { captured }
    func contextIsCurrent(_ context: NativeChannelManagementIntegrationContext) -> Bool { context == captured }
}

@MainActor private final class K60ModerationStore: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor final class K60IMModerationContractTests: XCTestCase {
    private func flow(_ wire: K60ModerationWire, _ store: K60ModerationStore) async throws -> NativeChannelModerationFlow {
        let api = try APIConfiguration(baseURL: URL(string: "https://moderation.example.test/")!)
        let context = RuntimeDependencyContext(market: .china, baseURL: api.baseURL, role: "player",
            session: try .init(accountID: 17, epoch: 3, namespace: "k60-moderation", token: "test-token"))
        let scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        let approval = try NativeChannelManagementApproval(context: context, viewerRevision: 2, scope: scope,
            operations: [.detail], expiresAt: Date().addingTimeInterval(60))
        let dispatcher = NativeChannelManagementDispatchTransport { _, _ in
            let row: [String: Any] = ["id": "9012", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1,
                "name": "集合频道", "position": 0, "is_default": 0, "status": 0, "version": "5", "perm_version": "8",
                "visibility": 1, "slowmode_sec": 0,
                "my_permissions_list": ["VIEW_CHANNEL", "READ_HISTORY", "VIEW_AUDIT", "TIMEOUT_MEMBER", "KICK_MEMBER", "BAN_MEMBER"]]
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": row]), 200)
        }
        let service = try NativeChannelManagementHTTPService(context: context, viewerRevision: 2, scope: scope,
            configuration: api, transport: dispatcher, current: { context }, viewer: { 2 }, selectedApproval: { approval })
        let captured = try await service.currentChannelContext(channelID: .init("9012"))
        return try NativeChannelModerationFlow(captured: captured, channels: K60ModerationChannels(captured), context: context,
            transport: wire, storage: store, current: { true }, permits: { _, _ in true }, unauthorized: {})
    }

    private func action(_ id: String, type: String, status: String = "ACTIVE", scope: String = "GUILD") -> [String: Any] {
        ["guild_kind": 1, "guild_id": "42", "action_id": id, "target_member_id": "55", "action_type": type, "status": status,
         "version": "1", "scope_type": scope, "scope_id": scope == "CHANNEL" ? "9012" : "42",
         "reason_text": "连续刷屏", "expires_at": "2026-11-30T09:00:00Z"]
    }

    private func envelope(_ data: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    private func queryValues(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var result: [String: String] = [:]
        for item in parts.queryItems ?? [] { result[item.name] = item.value ?? "" }
        return result
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }

    /// GET actions answers with `list`; a POST echoes its request id with the applied action.
    private func answer(list: [[String: Any]], hasMore: Bool = false, next: String? = nil,
                        applied: @escaping ([String: Any]) -> [String: Any] = { $0 }) -> (URLRequest) throws -> Data {
        { [unowned self] request in
            if request.httpMethod == "GET" {
                var data: [String: Any] = ["guild_kind": 1, "guild_id": "42", "list": list, "has_more": hasMore]
                if let next { data["next_cursor"] = next }
                return try self.envelope(data)
            }
            let sent = try self.body(request)
            return try self.envelope(applied(sent))
        }
    }

    func testActionsIsGetWithGuildKindGuildIDLimitAndDecodesRowsAndCursor() async throws {
        let wire = K60ModerationWire(), store = K60ModerationStore()
        wire.answer = answer(list: [action("802", type: "BAN"), action("801", type: "TIMEOUT", scope: "CHANNEL")], hasMore: true, next: "801")
        let moderation = try await flow(wire, store)
        await moderation.activate()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/moderation/actions")
        XCTAssertEqual(queryValues(request), ["guild_kind": "1", "guild_id": "42", "limit": "50"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(moderation.state, .ready)
        let rows = moderation.actions
        XCTAssertEqual(rows.map(\.id), ["802", "801"])
        XCTAssertEqual(rows[0].type, "BAN")
        XCTAssertEqual(rows[0].target, "55")
        XCTAssertEqual(rows[0].status, "ACTIVE")
        XCTAssertEqual(rows[0].scopeType, "GUILD")
        XCTAssertEqual(rows[1].scopeType, "CHANNEL")
        XCTAssertEqual(rows[1].scopeID, "9012")
        XCTAssertEqual(rows[1].reason, "连续刷屏")
        XCTAssertEqual(rows[1].expiresAt, "2026-11-30T09:00:00Z")
        XCTAssertTrue(moderation.canReadMore)
        wire.answer = answer(list: [action("790", type: "KICK", status: "APPLIED")])
        await moderation.loadMore()
        XCTAssertEqual(wire.requests.count, 2)
        XCTAssertEqual(queryValues(wire.requests[1]), ["guild_kind": "1", "guild_id": "42", "limit": "50", "cursor": "801"])
        XCTAssertEqual(moderation.actions.count, 3)
    }

    func testTimeoutIsPostJSONWithExactBodyAndDecodesAppliedAction() async throws {
        let wire = K60ModerationWire(), store = K60ModerationStore()
        wire.answer = answer(list: [])
        let moderation = try await flow(wire, store)
        await moderation.activate()
        XCTAssertTrue(moderation.prepare(.timeout, target: "55", seconds: 600, reasonCode: "SPAM", reason: "连续刷屏"))
        wire.answer = answer(list: [action("803", type: "TIMEOUT", scope: "CHANNEL")]) { [unowned self] sent in
            var result = self.action("803", type: "TIMEOUT", scope: "CHANNEL")
            result["request_id"] = sent["request_id"]; result["state"] = "APPLIED"
            return result
        }
        await moderation.confirm()
        let request = try XCTUnwrap(wire.requests.first(where: { $0.httpMethod == "POST" }))
        XCTAssertEqual(request.url?.path, "/api/im/moderation/timeout")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["guild_kind", "guild_id", "target_member_id", "scope_type", "scope_id", "duration_sec",
                                        "reason_code", "reason_text", "request_id", "delete_message_sec"])
        XCTAssertEqual(sent["guild_id"] as? String, "42")
        XCTAssertEqual(sent["target_member_id"] as? String, "55")
        XCTAssertEqual(sent["scope_type"] as? String, "CHANNEL")
        XCTAssertEqual(sent["scope_id"] as? String, "9012")
        XCTAssertEqual((sent["duration_sec"] as? NSNumber)?.intValue, 600)
        XCTAssertEqual(sent["reason_code"] as? String, "SPAM")
        XCTAssertEqual((sent["delete_message_sec"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(moderation.state, .applied)
        XCTAssertEqual(moderation.result?.id, "803")
        XCTAssertEqual(moderation.result?.type, "TIMEOUT")
        XCTAssertFalse(moderation.hasPending)
        XCTAssertTrue(store.rows.isEmpty)
    }

    func testKickIsPostJSONWithGuildScopeAndZeroDuration() async throws {
        let wire = K60ModerationWire(), store = K60ModerationStore()
        wire.answer = answer(list: [])
        let moderation = try await flow(wire, store)
        await moderation.activate()
        XCTAssertFalse(moderation.prepare(.kick, target: "55", seconds: 600, reasonCode: "SPAM", reason: "连续刷屏"))
        XCTAssertTrue(moderation.prepare(.kick, target: "55", seconds: 0, reasonCode: "HARASSMENT", reason: "骚扰队员"))
        wire.answer = answer(list: []) { [unowned self] sent in
            var result = self.action("804", type: "KICK", status: "APPLIED")
            result["request_id"] = sent["request_id"]; result["state"] = "APPLIED"
            return result
        }
        await moderation.confirm()
        let request = try XCTUnwrap(wire.requests.first(where: { $0.httpMethod == "POST" }))
        XCTAssertEqual(request.url?.path, "/api/im/moderation/kick")
        let sent = try body(request)
        XCTAssertEqual(sent["scope_type"] as? String, "GUILD")
        XCTAssertEqual(sent["scope_id"] as? String, "42")
        XCTAssertEqual((sent["duration_sec"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(sent["reason_code"] as? String, "HARASSMENT")
        XCTAssertEqual(moderation.result?.type, "KICK")
    }

    func testBanIsPostJSONWithDeleteMessageWindow() async throws {
        let wire = K60ModerationWire(), store = K60ModerationStore()
        wire.answer = answer(list: [])
        let moderation = try await flow(wire, store)
        await moderation.activate()
        XCTAssertTrue(moderation.prepare(.ban, target: "55", seconds: 86400, reasonCode: "FRAUD", reason: "冒充领队收款",
                                         deleteMessageSeconds: 3600))
        wire.answer = answer(list: [action("805", type: "BAN")]) { [unowned self] sent in
            var result = self.action("805", type: "BAN")
            result["request_id"] = sent["request_id"]; result["state"] = "APPLIED"
            return result
        }
        await moderation.confirm()
        let request = try XCTUnwrap(wire.requests.first(where: { $0.httpMethod == "POST" }))
        XCTAssertEqual(request.url?.path, "/api/im/moderation/ban")
        let sent = try body(request)
        XCTAssertEqual(sent["scope_type"] as? String, "GUILD")
        XCTAssertEqual((sent["duration_sec"] as? NSNumber)?.intValue, 86400)
        XCTAssertEqual((sent["delete_message_sec"] as? NSNumber)?.intValue, 3600)
        XCTAssertEqual(moderation.result?.id, "805")
        XCTAssertEqual(moderation.state, .applied)
    }

    func testRevokeIsPostJSONToTheActionWithRequestVersionReason() async throws {
        let wire = K60ModerationWire(), store = K60ModerationStore()
        wire.answer = answer(list: [action("802", type: "BAN")])
        let moderation = try await flow(wire, store)
        await moderation.activate()
        let target = try XCTUnwrap(moderation.actions.first)
        XCTAssertFalse(moderation.prepare(.revoke, target: "55", seconds: 0, reasonCode: "OTHER", reason: "误封"))
        XCTAssertTrue(moderation.prepareRevoke(target, reason: "误封，已核实"))
        wire.answer = answer(list: [action("802", type: "BAN", status: "REVOKED")]) { [unowned self] sent in
            var result = self.action("806", type: "BAN", status: "APPLIED")
            result["request_id"] = sent["request_id"]; result["state"] = "APPLIED"; result["revoked_action_id"] = "802"
            return result
        }
        await moderation.confirm()
        let request = try XCTUnwrap(wire.requests.first(where: { $0.httpMethod == "POST" }))
        XCTAssertEqual(request.url?.path, "/api/im/moderation/802/revoke")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "version", "reason"])
        XCTAssertEqual(sent["version"] as? String, "1")
        XCTAssertEqual(sent["reason"] as? String, "误封，已核实")
        XCTAssertEqual(moderation.state, .applied)
        XCTAssertEqual(moderation.actions.first?.status, "REVOKED")
    }
}

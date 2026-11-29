import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 12: club channel roles
/// (`api/im/roles`, `api/im/roles/{id}`, `api/im/roles/{id}/members`, `api/im/members/{id}/roles`)
/// driven through the real `NativeChannelRoleFlow` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Writes go out only after prepare → confirm; the flow journals the original command first.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
@MainActor private final class K60RoleWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> Data = { _ in Data() }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (try answer(request), 200)
    }
}

@MainActor private final class K60RoleChannels: NativeChannelManagementIntegrationContextProviding {
    let captured: NativeChannelManagementIntegrationContext
    init(_ captured: NativeChannelManagementIntegrationContext) { self.captured = captured }
    func currentChannelContext(channelID: NativeChannelManagementID) async throws -> NativeChannelManagementIntegrationContext { captured }
    func contextIsCurrent(_ context: NativeChannelManagementIntegrationContext) -> Bool { context == captured }
}

@MainActor private final class K60RoleStore: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor final class K60IMRoleContractTests: XCTestCase {
    private func flow(_ wire: K60RoleWire, _ store: K60RoleStore) async throws -> NativeChannelRoleFlow {
        let api = try APIConfiguration(baseURL: URL(string: "https://roles.example.test/")!)
        let context = RuntimeDependencyContext(market: .china, baseURL: api.baseURL, role: "player",
            session: try .init(accountID: 17, epoch: 3, namespace: "k60-roles", token: "test-token"))
        let scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        let approval = try NativeChannelManagementApproval(context: context, viewerRevision: 2, scope: scope,
            operations: [.detail], expiresAt: Date().addingTimeInterval(60))
        let dispatcher = NativeChannelManagementDispatchTransport { _, _ in
            let row: [String: Any] = ["id": "9012", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1,
                "name": "集合频道", "position": 0, "is_default": 0, "status": 0, "version": "5", "perm_version": "8",
                "visibility": 1, "slowmode_sec": 0,
                "my_permissions_list": ["VIEW_CHANNEL", "READ_HISTORY", "MANAGE_ROLE"]]
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": row]), 200)
        }
        let service = try NativeChannelManagementHTTPService(context: context, viewerRevision: 2, scope: scope,
            configuration: api, transport: dispatcher, current: { context }, viewer: { 2 }, selectedApproval: { approval })
        let captured = try await service.currentChannelContext(channelID: .init("9012"))
        return try NativeChannelRoleFlow(captured: captured, channels: K60RoleChannels(captured), context: context,
            transport: wire, storage: store, current: { true }, permits: { _, _ in true }, unauthorized: {})
    }

    private func role(_ id: String, _ title: String, position: Int, version: String = "3", everyone: Int = 0, system: Int = 0) -> [String: Any] {
        ["id": id, "guild_kind": 1, "guild_id": "42", "version": version, "name": title, "permissions": "0x400",
         "position": position, "status": 1, "is_system": system, "managed": 0, "is_everyone": everyone,
         "hoist": 1, "mentionable": 1, "color": 0xE5484D, "display_level": "队长"]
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

    private func roleList() -> [[String: Any]] {
        [role("1", "@everyone", position: 0, version: "0", everyone: 1, system: 1),
         role("77", "领队", position: 5),
         role("78", "摄影", position: 4, version: "0")]
    }

    /// GET roles answers with the list; a write answers with `applied(body)`.
    private func answer(applied: @escaping ([String: Any]) -> [String: Any]) -> (URLRequest) throws -> Data {
        { [unowned self] request in
            if request.httpMethod == "GET" {
                return try self.envelope(["list": self.roleList(), "has_more": false, "my_highest_position": 10])
            }
            let sent = try self.body(request)
            var result = applied(sent)
            result["request_id"] = sent["request_id"]
            result["state"] = "APPLIED"
            result["audit_id"] = "9901"
            return try self.envelope(result)
        }
    }

    private func writes(_ wire: K60RoleWire) -> [URLRequest] {
        wire.requests.filter { $0.httpMethod != "GET" }
    }

    func testRolesIsGetWithGuildAndIncludeDisabledAndDecodesEveryMPField() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { $0 }
        let roles = try await flow(wire, store)
        await roles.activate()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/roles")
        XCTAssertEqual(queryValues(request), ["guild_kind": "1", "guild_id": "42", "include_disabled": "true"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(roles.state, .ready)
        let rows = roles.roles
        XCTAssertEqual(rows.map(\.id), ["1", "77", "78"])
        XCTAssertTrue(rows[0].everyone)
        XCTAssertTrue(rows[0].system)
        XCTAssertEqual(rows[0].version, "0")
        XCTAssertEqual(rows[1].name, "领队")
        XCTAssertEqual(rows[1].permissions, "0x400")
        XCTAssertEqual(rows[1].version, "3")
        XCTAssertEqual(rows[1].position, 5)
        XCTAssertEqual(rows[1].status, 1)
        XCTAssertEqual(rows[1].color, 0xE5484D)
        XCTAssertEqual(rows[1].displayLevel, "队长")
        XCTAssertTrue(rows[1].hoist)
        XCTAssertTrue(rows[1].mentionable)
        XCTAssertFalse(rows[1].managed)
    }

    func testCreateIsPostJSONWithExactBodyAndSettlesTheCreatedRole() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { [unowned self] _ in self.role("79", "补给", position: 1, version: "0") }
        let roles = try await flow(wire, store)
        await roles.activate()
        var options = NativeChannelRoleFlow.Options()
        options.color = 0x30A46C
        options.displayLevel = "后勤"
        options.hoist = true
        XCTAssertTrue(roles.prepare(.create, target: "", name: "补给", permissions: "0x400", ids: [], reason: "活动后勤", options: options))
        await roles.confirm()
        let request = try XCTUnwrap(writes(wire).first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/roles")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "guild_kind", "guild_id", "name", "permissions", "hoist", "mentionable", "reason", "color", "display_level"])
        XCTAssertEqual((sent["guild_kind"] as? NSNumber)?.intValue, 1)
        XCTAssertEqual(sent["guild_id"] as? String, "42")
        XCTAssertEqual(sent["name"] as? String, "补给")
        XCTAssertEqual(sent["permissions"] as? String, "0x400")
        XCTAssertEqual((sent["hoist"] as? NSNumber)?.intValue, 1)
        XCTAssertEqual((sent["mentionable"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual((sent["color"] as? NSNumber)?.intValue, 0x30A46C)
        XCTAssertEqual(sent["display_level"] as? String, "后勤")
        XCTAssertEqual(sent["reason"] as? String, "活动后勤")
        XCTAssertEqual(roles.state, .applied)
        XCTAssertFalse(roles.hasPending)
        XCTAssertTrue(roles.result.contains("角色 79"))
        XCTAssertTrue(store.rows.isEmpty)
    }

    func testEditIsPatchToRoleIDWithVersionAndNoDisplayLevel() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { [unowned self] _ in self.role("77", "领队长", position: 6, version: "4") }
        let roles = try await flow(wire, store)
        await roles.activate()
        var options = NativeChannelRoleFlow.Options()
        options.position = 6
        options.mentionable = true
        XCTAssertTrue(roles.prepare(.edit, target: "77", name: "领队长", permissions: "0x401", ids: [], reason: "改名", options: options))
        await roles.confirm()
        let request = try XCTUnwrap(writes(wire).first)
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.url?.path, "/api/im/roles/77")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "version", "permissions", "reason", "name", "position", "status", "color", "hoist", "mentionable"])
        XCTAssertEqual(sent["version"] as? String, "3")
        XCTAssertEqual(sent["permissions"] as? String, "0x401")
        XCTAssertEqual((sent["position"] as? NSNumber)?.intValue, 6)
        XCTAssertEqual((sent["status"] as? NSNumber)?.intValue, 1)
        XCTAssertTrue(sent["color"] is NSNull)
        XCTAssertEqual((sent["mentionable"] as? NSNumber)?.intValue, 1)
        XCTAssertNil(sent["display_level"])
        XCTAssertEqual(roles.state, .applied)
        XCTAssertTrue(roles.result.contains("版本 4"))
    }

    func testEveryoneEditSendsOnlyVersionPermissionsReason() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { [unowned self] _ in self.role("1", "@everyone", position: 0, version: "1", everyone: 1, system: 1) }
        let roles = try await flow(wire, store)
        await roles.activate()
        XCTAssertTrue(roles.prepare(.edit, target: "1", name: "", permissions: "0x1", ids: [], reason: "收紧默认权限"))
        await roles.confirm()
        let request = try XCTUnwrap(writes(wire).first)
        XCTAssertEqual(request.url?.path, "/api/im/roles/1")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "version", "permissions", "reason"])
        XCTAssertEqual(sent["version"] as? String, "0")
    }

    func testDeleteIsDeleteToRoleIDWithVersionReasonAndDecodesRevokedGrants() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { _ in ["id": "78", "deleted": true, "revoked_grants": 2] }
        let roles = try await flow(wire, store)
        await roles.activate()
        XCTAssertTrue(roles.prepare(.delete, target: "78", name: "", permissions: "", ids: [], reason: "活动结束"))
        await roles.confirm()
        let request = try XCTUnwrap(writes(wire).first)
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.path, "/api/im/roles/78")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "version", "reason"])
        XCTAssertEqual(sent["version"] as? String, "0")
        XCTAssertEqual(sent["reason"] as? String, "活动结束")
        XCTAssertEqual(roles.state, .applied)
        XCTAssertTrue(roles.result.contains("撤销增量数 2"))
    }

    func testMemberRolesIsPutWithCompleteRoleSetAndChannelScope() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { sent in ["member_id": "55", "role_ids": sent["role_ids"] ?? [String](), "granted": ["78"], "revoked": [String]()] }
        let roles = try await flow(wire, store)
        await roles.activate()
        XCTAssertTrue(roles.prepare(.memberRoles, target: "55", name: "", permissions: "", ids: ["77", "78"], reason: "本场领队"))
        await roles.confirm()
        let request = try XCTUnwrap(writes(wire).first)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path, "/api/im/members/55/roles")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "guild_kind", "guild_id", "role_ids", "scope_type", "scope_id", "expires_at", "grant_reason"])
        XCTAssertEqual(sent["role_ids"] as? [String], ["77", "78"])
        XCTAssertEqual(sent["scope_type"] as? String, "CHANNEL")
        XCTAssertEqual(sent["scope_id"] as? String, "9012")
        XCTAssertTrue(sent["expires_at"] is NSNull)
        XCTAssertEqual(sent["grant_reason"] as? String, "本场领队")
        XCTAssertEqual(roles.state, .applied)
        XCTAssertTrue(roles.result.contains("成员 55"))
    }

    func testMemberRolesRefusesSystemOrEveryoneRoleBeforeTransport() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { $0 }
        let roles = try await flow(wire, store)
        await roles.activate()
        XCTAssertFalse(roles.prepare(.memberRoles, target: "55", name: "", permissions: "", ids: ["1"], reason: "x"))
        XCTAssertTrue(writes(wire).isEmpty)
    }

    func testRoleMembersIsPutWithMemberIDsAndGuildScope() async throws {
        let wire = K60RoleWire(), store = K60RoleStore()
        wire.answer = answer { _ in ["role_id": "77", "added": ["55", "56"], "removed": ["50"]] }
        let roles = try await flow(wire, store)
        await roles.activate()
        var options = NativeChannelRoleFlow.Options()
        options.guildScope = true
        XCTAssertTrue(roles.prepare(.roleMembers, target: "77", name: "", permissions: "", ids: ["55", "56"], reason: "换届", options: options))
        await roles.confirm()
        let request = try XCTUnwrap(writes(wire).first)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path, "/api/im/roles/77/members")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "member_ids", "scope_type", "scope_id", "expires_at", "grant_reason"])
        XCTAssertEqual(sent["member_ids"] as? [String], ["55", "56"])
        XCTAssertEqual(sent["scope_type"] as? String, "GUILD")
        XCTAssertEqual(sent["scope_id"] as? String, "42")
        XCTAssertEqual(roles.state, .applied)
        XCTAssertTrue(roles.result.contains("移除成员：50"))
    }
}

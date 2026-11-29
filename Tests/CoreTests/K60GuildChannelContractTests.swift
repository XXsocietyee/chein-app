import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 13: guild channel directory and manager inventory
/// (`api/guilds/{kind}/{id}/channels`, `api/guilds/{kind}/{id}/channels/manage`) driven through the real
/// `NativeChannelManagementHTTPService` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Read-only routes. No secrets: hosts are `*.example.test`, tokens are dummy strings.
@MainActor private final class K60GuildChannelWire: NativeChannelManagementDispatching {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest, fence: NativeChannelManagementDispatchFence) async throws -> (Data, Int) {
        guard fence.isCurrent else { throw NativeChannelManagementError.changedIdentity }
        requests.append(request)
        return (reply, 200)
    }
}

@MainActor final class K60GuildChannelContractTests: XCTestCase {
    private func service(_ wire: K60GuildChannelWire,
                         operations: Set<NativeChannelManagementAccess> = [.directory, .managementInventory]) throws -> NativeChannelManagementHTTPService {
        let api = try APIConfiguration(baseURL: URL(string: "https://guilds.example.test/")!)
        let context = RuntimeDependencyContext(market: .china, baseURL: api.baseURL, role: "player",
            session: try .init(accountID: 17, epoch: 3, namespace: "k60-guilds", token: "test-token"))
        let scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        let approval = try NativeChannelManagementApproval(context: context, viewerRevision: 2, scope: scope,
            operations: operations, expiresAt: Date().addingTimeInterval(60))
        return try NativeChannelManagementHTTPService(context: context, viewerRevision: 2, scope: scope,
            configuration: api, transport: wire, current: { context }, viewer: { 2 }, selectedApproval: { approval })
    }

    private func envelope(_ data: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    private func queryValues(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var result: [String: String] = [:]
        for item in parts.queryItems ?? [] { result[item.name] = item.value ?? "" }
        return result
    }

    private func channel(_ id: String, _ title: String, parent: String = "0", kind: Int = 1, position: Int = 0,
                         isDefault: Int = 0, members: Int = 12) -> [String: Any] {
        ["id": id, "guild_kind": 1, "guild_id": "42", "parent_id": parent, "kind": kind, "name": title,
         "topic": "周末城市漫游集合", "position": position, "is_default": isDefault, "status": 0,
         "version": "5", "perm_version": "8", "visibility": 1, "slowmode_sec": 30,
         "member_count": members, "member_count_capped": 0,
         "my_permissions_list": ["VIEW_CHANNEL", "SEND_MESSAGE", "READ_HISTORY"]]
    }

    func testDirectoryIsGetWithHiddenAndUnreadFlagsAndDecodesGroups() async throws {
        let wire = K60GuildChannelWire()
        let directory: [String: Any] = [
            "guild_kind": 1, "guild_id": "42",
            "groups": [["category": ["id": "9000", "name": "活动", "kind": 0],
                        "channels": [channel("9012", "集合频道", parent: "9000", isDefault: 1),
                                     channel("9013", "路线讨论", parent: "9000", position: 1, members: 8)]]],
            "ungrouped": [channel("9020", "公告", kind: 2, position: 2, members: 30)]]
        wire.reply = try envelope(directory)
        let result = try await service(wire).directory()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/guilds/1/42/channels")
        XCTAssertEqual(queryValues(request), ["include_hidden": "0", "with_unread": "1"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(result.scope.guildKind, 1)
        XCTAssertEqual(result.scope.guildID.rawValue, "42")
        XCTAssertEqual(result.groups.count, 1)
        XCTAssertEqual(result.groups[0].category.id.rawValue, "9000")
        XCTAssertEqual(result.groups[0].category.name, "活动")
        XCTAssertEqual(result.groups[0].channels.map(\.id.rawValue), ["9012", "9013"])
        XCTAssertEqual(result.ungrouped.map(\.id.rawValue), ["9020"])
        let first = result.channels[0]
        XCTAssertEqual(first.name, "集合频道")
        XCTAssertEqual(first.parentID, "9000")
        XCTAssertEqual(first.topic, "周末城市漫游集合")
        XCTAssertTrue(first.isDefault)
        XCTAssertEqual(first.version.value, 5)
        XCTAssertEqual(first.permissionVersion?.value, 8)
        XCTAssertEqual(first.visibility, 1)
        XCTAssertEqual(first.slowmodeSeconds, 30)
        XCTAssertEqual(first.memberCount, 12)
        XCTAssertFalse(first.memberCountCapped)
        XCTAssertTrue(first.permissionNames.contains("SEND_MESSAGE"))
        XCTAssertEqual(result.ungrouped[0].kind, 2)
    }

    func testDirectoryIncludingHiddenSendsIncludeHiddenOne() async throws {
        let wire = K60GuildChannelWire()
        let directory: [String: Any] = ["guild_kind": 1, "guild_id": "42", "groups": [] as [Any],
                                        "ungrouped": [channel("9012", "集合频道")]]
        wire.reply = try envelope(directory)
        let result = try await service(wire).directoryIncludingOwnHidden()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/guilds/1/42/channels")
        XCTAssertEqual(queryValues(request), ["include_hidden": "1", "with_unread": "1"])
        XCTAssertEqual(result.channels.count, 1)
    }

    func testManageInventoryIsGetWithoutQueryAndDecodesRecoverableRows() async throws {
        let wire = K60GuildChannelWire()
        let live: [String: Any] = ["id": "9012", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1,
            "name": "集合频道", "position": 0, "is_default": 1, "status": 0, "version": "5"]
        let deleted: [String: Any] = ["id": "9014", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1,
            "name": "旧路线", "position": 3, "is_default": 0, "status": 3, "version": "7",
            "recoverable": true, "purge_at": "2026-12-27T00:00:00Z"]
        wire.reply = try envelope([live, deleted])
        let result = try await service(wire).inventory()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/guilds/1/42/channels/manage")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(result.scope.guildID.rawValue, "42")
        XCTAssertEqual(result.channels.map(\.id.rawValue), ["9012", "9014"])
        XCTAssertEqual(result.channels[1].status, 3)
        XCTAssertTrue(result.channels[1].recoverable)
        XCTAssertEqual(result.channels[1].purgeAt, "2026-12-27T00:00:00Z")
        XCTAssertEqual(result.channels[1].version.value, 7)
        XCTAssertNil(result.channels[1].topic)
        XCTAssertTrue(result.channels[1].permissionNames.isEmpty)
    }

    func testDirectoryLeaseDoesNotOpenManagerInventory() async throws {
        let wire = K60GuildChannelWire()
        wire.reply = try envelope([] as [Any])
        let viewOnly = try service(wire, operations: [.directory])
        do {
            _ = try await viewOnly.inventory()
            XCTFail("A directory lease is not manager inventory access")
        } catch {}
        XCTAssertTrue(wire.requests.isEmpty)
    }
}

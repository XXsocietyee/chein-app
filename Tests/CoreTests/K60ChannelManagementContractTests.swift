import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B contract pins for channel management (`NativeChannelManagementHTTPService`).
/// Paths: `api/channels/{}` GET/PATCH/DELETE, `/archive`, `/restore`, `/permissions`,
/// `/effective/{}`, `/permissions/{}/{}`, and the two channel-platform request receipts.
@MainActor final class K60ChannelManagementContractTests: XCTestCase {
    func testDetailIsBareGetOnChannelPathAndDecodesManagementFields() async throws {
        let harness = try K60ChannelMgmtHarness()
        harness.transport.handler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/api/channels/9012")
            XCTAssertNil(request.url?.query)
            XCTAssertNil(request.httpBody)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-dummy-token")
            return try k60ChannelMgmtEnvelope(k60ChannelMgmtRow())
        }
        let row = try await harness.service().detail(.init("9012"))
        XCTAssertEqual(row.id.rawValue, "9012"); XCTAssertEqual(row.scope.guildKind, 1); XCTAssertEqual(row.scope.guildID.rawValue, "42")
        XCTAssertEqual(row.parentID, "0"); XCTAssertEqual(row.kind, 1); XCTAssertEqual(row.name, "活动频道")
        XCTAssertEqual(row.topic, "周末活动集合"); XCTAssertEqual(row.position, 2); XCTAssertFalse(row.isDefault)
        XCTAssertEqual(row.status, 0); XCTAssertEqual(row.version.value, 5); XCTAssertEqual(row.permissionVersion?.value, 8)
        XCTAssertEqual(row.visibility, 1); XCTAssertEqual(row.slowmodeSeconds, 30); XCTAssertNil(row.archiveReason)
        XCTAssertEqual(row.memberCount, 12); XCTAssertFalse(row.memberCountCapped)
        XCTAssertEqual(row.permissionNames, ["VIEW_CHANNEL", "READ_HISTORY", "MANAGE_CHANNEL", "MANAGE_ROLE"])
        XCTAssertTrue(row.canManage); XCTAssertTrue(row.canManagePermissions); XCTAssertTrue(row.canDelete)
        XCTAssertEqual(harness.transport.requests.count, 1)
    }

    func testEditIsPatchOnChannelPathWithOnlyChangedKeysAndAuditReason() async throws {
        let harness = try K60ChannelMgmtHarness()
        let channel = try k60ChannelMgmtChannel()
        var draft = NativeChannelManagementDraft(channel: channel); draft.name = "周末频道"; draft.slowmodeSeconds = 60
        let intent = try NativeChannelManagementIntent.edit(channel: channel, draft: draft, reason: "改名", requestID: "k60-edit-0001")
        XCTAssertEqual(intent.method, "PATCH"); XCTAssertEqual(intent.path, "api/channels/9012")
        harness.transport.handler = { request in
            if request.httpMethod == "GET" { return try k60ChannelMgmtEnvelope(k60ChannelMgmtRow()) }
            XCTAssertEqual(request.httpMethod, "PATCH")
            XCTAssertEqual(request.url?.path, "/api/channels/9012")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Audit-Log-Reason"), "改名")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            let body = try k60ChannelMgmtBody(request)
            XCTAssertEqual(Set(body.keys), ["name", "slowmode_sec", "expected_version", "reason", "request_id"])
            XCTAssertEqual(body["name"] as? String, "周末频道"); XCTAssertEqual(body["slowmode_sec"] as? Int, 60)
            XCTAssertEqual(body["expected_version"] as? String, "5"); XCTAssertEqual(body["request_id"] as? String, "k60-edit-0001")
            return try k60ChannelMgmtEnvelope(k60ChannelMgmtApplied("k60-edit-0001", version: "6", status: 0, name: "周末频道"))
        }
        let result = try await harness.service().execute(intent)
        XCTAssertEqual(result.requestID, "k60-edit-0001"); XCTAssertEqual(result.state, "APPLIED")
        XCTAssertEqual(result.id?.rawValue, "9012"); XCTAssertEqual(result.version?.value, 6)
        XCTAssertEqual(result.status, 0); XCTAssertEqual(result.name, "周末频道"); XCTAssertEqual(result.replayed, false)
        let methods = harness.transport.requests.map { $0.httpMethod ?? "" }
        XCTAssertEqual(methods, ["GET", "PATCH"])
    }

    func testDeleteIsDeleteOnChannelPathWithVersionAndDecodesPurgeAt() async throws {
        let harness = try K60ChannelMgmtHarness()
        let intent = try NativeChannelManagementIntent.lifecycle(.delete, channel: k60ChannelMgmtChannel(), reason: "活动结束", requestID: "k60-delete-001")
        XCTAssertEqual(intent.method, "DELETE"); XCTAssertEqual(intent.path, "api/channels/9012")
        harness.transport.handler = { request in
            if request.httpMethod == "GET" { return try k60ChannelMgmtEnvelope(k60ChannelMgmtRow()) }
            XCTAssertEqual(request.httpMethod, "DELETE")
            XCTAssertEqual(request.url?.path, "/api/channels/9012")
            let body = try k60ChannelMgmtBody(request)
            XCTAssertEqual(Set(body.keys), ["expected_version", "reason", "request_id"])
            XCTAssertEqual(body["reason"] as? String, "活动结束")
            var row = k60ChannelMgmtApplied("k60-delete-001", version: "6", status: 3, name: "活动频道")
            row["purge_at"] = "2026-12-29T00:00:00Z"
            return try k60ChannelMgmtEnvelope(row)
        }
        let result = try await harness.service().execute(intent)
        XCTAssertEqual(result.status, 3); XCTAssertEqual(result.purgeAt, "2026-12-29T00:00:00Z")
        XCTAssertEqual(result.version?.value, 6)
    }

    func testArchiveIsPostOnArchivePathWithArchivedFlag() async throws {
        let harness = try K60ChannelMgmtHarness()
        let intent = try NativeChannelManagementIntent.lifecycle(.archive, channel: k60ChannelMgmtChannel(), reason: "归档", requestID: "k60-archive-01")
        XCTAssertEqual(intent.method, "POST"); XCTAssertEqual(intent.path, "api/channels/9012/archive")
        harness.transport.handler = { request in
            if request.httpMethod == "GET" { return try k60ChannelMgmtEnvelope(k60ChannelMgmtRow()) }
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.path, "/api/channels/9012/archive")
            let body = try k60ChannelMgmtBody(request)
            XCTAssertEqual(Set(body.keys), ["archived", "expected_version", "reason", "request_id"])
            XCTAssertEqual(body["archived"] as? Int, 1); XCTAssertEqual(body["expected_version"] as? String, "5")
            return try k60ChannelMgmtEnvelope(k60ChannelMgmtApplied("k60-archive-01", version: "6", status: 1, name: "活动频道"))
        }
        let result = try await harness.service().execute(intent)
        XCTAssertEqual(result.status, 1); XCTAssertEqual(result.version?.value, 6)
        let unarchiveBlocked = try k60ChannelMgmtChannel(status: 1, archiveReason: "club_closed")
        XCTAssertThrowsError(try NativeChannelManagementIntent.lifecycle(.unarchive, channel: unarchiveBlocked, reason: "打开"))
    }

    func testRestoreIsPostOnRestorePathAfterManagerInventoryRead() async throws {
        let harness = try K60ChannelMgmtHarness()
        let inventoryRow: [String: Any] = ["id": "9012", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1,
            "name": "待恢复频道", "position": 0, "is_default": 0, "status": 3, "version": "5", "recoverable": true,
            "purge_at": "2026-12-29T00:00:00Z"]
        harness.transport.handler = { request in
            if request.url?.path == "/api/guilds/1/42/channels/manage" {
                XCTAssertEqual(request.httpMethod, "GET"); return try k60ChannelMgmtEnvelope([inventoryRow])
            }
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.path, "/api/channels/9012/restore")
            let body = try k60ChannelMgmtBody(request)
            XCTAssertEqual(Set(body.keys), ["expected_version", "reason", "request_id"])
            XCTAssertEqual(body["request_id"] as? String, "k60-restore-01")
            return try k60ChannelMgmtEnvelope(k60ChannelMgmtApplied("k60-restore-01", version: "6", status: 1, name: "待恢复频道"))
        }
        let service = try harness.service()
        let evidence = try await service.inventory()
        let restorable = try evidence.restorableChannel(.init("9012"))
        XCTAssertTrue(restorable.recoverable); XCTAssertEqual(restorable.purgeAt, "2026-12-29T00:00:00Z")
        let intent = try NativeChannelManagementIntent.restore(channelID: .init("9012"), inventory: evidence, reason: "恢复", requestID: "k60-restore-01")
        XCTAssertEqual(intent.path, "api/channels/9012/restore")
        let result = try await service.execute(intent)
        XCTAssertEqual(result.status, 1); XCTAssertEqual(result.name, "待恢复频道")
        let posts = harness.transport.requests.filter { $0.httpMethod == "POST" }
        XCTAssertEqual(posts.count, 1)
    }

    func testPermissionsIsBareGetAndDecodesOverwrites() async throws {
        let harness = try K60ChannelMgmtHarness()
        harness.transport.handler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/api/channels/9012/permissions")
            XCTAssertNil(request.url?.query)
            return try k60ChannelMgmtEnvelope(k60ChannelMgmtPermissionsRow())
        }
        let row = try await harness.service().permissions(.init("9012"))
        XCTAssertEqual(row.channelID.rawValue, "9012"); XCTAssertEqual(row.version.value, 5); XCTAssertEqual(row.permissionVersion.value, 8)
        XCTAssertEqual(row.overrides.count, 2)
        XCTAssertEqual(row.overrides[0].targetType, 1); XCTAssertEqual(row.overrides[0].targetID, "0")
        XCTAssertEqual(row.overrides[0].allowBits, "0x0"); XCTAssertEqual(row.overrides[0].denyBits, "0x2")
        XCTAssertEqual(row.overrides[0].note, "仅管理员发言")
        XCTAssertEqual(row.overrides[1].targetType, 2); XCTAssertEqual(row.overrides[1].targetID, "77")
        XCTAssertNil(row.overrides[1].note)
    }

    func testEffectivePermissionsIsGetOnOwnMemberAndDecodesMask() async throws {
        let harness = try K60ChannelMgmtHarness()
        harness.transport.handler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/api/channels/9012/effective/11")
            XCTAssertNil(request.url?.query)
            return try k60ChannelMgmtEnvelope(["channel_id": "9012", "member_id": "11", "permissions": "0xc21",
                "permissions_list": ["VIEW_CHANNEL", "READ_HISTORY", "MANAGE_CHANNEL", "MANAGE_ROLE"], "version": "5"])
        }
        let row = try await harness.service().effectivePermissions(.init("9012"))
        XCTAssertEqual(row.channelID.rawValue, "9012"); XCTAssertEqual(row.memberID.rawValue, "11")
        XCTAssertEqual(row.permissions, "0xc21"); XCTAssertEqual(row.names.count, 4); XCTAssertEqual(row.version.value, 5)
        harness.transport.handler = { _ in
            try k60ChannelMgmtEnvelope(["channel_id": "9012", "member_id": "12", "permissions": "0x1",
                "permissions_list": ["VIEW_CHANNEL"], "version": "5"])
        }
        do { _ = try await harness.service().effectivePermissions(.init("9012")); XCTFail("Another member's mask is not ours") }
        catch { XCTAssertEqual(error as? NativeChannelManagementError, .invalidSource) }
    }

    func testPermissionOverwritePutAndDeleteUseTargetPathAndBothCASVersions() async throws {
        for remove in [false, true] {
            let harness = try K60ChannelMgmtHarness(operations: [.detail, .permissionsRead, .permissionCommand, .governanceReceipt])
            let intent = try k60ChannelMgmtOverwriteIntent(remove: remove)
            XCTAssertEqual(intent.path, "api/channels/9012/permissions/1/0")
            harness.transport.handler = { request in
                if request.httpMethod == "GET" {
                    if request.url?.path == "/api/channels/9012/permissions" { return try k60ChannelMgmtEnvelope(k60ChannelMgmtPermissionsRow()) }
                    return try k60ChannelMgmtEnvelope(k60ChannelMgmtRow())
                }
                XCTAssertEqual(request.httpMethod, remove ? "DELETE" : "PUT")
                XCTAssertEqual(request.url?.path, "/api/channels/9012/permissions/1/0")
                let body = try k60ChannelMgmtBody(request)
                let expected: Set<String> = remove
                    ? ["expected_version", "expected_perm_version", "reason", "request_id"]
                    : ["allow_bits", "deny_bits", "note", "expected_version", "expected_perm_version", "reason", "request_id"]
                XCTAssertEqual(Set(body.keys), expected)
                XCTAssertEqual(body["expected_version"] as? String, "5"); XCTAssertEqual(body["expected_perm_version"] as? String, "8")
                var row: [String: Any] = ["request_id": intent.requestID, "state": "APPLIED", "channel_id": "9012", "target_type": 1,
                    "target_id": "0", "version": "6", "perm_version": 9, "audit_id": "120", "replayed": false]
                if remove { row["deleted"] = true; row["inherited"] = true }
                else { row["allow_bits"] = "0x0"; row["deny_bits"] = "0x2"; row["note"] = "仅管理员发言"; row["inherited"] = false }
                return try k60ChannelMgmtEnvelope(row)
            }
            let result = try await harness.service().execute(intent)
            XCTAssertEqual(result.channelID?.rawValue, "9012"); XCTAssertEqual(result.targetType, 1); XCTAssertEqual(result.targetID, "0")
            XCTAssertEqual(result.version?.value, 6); XCTAssertEqual(result.permissionVersion?.value, 9)
            XCTAssertEqual(result.auditID?.rawValue, "120"); XCTAssertEqual(result.deleted, remove ? true : nil)
            XCTAssertEqual(result.inherited, remove)
        }
    }

    func testMetadataReceiptIsBareGetOnChannelPlatformRequestPath() async throws {
        let harness = try K60ChannelMgmtHarness()
        let intent = try NativeChannelManagementIntent.lifecycle(.archive, channel: k60ChannelMgmtChannel(), reason: "归档", requestID: "k60-receipt-01")
        XCTAssertEqual(intent.receiptPath, "api/channel-platform/requests/k60-receipt-01")
        harness.transport.handler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/api/channel-platform/requests/k60-receipt-01")
            XCTAssertNil(request.url?.query); XCTAssertNil(request.httpBody)
            return try k60ChannelMgmtEnvelope(["state": "APPLIED", "request_id": "k60-receipt-01", "outcome_known": true,
                "result": k60ChannelMgmtApplied("k60-receipt-01", version: "6", status: 1, name: "活动频道")])
        }
        let outcome = try await harness.service().originalOutcome(intent)
        guard case .applied(let result) = outcome else { return XCTFail("APPLIED receipt carries the original result") }
        XCTAssertEqual(result.status, 1); XCTAssertEqual(result.version?.value, 6)
        harness.transport.handler = { _ in try k60ChannelMgmtEnvelope(["state": "PENDING", "request_id": "k60-receipt-01"]) }
        let pending = try await harness.service().originalOutcome(intent)
        XCTAssertEqual(pending, .pending)
    }

    func testGovernanceReceiptIsBareGetAndNotFoundMayOmitRequestID() async throws {
        let harness = try K60ChannelMgmtHarness(operations: [.detail, .permissionsRead, .permissionCommand, .governanceReceipt])
        let intent = try k60ChannelMgmtOverwriteIntent(remove: false)
        XCTAssertEqual(intent.receiptPath, "api/channel-platform/governance/requests/k60-perm-put-01")
        harness.transport.handler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/api/channel-platform/governance/requests/k60-perm-put-01")
            XCTAssertNil(request.url?.query)
            return try k60ChannelMgmtEnvelope(["state": "NOT_FOUND"])
        }
        let outcome = try await harness.service().originalOutcome(intent)
        XCTAssertEqual(outcome, .notFound)
        harness.transport.handler = { _ in
            try k60ChannelMgmtEnvelope(["state": "APPLIED", "request_id": "k60-perm-put-01", "outcome_known": true, "result_redacted": true])
        }
        let redacted = try await harness.service().originalOutcome(intent)
        XCTAssertEqual(redacted, .appliedRedacted)
    }
}

@MainActor private final class K60ChannelMgmtTransport: NativeChannelManagementDispatching {
    var requests: [URLRequest] = []
    var handler: (URLRequest) throws -> (Data, Int) = { _ in throw NativeChannelManagementError.outcomeUnknown }
    func send(_ request: URLRequest, fence: NativeChannelManagementDispatchFence) async throws -> (Data, Int) {
        guard fence.isCurrent else { throw NativeChannelManagementError.changedIdentity }
        requests.append(request); return try handler(request)
    }
}

@MainActor private final class K60ChannelMgmtHarness {
    let api: APIConfiguration
    let context: RuntimeDependencyContext
    let scope: NativeChannelManagementScope
    var approval: NativeChannelManagementApproval?
    let transport = K60ChannelMgmtTransport()
    init(operations: Set<NativeChannelManagementAccess> = [.directory, .detail, .managementInventory, .metadataCommand, .metadataReceipt, .permissionsRead, .governanceReceipt]) throws {
        api = try APIConfiguration(baseURL: URL(string: "https://friend.test")!)
        let session = try PlayExperienceSession(accountID: 11, epoch: 1, namespace: "CN:test", token: "k60-dummy-token")
        context = RuntimeDependencyContext(market: .china, baseURL: api.baseURL, role: "player", session: session)
        scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        approval = try NativeChannelManagementApproval(context: context, viewerRevision: 2, scope: scope,
            operations: operations, expiresAt: Date().addingTimeInterval(60))
    }
    func service() throws -> NativeChannelManagementHTTPService {
        let live = context
        return try NativeChannelManagementHTTPService(context: context, viewerRevision: 2, scope: scope, configuration: api,
            transport: transport, current: { live }, viewer: { 2 }, selectedApproval: { self.approval })
    }
}

private func k60ChannelMgmtRow(status: Int = 0, archiveReason: String? = nil) -> [String: Any] {
    ["id": "9012", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1, "name": "活动频道",
     "topic": "周末活动集合", "position": 2, "is_default": 0, "status": status, "version": "5", "perm_version": "8",
     "visibility": 1, "slowmode_sec": 30, "archive_reason": archiveReason as Any? ?? NSNull(),
     "member_count": 12, "member_count_capped": 0,
     "my_permissions_list": ["VIEW_CHANNEL", "READ_HISTORY", "MANAGE_CHANNEL", "MANAGE_ROLE"]]
}

private func k60ChannelMgmtChannel(status: Int = 0, archiveReason: String? = nil) throws -> NativeChannelManagementChannel {
    let data = try JSONSerialization.data(withJSONObject: k60ChannelMgmtRow(status: status, archiveReason: archiveReason))
    return try JSONDecoder().decode(NativeChannelManagementChannel.self, from: data)
}

private func k60ChannelMgmtPermissionsRow() -> [String: Any] {
    ["channel_id": "9012", "version": "5", "perm_version": 8, "overrides": [
        ["target_type": 1, "target_id": "0", "allow_bits": "0x0", "deny_bits": "0x2", "note": "仅管理员发言"],
        ["target_type": 2, "target_id": "77", "allow_bits": "0x2", "deny_bits": "0x0", "note": NSNull()]]]
}

private func k60ChannelMgmtOverwriteIntent(remove: Bool) throws -> NativeChannelManagementIntent {
    let data = try JSONSerialization.data(withJSONObject: k60ChannelMgmtPermissionsRow())
    let permissions = try JSONDecoder().decode(NativeChannelManagementPermissions.self, from: data)
    let row = try NativeChannelManagementOverwrite(targetType: 1, targetID: "0", allowBits: "0x0", denyBits: "0x2", note: "仅管理员发言")
    return try NativeChannelManagementIntent.overwrite(channel: k60ChannelMgmtChannel(), permissions: permissions, row: row,
        remove: remove, reason: "权限调整", requestID: remove ? "k60-perm-del-01" : "k60-perm-put-01")
}

private func k60ChannelMgmtApplied(_ requestID: String, version: String, status: Int, name: String) -> [String: Any] {
    ["state": "APPLIED", "request_id": requestID, "id": "9012", "guild_kind": 1, "guild_id": "42",
     "version": version, "status": status, "name": name, "replayed": false]
}

private func k60ChannelMgmtEnvelope(_ data: Any) throws -> (Data, Int) {
    (try JSONSerialization.data(withJSONObject: ["code": 200, "data": data]), 200)
}

private func k60ChannelMgmtBody(_ request: URLRequest) throws -> [String: Any] {
    let data = try XCTUnwrap(request.httpBody)
    let object = try JSONSerialization.jsonObject(with: data)
    return try XCTUnwrap(object as? [String: Any])
}

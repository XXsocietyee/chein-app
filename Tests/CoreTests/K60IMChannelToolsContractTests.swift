import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 12: club channel tools —
/// audit log (`api/im/audit-log`, `NativeChannelAuditFlow`), daily check-in write and receipt
/// (`api/im/channel/checkin`, `api/im/channel/checkin-request`, `NativeChannelCheckinFlow`),
/// message pin (`api/im/pin`, `NativeChannelMessageService`) and the image attachment descriptor
/// (`api/im/message/{id}/attachment`, `NativeChannelAttachmentPreviewFlow`).
/// Receipt `docs/release/receipts/k60-contracts-c-r3.md`. No secrets: `*.example.test` hosts, dummy tokens.
@MainActor private final class K60ToolsWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> (Data, Int) = { _ in (Data(), 200) }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return try answer(request)
    }
}

@MainActor private final class K60ToolsChannels: NativeChannelManagementIntegrationContextProviding {
    let captured: NativeChannelManagementIntegrationContext
    init(_ captured: NativeChannelManagementIntegrationContext) { self.captured = captured }
    func currentChannelContext(channelID: NativeChannelManagementID) async throws -> NativeChannelManagementIntegrationContext { captured }
    func contextIsCurrent(_ context: NativeChannelManagementIntegrationContext) -> Bool { context == captured }
}

@MainActor private final class K60ToolsStore: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor private final class K60ToolsMessageAuthority: NativeChannelMessageAuthorizing {
    var identity: MessagingReadIdentity? = .init(accountID: 2, epoch: 1)
    let value: NativeChannelMessageCredentials
    init() throws {
        let binding = try NativeChannelMessageBinding(channelID: .init(rawValue: "9")!, conversationID: .init(rawValue: "9")!, mappingRevision: "k60-tools")
        value = try .init(identity: .init(accountID: 2, epoch: 1), namespace: "k60-tools", baseURL: URL(string: "https://tools.example.test")!,
                          binding: binding, authorityRevision: "k60-tools-revision", token: "test-only-k60-tools-token")
    }
    func credentials(for capability: NativeChannelMessageCapability, binding: NativeChannelMessageBinding) throws -> NativeChannelMessageCredentials {
        guard identity == value.identity, binding == value.binding else { throw APIError.notConfigured }
        return value
    }
}

@MainActor private final class K60ToolsMessageWire: NativeChannelMessageDispatching {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest, fence: NativeChannelMessageDispatchFence) async throws -> (Data, Int) {
        requests.append(request); return (reply, 200)
    }
}

@MainActor final class K60IMChannelToolsContractTests: XCTestCase {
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

    // MARK: audit log

    private func auditFlow(_ wire: K60ToolsWire) async throws -> NativeChannelAuditFlow {
        let api = try APIConfiguration(baseURL: URL(string: "https://audit.example.test/")!)
        let context = RuntimeDependencyContext(market: .china, baseURL: api.baseURL, role: "player",
            session: try .init(accountID: 17, epoch: 3, namespace: "k60-audit", token: "test-token"))
        let scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        let approval = try NativeChannelManagementApproval(context: context, viewerRevision: 2, scope: scope,
            operations: [.detail], expiresAt: Date().addingTimeInterval(60))
        let dispatcher = NativeChannelManagementDispatchTransport { _, _ in
            let row: [String: Any] = ["id": "9012", "guild_kind": 1, "guild_id": "42", "parent_id": "0", "kind": 1,
                "name": "集合频道", "position": 0, "is_default": 0, "status": 0, "version": "5", "perm_version": "8",
                "visibility": 1, "slowmode_sec": 0,
                "my_permissions_list": ["VIEW_CHANNEL", "READ_HISTORY", "VIEW_AUDIT"]]
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": row]), 200)
        }
        let service = try NativeChannelManagementHTTPService(context: context, viewerRevision: 2, scope: scope,
            configuration: api, transport: dispatcher, current: { context }, viewer: { 2 }, selectedApproval: { approval })
        let captured = try await service.currentChannelContext(channelID: .init("9012"))
        return try NativeChannelAuditFlow(captured: captured, channels: K60ToolsChannels(captured), context: context,
            transport: wire, current: { true }, unauthorized: {})
    }

    private func auditRow(_ id: String) -> [String: Any] {
        ["id": id, "channel_id": "9012", "actor_type": "MEMBER", "actor_member_id": "55", "action": "CHANNEL_UPDATE",
         "target_type": "CHANNEL", "target_id": "9012", "reason": "改成活动名", "create_time": "2026-11-29 10:00:00",
         "changes_available": true, "changes_redacted": false, "changes_json": ["name": ["集合频道", "夜跑集合"]]]
    }

    func testAuditLogIsGetWithGuildLimitVerifyAndBeforeCursorAndDecodesRows() async throws {
        let wire = K60ToolsWire()
        wire.answer = { [unowned self] _ in
            (try self.envelope(["guild_kind": 1, "guild_id": "42", "list": [self.auditRow("905"), self.auditRow("904")],
                                "has_more": true, "next_cursor": "904"]), 200)
        }
        let audit = try await auditFlow(wire)
        await audit.activate()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/audit-log")
        XCTAssertEqual(queryValues(request), ["guild_kind": "1", "guild_id": "42", "limit": "50", "verify": "0"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(audit.state, .ready)
        let rows = audit.rows
        XCTAssertEqual(rows.map(\.id), ["905", "904"])
        XCTAssertEqual(rows[0].channelID, "9012")
        XCTAssertEqual(rows[0].actorType, "MEMBER")
        XCTAssertEqual(rows[0].actorID, "55")
        XCTAssertEqual(rows[0].action, "CHANNEL_UPDATE")
        XCTAssertEqual(rows[0].targetType, "CHANNEL")
        XCTAssertEqual(rows[0].targetID, "9012")
        XCTAssertEqual(rows[0].reason, "改成活动名")
        XCTAssertEqual(rows[0].createdAt, "2026-11-29 10:00:00")
        XCTAssertFalse(rows[0].redacted)
        XCTAssertTrue(rows[0].changes?.contains("夜跑集合") == true)
        XCTAssertTrue(audit.canLoadMore)
        wire.answer = { [unowned self] _ in
            (try self.envelope(["guild_kind": 1, "guild_id": "42", "list": [self.auditRow("903")], "has_more": false]), 200)
        }
        await audit.more()
        XCTAssertEqual(wire.requests.count, 2)
        XCTAssertEqual(queryValues(wire.requests[1]), ["guild_kind": "1", "guild_id": "42", "limit": "50", "verify": "0", "before": "904"])
        XCTAssertEqual(audit.rows.map(\.id), ["905", "904", "903"])
        XCTAssertFalse(audit.canLoadMore)
    }

    func testAuditLogRefusesRowsFromAnotherGuild() async throws {
        let wire = K60ToolsWire()
        wire.answer = { [unowned self] _ in
            (try self.envelope(["guild_kind": 1, "guild_id": "43", "list": [self.auditRow("905")], "has_more": false]), 200)
        }
        let audit = try await auditFlow(wire)
        await audit.activate()
        XCTAssertEqual(audit.state, .unavailable)
        XCTAssertTrue(audit.rows.isEmpty)
    }

    // MARK: daily check-in write and receipt

    private func checkinContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: URL(string: "https://checkin.example.test")!, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-checkin", token: "test-token", role: "player"))
    }

    /// 2026-11-29 10:00 Asia/Shanghai (same clock as `K60IMContractTests`), not yet checked in today.
    private func checkinStatus() -> [String: Any] {
        ["source": "original-channel-checkin-v1", "actorId": "2", "channelId": "42", "timezone": "Asia/Shanghai",
         "checkinDate": "2026-11-29", "serverTime": 1795917600000 as Int64, "nextDayAt": 1795968000000 as Int64,
         "checked": false, "canCheckin": true, "makeupSelfService": false, "rewardPolicyConfigured": false,
         "fact": NSNull(), "streak": 2, "streakThrough": "2026-11-28",
         "history": [["checkinDate": "2026-11-28", "kind": "CHECKIN", "policyVersion": NSNull()]],
         "makeupPolicy": ["configured": false, "enabled": false, "version": NSNull(), "windowDays": NSNull(),
                          "publishedAt": NSNull(), "timezone": "Asia/Shanghai"]]
    }

    private func checkinReceipt(_ command: NativeChannelCheckinCommand) -> [String: Any] {
        ["source": "original-channel-checkin-request-v1", "actorId": "2", "channelId": "42", "requestId": command.requestId,
         "state": "APPLIED", "requestHash": command.digest, "checkinDate": command.checkinDate, "resultRedacted": false,
         "result": ["id": "601", "channelId": "42", "memberId": "2", "checkinDate": command.checkinDate, "source": "CHANNEL",
                    "resultCode": "CHECKED", "streak": 3, "checkedAt": 1795917660000 as Int64, "rewardIssued": false]]
    }

    /// Status for GETs, a receipt for the POST (or a timeout when `failWrite`) and for `checkin-request`.
    private func checkinAnswer(failWrite: Bool) -> (URLRequest) throws -> (Data, Int) {
        { [unowned self] request in
            let path = request.url?.path ?? ""
            if path == "/api/im/channel/checkin-status" { return (try self.envelope(self.checkinStatus()), 200) }
            if path == "/api/im/channel/checkin" {
                if failWrite { throw URLError(.timedOut) }
                let command = try JSONDecoder().decode(NativeChannelCheckinCommand.self, from: request.httpBody ?? Data())
                return (try self.envelope(self.checkinReceipt(command)), 200)
            }
            if path == "/api/im/channel/checkin-request" {
                let query = self.queryValues(request)
                let command = NativeChannelCheckinCommand(requestId: query["request_id"] ?? "", channelId: query["channel_id"] ?? "",
                                                          checkinDate: query["checkin_date"] ?? "")
                return (try self.envelope(self.checkinReceipt(command)), 200)
            }
            throw APIError.invalidRequest
        }
    }

    private func checkinFlow(_ wire: K60ToolsWire, _ store: K60ToolsStore) throws -> NativeChannelCheckinFlow {
        let context = try checkinContext()
        let service = try NativeChannelCheckinService(context: context, channelID: "42", transport: wire,
                                                      permits: { _, _ in true }, current: { true }, unauthorized: {})
        return try NativeChannelCheckinFlow(service: service, context: context, storage: store)
    }

    func testCheckinIsPostJSONWithRequestChannelDateAndSettlesTheAppliedReceipt() async throws {
        let wire = K60ToolsWire(), store = K60ToolsStore()
        wire.answer = checkinAnswer(failWrite: false)
        let flow = try checkinFlow(wire, store)
        await flow.activate(current: { true })
        XCTAssertTrue(flow.canCheckin)
        XCTAssertEqual(flow.status?.streak, 2)
        flow.prepare()
        let reviewed = try XCTUnwrap(flow.review)
        await flow.confirm()
        let request = try XCTUnwrap(wire.requests.first(where: { $0.httpMethod == "POST" }))
        XCTAssertEqual(request.url?.path, "/api/im/channel/checkin")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["requestId", "channelId", "checkinDate"])
        XCTAssertEqual(sent["requestId"] as? String, reviewed.requestId)
        XCTAssertEqual(sent["channelId"] as? String, "42")
        XCTAssertEqual(sent["checkinDate"] as? String, "2026-11-29")
        XCTAssertEqual(flow.phase, .applied)
        XCTAssertNil(flow.pending)
        XCTAssertTrue(store.rows.isEmpty)
        XCTAssertEqual(flow.lastConfirmedRequest?.requestID, reviewed.requestId)
        XCTAssertEqual(flow.lastConfirmedRequest?.checkinDate, "2026-11-29")
        XCTAssertEqual(flow.lastConfirmedRequest?.resultRedacted, false)
    }

    func testCheckinRequestIsGetWithChannelDateRequestIDAndRecoversATimedOutWrite() async throws {
        let wire = K60ToolsWire(), store = K60ToolsStore()
        wire.answer = checkinAnswer(failWrite: true)
        let flow = try checkinFlow(wire, store)
        await flow.activate(current: { true })
        flow.prepare()
        let reviewed = try XCTUnwrap(flow.review)
        await flow.confirm()
        XCTAssertEqual(flow.phase, .unknown)
        XCTAssertEqual(flow.pending?.requestId, reviewed.requestId)
        XCTAssertFalse(store.rows.isEmpty)
        wire.answer = checkinAnswer(failWrite: false)
        await flow.recover()
        let request = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/channel/checkin-request")
        XCTAssertEqual(queryValues(request), ["channel_id": "42", "checkin_date": "2026-11-29", "request_id": reviewed.requestId])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(flow.phase, .applied)
        XCTAssertNil(flow.pending)
        XCTAssertTrue(store.rows.isEmpty)
        let posts = wire.requests.filter { $0.httpMethod == "POST" }
        XCTAssertEqual(posts.count, 1)
    }

    // MARK: message pin

    func testPinIsPostWithConversationRequestMessageAndDecodesPinnedSortNumber() async throws {
        let authority = try K60ToolsMessageAuthority()
        let wire = K60ToolsMessageWire()
        let service = NativeChannelMessageService(credentials: authority.value, authority: authority, transport: wire, onUnauthorized: { _ in })
        let command = try NativeChannelMessageCommand(operation: .pin, requestID: "k60-pin-request-00001",
                                                      binding: service.binding, messageID: NativeChannelMessageID(rawValue: "8")!)
        wire.reply = try envelope(["message_id": "8", "conversation_id": "9", "pinned": true, "id": "301", "sort_no": 300])
        let result = try await service.mutate(command)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/pin")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-only-k60-tools-token")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["conversation_id", "request_id", "message_id"])
        XCTAssertEqual(sent["conversation_id"] as? String, "9")
        XCTAssertEqual(sent["request_id"] as? String, "k60-pin-request-00001")
        XCTAssertEqual(sent["message_id"] as? String, "8")
        XCTAssertEqual(result.pinned, true)
        XCTAssertEqual(result.id, NativeChannelMessageID(rawValue: "301"))
        XCTAssertEqual(result.sort_no, 300)
    }

    func testPinWithoutSortNumberIsMalformed() async throws {
        let authority = try K60ToolsMessageAuthority()
        let wire = K60ToolsMessageWire()
        let service = NativeChannelMessageService(credentials: authority.value, authority: authority, transport: wire, onUnauthorized: { _ in })
        let command = try NativeChannelMessageCommand(operation: .pin, requestID: "k60-pin-request-00002",
                                                      binding: service.binding, messageID: NativeChannelMessageID(rawValue: "8")!)
        wire.reply = try envelope(["message_id": "8", "conversation_id": "9", "pinned": true, "id": "301"])
        do {
            _ = try await service.mutate(command)
            XCTFail("a pin without sort_no must not be accepted")
        } catch {
            XCTAssertEqual(wire.requests.count, 1)
        }
    }

    // MARK: attachment descriptor

    private let png = Data([137, 80, 78, 71, 13, 10, 26, 10])

    private func descriptor(_ state: String, url: String? = nil) -> [String: Any] {
        var row: [String: Any] = ["message_id": "8801", "conversation_id": "9", "kind": "IMAGE", "source": "LEGACY_SINGLE_IMAGE",
                                  "state": state, "asset_id": "7001", "asset_version": 0, "message_version": 2]
        if let url { row["url"] = url; row["expires_in_seconds"] = 120 }
        return row
    }

    private func attachment(_ api: K60ToolsWire, _ media: K60ToolsWire) throws -> NativeChannelAttachmentPreviewFlow {
        NativeChannelAttachmentPreviewFlow(messageID: 8801, scope: try IMScope(identity: .init(accountID: 2, epoch: 1), conversationID: 9),
            configuration: try APIConfiguration(baseURL: URL(string: "https://attachment.example.test")!), api: api, media: media,
            origins: ["https://media.example.test"], enabled: true, token: { "test-token" }, current: { true }, unauthorized: {})
    }

    func testAttachmentIsBodilessGetByMessageIDAndPendingStateIsShown() async throws {
        let api = K60ToolsWire(), media = K60ToolsWire()
        api.answer = { [unowned self] _ in (try self.envelope(self.descriptor("PENDING")), 200) }
        let flow = try attachment(api, media)
        await flow.load()
        let request = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/message/8801/attachment")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(flow.visibleState, .pending)
        XCTAssertNil(flow.bytes)
        XCTAssertTrue(media.requests.isEmpty)
    }

    func testAttachmentReadyDescriptorFetchesOnlyTheApprovedSignedImage() async throws {
        let api = K60ToolsWire(), media = K60ToolsWire()
        api.answer = { [unowned self] _ in
            (try self.envelope(self.descriptor("READY", url: "https://media.example.test/im/7001.png?sig=dummy")), 200)
        }
        media.answer = { [unowned self] _ in (self.png, 200) }
        let flow = try attachment(api, media)
        await flow.load()
        XCTAssertEqual(flow.visibleState, .displayed)
        XCTAssertEqual(flow.bytes, png)
        XCTAssertEqual(api.requests.count, 2)
        let fetch = try XCTUnwrap(media.requests.first)
        XCTAssertEqual(fetch.httpMethod, "GET")
        XCTAssertEqual(fetch.url?.host, "media.example.test")
        XCTAssertEqual(fetch.url?.path, "/im/7001.png")
        XCTAssertNil(fetch.value(forHTTPHeaderField: "Authorization"))
        flow.clear()
        XCTAssertNil(flow.bytes)
    }

    func testAttachmentFromAnotherConversationOrRejectedIsNotDisplayed() async throws {
        let api = K60ToolsWire(), media = K60ToolsWire()
        api.answer = { [unowned self] _ in (try self.envelope(self.descriptor("REJECTED")), 200) }
        let flow = try attachment(api, media)
        await flow.load()
        XCTAssertEqual(flow.visibleState, .rejected)
        api.answer = { [unowned self] _ in
            var row = self.descriptor("READY", url: "https://media.example.test/im/7001.png")
            row["conversation_id"] = "10"
            return (try self.envelope(row), 200)
        }
        await flow.load()
        XCTAssertEqual(flow.visibleState, .unknown)
        XCTAssertTrue(media.requests.isEmpty)
    }
}

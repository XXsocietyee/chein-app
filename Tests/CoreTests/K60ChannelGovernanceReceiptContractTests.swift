import Foundation
import CryptoKit
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 22): the governance
/// receipt reads that settle a moderation command or a message report whose original POST outcome is unknown,
/// `GET api/channel-platform/governance/moderation/requests/{requestId}` (`NativeChannelModerationFlow`) and
/// `GET api/channel-platform/governance/reports/requests/{requestId}` (`NativeChannelReportFlow`).
/// A receipt read never authorizes a new command: only `NOT_FOUND` with `retry_with_original_request`
/// re-sends the journaled original bytes. Hosts are `*.example.test`, tokens are dummy strings.
@MainActor private final class K60GovernanceReceiptWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> Data = { _ in Data() }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (try answer(request), 200)
    }
    var posts: [URLRequest] { requests.filter { $0.httpMethod == "POST" } }
}

@MainActor private final class K60GovernanceReceiptChannels: NativeChannelManagementIntegrationContextProviding {
    let captured: NativeChannelManagementIntegrationContext
    init(_ captured: NativeChannelManagementIntegrationContext) { self.captured = captured }
    func currentChannelContext(channelID: NativeChannelManagementID) async throws -> NativeChannelManagementIntegrationContext { captured }
    func contextIsCurrent(_ context: NativeChannelManagementIntegrationContext) -> Bool { context == captured }
}

@MainActor private final class K60GovernanceReceiptStore: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor final class K60ChannelGovernanceReceiptContractTests: XCTestCase {
    private let governanceBase = URL(string: "https://governance.example.test/")!
    private let reportRequestID = UUID(uuidString: "7A7A7A7A-1111-4111-8111-111111111111")!

    private func governanceContext() throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: governanceBase, role: "player",
            session: try .init(accountID: 17, epoch: 3, namespace: "k60-governance", token: "test-token"))
    }

    private func envelope(_ data: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    private func sentBody(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }

    private struct K60ReceiptLost: Error {}

    // MARK: moderation

    private func moderation(_ wire: K60GovernanceReceiptWire, _ store: K60GovernanceReceiptStore) async throws -> NativeChannelModerationFlow {
        let api = try APIConfiguration(baseURL: governanceBase)
        let context = try governanceContext()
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
        return try NativeChannelModerationFlow(captured: captured, channels: K60GovernanceReceiptChannels(captured), context: context,
            transport: wire, storage: store, current: { true }, permits: { _, _ in true }, unauthorized: {})
    }

    private func appliedTimeout(_ requestID: String) -> [String: Any] {
        ["guild_kind": 1, "guild_id": "42", "action_id": "803", "target_member_id": "55", "action_type": "TIMEOUT",
         "status": "ACTIVE", "version": "1", "scope_type": "CHANNEL", "scope_id": "9012", "reason_text": "连续刷屏",
         "expires_at": "2026-11-30T09:00:00Z", "request_id": requestID, "state": "APPLIED"]
    }

    private func emptyActions() throws -> Data {
        try envelope(["guild_kind": 1, "guild_id": "42", "list": [[String: Any]](), "has_more": false])
    }

    /// Activates the flow, prepares a timeout and loses the POST response, leaving one journaled original.
    private func lostTimeout(_ wire: K60GovernanceReceiptWire, _ store: K60GovernanceReceiptStore) async throws -> NativeChannelModerationFlow {
        wire.answer = { [unowned self] _ in try self.emptyActions() }
        let flow = try await moderation(wire, store)
        await flow.activate()
        XCTAssertTrue(flow.prepare(.timeout, target: "55", seconds: 600, reasonCode: "SPAM", reason: "连续刷屏"))
        wire.answer = { [unowned self] request in
            if request.httpMethod == "POST" { throw K60ReceiptLost() }
            return try self.emptyActions()
        }
        await flow.confirm()
        XCTAssertEqual(flow.state, .unknown)
        XCTAssertTrue(flow.hasPending)
        XCTAssertEqual(store.rows.count, 1)
        return flow
    }

    func testModerationReceiptIsBareGetOnRequestPathAndAppliedSettlesWithoutSecondPost() async throws {
        let wire = K60GovernanceReceiptWire(), store = K60GovernanceReceiptStore()
        let flow = try await lostTimeout(wire, store)
        let requestID = try XCTUnwrap(flow.originalRequestID)
        let sent = try sentBody(try XCTUnwrap(wire.posts.first))
        XCTAssertEqual(sent["request_id"] as? String, requestID)
        let before = wire.requests.count
        wire.answer = { [unowned self] request in
            if request.url?.path.hasPrefix("/api/channel-platform/") == true {
                return try self.envelope(["state": "APPLIED", "result": self.appliedTimeout(requestID)])
            }
            return try self.emptyActions()
        }
        await flow.retryOriginal()
        let receipt = wire.requests[before]
        XCTAssertEqual(receipt.httpMethod, "GET")
        XCTAssertEqual(receipt.url?.path, "/api/channel-platform/governance/moderation/requests/" + requestID)
        XCTAssertNil(receipt.url?.query)
        XCTAssertNil(receipt.httpBody)
        XCTAssertEqual(receipt.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(wire.posts.count, 1)
        XCTAssertEqual(flow.state, .applied)
        XCTAssertEqual(flow.result?.id, "803")
        XCTAssertEqual(flow.result?.type, "TIMEOUT")
        XCTAssertEqual(flow.result?.scopeType, "CHANNEL")
        XCTAssertEqual(flow.result?.expiresAt, "2026-11-30T09:00:00Z")
        XCTAssertFalse(flow.hasPending)
        XCTAssertTrue(store.rows.isEmpty)
    }

    func testModerationReceiptNotFoundWithRetryFlagResendsTheOriginalBytesOnly() async throws {
        let wire = K60GovernanceReceiptWire(), store = K60GovernanceReceiptStore()
        let flow = try await lostTimeout(wire, store)
        let requestID = try XCTUnwrap(flow.originalRequestID)
        let original = try XCTUnwrap(wire.posts.first?.httpBody)
        wire.answer = { [unowned self] request in
            if request.url?.path.hasPrefix("/api/channel-platform/") == true {
                return try self.envelope(["state": "NOT_FOUND", "retry_with_original_request": true])
            }
            if request.httpMethod == "POST" { return try self.envelope(self.appliedTimeout(requestID)) }
            return try self.emptyActions()
        }
        await flow.retryOriginal()
        XCTAssertEqual(wire.posts.count, 2)
        let resent = try XCTUnwrap(wire.posts.last)
        XCTAssertEqual(resent.url?.path, "/api/im/moderation/timeout")
        XCTAssertEqual(resent.httpBody, original)
        XCTAssertEqual(flow.state, .applied)
        XCTAssertFalse(flow.hasPending)
    }

    func testModerationReceiptPendingOrNotFoundWithoutFlagNeverResends() async throws {
        let wire = K60GovernanceReceiptWire(), store = K60GovernanceReceiptStore()
        let flow = try await lostTimeout(wire, store)
        for lookup in [["state": "PENDING"], ["state": "NOT_FOUND", "retry_with_original_request": false]] as [[String: Any]] {
            wire.answer = { [unowned self] request in
                if request.url?.path.hasPrefix("/api/channel-platform/") == true { return try self.envelope(lookup) }
                return try self.emptyActions()
            }
            await flow.retryOriginal()
            XCTAssertEqual(flow.state, .unknown)
        }
        XCTAssertEqual(wire.posts.count, 1)
        XCTAssertTrue(flow.hasPending)
        XCTAssertEqual(store.rows.count, 1)
    }

    // MARK: report

    private func report(_ wire: K60GovernanceReceiptWire, _ store: K60GovernanceReceiptStore) throws -> NativeChannelReportFlow {
        let id = reportRequestID
        return try NativeChannelReportFlow(context: try governanceContext(), conversationID: 9012, transport: wire, storage: store,
            current: { true }, permitsWrite: { true }, permitsRead: { _ in true }, unauthorized: {}, makeRequestID: { id })
    }

    private func digest(_ body: Data) -> String {
        SHA256.hash(data: body).map { String(format: "%02x", $0) }.joined()
    }

    private func appliedReport(digest: String) -> [String: Any] {
        ["state": "APPLIED", "request_id": reportRequestID.uuidString, "reporter_member_id": "17", "target_type": "MESSAGE",
         "target_id": "81", "channel_id": "9012", "body_digest": digest, "report_id": "7001", "audit_task_id": "8801",
         "status": "PENDING"]
    }

    /// Prepares a SPAM report on message 81 and loses the POST response.
    private func lostReport(_ wire: K60GovernanceReceiptWire, _ store: K60GovernanceReceiptStore) async throws -> NativeChannelReportFlow {
        let flow = try report(wire, store)
        XCTAssertTrue(flow.prepare(messageID: 81))
        flow.select(reason: .spam, note: " 站外导流广告 ")
        wire.answer = { _ in throw K60ReceiptLost() }
        await flow.submit()
        XCTAssertEqual(flow.state, .unknown)
        XCTAssertTrue(flow.hasPending)
        return flow
    }

    func testReportReceiptIsBareGetOnRequestPathAndAcknowledgesTheDigestBoundReport() async throws {
        let wire = K60GovernanceReceiptWire(), store = K60GovernanceReceiptStore()
        let flow = try await lostReport(wire, store)
        let post = try XCTUnwrap(wire.posts.first)
        XCTAssertEqual(post.url?.path, "/api/im/report")
        let original = try XCTUnwrap(post.httpBody)
        let sent = try XCTUnwrap(try JSONSerialization.jsonObject(with: original) as? [String: String])
        XCTAssertEqual(Set(sent.keys), ["target_type", "target_id", "reason_code", "submit_request_id", "reason_text"])
        XCTAssertEqual(sent["submit_request_id"], reportRequestID.uuidString)
        XCTAssertEqual(sent["reason_code"], "SPAM")
        XCTAssertEqual(sent["reason_text"], "站外导流广告")
        let bodyDigest = digest(original)
        wire.answer = { [unowned self] _ in try self.envelope(self.appliedReport(digest: bodyDigest)) }
        await flow.recover()
        XCTAssertEqual(wire.requests.count, 2)
        let receipt = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(receipt.httpMethod, "GET")
        XCTAssertEqual(receipt.url?.path, "/api/channel-platform/governance/reports/requests/" + reportRequestID.uuidString)
        XCTAssertNil(receipt.url?.query)
        XCTAssertNil(receipt.httpBody)
        XCTAssertEqual(receipt.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(flow.state, .acknowledged(reportID: "7001", status: "PENDING"))
        XCTAssertFalse(flow.hasPending)
        XCTAssertTrue(store.rows.isEmpty)
    }

    func testReportReceiptWithAnotherDigestStaysUnknownAndNotFoundRetryResendsOriginalBytes() async throws {
        let wire = K60GovernanceReceiptWire(), store = K60GovernanceReceiptStore()
        let flow = try await lostReport(wire, store)
        let original = try XCTUnwrap(wire.posts.first?.httpBody)
        wire.answer = { [unowned self] _ in try self.envelope(self.appliedReport(digest: String(repeating: "0", count: 64))) }
        await flow.recover()
        XCTAssertEqual(flow.state, .unknown)
        XCTAssertTrue(flow.hasPending)
        let bodyDigest = digest(original)
        wire.answer = { [unowned self] request in
            if request.httpMethod == "GET" { return try self.envelope(["state": "NOT_FOUND", "retry_with_original_request": true]) }
            return try self.envelope(self.appliedReport(digest: bodyDigest))
        }
        await flow.submit()
        XCTAssertEqual(wire.posts.count, 2)
        XCTAssertEqual(wire.posts.last?.httpBody, original)
        XCTAssertEqual(flow.state, .acknowledged(reportID: "7001", status: "PENDING"))
        XCTAssertTrue(store.rows.isEmpty)
    }
}

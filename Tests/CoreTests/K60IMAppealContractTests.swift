import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 12: a sanctioned member's own moderation view and appeals
/// (`api/im/moderation/me`, `api/im/appeals`, `api/im/appeals/{id}`, `api/im/appeals/{id}/evidence`,
/// `api/im/appeals/{id}/withdraw`) driven through the real `NativeChannelAppealFlow`
/// (receipt `docs/release/receipts/k60-contracts-c-r3.md`). No secrets: dummy host and token.
@MainActor private final class K60AppealWire: HTTPTransport {
    var requests: [URLRequest] = []
    var existingAppeal: String?
    var appealStatus = "PENDING"
    var supplements: [String] = []

    func action() -> [String: Any] {
        var row: [String: Any] = ["action_id": "51", "guild_kind": 1, "guild_id": "42", "target_member_id": "17",
            "action_type": "TIMEOUT", "status": "ACTIVE", "reason_code": "SPAM", "reason_text": "连续刷屏",
            "scope_type": "CHANNEL", "scope_id": "9012", "starts_at": "2026-11-29T08:00:00Z",
            "expires_at": "2026-11-29T09:00:00Z", "duration_sec": 3600, "appealable": existingAppeal == nil ? 1 : 0,
            "appeal_deadline": "2026-12-06T08:00:00Z"]
        if let existingAppeal { row["existing_appeal_id"] = existingAppeal }
        return row
    }

    func appeal() -> [String: Any] {
        ["appeal_id": "61", "action_id": "51", "appellant_member_id": "17", "status": appealStatus,
         "can_add_evidence": appealStatus == "PENDING" ? 1 : 0, "decision_reason": "",
         "reason_text": "我在发集合位置，不是刷屏", "submitted_at": "2026-11-29T08:10:00Z", "due_at": "2026-12-01T08:10:00Z",
         "withdrawn_at": appealStatus == "WITHDRAWN" ? "2026-11-29T08:30:00Z" as Any : NSNull() as Any,
         "evidence_count": 1 + supplements.count, "evidence_json": ["text": "我在发集合位置，不是刷屏"],
         "supplements": supplements.map { "{\"text\":\"\($0)\"}" },
         "timeline": [["event": "APPEAL_SUBMITTED", "at": "2026-11-29T08:10:00Z"]]]
    }

    func envelope(_ data: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        if request.httpMethod == "GET", path == "/api/im/moderation/me" {
            return (try envelope(["list": [action()]]), 200)
        }
        if request.httpMethod == "GET", path == "/api/im/appeals/61" {
            return (try envelope(appeal()), 200)
        }
        guard request.httpMethod == "POST", let bytes = request.httpBody,
              let sent = try JSONSerialization.jsonObject(with: bytes) as? [String: Any] else { throw APIError.invalidRequest }
        if path == "/api/im/appeals" {
            existingAppeal = "61"
        } else if path == "/api/im/appeals/61/evidence" {
            let evidence = sent["evidence_json"] as? [String: Any]
            supplements.append(evidence?["text"] as? String ?? "")
        } else if path == "/api/im/appeals/61/withdraw" {
            appealStatus = "WITHDRAWN"
        } else {
            throw APIError.invalidRequest
        }
        var result = appeal()
        result["request_id"] = (sent["request_id"] as? String) ?? (sent["submit_request_id"] as? String) ?? ""
        result["state"] = "APPLIED"
        return (try envelope(result), 200)
    }
}

@MainActor private final class K60AppealStore: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor final class K60IMAppealContractTests: XCTestCase {
    private func flow(_ wire: K60AppealWire, _ store: K60AppealStore) throws -> NativeChannelAppealFlow {
        let context = RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://appeals.example.test/")!, role: "player",
            session: try PlayExperienceSession(accountID: 17, epoch: 3, namespace: "k60-appeals", token: "test-token"))
        let notice = NativeChannelGovernanceNotice(messageID: 1, conversationID: 2, recipientID: 17, actionID: "51", guildKind: 1, guildID: "42")
        return try NativeChannelAppealFlow(notice: notice, context: context, transport: wire, storage: store,
            current: { true }, permits: { _, _ in true }, unauthorized: {})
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

    private func posts(_ wire: K60AppealWire) -> [URLRequest] {
        wire.requests.filter { $0.httpMethod == "POST" }
    }

    func testModerationMeIsGetWithGuildKindAndGuildIDAndDecodesSanctionFacts() async throws {
        let wire = K60AppealWire(), store = K60AppealStore()
        let model = try flow(wire, store)
        await model.activate()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/moderation/me")
        XCTAssertEqual(queryValues(request), ["guild_kind": "1", "guild_id": "42"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(model.state, .ready)
        XCTAssertEqual(model.actionReason, "连续刷屏")
        XCTAssertEqual(model.deadline, "2026-12-06T08:00:00Z")
        let facts = try XCTUnwrap(model.actionFacts)
        XCTAssertEqual(facts.type, "TIMEOUT")
        XCTAssertEqual(facts.status, "ACTIVE")
        XCTAssertEqual(facts.reasonCode, "SPAM")
        XCTAssertEqual(facts.scopeType, "CHANNEL")
        XCTAssertEqual(facts.scopeID, "9012")
        XCTAssertEqual(facts.startsAt, "2026-11-29T08:00:00Z")
        XCTAssertEqual(facts.expiresAt, "2026-11-29T09:00:00Z")
        XCTAssertEqual(facts.durationSeconds, 3600)
        XCTAssertTrue(model.canSubmit)
        XCTAssertFalse(model.canWithdraw)
        XCTAssertEqual(wire.requests.count, 1)
    }

    func testSubmitIsPostJSONWithExactBodyThenReadsTheAppealByID() async throws {
        let wire = K60AppealWire(), store = K60AppealStore()
        let model = try flow(wire, store)
        await model.activate()
        XCTAssertTrue(model.prepare(.submit, text: "我在发集合位置，不是刷屏"))
        await model.confirm()
        let request = try XCTUnwrap(posts(wire).first)
        XCTAssertEqual(request.url?.path, "/api/im/appeals")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["guild_kind", "guild_id", "action_id", "reason_code", "reason_text", "submit_request_id"])
        XCTAssertEqual((sent["guild_kind"] as? NSNumber)?.intValue, 1)
        XCTAssertEqual(sent["guild_id"] as? String, "42")
        XCTAssertEqual(sent["action_id"] as? String, "51")
        XCTAssertEqual(sent["reason_code"] as? String, "MISJUDGE")
        XCTAssertEqual(sent["reason_text"] as? String, "我在发集合位置，不是刷屏")
        XCTAssertNotNil(UUID(uuidString: (sent["submit_request_id"] as? String) ?? ""))
        let reread = try XCTUnwrap(wire.requests.last(where: { $0.url?.path == "/api/im/appeals/61" }))
        XCTAssertEqual(reread.httpMethod, "GET")
        XCTAssertNil(reread.url?.query)
        XCTAssertNil(reread.httpBody)
        XCTAssertEqual(model.state, .applied)
        XCTAssertFalse(model.hasPending)
        XCTAssertTrue(store.rows.isEmpty)
        XCTAssertEqual(model.appealStatus, "PENDING")
    }

    func testAppealReadDecodesReasonTimesEvidenceAndTimeline() async throws {
        let wire = K60AppealWire(), store = K60AppealStore()
        wire.existingAppeal = "61"
        let model = try flow(wire, store)
        await model.activate()
        XCTAssertEqual(wire.requests.map { $0.url?.path ?? "" }, ["/api/im/moderation/me", "/api/im/appeals/61"])
        XCTAssertEqual(model.state, .ready)
        XCTAssertEqual(model.appealStatus, "PENDING")
        let details = try XCTUnwrap(model.appealDetails)
        XCTAssertEqual(details.reason, "我在发集合位置，不是刷屏")
        XCTAssertEqual(details.submittedAt, "2026-11-29T08:10:00Z")
        XCTAssertEqual(details.dueAt, "2026-12-01T08:10:00Z")
        XCTAssertNil(details.withdrawnAt)
        XCTAssertEqual(details.evidenceCount, 1)
        XCTAssertEqual(details.evidence.map(\.text), ["我在发集合位置，不是刷屏"])
        XCTAssertEqual(details.timeline.map(\.event), ["APPEAL_SUBMITTED"])
        XCTAssertFalse(model.canSubmit)
        XCTAssertTrue(model.canSupplement)
        XCTAssertTrue(model.canWithdraw)
    }

    func testEvidenceIsPostJSONToTheAppealWithRequestIDAndEvidenceJSON() async throws {
        let wire = K60AppealWire(), store = K60AppealStore()
        wire.existingAppeal = "61"
        let model = try flow(wire, store)
        await model.activate()
        XCTAssertTrue(model.prepare(.evidence, text: "补充：集合截图已发群公告"))
        await model.confirm()
        let request = try XCTUnwrap(posts(wire).first)
        XCTAssertEqual(request.url?.path, "/api/im/appeals/61/evidence")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "evidence_json"])
        let evidence = try XCTUnwrap(sent["evidence_json"] as? [String: String])
        XCTAssertEqual(evidence, ["text": "补充：集合截图已发群公告"])
        XCTAssertEqual(model.state, .applied)
        XCTAssertEqual(model.appealDetails?.evidence.last?.text, "补充：集合截图已发群公告")
    }

    func testWithdrawIsPostJSONToTheAppealWithRequestIDAndReason() async throws {
        let wire = K60AppealWire(), store = K60AppealStore()
        wire.existingAppeal = "61"
        let model = try flow(wire, store)
        await model.activate()
        XCTAssertTrue(model.prepare(.withdraw, text: "已和管理员沟通"))
        await model.confirm()
        let request = try XCTUnwrap(posts(wire).first)
        XCTAssertEqual(request.url?.path, "/api/im/appeals/61/withdraw")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "reason"])
        XCTAssertEqual(sent["reason"] as? String, "已和管理员沟通")
        XCTAssertEqual(model.appealStatus, "WITHDRAWN")
        XCTAssertEqual(model.appealDetails?.withdrawnAt, "2026-11-29T08:30:00Z")
        XCTAssertFalse(model.canWithdraw)
    }
}

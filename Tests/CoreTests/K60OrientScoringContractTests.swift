import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the orient scoring writes and reads (receipt `docs/release/receipts/k60-contracts-c-r3.md`):
/// `api/orient/scoring/appeal`, `.../dispute`, `.../receipt`, `.../session/{id}/sync|settle|recovery|leaderboard`.
/// Drives the real `OrientSessionService` (c6), `OrientScoreSettlementWriter` and `MemberGapService` through a
/// recording transport. MP pages `subpackageMember/orient-score`, `pages/play` (同行者榜). Score settle is points/XP, not money.
@MainActor final class K60OrientScoringContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        /// When set, the sync reply echoes the request's form `idempotencyKey` in place of `KEY`.
        var syncTemplate: String?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let last = request.url?.lastPathComponent ?? ""
            if last == "sync", let syncTemplate {
                let key = Recorder.form(request.httpBody)["idempotencyKey"] ?? ""
                let body = "{\"code\":200,\"msg\":\"ok\",\"data\":" + syncTemplate.replacingOccurrences(of: "KEY", with: key) + "}"
                return (Data(body.utf8), 200)
            }
            return (replies[last] ?? Data(), 200)
        }
        static func form(_ body: Data?) -> [String: String] {
            let text = String(decoding: body ?? Data(), as: UTF8.self)
            var out: [String: String] = [:]
            for pair in text.split(separator: "&") {
                let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
                guard let key = parts.first else { continue }
                let raw = parts.count > 1 ? parts[1] : ""
                out[key] = raw.removingPercentEncoding ?? raw
            }
            return out
        }
    }

    @MainActor private final class MemoryJournal: OrientScoreSettlementJournal {
        var slot: OrientScoreSettlementSlot?
        init(_ slot: OrientScoreSettlementSlot?) { self.slot = slot }
        func load() throws -> OrientScoreSettlementSlot? { slot }
        func store(_ slot: OrientScoreSettlementSlot) throws { self.slot = slot }
        func remove() throws { slot = nil }
    }

    private let base = URL(string: "https://orient.test/")!
    private let token = "test-token"
    private let finishedView = #"{"sessionId":402,"topicId":12,"activityId":0,"phase":"FINISHED","status":1,"configVersion":3,"startedAt":1764380000000,"elapsedMs":2520000,"serverNow":1764383000000}"#
    private let scoreJSON = #"{"sessionId":402,"topicId":12,"activityId":0,"status":1,"totalCenti":128550,"byDimension":{"TASK":130000,"PUZZLE":0,"BONUS":0,"PENALTY":-1450,"ADJUSTMENT":0},"timeline":[],"settlement":null,"appeals":[],"disputes":[],"pendingReviewCount":0}"#

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func service(_ t: Recorder) throws -> OrientSessionService {
        OrientSessionService(configuration: try APIConfiguration(baseURL: base), transport: t, contract: .currentC6)
    }

    private func scope() throws -> OrientSessionScope { try OrientSessionScope(topicID: 12, productType: 1) }

    private func pending(_ operation: OrientSessionOperation, key: String) throws -> OrientSessionPending {
        try OrientSessionPending(owner: try OrientSessionRecoveryOwner(namespace: "k60-orient", accountID: 7, role: "player"),
                                 scope: try scope(), key: key, operation: operation)
    }

    private func writer(_ t: Recorder, journal: MemoryJournal? = nil) throws -> OrientScoreSettlementWriter {
        let score = try JSONDecoder().decode(OrientSessionScore.self, from: Data(scoreJSON.utf8))
        return try OrientScoreSettlementWriter(configuration: try APIConfiguration(baseURL: base), transport: t, token: { "test-token" },
                                               ownerNamespace: "k60-orient", accountID: 7, role: "player", score: score, journal: journal)
    }

    private func formFields(_ request: URLRequest) -> [String: String] { Recorder.form(request.httpBody) }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first { $0.name == key }?.value
    }

    private func isForm(_ request: URLRequest) -> Bool {
        (request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("application/x-www-form-urlencoded")
    }

    // MARK: api/orient/scoring/appeal

    func testAppealIsPostFormWithSessionEntryNodeReasonKeyAndDecodesRecord() async throws {
        let t = Recorder()
        t.replies["appeal"] = envelope(#"{"id":31,"sessionId":402,"memberId":7,"entryId":77,"nodeId":5,"reason":"打卡点已到但未计分","status":0,"idempotencyKey":"k60-appeal-01","resolutionNote":null}"#)
        let op = try pending(.appeal(sessionID: 402, entryID: 77, nodeID: 5, reason: "打卡点已到但未计分"), key: "k60-appeal-01")
        let receipt = try await service(t).write(op, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/appeal")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(isForm(request))
        let fields = formFields(request)
        XCTAssertEqual(Set(fields.keys), ["sessionId", "entryId", "nodeId", "reason", "idempotencyKey"])
        XCTAssertEqual(fields["sessionId"], "402")
        XCTAssertEqual(fields["entryId"], "77")
        XCTAssertEqual(fields["nodeId"], "5")
        XCTAssertEqual(fields["reason"], "打卡点已到但未计分")
        XCTAssertEqual(fields["idempotencyKey"], "k60-appeal-01")
        guard case .review(let value) = receipt else { return XCTFail("expected review receipt") }
        XCTAssertEqual(value.record.id, 31)
        XCTAssertEqual(value.record.sessionID, 402)
        XCTAssertEqual(value.record.entryID, 77)
        XCTAssertEqual(value.record.nodeID, 5)
        XCTAssertEqual(value.record.state, "PENDING")
        XCTAssertNil(value.record.resolutionNote)
        XCTAssertNil(value.kind)
    }

    func testMemberGapAppealIsPostJSONWithSessionNodeEntryReason() async throws {
        let t = Recorder()
        t.replies["appeal"] = envelope(#"{"id":32,"sessionId":402,"memberId":7,"nodeId":5,"entryId":77,"reason":"漏记任务","status":0,"idempotencyKey":"srv-key-32"}"#)
        let gap = MemberGapService(baseURL: base, token: { "test-token" }, transport: t)
        let reply = await gap.submitOrientAppeal(sessionID: 402, nodeID: 5, entryID: "77", reason: "漏记任务")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/appeal")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["sessionId", "nodeId", "entryId", "reason"])
        XCTAssertEqual(body["sessionId"] as? Int, 402)
        XCTAssertEqual(body["nodeId"] as? Int, 5)
        XCTAssertEqual(body["entryId"] as? String, "77")
        XCTAssertEqual(body["reason"] as? String, "漏记任务")
        XCTAssertEqual(reply.message, "ok")
        XCTAssertEqual(reply.data?["id"].integer, 32)
        XCTAssertEqual(reply.data?["status"].integer, 0)
        XCTAssertEqual(reply.data?["reason"].text, "漏记任务")
    }

    // MARK: api/orient/scoring/dispute

    func testDisputeIsPostFormWithSessionReasonKeyAndDecodesRecord() async throws {
        let t = Recorder()
        t.replies["dispute"] = envelope(#"{"id":41,"sessionId":402,"memberId":7,"reason":"终点计时有误","status":0,"idempotencyKey":"k60-dispute-01","windowDeadline":"2026-11-30 10:00:00"}"#)
        let op = try pending(.dispute(sessionID: 402, reason: "终点计时有误"), key: "k60-dispute-01")
        let receipt = try await service(t).write(op, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/dispute")
        XCTAssertTrue(isForm(request))
        let fields = formFields(request)
        XCTAssertEqual(Set(fields.keys), ["sessionId", "reason", "idempotencyKey"])
        XCTAssertEqual(fields["reason"], "终点计时有误")
        guard case .review(let value) = receipt else { return XCTFail("expected review receipt") }
        XCTAssertEqual(value.record.id, 41)
        XCTAssertNil(value.record.entryID)
        XCTAssertNil(value.record.nodeID)
        XCTAssertEqual(value.record.reason, "终点计时有误")
        XCTAssertEqual(value.record.windowDeadline, .string("2026-11-30 10:00:00"))
    }

    // MARK: api/orient/scoring/receipt

    func testReviewReceiptIsGetWithKindSessionKeyAndDecodesWrappedRecord() async throws {
        let t = Recorder()
        t.replies["receipt"] = envelope(#"{"state":"ACCEPTED","kind":"DISPUTE","idempotencyKey":"k60-dispute-01","record":{"id":41,"sessionId":402,"memberId":7,"reason":"终点计时有误","status":1,"idempotencyKey":"k60-dispute-01","resolutionEntryId":901,"resolutionNote":"已补记终点"}}"#)
        let op = try pending(.dispute(sessionID: 402, reason: "终点计时有误"), key: "k60-dispute-01")
        let receipt = try await service(t).scoringReviewReceipt(op, token: token)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/receipt")
        XCTAssertEqual(queryNames(request), ["kind", "sessionId", "idempotencyKey"])
        XCTAssertEqual(queryValue(request, "kind"), "DISPUTE")
        XCTAssertEqual(queryValue(request, "sessionId"), "402")
        XCTAssertNil(request.httpBody)
        guard case .review(let value) = receipt else { return XCTFail("expected review receipt") }
        XCTAssertEqual(value.kind, .dispute)
        XCTAssertEqual(value.record.state, "ACCEPTED")
        XCTAssertEqual(value.record.resolutionEntryID, 901)
        XCTAssertEqual(value.record.resolutionNote, "已补记终点")
    }

    func testSettlementWriterRecoverReadsSettleReceiptAfterSessionView() async throws {
        let t = Recorder()
        t.replies["session"] = envelope(finishedView)
        t.replies["receipt"] = envelope(#"{"state":"SETTLED","settlementId":70,"sessionId":402,"totalCenti":128550,"pointsAwarded":128,"xpAwarded":20,"idempotencyKey":"k60-settle-01"}"#)
        let journal = MemoryJournal(OrientScoreSettlementSlot(kind: "SETTLE", requestID: "k60-settle-01"))
        let w = try writer(t, journal: journal)
        XCTAssertEqual(w.pendingKind, .settle)
        let outcome = await w.recover()
        XCTAssertEqual(outcome, .confirmed(.settle))
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/play/orient/session", "/api/orient/scoring/receipt"])
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(queryNames(request), ["kind", "sessionId", "idempotencyKey"])
        XCTAssertEqual(queryValue(request, "kind"), "SETTLE")
        XCTAssertEqual(queryValue(request, "idempotencyKey"), "k60-settle-01")
        XCTAssertNil(journal.slot)
        XCTAssertNil(w.pending)
    }

    // MARK: api/orient/scoring/session/{id}/sync

    func testSyncIsPostFormWithSessionKeyAndDecodesSyncReceipt() async throws {
        let t = Recorder()
        t.replies["sync"] = envelope(#"{"state":"SYNCED","kind":"SYNC","sessionId":402,"memberId":7,"idempotencyKey":"k60-sync-01","added":300,"totalCenti":128850}"#)
        let receipt = try await service(t).write(try pending(.sync(sessionID: 402), key: "k60-sync-01"), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402/sync")
        XCTAssertTrue(isForm(request))
        XCTAssertEqual(Set(formFields(request).keys), ["sessionId", "idempotencyKey"])
        guard case .sync(let value) = receipt else { return XCTFail("expected sync receipt") }
        XCTAssertEqual(value.sessionID, 402)
        XCTAssertEqual(value.memberID, 7)
        XCTAssertEqual(value.idempotencyKey, "k60-sync-01")
        XCTAssertEqual(value.added, 300)
        XCTAssertEqual(value.totalCenti, 128850)
    }

    func testSettlementWriterSyncSendsItsLockedKeyAndConfirms() async throws {
        let t = Recorder()
        t.syncTemplate = #"{"state":"SYNCED","kind":"SYNC","sessionId":402,"memberId":7,"idempotencyKey":"KEY","added":0,"totalCenti":128550}"#
        let journal = MemoryJournal(nil)
        let w = try writer(t, journal: journal)
        let outcome = await w.write(.sync)
        XCTAssertEqual(outcome, .confirmed(.sync))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402/sync")
        let fields = formFields(request)
        XCTAssertEqual(Set(fields.keys), ["sessionId", "idempotencyKey"])
        XCTAssertEqual(fields["sessionId"], "402")
        XCTAssertTrue((fields["idempotencyKey"] ?? "").hasPrefix("os-"))
        XCTAssertNil(journal.slot)
    }

    // MARK: api/orient/scoring/session/{id}/settle

    func testSettleIsPostFormWithSessionKeyAndDecodesSettlement() async throws {
        let t = Recorder()
        t.replies["settle"] = envelope(#"{"state":"SETTLED","settlementId":70,"sessionId":402,"totalCenti":128550,"pointsAwarded":128,"xpAwarded":20,"idempotencyKey":"k60-settle-01"}"#)
        let receipt = try await service(t).write(try pending(.settle(sessionID: 402), key: "k60-settle-01"), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402/settle")
        XCTAssertTrue(isForm(request))
        XCTAssertEqual(formFields(request), ["sessionId": "402", "idempotencyKey": "k60-settle-01"])
        guard case .settlement(let value) = receipt else { return XCTFail("expected settlement") }
        XCTAssertEqual(value.state, "SETTLED")
        XCTAssertEqual(value.settlementID, 70)
        XCTAssertEqual(value.totalCenti, 128550)
        XCTAssertEqual(value.pointsAwarded, 128)
        XCTAssertEqual(value.xpAwarded, 20)
    }

    func testSettlementWriterSettleConfirmsOnMatchingSession() async throws {
        let t = Recorder()
        t.replies["settle"] = envelope(#"{"state":"SETTLED","settlementId":70,"sessionId":402,"totalCenti":128550,"pointsAwarded":128,"xpAwarded":20,"idempotencyKey":"srv-settle-70"}"#)
        let w = try writer(t)
        let outcome = await w.write(.settle)
        XCTAssertEqual(outcome, .confirmed(.settle))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402/settle")
        XCTAssertEqual(Set(formFields(request).keys), ["sessionId", "idempotencyKey"])
    }

    // MARK: api/orient/scoring/session/{id}/recovery

    func testRecoveryIsPostFormWithKindOnlyAndDecodesReviewRow() async throws {
        let t = Recorder()
        t.replies["recovery"] = envelope(#"{"id":91,"sessionId":402,"memberId":7,"kind":"SETTLE","status":0,"resolutionNote":null}"#)
        XCTAssertEqual(OrientSessionService.recoveryPath, "api/orient/scoring/session/{}/recovery")
        let value = try await service(t).scoreRecovery(sessionID: 402, kind: "SETTLE", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402/recovery")
        XCTAssertTrue(isForm(request))
        XCTAssertEqual(formFields(request), ["kind": "SETTLE"])
        guard case .object(let row) = value else { return XCTFail("expected object") }
        XCTAssertEqual(row["id"], .integer(91))
        XCTAssertEqual(row["sessionId"], .integer(402))
        XCTAssertEqual(row["kind"], .string("SETTLE"))
        XCTAssertEqual(row["status"], .integer(0))
    }

    func testSettlementWriterManualReviewSendsKindForUnkeyedRow() async throws {
        let t = Recorder()
        t.replies["recovery"] = envelope(#"{"id":91,"sessionId":402,"memberId":7,"kind":"SETTLE","status":0}"#)
        let w = try writer(t, journal: MemoryJournal(OrientScoreSettlementSlot(kind: "SETTLE", requestID: nil)))
        XCTAssertTrue(w.needsManualReview)
        let outcome = await w.requestManualReview()
        XCTAssertEqual(outcome, .confirmed(.settle))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402/recovery")
        XCTAssertEqual(String(decoding: request.httpBody ?? Data(), as: UTF8.self), "kind=SETTLE")
    }

    // MARK: api/orient/scoring/session/{id}/leaderboard

    func testLeaderboardIsGetBySessionAndDecodesRowsAndMe() async throws {
        let t = Recorder()
        t.replies["leaderboard"] = envelope(#"{"sessionId":402,"mode":"SCORE","list":[{"rowKey":1,"rank":1,"scoreCenti":150000,"elapsedMs":2400000,"reachedEnding":true,"mine":false},{"rowKey":2,"rank":2,"scoreCenti":128550,"elapsedMs":2520000,"reachedEnding":true,"mine":true}],"me":{"rowKey":2,"rank":2,"scoreCenti":128550,"elapsedMs":2520000,"reachedEnding":true,"mine":true}}"#)
        let board = try await service(t).leaderboard(sessionID: 402, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402/leaderboard")
        XCTAssertEqual(queryNames(request), [])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(board.sessionID, 402)
        XCTAssertEqual(board.mode, .score)
        XCTAssertEqual(board.list.count, 2)
        XCTAssertEqual(board.list[0].rowKey, "1")
        XCTAssertEqual(board.list[0].scoreCenti, 150000)
        XCTAssertEqual(board.me?.rank, 2)
        XCTAssertEqual(board.me?.elapsedMs, 2520000)
        let rows = PlayOrientBoardRow.rows(board)
        XCTAssertEqual(rows.me?.elapsed, "42:00")
        XCTAssertEqual(rows.list.first?.reachedEnding, true)
    }
}

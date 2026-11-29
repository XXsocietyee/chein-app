import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the audit domain (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 11):
/// the author content audit timeline + appeal (`subpackageA/pages/myproject`, `utils/audit-timeline.js`), the
/// original-run guard appeal (`pages/play/utils/guard-appeal.js`) and the club share-edition empty reason
/// (`pages/club/utils/edition-empty-reason.js`). Drives the real `PlayerGapService` / `PlayGuardAppealFlow`
/// through a recording transport. Synthetic hosts and tokens only.
@MainActor final class K60AuditAppealContractTests: XCTestCase {
    private final class AuditRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func auditService(_ t: AuditRecorder) -> PlayerGapService {
        PlayerGapService(baseURL: URL(string: "https://audit.example.test/")!, accountID: 2, token: { "synthetic-audit-token" }, transport: t)
    }

    private func auditQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var out: [String: String] = [:]
        for item in parts.queryItems ?? [] { out[item.name] = item.value ?? "" }
        return out
    }

    private func auditBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func auditTarget() throws -> CreatorAuditTarget {
        try XCTUnwrap(CreatorAuditTarget(bizType: "TOPIC", bizID: "5012"))
    }

    // MARK: content audit

    func testAuditTimelineIsGetWithBizTypeAndBizIDAndDecodesRoundsProblemsAndAppeal() async throws {
        let t = AuditRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":{"rounds":[{"kind":"SUBMIT","timeline":[{"id":11,"action":"SUBMIT","createTime":"2026-11-20 10:00:00"},{"id":12,"action":"REJECT","reasonLabels":["图片违规"," 文案夸大 "],"reasonText":"封面含二维码","createTime":"2026-11-21 09:30:00"},{"id":13,"action":"ESCALATE"}],"problems":[{"id":31,"itemType":"NODE","itemId":88,"reasonText":"第2站图片含联系方式"}]}],"appeal":{"state":"REVIEWING"},"canAppeal":false}}"#]
        let target = try auditTarget()
        let reply = await auditService(t).auditTimeline(target)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/audit/timeline")
        XCTAssertEqual(auditQuery(request), ["bizType": "TOPIC", "bizId": "5012"])
        XCTAssertNil(request.httpBody)
        let data = try XCTUnwrap(reply.data)
        let timeline = CreatorAuditTimeline(data)
        XCTAssertEqual(timeline.rows.map(\.id), ["0-11", "0-12", "0-problem-31"])
        XCTAssertEqual(timeline.rows[1].action, "REJECT")
        XCTAssertEqual(timeline.rows[1].detail, "图片违规、文案夸大 · 封面含二维码 · 2026-11-21 09:30:00")
        XCTAssertNil(timeline.rows[2].action)
        XCTAssertEqual(timeline.rows[2].problemItemType, "NODE")
        XCTAssertEqual(timeline.rows[2].problemItemID, "88")
        XCTAssertEqual(timeline.appealState, "REVIEWING")
        XCTAssertFalse(timeline.canAppeal)
    }

    func testAuditAppealIsPostJSONWithFrozenCommandAndDedupedAttachments() async throws {
        let t = AuditRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":{"appealId":"701","taskId":"702","state":"SUBMITTED"}}"#]
        let command = CreatorAuditAppealCommand(requestID: "appeal-0123456789abcdef", target: try auditTarget(),
                                                reason: "二维码是场馆官方导览，不是联系方式",
                                                attachments: [" https://img.test/a1.jpg ", "https://img.test/a1.jpg", ""])
        let reply = await auditService(t).submitAuditAppeal(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/audit/appeal")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try auditBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "bizType", "bizId", "reason", "attachments"])
        XCTAssertEqual(body["requestId"] as? String, "appeal-0123456789abcdef")
        XCTAssertEqual(body["bizType"] as? String, "TOPIC")
        XCTAssertEqual(body["bizId"] as? String, "5012")
        XCTAssertEqual(body["attachments"] as? [String], ["https://img.test/a1.jpg"])
        XCTAssertEqual(reply.data?["appealId"].text, "701")
        XCTAssertEqual(reply.data?["state"].text, "SUBMITTED")
    }

    func testAuditAppealReceiptIsGetWithBizTypeBizIDRequestIDAndConfirmsOnlyTheSameIntent() async throws {
        let t = AuditRecorder()
        t.replies = [#"{"code":200,"data":{"state":"FOUND","appealId":"701","taskId":"702","appealState":"SUBMITTED","intent":{"version":1,"memberId":"2","bizType":"TOPIC","bizId":"5012","requestId":"appeal-0123456789abcdef","reason":"二维码是场馆官方导览，不是联系方式","evidence":null,"attachments":["https://img.test/a1.jpg"]}}}"#]
        let command = CreatorAuditAppealCommand(requestID: "appeal-0123456789abcdef", target: try auditTarget(),
                                                reason: "二维码是场馆官方导览，不是联系方式", attachments: ["https://img.test/a1.jpg"])
        let reply = await auditService(t).auditAppealReceipt(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/audit/appeal/receipt")
        XCTAssertEqual(auditQuery(request), ["bizType": "TOPIC", "bizId": "5012", "requestId": "appeal-0123456789abcdef"])
        let data = try XCTUnwrap(reply.data)
        let confirmed = try XCTUnwrap(command.confirmedAppealID(in: data, owner: 2))
        XCTAssertEqual(confirmed.appealID, "701")
        XCTAssertEqual(confirmed.appealState, "SUBMITTED")
        XCTAssertNil(command.confirmedAppealID(in: data, owner: 3))
    }

    // MARK: original-run guard appeal

    private func guardFlow(_ t: AuditRecorder) throws -> PlayGuardAppealFlow {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "k60-guard-" + UUID().uuidString))
        return try XCTUnwrap(PlayGuardAppealFlow(service: auditService(t), store: PlayCreatorTailDefaultsStore(defaults: defaults),
                                                 session: "route-3301", keyFactory: { "ga-req-0001" }))
    }

    private func guardReference() throws -> PlayGuardAppealReference {
        try XCTUnwrap(PlayGuardAppealReference(guardLogID: "9001", routeSessionID: "3301", nodeID: 12, arrivalRequestID: "arr-3301-12"))
    }

    func testGuardReferenceIsGetWithGuardLogIDAndArrivalRequestIDAndDecodesEligibility() async throws {
        let t = AuditRecorder()
        t.replies = [#"{"code":200,"data":{"guardOrigin":{"guardLogId":9001,"routeSessionId":"3301"},"canSubmit":true,"originalRunActive":false}}"#]
        let flow = try guardFlow(t)
        flow.reference(try guardReference())
        await flow.read()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/audit/guard/reference")
        XCTAssertEqual(auditQuery(request), ["guardLogId": "9001", "arrivalRequestId": "arr-3301-12"])
        let entry = try XCTUnwrap(flow.entry)
        XCTAssertEqual(entry.eligibility?.canSubmit, true)
        XCTAssertEqual(entry.eligibility?.originalRunActive, false)
        XCTAssertEqual(entry.note, .canSubmit)
        XCTAssertTrue(flow.canSubmit)
    }

    func testGuardAppealIsPostJSONWithNullEvidenceThenReceiptIsGetWithGuardLogIDAndRequestID() async throws {
        let t = AuditRecorder()
        t.replies = [
            #"{"code":200,"data":{"guardOrigin":{"guardLogId":"9001","routeSessionId":"3301"},"canSubmit":true,"originalRunActive":false}}"#,
            #"{"code":200,"msg":"操作成功","data":{"appealId":"5","taskId":"6","state":"SUBMITTED"}}"#,
            #"{"code":200,"data":{"state":"FOUND","appealState":"REVIEWING","canReverify":false,"decisionReason":null,"intent":{"requestId":"ga-req-0001","memberId":"2","bizId":"9001","reason":"定位漂移，我确实到达了第12站","evidence":null,"attachments":[],"guardReference":{"guardLogId":"9001","arrivalRequestId":"arr-3301-12"}}}}"#
        ]
        let flow = try guardFlow(t)
        flow.reference(try guardReference())
        await flow.read()
        await flow.submit(reason: "  定位漂移，我确实到达了第12站  ")
        XCTAssertEqual(t.requests.count, 3)
        let post = t.requests[1]
        XCTAssertEqual(post.httpMethod, "POST")
        XCTAssertEqual(post.url?.path, "/api/audit/guard/appeal")
        let body = try auditBody(post)
        XCTAssertEqual(Set(body.keys), ["guardLogId", "arrivalRequestId", "requestId", "reason", "evidence", "attachments"])
        XCTAssertEqual(body["guardLogId"] as? String, "9001")
        XCTAssertEqual(body["arrivalRequestId"] as? String, "arr-3301-12")
        XCTAssertEqual(body["requestId"] as? String, "ga-req-0001")
        XCTAssertEqual(body["reason"] as? String, "定位漂移，我确实到达了第12站")
        XCTAssertTrue(body["evidence"] is NSNull)
        XCTAssertEqual((body["attachments"] as? [Any])?.count, 0)
        let receipt = t.requests[2]
        XCTAssertEqual(receipt.httpMethod, "GET")
        XCTAssertEqual(receipt.url?.path, "/api/audit/guard/appeal/receipt")
        XCTAssertEqual(auditQuery(receipt), ["guardLogId": "9001", "requestId": "ga-req-0001"])
        let entry = try XCTUnwrap(flow.entry)
        XCTAssertEqual(entry.state, .found)
        XCTAssertEqual(entry.note, .submitted)
        XCTAssertEqual(entry.result?.appealState, "REVIEWING")
        XCTAssertEqual(entry.result?.canReverify, false)
        XCTAssertNil(entry.result?.decisionReason)
    }

    // MARK: club share editions

    func testEditionEmptyReasonIsPostJSONWithClubIDAndDecodesReasonCode() async throws {
        let t = AuditRecorder()
        t.replies = [#"{"code":200,"data":{"clubId":88,"reasonCode":"UNDERTAKEN_NOT_ON_SALE"}}"#]
        let reason = await auditService(t).editionEmptyReason(clubID: 88)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club-compensation/editions/empty-reason")
        let body = try auditBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId"])
        XCTAssertEqual(body["clubId"] as? Int, 88)
        XCTAssertEqual(reason, .undertakenNotOnSale)
        XCTAssertEqual(reason?.offersRetry, false)
    }

    func testEditionEmptyReasonForAnotherClubIsNotShown() async throws {
        let t = AuditRecorder()
        t.replies = [#"{"code":200,"data":{"clubId":89,"reasonCode":"NO_PERMISSION"}}"#]
        let reason = await auditService(t).editionEmptyReason(clubID: 88)
        XCTAssertEqual(t.requests.first?.url?.path, "/api/club-compensation/editions/empty-reason")
        XCTAssertNil(reason)
    }
}

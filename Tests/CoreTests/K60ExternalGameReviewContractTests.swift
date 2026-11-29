import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for external-game review and reports (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 10).
/// Drives `ExternalGameReviewClient` through a recording transport: signing key, own submissions, submit, cancel,
/// resubmit and player reports. Monetization is always NONE; no order is sent here.
final class K60ExternalGameReviewContractTests: XCTestCase {
    private final class ReviewRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func reviewClient(_ t: ReviewRecorder) throws -> ExternalGameReviewClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://example.test/")!)
        return ExternalGameReviewClient(configuration: configuration, transport: t, nowMillis: { 1_700_000_000_000 }, entropy: { "k60abcd1" })
    }

    private func reviewQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func reviewJSON(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func reviewEnvelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }

    private let reviewSubmissionJSON = #"{"submissionId":"41","gameId":"rpg.one","version":"1.3.0","name":"Lantern Riddles","status":"PENDING","rejectReason":null,"canCancel":true,"canResubmit":false,"reviewDueAt":"2026-12-02 12:00:00"}"#

    private let reviewArchive = Data(#"{"manifest":{"id":"rpg.one","version":"1.3.0"},"files":{"index.html":"<html></html>"}}"#.utf8)

    func testSigningKeyIsGetWithoutQueryAndDecodesKeyAlgorithmAndRawKey() async throws {
        let t = ReviewRecorder()
        let raw = Data(repeating: 7, count: 32)
        t.replies = [reviewEnvelope("{\"keyId\":\"k-2026-11\",\"algorithm\":\"Ed25519\",\"configured\":true,\"publicKeyRaw\":\"\(raw.base64EncodedString())\"}")]
        let c = try reviewClient(t)
        let key = await c.signingKey(token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/external-game/signing-key")
        XCTAssertNil(request.url?.query)
        let value = try XCTUnwrap(key)
        XCTAssertEqual(value.keyID, "k-2026-11")
        XCTAssertEqual(value.algorithm, "Ed25519")
        XCTAssertTrue(value.configured)
        XCTAssertEqual(value.publicKeyRaw, raw)
    }

    func testSubmissionsMineIsGetWithLimitAndDecodesStatusAndActions() async throws {
        let t = ReviewRecorder()
        t.replies = [reviewEnvelope("{\"items\":[" + reviewSubmissionJSON + ",{\"submissionId\":\"39\",\"gameId\":\"maze.two\",\"version\":\"0.9.0\",\"name\":\"Alley Maze\",\"status\":\"REJECTED\",\"rejectReason\":\"Uses a blocked domain\",\"canCancel\":false,\"canResubmit\":true}],\"hasMore\":false}")]
        let c = try reviewClient(t)
        let rows = await c.submissions(token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/external-game/submissions/mine")
        XCTAssertEqual(reviewQueryNames(request), ["limit"])
        let items = try XCTUnwrap(rows)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].submissionID, "41")
        XCTAssertEqual(items[0].status, .pending)
        XCTAssertTrue(items[0].canCancel)
        XCTAssertFalse(items[0].canResubmit)
        XCTAssertEqual(items[0].reviewDueAt, "2026-12-02 12:00:00")
        XCTAssertEqual(items[1].status, .rejected)
        XCTAssertEqual(items[1].rejectReason, "Uses a blocked domain")
        XCTAssertTrue(items[1].canResubmit)
        XCTAssertNil(items[1].reviewDueAt)
    }

    func testSubmissionsIsPostMultipartWithRequestIDMonetizationArchiveAndDecodesSubmission() async throws {
        let t = ReviewRecorder()
        t.replies = [reviewEnvelope(reviewSubmissionJSON)]
        let c = try reviewClient(t)
        let outcome = await c.submit(archive: reviewArchive, token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/external-game/submissions")
        let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary=cyext-"))
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"requestId\""))
        XCTAssertTrue(body.contains("name=\"monetization\"\r\n\r\nNONE\r\n"))
        XCTAssertTrue(body.contains("name=\"archive\"; filename=\"game.questify-game.json\""))
        guard case .confirmed(let fact, let requestID) = outcome else { return XCTFail("expected a confirmed submission") }
        XCTAssertTrue(requestID.hasPrefix("extsub-"))
        XCTAssertTrue(body.contains(requestID))
        XCTAssertEqual(fact.submissionID, "41")
        XCTAssertEqual(fact.gameID, "rpg.one")
        XCTAssertEqual(fact.version, "1.3.0")
        XCTAssertEqual(fact.status, .pending)
    }

    func testSubmissionCancelIsPostJSONWithRequestIDOnlyAndDecodesCancelled() async throws {
        let t = ReviewRecorder()
        t.replies = [reviewEnvelope(#"{"submissionId":"41","gameId":"rpg.one","version":"1.3.0","name":"Lantern Riddles","status":"CANCELLED","canCancel":false,"canResubmit":true}"#)]
        let c = try reviewClient(t)
        let outcome = await c.cancel(submissionID: "41", token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/external-game/submissions/41/cancel")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try reviewJSON(request)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        guard case .confirmed(let fact, let requestID) = outcome else { return XCTFail("expected a confirmed cancel") }
        XCTAssertEqual(body["requestId"] as? String, requestID)
        XCTAssertTrue(requestID.hasPrefix("extcan-"))
        XCTAssertEqual(fact.status, .cancelled)
        XCTAssertTrue(fact.canResubmit)
    }

    func testSubmissionResubmitIsPostMultipartOnIDPathAndDecodesPending() async throws {
        let t = ReviewRecorder()
        t.replies = [reviewEnvelope(#"{"submissionId":"39","gameId":"maze.two","version":"0.9.1","name":"Alley Maze","status":"PENDING","canCancel":true,"canResubmit":false}"#)]
        let c = try reviewClient(t)
        let outcome = await c.resubmit(submissionID: "39", archive: reviewArchive, token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/external-game/submissions/39/resubmit")
        let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"monetization\"\r\n\r\nNONE\r\n"))
        guard case .confirmed(let fact, _) = outcome else { return XCTFail("expected a confirmed resubmit") }
        XCTAssertEqual(fact.submissionID, "39")
        XCTAssertEqual(fact.version, "0.9.1")
        XCTAssertEqual(fact.status, .pending)
    }

    func testReportsIsPostJSONWithGameReasonBlockedVersionShaDetailAndDecodesReportID() async throws {
        let t = ReviewRecorder()
        let sha = String(repeating: "b", count: 64)
        t.replies = [reviewEnvelope("{\"reportId\":\"r-77\",\"knownToCatalog\":true}")]
        let draft = ExternalGameReportDraft(gameID: "rpg.one", version: "1.3.0", sha256: sha, reasonCode: "BROKEN",
                                            detail: "Stuck on the third lantern", blocked: true)
        let c = try reviewClient(t)
        let outcome = await c.report(draft, token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/external-game/reports")
        let body = try reviewJSON(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "gameId", "reasonCode", "blocked", "version", "sha256", "detail"])
        XCTAssertEqual(body["gameId"] as? String, "rpg.one")
        XCTAssertEqual(body["reasonCode"] as? String, "BROKEN")
        XCTAssertEqual(body["blocked"] as? Bool, true)
        XCTAssertEqual(body["sha256"] as? String, sha)
        XCTAssertEqual(body["detail"] as? String, "Stuck on the third lantern")
        guard case .confirmed(let reportID, let known, let requestID) = outcome else { return XCTFail("expected a confirmed report") }
        XCTAssertEqual(reportID, "r-77")
        XCTAssertTrue(known)
        XCTAssertEqual(body["requestId"] as? String, requestID)
        XCTAssertTrue(requestID.hasPrefix("extrep-"))
    }
}

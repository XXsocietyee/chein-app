import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the orient safety and task routes (receipt `docs/release/receipts/k60-contracts-c-r3.md`):
/// `api/orient/safety/check`, `api/orient/task/state`, `api/orient/task/alternative{,/submit,/receipt}`.
/// Drives the real `PlayerContentGapService`, `OrientSessionService` (c6) and `PlayerGapService` through a recording
/// transport. MP pages `pages/topic/index` (安全检查), `pages/play` (找不到时换个方式), editor `theme-runtime-structure`.
@MainActor final class K60OrientTaskContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies[request.url?.lastPathComponent ?? ""] ?? Data(), 200)
        }
    }

    private let base = URL(string: "https://orient-task.test/")!
    private let token = "test-token"

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func service(_ t: Recorder) throws -> OrientSessionService {
        OrientSessionService(configuration: try APIConfiguration(baseURL: base), transport: t, contract: .currentC6)
    }

    private func scope() throws -> OrientSessionScope { try OrientSessionScope(topicID: 12, productType: 1) }

    private func pending(_ operation: OrientSessionOperation, key: String) throws -> OrientSessionPending {
        try OrientSessionPending(owner: try OrientSessionRecoveryOwner(namespace: "k60-orient-task", accountID: 7, role: "player"),
                                 scope: try scope(), key: key, operation: operation)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first { $0.name == key }?.value
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: api/orient/safety/check

    func testSafetyCheckGapIsPostJSONTopicIDAndDecodesAllowed() async throws {
        let t = Recorder()
        t.replies["check"] = envelope(#"{"allowed":true,"blockers":[],"night":false,"insuranceRequired":false,"sosAvailable":true}"#)
        let gap = PlayerContentGapService(baseURL: base, token: { "test-token" }, transport: t)
        let check = await gap.checkOrientSafety(topicID: 12)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/safety/check")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId"])
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(check.decision, .proceed)
        XCTAssertEqual(check.reply.data?["allowed"].bool, true)
        XCTAssertEqual(check.reply.data?["sosAvailable"].bool, true)
        XCTAssertEqual(check.reply.data?["night"].bool, false)
        XCTAssertEqual(PlayerContentMPContract.safetyCheckPath, "api/orient/safety/check")
    }

    func testSafetyCheckSessionIsPostJSONTopicActivityAndDecodesBlockers() async throws {
        let t = Recorder()
        t.replies["check"] = envelope(#"{"allowed":false,"blockers":[{"code":"NIGHT_CLOSED","message":"夜间暂不开放"}],"night":true,"insuranceRequired":true,"sosAvailable":true}"#)
        let value = try await service(t).safety(scope: try scope(), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/safety/check")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "activityId"])
        XCTAssertEqual(body["topicId"] as? String, "12")
        XCTAssertEqual(body["activityId"] as? String, "0")
        XCTAssertFalse(value.allowed)
        XCTAssertEqual(value.blockers.count, 1)
        XCTAssertEqual(value.blockers.first?.code, "NIGHT_CLOSED")
        XCTAssertEqual(value.blockers.first?.message, "夜间暂不开放")
        XCTAssertTrue(value.night)
        XCTAssertTrue(value.insuranceRequired)
        XCTAssertTrue(value.sosAvailable)
    }

    // MARK: api/orient/task/state

    func testTaskStateIsGetWithScopeTaskInstanceAndDecodesAlternatives() async throws {
        let t = Recorder()
        t.replies["state"] = envelope(#"{"taskId":34,"completed":false,"completedVia":null,"photoPendingReview":true,"alternatives":[{"alternativeTaskType":"PHOTO","promptText":"拍下红色木门"},{"alternativeTaskType":"QUIZ","promptText":"门牌上的年份？"}]}"#)
        let value = try await service(t).taskState(scope: try scope(), taskID: 34, playInstanceID: "route:7", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/task/state")
        XCTAssertEqual(queryNames(request), ["topicId", "activityId", "taskId", "playInstanceId"])
        XCTAssertEqual(queryValue(request, "taskId"), "34")
        XCTAssertEqual(queryValue(request, "playInstanceId"), "route:7")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.taskID, 34)
        XCTAssertFalse(value.completed)
        XCTAssertTrue(value.photoPendingReview)
        XCTAssertNil(value.completedVia)
        XCTAssertEqual(value.alternatives.map(\.alternativeTaskType), [.photo, .quiz])
        XCTAssertEqual(value.alternatives.first?.promptText, "拍下红色木门")
    }

    // MARK: api/orient/task/alternative/submit

    func testAlternativeSubmitIsPostJSONWithScopeTaskEvidenceKeyAndDecodesAttempt() async throws {
        let t = Recorder()
        t.replies["submit"] = envelope(#"{"attemptId":71,"taskId":34,"alternativeTaskType":"QUIZ","outcome":"COMPLETED","completed":true,"completedVia":"QUIZ","replay":false}"#)
        let op = try pending(.alternative(sessionID: 402, taskID: 34, playInstanceID: "route:7", evidence: .quiz(answer: "1931")), key: "k60-alt-0001")
        let receipt = try await service(t).write(op, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/task/alternative/submit")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["idempotencyKey", "topicId", "activityId", "taskId", "playInstanceId", "alternativeTaskType", "answer"])
        XCTAssertEqual(body["alternativeTaskType"] as? String, "QUIZ")
        XCTAssertEqual(body["answer"] as? String, "1931")
        XCTAssertEqual(body["taskId"] as? String, "34")
        XCTAssertNil(body["sessionId"])
        guard case .alternative(let value) = receipt else { return XCTFail("expected alternative receipt") }
        XCTAssertEqual(value.attemptID, 71)
        XCTAssertEqual(value.taskID, 34)
        XCTAssertEqual(value.alternativeTaskType, .quiz)
        XCTAssertEqual(value.outcome, "COMPLETED")
        XCTAssertTrue(value.completed)
        XCTAssertEqual(value.completedVia, "QUIZ")
        XCTAssertFalse(value.replay)
    }

    // MARK: api/orient/task/alternative/receipt

    func testAlternativeReceiptIsGetWithScopeTaskInstanceKeyAfterSessionView() async throws {
        let t = Recorder()
        t.replies["session"] = envelope(#"{"sessionId":402,"topicId":12,"activityId":0,"phase":"RUNNING","status":0,"configVersion":3,"startedAt":1764380000000,"elapsedMs":42000,"serverNow":1764380042000}"#)
        t.replies["receipt"] = envelope(#"{"attemptId":72,"taskId":34,"alternativeTaskType":"PHOTO","outcome":"PENDING_REVIEW","completed":false,"completedVia":null,"replay":true}"#)
        let op = try pending(.alternative(sessionID: 402, taskID: 34, playInstanceID: "route:7", evidence: .photo(picURL: "media/k60/door.jpg")), key: "k60-alt-0002")
        let receipt = try await service(t).receipt(op, token: token)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/play/orient/session", "/api/orient/task/alternative/receipt"])
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(queryNames(request), ["topicId", "activityId", "taskId", "playInstanceId", "idempotencyKey"])
        XCTAssertEqual(queryValue(request, "idempotencyKey"), "k60-alt-0002")
        XCTAssertNil(request.httpBody)
        guard case .alternative(let value) = receipt else { return XCTFail("expected alternative receipt") }
        XCTAssertEqual(value.attemptID, 72)
        XCTAssertEqual(value.alternativeTaskType, .photo)
        XCTAssertEqual(value.outcome, "PENDING_REVIEW")
        XCTAssertFalse(value.completed)
        XCTAssertNil(value.completedVia)
        XCTAssertTrue(value.replay)
    }

    // MARK: api/orient/task/alternative (editor save)

    func testAlternativeEditorSaveIsPostJSONWithTopicTaskTypePromptEnabledAnswer() async throws {
        let t = Recorder()
        t.replies["alternative"] = envelope("null")
        let gap = PlayerGapService(baseURL: base, accountID: 7, token: { "test-token" }, transport: t)
        let row = OrientAlternativeRow(type: .quiz, on: true, prompt: "门牌上的年份？", answer: "1931")
        let reply = await gap.saveOrientAlternative(topicID: 12, taskID: 34, row: row)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/orient/task/alternative")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "taskId", "alternativeTaskType", "promptText", "enabled", "answer"])
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(body["taskId"] as? Int, 34)
        XCTAssertEqual(body["alternativeTaskType"] as? String, "QUIZ")
        XCTAssertEqual(body["promptText"] as? String, "门牌上的年份？")
        XCTAssertEqual(body["enabled"] as? Bool, true)
        XCTAssertEqual(body["answer"] as? String, "1931")
        guard case .ok(let data, let message) = reply else { return XCTFail("expected ok reply") }
        XCTAssertEqual(data, .null)
        XCTAssertEqual(message, "ok")
    }
}

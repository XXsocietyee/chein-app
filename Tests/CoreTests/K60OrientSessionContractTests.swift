import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the orienteering session lifecycle under `api/play/orient/session/*`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 18). Each test drives the real
/// `OrientSessionService` through a recording transport and pins the HTTP method, the query/form
/// parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60OrientSessionContractTests: XCTestCase {
    private final class OrientSessionRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let orientBase = URL(string: "https://play.test/")!

    private func orientService(_ t: OrientSessionRecorder, contract: OrientSessionContract = .frozen58) throws -> OrientSessionService {
        OrientSessionService(configuration: try APIConfiguration(baseURL: orientBase), transport: t, contract: contract)
    }

    private func orientEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func orientScope() throws -> OrientSessionScope { try OrientSessionScope(topicID: 12, productType: 1) }

    private func orientPending(_ operation: OrientSessionOperation) throws -> OrientSessionPending {
        let owner = try OrientSessionRecoveryOwner(namespace: "k60-orient", accountID: 2, role: "player")
        return try OrientSessionPending(owner: owner, scope: orientScope(), key: "orient-key-0001", operation: operation)
    }

    private func orientQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func orientFormFields(_ request: URLRequest) -> [String: String] {
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var fields: [String: String] = [:]
        for pair in body.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { fields[parts[0]] = parts[1].removingPercentEncoding ?? parts[1] }
        }
        return fields
    }

    private let runningView = #"{"sessionId":9,"topicId":12,"activityId":0,"phase":"RUNNING","status":0,"configVersion":3,"ackConfigVersion":3,"startedAt":1764380000000,"elapsedMs":42000,"serverNow":1764380042000,"resumed":false}"#

    func testCurrentIsGetWithTopicAndActivityAndDecodesAllSessions() async throws {
        let t = OrientSessionRecorder()
        t.reply = orientEnvelope(#"{"sessions":["# + runningView + #",{"sessionId":7,"topicId":12,"activityId":0,"phase":"FINISHED","status":1,"configVersion":2,"startedAt":1764300000000,"elapsedMs":1800000,"serverNow":1764380042000}]}"#)
        let list = try await orientService(t, contract: .currentC6).current(topicID: 12, activityID: 0, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/orient/session/current")
        XCTAssertEqual(orientQueryNames(request), ["topicId", "activityId"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(list.sessions.map(\.sessionID), [9, 7])
        XCTAssertEqual(list.sessions[0].phase, .running)
        XCTAssertEqual(list.sessions[1].phase, .finished)
        XCTAssertEqual(list.sessions[1].status, 1)
        XCTAssertEqual(list.sessions[1].elapsedMs, 1800000)
        XCTAssertNil(list.sessions[1].ackConfigVersion)
    }

    func testPrepareIsFormPostWithScopeAndIdempotencyKeyAndDecodesPreparedView() async throws {
        let t = OrientSessionRecorder()
        t.reply = orientEnvelope(#"{"sessionId":9,"topicId":12,"activityId":0,"phase":"PREPARED","status":0,"configVersion":3,"serverNow":1764380000000,"replayed":false}"#)
        let receipt = try await orientService(t).write(orientPending(.prepare), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/orient/session/prepare")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("application/x-www-form-urlencoded") == true)
        let fields = orientFormFields(request)
        XCTAssertEqual(Set(fields.keys), ["idempotencyKey", "topicId", "activityId"])
        XCTAssertEqual(fields["idempotencyKey"], "orient-key-0001")
        XCTAssertEqual(fields["topicId"], "12")
        XCTAssertEqual(fields["activityId"], "0")
        guard case .session(let view) = receipt else { return XCTFail("expected session view") }
        XCTAssertEqual(view.sessionID, 9)
        XCTAssertEqual(view.phase, .prepared)
        XCTAssertEqual(view.configVersion, 3)
        XCTAssertNil(view.startedAt)
        XCTAssertEqual(view.replayed, false)
    }

    func testStartIsFormPostWithSessionAckVersionAndKeyAndDecodesRunningView() async throws {
        let t = OrientSessionRecorder()
        t.reply = orientEnvelope(runningView)
        let receipt = try await orientService(t).write(orientPending(.start(sessionID: 9, ackConfigVersion: 3)), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/orient/session/start")
        let fields = orientFormFields(request)
        XCTAssertEqual(Set(fields.keys), ["idempotencyKey", "sessionId", "ackConfigVersion"])
        XCTAssertEqual(fields["sessionId"], "9")
        XCTAssertEqual(fields["ackConfigVersion"], "3")
        guard case .session(let view) = receipt else { return XCTFail("expected session view") }
        XCTAssertEqual(view.phase, .running)
        XCTAssertEqual(view.ackConfigVersion, 3)
        XCTAssertEqual(view.startedAt, 1764380000000)
        XCTAssertEqual(view.elapsedMs, 42000)
    }

    func testAbandonIsFormPostWithSessionAndKeyAndDecodesAbandonedView() async throws {
        let t = OrientSessionRecorder()
        t.reply = orientEnvelope(#"{"sessionId":9,"topicId":12,"activityId":0,"phase":"ABANDONED","status":2,"configVersion":3,"ackConfigVersion":3,"startedAt":1764380000000,"elapsedMs":60000,"serverNow":1764380060000}"#)
        let receipt = try await orientService(t).write(orientPending(.abandon(sessionID: 9)), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/orient/session/abandon")
        XCTAssertEqual(Set(orientFormFields(request).keys), ["idempotencyKey", "sessionId"])
        guard case .session(let view) = receipt else { return XCTFail("expected session view") }
        XCTAssertEqual(view.phase, .abandoned)
        XCTAssertEqual(view.status, 2)
        XCTAssertEqual(view.elapsedMs, 60000)
    }

    func testTaskResultIsFormPostOnTaskPathAndDecodesTaskReceipt() async throws {
        let t = OrientSessionRecorder()
        t.reply = orientEnvelope(#"{"sessionId":9,"taskId":5,"receiptId":"orient:task:5","completedAt":1764380100000,"elapsedMs":100000,"phase":"RUNNING"}"#)
        let receipt = try await orientService(t).write(orientPending(.task(sessionID: 9, taskID: 5, alternative: nil)), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/orient/session/task/5/result")
        XCTAssertEqual(Set(orientFormFields(request).keys), ["idempotencyKey", "sessionId"])
        guard case .task(let task) = receipt else { return XCTFail("expected task receipt") }
        XCTAssertEqual(task.sessionID, 9)
        XCTAssertEqual(task.taskID, 5)
        XCTAssertNil(task.alternativeTaskType)
        XCTAssertEqual(task.receiptID, "orient:task:5")
        XCTAssertEqual(task.completedAt, 1764380100000)
        XCTAssertEqual(task.elapsedMs, 100000)
        XCTAssertEqual(task.phase, .running)
    }

    func testReceiptReadsViewThenGetsReceiptWithSessionAndKey() async throws {
        let t = OrientSessionRecorder()
        t.reply = orientEnvelope(runningView)
        let receipt = try await orientService(t).receipt(orientPending(.start(sessionID: 9, ackConfigVersion: 3)), token: "test-token")
        XCTAssertEqual(t.requests.count, 2)
        XCTAssertEqual(t.requests[0].url?.path, "/api/play/orient/session")
        let request = t.requests[1]
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/orient/session/receipt")
        XCTAssertEqual(orientQueryNames(request), ["sessionId", "idempotencyKey"])
        XCTAssertNil(request.httpBody)
        guard case .session(let view) = receipt else { return XCTFail("expected session view") }
        XCTAssertEqual(view.sessionID, 9)
        XCTAssertEqual(view.phase, .running)
    }
}

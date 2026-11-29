import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/team/pool*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// Drives the real `TeamPoolService` through a recording transport; pins method, query/body names and decoded fields.
@MainActor final class K60TeamPoolContractTests: XCTestCase {
    private final class PoolRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let poolRequestID = "k60pool0000000000000000000000001"

    private func poolService(_ t: PoolRecorder) throws -> TeamPoolService {
        TeamPoolService(configuration: try APIConfiguration(baseURL: URL(string: "https://team.test/")!), transport: t,
                        token: { "test-token" })
    }

    private func poolQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func poolBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func poolEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private let poolJSON = #"{"teamId":5,"topicId":12,"activityId":40,"enabled":true,"hintsTotal":3,"hintsUsed":1,"hintsLeft":2,"skipsTotal":2,"skipsUsed":1,"skipsLeft":1,"timerLimitSec":3600,"timerStartedAt":"2026-11-29T03:00:00Z","timerDeadline":"2026-11-29T04:00:00Z","timerExpired":false,"teamScore":4,"scoreBasis":"TEAM_FIRST_SOLVE_NODES","solvedNodeIds":[44,45],"version":7}"#

    func testPoolIsGetWithTeamIDAndDecodesBudgetTimerAndScore() async throws {
        let t = PoolRecorder()
        t.reply = poolEnvelope(poolJSON)
        let pool = try await poolService(t).pool(teamID: 5)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/team/pool")
        XCTAssertEqual(poolQueryNames(request), ["teamId"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(pool.teamId, 5)
        XCTAssertEqual(pool.topicId, 12)
        XCTAssertEqual(pool.activityId, 40)
        XCTAssertTrue(pool.enabled)
        XCTAssertEqual(pool.hintsTotal, 3)
        XCTAssertEqual(pool.hintsUsed, 1)
        XCTAssertEqual(pool.hintsLeft, 2)
        XCTAssertEqual(pool.skipsTotal, 2)
        XCTAssertEqual(pool.skipsLeft, 1)
        XCTAssertEqual(pool.timerLimitSec, 3600)
        XCTAssertEqual(pool.timerStartedAt, "2026-11-29T03:00:00Z")
        XCTAssertEqual(pool.timerDeadline, "2026-11-29T04:00:00Z")
        XCTAssertEqual(pool.timerExpired, false)
        XCTAssertEqual(pool.teamScore, 4)
        XCTAssertEqual(pool.scoreBasis, "TEAM_FIRST_SOLVE_NODES")
        XCTAssertEqual(pool.solvedNodeIds, [44, 45])
        XCTAssertEqual(pool.version, 7)
        XCTAssertNil(pool.frozenAt)
        XCTAssertNotNil(pool.timerDeadlineDate)
    }

    func testHintIsJSONPostWithTeamNodeRequestIDAndDecodesHint() async throws {
        let t = PoolRecorder()
        t.reply = poolEnvelope("{\"requestId\":\"\(poolRequestID)\",\"kind\":\"HINT\",\"nodeId\":46,\"consumed\":true,\"byMemberId\":2,\"pool\":\(poolJSON),\"hint\":{\"level\":1,\"type\":\"TEXT\",\"content\":\"Count the lions on the bridge.\"}}")
        let result = try await poolService(t).hint(teamID: 5, nodeID: 46, requestID: poolRequestID)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/pool/hint")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try poolBody(request)
        XCTAssertEqual(Set(body.keys), ["teamId", "nodeId", "requestId"])
        XCTAssertEqual(body["requestId"] as? String, poolRequestID)
        XCTAssertEqual(result.kind, .hint)
        XCTAssertEqual(result.nodeId, 46)
        XCTAssertTrue(result.consumed)
        XCTAssertEqual(result.byMemberId, 2)
        XCTAssertEqual(result.pool.hintsLeft, 2)
        XCTAssertEqual(result.hint?.level, 1)
        XCTAssertEqual(result.hint?.type, "TEXT")
        XCTAssertEqual(result.hint?.content, "Count the lions on the bridge.")
    }

    func testSkipIsJSONPostWithTeamNodeRequestIDAndDecodesCoveredReplay() async throws {
        let t = PoolRecorder()
        t.reply = poolEnvelope("{\"requestId\":\"\(poolRequestID)\",\"kind\":\"SKIP\",\"nodeId\":46,\"consumed\":false,\"byMemberId\":8,\"pool\":\(poolJSON)}")
        let result = try await poolService(t).skip(teamID: 5, nodeID: 46, requestID: poolRequestID)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/pool/skip")
        XCTAssertNil(request.url?.query)
        let body = try poolBody(request)
        XCTAssertEqual(Set(body.keys), ["teamId", "nodeId", "requestId"])
        XCTAssertEqual((body["nodeId"] as? NSNumber)?.intValue, 46)
        XCTAssertEqual(result.kind, .skip)
        XCTAssertFalse(result.consumed)
        XCTAssertEqual(result.byMemberId, 8)
        XCTAssertNil(result.hint)
        XCTAssertEqual(result.pool.skipsUsed, 1)
    }

    func testTimerStartIsJSONPostWithTeamAndRequestIDAndDecodesPool() async throws {
        let t = PoolRecorder()
        t.reply = poolEnvelope(poolJSON)
        let pool = try await poolService(t).startTimer(teamID: 5, requestID: poolRequestID)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/pool/timer/start")
        XCTAssertNil(request.url?.query)
        let body = try poolBody(request)
        XCTAssertEqual(Set(body.keys), ["teamId", "requestId"])
        XCTAssertEqual((body["teamId"] as? NSNumber)?.intValue, 5)
        XCTAssertEqual(pool.timerLimitSec, 3600)
        XCTAssertEqual(pool.timerStartedAt, "2026-11-29T03:00:00Z")
    }

    func testRequestReceiptIsGetWithTeamIDAndDecodesAppliedResult() async throws {
        let t = PoolRecorder()
        t.reply = poolEnvelope("{\"requestId\":\"\(poolRequestID)\",\"state\":\"APPLIED\",\"result\":{\"requestId\":\"\(poolRequestID)\",\"kind\":\"SKIP\",\"nodeId\":46,\"consumed\":true,\"byMemberId\":2,\"pool\":\(poolJSON)}}")
        let receipt = try await poolService(t).receipt(teamID: 5, requestID: poolRequestID)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/team/pool/requests/" + poolRequestID)
        XCTAssertEqual(poolQueryNames(request), ["teamId"])
        let result = try XCTUnwrap(receipt)
        XCTAssertEqual(result.kind, .skip)
        XCTAssertEqual(result.nodeId, 46)
        XCTAssertTrue(result.consumed)
    }
}

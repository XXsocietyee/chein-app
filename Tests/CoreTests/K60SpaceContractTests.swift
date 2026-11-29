import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the original space admission routes `api/space/join-pause` and
/// `api/space/leave` (`ChannelAdmissionGovernanceClient`). Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 13.
final class K60SpaceContractTests: XCTestCase {
    private final class SpaceK60Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var body = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (body, 200)
        }
    }

    private func spaceK60Client(_ recorder: SpaceK60Recorder) throws -> ChannelAdmissionGovernanceClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://space.test/prod-api")!)
        let identity = try ChannelAccount4Identity(accountID: 7, epoch: 1)
        let admission = try ChannelRulesAdmission(identity: identity, consentedVersion: 3)
        return try ChannelAdmissionGovernanceClient(configuration: configuration, transport: recorder, token: "synthetic-token", admission: admission)
    }

    private func spaceK60Body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testJoinPauseIsJSONPostWithGuildKindIDPausedUntilReasonRequestIDAndDecodesPausedState() async throws {
        let recorder = SpaceK60Recorder()
        recorder.body = Data(#"{"code":200,"msg":"ok","data":{"guild_kind":1,"guild_id":"12","join_paused":true,"paused_until":"2026-12-31 23:59:59","request_id":"k60-pause-01"}}"#.utf8)
        let sent = try await spaceK60Client(recorder).pause(kind: 1, spaceID: 12, paused: true,
            until: "2026-12-31 23:59:59", reason: " 满员暂停 ", requestID: "k60-pause-01")
        XCTAssertEqual(recorder.requests.count, 1)
        let request = recorder.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/space/join-pause")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-token")
        let body = try spaceK60Body(request)
        XCTAssertEqual(Set(body.keys), ["guild_kind", "guild_id", "paused", "paused_until", "reason", "request_id"])
        XCTAssertEqual(body["guild_kind"] as? Int, 1)
        XCTAssertEqual(body["guild_id"] as? Int, 12)
        XCTAssertEqual(body["paused"] as? Bool, true)
        XCTAssertEqual(body["paused_until"] as? String, "2026-12-31 23:59:59")
        XCTAssertEqual(body["reason"] as? String, "满员暂停")
        XCTAssertEqual(body["request_id"] as? String, "k60-pause-01")
        XCTAssertEqual(sent["join_paused"] as? Bool, true)
        XCTAssertEqual(sent["guild_id"] as? String, "12")
        XCTAssertEqual(sent["paused_until"] as? String, "2026-12-31 23:59:59")
    }

    func testJoinResumeOmitsPausedUntilAndRejectsAMismatchedEcho() async throws {
        let recorder = SpaceK60Recorder()
        recorder.body = Data(#"{"code":200,"data":{"guild_kind":3,"guild_id":"40","join_paused":false}}"#.utf8)
        let sent = try await spaceK60Client(recorder).pause(kind: 3, spaceID: 40, paused: false,
            until: "2026-12-31 23:59:59", reason: "reopen", requestID: "k60-resume-01")
        let body = try spaceK60Body(recorder.requests[0])
        XCTAssertEqual(Set(body.keys), ["guild_kind", "guild_id", "paused", "reason", "request_id"])
        XCTAssertEqual(body["paused"] as? Bool, false)
        XCTAssertEqual(sent["join_paused"] as? Bool, false)

        recorder.body = Data(#"{"code":200,"data":{"guild_kind":3,"guild_id":"41","join_paused":false}}"#.utf8)
        var refused = false
        do {
            _ = try await spaceK60Client(recorder).pause(kind: 3, spaceID: 40, paused: false, until: nil, reason: "reopen", requestID: "k60-resume-02")
        } catch { refused = true }
        XCTAssertTrue(refused)
        XCTAssertEqual(recorder.requests.count, 2)
    }

    func testLeaveIsJSONPostWithGuildKindIDAndRequestIDAndDecodesLeft() async throws {
        let recorder = SpaceK60Recorder()
        recorder.body = Data(#"{"code":200,"msg":"ok","data":{"guild_kind":3,"guild_id":"12","left":true,"request_id":"k60-leave-01"}}"#.utf8)
        let sent = try await spaceK60Client(recorder).leave(kind: 3, spaceID: 12, requestID: "k60-leave-01")
        XCTAssertEqual(recorder.requests.count, 1)
        let request = recorder.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/space/leave")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try spaceK60Body(request)
        XCTAssertEqual(Set(body.keys), ["guild_kind", "guild_id", "request_id"])
        XCTAssertEqual(body["guild_kind"] as? Int, 3)
        XCTAssertEqual(body["guild_id"] as? Int, 12)
        XCTAssertEqual(body["request_id"] as? String, "k60-leave-01")
        XCTAssertEqual(sent["left"] as? Bool, true)
        XCTAssertEqual(sent["guild_id"] as? String, "12")
    }

    func testLeaveWithoutLeftTrueIsRefusedAndNothingIsResent() async throws {
        let recorder = SpaceK60Recorder()
        recorder.body = Data(#"{"code":200,"data":{"guild_kind":1,"guild_id":"12","left":false}}"#.utf8)
        var refused = false
        do { _ = try await spaceK60Client(recorder).leave(kind: 1, spaceID: 12, requestID: "k60-leave-02") } catch { refused = true }
        XCTAssertTrue(refused)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" }, ["/prod-api/api/space/leave"])
    }
}

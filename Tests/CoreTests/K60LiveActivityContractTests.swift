import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/live-activity/token` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `QuestPlanActivityTokenService` through a recording transport: POST JSON with sorted keys,
/// raw `Authorization`, and success only on HTTP 2xx plus envelope `code == 200`. Dummy push tokens only.
final class K60LiveActivityContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func service(_ t: Recorder, token: String? = "k60-session-token") throws -> QuestPlanActivityTokenService {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://island.test/")!)
        return QuestPlanActivityTokenService(configuration: configuration, transport: t, token: { token })
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: request.httpBody ?? Data())
        return try XCTUnwrap(object as? [String: Any])
    }

    func testActivityTokenIsPostJSONWithEveryFieldAndAcceptsCode200() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"stored":true}}"#.utf8)
        let body = QuestPlanActivityTokenRequest(scope: .activity, token: Data([0xab, 0x01, 0xff]), planKey: "plan-2026-11-29-westlake",
                                                 activityId: "k60-activity-1", environment: "development",
                                                 bundleId: "com.example.chein", locale: "zh-Hans")
        let accepted = try await service(t).register(body)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertTrue(accepted)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/live-activity/token")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-session-token")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["scope", "token", "attributesType", "planKey", "activityId", "environment", "bundleId", "locale"])
        XCTAssertEqual(sent["scope"] as? String, "ACTIVITY")
        XCTAssertEqual(sent["token"] as? String, "ab01ff")
        XCTAssertEqual(sent["attributesType"] as? String, "QuestPlanActivityAttributes")
        XCTAssertEqual(sent["planKey"] as? String, "plan-2026-11-29-westlake")
    }

    func testPushToStartOmitsPlanKeyAndEndedOmitsToken() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":200}"#.utf8)
        let start = QuestPlanActivityTokenRequest(scope: .pushToStart, token: Data([0x0c]), planKey: nil, activityId: nil,
                                                  environment: "production", bundleId: "com.example.chein", locale: "en")
        let ended = QuestPlanActivityTokenRequest(scope: .ended, token: nil, planKey: "plan-1", activityId: "k60-activity-1",
                                                  environment: "production", bundleId: "com.example.chein", locale: "en")
        let s = try service(t)
        let startAccepted = await s.register(start)
        let endedAccepted = await s.register(ended)
        XCTAssertTrue(startAccepted)
        XCTAssertTrue(endedAccepted)
        XCTAssertEqual(t.requests.count, 2)
        let startBody = try jsonBody(t.requests[0])
        XCTAssertEqual(Set(startBody.keys), ["scope", "token", "attributesType", "environment", "bundleId", "locale"])
        XCTAssertEqual(startBody["scope"] as? String, "PUSH_TO_START")
        let endedBody = try jsonBody(t.requests[1])
        XCTAssertEqual(Set(endedBody.keys), ["scope", "attributesType", "planKey", "activityId", "environment", "bundleId", "locale"])
        XCTAssertEqual(endedBody["scope"] as? String, "ENDED")
    }

    func testRejectedEnvelopeIsNotAcceptedAndSignedOutSendsNothing() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":500,"msg":"token invalid"}"#.utf8)
        let body = QuestPlanActivityTokenRequest(scope: .pushToStart, token: Data([0x0c]), planKey: nil, activityId: nil,
                                                 environment: "production", bundleId: "com.example.chein", locale: "en")
        let rejected = try await service(t).register(body)
        XCTAssertFalse(rejected)
        XCTAssertEqual(t.requests.count, 1)
        let signedOut = try await service(t, token: nil).register(body)
        XCTAssertFalse(signedOut)
        XCTAssertEqual(t.requests.count, 1)
    }
}

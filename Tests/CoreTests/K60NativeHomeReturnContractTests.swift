import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/native/home/return/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `NativeHomeReturnService` through a recording transport, one test per route: method,
/// query/body names and the decoded server fields. The owner is the token only; no body/query carries it.
@available(macOS 14.0, *) @MainActor final class K60NativeHomeReturnContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var respond: (URLRequest) -> Data = { _ in Data("{\"code\":200,\"data\":null}".utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (respond(request), 200) }
    }

    private func context() throws -> RuntimeDependencyContext {
        try .init(market: .china, baseURL: URL(string: "https://home.test/")!, role: "player",
                  session: .init(accountID: 7, epoch: 1, namespace: "k60-home", token: "test-token", role: "player"))
    }

    private func service(_ t: Recorder) throws -> NativeHomeReturnService {
        let grant = try NativeHomeReturnApproval(context: context(), expiresAt: Date().addingTimeInterval(600))
        return NativeHomeReturnService(approval: grant, transport: t, current: { grant.context }, selected: { _ in grant })
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"success\",\"data\":" + data + "}").utf8)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func bodyObject(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody, let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    private func check() throws -> NativeHomeReturnCheck {
        let home = try JSONDecoder().decode(PrivateHomeSnapshot.self, from: Data("{\"version\":3,\"status\":\"ACTIVE\",\"changedAt\":1,\"effectiveAt\":1,\"label\":\"Synthetic\",\"latitude\":12,\"longitude\":45,\"datum\":\"WGS84\"}".utf8))
        let now = Date(timeIntervalSince1970: 1_000_000)
        return try .preflight(home: home, status: .measured(.init(latitude: 12.1234567, longitude: -45.7654321, accuracyMeters: 5.1234561, capturedAt: now)),
            policy: .init(policyVersion: "synthetic", maxAccuracyMeters: 50, maxFixAgeSeconds: 30, dwellSeconds: 10, serverTimeMillis: 1_000_000_000),
            scope: .run(runId: "42", resourceType: "sys.hp"), now: now, expectedAccountVersion: 4, challengeId: "challenge-1")
    }

    private let verifyKeys: Set<String> = ["requestId", "homeVersion", "expectedAccountVersion", "scopeType", "scopeId", "resourceType",
                                           "policyVersion", "latitude", "longitude", "datum", "accuracyMeters", "capturedAtMillis", "challengeId"]

    private func verifiedReply(_ request: URLRequest) -> Data {
        let id = bodyObject(request)["requestId"] as? String ?? ""
        return envelope("{\"requestId\":\"\(id)\",\"decision\":\"VERIFIED\",\"proofId\":\"proof-1\",\"homeVersion\":3,\"accountVersion\":4,\"expiresAtMillis\":1000060000}")
    }

    private func restoreRequest(_ client: NativeHomeReturnService, _ t: Recorder) async throws -> NativeHomeRestoreRequest {
        let original = try check()
        t.respond = { self.verifiedReply($0) }
        let verification = try await client.verify(original)
        let proof = try verification.proof(for: original)
        return try NativeHomeRestoreRequest(proof: proof, currentHomeVersion: 3, expectedAccountVersion: 4,
                                            deviceNow: Date(timeIntervalSince1970: 1_000_000), serverOffset: 0)
    }

    func testPolicyIsGetWithoutQueryAndDecodesLimits() async throws {
        let t = Recorder()
        t.respond = { _ in self.envelope(#"{"policyVersion":"hp-2026-11","maxAccuracyMeters":50,"maxFixAgeSeconds":30,"dwellSeconds":10,"serverTimeMillis":1764400000000}"#) }
        let value = try await service(t).policy()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(NativeHomeReturnService.path, "api/native/home/return")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/home/return/policy")
        XCTAssertEqual(queryNames(request), [])
        XCTAssertEqual(value?.policyVersion, "hp-2026-11")
        XCTAssertEqual(value?.maxAccuracyMeters, 50)
        XCTAssertEqual(value?.maxFixAgeSeconds, 30)
        XCTAssertEqual(value?.dwellSeconds, 10)
        XCTAssertEqual(value?.serverTimeMillis, 1764400000000)
    }

    func testRunsIsGetWithBeforeRunIDAndDecodesRunsAndCursor() async throws {
        let t = Recorder()
        t.respond = { _ in self.envelope(#"{"runs":[{"runId":"42","activityId":"0","topicId":"12","playInstanceId":"pi-42","resourceType":"sys.hp","current":2,"maximum":5,"version":4}],"truncated":true,"nextBeforeRunId":"41"}"#) }
        let value = try await service(t).runs(beforeRunId: "100")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/home/return/runs")
        XCTAssertEqual(queryNames(request), ["beforeRunId"])
        XCTAssertEqual(value.runs.count, 1)
        XCTAssertEqual(value.runs.first?.runId, "42")
        XCTAssertEqual(value.runs.first?.activityId, "0")
        XCTAssertEqual(value.runs.first?.topicId, "12")
        XCTAssertEqual(value.runs.first?.playInstanceId, "pi-42")
        XCTAssertEqual(value.runs.first?.resourceType, "sys.hp")
        XCTAssertEqual(value.runs.first?.current, 2)
        XCTAssertEqual(value.runs.first?.maximum, 5)
        XCTAssertEqual(value.runs.first?.version, 4)
        XCTAssertTrue(value.truncated)
        XCTAssertEqual(value.nextBeforeRunId, "41")
    }

    func testAccountIsGetWithRunIDAndDecodesResourceAccount() async throws {
        let t = Recorder()
        t.respond = { _ in self.envelope(#"{"resourceType":"sys.hp","scopeType":"RUN","scopeId":"42","current":2,"maximum":5,"version":4}"#) }
        let value = try await service(t).account(for: .run(runId: "42", resourceType: "sys.hp"))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/home/return/account")
        XCTAssertEqual(queryNames(request), ["runId"])
        XCTAssertEqual(value.resourceType, "sys.hp")
        XCTAssertEqual(value.scopeType, "RUN")
        XCTAssertEqual(value.scopeId, "42")
        XCTAssertEqual(value.current, 2)
        XCTAssertEqual(value.maximum, 5)
        XCTAssertEqual(value.version, 4)
    }

    func testVerifyIsPostWithExactBodyAndDecodesProof() async throws {
        let t = Recorder()
        t.respond = { self.verifiedReply($0) }
        let original = try check()
        let value = try await service(t).verify(original)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/home/return/verify")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(Set(bodyObject(request).keys), verifyKeys)
        XCTAssertEqual(bodyObject(request)["datum"] as? String, "WGS84")
        XCTAssertEqual(value.requestId, original.requestId)
        XCTAssertEqual(value.decision, .verified)
        XCTAssertEqual(value.proofId, "proof-1")
        XCTAssertEqual(value.homeVersion, 3)
        XCTAssertEqual(value.accountVersion, 4)
        XCTAssertEqual(value.expiresAtMillis, 1000060000)
        XCTAssertNil(value.retryAfterSeconds)
    }

    func testRestoreIsPostWithExactBodyAndDecodesReceipt() async throws {
        let t = Recorder()
        let client = try service(t)
        let restore = try await restoreRequest(client, t)
        t.respond = { _ in self.envelope("{\"requestId\":\"\(restore.requestId)\",\"proofId\":\"proof-1\",\"decision\":\"RESTORED\",\"current\":5,\"maximum\":5,\"accountVersion\":5}") }
        let receipt = try await client.restore(restore)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/home/return/restore")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(Set(bodyObject(request).keys), ["requestId", "proofId", "homeVersion", "expectedAccountVersion", "scopeType", "scopeId", "resourceType"])
        XCTAssertEqual(receipt.requestId, restore.requestId)
        XCTAssertEqual(receipt.proofId, "proof-1")
        XCTAssertEqual(receipt.decision, .restored)
        XCTAssertEqual(receipt.current, 5)
        XCTAssertEqual(receipt.maximum, 5)
        XCTAssertEqual(receipt.accountVersion, 5)
        XCTAssertNil(receipt.retryAfterSeconds)
    }

    func testReceiptIsGetWithRequestIDAndDecodesStoredRestore() async throws {
        let t = Recorder()
        let client = try service(t)
        let restore = try await restoreRequest(client, t)
        t.respond = { _ in self.envelope("{\"requestId\":\"\(restore.requestId)\",\"proofId\":\"proof-1\",\"decision\":\"ALREADY_AT_MAX\",\"current\":5,\"maximum\":5,\"accountVersion\":4}") }
        let receipt = try await client.restoreReceipt(for: restore)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/home/return/receipt")
        XCTAssertEqual(queryNames(request), ["requestId"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt?.decision, .alreadyAtMax)
        XCTAssertEqual(receipt?.accountVersion, 4)
        XCTAssertEqual(receipt?.current, 5)
    }
}

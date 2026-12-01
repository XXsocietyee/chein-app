import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/native/device/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `NativeEnrollmentService` through a recording transport. Enrollment and revocation stay
/// behind their own switches (`enrollmentEnabled`, `revocationEnabled`); the tests open them explicitly.
@MainActor final class K60NativeDeviceContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let deviceKey = Data(repeating: 7, count: 32).base64EncodedString()
    private let challengeHex = String(repeating: "c", count: 64)
    private let appID = "TEST123.example.native"

    private func owner() throws -> PlayExperienceSession {
        try .init(accountID: 7, epoch: 1, namespace: "k60-device", token: "test-token")
    }

    private func service(_ t: Recorder, writes: Bool) throws -> NativeEnrollmentService {
        let session = try owner()
        let scope = try NativeEnrollmentScope(namespace: "k60-device", accountID: 7, appID: appID, environment: "production")
        let api = try APIConfiguration(baseURL: URL(string: "https://device.test/")!)
        return NativeEnrollmentService(api: api, transport: t, scope: scope,
                                       owner: session, enabled: true, enrollmentEnabled: writes, revocationEnabled: writes, current: { session })
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func statusJSON(_ status: String, key: String?, extra: String = "") -> Data {
        let keyText = key.map { "\"" + $0 + "\"" } ?? "null"
        let data = "{\"protocolVersion\":1,\"provider\":\"IOS_CMPEDOMETER_V1\",\"accountId\":7,\"environment\":\"production\",\"appId\":\"\(appID)\",\"rewardEnabled\":false,\"hardwareVerified\":false,\"enabled\":true,\"status\":\"\(status)\",\"deviceKeyId\":\(keyText)\(extra)}"
        return Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    func testStatusIsGetWithDeviceKeyIDAndDecodesState() async throws {
        let t = Recorder()
        t.reply = statusJSON("ACTIVE", key: deviceKey)
        let value = try await service(t, writes: false).status(key: deviceKey)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/device/status")
        XCTAssertEqual(queryNames(request), ["deviceKeyId"])
        XCTAssertNil(request.httpBody)
        XCTAssertTrue(value.enabled)
        XCTAssertEqual(value.state, .active)
        XCTAssertEqual(value.deviceKeyID, deviceKey)
    }

    func testStatusWithoutKeySendsNoQueryAndDecodesUnenrolled() async throws {
        let t = Recorder()
        t.reply = statusJSON("UNENROLLED", key: nil)
        let value = try await service(t, writes: false).status(key: nil)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/device/status")
        XCTAssertEqual(queryNames(request), [])
        XCTAssertEqual(value.state, .unenrolled)
        XCTAssertNil(value.deviceKeyID)
    }

    func testEnrollmentChallengeIsPostWithProviderAndKeyAndDecodesNonce() async throws {
        let t = Recorder()
        let nonce = Data(repeating: 3, count: 32).base64EncodedString()
        t.reply = statusJSON("CHALLENGE", key: deviceKey, extra: ",\"challengeId\":\"\(challengeHex)\",\"challengeBase64\":\"\(nonce)\",\"issuedAt\":1764400000000,\"expiresAt\":1764400120000")
        let value = try await service(t, writes: true).challenge(key: deviceKey)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/device/enrollment-challenge")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["provider", "deviceKeyId"])
        XCTAssertEqual(sent["provider"] as? String, "IOS_CMPEDOMETER_V1")
        XCTAssertEqual(value.challengeID, challengeHex)
        XCTAssertEqual(value.challengeBase64, nonce)
        XCTAssertEqual(value.deviceKeyID, deviceKey)
        XCTAssertEqual(value.issuedAt, 1764400000000)
        XCTAssertEqual(value.expiresAt, 1764400120000)
    }

    func testEnrollIsPostWithAttestationBodyAndDecodesActive() async throws {
        let t = Recorder()
        t.reply = statusJSON("ACTIVE", key: deviceKey)
        let proof = try NativeEnrollmentProof(deviceKeyID: deviceKey, challengeID: challengeHex,
                                              attestationObject: Data("k60-attestation".utf8).base64EncodedString())
        let value = try await service(t, writes: true).enroll(proof)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/device/enroll")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["provider", "deviceKeyId", "challengeId", "attestationObject"])
        XCTAssertNil(sent["accountId"])
        XCTAssertEqual(value.state, .active)
        XCTAssertEqual(value.deviceKeyID, deviceKey)
    }

    func testRevokeIsPostWithProviderAndKeyAndDecodesRevoked() async throws {
        let t = Recorder()
        t.reply = statusJSON("REVOKED", key: deviceKey)
        let value = try await service(t, writes: true).revoke(key: deviceKey)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/device/revoke")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(Set(try body(request).keys), ["provider", "deviceKeyId"])
        XCTAssertEqual(value.state, .revoked)
    }

    func testWritesStayOffWithoutTheirSwitches() async throws {
        let t = Recorder()
        let client = try service(t, writes: false)
        do {
            _ = try await client.revoke(key: deviceKey)
            XCTFail("revocation switch is off")
        } catch { XCTAssertEqual(error as? NativeEnrollmentIssue, .disabled) }
        XCTAssertTrue(t.requests.isEmpty)
    }
}

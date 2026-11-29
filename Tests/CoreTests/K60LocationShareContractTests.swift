import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for personal location sharing (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `PersonalLocationShareHTTPService` through a recording transport and pins the method,
/// the query/body names and the decoded wire v1 fields. Native-only: no `docs/mp-pages/` counterpart.
@MainActor final class K60LocationShareContractTests: XCTestCase {
    @MainActor private final class Recorder: PersonalLocationShareTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            requests.append(request)
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            return (reply, response)
        }
    }

    private let base = URL(string: "https://share.test/")!
    private let shareKey = "00000000-0000-4000-8000-0000000000a1"
    private let grantKey = "00000000-0000-4000-8000-0000000000b2"
    private let digest = String(repeating: "c", count: 64)
    private let allOperations: Set<PersonalLocationShareOperation> = [.context, .create, .requestStatus, .revoke, .owned, .received, .events, .publish]

    private func service(_ t: Recorder, operations: Set<PersonalLocationShareOperation>? = nil) throws -> PersonalLocationShareHTTPService {
        let scope = try PersonalLocationShareScope(namespace: "k60-share", accountId: 1, epoch: 1)
        let approval = try PersonalLocationShareEndpointApproval(origin: base, approvalReference: "TEST_NOT_APPROVAL", operations: operations ?? allOperations)
        return PersonalLocationShareHTTPService(baseURL: base, scope: scope, transport: t, current: { scope }, token: { "test-token" },
                                                readApproval: { approval }, writeApproval: { approval })
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func bodyKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"data\":" + data + "}").utf8)
    }

    private var policyJSON: String {
        "{\"policyId\":\"FRIEND_SHARE\",\"version\":3,\"digest\":\"\(digest)\",\"approvalRef\":\"REF-3\",\"foregroundOnly\":true,\"requiresRecipientAcceptance\":false,\"modeChoices\":[{\"id\":\"exact\",\"mode\":\"EXACT\",\"datum\":\"WGS84\",\"latitudeStep\":null,\"longitudeStep\":null},{\"id\":\"coarse\",\"mode\":\"COARSE\",\"datum\":\"WGS84\",\"latitudeStep\":0.01,\"longitudeStep\":0.01}],\"durationChoices\":[{\"id\":\"m15\",\"seconds\":900},{\"id\":\"h1\",\"seconds\":3600}],\"refreshAfterMs\":20000,\"staleAfterMs\":30000,\"displayLeaseMs\":40000,\"ownerLeaseMs\":60000}"
    }

    private var grantJSON: String {
        "{\"grantId\":\"\(grantKey)\",\"requestKey\":\"\(shareKey)\",\"ownerId\":1,\"recipientId\":2,\"policyId\":\"FRIEND_SHARE\",\"policyVersion\":3,\"policyDigest\":\"\(digest)\",\"modeChoiceId\":\"coarse\",\"mode\":\"COARSE\",\"durationChoiceId\":\"m15\",\"createdAtMs\":1800000000000,\"expiresAtMs\":1800000900000,\"ownerLeaseUntilMs\":1800000060000,\"version\":1,\"watermark\":4,\"status\":\"ACTIVE\",\"reason\":null}"
    }

    private var receiptJSON: String {
        "{\"requestKey\":\"\(shareKey)\",\"known\":true,\"state\":\"ACTIVE\",\"requestHash\":\"opaque\",\"grant\":\(grantJSON),\"serverNowMs\":1800000001000,\"watermark\":4}"
    }

    private func create() -> PersonalLocationShareCreate {
        PersonalLocationShareCreate(requestKey: shareKey, recipientId: 2, policyId: "FRIEND_SHARE", policyVersion: 3, policyDigest: digest,
                                    modeChoiceId: "coarse", durationChoiceId: "m15", foregroundOnly: true,
                                    acknowledgedDisclosures: PersonalLocationShareDisclosure.allCases)
    }

    func testContextIsGetWithRecipientIDAndDecodesEligibilityAndPolicyChoices() async throws {
        let t = Recorder()
        t.reply = envelope("{\"ownerId\":1,\"recipientId\":2,\"eligible\":true,\"unavailableReason\":null,\"policy\":\(policyJSON)}")
        let value = try await service(t).context(recipientId: 2)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/context")
        XCTAssertEqual(queryNames(request), ["recipientId"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(value.ownerId, 1)
        XCTAssertEqual(value.recipientId, 2)
        XCTAssertTrue(value.eligible)
        XCTAssertNil(value.unavailableReason)
        let policy = try XCTUnwrap(value.policy)
        XCTAssertEqual(policy.policyId, "FRIEND_SHARE")
        XCTAssertEqual(policy.version, 3)
        XCTAssertEqual(policy.modeChoices.map(\.id), ["exact", "coarse"])
        XCTAssertEqual(policy.modeChoices.last?.mode, .coarse)
        XCTAssertEqual(policy.durationChoices.map(\.seconds), [900, 3600])
    }

    func testContextForSelfIsNotSent() async throws {
        let t = Recorder()
        do {
            _ = try await service(t).context(recipientId: 1)
            XCTFail("self share accepted")
        } catch {
            XCTAssertEqual(error as? PersonalLocationShareFailure, .ineligible)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testCreateIsPostJSONToGrantsWithFrozenChoicesAndDecodesActiveReceipt() async throws {
        let t = Recorder()
        t.reply = envelope(receiptJSON)
        let receipt = try await service(t).create(create())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/grants")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["requestKey", "recipientId", "policyId", "policyVersion", "policyDigest",
                                               "modeChoiceId", "durationChoiceId", "foregroundOnly", "acknowledgedDisclosures"])
        XCTAssertEqual(receipt.requestKey, shareKey)
        XCTAssertTrue(receipt.known)
        XCTAssertEqual(receipt.state, .active)
        XCTAssertEqual(receipt.watermark, 4)
        let grant = try XCTUnwrap(receipt.grant)
        XCTAssertEqual(grant.grantId, grantKey)
        XCTAssertEqual(grant.mode, .coarse)
        XCTAssertEqual(grant.expiresAtMs, 1_800_000_900_000)
        XCTAssertTrue(grant.matches(create(), ownerId: 1))
    }

    func testCreateWithoutTheWriteApprovalIsNotSent() async throws {
        let t = Recorder()
        do {
            _ = try await service(t, operations: [.context, .owned, .received, .events, .requestStatus]).create(create())
            XCTFail("unapproved write sent")
        } catch {
            XCTAssertEqual(error as? PersonalLocationShareFailure, .unapprovedWrite)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testRequestStatusIsGetByRequestKeyAndDecodesReceipt() async throws {
        let t = Recorder()
        t.reply = envelope(receiptJSON)
        let receipt = try await service(t).requestStatus(requestKey: shareKey)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/requests/" + shareKey)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.state, .active)
        XCTAssertEqual(receipt.requestHash, "opaque")
    }

    func testRevokeIsPostWithEmptyJSONAndDecodesRevokedReceipt() async throws {
        let t = Recorder()
        t.reply = envelope("{\"requestKey\":\"\(shareKey)\",\"known\":true,\"state\":\"REVOKED\",\"requestHash\":null,\"grant\":null,\"serverNowMs\":1800000002000,\"watermark\":5}")
        let receipt = try await service(t).revoke(requestKey: shareKey)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/requests/" + shareKey + "/revoke")
        XCTAssertEqual(try bodyKeys(request), [])
        XCTAssertEqual(receipt.state, .revoked)
        XCTAssertTrue(receipt.state.isTerminal)
        XCTAssertNil(receipt.grant)
        XCTAssertEqual(receipt.watermark, 5)
    }

    func testOwnedIsGetWithoutQueryAndDecodesGrants() async throws {
        let t = Recorder()
        t.reply = envelope("{\"ownerId\":1,\"serverNowMs\":1800000001000,\"grants\":[\(grantJSON)]}")
        let value = try await service(t).owned()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/owned")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(value.ownerId, 1)
        XCTAssertEqual(value.grants.count, 1)
        XCTAssertEqual(value.grants.first?.recipientId, 2)
        XCTAssertEqual(value.grants.first?.status, .active)
    }

    func testReceivedIsGetWithoutQueryAndDecodesSnapshotEntriesAndLeases() async throws {
        let t = Recorder()
        let incoming = grantJSON.replacingOccurrences(of: "\"ownerId\":1,\"recipientId\":2", with: "\"ownerId\":2,\"recipientId\":1")
        let observation = "{\"grantId\":\"\(grantKey)\",\"ownerId\":2,\"recipientId\":1,\"sequence\":7,\"observedAtMs\":1800000000500,\"datum\":\"WGS84\",\"mode\":\"COARSE\",\"latitude\":30.25,\"longitude\":120.16,\"stale\":false,\"version\":1,\"watermark\":4}"
        t.reply = envelope("{\"recipientId\":1,\"serverNowMs\":1800000001000,\"cursor\":9,\"displayLeaseUntilMs\":1800000041000,\"refreshAfterMs\":20000,\"staleAfterMs\":30000,\"policyId\":\"FRIEND_SHARE\",\"policyVersion\":3,\"policyDigest\":\"\(digest)\",\"entries\":[{\"grant\":\(incoming),\"observation\":\(observation)}]}")
        let value = try await service(t).received()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/received")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(value.cursor, 9)
        XCTAssertEqual(value.displayLeaseUntilMs, 1_800_000_041_000)
        XCTAssertEqual(value.refreshAfterMs, 20000)
        XCTAssertEqual(value.entries.count, 1)
        let entry = try XCTUnwrap(value.entries.first)
        XCTAssertEqual(entry.grant.ownerId, 2)
        XCTAssertEqual(entry.grant.recipientId, 1)
        XCTAssertEqual(entry.observation?.sequence, 7)
        XCTAssertEqual(entry.observation?.mode, .coarse)
        XCTAssertEqual(entry.observation?.latitude, 30.25)
        XCTAssertEqual(entry.observation?.stale, false)
    }

    func testReceivedEventsIsGetWithCursorAndDecodesKindsAndReset() async throws {
        let t = Recorder()
        t.reply = envelope("{\"recipientId\":1,\"serverNowMs\":1800000001000,\"cursor\":11,\"resetRequired\":false,\"refreshAfterMs\":20000,\"events\":[{\"grantId\":\"\(grantKey)\",\"version\":2,\"watermark\":5,\"kind\":\"UPDATED\"},{\"grantId\":\"\(grantKey)\",\"version\":3,\"watermark\":6,\"kind\":\"INVALIDATED\"}]}")
        let value = try await service(t).events(cursor: 9)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/received/events")
        XCTAssertEqual(queryNames(request), ["cursor"])
        XCTAssertEqual(request.url?.query, "cursor=9")
        XCTAssertEqual(value.cursor, 11)
        XCTAssertFalse(value.resetRequired)
        XCTAssertEqual(value.events.map(\.kind), [.updated, .invalidated])
        XCTAssertEqual(value.events.map(\.watermark), [5, 6])
    }

    func testPublishIsPostJSONToGrantObservationsAndDecodesSequence() async throws {
        let t = Recorder()
        t.reply = envelope("{\"grantId\":\"\(grantKey)\",\"sequence\":8,\"version\":1,\"watermark\":4,\"observedAtMs\":1800000020000,\"ownerLeaseUntilMs\":1800000080000}")
        let sample = PersonalLocationSharePublish(sequence: 8, observedAtMs: 1_800_000_020_000, datum: "WGS84", latitude: 30.25, longitude: 120.16, foreground: true)
        let value = try await service(t).publish(grantId: grantKey, observation: sample, synthetic: false)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/location-share/personal/grants/" + grantKey + "/observations")
        XCTAssertEqual(try bodyKeys(request), ["sequence", "observedAtMs", "datum", "latitude", "longitude", "foreground"])
        XCTAssertEqual(value.grantId, grantKey)
        XCTAssertEqual(value.sequence, 8)
        XCTAssertEqual(value.ownerLeaseUntilMs, 1_800_000_080_000)
    }
}

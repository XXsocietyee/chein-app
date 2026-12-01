import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/publish/home` and `api/publisher/identity{,/status}`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// `api/publish/home` is pinned through `PublishingService.read(.capability)` behind `PublishingApprovedReadTransport`,
/// which is what `PublishTabRootView.loadPublishHome` uses (`ProjectEditHTTPService.preflight` sends the same empty JSON post).
/// Identity status is pinned through both App senders (`PublishingService.identityRegistered` and
/// `PublisherIdentityRegistrationService.status`). Identity registration is a write: request shape only.
@MainActor final class K60PublishContractTests: XCTestCase {
    private final class K60PublishRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data("{\"code\":200}".utf8) : replies.removeFirst(), 200)
        }
    }

    @MainActor private final class K60PublishJournal: OperationPendingJournal {
        var records: [String: OperationPendingRecord] = [:]
        func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? { records[ownerKey + targetKey] }
        func write(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = record }
        func clear(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = nil }
    }

    private let k60PublishBase = URL(string: "https://publish-k60.test")!
    private let k60PublishToken = "k60-publish-token"

    private func k60PublishSession() -> PublishingSession {
        PublishingSession(namespace: "k60-publish", accountID: 6010, epoch: UUID(), role: "club", region: .china)
    }

    private func k60PublishJSONBody(_ request: URLRequest) throws -> [String: Any] {
        let bodyData = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
    }

    private func k60PublishReadService(_ recorder: K60PublishRecorder, session: PublishingSession, paths: Set<String>) throws -> PublishingService {
        let configuration = try APIConfiguration(baseURL: k60PublishBase)
        let credential = try PublishingCredentials(session: session, token: k60PublishToken)
        let grant = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: session.accountID, paths: paths)
        let guarded = PublishingApprovedReadTransport(configuration: configuration, approval: grant, transport: recorder, currentCredentials: { credential })
        return PublishingService(configuration: configuration, transport: guarded, credentials: { credential })
    }

    private func k60PublishIdentityService(_ recorder: K60PublishRecorder, session: PublishingSession) throws -> PublisherIdentityRegistrationService {
        let configuration = try APIConfiguration(baseURL: k60PublishBase)
        let credential = try PublishingCredentials(session: session, token: k60PublishToken)
        let readGrant = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: session.accountID, paths: [PublisherIdentityRegistrationWire.statusPath])
        let registerGrant = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: session.accountID, paths: [PublisherIdentityRegistrationWire.registerPath])
        let grants = PublisherIdentityRegistrationGrants(read: readGrant, register: registerGrant)
        return PublisherIdentityRegistrationService(configuration: configuration, transport: recorder, grants: grants,
            journal: K60PublishJournal(), session: session, credentials: { credential })
    }

    /// Generated checksum fixture with a nonexistent region prefix, not a person's identifier.
    private var k60PublishSyntheticID: String {
        let digits = Array("00000020000101000")
        let weights = [7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2]
        let sum = (0..<17).reduce(0) { $0 + (digits[$1].wholeNumberValue ?? 0) * weights[$1] }
        return String(digits) + String(Array("10X98765432")[sum % 11])
    }

    // MARK: api/publish/home

    func testPublishHomeIsEmptyJSONPostAndDecodesRoleQuotaAndPermission() async throws {
        let recorder = K60PublishRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"role":"club","quota":{"themesRemaining":3},"permission":{"canSimplePublish":true,"canProPublish":false}}}"#.utf8)]
        let session = k60PublishSession()
        let service = try k60PublishReadService(recorder, session: session, paths: ["api/publish/home"])
        let value = try await service.read(.capability, session: session)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/publish/home")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60PublishToken)
        let body = try k60PublishJSONBody(request)
        XCTAssertTrue(body.isEmpty)
        let object = try XCTUnwrap(value.object)
        let capability = PublishingCapability(object)
        XCTAssertEqual(capability.role, "club")
        XCTAssertTrue(capability.activity)
        XCTAssertEqual(capability.remaining, 3)
        XCTAssertFalse(capability.quotaExhausted)
        XCTAssertTrue(capability.simple)
        XCTAssertFalse(capability.pro)
        XCTAssertEqual(object["permission"]?.object?["canProPublish"], ProjectEditJSON.bool(false))
    }

    // MARK: api/publisher/identity/status

    func testIdentityStatusIsEmptyJSONPostAndDecodesRegisteredBoolean() async throws {
        let recorder = K60PublishRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"registered":true}}"#.utf8)]
        let session = k60PublishSession()
        let service = try k60PublishReadService(recorder, session: session, paths: ["api/publisher/identity/status"])
        let registered = try await service.identityRegistered(session: session)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/publisher/identity/status")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60PublishToken)
        let body = try k60PublishJSONBody(request)
        XCTAssertTrue(body.isEmpty)
        XCTAssertTrue(registered)
    }

    func testIdentityStatusThroughRegistrationServiceDecodesFalse() async throws {
        let recorder = K60PublishRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"registered":false}}"#.utf8)]
        let service = try k60PublishIdentityService(recorder, session: k60PublishSession())
        service.activate()
        XCTAssertTrue(service.configured)
        let registered = try await service.status()
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/publisher/identity/status")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertFalse(registered)
    }

    // MARK: api/publisher/identity (write: request shape only)

    func testIdentityRegisterIsJSONPostWithFourFieldsAfterStatusPreflight() async throws {
        let recorder = K60PublishRecorder()
        recorder.replies = [
            Data(#"{"code":200,"data":{"registered":false}}"#.utf8),
            Data(#"{"code":200,"data":{"registered":true}}"#.utf8)
        ]
        let service = try k60PublishIdentityService(recorder, session: k60PublishSession())
        service.activate()
        let review = try service.prepare(name: "演示", idCard: k60PublishSyntheticID, consent: true, currentYear: 2026)
        XCTAssertEqual(review.request.path, "api/publisher/identity")
        XCTAssertEqual(review.request.encoding, .json)
        _ = await service.submit(review)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" }, ["/api/publisher/identity/status", "/api/publisher/identity"])
        let request = try XCTUnwrap(recorder.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60PublishToken)
        let body = try k60PublishJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["realName", "idCard", "consent", "source"])
        XCTAssertEqual(body["realName"] as? String, "演示")
        XCTAssertEqual(body["idCard"] as? String, k60PublishSyntheticID)
        XCTAssertEqual(body["consent"] as? Bool, true)
        XCTAssertEqual(body["source"] as? String, "topic_publish")
    }
}

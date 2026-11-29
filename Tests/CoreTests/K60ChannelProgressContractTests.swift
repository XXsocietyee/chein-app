import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/progress/meter`, `api/progress/requests[/{id}]` and `api/privacy/progress`.
/// The App's channel progress page (`AppSession.makeNativeChannelProgressFlow`) drives `NativeChannelProgressService`
/// behind `NativeChannelProgressFinalForward`: meter, channel-scoped privacy read (`channel_id` query), privacy save
/// (JSON POST) and the per-request receipt `api/progress/requests/{requestId}`. The second Core sender of
/// `api/privacy/progress` is `NativeProgressPrivacyService` with a USER target (settings shape, no query); its
/// receipt read is `api/progress/requests?request_id=`. The App builds that service only with a CHANNEL target,
/// so its receipt read is the path it actually sends; the USER read/write is pinned here as the other sender.
@MainActor final class K60ChannelProgressContractTests: XCTestCase {
    private final class K60ChannelProgressRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [(Data, Int)] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return replies.isEmpty ? (Data("{\"code\":200}".utf8), 200) : replies.removeFirst()
        }
    }

    private let k60ChannelProgressBase = URL(string: "https://progress-k60.test/")!
    private let k60ChannelProgressToken = "k60-progress-token"

    private func k60ChannelProgressService(_ recorder: K60ChannelProgressRecorder) throws -> NativeChannelProgressService {
        NativeChannelProgressService(configuration: try APIConfiguration(baseURL: k60ChannelProgressBase), transport: recorder)
    }

    private func k60ChannelProgressEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func k60ChannelProgressQuery(_ request: URLRequest) -> [URLQueryItem] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return parts.queryItems ?? []
    }

    private func k60ChannelProgressBody(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: NativeChannelProgressService (App channel progress page)

    func testMeterIsGetWithFiveMemberQueryFieldsAndDecodesMeter() async throws {
        let recorder = K60ChannelProgressRecorder()
        recorder.replies = [(k60ChannelProgressEnvelope(#"{"visible":true,"subject_id":101,"topic_id":17,"activity_id":23,"required":8,"done":5,"percent":62,"completed":false,"as_of":"2026-11-20T08:00:00Z","revision":"r7","visibility":{"aggregate":"CHANNEL","detail":"TEAM"},"current_node_id":304,"completed_node_ids":[301,302]}"#), 200)]
        let board = try NativeChannelProgressFixtures.board()
        let meter = try await k60ChannelProgressService(recorder).meter(channelID: 5, board: board, actorID: 101, token: k60ChannelProgressToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/progress/meter")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60ChannelProgressToken)
        let query = k60ChannelProgressQuery(request)
        XCTAssertEqual(query.map(\.name), ["activity_id", "channel_id", "subject_id", "subject_type", "topic_id"])
        XCTAssertEqual(query.map { $0.value ?? "" }, ["23", "5", "101", "MEMBER", "17"])
        XCTAssertTrue(meter.visible)
        XCTAssertEqual(meter.subjectId, 101)
        XCTAssertEqual(meter.topicId, 17)
        XCTAssertEqual(meter.activityId, 23)
        XCTAssertEqual(meter.required, 8)
        XCTAssertEqual(meter.done, 5)
        XCTAssertEqual(meter.percent, 62)
        XCTAssertEqual(meter.completed, false)
        XCTAssertEqual(meter.asOf, "2026-11-20T08:00:00Z")
        XCTAssertEqual(meter.revision, "r7")
        XCTAssertEqual(meter.visibility?.aggregate, "CHANNEL")
        XCTAssertEqual(meter.visibility?.detail, "TEAM")
        XCTAssertEqual(meter.currentNodeId, 304)
        XCTAssertEqual(meter.completedNodeIds, [301, 302])
    }

    func testChannelPrivacyReadIsGetWithChannelIDAndDecodesScopes() async throws {
        let recorder = K60ChannelProgressRecorder()
        recorder.replies = [(k60ChannelProgressEnvelope(#"{"aggregate_scope":"FRIEND","detail_scope":"TEAM","photo_scope":"ADMIN","leaderboard_scope":"OUT","revision":4,"updated_at":"2026-11-01T10:00:00Z","verified_at":null,"applies_to":"CHANNEL_PROGRESS","effective":{"aggregate_scope":"CHANNEL","detail_scope":"TEAM"}}"#), 200)]
        let privacy = try await k60ChannelProgressService(recorder).privacy(channelID: 5, token: k60ChannelProgressToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/privacy/progress")
        XCTAssertNil(request.httpBody)
        let query = k60ChannelProgressQuery(request)
        XCTAssertEqual(query.map(\.name), ["channel_id"])
        XCTAssertEqual(query.first?.value, "5")
        XCTAssertEqual(privacy.aggregateScope, .onlyMe)
        XCTAssertEqual(privacy.detailScope, .team)
        XCTAssertEqual(privacy.photoScope, .admin)
        XCTAssertEqual(privacy.leaderboardScope, .out)
        XCTAssertEqual(privacy.revision, 4)
        XCTAssertEqual(privacy.updatedAt, "2026-11-01T10:00:00Z")
        XCTAssertNil(privacy.verifiedAt)
        XCTAssertEqual(privacy.appliesTo, "CHANNEL_PROGRESS")
        XCTAssertEqual(privacy.effective?.aggregateScope, .channel)
        XCTAssertEqual(privacy.effective?.detailScope, .team)
    }

    func testChannelPrivacyReadWithoutChannelIsNotSent() async throws {
        let recorder = K60ChannelProgressRecorder()
        do {
            _ = try await k60ChannelProgressService(recorder).privacy(channelID: nil, token: k60ChannelProgressToken)
            XCTFail("Expected an invalid read")
        } catch {
            XCTAssertEqual(error as? NativeChannelProgressError, .invalid)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    func testChannelPrivacySaveIsJSONPostWithSnakeCaseCommandAndDecodesReceipt() async throws {
        let recorder = K60ChannelProgressRecorder()
        recorder.replies = [(k60ChannelProgressEnvelope(#"{"aggregate_scope":"SELF","detail_scope":"SELF","photo_scope":"SELF","leaderboard_scope":"OUT","revision":1,"updated_at":"2026-11-02T09:00:00Z","verified_at":null,"applies_to":"CHANNEL_PROGRESS","request_id":"original_request_0001","status":"APPLIED","replayed":false}"#), 200)]
        let command = try NativeChannelProgressFixtures.command()
        let receipt = try await k60ChannelProgressService(recorder).save(command, token: k60ChannelProgressToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/privacy/progress")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try k60ChannelProgressBody(request)
        XCTAssertEqual(Set(body.keys), ["aggregate_scope", "detail_scope", "photo_scope", "leaderboard_scope", "expected_revision", "request_id"])
        XCTAssertEqual(body["aggregate_scope"] as? String, "SELF")
        XCTAssertEqual(body["leaderboard_scope"] as? String, "OUT")
        XCTAssertEqual(body["expected_revision"] as? Int, 0)
        XCTAssertEqual(body["request_id"] as? String, "original_request_0001")
        let wire = try command.wireBody()
        XCTAssertEqual(request.httpBody, wire)
        XCTAssertEqual(receipt.requestId, "original_request_0001")
        XCTAssertEqual(receipt.status, "APPLIED")
        XCTAssertEqual(receipt.replayed, false)
        XCTAssertEqual(receipt.revision, 1)
        XCTAssertEqual(receipt.aggregateScope, .onlyMe)
        XCTAssertEqual(receipt.updatedAt, "2026-11-02T09:00:00Z")
    }

    func testRequestReceiptIsBareGetOnRequestIDPathAndDecodesAppliedReceipt() async throws {
        let recorder = K60ChannelProgressRecorder()
        recorder.replies = [(k60ChannelProgressEnvelope(#"{"aggregate_scope":"SELF","detail_scope":"SELF","photo_scope":"SELF","leaderboard_scope":"OUT","revision":2,"updated_at":"2026-11-02T09:00:00Z","verified_at":null,"applies_to":"CHANNEL_PROGRESS","request_id":"original_request_0001","status":"APPLIED","replayed":true}"#), 200)]
        let command = try NativeChannelProgressFixtures.command()
        let receipt = try await k60ChannelProgressService(recorder).receipt(command, token: k60ChannelProgressToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/progress/requests/original_request_0001")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        let value = try XCTUnwrap(receipt)
        XCTAssertEqual(value.requestId, "original_request_0001")
        XCTAssertEqual(value.status, "APPLIED")
        XCTAssertEqual(value.replayed, true)
        XCTAssertEqual(value.revision, 2)
        XCTAssertEqual(value.appliesTo, "CHANNEL_PROGRESS")
    }

    func testRequestReceiptNotFoundIsNil() async throws {
        let recorder = K60ChannelProgressRecorder()
        recorder.replies = [(Data(#"{"code":404,"error_code":"PROGRESS_REQUEST_NOT_FOUND","msg":"not found"}"#.utf8), 404)]
        let receipt = try await k60ChannelProgressService(recorder).receipt(try NativeChannelProgressFixtures.command(), token: k60ChannelProgressToken)
        XCTAssertNil(receipt)
        XCTAssertEqual(recorder.requests.first?.url?.path, "/api/progress/requests/original_request_0001")
    }

    // MARK: NativeProgressPrivacyService (App aggregate privacy flow; USER target is the other sender)

    private func k60ChannelProgressContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: k60ChannelProgressBase, role: "player",
              session: try .init(accountID: 101, epoch: 1, namespace: "k60-progress-" + UUID().uuidString, token: k60ChannelProgressToken, role: "player"))
    }

    private func k60ChannelProgressPrivacyService(_ context: RuntimeDependencyContext, target: NativeProgressPrivacyTarget,
                                                  recorder: K60ChannelProgressRecorder) throws -> NativeProgressPrivacyService {
        let endpoint = try OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace,
            accountID: context.session.accountID, paths: [target.path, NativeProgressPrivacyApproval.receiptPath])
        let approval = try NativeProgressPrivacyApproval(endpoint: endpoint, target: target, expiresAt: Date().addingTimeInterval(600), allowsWrite: true)
        return try NativeProgressPrivacyService(context: context, approval: approval, target: target, transport: recorder,
            current: { context }, currentApproval: { approval }, channelCurrent: { true }, onUnauthorized: { _ in })
    }

    private let k60ChannelProgressUserSnapshot = #"{"actor_id":101,"scope_type":"USER","scope_id":101,"aggregate_scope":"FRIEND","detail_scope":"TEAM","photo_scope":"TEAM","leaderboard_scope":"IN","updated_at":"2026-10-31 11:00:00.000001","verified_at":null,"is_default":false,"applies_to":"ALL","editable_fields":["aggregate_scope"],"can_write":true,"aggregate_verified":true}"#

    func testUserPrivacyReadIsBareGetAndDecodesSettingsSnapshot() async throws {
        let recorder = K60ChannelProgressRecorder()
        recorder.replies = [(k60ChannelProgressEnvelope(k60ChannelProgressUserSnapshot), 200)]
        let target = try NativeProgressPrivacyTarget(kind: .user, id: 101)
        let service = try k60ChannelProgressPrivacyService(try k60ChannelProgressContext(), target: target, recorder: recorder)
        let snapshot = try await service.read()
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/privacy/progress")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(snapshot.actorID, 101)
        XCTAssertEqual(snapshot.kind, .user)
        XCTAssertEqual(snapshot.scopeID, 101)
        XCTAssertEqual(snapshot.aggregate, .friend)
        XCTAssertEqual(snapshot.detail, "TEAM")
        XCTAssertEqual(snapshot.photo, "TEAM")
        XCTAssertEqual(snapshot.leaderboard, "IN")
        XCTAssertEqual(snapshot.updatedAt, "2026-10-31 11:00:00.000001")
        XCTAssertFalse(snapshot.isDefault)
        XCTAssertEqual(snapshot.editableFields, ["aggregate_scope"])
        XCTAssertTrue(snapshot.canWrite)
        XCTAssertEqual(snapshot.aggregateReadState, .configuredConsumerConfirmed)
    }

    func testUserPrivacyWriteIsJSONPostWithAggregateOnlyBodyAndDecodesReceipt() async throws {
        let recorder = K60ChannelProgressRecorder()
        let decoded = try JSONDecoder().decode(NativeProgressPrivacySnapshot.self, from: Data(k60ChannelProgressUserSnapshot.utf8))
        let requestID = UUID()
        let command = try NativeProgressPrivacyCommand(snapshot: decoded, aggregate: .onlySelf, requestID: requestID)
        let fingerprint = try command.fingerprint()
        recorder.replies = [(k60ChannelProgressEnvelope("{\"actor_id\":101,\"request_id\":\"\(requestID.uuidString)\",\"scope_type\":\"USER\",\"scope_id\":101,\"payload_hash\":\"\(fingerprint)\",\"outcome\":\"APPLIED\",\"reason\":\"AGGREGATE_PRIVACY_SAVED\",\"applied_updated_at\":\"2026-10-31 11:00:00.000002\"}"), 200)]
        let target = try NativeProgressPrivacyTarget(kind: .user, id: 101)
        let service = try k60ChannelProgressPrivacyService(try k60ChannelProgressContext(), target: target, recorder: recorder)
        let receipt = try await service.write(command)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/privacy/progress")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try k60ChannelProgressBody(request)
        XCTAssertEqual(Set(body.keys), ["request_id", "aggregate_scope", "expected_updated_at"])
        XCTAssertEqual(body["request_id"] as? String, requestID.uuidString)
        XCTAssertEqual(body["aggregate_scope"] as? String, "SELF")
        XCTAssertEqual(body["expected_updated_at"] as? String, "2026-10-31 11:00:00.000001")
        XCTAssertEqual(receipt.actorID, 101)
        XCTAssertEqual(receipt.requestID, requestID.uuidString)
        XCTAssertEqual(receipt.kind, .user)
        XCTAssertEqual(receipt.scopeID, 101)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.reason, "AGGREGATE_PRIVACY_SAVED")
        XCTAssertEqual(receipt.appliedUpdatedAt, "2026-10-31 11:00:00.000002")
        XCTAssertNil(receipt.appliedRevision)
    }

    func testPrivacyReceiptIsGetWithRequestIDQueryAndDecodesChannelReceipt() async throws {
        let recorder = K60ChannelProgressRecorder()
        let requestID = UUID()
        let hashText = String(repeating: "c", count: 64)
        recorder.replies = [(k60ChannelProgressEnvelope("{\"actor_id\":101,\"request_id\":\"\(requestID.uuidString)\",\"scope_type\":\"CHANNEL\",\"scope_id\":77,\"payload_hash\":\"\(hashText)\",\"outcome\":\"APPLIED\",\"reason\":\"AGGREGATE_PRIVACY_SAVED\",\"applied_updated_at\":\"2026-10-31 11:00:00.000002\",\"applied_revision\":4}"), 200)]
        let target = try NativeProgressPrivacyTarget(kind: .channel, id: 77)
        let service = try k60ChannelProgressPrivacyService(try k60ChannelProgressContext(), target: target, recorder: recorder)
        let receipt = try await service.receipt(requestID)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/progress/requests")
        XCTAssertNil(request.httpBody)
        let query = k60ChannelProgressQuery(request)
        XCTAssertEqual(query.map(\.name), ["request_id"])
        XCTAssertEqual(query.first?.value, requestID.uuidString)
        XCTAssertEqual(receipt.actorID, 101)
        XCTAssertEqual(receipt.requestID, requestID.uuidString)
        XCTAssertEqual(receipt.kind, .channel)
        XCTAssertEqual(receipt.scopeID, 77)
        XCTAssertEqual(receipt.payloadHash, hashText)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.appliedRevision, 4)
    }
}

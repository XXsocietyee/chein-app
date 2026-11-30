import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the publishing tab original-request routes:
/// `api/activity/create-requests/{submit,read,resume-post-processing}` (sender: `PublishingService.submit`,
/// `readActivityOutcome`, `resumeActivityProcessing`) and `api/ai/theme/draft/quota` (sender: `PublishingService.read(.aiQuota)`,
/// used by `PublishingAIDraftClient.quota()` and `QuickPublishSimplePageLoader`). The create routes are writes: request shape and
/// receipt decoding only, through the test's own approvals, journal and in-memory store.
@MainActor final class K60ActivityCreateRequestContractTests: XCTestCase {
    private final class K60ActivityCreateRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var handler: ((URLRequest) throws -> Data)?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard let handler else { return (Data("{\"code\":200}".utf8), 200) }
            return (try handler(request), 200)
        }
    }

    @MainActor private final class K60ActivityCreateStorage: ProjectEditDataStorage {
        var values: [String: Data] = [:]
        func read(_ key: String) throws -> Data? { values[key] }
        func write(_ data: Data, key: String) throws { values[key] = data }
        func remove(_ key: String) throws { values[key] = nil }
    }

    @MainActor private final class K60ActivityCreateJournal: OperationPendingJournal {
        var records: [String: OperationPendingRecord] = [:]
        func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? { records[ownerKey + targetKey] }
        func write(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = record }
        func clear(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = nil }
    }

    private let k60CreateBase = URL(string: "https://publish.example.test")!
    private let k60CreateToken = "k60-create-request-token"
    private let k60CreateTarget = "publishModes:activity:create"

    private func k60CreateSession() -> PublishingSession {
        PublishingSession(namespace: "k60-create-request", accountID: 6020, epoch: UUID(), role: "club", region: .china)
    }

    private func k60CreateService(_ recorder: K60ActivityCreateRecorder, session: PublishingSession, store: PublishingDraftStore,
                                  journal: K60ActivityCreateJournal, write: Bool) throws -> PublishingService {
        let configuration = try APIConfiguration(baseURL: k60CreateBase)
        let paths: Set<String> = [ActivityCreateRequestContract.submitPath, ActivityCreateRequestContract.readPath,
                                  ActivityCreateRequestContract.resumePath, "api/activity/publish", "api/publish/home"]
        let grant = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: session.accountID, paths: paths)
        let credential = try PublishingCredentials(session: session, token: k60CreateToken)
        return PublishingService(configuration: configuration, transport: recorder, approval: write ? grant : nil, journal: journal,
                                 activityReceiptApproval: grant, activityRequestStore: store, credentials: { credential })
    }

    private func k60CreateDraft() -> ActivityPublishDraft {
        var d = ActivityPublishDraft(); d.name = "城市夜跑"; d.description = "沿江五公里打卡"; d.coverURL = "https://cdn.example.test/cover.jpg"; d.addressName = "滨江公园"
        d.start = "2030-05-01 10:00:00"; d.end = "2030-05-01 12:00:00"; d.playTemplateID = .init(rawValue: 8); d.categoryIDs = [2]
        var t = ActivityPublishTicket(); t.name = "普通票"; t.price = "0"; t.stock = "2"; t.start = d.start; t.end = d.end; d.tickets = [t]; return d
    }

    nonisolated private static func k60CreateProcessing(requestId: String, digest: String, canResume: Bool, spotCheck: String) -> [String: Any] {
        let audit: [String: Any] = ["taskID": 9001, "association": "ACTIVITY", "submissionRecordID": 77,
                                    "snapshotSHA256": String(repeating: "c", count: 64), "state": "AWAITING_NEW_RECORD", "actions": ["RESUBMIT"]]
        let media: [String: Any] = ["mediaSHA256": String(repeating: "d", count: 64), "state": "WAITING", "risky": false]
        return ["protocolVersion": "original-activity-create-postprocess-v1", "requestID": requestId, "payloadSHA256": digest,
                "spotCheckState": spotCheck, "audits": [audit], "media": [media], "canResume": canResume]
    }

    nonisolated private static func k60CreateReceipt(requestId: String, digest: String, state: String, activityId: Int?, processing: [String: Any]?) -> [String: Any] {
        var data: [String: Any] = ["protocolVersion": ActivityCreateRequestContract.protocolVersion, "requestId": requestId, "payloadSHA256": digest,
                                   "state": state, "auditState": "PENDING", "auditActions": ["SUBMIT_AUDIT"], "postProcessing": "PENDING"]
        if let activityId { data["originalResult"] = ["activityId": activityId, "msg": "活动已创建"] }
        if let processing { data["processing"] = processing }
        return data
    }

    nonisolated private static func k60CreateEnvelope(_ data: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    private func k60CreateJSONBody(_ request: URLRequest) throws -> [String: Any] {
        let bodyData = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
    }

    private func k60CreateAssertJSONPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.host, "publish.example.test")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60CreateToken)
    }

    // MARK: api/activity/create-requests/submit

    func testSubmitPostsOriginalCreateEnvelopeAndDecodesCommittedReceipt() async throws {
        let recorder = K60ActivityCreateRecorder()
        recorder.handler = { request in
            if request.url?.path == "/api/publish/home" {
                return Data(#"{"code":200,"data":{"role":"club","quota":{"themesRemaining":3}}}"#.utf8)
            }
            let sent = try JSONDecoder().decode(ActivityCreateRequestContract.Submit.self, from: request.httpBody ?? Data())
            let processing = K60ActivityCreateRequestContractTests.k60CreateProcessing(requestId: sent.requestId, digest: sent.payloadSHA256, canResume: false, spotCheck: "PENDING")
            return try K60ActivityCreateRequestContractTests.k60CreateEnvelope(K60ActivityCreateRequestContractTests.k60CreateReceipt(
                requestId: sent.requestId, digest: sent.payloadSHA256, state: "COMMITTED", activityId: 4201, processing: processing))
        }
        let session = k60CreateSession()
        let store = PublishingDraftStore(storage: K60ActivityCreateStorage())
        let journal = K60ActivityCreateJournal()
        let service = try k60CreateService(recorder, session: session, store: store, journal: journal, write: true)
        let review = try await service.prepareActivity(k60CreateDraft(), session: session)
        let outcome = await service.submit(review)
        XCTAssertEqual(outcome, .acknowledged)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" }, ["/api/publish/home", "/api/publish/home", "/api/activity/create-requests/submit"])
        XCTAssertFalse(recorder.requests.contains { $0.url?.path == "/api/activity/publish" })

        let request = try XCTUnwrap(recorder.requests.last)
        k60CreateAssertJSONPost(request, path: "/api/activity/create-requests/submit")
        let body = try k60CreateJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["protocolVersion", "requestId", "payloadSHA256", "payloadBase64Chunks"])
        XCTAssertEqual(body["protocolVersion"] as? String, "original-activity-create-request-v1")
        XCTAssertEqual(body["requestId"] as? String, review.id.uuidString.lowercased())
        XCTAssertEqual((body["payloadSHA256"] as? String)?.count, 64)
        let chunks = try XCTUnwrap(body["payloadBase64Chunks"] as? [String])
        XCTAssertEqual(chunks.count, 1)
        let payload = try XCTUnwrap(Data(base64Encoded: chunks.joined()))
        let fields = try JSONDecoder().decode([String: ProjectEditJSON].self, from: payload)
        XCTAssertEqual(fields["name"], ProjectEditJSON.string("城市夜跑"))
        XCTAssertEqual(fields["addressName"], ProjectEditJSON.string("滨江公园"))
        XCTAssertEqual(fields["imgUrl"], ProjectEditJSON.string("https://cdn.example.test/cover.jpg"))
        XCTAssertEqual(fields["templateId"]?.integer, 8)
        XCTAssertEqual(fields["categoryIds"], ProjectEditJSON.string("2"))
        XCTAssertEqual(fields["tickets"]?.array?.count, 1)
        XCTAssertNil(fields["id"]); XCTAssertNil(fields["scope"]); XCTAssertNil(fields["requestId"])

        let receipt = try XCTUnwrap(try service.retainedActivityReceipt(session: session))
        XCTAssertEqual(receipt.state, "COMMITTED")
        XCTAssertTrue(receipt.committed)
        XCTAssertEqual(receipt.activityID, 4201)
        XCTAssertEqual(receipt.originalResult?.object?["msg"], ProjectEditJSON.string("活动已创建"))
        XCTAssertEqual(receipt.auditState, "PENDING")
        XCTAssertEqual(receipt.processing?.spotCheckState, "PENDING")
        XCTAssertTrue(journal.records.isEmpty)
    }

    func testSubmitIsNotSentWithoutWriteApproval() async throws {
        let recorder = K60ActivityCreateRecorder()
        recorder.handler = { _ in Data(#"{"code":200,"data":{"role":"club"}}"#.utf8) }
        let session = k60CreateSession()
        let store = PublishingDraftStore(storage: K60ActivityCreateStorage())
        let service = try k60CreateService(recorder, session: session, store: store, journal: K60ActivityCreateJournal(), write: false)
        let review = try await service.prepareActivity(k60CreateDraft(), session: session)
        let outcome = await service.submit(review)
        XCTAssertEqual(outcome, .notSent)
        XCTAssertFalse(recorder.requests.contains { $0.url?.path == "/api/activity/create-requests/submit" })
    }

    // MARK: api/activity/create-requests/read

    func testReadPostsRetainedIdentityAndDecodesReceiptWithProcessing() async throws {
        let recorder = K60ActivityCreateRecorder()
        let session = k60CreateSession()
        let store = PublishingDraftStore(storage: K60ActivityCreateStorage())
        let journal = K60ActivityCreateJournal()
        let submit = try ActivityCreateRequestContract.Submit(id: UUID(), fields: k60CreateDraft().wire())
        try store.saveActivityRequest(.init(ownerKey: session.storageKey, submit: submit), session: session, expected: nil)
        let operationID = try XCTUnwrap(UUID(uuidString: submit.requestId))
        try journal.write(.init(operationID: operationID, ownerKey: session.storageKey, targetKey: k60CreateTarget))
        let processing = Self.k60CreateProcessing(requestId: submit.requestId, digest: submit.payloadSHA256, canResume: true, spotCheck: "FAILED")
        let reply = try Self.k60CreateEnvelope(Self.k60CreateReceipt(requestId: submit.requestId, digest: submit.payloadSHA256,
                                                                     state: "COMMITTED", activityId: 4202, processing: processing))
        recorder.handler = { _ in reply }
        let service = try k60CreateService(recorder, session: session, store: store, journal: journal, write: false)
        XCTAssertTrue(service.canReadActivityReceipt)
        let receipt = try await service.readActivityOutcome(session: session)

        XCTAssertEqual(recorder.requests.count, 1)
        let request = try XCTUnwrap(recorder.requests.first)
        k60CreateAssertJSONPost(request, path: "/api/activity/create-requests/read")
        let body = try k60CreateJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["protocolVersion", "requestId", "payloadSHA256"])
        XCTAssertEqual(body["protocolVersion"] as? String, ActivityCreateRequestContract.protocolVersion)
        XCTAssertEqual(body["requestId"] as? String, submit.requestId)
        XCTAssertEqual(body["payloadSHA256"] as? String, submit.payloadSHA256)

        XCTAssertEqual(receipt.state, "COMMITTED")
        XCTAssertTrue(receipt.terminal)
        XCTAssertEqual(receipt.activityID, 4202)
        XCTAssertEqual(receipt.auditState, "PENDING")
        XCTAssertEqual(receipt.auditActions ?? [], ["SUBMIT_AUDIT"])
        XCTAssertEqual(receipt.postProcessing, "PENDING")
        let decoded = try XCTUnwrap(receipt.processing)
        XCTAssertEqual(decoded.requestID, submit.requestId)
        XCTAssertEqual(decoded.spotCheckState, "FAILED")
        XCTAssertTrue(decoded.canResume)
        XCTAssertEqual(decoded.audits.count, 1)
        XCTAssertEqual(decoded.audits.first?.taskID, 9001)
        XCTAssertEqual(decoded.audits.first?.submissionRecordID, 77)
        XCTAssertEqual(decoded.audits.first?.state, "AWAITING_NEW_RECORD")
        XCTAssertEqual(decoded.audits.first?.actions ?? [], ["RESUBMIT"])
        XCTAssertEqual(decoded.media.first?.state, "WAITING")
        XCTAssertNil(decoded.media.first?.traceSHA256)
        XCTAssertEqual(decoded.media.first?.risky, false)
        XCTAssertTrue(journal.records.isEmpty)
        XCTAssertEqual(try service.retainedActivityReceipt(session: session), receipt)
    }

    // MARK: api/activity/create-requests/resume-post-processing

    func testResumePostsRetainedIdentityAndDecodesUpdatedProcessing() async throws {
        let recorder = K60ActivityCreateRecorder()
        let session = k60CreateSession()
        let store = PublishingDraftStore(storage: K60ActivityCreateStorage())
        let journal = K60ActivityCreateJournal()
        let submit = try ActivityCreateRequestContract.Submit(id: UUID(), fields: k60CreateDraft().wire())
        let before = Self.k60CreateReceipt(requestId: submit.requestId, digest: submit.payloadSHA256, state: "COMMITTED", activityId: 4203,
            processing: Self.k60CreateProcessing(requestId: submit.requestId, digest: submit.payloadSHA256, canResume: true, spotCheck: "FAILED"))
        let retained = try JSONDecoder().decode(ActivityCreateRequestContract.Receipt.self, from: JSONSerialization.data(withJSONObject: before))
        try store.saveActivityRequest(.init(ownerKey: session.storageKey, submit: submit, receipt: retained), session: session, expected: nil)
        let reply = try Self.k60CreateEnvelope(Self.k60CreateReceipt(requestId: submit.requestId, digest: submit.payloadSHA256, state: "COMMITTED", activityId: 4203,
            processing: Self.k60CreateProcessing(requestId: submit.requestId, digest: submit.payloadSHA256, canResume: false, spotCheck: "RECORDED")))
        recorder.handler = { _ in reply }
        let service = try k60CreateService(recorder, session: session, store: store, journal: journal, write: true)
        XCTAssertTrue(service.canResumeActivityProcessing)
        let receipt = try await service.resumeActivityProcessing(session: session)

        XCTAssertEqual(recorder.requests.count, 1)
        let request = try XCTUnwrap(recorder.requests.first)
        k60CreateAssertJSONPost(request, path: "/api/activity/create-requests/resume-post-processing")
        let body = try k60CreateJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["protocolVersion", "requestId", "payloadSHA256"])
        XCTAssertEqual(body["requestId"] as? String, submit.requestId)
        XCTAssertEqual(body["payloadSHA256"] as? String, submit.payloadSHA256)

        XCTAssertTrue(receipt.committed)
        XCTAssertEqual(receipt.activityID, 4203)
        XCTAssertEqual(receipt.processing?.spotCheckState, "RECORDED")
        XCTAssertEqual(receipt.processing?.canResume, false)
        XCTAssertEqual(receipt.processing?.audits.first?.association, "ACTIVITY")
        XCTAssertEqual(try service.retainedActivityReceipt(session: session)?.processing?.spotCheckState, "RECORDED")
    }

    func testResumeIsNotSentWithoutResumableCommittedReceipt() async throws {
        let recorder = K60ActivityCreateRecorder()
        let session = k60CreateSession()
        let store = PublishingDraftStore(storage: K60ActivityCreateStorage())
        let submit = try ActivityCreateRequestContract.Submit(id: UUID(), fields: k60CreateDraft().wire())
        try store.saveActivityRequest(.init(ownerKey: session.storageKey, submit: submit), session: session, expected: nil)
        let service = try k60CreateService(recorder, session: session, store: store, journal: K60ActivityCreateJournal(), write: true)
        do { _ = try await service.resumeActivityProcessing(session: session); XCTFail("Resume sent without a committed resumable receipt") } catch {}
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/ai/theme/draft/quota

    private func k60QuotaService(_ recorder: K60ActivityCreateRecorder, session: PublishingSession) throws -> PublishingService {
        let configuration = try APIConfiguration(baseURL: k60CreateBase)
        let credential = try PublishingCredentials(session: session, token: k60CreateToken)
        let grant = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: session.accountID,
                                                  paths: [QuickPublishSimplePageContract.quotaPath])
        let guarded = PublishingApprovedReadTransport(configuration: configuration, approval: grant, transport: recorder, currentCredentials: { credential })
        return PublishingService(configuration: configuration, transport: guarded, credentials: { credential })
    }

    func testAIQuotaIsBodylessPostAndDecodesLimitedCounts() async throws {
        let recorder = K60ActivityCreateRecorder()
        recorder.handler = { _ in Data(#"{"code":200,"msg":"ok","data":{"limited":true,"remaining":2,"limit":4}}"#.utf8) }
        let session = k60CreateSession()
        let service = try k60QuotaService(recorder, session: session)
        let value = try await service.read(.aiQuota, session: session)
        XCTAssertEqual(recorder.requests.count, 1)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/ai/theme/draft/quota")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60CreateToken)
        XCTAssertTrue(PublishingAIRuntimeTransport.validates(request, feature: .publishingAIQuota, baseURL: k60CreateBase))
        let quota = try PublishingAIQuota(value)
        XCTAssertTrue(quota.limited)
        XCTAssertEqual(quota.remaining, 2)
        XCTAssertEqual(quota.limit, 4)
        XCTAssertFalse(quota.exhausted)
    }

    func testAIQuotaDecodesExhaustedAndUnlimitedShapes() async throws {
        let recorder = K60ActivityCreateRecorder()
        let exhaustedReply = Data(#"{"code":200,"data":{"limited":true,"remaining":0,"limit":4}}"#.utf8)
        let unlimitedReply = Data(#"{"code":200,"data":{"limited":false,"remaining":null,"limit":null}}"#.utf8)
        recorder.handler = { _ in exhaustedReply }
        let session = k60CreateSession()
        let service = try k60QuotaService(recorder, session: session)
        let exhaustedValue = try await service.read(.aiQuota, session: session)
        let exhausted = try PublishingAIQuota(exhaustedValue)
        XCTAssertTrue(exhausted.exhausted)
        XCTAssertEqual(exhausted.remaining, 0)
        recorder.handler = { _ in unlimitedReply }
        let unlimitedValue = try await service.read(.aiQuota, session: session)
        let unlimited = try PublishingAIQuota(unlimitedValue)
        XCTAssertFalse(unlimited.limited)
        XCTAssertNil(unlimited.remaining)
        XCTAssertNil(unlimited.limit)
        XCTAssertFalse(unlimited.exhausted)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" }, ["/api/ai/theme/draft/quota", "/api/ai/theme/draft/quota"])
    }
}

import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 23) for the project writers
/// behind MP `pages/publish/fabu` (`ProjectEditHTTPService.submit`): the MP-first original routes `api/topic/create`,
/// `api/topic/v2/create`, `api/topic/update` (sent where the paired envelope is not granted), and the paired technical
/// request `api/topic/edit-requests/submit` plus its receipt read `api/topic/edit-requests/read`.
/// Synthetic drafts, `*.test` host and a dummy token only; nothing deployed.
@MainActor final class K60TopicWriteContractTests: XCTestCase {
    private final class TopicWriteRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard let path = request.url?.path, let reply = replies[path] else { throw URLError(.notConnectedToInternet) }
            return (reply, 200)
        }
    }

    private let topicWriteBase = URL(string: "https://topic-write.test")!
    private let topicWriteCapability = Data(#"{"code":200,"msg":"ok","data":{"permission":{"canProPublish":true},"quota":{"themesRemaining":2}}}"#.utf8)
    private let topicWriteBundle: ProjectEditJSON = .object([
        "topicId": .number(7001), "auditTaskId": .number(3301), "reviewState": .string("PENDING"), "published": .bool(false),
        "bundledTemplateIds": .array([.number(41)]), "commercialAwaitingReview": .bool(false), "reviewPassed": .bool(false),
        "publicVisible": .bool(false), "contentRevisionNo": .number(1)])

    private func topicWriteSession() throws -> ProjectEditSession {
        try ProjectEditSession(accountID: 7, epoch: 1, storageNamespace: "k60-topic-write")
    }

    private func topicWriteService(_ s: ProjectEditSession, _ t: TopicWriteRecorder, _ store: ProjectEditLocalStore,
                                   paths: Set<String>) throws -> ProjectEditHTTPService {
        let configuration = try APIConfiguration(baseURL: topicWriteBase)
        let approval = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: s.storageNamespace,
                                                     accountID: s.accountID, paths: paths)
        let credentials = try ProjectEditCredentials(session: s, token: "k60-topic-write-test-token")
        return ProjectEditHTTPService(configuration: configuration, transport: t, owner: .personal, approval: approval,
                                      store: store, currentCredentials: { credentials })
    }

    private func topicWriteJSON(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    private func topicWriteEnvelope(_ data: ProjectEditJSON) throws -> Data {
        try JSONEncoder().encode(["code": ProjectEditJSON.number(200), "msg": .string("ok"), "data": data])
    }

    // MARK: api/topic/create (MP-first original route, free explore)

    func testTopicCreateIsJSONPostWithTheDraftBodyAndDecodesTheNewTopicID() async throws {
        let s = try topicWriteSession(), t = TopicWriteRecorder(), store = ProjectEditLocalStore(storage: ProjectEditMemoryStorage())
        let payload = try ProjectEditContract.payload(ProjectEditSyntheticFixtures.draft(product: .freeExplore), topicID: nil, scope: .full)
        XCTAssertEqual(try ProjectEditStoryContract.path(payload: payload, baseline: nil), "api/topic/create")
        let op = ProjectEditPending(operationID: UUID(), ownerKey: s.ownerKey, identity: try ProjectEditDraftIdentity(), payload: payload)
        try store.savePending(op, session: s)
        t.replies["/api/publish/home"] = topicWriteCapability
        t.replies["/api/topic/create"] = try topicWriteEnvelope(.number(7002))
        let result = try await topicWriteService(s, t, store, paths: ["api/topic/create"]).submit(op, session: s)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/publish/home", "/api/topic/create"])
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = topicWriteJSON(request)
        for key in ["name", "chapters", "tickets", "scope"] { XCTAssertNotNil(body[key], key) }
        for key in ["id", "requestId", "xpBudget", "revision"] { XCTAssertNil(body[key], key) }
        XCTAssertEqual(body["scope"] as? String, "")
        XCTAssertEqual(result, .acknowledged(operationID: op.operationID, topicID: 7002))
        XCTAssertEqual(try store.pending(session: s, identity: op.identity)?.dispatchStarted, true)
    }

    // MARK: api/topic/v2/create (MP-first original route, story / city)

    func testTopicV2CreateIsJSONPostWithStoryChaptersAndDecodesTheBundleAcknowledgment() async throws {
        let s = try topicWriteSession(), t = TopicWriteRecorder(), store = ProjectEditLocalStore(storage: ProjectEditMemoryStorage())
        let payload = try ProjectEditContract.payload(ProjectEditSyntheticFixtures.draft(), topicID: nil, scope: .full)
        XCTAssertEqual(try ProjectEditStoryContract.path(payload: payload, baseline: nil), "api/topic/v2/create")
        let op = ProjectEditPending(operationID: UUID(), ownerKey: s.ownerKey, identity: try ProjectEditDraftIdentity(), payload: payload)
        try store.savePending(op, session: s)
        t.replies["/api/publish/home"] = topicWriteCapability
        t.replies["/api/topic/v2/create"] = try topicWriteEnvelope(topicWriteBundle)
        let result = try await topicWriteService(s, t, store, paths: ["api/topic/v2/create"]).submit(op, session: s)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/publish/home", "/api/topic/v2/create"])
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = topicWriteJSON(request)
        XCTAssertEqual(body["publishMode"] as? String, "pro")
        XCTAssertNil(body["id"])
        let chapter = try XCTUnwrap((body["chapters"] as? [[String: Any]])?.first)
        XCTAssertNotNil(chapter["blocks"])
        XCTAssertEqual((chapter["schemaVersion"] as? NSNumber)?.intValue, 1)
        guard case .bundleAcknowledged(let operationID, let ack) = result else { return XCTFail("expected a bundle acknowledgment, got \(result)") }
        XCTAssertEqual(operationID, op.operationID)
        XCTAssertEqual(ack.topicID, 7001)
        XCTAssertEqual(ack.auditTaskID, 3301)
        XCTAssertEqual(ack.reviewState, "PENDING")
        XCTAssertFalse(ack.published)
        XCTAssertEqual(ack.bundledTemplateIDs, [41])
        XCTAssertEqual(ack.commercialAwaitingReview, false)
        XCTAssertEqual(ack.reviewPassed, false)
        XCTAssertEqual(ack.publicVisible, false)
        XCTAssertEqual(ack.contentRevisionNo, 1)
    }

    // MARK: api/topic/update (MP-first original route after a fresh edit-detail read)

    func testTopicUpdateIsJSONPostWithTopicIDAfterFreshReadbackAndAcknowledgesTheSameTopic() async throws {
        let s = try topicWriteSession(), t = TopicWriteRecorder(), store = ProjectEditLocalStore(storage: ProjectEditMemoryStorage())
        let detail = try ProjectEditRemoteFixtures.detail(product: .freeExplore)
        let baseline = try ProjectEditContract.decodeEditDetail(detail, expectedTopicID: 71, owner: .personal)
        var draft = baseline.draft
        draft.name = "Owned fixture route, renamed"
        let payload = try ProjectEditContract.payload(draft, topicID: 71, scope: .full, baseline: baseline)
        XCTAssertEqual(try ProjectEditStoryContract.path(payload: payload, baseline: baseline), "api/topic/update")
        let op = ProjectEditPending(operationID: UUID(), ownerKey: s.ownerKey, identity: try ProjectEditDraftIdentity(topicID: 71),
                                    payload: payload, baseline: baseline)
        try store.savePending(op, session: s)
        t.replies["/api/topic/edit-detail"] = detail
        t.replies["/api/topic/update"] = try topicWriteEnvelope(.null)
        let result = try await topicWriteService(s, t, store, paths: ["api/topic/update", "api/topic/v2/update"]).submit(op, session: s)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/topic/edit-detail", "/api/topic/update"])
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = topicWriteJSON(request)
        XCTAssertEqual((body["id"] as? NSNumber)?.intValue, 71)
        XCTAssertEqual(body["name"] as? String, "Owned fixture route, renamed")
        XCTAssertEqual((body["chapters"] as? [Any])?.count, baseline.draft.chapters.count)
        XCTAssertEqual((body["tickets"] as? [Any])?.count, baseline.draft.tickets.count)
        XCTAssertEqual(result, .acknowledged(operationID: op.operationID, topicID: 71))
    }

    // MARK: api/topic/edit-requests/submit + api/topic/edit-requests/read (paired technical request)

    func testEditRequestSubmitWrapsTheOriginalBodyAndReadReturnsTheCommittedReceipt() async throws {
        let s = try topicWriteSession(), t = TopicWriteRecorder(), store = ProjectEditLocalStore(storage: ProjectEditMemoryStorage())
        let payload = try ProjectEditContract.payload(ProjectEditSyntheticFixtures.draft(), topicID: nil, scope: .full)
        let op = ProjectEditPending(operationID: UUID(), ownerKey: s.ownerKey, identity: try ProjectEditDraftIdentity(), payload: payload)
        try store.savePending(op, session: s)
        let expected = try ProjectEditRequestContract.Submit(operationID: op.operationID, originalPath: "api/topic/v2/create", payload: payload)
        t.replies["/api/publish/home"] = topicWriteCapability
        t.replies["/api/topic/edit-requests/submit"] = try projectOriginalTestReceipt(expected, original: topicWriteBundle)
        t.replies["/api/topic/edit-requests/read"] = try projectOriginalTestReceipt(expected, original: topicWriteBundle)
        let service = try topicWriteService(s, t, store, paths: ["api/topic/v2/create", ProjectEditRequestContract.submitPath,
                                                                  ProjectEditRequestContract.readPath])
        let submitted = await service.submit(op, session: s)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/publish/home", "/api/topic/edit-requests/submit"])
        let submit = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(submit.httpMethod, "POST")
        XCTAssertNil(submit.url?.query)
        XCTAssertEqual(submit.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let submitBody = topicWriteJSON(submit)
        XCTAssertEqual(Set(submitBody.keys), ["protocolVersion", "requestId", "originalPath", "payloadSHA256", "payloadBase64Chunks"])
        XCTAssertEqual(submitBody["protocolVersion"] as? String, "original-project-edit-request-v1")
        XCTAssertEqual(submitBody["requestId"] as? String, op.operationID.uuidString.lowercased())
        XCTAssertEqual(submitBody["originalPath"] as? String, "api/topic/v2/create")
        XCTAssertEqual(submitBody["payloadSHA256"] as? String, expected.payloadSHA256)
        let sent = try JSONDecoder().decode(ProjectEditRequestContract.Submit.self, from: try XCTUnwrap(submit.httpBody))
        XCTAssertTrue(sent.matches(operationID: op.operationID, originalPath: "api/topic/v2/create", payload: payload))
        guard case .committedReceipt(let submitID, let submitTopic, let submitBundle) = submitted else { return XCTFail("expected a committed receipt, got \(submitted)") }
        XCTAssertEqual(submitID, op.operationID)
        XCTAssertEqual(submitTopic, 7001)
        XCTAssertEqual(submitBundle?.auditTaskID, 3301)

        let dispatched = try XCTUnwrap(try store.pending(session: s, identity: op.identity))
        XCTAssertEqual(dispatched.serverRequest, expected)
        let read = try await service.terminalReceipt(operation: dispatched, session: s)
        XCTAssertEqual(t.requests.count, 3)
        let readRequest = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(readRequest.httpMethod, "POST")
        XCTAssertEqual(readRequest.url?.path, "/api/topic/edit-requests/read")
        XCTAssertNil(readRequest.url?.query)
        let readBody = topicWriteJSON(readRequest)
        XCTAssertEqual(Set(readBody.keys), ["protocolVersion", "requestId", "originalPath", "payloadSHA256", "scope"])
        XCTAssertNil(readBody["payloadBase64Chunks"])
        XCTAssertEqual(readBody["scope"] as? String, "")
        XCTAssertEqual(readBody["requestId"] as? String, expected.requestId)
        guard case .committedReceipt(_, let readTopic, let readBundle)? = read else { return XCTFail("expected a committed read receipt") }
        XCTAssertEqual(readTopic, 7001)
        XCTAssertEqual(readBundle?.reviewState, "PENDING")
        XCTAssertEqual(readBundle?.bundledTemplateIDs, [41])
    }

    // MARK: api/topic/v2/update (whitelisted edit of a topic whose chapters already carry story blocks)

    func testTopicV2UpdateIsJSONPostWithWhitelistedBodyAfterFreshReadbackAndDecodesTheBundleAcknowledgment() async throws {
        let s = try topicWriteSession(), t = TopicWriteRecorder(), store = ProjectEditLocalStore(storage: ProjectEditMemoryStorage())
        let detail = try ProjectEditRemoteFixtures.detail(product: .city, scope: .whitelist)
        let baseline = try ProjectEditContract.decodeEditDetail(detail, expectedTopicID: 71, owner: .personal)
        XCTAssertEqual(baseline.scope, .whitelist)
        var draft = baseline.draft
        draft.name = "Owned fixture route, story renamed"
        let payload = try ProjectEditContract.payload(draft, topicID: 71, scope: .whitelist)
        XCTAssertEqual(try ProjectEditStoryContract.path(payload: payload, baseline: baseline), "api/topic/v2/update")
        let op = ProjectEditPending(operationID: UUID(), ownerKey: s.ownerKey, identity: try ProjectEditDraftIdentity(topicID: 71),
                                    payload: payload, baseline: baseline)
        try store.savePending(op, session: s)
        let ack: ProjectEditJSON = .object([
            "topicId": .number(71), "auditTaskId": .number(3302), "reviewState": .string("PENDING"), "published": .bool(true),
            "bundledTemplateIds": .array([]), "commercialAwaitingReview": .bool(false), "reviewPassed": .bool(true),
            "publicVisible": .bool(true), "contentRevisionNo": .number(4)])
        t.replies["/api/topic/edit-detail"] = detail
        t.replies["/api/topic/v2/update"] = try topicWriteEnvelope(ack)
        let result = try await topicWriteService(s, t, store, paths: ["api/topic/v2/update"]).submit(op, session: s)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/topic/edit-detail", "/api/topic/v2/update"])
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = topicWriteJSON(request)
        XCTAssertEqual(Set(body.keys), Set(ProjectEditContract.whitelist + ["id"]))
        XCTAssertEqual((body["id"] as? NSNumber)?.intValue, 71)
        XCTAssertEqual(body["name"] as? String, "Owned fixture route, story renamed")
        XCTAssertNil(body["chapters"])
        XCTAssertNil(body["tickets"])
        guard case .bundleAcknowledged(let operationID, let acknowledgment) = result else { return XCTFail("expected a bundle acknowledgment, got \(result)") }
        XCTAssertEqual(operationID, op.operationID)
        XCTAssertEqual(acknowledgment.topicID, 71)
        XCTAssertEqual(acknowledgment.auditTaskID, 3302)
        XCTAssertEqual(acknowledgment.reviewState, "PENDING")
        XCTAssertTrue(acknowledgment.published)
        XCTAssertEqual(acknowledgment.bundledTemplateIDs, [])
        XCTAssertEqual(acknowledgment.publicVisible, true)
        XCTAssertEqual(acknowledgment.contentRevisionNo, 4)
    }
}

import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/project/{home,my,players}` and `api/project/state-requests/{context,read,submit}`.
/// Senders the App uses:
/// - `api/project/my`: `CreatorContentService.projects` (MP `subpackageA/pages/myproject`, App `CreatorContentViews`) and
///   `PublishingService.read(.projects)` (App `PublishingManagementViews`). `MerchantService.projects` and
///   `MerchantContentService.load(.projects)` send the same multipart route with `scope=MERCHANT`.
/// - `api/project/home`: `MerchantContentService.load(.project)` (App `ClubDetailR8Mounts`, MP `merchantinfo`) and
///   `PlayerGapService.circleHostTopic` (App `CircleThemeHostSection`, personal `scope: ""`).
/// - `api/project/players`: `MerchantContentService.loadOrdinaryMerchantParticipants` (App `MerchantReading`).
/// - state requests: `PublishingService.prepareProject` / `submit` / `readStateOutcome` (App `PublishingManagementViews`).
///   The submit is a durable-journal write; only its request shape is pinned.
@MainActor final class K60ProjectContractTests: XCTestCase {
    private final class K60ProjectRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        var handler: ((URLRequest) throws -> Data)?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            if let handler { return (try handler(request), 200) }
            guard !replies.isEmpty else { throw URLError(.badServerResponse) }
            return (replies.removeFirst(), 200)
        }
    }

    @MainActor private final class K60ProjectStorage: ProjectEditDataStorage {
        var values: [String: Data] = [:]
        func read(_ key: String) throws -> Data? { values[key] }
        func write(_ data: Data, key: String) throws { values[key] = data }
        func remove(_ key: String) throws { values[key] = nil }
    }

    @MainActor private final class K60ProjectJournal: OperationPendingJournal {
        var records: [String: OperationPendingRecord] = [:]
        func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? { records[ownerKey + targetKey] }
        func write(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = record }
        func clear(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = nil }
    }

    private let k60ProjectBase = URL(string: "https://project-k60.test/")!
    private let k60ProjectToken = "k60-project-token"
    private let k60ProjectBaselineHash = String(repeating: "a", count: 64)

    private func k60ProjectEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func k60ProjectFormFields(_ request: URLRequest) -> [String: String] {
        var result: [String: String] = [:]
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return result }
        for part in text.components(separatedBy: "name=\"").dropFirst() {
            guard let close = part.range(of: "\"") else { continue }
            let key = String(part[..<close.lowerBound])
            let rest = part[close.upperBound...]
            guard let start = rest.range(of: "\r\n\r\n") else { continue }
            let tail = rest[start.upperBound...]
            let end = tail.range(of: "\r\n")?.lowerBound ?? tail.endIndex
            result[key] = String(tail[..<end])
        }
        return result
    }

    private func k60ProjectJSONBody(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: api/project/my

    func testMyProjectsCreatorReadIsMultipartPostAndDecodesCardFields() async throws {
        let recorder = K60ProjectRecorder()
        recorder.replies = [k60ProjectEnvelope(#"""
        {"rows":[
          {"id":70,"bizType":"topic","title":"  West Lake loop ","cover":"https://cdn.project-k60.test/70.png","projectTypeText":"Theme","state":"running","stateText":"Running","publishStatus":"online","signupCount":12,"viewCount":340,"ownerType":"member","acceptStatus":"clubOpen","acceptStatusText":"Waiting for a club","startTime":"2026-12-01 09:00","endTime":"2026-12-01 18:00","addressName":"  Broken Bridge ","latitude":"30.259","longitude":120.151,"pendingVerifyCount":3},
          {"id":71,"bizType":"activity","title":"Night run","viewCount":null,"ownerType":"club","clubId":9}
        ],"total":"2"}
        """#)]
        let service = CreatorContentService(configuration: try APIConfiguration(baseURL: k60ProjectBase), transport: recorder)
        let page = try await service.projects(token: k60ProjectToken)
        XCTAssertEqual(recorder.requests.count, 1)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/project/my")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60ProjectToken)
        let fields = k60ProjectFormFields(request)
        XCTAssertEqual(Set(fields.keys), ["type", "state", "ownerType", "pageNum", "pageSize"])
        XCTAssertEqual(fields["type"], "all")
        XCTAssertEqual(fields["state"], "all")
        XCTAssertEqual(fields["ownerType"], "all")
        XCTAssertEqual(fields["pageNum"], "1")
        XCTAssertEqual(fields["pageSize"], "200")
        XCTAssertEqual(page.total, 2)
        XCTAssertNil(page.serverScope)
        XCTAssertEqual(page.rows.map(\.id), ["topic:70", "activity:71"])
        let first = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(first.title, "West Lake loop")
        XCTAssertEqual(first.cover, "https://cdn.project-k60.test/70.png")
        XCTAssertEqual(first.projectTypeText, "Theme")
        XCTAssertEqual(first.state, "running")
        XCTAssertEqual(first.stateText, "Running")
        XCTAssertEqual(first.publishStatus, "online")
        XCTAssertEqual(first.signupCount, 12)
        XCTAssertEqual(first.signupCountFact, .value(12))
        XCTAssertEqual(first.viewCountFact, .value(340))
        XCTAssertEqual(first.acceptStatusText, "Waiting for a club")
        XCTAssertEqual(MyProjectListPresentation.acceptanceText(first), "Waiting for a club")
        XCTAssertEqual(first.startTime, "2026-12-01 09:00")
        XCTAssertEqual(first.endTime, "2026-12-01 18:00")
        XCTAssertEqual(first.addressName, "Broken Bridge")
        XCTAssertEqual(first.latitude, 30.259)
        XCTAssertEqual(first.longitude, 120.151)
        XCTAssertEqual(first.pendingVerifyCount, 3)
        XCTAssertEqual(first.destination, .topic(70))
        let second = try XCTUnwrap(page.rows.last)
        XCTAssertEqual(second.signupCountFact, .unknown)
        XCTAssertEqual(second.viewCountFact, .unknown)
        XCTAssertEqual(second.clubID, 9)
        XCTAssertNil(second.pendingVerifyCount)
        XCTAssertEqual(second.destination, .activity(71))
    }

    func testMyProjectsPublishingReadIsMultipartPostWithPageSizeAndDecodesRows() async throws {
        let recorder = K60ProjectRecorder()
        recorder.replies = [k60ProjectEnvelope(#"{"rows":[{"id":17,"bizType":"topic","title":"Original project","state":"offline","stateText":"Offline","signupCount":0,"ownerType":"member"}],"total":1}"#)]
        let session = PublishingSession(namespace: "k60-project", accountID: 901, epoch: UUID(), role: "club", region: .china)
        let credentials = try PublishingCredentials(session: session, token: k60ProjectToken)
        let service = PublishingService(configuration: try APIConfiguration(baseURL: k60ProjectBase), transport: recorder, credentials: { credentials })
        let value = try await service.read(.projects(type: "topic", state: "offline", ownerType: "all", scope: "", pageSize: 200), session: session)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/project/my")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let fields = k60ProjectFormFields(request)
        XCTAssertEqual(Set(fields.keys), ["type", "state", "ownerType", "pageNum", "pageSize"])
        XCTAssertEqual(fields["type"], "topic")
        XCTAssertEqual(fields["state"], "offline")
        XCTAssertEqual(fields["pageSize"], "200")
        let page = try PublishingContracts.decodeProjects(value)
        XCTAssertEqual(page.total, 1)
        let row = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(row.id, "topic:17")
        XCTAssertEqual(row.title, "Original project")
        XCTAssertEqual(row.state, "offline")
        XCTAssertEqual(row.stateText, "Offline")
        XCTAssertEqual(row.ownerType, "member")
        XCTAssertEqual(row.signupCount, 0)
        XCTAssertFalse(row.online)
        XCTAssertTrue(row.canDelete)
    }

    // MARK: api/project/home

    func testProjectHomeMerchantWorkspaceIsJSONPostWithTopicAndScopeAndDecodesHome() async throws {
        let recorder = K60ProjectRecorder()
        recorder.replies = [
            k60ProjectEnvelope(MerchantContentFixtureData.access),
            k60ProjectEnvelope(#"{"role":"host","topic":{"id":70,"name":"West Lake loop","city":"Hangzhou","productType":1},"host":{"recruit":{"nodeFilled":1,"nodeTotal":2,"pendingCount":1},"players":{"paidCount":2}},"join":{"registration":{"addressName":"Atelier","status":0}}}"#)
        ]
        let session = try MerchantContentSession(accountID: 902, epoch: 1, storageScope: "k60://project", token: k60ProjectToken)
        let service = MerchantContentService(configuration: try APIConfiguration(baseURL: k60ProjectBase), transport: recorder, currentSession: { session })
        let snapshot = try await service.load(.project(topicID: 70))
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" }, ["/api/merchant/access/me", "/api/project/home"])
        let request = try XCTUnwrap(recorder.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try k60ProjectJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "scope"])
        XCTAssertEqual(body["topicId"] as? Int, 70)
        XCTAssertEqual(body["scope"] as? String, "MERCHANT")
        XCTAssertEqual(snapshot.access.merchantID, 31)
        let value = snapshot.value
        XCTAssertEqual(value["topic"]["name"].text, "West Lake loop")
        XCTAssertEqual(value["topic"]["city"].text, "Hangzhou")
        XCTAssertEqual(value["host"]["recruit"]["nodeFilled"], .integer(1))
        XCTAssertEqual(value["host"]["recruit"]["nodeTotal"], .integer(2))
        XCTAssertEqual(value["host"]["recruit"]["pendingCount"], .integer(1))
        XCTAssertEqual(value["host"]["players"]["paidCount"], .integer(2))
        XCTAssertEqual(value["join"]["registration"]["addressName"].text, "Atelier")
        XCTAssertTrue(MerchantOrdinaryParticipantsProjection.allowsHost(value))
    }

    func testProjectHomeCircleHostIsJSONPostWithEmptyScopeAndDecodesThemeFacts() async throws {
        let recorder = K60ProjectRecorder()
        recorder.replies = [k60ProjectEnvelope(#"{"host":{"recruit":{}},"topic":{"id":12,"circleThemeCode":" FITNESS ","circleReviewedAt":"2026-11-01 09:00:00"}}"#)]
        let service = PlayerGapService(baseURL: k60ProjectBase, accountID: 7, token: { "k60-project-token" }, transport: recorder)
        let topic = await service.circleHostTopic(topicID: 12)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/project/home")
        XCTAssertNil(request.url?.query)
        let body = try k60ProjectJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "scope"])
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(body["scope"] as? String, "")
        let value = try XCTUnwrap(topic)
        XCTAssertEqual(value.themeCode, "FITNESS")
        XCTAssertEqual(value.reviewedOn, "2026-11-01")
    }

    // MARK: api/project/players

    func testProjectPlayersIsJSONPostWithTopicAndScopeAndDecodesSanitizedRoster() async throws {
        let recorder = K60ProjectRecorder()
        recorder.replies = [
            k60ProjectEnvelope(#"{"active":true,"merchant":{"id":31,"name":"Synthetic Atelier"},"roleCode":"MERCHANT_OWNER","permissions":["merchant:project:manage","merchant:verify:record:read"]}"#),
            k60ProjectEnvelope(#"{"rows":[{"name":"Lin","ticketName":"Early bird","state":"arrived","phone":"13800000000"},{"name":null,"ticketName":"Standard","state":"pending"}],"summary":{"paidCount":2,"arrivedCount":1,"pendingCount":1,"contactedCount":0,"refundedCount":0},"contactVisible":true,"contactHint":"Ask before calling"}"#)
        ]
        let session = try MerchantContentSession(accountID: 902, epoch: 1, storageScope: "k60://project-players", token: k60ProjectToken)
        let service = MerchantContentService(configuration: try APIConfiguration(baseURL: k60ProjectBase), transport: recorder,
                                             currentSession: { session }, requiredMerchantID: 31)
        let snapshot = try await service.loadOrdinaryMerchantParticipants(topicID: 70)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" }, ["/api/merchant/access/me", "/api/project/players"])
        let request = try XCTUnwrap(recorder.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try k60ProjectJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "scope"])
        XCTAssertEqual(body["topicId"] as? Int, 70)
        XCTAssertEqual(body["scope"] as? String, "MERCHANT")
        XCTAssertEqual(snapshot.query, .players(topicID: 70))
        let value = snapshot.value
        let rows = try XCTUnwrap(value["rows"].array)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0]["name"].text, "Lin")
        XCTAssertEqual(rows[0]["ticketName"].text, "Early bird")
        XCTAssertEqual(rows[0]["state"].text, "arrived")
        XCTAssertEqual(rows[0]["phone"], .null)
        XCTAssertEqual(rows[1]["name"], .null)
        XCTAssertEqual(rows[1]["state"].text, "pending")
        XCTAssertEqual(value["summary"]["paidCount"], .integer(2))
        XCTAssertEqual(value["summary"]["arrivedCount"], .integer(1))
        XCTAssertEqual(value["summary"]["pendingCount"], .integer(1))
        XCTAssertEqual(value["summary"]["refundedCount"], .integer(0))
        XCTAssertEqual(value["contactVisible"], .bool(false))
        XCTAssertEqual(value["contactHint"].text, "Ask before calling")
    }

    // MARK: api/project/state-requests context, submit, read

    private func k60ProjectSession() -> PublishingSession {
        .init(namespace: "k60-project-state", accountID: 901, epoch: UUID(), role: "club", region: .china)
    }

    private func k60ProjectPublishing(_ session: PublishingSession, _ recorder: K60ProjectRecorder, _ store: PublishingDraftStore,
                                      _ journal: K60ProjectJournal) throws -> PublishingService {
        let configuration = try APIConfiguration(baseURL: k60ProjectBase)
        let paths: Set<String> = [ProjectStateRequestContract.contextPath, ProjectStateRequestContract.submitPath,
                                  ProjectStateRequestContract.readPath, "api/topic/delete", "api/topic/update_user_status"]
        let approval = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: session.accountID, paths: paths)
        let credentials = try PublishingCredentials(session: session, token: k60ProjectToken)
        return PublishingService(configuration: configuration, transport: recorder, approval: approval, journal: journal,
            activityReceiptApproval: approval, activityRequestStore: store, credentials: { credentials })
    }

    private func k60ProjectFixture() throws -> PublishingProject {
        try PublishingProject(["id": .number(17), "bizType": .string("topic"), "title": .string("Original project"),
                               "state": .string("offline"), "signupCount": .number(0), "ownerType": .string("member")])
    }

    private func k60ProjectPage(_ project: PublishingProject) throws -> Data {
        try JSONEncoder().encode(ProjectEditJSON.object(["code": .number(200), "data": .object(["rows": .array([.object(project.raw)]), "total": .number(1)])]))
    }

    private func k60ProjectContextBody(_ project: PublishingProject) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "data": ["protocolVersion": ProjectStateRequestContract.protocolVersion,
            "kind": "topic", "resourceId": 17, "title": project.title, "online": project.online, "baselineHash": k60ProjectBaselineHash]])
    }

    private func k60ProjectReceipt(_ submit: ProjectStateRequestContract.Submit, originalPath: String, state: String) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "data": ["protocolVersion": submit.protocolVersion, "requestId": submit.requestId,
            "payloadSHA256": submit.payloadSHA256, "originalPath": originalPath, "kind": "topic", "resourceId": 17, "state": state,
            "originalResult": ["applied": true]]])
    }

    func testStateContextIsJSONPostWithKindAndResourceAndDecodesContext() async throws {
        let session = k60ProjectSession(), recorder = K60ProjectRecorder()
        let store = PublishingDraftStore(storage: K60ProjectStorage()), journal = K60ProjectJournal()
        let project = try k60ProjectFixture()
        let page = try k60ProjectPage(project), context = try k60ProjectContextBody(project)
        recorder.handler = { request in request.url?.path == "/api/project/my" ? page : context }
        let service = try k60ProjectPublishing(session, recorder, store, journal)
        let review = try await service.prepareProject(project, action: .remove, query: .projects(type: "all", state: "all", ownerType: "all", scope: "", pageSize: 200), session: session)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" }, ["/api/project/my", "/api/project/state-requests/context"])
        let request = try XCTUnwrap(recorder.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try k60ProjectJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["kind", "resourceId"])
        XCTAssertEqual(body["kind"] as? String, "topic")
        XCTAssertEqual(body["resourceId"] as? Int, 17)
        let decoded = try XCTUnwrap(review.stateContext)
        XCTAssertEqual(decoded.protocolVersion, ProjectStateRequestContract.protocolVersion)
        XCTAssertEqual(decoded.kind, "topic")
        XCTAssertEqual(decoded.resourceId, 17)
        XCTAssertEqual(decoded.title, "Original project")
        XCTAssertFalse(decoded.online)
        XCTAssertEqual(decoded.baselineHash, k60ProjectBaselineHash)
        XCTAssertEqual(review.request.path, "api/topic/delete")
        XCTAssertTrue(journal.records.isEmpty)
    }

    func testStateSubmitIsJSONPostWithChunkedOriginalCommandShape() async throws {
        let session = k60ProjectSession(), recorder = K60ProjectRecorder()
        let store = PublishingDraftStore(storage: K60ProjectStorage()), journal = K60ProjectJournal()
        let project = try k60ProjectFixture()
        let page = try k60ProjectPage(project), context = try k60ProjectContextBody(project)
        recorder.handler = { request in
            if request.url?.path == "/api/project/my" { return page }
            if request.url?.path == "/api/project/state-requests/context" { return context }
            let original = try JSONDecoder().decode(ProjectStateRequestContract.Submit.self, from: request.httpBody ?? Data())
            return try self.k60ProjectReceipt(original, originalPath: "api/topic/delete", state: "COMMITTED")
        }
        let service = try k60ProjectPublishing(session, recorder, store, journal)
        let review = try await service.prepareProject(project, action: .remove, query: .projects(type: "all", state: "all", ownerType: "all", scope: "", pageSize: 200), session: session)
        let outcome = await service.submit(review)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" },
                       ["/api/project/my", "/api/project/state-requests/context", "/api/project/my", "/api/project/state-requests/submit"])
        let request = try XCTUnwrap(recorder.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try k60ProjectJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["protocolVersion", "requestId", "payloadSHA256", "payloadBase64Chunks"])
        XCTAssertEqual(body["protocolVersion"] as? String, ProjectStateRequestContract.protocolVersion)
        XCTAssertEqual(body["requestId"] as? String, review.id.uuidString.lowercased())
        XCTAssertEqual((body["payloadBase64Chunks"] as? [String])?.count, 1)
        let submit = try JSONDecoder().decode(ProjectStateRequestContract.Submit.self, from: XCTUnwrap(request.httpBody))
        let command = try XCTUnwrap(submit.command)
        XCTAssertEqual(command.originalPath, "api/topic/delete")
        XCTAssertEqual(command.resourceId, 17)
        XCTAssertEqual(command.baselineHash, k60ProjectBaselineHash)
        XCTAssertFalse(command.expectedOnline)
        XCTAssertEqual(command.fields, ["id": .string("17")])
        XCTAssertEqual(outcome, .acknowledged)
        let saved = try XCTUnwrap(store.stateRequests(session: session).first)
        XCTAssertEqual(saved.receipt?.state, "COMMITTED")
        XCTAssertEqual(saved.receipt?.applied, true)
        XCTAssertTrue(journal.records.isEmpty)
    }

    func testStateReadIsJSONPostWithOriginalIdentityAndDecodesReceipt() async throws {
        let session = k60ProjectSession(), recorder = K60ProjectRecorder()
        let store = PublishingDraftStore(storage: K60ProjectStorage()), journal = K60ProjectJournal()
        let project = try k60ProjectFixture()
        let context = try JSONDecoder().decode(ProjectStateRequestContract.Context.self, from: JSONSerialization.data(withJSONObject: [
            "protocolVersion": ProjectStateRequestContract.protocolVersion, "kind": "topic", "resourceId": 17,
            "title": project.title, "online": project.online, "baselineHash": k60ProjectBaselineHash]))
        let submit = try ProjectStateRequestContract.Submit(id: UUID(), request: PublishingContracts.project(project, action: .remove), project: project, context: context)
        let saved = ProjectStateRequestContract.Saved(ownerKey: session.storageKey, title: project.title, resource: project.resource, action: .remove, submit: submit)
        try store.saveStateRequest(saved, expected: nil, session: session)
        let operationID = try XCTUnwrap(UUID(uuidString: saved.id))
        try journal.write(.init(operationID: operationID, ownerKey: session.storageKey, targetKey: saved.targetKey))
        recorder.replies = [try k60ProjectReceipt(submit, originalPath: "api/topic/delete", state: "COMMITTED")]
        let service = try k60ProjectPublishing(session, recorder, store, journal)
        let receipt = try await service.readStateOutcome(saved, session: session)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/project/state-requests/read")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try k60ProjectJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["protocolVersion", "requestId", "payloadSHA256", "originalPath", "resourceId", "baselineHash", "expectedOnline"])
        XCTAssertEqual(body["requestId"] as? String, submit.requestId)
        XCTAssertEqual(body["payloadSHA256"] as? String, submit.payloadSHA256)
        XCTAssertEqual(body["originalPath"] as? String, "api/topic/delete")
        XCTAssertEqual(body["resourceId"] as? Int, 17)
        XCTAssertEqual(body["expectedOnline"] as? Bool, false)
        XCTAssertEqual(receipt.protocolVersion, ProjectStateRequestContract.protocolVersion)
        XCTAssertEqual(receipt.requestId, submit.requestId)
        XCTAssertEqual(receipt.originalPath, "api/topic/delete")
        XCTAssertEqual(receipt.kind, "topic")
        XCTAssertEqual(receipt.resourceId, 17)
        XCTAssertEqual(receipt.state, "COMMITTED")
        XCTAssertTrue(receipt.applied)
        XCTAssertTrue(receipt.terminal)
        XCTAssertTrue(journal.records.isEmpty)
    }
}

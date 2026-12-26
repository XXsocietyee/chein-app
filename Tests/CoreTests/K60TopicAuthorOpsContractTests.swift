import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 22) for topic author and
/// host operations: chapter recruit/finish (`ClubGovernanceService.dispatch`, MP club topic-detail), the my-project
/// topic toggle and delete (`MyProjectHTTPMutator`, MP `subpackageA/pages/myproject/index`), the topic report
/// (`UGCContentSafetyHTTPService`), the merchant host answer sheet (`ClubRemainingGapClient`, MP `pages/club/topic-story`),
/// the owner edit-detail read and the publish-check / publish-status reads (`ProjectEditHTTPService`), and the
/// refunding topic cancel (request shape only; no switch changed, nothing sent). Dummy tokens and `*.test` hosts only.
@MainActor final class K60TopicAuthorOpsContractTests: XCTestCase {
    private final class TopicOpsRecorder: ClubGovernanceOfflineTransport {
        var requests: [URLRequest] = []
        var reply = Data(#"{"code":200,"msg":"操作成功","data":null}"#.utf8)
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private final class TopicOpsStorage: ProjectEditDataStorage {
        var values: [String: Data] = [:]
        func read(_ key: String) throws -> Data? { values[key] }
        func write(_ data: Data, key: String) throws { values[key] = data }
        func remove(_ key: String) throws { values[key] = nil }
    }

    private let topicOpsBase = URL(string: "https://topic-ops.test/")!
    private let topicOpsToken = "k60-topic-ops-test-token"

    private func topicOpsEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func topicOpsMultipartNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func topicOpsText(_ request: URLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    private func topicOpsQueryNames(_ request: URLRequest) -> [String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return (parts.queryItems ?? []).map(\.name)
    }

    private func topicOpsJSON(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    // MARK: api/topic/chapter/recruit, api/topic/chapter/finish (ClubGovernanceService.dispatch, multipart)

    private func chapterDispatch(_ operation: ClubGovernanceMutation, values: [String: ClubGovernanceValue]) async throws -> URLRequest {
        let t = TopicOpsRecorder()
        let service = ClubGovernanceService(offlineConfiguration: try APIConfiguration(baseURL: topicOpsBase), offlineTransport: t, risks: [.administrative])
        let command = try ClubGovernanceCommand(operation: operation, scope: .init(clubID: 81, topicID: 91, chapterID: 151), values: values)
        let session = try ClubGovernanceSession(accountID: 701, epoch: 1, token: topicOpsToken)
        _ = try await service.dispatch(command, session: session, check: {})
        XCTAssertEqual(t.requests.count, 1)
        return try XCTUnwrap(t.requests.first)
    }

    func testChapterRecruitIsMultipartPostWithChapterEnabledAndEmptyScope() async throws {
        let request = try await chapterDispatch(.chapterRecruit, values: ["enabled": .integer(1)])
        XCTAssertEqual(ClubGovernanceMutation.chapterRecruit.path, "api/topic/chapter/recruit")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/chapter/recruit")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue((request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("multipart/form-data; boundary="))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), topicOpsToken)
        XCTAssertEqual(try topicOpsMultipartNames(request), ["chapterId", "enabled", "scope"])
        XCTAssertTrue(topicOpsText(request).contains("name=\"chapterId\"\r\n\r\n151\r\n"))
        XCTAssertTrue(topicOpsText(request).contains("name=\"enabled\"\r\n\r\n1\r\n"))
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .chapterRecruit, scope: .init(clubID: 81, chapterID: 151), values: ["enabled": .integer(2)]))
    }

    func testChapterFinishIsMultipartPostWithChapterAndEmptyScopeOnly() async throws {
        let request = try await chapterDispatch(.chapterFinish, values: [:])
        XCTAssertEqual(ClubGovernanceMutation.chapterFinish.path, "api/topic/chapter/finish")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/chapter/finish")
        XCTAssertEqual(try topicOpsMultipartNames(request), ["chapterId", "scope"])
        XCTAssertTrue(topicOpsText(request).contains("name=\"scope\"\r\n\r\n\r\n"))
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .chapterFinish, scope: .init(clubID: 81, chapterID: 151), values: ["scope": .string("MERCHANT")]))
    }

    // MARK: api/topic/update_user_status, api/topic/delete (MyProjectHTTPMutator, multipart)

    private func topicMutator(_ t: TopicOpsRecorder) throws -> MyProjectHTTPMutator {
        let config = try APIConfiguration(baseURL: topicOpsBase)
        let token = topicOpsToken
        return MyProjectHTTPMutator(configuration: { config }, transport: t, tokenProvider: { token })
    }

    func testUpdateUserStatusIsMultipartPostWithIDScopeAndExpectedUserStatus() async throws {
        let t = TopicOpsRecorder()
        let built = MyProjectMutationBuilder.request(for: .toggleOnline(biz: .topic, id: 4012, currentlyOnline: true), scope: "")
        XCTAssertEqual(built.path, "/api/topic/update_user_status")
        let mutator = try topicMutator(t)
        let outcome = await mutator.perform(built)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/update_user_status")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue((request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("multipart/form-data; boundary="))
        XCTAssertEqual(try topicOpsMultipartNames(request), ["id", "scope", "expectedUserStatus"])
        XCTAssertTrue(topicOpsText(request).contains("name=\"id\"\r\n\r\n4012\r\n"))
        XCTAssertTrue(topicOpsText(request).contains("name=\"expectedUserStatus\"\r\n\r\n1\r\n"))
        XCTAssertEqual(outcome, .done)
    }

    func testTopicDeleteIsMultipartPostWithIDAndScopeAndSurfacesServerRefusal() async throws {
        let t = TopicOpsRecorder()
        t.reply = Data(#"{"code":500,"msg":" 已有玩家购票，不能删除 ","data":null}"#.utf8)
        let built = MyProjectMutationBuilder.request(for: .delete(biz: .topic, id: 4013), scope: "MERCHANT")
        XCTAssertEqual(built.path, "/api/topic/delete")
        XCTAssertTrue(MyProjectMutation.delete(biz: .topic, id: 4013).needsConfirmation)
        let mutator = try topicMutator(t)
        let outcome = await mutator.perform(built)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/delete")
        XCTAssertEqual(try topicOpsMultipartNames(request), ["id", "scope"])
        XCTAssertTrue(topicOpsText(request).contains("name=\"scope\"\r\n\r\nMERCHANT\r\n"))
        XCTAssertEqual(outcome, .failed(message: "已有玩家购票，不能删除"))
    }

    // MARK: api/topic/report (UGCContentSafetyHTTPService, multipart {id, reason})

    func testTopicReportIsMultipartPostWithIDAndReasonLabelAndKeepsServerMessage() async throws {
        let t = TopicOpsRecorder()
        t.reply = Data(#"{"code":200,"msg":"举报已提交","data":null}"#.utf8)
        let service = UGCContentSafetyHTTPService(configuration: try APIConfiguration(baseURL: topicOpsBase), transport: t)
        let reason = UGCReportReasonOption(code: "FRAUD", label: " 诈骗 ", priority: "STANDARD")
        let message = try await service.submitReport(target: .topic(id: 4012), reason: reason, details: "", policyVersion: "COMMUNITY_REPORT_POLICY_V1", token: topicOpsToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(UGCSafetyReportTarget.topic(id: 4012).routePath, "api/topic/report")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/report")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try topicOpsMultipartNames(request), ["id", "reason"])
        XCTAssertTrue(topicOpsText(request).contains("name=\"id\"\r\n\r\n4012\r\n"))
        XCTAssertTrue(topicOpsText(request).contains("name=\"reason\"\r\n\r\n诈骗\r\n"))
        XCTAssertEqual(message, "举报已提交")
    }

    // MARK: api/topic/host-node-answer (ClubRemainingGapClient, JSON)

    func testHostNodeAnswerIsJSONPostWithTopicNodeAndScopeAndDecodesTheAnswerSheet() async throws {
        let t = TopicOpsRecorder()
        t.reply = topicOpsEnvelope(#"{"nodeId":141,"question":"Which year is carved on the tide gate?","answerReveal":"1921","hints":["Look at the left pillar","Four digits"],"feedbackText":"Right, the gate opened in 1921."}"#)
        let client = ClubRemainingGapClient(configuration: try APIConfiguration(baseURL: topicOpsBase), transport: t)
        let answer = try await client.fetchHostNodeAnswer(topicID: 91, nodeID: 141, scope: "MERCHANT", token: topicOpsToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/host-node-answer")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = topicOpsJSON(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "nodeId", "scope"])
        XCTAssertEqual(body["nodeId"] as? Int, 141)
        XCTAssertEqual(body["scope"] as? String, "MERCHANT")
        XCTAssertEqual(answer.question, "Which year is carved on the tide gate?")
        XCTAssertEqual(answer.answerReveal, "1921")
        XCTAssertEqual(answer.hints ?? [], ["Look at the left pillar", "Four digits"])
        XCTAssertEqual(answer.feedbackText, "Right, the gate opened in 1921.")
        let call = try XCTUnwrap(ClubNodeAnswerCall(clubID: nil, topicID: 91, nodeID: 141, scope: " MERCHANT "))
        XCTAssertEqual(call.path, "api/topic/host-node-answer")
        XCTAssertEqual(Set(call.fields.keys), ["topicId", "nodeId", "scope"])
    }

    // MARK: api/topic/edit-detail, api/topic/publish-check, api/topic/publish-status (ProjectEditHTTPService)

    private func topicOpsSession() throws -> ProjectEditSession {
        try ProjectEditSession(accountID: 7, epoch: 1, storageNamespace: "k60-topic-ops")
    }

    private func editService(_ t: TopicOpsRecorder, owner: ProjectEditOwner = .personal, paths: Set<String> = []) throws -> ProjectEditHTTPService {
        let session = try topicOpsSession()
        let token = topicOpsToken
        var approval: OperationEndpointApproval?
        if !paths.isEmpty {
            approval = try OperationEndpointApproval(baseURL: topicOpsBase, namespace: "k60-topic-ops", accountID: 7, paths: paths)
        }
        return ProjectEditHTTPService(configuration: try APIConfiguration(baseURL: topicOpsBase), transport: t, owner: owner,
                                      approval: approval, store: ProjectEditLocalStore(storage: TopicOpsStorage()),
                                      currentCredentials: { try? .init(session: session, token: token) })
    }

    func testEditDetailIsMultipartPostWithIDAndScopeAndDecodesTheOwnerDraft() async throws {
        let t = TopicOpsRecorder()
        t.reply = try ProjectEditRemoteFixtures.detail(product: .freeExplore)
        let session = try topicOpsSession()
        let readback = try await editService(t).readOriginalAuthorDetail(topicID: 71, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/edit-detail")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try topicOpsMultipartNames(request), ["id", "scope"])
        XCTAssertTrue(topicOpsText(request).contains("name=\"id\"\r\n\r\n71\r\n"))
        XCTAssertEqual(readback.snapshot.topicID, 71)
        XCTAssertEqual(readback.snapshot.scope, .full)
        XCTAssertEqual(readback.snapshot.draft.name, "Owned fixture route")
        XCTAssertEqual(readback.snapshot.draft.product, .freeExplore)
        XCTAssertEqual(readback.snapshot.draft.chapters.count, 1)
        XCTAssertEqual(readback.snapshot.draft.chapters.first?.name, "Owned fixture chapter")
        XCTAssertEqual(readback.snapshot.draft.chapters.first?.nodes.first?.name, "Owned fixture stop")
        XCTAssertEqual(readback.snapshot.draft.tickets.first?.name, "Free fixture ticket")
    }

    func testPublishCheckIsGetWithTopicAndScopeAndDecodesLocatedIssues() async throws {
        let t = TopicOpsRecorder()
        t.reply = topicOpsEnvelope(#"[{"level":"error","code":"NODE_NO_COORD","message":"站点缺少坐标","nodeId":22,"chapterId":11,"chapterTitle":"第一章","nodeName":"老码头","field":"node.latitude","source":"rule"},{"level":"warn","message":"建议补充封面","field":"imgUrl"}]"#)
        let session = try topicOpsSession()
        let service = try editService(t, owner: .merchant, paths: [TopicPublicationPath.check, TopicPublicationPath.status])
        XCTAssertTrue(service.supportsPublishCheck)
        let report = try await service.publishCheck(topicID: 4012, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/topic/publish-check")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(topicOpsQueryNames(request), ["topicId", "scope"])
        XCTAssertEqual(request.url?.query, "topicId=4012&scope=MERCHANT")
        XCTAssertEqual(report.topicID, 4012)
        XCTAssertEqual(report.issues.count, 2)
        XCTAssertFalse(report.structurePassed)
        let blocking = try XCTUnwrap(report.blocking.first)
        XCTAssertEqual(blocking.code, "NODE_NO_COORD")
        XCTAssertEqual(blocking.message, "站点缺少坐标")
        XCTAssertEqual(blocking.nodeID, 22)
        XCTAssertEqual(blocking.chapterID, 11)
        XCTAssertEqual(blocking.chapterTitle, "第一章")
        XCTAssertEqual(blocking.nodeName, "老码头")
        XCTAssertEqual(blocking.field, "node.latitude")
        XCTAssertEqual(blocking.source, "rule")
        XCTAssertEqual(report.advisory.first?.field, "imgUrl")
    }

    func testPublishStatusIsGetWithTopicAndScopeAndDecodesTheFiveFacts() async throws {
        let t = TopicOpsRecorder()
        t.reply = topicOpsEnvelope(#"{"draft":{"draft":false,"editable":true},"review":{"state":"PASSED","label":"审核通过","passed":true,"pending":false,"auditTaskId":3301},"visibility":{"visible":true},"sale":{"onSale":true,"lifecycleSaleOpen":true,"awaitingReview":false,"nextStep":"none"},"playable":{"playable":true,"publishedConfigVersion":4,"beta":false}}"#)
        let session = try topicOpsSession()
        let service = try editService(t, paths: [TopicPublicationPath.status])
        XCTAssertTrue(service.supportsPublicationStatus)
        let status = try await service.publicationStatus(topicID: 4012, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/topic/publish-status")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(topicOpsQueryNames(request), ["topicId", "scope"])
        XCTAssertEqual(status.draft?.isDraft, false)
        XCTAssertEqual(status.draft?.editable, true)
        XCTAssertEqual(status.review?.state, "PASSED")
        XCTAssertEqual(status.review?.label, "审核通过")
        XCTAssertEqual(status.review?.auditTaskID, 3301)
        XCTAssertEqual(status.visibility?.visible, true)
        XCTAssertEqual(status.sale?.onSale, true)
        XCTAssertEqual(status.sale?.nextStep, "none")
        XCTAssertEqual(status.playable?.publishedConfigVersion, 4)
        XCTAssertEqual(TopicPublicationHeadline.of(status), .live)
    }

    // MARK: api/topic/cancel (refunding write: request shape only, nothing sent)

    func testTopicCancelRequestShapeIsIDReasonScopeAndPreviewEpoch() throws {
        let route = try PublisherCancelRoute(.topic)
        XCTAssertEqual(route.cancelPath, "api/topic/cancel")
        XCTAssertEqual(route.previewPath, "api/topic/cancel_preview")
        let fields = try PublisherCancelFields.cancel(route: route, id: 4012, reason: "主办方取消活动", scope: "MERCHANT", epoch: 3)
        XCTAssertEqual(Set(fields.keys), ["id", "reason", "scope", "cancellationEpoch"])
        XCTAssertEqual(fields["id"], .string("4012"))
        XCTAssertEqual(fields["cancellationEpoch"], .string("3"))
        let personal = try PublisherCancelFields.cancel(route: route, id: 4012, reason: "主办方取消活动", scope: nil, epoch: nil)
        XCTAssertEqual(Set(personal.keys), ["id", "reason"])
        XCTAssertThrowsError(try PublisherCancelRoute(.template))
    }

    // MARK: theme cancellation (myproject cancelTopic / onConfirmCancelTopic)

    func testTopicCancelPreviewNeedsACountAndAnEpoch() {
        XCTAssertEqual(TopicCancelRules.preview(code: 200, message: nil, data: ["paidPlayers": 3, "cancellationEpoch": 7]),
                       .ready(paidPlayers: 3, epoch: "7"))
        XCTAssertEqual(TopicCancelRules.preview(code: 200, message: nil, data: ["paidPlayers": 0, "cancellationEpoch": "12"]),
                       .ready(paidPlayers: 0, epoch: "12"))
        XCTAssertEqual(TopicCancelRules.preview(code: 200, message: nil, data: ["paidPlayers": 3]), .incomplete)
        XCTAssertEqual(TopicCancelRules.preview(code: 200, message: nil, data: ["cancellationEpoch": 7]), .incomplete)
        XCTAssertEqual(TopicCancelRules.preview(code: 200, message: nil, data: ["paidPlayers": 3, "cancellationEpoch": "007"]), .incomplete)
        XCTAssertEqual(TopicCancelRules.preview(code: 200, message: nil, data: ["paidPlayers": 3, "cancellationEpoch": -1]), .incomplete)
        XCTAssertEqual(TopicCancelRules.preview(code: 500, message: " 主题已结束 ", data: nil), .refused(message: "主题已结束"))
        XCTAssertNil(TopicCancelRules.epoch(true))
        XCTAssertNil(TopicCancelRules.epoch("9223372036854775808"))
        XCTAssertEqual(TopicCancelRules.epoch("9223372036854775807"), "9223372036854775807")
    }

    func testTopicCancelIsDoneOnlyWithDoneTheSameEpochAndWholeCounts() {
        let done: [String: Any] = ["cancellationState": "DONE", "cancellationEpoch": 7, "refundedOrders": 4, "manualOrders": 1, "closedPendingOrders": 0]
        XCTAssertEqual(TopicCancelRules.answer(code: 200, message: nil, data: done, epoch: "7"),
                       .done(TopicCancelReceipt(refundedOrders: 4, manualOrders: 1, closedPendingOrders: 0)))
        XCTAssertEqual(TopicCancelRules.answer(code: 200, message: nil, data: done, epoch: "8"), .unconfirmed)
        var running: [String: Any] = done; running["cancellationState"] = "RUNNING"
        XCTAssertEqual(TopicCancelRules.answer(code: 200, message: nil, data: running, epoch: "7"), .unconfirmed)
        var text: [String: Any] = done; text["manualOrders"] = "1"
        XCTAssertEqual(TopicCancelRules.answer(code: 200, message: nil, data: text, epoch: "7"), .unconfirmed)
        var negative: [String: Any] = done; negative["refundedOrders"] = -1
        XCTAssertEqual(TopicCancelRules.answer(code: 200, message: nil, data: negative, epoch: "7"), .unconfirmed)
        var missing: [String: Any] = done; missing["closedPendingOrders"] = nil
        XCTAssertEqual(TopicCancelRules.answer(code: 200, message: nil, data: missing, epoch: "7"), .unconfirmed)
        XCTAssertEqual(TopicCancelRules.answer(code: 400, message: "无权限", data: nil, epoch: "7"), .refused(message: "无权限"))
        XCTAssertEqual(TopicCancelRules.answer(code: nil, message: nil, data: nil, epoch: "7"), .unconfirmed)
    }

    func testTopicCancelIntentIsKeptPerAccountScopeAndThemeUntilItsEpochIsAcknowledged() throws {
        let suite: String = "topic-cancel-" + UUID().uuidString
        let defaults: UserDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = TopicCancelIntentStore(defaults: defaults)
        XCTAssertEqual(store.peek(actor: 7, scope: "", id: 5), .none)
        let kept: TopicCancelIntent = try XCTUnwrap(store.remember(actor: 7, scope: "", id: 5, epoch: "3", count: 2))
        XCTAssertEqual(store.remember(actor: 7, scope: "", id: 5, epoch: "3", count: 2), kept, "the same intent is used again")
        XCTAssertNil(store.remember(actor: 7, scope: "", id: 5, epoch: "4", count: 2), "never a new round over a kept one")
        XCTAssertEqual(store.peek(actor: 8, scope: "", id: 5), .none, "another account has its own")
        XCTAssertEqual(store.peek(actor: 7, scope: "MERCHANT", id: 5), .none, "another scope has its own")
        XCTAssertFalse(store.acknowledge(actor: 7, scope: "", id: 5, epoch: "4"))
        XCTAssertEqual(store.peek(actor: 7, scope: "", id: 5), .intent(kept))
        XCTAssertTrue(store.acknowledge(actor: 7, scope: "", id: 5, epoch: "3"))
        XCTAssertEqual(store.peek(actor: 7, scope: "", id: 5), .none)
        defaults.set("junk", forKey: try XCTUnwrap(TopicCancelIntentStore.key(actor: 7, scope: "", id: 6)))
        XCTAssertEqual(store.peek(actor: 7, scope: "", id: 6), .unreadable)
        XCTAssertNil(store.remember(actor: 7, scope: "", id: 6, epoch: "1", count: 0))
    }

    private final class TopicCancelWire: HTTPTransport {
        var bodies: [String] = []
        var paths: [String] = []
        let answer: String
        init(answer: String) { self.answer = answer }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            paths.append(request.url?.path ?? "")
            bodies.append(String(data: request.httpBody ?? Data(), encoding: .utf8) ?? "")
            return (Data(answer.utf8), 200)
        }
    }

    func testTopicCancelSendsTheMiniProgramFieldsOnlyWithTheHostCancelRefundSwitch() async throws {
        defer { ReleaseMoneyWriteSwitch.testDerivation = nil }
        let api: APIConfiguration = try APIConfiguration(baseURL: try XCTUnwrap(URL(string: "https://api.example.com")))
        let wire = TopicCancelWire(answer: #"{"code":200,"data":{"cancellationState":"DONE","cancellationEpoch":"9","refundedOrders":2,"manualOrders":0,"closedPendingOrders":1}}"#)
        let writer = MyProjectHTTPMutator(configuration: { api }, transport: wire, tokenProvider: { "synthetic-7" })
        ReleaseMoneyWriteSwitch.testDerivation = nil
        let off: TopicCancelAnswer = await writer.cancelTopic(id: 5, scope: "", epoch: "9")
        XCTAssertEqual(off, .unavailable)
        XCTAssertTrue(wire.bodies.isEmpty, "nothing is sent while host-cancel refunds are off")
        ReleaseMoneyWriteSwitch.testDerivation = { (kind: ReleaseMoneyWriteKind) -> Bool in kind == .hostCancelRefund }
        let on: TopicCancelAnswer = await writer.cancelTopic(id: 5, scope: "", epoch: "9")
        XCTAssertEqual(on, .done(TopicCancelReceipt(refundedOrders: 2, manualOrders: 0, closedPendingOrders: 1)))
        XCTAssertEqual(wire.paths, ["/api/topic/cancel"])
        let body: String = try XCTUnwrap(wire.bodies.first)
        for (key, value) in [("id", "5"), ("reason", "主办方取消主题"), ("scope", ""), ("cancellationEpoch", "9")] {
            XCTAssertTrue(body.contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"), key)
        }
        let invalid: TopicCancelAnswer = await writer.cancelTopic(id: 5, scope: "", epoch: "x")
        XCTAssertEqual(invalid, .unavailable)
        XCTAssertEqual(wire.paths.count, 1)
    }
}

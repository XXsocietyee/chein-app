import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the personal template authoring routes
/// (`api/template/{draft,publish,delete,updateLibraryStatus,my-list,myinfo}`,
/// `api/template/author-requests/{submit,read}`, `api/template/topic-template/use`).
/// Recording transports only: nothing is sent. Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 13.
@MainActor final class K60TemplateAuthoringContractTests: XCTestCase {
    private final class AuthoringK60Wire: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [(Data, Int)] = []
        var responder: ((URLRequest) throws -> (Data, Int))?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            if let responder { return try responder(request) }
            guard !replies.isEmpty else { throw TemplateAuthoringError.uncertain }
            return replies.removeFirst()
        }
    }

    private let authoringK60Token = "k60-template-author-token"

    private func authoringK60Reply(_ text: String, _ status: Int = 200) -> (Data, Int) { (Data(text.utf8), status) }

    private func authoringK60Session() throws -> TemplateAuthoringSession {
        try TemplateAuthoringSession(accountID: 7, namespace: "k60-template-author", epoch: 1, authorizationRevision: "member")
    }

    private func authoringK60Configuration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://template-author.test")))
    }

    private func authoringK60Adapter(_ wire: AuthoringK60Wire) throws -> TemplateAuthoringAdapter {
        let session = try authoringK60Session()
        let token = authoringK60Token
        let transport = TemplateAuthoringHTTPTransport(configuration: try authoringK60Configuration(), http: wire,
            session: session, enabled: true, credentials: { (session: session, token: token) })
        return TemplateAuthoringAdapter(transport: transport)
    }

    /// Same personal draft as `TemplateAuthoringRequestRecoveryTests.draft()` (manual completion, no reward).
    private func authoringK60Draft() -> TemplateAuthoringDraft {
        var value = TemplateAuthoringDraft(title: "西湖夜游")
        value.description = "沿湖找三处夜景"; value.players = "1-2"; value.duration = 10; value.categoryId = 4
        value.finishEnabled = true; value.validationMethod = .manual; value.rewardEnabled = false
        return value
    }

    private func authoringK60Multipart(_ request: URLRequest) -> [String: String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        var values: [String: String] = [:]
        for part in text.components(separatedBy: "Content-Disposition: form-data; name=\"").dropFirst() {
            guard let close = part.range(of: "\"\r\n\r\n") else { continue }
            let key = String(part[part.startIndex..<close.lowerBound])
            let rest = part[close.upperBound...]
            let end = rest.range(of: "\r\n")?.lowerBound ?? rest.endIndex
            values[key] = String(rest[rest.startIndex..<end])
        }
        return values
    }

    private func authoringK60JSON(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func assertAuthoringK60MultipartPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertTrue((request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("multipart/form-data; boundary="))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), authoringK60Token)
    }

    // MARK: Draft and publish (pages/publish/temp/index.js saveDraft / submit)

    func testDraftIsJSONPostWithAuthoredFieldsAndDecodesMemberTemplateID() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":200,"msg":"操作成功","data":{"id":501}}"#)]
        let request = try TemplateAuthoringContract.request(authoringK60Draft(), intent: .saveDraft)
        let submission = try await authoringK60Adapter(wire).submitWithReceipt(request)
        XCTAssertEqual(submission.outcome, .acknowledged)
        XCTAssertEqual(submission.savedMemberTemplateID?.rawValue, 501)
        XCTAssertNil(submission.publishedMemberTemplateID)
        let sent = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertEqual(sent.url?.path, "/api/template/draft")
        XCTAssertNil(sent.url?.query)
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Authorization"), authoringK60Token)
        let body = try authoringK60JSON(sent)
        for key in ["title", "description", "isSync", "players", "duration", "categoryId", "validationMethod"] {
            XCTAssertNotNil(body[key], key)
        }
        XCTAssertNil(body["id"])
        XCTAssertNil(body["scope"])
        XCTAssertEqual(body["title"] as? String, "西湖夜游")
        XCTAssertEqual(body["players"] as? String, "1-2")
        XCTAssertEqual((body["duration"] as? NSNumber)?.intValue, 10)
        XCTAssertEqual((body["validationMethod"] as? NSNumber)?.intValue, 0)
    }

    func testPublishIsJSONPostWithSameFieldsAndDecodesBareMemberTemplateID() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":200,"msg":"操作成功","data":502}"#)]
        let request = try TemplateAuthoringContract.request(authoringK60Draft(), intent: .publish)
        let submission = try await authoringK60Adapter(wire).submitWithReceipt(request)
        XCTAssertEqual(submission.outcome, .acknowledged)
        XCTAssertEqual(submission.publishedMemberTemplateID?.rawValue, 502)
        XCTAssertNil(submission.savedMemberTemplateID)
        let sent = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertEqual(sent.url?.path, "/api/template/publish")
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try authoringK60JSON(sent)
        XCTAssertEqual(body["title"] as? String, "西湖夜游")
        XCTAssertEqual(body["description"] as? String, "沿湖找三处夜景")
        XCTAssertNil(body["id"])
    }

    func testDraftRefusalKeepsTheServerMessage() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":500,"msg":"模板名称已存在"}"#)]
        let request = try TemplateAuthoringContract.request(authoringK60Draft(), intent: .saveDraft)
        let submission = try await authoringK60Adapter(wire).submitWithReceipt(request)
        XCTAssertEqual(submission.outcome, .rejected(TemplateAuthoringRejection(message: "模板名称已存在", code: 500)))
        XCTAssertNil(submission.savedMemberTemplateID)
    }

    // MARK: Own shelf (pages/member/mytemplate: list, 上架/下架, 删除)

    func testMyListIsMultipartPostWithBlankFiltersAndPageAndDecodesRows() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":200,"data":{"total":2,"rows":[{"id":42,"title":"西湖夜游","description":"沿湖找三处夜景","imgUrl":"https://cdn.template.test/a.jpg","players":"1-2","duration":10,"categoryId":4,"validationMethod":0,"status":2,"publishStatus":1,"useNum":12,"packType":0},{"id":43,"title":"老街寻味","publishStatus":0,"status":1,"packType":0}]}}"#)]
        let rows = try await authoringK60Adapter(wire).listMine()
        let sent = try XCTUnwrap(wire.requests.first)
        assertAuthoringK60MultipartPost(sent, path: "/api/template/my-list")
        XCTAssertEqual(authoringK60Multipart(sent), ["is_quote": "", "keyword": "", "category_id": "", "pageNum": "1", "pageSize": "100"])
        XCTAssertEqual(rows.map(\.id), [42, 43])
        let first = try XCTUnwrap(rows.first)
        XCTAssertEqual(first.title, "西湖夜游")
        XCTAssertEqual(first.imgUrl, "https://cdn.template.test/a.jpg")
        XCTAssertEqual(first.players, "1-2")
        XCTAssertEqual(first.duration, 10)
        XCTAssertEqual(first.categoryId, 4)
        XCTAssertEqual(first.validationMethod, 0)
        XCTAssertEqual(first.status, 2)
        XCTAssertEqual(first.publishStatus, 1)
        XCTAssertEqual(first.useNum, 12)
        XCTAssertEqual(rows[1].publishStatus, 0)
    }

    func testMerchantMyListAddsScopeOnly() throws {
        let request = TemplateAuthoringContract.listMine(scope: "MERCHANT")
        XCTAssertEqual(request.path, "/api/template/my-list")
        XCTAssertFalse(request.mutates)
        XCTAssertEqual(request.body, .form(["is_quote": "", "keyword": "", "category_id": "", "pageNum": "1", "pageSize": "100", "scope": "MERCHANT"]))
    }

    func testUpdateLibraryStatusIsMultipartPostWithTemplateIDAndStatusNeverPublishStatus() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":200,"msg":"操作成功"}"#), authoringK60Reply(#"{"code":200,"msg":"操作成功"}"#)]
        let id = try XCTUnwrap(AuthoringPlayTemplateID(rawValue: 42))
        let adapter = try authoringK60Adapter(wire)
        let list = await adapter.submit(TemplateAuthoringContract.libraryStatus(id: id, current: 0))
        let delist = await adapter.submit(TemplateAuthoringContract.libraryStatus(id: id, current: 1))
        XCTAssertEqual(list, .acknowledged)
        XCTAssertEqual(delist, .acknowledged)
        XCTAssertEqual(wire.requests.count, 2)
        assertAuthoringK60MultipartPost(wire.requests[0], path: "/api/template/updateLibraryStatus")
        XCTAssertEqual(authoringK60Multipart(wire.requests[0]), ["template_id": "42", "status": "1"])
        XCTAssertEqual(authoringK60Multipart(wire.requests[1]), ["template_id": "42", "status": "3"])
        XCTAssertNil(authoringK60Multipart(wire.requests[0])["publish_status"])
        XCTAssertNil(TemplateAuthoringContract.marketStatus(id: id, target: 4))
    }

    func testDeleteIsMultipartPostWithTemplateIDOnly() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":200,"msg":"删除成功"}"#)]
        let id = try XCTUnwrap(AuthoringPlayTemplateID(rawValue: 42))
        let outcome = try await authoringK60Adapter(wire).submit(TemplateAuthoringContract.remove(id: id))
        XCTAssertEqual(outcome, .acknowledged)
        let sent = try XCTUnwrap(wire.requests.first)
        assertAuthoringK60MultipartPost(sent, path: "/api/template/delete")
        XCTAssertEqual(authoringK60Multipart(sent), ["template_id": "42"])
        XCTAssertEqual(TemplateAuthoringContract.remove(id: id, scope: "MERCHANT").body, .form(["template_id": "42", "scope": "MERCHANT"]))
    }

    // MARK: Original author request envelope (original-template-author-request-v1)

    private func authoringK60RequestService(_ wire: AuthoringK60Wire) throws -> (TemplateAuthoringRequestHTTPService, TemplateAuthoringSession) {
        let session = try authoringK60Session()
        let configuration = try authoringK60Configuration()
        let read = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: 7,
            paths: [TemplateAuthoringRequestReceipt.readPath])
        let write = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace, accountID: 7,
            paths: [TemplateAuthoringRequestReceipt.submitPath, "api/template/draft", "api/template/publish"])
        let token = authoringK60Token
        let service = TemplateAuthoringRequestHTTPService(configuration: configuration, transport: wire,
            readApproval: read, submitApproval: write, credentials: { (session: session, token: token) })
        return (service, session)
    }

    /// Echo the request identity back with an audited receipt body.
    private func authoringK60ReceiptResponder(state: String) -> (URLRequest) throws -> (Data, Int) {
        return { request in
            let body = try XCTUnwrap(request.httpBody)
            let query = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            var receipt: [String: Any] = ["protocolVersion": query["protocolVersion"] ?? "", "requestId": query["requestId"] ?? "",
                "payloadSHA256": query["payloadSHA256"] ?? "", "state": state,
                "auditState": "PENDING_REVIEW", "auditActions": ["SUBMITTED"], "postProcessing": "NONE"]
            if state == "COMMITTED" { receipt["originalResult"] = ["memberTemplateId": 42] }
            if state == "REJECTED" { receipt["originalResult"] = ["code": 400, "msg": " 模板名称已存在 "] }
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": receipt]), 200)
        }
    }

    func testAuthorRequestSubmitIsJSONPostWithEnvelopeAndDecodesCommittedReceipt() async throws {
        let wire = AuthoringK60Wire()
        wire.responder = authoringK60ReceiptResponder(state: "COMMITTED")
        let (service, session) = try authoringK60RequestService(wire)
        let request = try TemplateAuthoringContract.request(authoringK60Draft(), intent: .saveDraft)
        let submit = try TemplateAuthoringRequestReceipt.Submit(id: UUID(), command: .init(request: request))
        XCTAssertTrue(service.canSubmit(path: "/api/template/draft"))
        let receipt = try await service.submit(submit, session: session)
        let sent = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertEqual(sent.url?.path, "/api/template/author-requests/submit")
        XCTAssertNil(sent.url?.query)
        let body = try authoringK60JSON(sent)
        XCTAssertEqual(Set(body.keys), Set(["protocolVersion", "requestId", "payloadSHA256", "payloadBase64Chunks"]))
        XCTAssertEqual(body["protocolVersion"] as? String, "original-template-author-request-v1")
        XCTAssertEqual(body["requestId"] as? String, submit.requestId)
        let chunks = try XCTUnwrap(body["payloadBase64Chunks"] as? [String])
        let commandBytes = try XCTUnwrap(Data(base64Encoded: chunks.joined()))
        let command = try XCTUnwrap(try JSONSerialization.jsonObject(with: commandBytes) as? [String: Any])
        XCTAssertEqual(command["originalPath"] as? String, "api/template/draft")
        XCTAssertEqual((command["fields"] as? [String: Any])?["title"] as? String, "西湖夜游")
        XCTAssertEqual(receipt.state, "COMMITTED")
        XCTAssertTrue(receipt.committed)
        XCTAssertEqual(receipt.memberTemplateID?.rawValue, 42)
        XCTAssertEqual(receipt.requestId, submit.requestId)
        XCTAssertEqual(receipt.payloadSHA256, submit.payloadSHA256)
        XCTAssertEqual(receipt.auditState, "PENDING_REVIEW")
        XCTAssertEqual(receipt.auditActions, ["SUBMITTED"])
        XCTAssertEqual(receipt.postProcessing, "NONE")
        XCTAssertNil(receipt.merchant)
    }

    func testAuthorRequestReadIsJSONPostWithIdentityOnlyAndDecodesRejectedReason() async throws {
        let wire = AuthoringK60Wire()
        wire.responder = authoringK60ReceiptResponder(state: "REJECTED")
        let (service, session) = try authoringK60RequestService(wire)
        let request = try TemplateAuthoringContract.request(authoringK60Draft(), intent: .publish)
        let submit = try TemplateAuthoringRequestReceipt.Submit(id: UUID(), command: .init(request: request))
        XCTAssertTrue(service.canRead)
        let receipt = try await service.read(submit, session: session)
        let sent = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertEqual(sent.url?.path, "/api/template/author-requests/read")
        XCTAssertNil(sent.url?.query)
        let body = try authoringK60JSON(sent)
        XCTAssertEqual(Set(body.keys), Set(["protocolVersion", "requestId", "payloadSHA256"]))
        XCTAssertEqual(body["requestId"] as? String, submit.requestId)
        XCTAssertEqual(body["payloadSHA256"] as? String, submit.payloadSHA256)
        XCTAssertEqual(receipt.state, "REJECTED")
        XCTAssertTrue(receipt.terminal)
        XCTAssertFalse(receipt.committed)
        XCTAssertEqual(receipt.rejectionMessage, "模板名称已存在")
        XCTAssertEqual(TemplateAuthoringRequestReceipt.submitPath, "api/template/author-requests/submit")
        XCTAssertEqual(TemplateAuthoringRequestReceipt.readPath, "api/template/author-requests/read")
    }

    // MARK: Member template detail (pages/member/templatedetail, scope=my)

    func testMyInfoIsMultipartPostWithIDOnlyAndDecodesOwnTemplateDetail() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":200,"data":{"id":42,"title":"西湖夜游","description":"沿湖找三处夜景","imgUrl":"https://cdn.template.test/a.jpg,https://cdn.template.test/b.jpg","players":"1-2","duration":10,"categoryId":4,"validationMethod":0,"publishStatus":2,"status":1,"packType":0,"memberId":"7","draftStatus":1,"reason":" 封面不清晰 ","storyJson":"[{\"text\":\"夜色起\",\"tag\":\"开场\",\"imgs\":[\"https://cdn.template.test/s1.jpg\"]}]"}}"#)]
        let service = PlayerJourneyService(configuration: try authoringK60Configuration(), transport: wire, readsEnabled: true)
        let id = try XCTUnwrap(MemberPlayTemplateID(rawValue: 42))
        let detail = try await service.memberTemplate(id: id, token: authoringK60Token)
        let sent = try XCTUnwrap(wire.requests.first)
        assertAuthoringK60MultipartPost(sent, path: "/api/template/myinfo")
        XCTAssertEqual(authoringK60Multipart(sent), ["id": "42"])
        XCTAssertEqual(detail.id.rawValue, 42)
        XCTAssertEqual(detail.overview.title, "西湖夜游")
        XCTAssertEqual(detail.overview.publishStatus, 2)
        XCTAssertEqual(detail.memberID, 7)
        XCTAssertEqual(detail.draftStatus, 1)
        XCTAssertEqual(detail.reviewFeedback, "封面不清晰")
        XCTAssertEqual(detail.gallery, ["https://cdn.template.test/a.jpg", "https://cdn.template.test/b.jpg"])
        XCTAssertEqual(detail.story.count, 1)
        XCTAssertEqual(detail.story.first?.text, "夜色起")
        XCTAssertEqual(detail.story.first?.tag, "开场")
        XCTAssertEqual(detail.story.first?.images, ["https://cdn.template.test/s1.jpg"])
    }

    // MARK: Topic template use (pages/templatedetail/topic-detail useTemplate)

    func testTopicTemplateUseIsMultipartPostWithIDScopeIntentRevisionRequestIDAndDecodesCopy() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":200,"msg":"操作成功","data":{"topicId":"9001","sourceTemplateTopicId":"801","sourceContentRevisionId":77,"bindingIntent":"SAME_CITY","pendingRebindSlotKeys":["gate","bridge"],"bindingIssues":[{"slotKey":"gate","code":"NODE_CLOSED","level":"error","message":"地点已关闭"},{"slotKey":"bridge","code":"FAR","level":"warn","message":"距离较远"}]}}"#)]
        let token = authoringK60Token
        let service = TopicTemplateAdoptionService(configuration: try authoringK60Configuration(), transport: wire, token: { token })
        let request = TopicTemplateUseRequest(id: 801, scope: "MERCHANT", bindingIntent: .sameCity,
            sourceContentRevisionId: "77", requestId: "tpluse-k60-0001")
        let outcome = await service.use(request)
        let sent = try XCTUnwrap(wire.requests.first)
        assertAuthoringK60MultipartPost(sent, path: "/api/template/topic-template/use")
        XCTAssertEqual(authoringK60Multipart(sent), ["id": "801", "scope": "MERCHANT", "bindingIntent": "SAME_CITY",
            "sourceContentRevisionId": "77", "requestId": "tpluse-k60-0001"])
        guard case .copied(let receipt) = outcome else { return XCTFail("expected a copied receipt") }
        XCTAssertEqual(receipt.topicId, 9001)
        XCTAssertEqual(receipt.sourceTemplateTopicId, "801")
        XCTAssertEqual(receipt.sourceContentRevisionId, "77")
        XCTAssertEqual(receipt.bindingIntent, "SAME_CITY")
        XCTAssertEqual(receipt.pendingRebindSlotKeys, ["gate", "bridge"])
        XCTAssertEqual(receipt.bindingIssues.map(\.slotKey), ["gate", "bridge"])
        XCTAssertEqual(receipt.bindingIssues.first?.code, "NODE_CLOSED")
        XCTAssertEqual(receipt.bindingIssues.first?.message, "地点已关闭")
        XCTAssertEqual(receipt.blockingCount, 1)
        XCTAssertEqual(receipt.warningCount, 1)
    }

    func testTopicTemplateUseRefusalIsFailedWithServerMessage() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":403,"msg":"模板未上架"}"#)]
        let token = authoringK60Token
        let service = TopicTemplateAdoptionService(configuration: try authoringK60Configuration(), transport: wire, token: { token })
        let outcome = await service.use(TopicTemplateUseRequest(id: 801, scope: nil, requestId: "tpluse-k60-0002"))
        XCTAssertEqual(outcome, .failed(message: "模板未上架"))
        let sent = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(authoringK60Multipart(sent), ["id": "801", "requestId": "tpluse-k60-0002"])
    }

    /// The server's `error("该主题不是可用模板")` is code 500 inside HTTP 200: a refusal with its sentence, not unknown,
    /// so the model frees the request id and the page shows why.
    func testTopicTemplateUseCode500RefusalIsFailedWithItsSentence() async throws {
        let wire = AuthoringK60Wire()
        wire.replies = [authoringK60Reply(#"{"code":500,"msg":"该主题不是可用模板"}"#)]
        let token = authoringK60Token
        let service = TopicTemplateAdoptionService(configuration: try authoringK60Configuration(), transport: wire, token: { token })
        let outcome = await service.use(TopicTemplateUseRequest(id: 801, scope: nil, requestId: "tpluse-k60-0003"))
        XCTAssertEqual(outcome, .failed(message: "该主题不是可用模板"))
        XCTAssertEqual(wire.requests.count, 1)
    }

    /// No answer the copy can trust: an HTTP 5xx, or the exception handler's INTERNAL_ERROR / UPSTREAM_UNAVAILABLE /
    /// `retryable`, stays unknown so the same request id reads the result again.
    func testTopicTemplateUseFaultsWithoutAProvenRefusalStayUnknown() async throws {
        let replies: [(Data, Int)] = [
            authoringK60Reply(#"{"code":500,"msg":"系统繁忙，请稍后重试"}"#, 502),
            authoringK60Reply(#"<html>bad gateway</html>"#, 503),
            authoringK60Reply(#"{"code":500,"msg":"系统繁忙，请稍后重试","errorCode":"INTERNAL_ERROR"}"#),
            authoringK60Reply(#"{"code":500,"msg":"系统繁忙，请稍后重试","errorCode":"UPSTREAM_UNAVAILABLE","retryable":true}"#),
            authoringK60Reply(#"{"code":500,"msg":"稍后再试","retryable":true}"#)
        ]
        for (index, reply) in replies.enumerated() {
            let wire = AuthoringK60Wire()
            wire.replies = [reply]
            let token = authoringK60Token
            let service = TopicTemplateAdoptionService(configuration: try authoringK60Configuration(), transport: wire, token: { token })
            let outcome = await service.use(TopicTemplateUseRequest(id: 801, scope: nil, requestId: "tpluse-k60-0004"))
            XCTAssertEqual(outcome, .unknown, "reply \(index)")
        }
        XCTAssertFalse(TopicTemplateAdoptionService.isClearUseRefusal(status: 200, data: Data("not json".utf8)))
        XCTAssertTrue(TopicTemplateAdoptionService.isClearUseRefusal(status: 200, data: Data(#"{"code":500,"msg":"请先登录","errorCode":"BUSINESS_REJECTED"}"#.utf8)))
    }
}

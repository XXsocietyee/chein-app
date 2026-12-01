import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the G5 template routes in `TemplateAdoptionService`
/// (`api/template/adoption-*`, `adopt-draft`, `author-*`, `topic-template/{binding,binding-status,save-as}`,
/// `{id}/market-submit`). Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 12.
@MainActor final class K60TemplateAdoptionContractTests: XCTestCase {
    private final class AdoptionK60Router: HTTPTransport {
        var requests: [URLRequest] = []
        /// Keyed by the path suffix after `/native/`.
        var replies: [String: String] = [:]
        /// Replaced by the minted request ID before the reply is sent.
        let mintedMarker = "@REQUEST@"
        var minted: String?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = (request.url?.path ?? "").replacingOccurrences(of: "/native/", with: "")
            var text = replies[path] ?? #"{"code":200,"msg":"ok","data":null}"#
            if let minted { text = text.replacingOccurrences(of: mintedMarker, with: minted) }
            return (Data(text.utf8), 200)
        }
    }

    private let adoptionBase = URL(string: "https://template.test/native")!
    private let adoptionVersion = String(repeating: "7", count: 32) + String(repeating: "e", count: 32)

    private func adoptionService(_ router: AdoptionK60Router) -> TemplateAdoptionService {
        TemplateAdoptionService(client: PlayerCapabilityClient(baseURL: adoptionBase, token: "test-token", transport: router))
    }

    private func adoptionPath(_ request: URLRequest) -> String {
        (request.url?.path ?? "").replacingOccurrences(of: "/native/", with: "")
    }

    private func adoptionQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func adoptionForm(_ request: URLRequest) -> [String: String] {
        let text = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var values: [String: String] = [:]
        for pair in text.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            let key = parts[0].removingPercentEncoding ?? parts[0]
            let value = parts.count > 1 ? (parts[1].removingPercentEncoding ?? parts[1]) : ""
            values[key] = value
        }
        return values
    }

    private func adoptionJSONKeys(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func assertAdoptionFormPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(adoptionPath(request), path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
    }

    // MARK: Adoption journal (pages/publish/utils/publish/template-adoption.js)

    func testAdoptionSourceDraftAndDetailPinMethodsParamsAndDecodedDraft() async throws {
        let router = AdoptionK60Router()
        router.replies["api/template/adoption-source"] = #"{"code":200,"data":{"originalTemplateId":"17","sourceVersion":"\#(adoptionVersion)","title":"西湖夜游","productType":2}}"#
        router.replies["api/template/adopt-draft"] = #"{"code":200,"data":{"requestId":"@REQUEST@","sourceVersion":"\#(adoptionVersion)","originalTemplateId":"17","status":"COMPLETED","draftId":"501"}}"#
        router.replies["api/template/adoption-detail"] = #"{"code":200,"data":{"id":501,"title":"西湖夜游（采用稿）","advancedConfigJson":"{\"chapters\":[]}","sourceTemplateTopicId":17}}"#
        var journal: TemplateAdoptionService.Record?
        var cleared = false
        let service = adoptionService(router)
        let outcome = await service.adopt(sourceID: 17, owner: 7, scope: "MERCHANT",
            load: { journal },
            save: { record in journal = record; router.minted = record.requestId },
            clear: { cleared = true })
        guard case .ready(let detail) = outcome else { return XCTFail("\(outcome)") }
        XCTAssertTrue(cleared)
        XCTAssertEqual(router.requests.map { adoptionPath($0) },
                       ["api/template/adoption-source", "api/template/adopt-draft", "api/template/adoption-detail"])

        let source = router.requests[0]
        XCTAssertEqual(source.httpMethod, "GET")
        XCTAssertNil(source.httpBody)
        XCTAssertEqual(adoptionQuery(source), ["originalTemplateId": "17", "scope": "MERCHANT"])

        let adopt = router.requests[1]
        XCTAssertEqual(adopt.httpMethod, "POST")
        XCTAssertNil(adopt.url?.query)
        XCTAssertEqual(adopt.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try adoptionJSONKeys(adopt)
        XCTAssertEqual(Set(body.keys), ["requestId", "originalTemplateId", "sourceVersion", "scope"])
        XCTAssertEqual(body["originalTemplateId"] as? String, "17")
        XCTAssertEqual(body["sourceVersion"] as? String, adoptionVersion)
        XCTAssertEqual(body["scope"] as? String, "MERCHANT")
        let minted = try XCTUnwrap(router.minted)
        XCTAssertEqual(body["requestId"] as? String, minted)
        XCTAssertTrue(minted.hasPrefix("adopt_"))

        let read = router.requests[2]
        XCTAssertEqual(read.httpMethod, "GET")
        XCTAssertEqual(adoptionQuery(read), ["requestId": minted, "scope": "MERCHANT"])
        XCTAssertEqual(detail["id"].int, 501)
        XCTAssertEqual(detail["title"].string, "西湖夜游（采用稿）")
        XCTAssertEqual(detail["advancedConfigJson"].string, "{\"chapters\":[]}")
    }

    func testAdoptionReceiptIsGetWithRequestIDAndScopeAndDecodesRejectedReason() async throws {
        let router = AdoptionK60Router()
        let record = TemplateAdoptionService.Record(schemaVersion: 1, owner: "7", scope: "", requestId: "adopt_1795000000000_k60",
                                                    sourceVersion: adoptionVersion, originalTemplateId: "17", draftId: nil)
        router.replies["api/template/adoption-receipt"] = #"{"code":200,"data":{"requestId":"adopt_1795000000000_k60","sourceVersion":"\#(adoptionVersion)","originalTemplateId":17,"status":"REJECTED","reason":"ADOPTION_CAPABILITY_LOCKED"}}"#
        var cleared = false
        let outcome = await adoptionService(router).adopt(sourceID: 17, owner: 7, scope: "",
            load: { record }, save: { _ in }, clear: { cleared = true })
        XCTAssertEqual(outcome, .rejected("当前身份还没解锁这款玩法用到的分支或计时能力"))
        XCTAssertTrue(cleared)
        XCTAssertEqual(router.requests.count, 1)
        let request = try XCTUnwrap(router.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(adoptionPath(request), "api/template/adoption-receipt")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(adoptionQuery(request), ["requestId": "adopt_1795000000000_k60", "scope": ""])
    }

    // MARK: Author detail (pages/publish/temp/index.js)

    func testAuthorMyInfoIsFormPostWithIDAndMyScopeAndDecodesOwnTemplate() async throws {
        let router = AdoptionK60Router()
        router.replies["api/template/author-myinfo"] = #"{"code":200,"data":{"id":"88","title":"老街寻宝","status":1,"publishStatus":2,"reason":"封面需更换","productType":1}}"#
        let detail = try await adoptionService(router).authorDetail(templateID: 88, myScope: "MERCHANT")
        let request = try XCTUnwrap(router.requests.first)
        assertAdoptionFormPost(request, path: "api/template/author-myinfo")
        XCTAssertEqual(adoptionForm(request), ["id": "88", "scope": "MERCHANT"])
        XCTAssertEqual(detail["id"].string, "88")
        XCTAssertEqual(detail["title"].string, "老街寻宝")
        XCTAssertEqual(detail["reason"].string, "封面需更换")
        XCTAssertEqual(detail["publishStatus"].int, 2)
    }

    func testAuthorInfoIsFormPostWithIDAndEmptyScopeAndDecodesPublicTemplate() async throws {
        let router = AdoptionK60Router()
        router.replies["api/template/author-info"] = #"{"code":200,"data":{"id":88,"title":"老街寻宝","publisher":"城瘾官方","useNum":42}}"#
        let detail = try await adoptionService(router).authorDetail(templateID: 88, myScope: nil)
        let request = try XCTUnwrap(router.requests.first)
        assertAdoptionFormPost(request, path: "api/template/author-info")
        XCTAssertEqual(adoptionForm(request), ["id": "88", "scope": ""])
        XCTAssertEqual(detail["publisher"].string, "城瘾官方")
        XCTAssertEqual(detail["useNum"].int, 42)
    }

    // MARK: Location todos (pages/publish/components/location-todos)

    func testBindingStatusIsFormPostWithTopicAndScopeAndDecodesLocationTodos() async throws {
        let router = AdoptionK60Router()
        router.replies["api/template/topic-template/binding-status"] = #"{"code":200,"data":{"contract":{"locationSlots":[{"slotKey":"gate","title":"鼓楼","observationTarget":"门楣匾额","observationAction":"拍下匾额","alternativePolicy":"ALTERNATE_NODE"},{"slotKey":"bridge","title":"","alternativePolicy":"SKIP_ALLOWED"}],"locationBindings":[{"slotKey":"gate","verificationStatus":"BOUND_UNVERIFIED","nodeId":901,"bindingRevision":4}]},"bindingIssues":[{"slotKey":"bridge","level":"warn","message":"新城市里还没选地点"}],"sourceTemplateTopicId":"12","sourceContentRevisionId":33,"adoption":{"bindingIntent":"NEW_CITY"}}}"#
        let todos = try await adoptionService(router).bindingStatus(topicID: 40, scope: "MERCHANT")
        let request = try XCTUnwrap(router.requests.first)
        assertAdoptionFormPost(request, path: "api/template/topic-template/binding-status")
        XCTAssertEqual(adoptionForm(request), ["topicId": "40", "scope": "MERCHANT"])
        let value = try XCTUnwrap(todos)
        XCTAssertEqual(value.rows.map(\.slotKey), ["gate", "bridge"])
        let gate = value.rows[0]
        XCTAssertEqual(gate.title, "鼓楼")
        XCTAssertEqual(gate.what, "门楣匾额")
        XCTAssertEqual(gate.how, "拍下匾额")
        XCTAssertEqual(gate.fallback, "可换备用地点")
        XCTAssertEqual(gate.statusText, "已绑定 · 未现场核验")
        XCTAssertTrue(gate.bound)
        XCTAssertEqual(gate.nodeID, "901")
        XCTAssertEqual(gate.revision, 4)
        let bridge = value.rows[1]
        XCTAssertEqual(bridge.title, "地点")
        XCTAssertEqual(bridge.statusText, "未绑定")
        XCTAssertTrue(bridge.warn)
        XCTAssertEqual(bridge.issueText, "新城市里还没选地点")
        XCTAssertEqual(value.summary, "1 项待复核")
        XCTAssertEqual(value.sourceTopicText, "来源模板 #12")
        XCTAssertEqual(value.sourceRevisionText, "来源修订 #33")
        XCTAssertEqual(value.intentText, "换城采用")
    }

    func testBindingIsFormPostWithTopicScopeSlotNodeAndExpectedRevision() async throws {
        let router = AdoptionK60Router()
        router.replies["api/template/topic-template/binding"] = #"{"code":200,"msg":"已绑定","data":{"slotKey":"gate","bindingRevision":5}}"#
        try await adoptionService(router).bind(topicID: 40, scope: "", slotKey: "gate", nodeID: 901, expectedRevision: 4)
        let request = try XCTUnwrap(router.requests.first)
        assertAdoptionFormPost(request, path: "api/template/topic-template/binding")
        XCTAssertEqual(adoptionForm(request), ["topicId": "40", "scope": "", "slotKey": "gate", "nodeId": "901", "expectedRevision": "4"])

        try await adoptionService(router).bind(topicID: 40, scope: "", slotKey: "gate", nodeID: 902, expectedRevision: nil)
        let first = try XCTUnwrap(router.requests.last)
        XCTAssertEqual(Set(adoptionForm(first).keys), ["topicId", "scope", "slotKey", "nodeId"])
    }

    // MARK: My project actions (subpackageA/pages/myproject)

    func testSaveAsIsFormPostWithIDAndScopeOnly() async throws {
        let router = AdoptionK60Router()
        router.replies["api/template/topic-template/save-as"] = #"{"code":200,"msg":"已另存为模板","data":{"templateId":612}}"#
        try await adoptionService(router).saveAsTemplate(topicID: 40, scope: "MERCHANT")
        let request = try XCTUnwrap(router.requests.first)
        assertAdoptionFormPost(request, path: "api/template/topic-template/save-as")
        XCTAssertEqual(adoptionForm(request), ["id": "40", "scope": "MERCHANT"])
    }

    func testMarketSubmitIsFormPostWithIDInPathAndScopeOnly() async throws {
        let router = AdoptionK60Router()
        router.replies["api/template/612/market-submit"] = #"{"code":200,"msg":"已提交审核","data":{"auditStatus":"PENDING"}}"#
        try await adoptionService(router).submitToMarket(templateID: 612, scope: "")
        let request = try XCTUnwrap(router.requests.first)
        assertAdoptionFormPost(request, path: "api/template/612/market-submit")
        XCTAssertEqual(adoptionForm(request), ["scope": ""])
        XCTAssertEqual(TemplateAdoptionService.marketSubmitPath(612), "api/template/612/market-submit")
    }
}

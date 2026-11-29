import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the topic creator editor (receipt `docs/release/receipts/k60-contracts-d-r3.md`,
/// slice 14). Drives the real `TopicCreatorEditorService` through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture (MP `pages/publish/fabu`,
/// `attribute-binding.js`, `theme-d20-page.js`, `topic-state-keys`, host workbench `host-layers.js`).
@MainActor final class K60TopicCreatorEditorContractTests: XCTestCase {
    private actor Recorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private var replies: [Data]
        init(_ replies: [String]) { self.replies = replies.map { Data($0.utf8) } }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data(#"{"code":200,"msg":"ok"}"#.utf8) : replies.removeFirst(), 200)
        }
    }

    private let baseURL = URL(string: "https://topic-editor.test/prod-api/")!

    private func editor(_ t: Recorder, scope: String? = "club:3") -> TopicCreatorEditorService {
        TopicCreatorEditorService(baseURL: baseURL, transport: t, token: { "k60-editor-token" }, scope: scope, enabled: { true })
    }

    private func envelope(_ data: String) -> String { #"{"code":200,"msg":"ok","data":"# + data + "}" }

    private func only(_ t: Recorder) async throws -> URLRequest {
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        return try XCTUnwrap(requests.first)
    }

    private func form(_ request: URLRequest) -> [String: String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        let items = URLComponents(string: "?" + text)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    private func query(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        return Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    }

    private func json(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: reads

    func testAuthorEditDetailIsFormPostWithIDAndScopeAndDecodesDraftTopic() async throws {
        let t = Recorder([envelope(#"{"isDraft":true,"journeyRules":"{\"attributeBinding\":{\"schemaVersion\":1}}","topic":{"id":4102,"name":"外滩夜行","configVersion":7},"chapters":[{"id":81,"name":"第一章","cmsTopicNodeList":[{"id":901},{"id":902}]},{"id":82,"name":"第二章"}],"tickets":[{"id":5,"price":0}]}"#)])
        let detail = try await editor(t).authorEditDetail(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/author-edit-detail")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(form(request), ["id": "4102", "scope": "club:3"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-editor-token")
        XCTAssertEqual(detail.topicID, "4102")
        XCTAssertEqual(detail.name, "外滩夜行")
        XCTAssertTrue(detail.isDraft)
        XCTAssertEqual(detail.configVersion, "7")
        XCTAssertEqual(detail.chapterCount, 2)
        XCTAssertEqual(detail.journeyRules, #"{"attributeBinding":{"schemaVersion":1}}"#)
    }

    func testAuthorSavedDetailIsFormPostWithIDOnlyForPersonalScopeAndReadsRulesFromTopic() async throws {
        let t = Recorder([envelope(#"{"isDraft":false,"topic":{"id":"4102","name":"外滩夜行","configVersion":"8","journeyRulesJson":"{\"v\":2}"},"chapters":[]}"#)])
        let detail = try await editor(t, scope: nil).authorSavedDetail(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/author-saved-detail")
        XCTAssertEqual(form(request), ["id": "4102"])
        XCTAssertFalse(detail.isDraft)
        XCTAssertEqual(detail.configVersion, "8")
        XCTAssertEqual(detail.chapterCount, 0)
        XCTAssertEqual(detail.journeyRules, #"{"v":2}"#)
    }

    func testAttributeBindingIsGetWithTopicIDAndScopeAndDecodesRegistryRowsWithDisplayFields() async throws {
        let t = Recorder([envelope(##"{"topicId":4102,"configVersion":7,"registryVersion":"3","definitions":[{"stateKey":"clue.red_door","label":"红门线索","keyType":"flag","scope":"run","persistScope":"topic","initialValue":0,"minValue":0,"maxValue":1,"visible":true,"displayType":"badge","color":"#E85D3A","icon":"door","sortOrder":1,"rulesJson":null},{"stateKey":"counter.steps","label":"步数","keyType":"counter","scope":"party","persistScope":"run","initialValue":0,"minValue":0,"maxValue":99,"visible":false}]}"##)])
        let registry = try await editor(t).attributeBinding(topicID: 4102, configVersion: "7")
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/attribute-binding")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(query(request), ["topicId": "4102", "scope": "club:3"])
        XCTAssertEqual(registry.registryVersion, "3")
        XCTAssertEqual(registry.definitions.count, 2)
        let first = try XCTUnwrap(registry.definitions.first)
        XCTAssertEqual(first.stateKey, "clue.red_door")
        XCTAssertEqual(first.label, "红门线索")
        XCTAssertEqual(first.keyType, "flag")
        XCTAssertEqual(first.scope, "run")
        XCTAssertEqual(first.persistScope, "topic")
        XCTAssertEqual(first.maxValue, 1)
        XCTAssertTrue(first.visible)
        XCTAssertEqual(first.fields["color"]?.display, "#E85D3A")
        XCTAssertEqual(first.fields["sortOrder"]?.display, "1")
        XCTAssertNil(first.fields["rulesJson"]?.display)
        XCTAssertEqual(registry.definitions.last?.maxValue, 99)
        XCTAssertEqual(registry.definitions.last?.visible, false)
    }

    func testAttributeBindingWithAnotherConfigVersionIsRefusedAsStale() async throws {
        let t = Recorder([envelope(#"{"topicId":4102,"configVersion":9,"registryVersion":"3","definitions":[]}"#)])
        do {
            _ = try await editor(t).attributeBinding(topicID: 4102, configVersion: "7")
            XCTFail("a different configVersion must be refused")
        } catch let issue as TopicCreatorEditorIssue {
            XCTAssertEqual(issue, .rejected("主题配置版本已变化，请重新读取主题后确认"))
        }
    }

    func testPlaySetupIsGetWithTopicIDAndScopeAndDecodesCustomWindowAndPrepItems() async throws {
        let t = Recorder([envelope(#"{"playWindow":{"mode":"custom","start":"19:00","end":"02:00"},"prepItems":["手电筒","充电宝","舒适的鞋"]}"#)])
        let setup = try await editor(t).playSetup(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/play-setup")
        XCTAssertEqual(query(request), ["topicId": "4102", "scope": "club:3"])
        XCTAssertEqual(setup.window.mode, .custom)
        XCTAssertEqual(setup.window.start, "19:00")
        XCTAssertEqual(setup.window.end, "次日 02:00")
        XCTAssertEqual(setup.prepItems, ["手电筒", "充电宝", "舒适的鞋"])
    }

    func testSavePlaySetupIsJSONPutWithTopicScopeWindowAndPrepItems() async throws {
        let t = Recorder([])
        let setup = TopicPlaySetup(window: TopicPlayWindow(mode: .custom, start: "19:00", end: "次日 02:00"), prepItems: ["手电筒", " "])
        try await editor(t).savePlaySetup(topicID: 4102, setup: setup)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/play-setup")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try json(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "scope", "playWindow", "prepItems"])
        XCTAssertEqual(body["topicId"] as? Int, 4102)
        XCTAssertEqual(body["scope"] as? String, "club:3")
        let window = try XCTUnwrap(body["playWindow"] as? [String: Any])
        XCTAssertEqual(Set(window.keys), ["mode", "start", "end"])
        XCTAssertEqual(window["end"] as? String, "02:00")
        XCTAssertEqual(body["prepItems"] as? [String], ["手电筒"])
    }

    func testStateKeysListIsGetWithTopicIDAndScopeAndDecodesRowsWithUsedIn() async throws {
        let t = Recorder([envelope(#"[{"stateKey":"clue.red_door","label":"红门线索","usedIn":["第一章 · 红门","结局条件"]},{"id":"tag.vip","label":"贵宾"}]"#)])
        let rows = try await editor(t).stateKeys(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/state-keys")
        XCTAssertEqual(query(request), ["topicId": "4102", "scope": "club:3"])
        XCTAssertEqual(rows.map(\.id), ["clue.red_door", "tag.vip"])
        XCTAssertEqual(rows.first?.label, "红门线索")
        XCTAssertEqual(rows.first?.usedIn, ["第一章 · 红门", "结局条件"])
        XCTAssertEqual(rows.first?.kind, "clue")
        XCTAssertEqual(rows.last?.kind, "tag")
        XCTAssertEqual(rows.last?.usedIn, [])
    }

    func testDeleteStateKeyIsDeleteWithTopicScopeAndKeyInQueryOnly() async throws {
        let t = Recorder([])
        try await editor(t).deleteStateKey(topicID: 4102, key: "clue.red_door")
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/state-keys")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(query(request), ["topicId": "4102", "scope": "club:3", "key": "clue.red_door"])
    }

    func testDeleteStateKeyRefusalKeepsTheServerUsedInSentence() async throws {
        let t = Recorder([#"{"code":500,"msg":"该状态键仍被使用，引用位置：第一章、结局条件"}"#])
        do {
            try await editor(t).deleteStateKey(topicID: 4102, key: "clue.red_door")
            XCTFail("a refused delete must throw")
        } catch let issue as TopicCreatorEditorIssue {
            XCTAssertEqual(issue, .rejected("该状态键仍被使用，引用位置：第一章、结局条件"))
        }
    }

    func testNamedStateKeyIsJSONPostWithTopicScopeKindLabelAndDecodesServerKey() async throws {
        let t = Recorder([envelope(#"{"key":"clue.k_7f3a","label":"钟楼暗号"}"#)])
        let created = try await editor(t).createNamedStateKey(topicID: 4102, kind: "clue", label: " 钟楼暗号 ")
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/state-keys/named")
        let body = try json(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "scope", "kind", "label"])
        XCTAssertEqual(body["kind"] as? String, "clue")
        XCTAssertEqual(body["label"] as? String, "钟楼暗号")
        XCTAssertEqual(created.key, "clue.k_7f3a")
        XCTAssertEqual(created.label, "钟楼暗号")
    }

    func testRenameStateKeyIsJSONPutOnTheKeyPathWithTheReadRowAndOnlyLabelReplaced() async throws {
        let t = Recorder([envelope(##"[{"stateKey":"clue.red_door","label":"红门线索","color":"#E85D3A"}]"##), envelope("null")])
        let service = editor(t)
        let rows = try await service.stateKeys(topicID: 4102)
        let row = try XCTUnwrap(rows.first)
        try await service.renameStateKey(topicID: 4102, row: row, label: "朱红门线索")
        let requests = await t.requests
        XCTAssertEqual(requests.count, 2)
        let request = try XCTUnwrap(requests.last)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/state-keys/clue.red_door")
        XCTAssertNil(request.url?.query)
        let body = try json(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "scope", "key"])
        let key = try XCTUnwrap(body["key"] as? [String: Any])
        XCTAssertEqual(Set(key.keys), ["stateKey", "label", "color"])
        XCTAssertEqual(key["label"] as? String, "朱红门线索")
        XCTAssertEqual(key["color"] as? String, "#E85D3A")
    }

    func testShareCodeIsFormPostWithIDOnlyEvenInAClubScopeAndDecodesQRCodeURL() async throws {
        let t = Recorder([envelope(#"{"qrcodeUrl":"https://cdn.topic-editor.test/qr/4102.png"}"#)])
        let url = try await editor(t).shareCode(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/share-code")
        XCTAssertEqual(form(request), ["id": "4102"])
        XCTAssertEqual(url, "https://cdn.topic-editor.test/qr/4102.png")
    }

    func testHostQRCodeIsFormPostWithIDAndScopeAndDecodesQRCodeURL() async throws {
        let t = Recorder([envelope(#"{"qrcodeUrl":"https://cdn.topic-editor.test/qr/host-4102.png"}"#)])
        let url = try await editor(t, scope: nil).hostQRCode(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/host-qrcode")
        XCTAssertEqual(form(request), ["id": "4102", "scope": ""])
        XCTAssertEqual(url, "https://cdn.topic-editor.test/qr/host-4102.png")
    }

    func testInviteChaptersIsFormPostWithIDAndScopeAndDecodesOnlyDecimalIDRows() async throws {
        let t = Recorder([envelope(#"{"chapters":[{"id":81,"name":"第一章 · 外白渡桥"},{"id":"82","name":"第二章"},{"id":"x9","name":"坏行"}]}"#)])
        let chapters = try await editor(t).inviteChapters(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/invite-chapters")
        XCTAssertEqual(form(request), ["id": "4102", "scope": "club:3"])
        XCTAssertEqual(chapters, [TopicInviteChapter(id: "81", name: "第一章 · 外白渡桥"), TopicInviteChapter(id: "82", name: "第二章")])
    }

    // MARK: writes

    func testPublishDraftIsFormPostWithIDScopeVersionsAndRequestIDAndDecodesReviewReceipt() async throws {
        let t = Recorder([envelope(#"{"reviewState":"PENDING_REVIEW","contentRevisionNo":12}"#)])
        let receipt = try await editor(t).publishDraft(topicID: 4102, configVersion: "7", registryVersion: "3",
                                                        publishRequestID: "pub_4102_0001abcd")
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/publish-draft")
        XCTAssertEqual(form(request), ["id": "4102", "scope": "club:3", "configVersion": "7", "registryVersion": "3",
                                       "publishRequestId": "pub_4102_0001abcd"])
        XCTAssertEqual(receipt.reviewState, "PENDING_REVIEW")
        XCTAssertEqual(receipt.contentRevisionNo, "12")
    }

    func testPublishDraftWithoutVersionsSendsOnlyIDScopeAndRequestID() async throws {
        let t = Recorder([envelope(#"{"reviewState":"PENDING_REVIEW"}"#)])
        let receipt = try await editor(t).publishDraft(topicID: 4102, configVersion: nil, registryVersion: nil,
                                                        publishRequestID: "pub_4102_0002abcd")
        let request = try await only(t)
        XCTAssertEqual(Set(form(request).keys), ["id", "scope", "publishRequestId"])
        XCTAssertNil(receipt.contentRevisionNo)
    }

    func testSupplyTermsIsFormPostWithChapterModeMaxMerchantPerkMinValueAndScope() async throws {
        let t = Recorder([])
        let terms = try TopicChapterSupplyTerms(chapterID: 81, mode: .perk, maxMerchant: 3, perkMinValue: "20.00")
        try await editor(t).saveSupplyTerms(terms)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/chapter/supply-terms")
        XCTAssertEqual(form(request), ["chapterId": "81", "termsMode": "PERK", "maxMerchant": "3",
                                       "perkMinValue": "20.00", "scope": "club:3"])
    }

    func testTrafficSupplyTermsDropPerkMinValueAndPersonalScopeSendsNone() async throws {
        let t = Recorder([])
        let terms = try TopicChapterSupplyTerms(chapterID: 81, mode: .traffic, maxMerchant: 0, perkMinValue: "20")
        try await editor(t, scope: nil).saveSupplyTerms(terms)
        let request = try await only(t)
        XCTAssertEqual(form(request), ["chapterId": "81", "termsMode": "TRAFFIC", "maxMerchant": "0"])
    }

    func testEveryEditorRouteIsPinnedHere() {
        XCTAssertEqual(Set(TopicCreatorEditorRoute.allCases.map(\.rawValue)), [
            "api/topic/author-edit-detail", "api/topic/author-saved-detail", "api/topic/attribute-binding",
            "api/topic/play-setup", "api/topic/publish-draft", "api/topic/share-code", "api/topic/state-keys",
            "api/topic/state-keys/named", "api/topic/state-keys/{}", "api/topic/invite-chapters",
            "api/topic/chapter/supply-terms", "api/topic/host-qrcode"
        ])
    }
}

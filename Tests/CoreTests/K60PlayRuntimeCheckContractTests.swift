import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the G1 play-runtime routes (journey check D20, encounter, setup,
/// contact, theme gameplay) (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 20).
/// Each test drives the real Core client or service through a recording transport and pins the
/// HTTP method, the query/body parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60PlayRuntimeCheckContractTests: XCTestCase {
    private final class CheckRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let checkBase = URL(string: "https://play.test/")!

    private func checkClient(_ t: CheckRecorder) throws -> PlayRuntimeClient {
        try PlayRuntimeClient(configuration: APIConfiguration(baseURL: checkBase), transport: t, token: "test-token")
    }

    private func checkEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func checkQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func checkForm(_ request: URLRequest) -> [String: String] {
        let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        var values: [String: String] = [:]
        for pair in body.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            let value = parts.count > 1 ? parts[1] : ""
            values[parts[0]] = value.removingPercentEncoding ?? value
        }
        return values
    }

    private func checkJSON(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    private func checkProblem() throws -> JourneyCheckProblem {
        let raw = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"allowedActions":["check"],"check":{"checkId":"c_1","skill":"Observe","tier":"hard"}}"#.utf8))
        return try XCTUnwrap(JourneyCheckProblem(encounter: raw))
    }

    private func checkOriginal() throws -> PlayCheckOriginal {
        try XCTUnwrap(PlayCheckOriginal(owner: 7, sessionID: 41, nodeID: 34, checkID: "c_1", topicID: 12, activityID: 5))
    }

    private func checkReceipt(_ action: String, settled: Bool, rerolled: Bool) -> Data {
        checkEnvelope("{\"sessionId\":41,\"nodeId\":34,\"checkId\":\"c_1\",\"actionId\":\"check:34:c_1:\(action)\",\"tier\":\"hard\",\"settled\":\(settled),\"rerolled\":\(rerolled),\"dc\":15,\"dice\":[14,9],\"kept\":14,\"total\":16,\"success\":true,\"nat\":\"\",\"text\":\"The lock gives way.\",\"failCostLabel\":\"-1 HP\",\"hp\":6,\"luck\":1,\"mods\":[{\"label\":\"Lantern\",\"value\":2,\"applied\":true}]}")
    }

    private let checkFormKeys: Set<String> = ["topicId", "activityId", "sessionId", "nodeId", "checkId"]

    // MARK: journey check

    func testCheckRollIsFormPostWithScopeNodeAndCheckAndDecodesReceipt() async throws {
        let t = CheckRecorder()
        t.reply = checkReceipt("roll", settled: false, rerolled: false)
        let client = try checkClient(t)
        let runtime = PlayCheckRuntime(original: try checkOriginal(), problem: try checkProblem(),
                                       store: PlayCheckMemoryPendingStore(), client: { client })
        await runtime.perform(.roll)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/check/roll")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        let form = checkForm(request)
        XCTAssertEqual(Set(form.keys), checkFormKeys)
        XCTAssertEqual(form["activityId"], "5")
        XCTAssertEqual(form["checkId"], "c_1")
        XCTAssertFalse(runtime.unknown)
        let receipt = try XCTUnwrap(runtime.receipt)
        XCTAssertEqual(receipt.tier, "hard")
        XCTAssertEqual(receipt.dc, 15)
        XCTAssertEqual(receipt.dice, [14, 9])
        XCTAssertEqual(receipt.kept, 14)
        XCTAssertEqual(receipt.total, 16)
        XCTAssertEqual(receipt.success, true)
        XCTAssertFalse(receipt.settled)
        XCTAssertEqual(receipt.text, "")
        XCTAssertEqual(receipt.luck, 1)
        XCTAssertEqual(receipt.mods.first?.label, "Lantern")
        XCTAssertEqual(receipt.mods.first?.active, true)
        XCTAssertTrue(receipt.canReroll)
    }

    func testCheckRerollIsFormPostWithSameFieldsAndKeepsRerolledFlag() async throws {
        let t = CheckRecorder()
        t.reply = checkReceipt("reroll", settled: false, rerolled: true)
        let client = try checkClient(t)
        let runtime = PlayCheckRuntime(original: try checkOriginal(), problem: try checkProblem(),
                                       store: PlayCheckMemoryPendingStore(), client: { client })
        await runtime.perform(.reroll)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/check/reroll")
        XCTAssertEqual(Set(checkForm(request).keys), checkFormKeys)
        let receipt = try XCTUnwrap(runtime.receipt)
        XCTAssertTrue(receipt.rerolled)
        XCTAssertFalse(receipt.canReroll)
    }

    func testCheckSettleIsFormPostAndShowsSettlementText() async throws {
        let t = CheckRecorder()
        t.reply = checkReceipt("settle", settled: true, rerolled: false)
        let client = try checkClient(t)
        let runtime = PlayCheckRuntime(original: try checkOriginal(), problem: try checkProblem(),
                                       store: PlayCheckMemoryPendingStore(), client: { client })
        await runtime.perform(.settle)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/check/settle")
        XCTAssertEqual(Set(checkForm(request).keys), checkFormKeys)
        let receipt = try XCTUnwrap(runtime.receipt)
        XCTAssertTrue(receipt.settled)
        XCTAssertEqual(receipt.text, "The lock gives way.")
        XCTAssertEqual(receipt.failCostLabel, "-1 HP")
        XCTAssertEqual(receipt.hp, 6)
        XCTAssertEqual(PlayCheckRuntime.marginText(receipt), "过线 1 点")
    }

    func testCheckReceiptIsGetWithSessionNodeCheckAndOriginalAction() async throws {
        let t = CheckRecorder()
        t.reply = checkReceipt("roll", settled: false, rerolled: false)
        let client = try checkClient(t)
        let original = try checkOriginal()
        let store = PlayCheckMemoryPendingStore()
        try store.write(PlayCheckPending(scope: original, action: .roll), key: original.storageKey)
        let runtime = PlayCheckRuntime(original: original, problem: try checkProblem(), store: store, client: { client })
        XCTAssertTrue(runtime.unknown)
        await runtime.perform(.recover)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/check/receipt")
        XCTAssertEqual(checkQuery(request), ["sessionId": "41", "nodeId": "34", "checkId": "c_1", "action": "roll"])
        XCTAssertNil(request.httpBody)
        XCTAssertFalse(runtime.unknown)
        XCTAssertEqual(runtime.receipt?.total, 16)
        let left = try store.read(original.storageKey)
        XCTAssertNil(left)
    }

    // MARK: encounter

    func testEncounterIsGetWithTopicAndNodeAndDecodesCheckProblem() async throws {
        let t = CheckRecorder()
        t.reply = checkEnvelope(#"{"nodeId":34,"allowedActions":["check","talk"],"check":{"checkId":"c_1","skill":"Observe","tier":"hard","advantage":true,"mods":[{"label":"Lantern","value":2,"held":true}]}}"#)
        let service = JourneyContentService(configuration: try APIConfiguration(baseURL: checkBase), transport: t, readsEnabled: true)
        let problem = try await service.encounter(topicID: 12, nodeID: 34, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/encounter")
        XCTAssertEqual(checkQuery(request), ["topicId": "12", "nodeId": "34"])
        let value = try XCTUnwrap(problem)
        XCTAssertEqual(value.checkID, "c_1")
        XCTAssertEqual(value.skill, "Observe")
        XCTAssertEqual(value.tier, "hard")
        XCTAssertTrue(value.advantage)
        XCTAssertFalse(value.disadvantage)
        XCTAssertEqual(value.mods.first?.value, 2)
        XCTAssertEqual(value.mods.first?.active, true)
    }

    // MARK: setup and contact

    func testSetupIsGetWithTopicIDAndDecodesPrepItemsAndWindow() async throws {
        let t = CheckRecorder()
        t.reply = checkEnvelope(#"{"prepItems":["Charge your phone"," Bring a pen ",""],"playWindow":{"mode":"day"},"openNow":true}"#)
        let read = await PlayTopicSetup.read(client: try checkClient(t), topicID: 12)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/setup")
        XCTAssertEqual(checkQuery(request), ["topicId": "12"])
        guard case .loaded(let setup) = read else { return XCTFail("setup not loaded") }
        XCTAssertEqual(setup.items.map(\.text), ["Charge your phone", "Bring a pen"])
        XCTAssertEqual(setup.windowText, "白天 06:00–20:00")
        XCTAssertFalse(setup.closed)
        XCTAssertEqual(setup.rowText(ticked: [0]), "开局前准备 · 还有 1 项未勾选")
    }

    func testContactIsGetWithTopicAndNodeAndDecodesHostPhone() async throws {
        let t = CheckRecorder()
        t.reply = checkEnvelope(#"{"kind":"HOST","name":"Canal Walks","phone":"+86 21 5555 0101"}"#)
        let contact = await PlayContact.read(client: try checkClient(t), scope: .topic(12), currentNodeID: 34)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/contact")
        XCTAssertEqual(checkQuery(request), ["topicId": "12", "nodeId": "34"])
        let value = try XCTUnwrap(contact)
        XCTAssertFalse(value.merchant)
        XCTAssertEqual(value.label, "联系主办")
        XCTAssertEqual(value.name, "Canal Walks")
        XCTAssertEqual(value.phone, "+86 21 5555 0101")
    }

    // MARK: theme gameplay

    func testThemeGameplayActionIsJSONPostWithSessionVersionActionOperationAndContent() async throws {
        let t = CheckRecorder()
        t.reply = checkEnvelope(#"{"sessionId":41,"version":7,"hp":6}"#)
        let view = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"sessionId":41,"version":6,"scope":"SOLO"}"#.utf8))
        let command = try XCTUnwrap(PlayThemeGameplayExchange.command(view: view, operation: "QUEST_START", contentID: "q1",
                                                                     actionID: "theme_1", selections: ["choiceKey": .string("left"), "price": .int(9)]))
        let outcome = await PlayThemeGameplayExchange.action(client: try checkClient(t), command: command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/theme/gameplay-action")
        XCTAssertNil(request.url?.query)
        let body = checkJSON(request)
        XCTAssertEqual(Set(body.keys), ["sessionId", "expectedVersion", "actionId", "operation", "contentId", "choiceKey"])
        XCTAssertEqual(body["expectedVersion"] as? Int, 6)
        XCTAssertEqual(body["operation"] as? String, "QUEST_START")
        guard case .applied(let receipt) = outcome else { return XCTFail("gameplay action not applied") }
        XCTAssertEqual(receipt["version"].integer, 7)
        XCTAssertEqual(receipt["hp"].integer, 6)
    }

    func testThemeGameplayPreviewIsJSONPostWithSessionVersionOperationAndContentAndDecodesPack() async throws {
        let t = CheckRecorder()
        t.reply = checkEnvelope(#"{"sessionId":41,"version":6,"previewVersion":"pv-1","overflow":false,"grants":{"key":1}}"#)
        let view = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"sessionId":41,"version":6}"#.utf8))
        let preview = await PlayThemeGameplayExchange.preview(client: try checkClient(t), view: view, operation: "QUEST_RESOLVE", contentID: "q1")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/theme/gameplay-preview")
        let body = checkJSON(request)
        XCTAssertEqual(Set(body.keys), ["sessionId", "expectedVersion", "operation", "contentId"])
        XCTAssertEqual(body["contentId"] as? String, "q1")
        XCTAssertEqual(preview.pack?.previewVersion, "pv-1")
        XCTAssertEqual(preview.version, 6)
        XCTAssertEqual(preview.error, "")
    }
}

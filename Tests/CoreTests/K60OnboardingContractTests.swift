import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 13: club/space onboarding questions
/// (`api/onboarding/get`, `api/onboarding/submit`) driven through the real `NativeChannelOnboardingFlow`
/// (receipt `docs/release/receipts/k60-contracts-c-r3.md`). The submit goes out only after prepare → confirm,
/// is journaled first and is settled by reading the personal admission receipt by its original UUID.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
@MainActor private final class K60OnboardingWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> Data = { _ in Data() }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (try answer(request), 200)
    }
}

@MainActor private final class K60OnboardingStore: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor final class K60OnboardingContractTests: XCTestCase {
    private let configurationHash = String(repeating: "c", count: 64)
    private let requestHash = String(repeating: "d", count: 64)

    private func flow(_ wire: K60OnboardingWire, _ store: K60OnboardingStore, submit: Bool = true) throws -> NativeChannelOnboardingFlow {
        let api = try APIConfiguration(baseURL: URL(string: "https://onboarding.example.test/")!)
        let context = RuntimeDependencyContext(market: .china, baseURL: api.baseURL, role: "player",
            session: try .init(accountID: 17, epoch: 3, namespace: "k60-onboarding", token: "test-token"))
        var paths: Set<String> = [NativeChannelOnboardingApproval.read, NativeChannelOnboardingApproval.receipts]
        if submit { paths.insert(NativeChannelOnboardingApproval.submit) }
        let endpoint = try OperationEndpointApproval(baseURL: api.baseURL, namespace: "k60-onboarding", accountID: 17, paths: paths)
        let approval = try NativeChannelOnboardingApproval(endpoint: endpoint, expiresAt: Date().addingTimeInterval(600))
        let scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        return try NativeChannelOnboardingFlow(scope: scope, context: context, approval: approval, transport: wire,
            storage: store, current: { true }, unauthorized: {})
    }

    private func envelope(_ data: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }

    private func option(_ id: String, _ label: String, _ emoji: String) -> [String: Any] {
        ["option_id": id, "label": label, "description": "选择后在欢迎页优先看到相关活动", "emoji": emoji,
         "channel_ids": [] as [String], "role_ids": [] as [String]]
    }

    /// `answered == false`: first visit (NONE). `answered == true`: the snapshot after the original submit (CURRENT).
    private func snapshot(answered: Bool) -> [String: Any] {
        var prompt: [String: Any] = ["prompt_id": "101", "title": "你更喜欢哪类活动？", "single_select": true,
            "required": true, "enabled": true,
            "options": [option("201", "城市漫游", "🚶"), option("202", "夜跑", "🏃")],
            "selected_option_ids": answered ? ["201"] : [] as [String],
            "previous_answer_exists": answered, "answer_source_current": answered]
        if answered { prompt["answer_configuration_hash"] = configurationHash }
        return ["viewer_id": "17", "guild_id": "42", "guild_kind": 1, "configuration_hash": configurationHash,
                "completion_policy": "ALL_REQUIRED_INTERSECTION", "answer_state": answered ? "CURRENT" : "NONE",
                "submitted": answered ? 1 : 0, "can_skip": true, "next": "welcome_screen", "prompts": [prompt]]
    }

    func testGetIsPostWithGuildKindAndIDOnlyAndDecodesPrompts() async throws {
        let wire = K60OnboardingWire(), store = K60OnboardingStore()
        wire.answer = { [unowned self] _ in try self.envelope(self.snapshot(answered: false)) }
        let model = try flow(wire, store)
        await model.activate()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/onboarding/get")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let fields = try body(request)
        XCTAssertEqual(Set(fields.keys), ["guild_kind", "guild_id"])
        XCTAssertEqual(fields["guild_kind"] as? Int, 1)
        XCTAssertEqual(fields["guild_id"] as? String, "42")
        let value = try XCTUnwrap(model.snapshot)
        XCTAssertEqual(value.viewerID, "17")
        XCTAssertEqual(value.guildID, "42")
        XCTAssertEqual(value.guildKind, 1)
        XCTAssertEqual(value.configurationHash, configurationHash)
        XCTAssertEqual(value.completionPolicy, "ALL_REQUIRED_INTERSECTION")
        XCTAssertEqual(value.answerState, "NONE")
        XCTAssertEqual(value.submitted, 0)
        XCTAssertTrue(value.canSkip)
        XCTAssertEqual(value.next, "welcome_screen")
        XCTAssertEqual(value.prompts.count, 1)
        let prompt = value.prompts[0]
        XCTAssertEqual(prompt.id, "101")
        XCTAssertEqual(prompt.title, "你更喜欢哪类活动？")
        XCTAssertTrue(prompt.singleSelect)
        XCTAssertTrue(prompt.required)
        XCTAssertEqual(prompt.options.map(\.id), ["201", "202"])
        XCTAssertEqual(prompt.options[0].label, "城市漫游")
        XCTAssertEqual(prompt.options[0].emoji, "🚶")
        XCTAssertEqual(prompt.options[0].description, "选择后在欢迎页优先看到相关活动")
        XCTAssertFalse(prompt.options[0].hasEffects)
        XCTAssertTrue(prompt.selected.isEmpty)
        XCTAssertNil(prompt.answerConfigurationHash)
        XCTAssertTrue(model.canPrepare)
    }

    func testSubmitIsPostWithFrozenAnswersThenReadsReceiptByOriginalUUID() async throws {
        let wire = K60OnboardingWire(), store = K60OnboardingStore()
        var submittedID = ""
        wire.answer = { [unowned self] request in
            let path = request.url?.path ?? ""
            if path == "/api/onboarding/get" { return try self.envelope(self.snapshot(answered: !submittedID.isEmpty)) }
            if path == "/api/onboarding/submit" {
                submittedID = try XCTUnwrap(try self.body(request)["request_id"] as? String)
                return try self.envelope(["request_id": submittedID, "state": "APPLIED"])
            }
            let result: [String: Any] = ["request_id": submittedID, "state": "APPLIED", "viewer_id": "17", "guild_id": "42",
                "guild_kind": 1, "submitted": 1, "configuration_hash": self.configurationHash, "effects_state": "NONE",
                "granted_role_ids": [] as [String], "joined_channel_ids": [] as [String],
                "answers": [["prompt_id": "101", "option_ids": ["201"]]]]
            return try self.envelope(["request_id": submittedID, "state": "APPLIED", "operation": "ONBOARDING_SUBMIT",
                "guild_kind": 1, "guild_id": "42", "object_id": 0, "request_hash": self.requestHash, "result": result])
        }
        let model = try flow(wire, store)
        await model.activate()
        model.prepare(["101": ["201"]])
        XCTAssertNotNil(model.review)
        XCTAssertEqual(wire.requests.count, 1, "prepare sends nothing")
        await model.confirm()
        let methods = wire.requests.map { ($0.httpMethod ?? "") + " " + ($0.url?.path ?? "") }
        XCTAssertEqual(methods, ["POST /api/onboarding/get", "POST /api/onboarding/get", "POST /api/onboarding/submit",
                                 "GET /api/channel-platform/admission/requests/" + submittedID, "POST /api/onboarding/get"])
        let submit = wire.requests[2]
        XCTAssertNil(submit.url?.query)
        let fields = try body(submit)
        XCTAssertEqual(Set(fields.keys), ["guild_kind", "guild_id", "request_id", "configuration_hash", "answers"])
        XCTAssertEqual(fields["configuration_hash"] as? String, configurationHash)
        XCTAssertNotNil(UUID(uuidString: submittedID))
        let answers = try XCTUnwrap(fields["answers"] as? [[String: Any]])
        XCTAssertEqual(answers.count, 1)
        XCTAssertEqual(Set(answers[0].keys), ["prompt_id", "option_ids"])
        XCTAssertEqual(answers[0]["prompt_id"] as? String, "101")
        XCTAssertEqual(answers[0]["option_ids"] as? [String], ["201"])
        XCTAssertNil(wire.requests[3].httpBody)
        XCTAssertNotNil(model.confirmed)
        XCTAssertNil(model.pending)
        XCTAssertTrue(store.rows.isEmpty, "The journal is cleared only after the receipt settles")
        let after = try XCTUnwrap(model.snapshot)
        XCTAssertEqual(after.answerState, "CURRENT")
        XCTAssertEqual(after.submitted, 1)
        XCTAssertEqual(after.prompts[0].selected, ["201"])
        XCTAssertTrue(after.prompts[0].answerSourceCurrent)
        XCTAssertEqual(after.prompts[0].answerConfigurationHash, configurationHash)
    }

    func testReadOnlyApprovalNeverSendsSubmit() async throws {
        let wire = K60OnboardingWire(), store = K60OnboardingStore()
        wire.answer = { [unowned self] _ in try self.envelope(self.snapshot(answered: false)) }
        let model = try flow(wire, store, submit: false)
        await model.activate()
        XCTAssertFalse(model.canPrepare)
        model.prepare(["101": ["201"]])
        await model.confirm()
        XCTAssertFalse(wire.requests.contains { $0.url?.path == "/api/onboarding/submit" })
    }
}

import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 24) for the versioned
/// attribute-author routes and the module preflight used by the project editor (`NativeAttributeAuthorService`,
/// contract `.versionedCandidate`): `api/topic/attribute-author` (GET list / CURRENT inspection, POST save, DELETE),
/// `api/topic/attribute-author/references`, `api/topic/attribute-author/validate`, `api/topic/attribute-author/request`
/// and `api/topic/module-preflight`. The routes stay dormant in production (no approval is issued here); the real
/// service is driven through a recording transport. Synthetic `*.test` host and a dummy token only.
@MainActor final class K60TopicAttributeAuthorContractTests: XCTestCase {
    private static let attributeRow = NativeAttributeAuthorTestFixtures.extendedRow
    private static var attributeEditedRow: String { attributeRow.replacingOccurrences(of: "温度", with: "气温") }

    private func attributeBinding(version: Int64 = 4) throws -> NativeAttributeAuthorBinding {
        try .init(server: "https://attribute-author.test", namespace: "k60-attribute", accountID: 7, epoch: 1,
                  authorizationRevision: "k60-author", topicID: 88, sourceConfigVersion: version, requestScope: "")
    }

    private func attributeService(_ wire: NativeAttributeAuthorRecordingTransport,
                                  _ binding: NativeAttributeAuthorBinding) -> NativeAttributeAuthorService {
        NativeAttributeAuthorService(transport: wire, current: { binding }, contract: .versionedCandidate)
    }

    private static func attributeList(version: Int = 4) -> Data {
        Data("{\"code\":200,\"topicId\":88,\"configVersion\":\(version),\"data\":[\(Self.attributeRow)]}".utf8)
    }

    private static func attributeTarget() -> Data {
        Data("{\"code\":200,\"topicId\":88,\"configVersion\":4,\"data\":{\"definitions\":[\(attributeEditedRow)],\"warnings\":[{\"code\":\"LABEL_RENAMED\",\"path\":\"keys[0].label\",\"message\":\"已发布玩法仍显示旧名称\"}]}}".utf8)
    }

    private func attributeEditedDraft(_ binding: NativeAttributeAuthorBinding) throws -> NativeAttributeAuthorDraft {
        var draft = try NativeAttributeAuthorDraft(binding: binding, rawRows: Data("[\(Self.attributeRow)]".utf8))
        var row = draft.rows[0]
        row.label = "气温"
        try draft.replace(row)
        return draft
    }

    private func attributePending(_ binding: NativeAttributeAuthorBinding) throws -> NativeAttributeAuthorPending {
        let draft = try attributeEditedDraft(binding), key = UUID()
        var pending = NativeAttributeAuthorPending(request: try .definitionsWrite(draft, key: key), draft: draft)
        pending.validatedTarget = try .init(draft: draft, requestKey: key, response: Self.attributeTarget())
        pending.dispatchStarted = true
        return pending
    }

    private func attributeCommitted(_ pending: NativeAttributeAuthorPending) throws -> Data {
        let request = pending.request
        let proof: [String: ProjectEditJSON] = [
            "protocolVersion": .string(NativeAttributeAuthorRequest.originalRequestProtocol),
            "requestId": .string(request.requestKey.uuidString.lowercased()),
            "payloadSHA256": .string(request.originalPayloadSHA256), "method": .string(request.method.rawValue),
            "topicId": .number(Decimal(request.binding.topicID)),
            "expectedConfigVersion": .number(Decimal(request.binding.sourceConfigVersion)), "state": .string("COMMITTED")]
        let proofText = String(decoding: try NativeAttributeAuthorWire.encode(.object(proof)), as: UTF8.self)
        return Data("{\"code\":200,\"topicId\":88,\"configVersion\":5,\"data\":{\"definitions\":[\(Self.attributeEditedRow)],\"warnings\":[],\"keys\":[\(Self.attributeEditedRow)]},\"requestReceipt\":\(proofText)}".utf8)
    }

    private func attributeBodyKeys(_ request: NativeAttributeAuthorRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.body)
        let root = try XCTUnwrap(try NativeAttributeAuthorWire.decode(body).object)
        return Set(root.keys)
    }

    // MARK: GET api/topic/attribute-author (definitions list at the bound version)

    func testDefinitionsListIsGetWithTopicScopeAndExpectedVersionAndDecodesDefinitionRows() async throws {
        let binding = try attributeBinding(), wire = NativeAttributeAuthorRecordingTransport()
        wire.response = { _ in (Self.attributeList(), 200) }
        let draft = try await attributeService(wire, binding).load(binding)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.path, "api/topic/attribute-author")
        XCTAssertEqual(request.query, ["topicId": "88", "scope": "", "expectedConfigVersion": "4"])
        XCTAssertNil(request.body)
        XCTAssertEqual(try NativeAttributeAuthorHostEndpoint(request: request), .definitions)
        let row = try XCTUnwrap(draft.rows.first)
        XCTAssertEqual(row.key, "counter.temp")
        XCTAssertEqual(row.keyType, "counter")
        XCTAssertEqual(row.scope, "run")
        XCTAssertEqual(row.label, "温度")
        XCTAssertEqual(row.initial, "10")
        XCTAssertEqual(row.minimum, "0")
        XCTAssertEqual(row.maximum, "10")
        XCTAssertEqual(row.display, "number")
        XCTAssertEqual(row.persistScope, "run")
        XCTAssertTrue(row.visible)
        XCTAssertTrue(row.isDefinition)
        XCTAssertEqual(draft.binding.sourceConfigVersion, 4)
    }

    // MARK: GET api/topic/attribute-author (CURRENT inspection: no expectedConfigVersion)

    func testCurrentInspectionIsGetWithoutExpectedVersionAndAdoptsTheServerVersion() async throws {
        let binding = try attributeBinding(), wire = NativeAttributeAuthorRecordingTransport()
        wire.response = { _ in (Self.attributeList(version: 6), 200) }
        let current = try await attributeService(wire, binding).inspectCurrent(binding)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.path, "api/topic/attribute-author")
        XCTAssertEqual(request.query, ["topicId": "88", "scope": ""])
        XCTAssertTrue(request.isCurrentInspection)
        XCTAssertEqual(try NativeAttributeAuthorHostEndpoint(request: request), .inspectCurrent)
        XCTAssertEqual(current.binding.sourceConfigVersion, 6)
        XCTAssertEqual(current.rows.first?.key, "counter.temp")
    }

    // MARK: GET api/topic/attribute-author/references

    func testReferencesIsGetWithKeyAndExpectedVersionAndDecodesPositions() async throws {
        let binding = try attributeBinding(), wire = NativeAttributeAuthorRecordingTransport(), key = UUID()
        wire.response = { _ in
            (Data(#"{"code":200,"topicId":88,"configVersion":4,"data":{"stateKey":"counter.temp","positions":["chapter:1/node:5/when","chapter:2/block:3/when"]}}"#.utf8), 200)
        }
        let references = try await attributeService(wire, binding).referencePositionsForInspection(binding: binding, key: "counter.temp", requestKey: key)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.path, "api/topic/attribute-author/references")
        XCTAssertEqual(request.query, ["topicId": "88", "scope": "", "expectedConfigVersion": "4", "key": "counter.temp"])
        XCTAssertNil(request.body)
        XCTAssertEqual(request.requestKey, key)
        XCTAssertEqual(references.stateKey, "counter.temp")
        XCTAssertEqual(references.positions, ["chapter:1/node:5/when", "chapter:2/block:3/when"])
        XCTAssertEqual(references.incompleteReason, "nativeAttribute.referencesIntegrationMissing")
        XCTAssertFalse(references.permitsDelete)
    }

    // MARK: POST api/topic/attribute-author/validate

    func testValidateIsJSONPostWithVersionedKeysAndDecodesTargetAndWarnings() async throws {
        let binding = try attributeBinding(), wire = NativeAttributeAuthorRecordingTransport(), key = UUID()
        wire.response = { _ in (Self.attributeTarget(), 200) }
        let draft = try attributeEditedDraft(binding)
        let (saveRequest, target, warnings) = try await attributeService(wire, binding).prepareSave(draft, key: key)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.path, "api/topic/attribute-author/validate")
        XCTAssertTrue(request.query.isEmpty)
        XCTAssertEqual(try attributeBodyKeys(request), ["topicId", "expectedConfigVersion", "scope", "keys"])
        XCTAssertEqual(try NativeAttributeAuthorHostEndpoint(request: request), .validate)
        XCTAssertEqual(saveRequest.path, "api/topic/attribute-author")
        XCTAssertEqual(saveRequest.method, .post)
        XCTAssertEqual(saveRequest.body, request.body)
        let validated = try XCTUnwrap(target)
        XCTAssertEqual(validated.requestKey, key)
        XCTAssertEqual(validated.requestBody, request.body)
        XCTAssertEqual(warnings, ["LABEL_RENAMED · keys[0].label: 已发布玩法仍显示旧名称"])
        XCTAssertEqual(validated.warnings, warnings)
    }

    // MARK: POST api/topic/attribute-author (versioned save with the original request headers)

    func testSaveIsJSONPostWithRequestHeadersAndDecodesTheCommittedReceipt() async throws {
        let binding = try attributeBinding(), wire = NativeAttributeAuthorRecordingTransport()
        let pending = try attributePending(binding), committed = try attributeCommitted(pending)
        wire.response = { _ in (committed, 200) }
        let reply = try await attributeService(wire, binding).submitWithReceipt(pending)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.path, "api/topic/attribute-author")
        XCTAssertTrue(request.query.isEmpty)
        XCTAssertTrue(request.isVersionedMutation)
        XCTAssertEqual(try attributeBodyKeys(request), ["topicId", "expectedConfigVersion", "scope", "keys"])
        let wireRequest = try request.urlRequest(configuration: try APIConfiguration(baseURL: URL(string: "https://attribute-author.test")!),
                                                 token: "k60-attribute-test-token")
        XCTAssertEqual(wireRequest.httpMethod, "POST")
        XCTAssertEqual(wireRequest.url?.path, "/api/topic/attribute-author")
        XCTAssertNil(wireRequest.url?.query)
        XCTAssertEqual(wireRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(wireRequest.value(forHTTPHeaderField: "X-Attribute-Request-Protocol"), "original-attribute-author-request-v1")
        XCTAssertEqual(wireRequest.value(forHTTPHeaderField: "X-Attribute-Request-Id"), request.requestKey.uuidString.lowercased())
        XCTAssertEqual(wireRequest.value(forHTTPHeaderField: "X-Attribute-Request-SHA256"), request.originalPayloadSHA256)
        XCTAssertEqual(wireRequest.value(forHTTPHeaderField: "X-Attribute-Session-Epoch"), "1")
        guard case .confirmed(let receipt) = reply else { return XCTFail("expected a confirmed receipt, got \(reply)") }
        XCTAssertEqual(receipt.requestKey, request.requestKey)
        XCTAssertEqual(receipt.binding.sourceConfigVersion, 5)
        XCTAssertEqual(try receipt.readback().rows.first?.label, "气温")
    }

    // MARK: DELETE api/topic/attribute-author (same path, key in the query)

    func testDeleteIsDeleteWithKeyAndExpectedVersionInTheQueryAndNoBody() throws {
        let binding = try attributeBinding(), key = UUID()
        let request = try NativeAttributeAuthorRequest.definitionDelete("counter.temp", binding: binding, requestKey: key)
        XCTAssertEqual(request.method, .delete)
        XCTAssertEqual(request.path, "api/topic/attribute-author")
        XCTAssertEqual(request.query, ["topicId": "88", "scope": "", "expectedConfigVersion": "4", "key": "counter.temp"])
        XCTAssertNil(request.body)
        XCTAssertTrue(request.isVersionedMutation)
        XCTAssertEqual(try NativeAttributeAuthorHostEndpoint(request: request), .delete)
    }

    // MARK: GET api/topic/attribute-author/request (original receipt read; never resends the write)

    func testOriginalRequestReadIsGetWithTheEightReceiptFieldsAndConfirmsTheCommit() async throws {
        let binding = try attributeBinding(), wire = NativeAttributeAuthorRecordingTransport()
        let pending = try attributePending(binding), committed = try attributeCommitted(pending)
        wire.response = { _ in (committed, 200) }
        let reply = try await attributeService(wire, binding).recoverOriginal(pending)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.path, "api/topic/attribute-author/request")
        XCTAssertNil(request.body)
        XCTAssertEqual(Set(request.query.keys), ["topicId", "expectedConfigVersion", "scope", "requestId", "protocolVersion",
                                                 "sessionEpoch", "method", "payloadSHA256"])
        XCTAssertEqual(request.query["topicId"], "88")
        XCTAssertEqual(request.query["expectedConfigVersion"], "4")
        XCTAssertEqual(request.query["requestId"], pending.request.requestKey.uuidString.lowercased())
        XCTAssertEqual(request.query["protocolVersion"], "original-attribute-author-request-v1")
        XCTAssertEqual(request.query["sessionEpoch"], "1")
        XCTAssertEqual(request.query["method"], "POST")
        XCTAssertEqual(request.query["payloadSHA256"], pending.request.originalPayloadSHA256)
        XCTAssertEqual(try NativeAttributeAuthorHostEndpoint(request: request), .requestReceipt)
        guard case .confirmed(let receipt) = reply else { return XCTFail("expected a confirmed receipt, got \(reply)") }
        XCTAssertEqual(receipt.binding.sourceConfigVersion, 5)
    }

    // MARK: GET api/topic/module-preflight

    func testModulePreflightIsGetWithTopicScopeAndVersionAndDecodesReadyAndIssues() async throws {
        let binding = try attributeBinding(), wire = NativeAttributeAuthorRecordingTransport(), key = UUID()
        wire.response = { _ in
            (Data(#"{"code":200,"data":{"topicId":88,"configVersion":4,"ready":false,"issues":[{"level":"error","code":"MODULE_MISSING","message":"缺少模块","field":"moduleKey","nodeId":5},{"level":"warn","code":"MODULE_EMPTY","message":"模块为空","field":"title"}]}}"#.utf8), 200)
        }
        let result = try await attributeService(wire, binding).modulePreflight(binding, key: key)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.path, "api/topic/module-preflight")
        XCTAssertEqual(request.query, ["topicId": "88", "scope": "", "expectedConfigVersion": "4"])
        XCTAssertNil(request.body)
        XCTAssertEqual(try NativeAttributeAuthorHostEndpoint(request: request), .modulePreflight)
        XCTAssertEqual(result.topicID, 88)
        XCTAssertEqual(result.configVersion, 4)
        XCTAssertFalse(result.ready)
        XCTAssertEqual(result.requestKey, key)
        XCTAssertEqual(result.issues.count, 2)
        XCTAssertEqual(result.issues[0].level, "error")
        XCTAssertEqual(result.issues[0].code, "MODULE_MISSING")
        XCTAssertEqual(result.issues[0].message, "缺少模块")
        XCTAssertEqual(result.issues[0].field, "moduleKey")
        XCTAssertEqual(result.issues[0].nodeID, 5)
        XCTAssertEqual(result.issues[1].level, "warn")
        XCTAssertEqual(result.issues[1].field, "title")
        XCTAssertNil(result.issues[1].nodeID)
    }
}

import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// K60-B depth pins (lane k60-contracts-d): city-orientation answer/receipt, the theme backpack
/// action write and the video-bounty accrual catalog marker. Each drives the real Core service
/// or catalog; nothing is sent to a network.
@MainActor final class K60PlayDepthContractTests: XCTestCase {
    private let k60DepthBase = URL(string: "https://k60-depth.test/native")!
    private let k60DepthRequestID = UUID(uuidString: "6F0B7C1A-2D3E-4F50-8A61-7B8C9D0E1F20")!

    private final class K60DepthWire: HTTPTransport {
        var data = Data(); var requests: [URLRequest] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (data, 200) }
    }

    private func k60OrientationCommand() throws -> CityOrientationTaskCommand {
        try CityOrientationTaskCommand(sessionID: 314, nodeID: 2718, requestID: k60DepthRequestID, expectedVersion: 5, answer: "钟楼")
    }

    private func k60OrientationService(_ wire: K60DepthWire) throws -> CityOrientationTaskService {
        CityOrientationTaskService(configuration: try APIConfiguration(baseURL: k60DepthBase), transport: wire,
                                   receiptTransport: wire, answerTransport: wire,
                                   receiptSessionID: 314, answerSessionID: 314)
    }

    /// Realistic MP answer reply (`pages/play/city-orientation` submit → 回答正确, score + xp).
    private func k60OrientationEnvelope(_ command: CityOrientationTaskCommand) throws -> Data {
        let inner: [String: Any] = ["code": 200, "msg": "回答正确",
                                    "data": ["nodeId": 2718, "puzzleScore": 30, "xp": 12, "answerWrong": false]]
        let receipt: [String: Any] = ["contract": "CITY_ORIENTATION_ANSWER_V1", "sessionId": 314, "nodeId": 2718,
                                      "requestId": command.requestId, "payloadHash": command.payloadHash,
                                      "configVersion": 2, "revision": 6, "outcome": "APPLIED", "response": inner]
        return try JSONSerialization.data(withJSONObject: ["code": 200, "data": receipt])
    }

    func testCityOrientationAnswerIsSortedJSONPostWithFiveFieldsAndDecodesReceipt() async throws {
        let wire = K60DepthWire(), command = try k60OrientationCommand()
        wire.data = try k60OrientationEnvelope(command)
        let service = try k60OrientationService(wire)
        let receipt = try await service.submit(command, token: "k60-depth-token")
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/play/city-orientation/answer")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-depth-token")
        XCTAssertFalse(request.httpShouldHandleCookies)
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["sessionId", "nodeId", "requestId", "expectedVersion", "answer"])
        XCTAssertEqual(object["sessionId"] as? Int, 314)
        XCTAssertEqual(object["nodeId"] as? Int, 2718)
        XCTAssertEqual(object["requestId"] as? String, k60DepthRequestID.uuidString)
        XCTAssertEqual(object["expectedVersion"] as? Int, 5)
        XCTAssertEqual(object["answer"] as? String, "钟楼")
        let route = try XCTUnwrap(CityOrientationTaskRoute(request: request, baseURL: k60DepthBase))
        XCTAssertEqual(route.capability, .answer)
        XCTAssertEqual(route.sessionID, 314)
        XCTAssertEqual(receipt.contract, "CITY_ORIENTATION_ANSWER_V1")
        XCTAssertEqual(receipt.sessionId, 314)
        XCTAssertEqual(receipt.nodeId, 2718)
        XCTAssertEqual(receipt.requestId, k60DepthRequestID.uuidString)
        XCTAssertEqual(receipt.configVersion, 2)
        XCTAssertEqual(receipt.revision, 6)
        XCTAssertTrue(receipt.succeeded)
        XCTAssertEqual(receipt.message, "回答正确")
        XCTAssertEqual(receipt.score, 30)
        XCTAssertEqual(receipt.xp, 12)
        XCTAssertFalse(receipt.answerWrong)
    }

    func testCityOrientationReceiptIsBareGetWithSessionNodeRequestQueryAndDecodesOriginal() async throws {
        let wire = K60DepthWire(), command = try k60OrientationCommand()
        wire.data = try k60OrientationEnvelope(command)
        let service = try k60OrientationService(wire)
        let original = try await service.original(command, token: "k60-depth-token")
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.url?.path, "/native/api/play/city-orientation/receipt")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        let url = try XCTUnwrap(request.url)
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(items.map(\.name), ["sessionId", "nodeId", "requestId"])
        XCTAssertEqual(items.map { $0.value ?? "" }, ["314", "2718", k60DepthRequestID.uuidString])
        let route = try XCTUnwrap(CityOrientationTaskRoute(request: request, baseURL: k60DepthBase))
        XCTAssertEqual(route.capability, .receiptRead)
        let receipt = try XCTUnwrap(original)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.revision, 6)
        XCTAssertEqual(receipt.score, 30)
    }

    func testCityOrientationReceiptPendingDecodesAsNoOriginalYet() async throws {
        let wire = K60DepthWire(), command = try k60OrientationCommand()
        let pending: [String: Any] = ["outcome": "PENDING", "sessionId": 314, "nodeId": 2718, "requestId": command.requestId]
        wire.data = try JSONSerialization.data(withJSONObject: ["code": 200, "data": pending])
        let original = try await k60OrientationService(wire).original(command, token: "k60-depth-token")
        XCTAssertNil(original)
        XCTAssertEqual(wire.requests.count, 1)
    }

    // MARK: theme backpack action

    private final class K60DepthIdentity {
        var value: PlayExperienceSession?
        init(_ value: PlayExperienceSession?) { self.value = value }
    }

    private func k60BackpackState(version: Int) -> String {
        "{\"sessionId\":41,\"topicId\":7,\"activityId\":0,\"version\":\(version),\"status\":\"ACTIVE\",\"inventoryEnabled\":true,\"runtimeScope\":\"PLAYER\",\"used\":3,\"capacity\":6,\"allowDiscard\":true,\"contents\":[{\"kind\":\"ITEM\",\"id\":\"tea\",\"name\":\"热茶\",\"stat\":\"sys.hp\",\"delta\":2,\"quantity\":3,\"slotCost\":1}],\"pending\":{},\"allowedActions\":[]}"
    }

    private func k60BackpackReply(_ text: String) -> PlayRecoveryRecordingTransport.Response {
        .reply(Data(("{\"code\":200,\"data\":" + text + "}").utf8), 200)
    }

    func testThemeActionUseIsSortedJSONPostWithCommandFieldsAndDecodesNextVersion() async throws {
        let identity = K60DepthIdentity(try PlayExperienceSession(accountID: 11, epoch: 1, namespace: "k60-depth", token: "k60-depth-token", role: "player"))
        let session = try XCTUnwrap(identity.value)
        let store = try PlayThemeBackpackRecoveryStore(session: session, scope: .topic(7), topicID: 7,
                                                        anchors: BackpackRecoveryTestAnchors(), ciphertexts: BackpackRecoveryTestCiphertexts())
        let http = PlayRecoveryRecordingTransport()
        http.queues["/api/play/theme/state"] = [k60BackpackReply(k60BackpackState(version: 3))]
        http.responses["/api/play/theme/state"] = k60BackpackReply(k60BackpackState(version: 4))
        http.responses["/api/play/theme/action"] = k60BackpackReply(k60BackpackState(version: 4))
        let service = PlayThemeBackpackActionService(configuration: try APIConfiguration(baseURL: URL(string: "https://k60-depth.test/")!),
                                                     transport: http, accepted: true)
        let actions = PlayThemeBackpackActions(service: service, scope: .topic(7), topicID: 7, current: { identity.value }, recovery: store)
        await actions.refresh()
        try actions.begin(.use, contentID: "tea")
        await actions.confirm()
        let posts = http.requests.filter { $0.httpMethod == "POST" }
        XCTAssertEqual(posts.count, 1)
        let request = try XCTUnwrap(posts.first)
        XCTAssertEqual(request.url?.path, "/api/play/theme/action")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-depth-token")
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["sessionId", "expectedVersion", "actionId", "operation", "contentId"])
        XCTAssertEqual(object["sessionId"] as? Int, 41)
        XCTAssertEqual(object["expectedVersion"] as? Int, 3)
        XCTAssertEqual(object["operation"] as? String, "USE")
        XCTAssertEqual(object["contentId"] as? String, "tea")
        XCTAssertTrue((object["actionId"] as? String)?.hasPrefix("bag_") == true)
        XCTAssertEqual(actions.lastConfirmedOperation, .use)
        let facts = try XCTUnwrap(actions.facts)
        XCTAssertEqual(facts.version, 4)
        XCTAssertEqual(facts.sessionID, 41)
        XCTAssertEqual(facts.topicID, 7)
        XCTAssertEqual(facts.activityID, 0)
        XCTAssertEqual(facts.status, "ACTIVE")
        XCTAssertEqual(facts.backpack.used, 3)
        XCTAssertEqual(facts.backpack.capacity, 6)
        XCTAssertEqual(facts.backpack.items.map(\.id), ["tea"])
        XCTAssertEqual(facts.backpack.items.first?.quantity, 3)
        XCTAssertEqual(facts.backpack.items.first?.slotCost, 1)
        let stored = try await store.read()
        XCTAssertNil(stored)
    }

    // MARK: video-bounty accrual (catalog only: no Core sender for the write)

    func testVideoBountyAccrualIsCashSensitiveAndNeverAutoReplayed() throws {
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.moneyOrCashSensitiveMarkers.contains("/api/video-bounty/accrual"))
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite("/api/video-bounty/accrual"))
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite("api/video-bounty/accrual"))
        var request = URLRequest(url: URL(string: "https://k60-depth.test/prod-api/api/video-bounty/accrual")!)
        request.httpMethod = "POST"
        request.httpBody = Data("{\"submissionId\":88}".utf8)
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(request))
        XCTAssertFalse(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite("/api/video-bounty/campaign/list"))
    }
}

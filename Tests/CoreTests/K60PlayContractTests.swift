import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/play/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60PlayContractTests: XCTestCase {
    private final class PlayRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let playBase = URL(string: "https://play.test/")!

    private func playContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: playBase, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-play", token: "test-token", role: "player"))
    }

    private func playQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func playQueryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first { $0.name == key }?.value
    }

    private func multipartNames(_ request: URLRequest) -> Set<String> {
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var names: Set<String> = []
        for chunk in body.components(separatedBy: "name=\"").dropFirst() {
            if let end = chunk.firstIndex(of: "\"") { names.insert(String(chunk[..<end])) }
        }
        return names
    }

    private func playEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    // MARK: PlayEnvironmentService

    func testEnvironmentIsGetWithTopicIDAndDecodesWeatherAndEvents() async throws {
        let c = try playContext(), t = PlayRecorder()
        t.reply = playEnvelope(#"{"topicId":12,"city":"上海","enabled":true,"keys":["weather","daypart"],"environment":{"weather":"rain","daypart":"night","season":"unknown"},"sourceStatus":"AVAILABLE","events":[{"id":4,"ruleName":"Sunny walk","conditionKey":"weather","conditionValues":["sunny"],"active":false,"lockReason":"Not sunny now"},{"id":3,"ruleName":"Rain gate","conditionKey":"weather","conditionValues":["rain","storm"],"unlockNodeId":44,"taskLabel":"Look under the bridge","active":true,"reason":"Raining now","windowStart":"18:00","windowEnd":"23:00"}]}"#)
        let service = PlayEnvironmentService(client: PlayerCapabilityClient(context: c, transport: t))
        let result = await service.snapshot(topicID: 12)
        let snapshot = try XCTUnwrap(result)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/environment")
        XCTAssertEqual(playQueryNames(request), ["topicId"])
        XCTAssertEqual(playQueryValue(request, "topicId"), "12")
        XCTAssertEqual(snapshot.topicID, 12)
        XCTAssertEqual(snapshot.city, "上海")
        XCTAssertTrue(snapshot.enabled)
        XCTAssertEqual(snapshot.keys, ["weather", "daypart"])
        XCTAssertEqual(snapshot.weather, "rain")
        XCTAssertEqual(snapshot.daypart, "night")
        XCTAssertEqual(snapshot.environment["season"], "unknown")
        XCTAssertEqual(snapshot.sourceStatus, .available)
        XCTAssertNil(snapshot.fallbackReason)
        XCTAssertEqual(snapshot.events.count, 2)
        let active = try XCTUnwrap(snapshot.orderedEvents.first)
        XCTAssertEqual(active.id, 3)
        XCTAssertEqual(active.ruleName, "Rain gate")
        XCTAssertEqual(active.conditionKey, "weather")
        XCTAssertEqual(active.conditionValues, ["rain", "storm"])
        XCTAssertEqual(active.unlockNodeID, 44)
        XCTAssertEqual(active.taskLabel, "Look under the bridge")
        XCTAssertTrue(active.active)
        XCTAssertEqual(active.reason, "Raining now")
        XCTAssertEqual(active.windowStart, "18:00")
        XCTAssertEqual(active.windowEnd, "23:00")
        let locked = snapshot.orderedEvents[1]
        XCTAssertEqual(locked.id, 4)
        XCTAssertFalse(locked.active)
        XCTAssertEqual(locked.lockReason, "Not sunny now")
        XCTAssertNil(locked.unlockNodeID)
    }

    // MARK: JourneyContentService

    private func journey(_ t: PlayRecorder) throws -> JourneyContentService {
        JourneyContentService(configuration: try APIConfiguration(baseURL: playBase), transport: t,
                              readsEnabled: true, checksEnabled: false, collectEnabled: true)
    }

    func testCompanionLineIsGetWithScopeFieldAndDecodesTrimmedLine() async throws {
        let t = PlayRecorder()
        t.reply = playEnvelope(#"{"line":"  Keep left at the fountain.  "}"#)
        let line = try await journey(t).companion(scope: .topic(12), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/companionLine")
        XCTAssertEqual(playQueryNames(request), ["topicId"])
        XCTAssertEqual(playQueryValue(request, "topicId"), "12")
        XCTAssertEqual(line, "Keep left at the fountain.")
    }

    func testEggCollectIsMultipartPostWithEggContentAndTopic() async throws {
        let t = PlayRecorder()
        t.reply = playEnvelope("null")
        let egg = try XCTUnwrap(JourneyEgg(raw: .object(["id": .integer(31), "lat": .number(31.2), "lng": .number(121.4), "text": .string("Old stone lion")])))
        try await journey(t).collect(topicID: 12, egg: egg, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/egg/collect")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertEqual(multipartNames(request), ["eggId", "content", "topicId"])
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("name=\"eggId\"\r\n\r\n31\r\n"))
        XCTAssertTrue(body.contains("name=\"content\"\r\n\r\nOld stone lion\r\n"))
        XCTAssertTrue(body.contains("name=\"topicId\"\r\n\r\n12\r\n"))
    }

    // MARK: OrientSessionService

    func testOrientSessionIsGetWithSessionIDAndDecodesRunningPhase() async throws {
        let t = PlayRecorder()
        t.reply = playEnvelope(#"{"sessionId":9,"topicId":12,"activityId":0,"phase":"RUNNING","status":0,"configVersion":3,"ackConfigVersion":3,"startedAt":1764380000000,"elapsedMs":42000,"serverNow":1764380042000,"resumed":true}"#)
        let service = OrientSessionService(configuration: try APIConfiguration(baseURL: playBase), transport: t)
        let scope = try OrientSessionScope(topicID: 12, productType: 1)
        let view = try await service.view(sessionID: 9, scope: scope, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/orient/session")
        XCTAssertEqual(playQueryNames(request), ["sessionId"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(view.sessionID, 9)
        XCTAssertEqual(view.scope, scope)
        XCTAssertEqual(view.phase, .running)
        XCTAssertEqual(view.status, 0)
        XCTAssertEqual(view.configVersion, 3)
        XCTAssertEqual(view.ackConfigVersion, 3)
        XCTAssertEqual(view.startedAt, 1764380000000)
        XCTAssertEqual(view.elapsedMs, 42000)
        XCTAssertEqual(view.serverNow, 1764380042000)
        XCTAssertEqual(view.resumed, true)
        XCTAssertNil(view.replayed)
    }

    // MARK: api/play/check/{bargain,momentum,rest} (catalog pin: wired in the China catalog, no native sender)

    func testCheckBargainMomentumRestAreWiredCatalogRoutesWithoutANativeSender() {
        for path in ["/api/play/check/bargain", "/api/play/check/momentum", "/api/play/check/rest"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: path), path)
            XCTAssertNil(ChinaReviewedRouteCapability.forcedOff(path), path)
        }
        // The native D20 check sends only roll / reroll / settle (and reads `check/receipt`).
        XCTAssertEqual(JourneyCheckAction.allCases.map(\.rawValue), ["roll", "reroll", "settle"])
        for action in ["bargain", "momentum", "rest"] { XCTAssertNil(JourneyCheckAction(rawValue: action), action) }
    }
}

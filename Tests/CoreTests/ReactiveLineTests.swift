import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class ReactiveFakeHTTP: HTTPTransport {
    var requests: [URLRequest] = []
    var responses: [String] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.badServerResponse) }
        return (Data(responses.removeFirst().utf8), 200)
    }
}

/// L13: the iOS renderer reads the same `reactiveLine` shape as the mini program and keeps old servers working.
@MainActor final class ReactiveLineTests: XCTestCase {
    private func api(_ http: ReactiveFakeHTTP) throws -> JourneyContentService {
        JourneyContentService(configuration: try APIConfiguration(baseURL: URL(string: "https://fixture.example")!), transport: http,
                              readsEnabled: true)
    }

    func testParsesReactivePayloadAndBubbleText() throws {
        let raw = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"text":" 又见面啦。 ","speaker":"老张","channel":"companion","concept":"NAV_PROGRESS","ruleId":"nav_returning","lineId":"nav_returning/a","remembered":true}"#.utf8))
        let line = try XCTUnwrap(ReactiveLine(wire: raw))
        XCTAssertEqual(line.text, "又见面啦。"); XCTAssertEqual(line.speaker, "老张")
        XCTAssertEqual(line.lineID, "nav_returning/a"); XCTAssertNil(line.voice)
        XCTAssertEqual(line.bubbleText, "老张：又见面啦。")
        XCTAssertNil(ReactiveLine(wire: .object(["text": .string("  ")])))
        XCTAssertNil(ReactiveLine(wire: .null))
    }

    func testCompanionKeepsLegacyLineAndPrefersReactive() async throws {
        let http = ReactiveFakeHTTP()
        http.responses = [#"{"code":200,"data":{"slot":"explore_first","line":"慢慢逛"}}"#,
                          #"{"code":200,"data":{"line":"又见面啦。","reactiveLine":{"text":"又见面啦。","speaker":"老张","channel":"companion","concept":"NAV_PROGRESS","ruleId":"r","lineId":"r/a"}}}"#]
        let service = try api(http)
        let legacy = try await service.companionReactiveLine(scope: .topic(3), token: "fixture-token")
        XCTAssertEqual(legacy?.text, "慢慢逛"); XCTAssertNil(legacy?.speaker)
        let text = try await service.companion(scope: .topic(3), token: "fixture-token")
        XCTAssertEqual(text, "老张：又见面啦。")
    }

    func testReactiveLineEndpointIsMultipartAndRejectsJudgementConcepts() async throws {
        let http = ReactiveFakeHTTP()
        http.responses = [#"{"code":200,"data":{"reactiveLine":{"text":"收摊了,明天见。","speaker":"摊主","channel":"finale","concept":"RUN_END","ruleId":"end","lineId":"end/a"}}}"#,
                          #"{"code":200,"data":{"reactiveLine":null}}"#]
        let service = try api(http)
        let line = try await service.reactiveLine(scope: .activity(70), concept: "RUN_END", channel: "finale", token: "fixture-token")
        XCTAssertEqual(line?.speaker, "摊主")
        let request = try XCTUnwrap(http.requests.first)
        XCTAssertEqual(request.httpMethod, "POST"); XCTAssertEqual(request.url?.path, "/api/play/reactive/line")
        let body = String(data: try XCTUnwrap(request.httpBody), encoding: .utf8)!
        XCTAssertTrue(body.contains("name=\"activityId\"")); XCTAssertFalse(body.contains("name=\"topicId\""))
        XCTAssertTrue(body.contains("name=\"concept\"")); XCTAssertFalse(body.contains("name=\"nodeId\""))
        let none = try await service.reactiveLine(scope: .topic(3), concept: "SHARE", channel: "share", token: "fixture-token")
        XCTAssertNil(none)
        for concept in ["KIT_FAIL", "KIT_PASS", "HINT_REQUEST"] {
            do { _ = try await service.reactiveLine(scope: .topic(3), concept: concept, channel: "wrongReply", token: "fixture-token"); XCTFail(concept) }
            catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
        }
        XCTAssertEqual(http.requests.count, 2)
    }
}

/// L13 / g5 #1: `Tests/Fixtures/Gameplay/kits.json` is a byte copy of the backend
/// `chengyinhub-system/src/main/resources/gameplay/kits.json`. Copy it again whenever the backend list changes.
final class KitManifestDriftTests: XCTestCase {
    private func manifest() throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/Gameplay/kits.json")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    /// Port onto the current line: the app catalog moved on after this backend copy was taken (MP 以物换物 / 调音台
    /// are no longer gaps, predict 不选，继续 skip, compass START_CHALLENGE, the sensor kits' failure report / skip,
    /// photoCheck records with SUBMIT_PHOTO_RECORD). Listed exactly so any other drift still fails; drop this
    /// when kits.json is copied from the backend again.
    private static let closedGaps: Set<String> = ["barter", "mixer"]
    private static let sensor: Set<String> = [PlayKitSensorStation.reportAction, PlayKitSensorStation.skipAction]
    private static let laterAdded: [String: Set<String>] = [
        "predict": ["SKIP_CLOSED_PREDICT"], "photoCheck": [PlayKitInputContract.recordAction],
        "steps": sensor, "ballShake": sensor, "quietHold": sensor, "shout": sensor, "compass": sensor.union(["START_CHALLENGE"]),
        "barter": ["SUBMIT_BARTER"], "mixer": ["SUBMIT_MIXER"],
        // r17-L11 multi-slot accusation rides on qa.
        "qa": ["SUBMIT_ACCUSATION"]
    ]
    /// r17-L14 deduction kits (casebook / testimony / street sequence): in the app catalog, not yet in this backend copy.
    private static let laterKits: Set<String> = ["casebook", "testimony", "streetSeq"]
    private static let laterRemoved: [String: Set<String>] = ["photoCheck": ["RECORD"]]

    func testActionCatalogMatchesManifest() throws {
        let m = try manifest()
        let kits = try XCTUnwrap(m["kits"] as? [[String: Any]])
        let gaps = Set(try XCTUnwrap(m["appActionGaps"] as? [String])).subtracting(Self.closedGaps)
        let appOnly = Set(try XCTUnwrap(m["appOnlyActions"] as? [String]))
        let expected = Set(kits.compactMap { $0["key"] as? String }).subtracting(gaps).union(appOnly).union(Self.laterKits)
        XCTAssertEqual(Set(PlayKitActionCatalog.actions.keys), expected)
        for kit in kits {
            guard let key = kit["key"] as? String, let actions = kit["actions"] as? [String], let app = PlayKitActionCatalog.actions[key] else { continue }
            let want = Set(actions).subtracting(Self.laterRemoved[key] ?? []).union(Self.laterAdded[key] ?? [])
            XCTAssertEqual(app, want, key)
        }
    }

    func testR5MainsMatchManifestMinusDeclaredGaps() throws {
        let m = try manifest()
        let kits = try XCTUnwrap(m["kits"] as? [[String: Any]])
        let gaps = Set(try XCTUnwrap(m["appR5MainGaps"] as? [String]))
        let mains = Set(kits.filter { $0["mainGameplay"] as? Bool == true }.compactMap { $0["key"] as? String })
        XCTAssertEqual(Set(TemplateR5Authoring.mains), mains.subtracting(gaps))
    }
}

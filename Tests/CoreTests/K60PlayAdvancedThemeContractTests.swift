import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the advanced-game, theme-records and character-card routes under
/// `api/play/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 20). Each test drives
/// the real Core service through a recording transport and pins the HTTP method, the query/body
/// parameter names and the fields decoded from a realistic fixture.
@MainActor final class K60PlayAdvancedThemeContractTests: XCTestCase {
    private final class AdvancedRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        var byPath: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            if let routed = byPath[request.url?.path ?? ""] { return (routed, 200) }
            return (reply, 200)
        }
    }

    private let advancedBase = URL(string: "https://play.test/")!

    private func advancedService(_ t: AdvancedRecorder) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: advancedBase), transport: t,
                              enabled: [.reads, .advanced])
    }

    private func advancedEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func advancedQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func advancedJSON(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    private let advancedView = #"{"sessionId":501,"activityId":0,"topicId":12,"nodeId":42,"status":"ACTIVE","version":1,"score":30,"ownerType":1,"readyForBase":true,"deadlineAt":1764400000000,"present":"inline","config":{"kind":"sort","multiplayer":{"enabled":false}},"draws":[{"card":"lantern"}],"vars":{"lantern":true},"clues":[{"id":"c1","text":"A torn ticket"}]}"#

    private let advancedViewNext = #"{"sessionId":501,"activityId":0,"topicId":12,"nodeId":42,"status":"DONE","version":2,"score":80,"readyForBase":true,"config":{"kind":"sort"}}"#

    // MARK: advanced game

    func testAdvancedStartIsJSONPostWithScopeNodeAndClientCapabilitiesAndDecodesState() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(advancedView)
        let state = try await advancedService(t).startAdvanced(activityID: 0, topicID: 12, nodeID: 42, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/advanced/start")
        XCTAssertNil(request.url?.query)
        let keys = Set(advancedJSON(request).keys)
        XCTAssertTrue(keys.isSuperset(of: ["activityId", "topicId", "nodeId", "clientPlatform", "supportedCapabilities"]))
        XCTAssertTrue(keys.subtracting(["activityId", "topicId", "nodeId", "clientPlatform", "supportedCapabilities", "clientVersion"]).isEmpty)
        XCTAssertEqual(advancedJSON(request)["nodeId"] as? Int, 42)
        XCTAssertEqual(state.sessionID, 501)
        XCTAssertEqual(state.topicID, 12)
        XCTAssertEqual(state.nodeID, 42)
        XCTAssertEqual(state.status, "ACTIVE")
        XCTAssertEqual(state.version, 1)
        XCTAssertEqual(state.score, 30)
        XCTAssertEqual(state.ownerType, 1)
        XCTAssertTrue(state.readyForBase)
        XCTAssertEqual(state.deadlineAt, 1_764_400_000_000)
        XCTAssertTrue(state.inline)
        XCTAssertEqual(state.config["kind"].text, "sort")
        XCTAssertFalse(state.isMultiplayer)
        XCTAssertEqual(state.draws.count, 1)
        XCTAssertEqual(state.storyVariables["lantern"]?.bool, true)
        XCTAssertEqual(state.clues.first?["text"].text, "A torn ticket")
    }

    func testAdvancedStateIsGetWithSessionIDOnly() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(advancedView)
        let state = try await advancedService(t).advancedState(sessionID: 501, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/advanced/state")
        XCTAssertEqual(advancedQuery(request), ["sessionId": "501"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(state.sessionID, 501)
        XCTAssertEqual(state.status, "ACTIVE")
    }

    func testAdvancedActionIsJSONPostWithVersionIdempotencyKeyActionAndPayload() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(advancedViewNext)
        let pending = PlayAdvancedPending(sessionID: 501, version: 1, key: "adv-key-1", action: "SUBMIT_SORT",
                                          payload: ["order": .array([.string("b"), .string("a")])])
        let state = try await advancedService(t).advancedAction(pending, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/advanced/action")
        let body = advancedJSON(request)
        XCTAssertEqual(Set(body.keys), ["sessionId", "version", "idempotencyKey", "action", "payload"])
        XCTAssertEqual(body["idempotencyKey"] as? String, "adv-key-1")
        XCTAssertEqual(body["action"] as? String, "SUBMIT_SORT")
        XCTAssertEqual(body["version"] as? Int, 1)
        XCTAssertEqual(state.version, 2)
        XCTAssertEqual(state.status, "DONE")
        XCTAssertEqual(state.score, 80)
    }

    func testAdvancedReceiptIsGetWithSessionAndIdempotencyKeyAndHydratesView() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope("{\"sessionId\":501,\"idempotencyKey\":\"adv-key-1\",\"view\":" + advancedViewNext + "}")
        let pending = PlayAdvancedPending(sessionID: 501, version: 1, key: "adv-key-1", action: "SUBMIT_SORT", payload: [:])
        let state = try await advancedService(t).advancedReceipt(pending, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/advanced/receipt")
        XCTAssertEqual(advancedQuery(request), ["sessionId": "501", "idempotencyKey": "adv-key-1"])
        XCTAssertEqual(state.version, 2)
        XCTAssertEqual(state.status, "DONE")
    }

    func testAdvancedLeaderboardIsGetWithActivityTopicNodeAndKeepsRankedRows() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(#"[{"rank":1,"ownerId":7,"score":120,"elapsedSeconds":95,"completedUnits":6,"displayName":"Lin"},{"rank":2,"ownerId":9,"score":80,"elapsedSeconds":140,"completedUnits":5,"displayName":"Team Lantern"}]"#)
        let rows = try await advancedService(t).advancedLeaderboard(activityID: 0, topicID: 12, nodeID: 42, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/advanced/leaderboard")
        XCTAssertEqual(advancedQuery(request), ["activityId": "0", "topicId": "12", "nodeId": "42"])
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.first?["displayName"].text, "Lin")
        XCTAssertEqual(rows.first?["score"].integer, 120)
        XCTAssertEqual(rows.last?["completedUnits"].integer, 5)
    }

    // MARK: theme records

    func testThemeHistoryIsGetWithTopicLimitAndCursorAndDecodesRows() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(#"[{"sessionId":88,"topicId":12,"scope":"SOLO","sceneName":"Canal night","result":{"title":"Lantern keeper","success":true,"summary":"You found the way home","endedAt":1764380000000}},{"sessionId":87,"topicId":12,"scope":"TEAM","sceneName":"Old gate"}]"#)
        let raw = try await advancedService(t).themeHistory(topicID: 12, beforeSessionID: 90, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/theme/history")
        XCTAssertEqual(advancedQuery(request), ["topicId": "12", "limit": "20", "beforeSessionId": "90"])
        let rows = raw.compactMap(PlayThemeHistoryRow.init)
        XCTAssertEqual(rows.map(\.sessionID), [88, 87])
        XCTAssertEqual(rows.first?.outcome, .titled("Lantern keeper"))
        XCTAssertEqual(rows.first?.sceneName, "Canal night")
        XCTAssertEqual(rows.first?.summary, "You found the way home")
        XCTAssertEqual(rows.first?.hasCard, true)
        XCTAssertNotNil(rows.first?.endedAt)
        XCTAssertEqual(rows.last?.isTeam, true)
        XCTAssertEqual(rows.last?.outcome, .inProgress)
    }

    func testThemeCardIsGetWithSessionIDAndDecodesResultCard() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(#"{"title":"Lantern keeper","cover":"https://cdn.play.test/c.jpg","summary":"You found the way home","scene":"Canal night","hp":7,"luck":2,"actions":11,"rescues":1,"hpName":"Spirit","items":[{"name":"Lantern","quantity":1}],"medals":[{"name":"Night owl","quantity":1}],"epilogues":[{"name":"Ferryman","line":"He waves from the pier."}],"exhibits":["Torn ticket"],"unlocks":{"known":[{"title":"Dawn"}]},"nextScene":{"name":"Harbour"}}"#)
        let raw = try await advancedService(t).themeCard(sessionID: 88, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/theme/card")
        XCTAssertEqual(advancedQuery(request), ["sessionId": "88"])
        let card = PlayThemeResultCard(raw, sessionID: 88)
        XCTAssertEqual(card.title, "Lantern keeper")
        XCTAssertEqual(card.coverURL, "https://cdn.play.test/c.jpg")
        XCTAssertEqual(card.scene, "Canal night")
        XCTAssertEqual(card.values.count, 4)
        XCTAssertEqual(card.values.first?.name, .server("Spirit"))
        XCTAssertEqual(card.values.first?.value, "7")
        XCTAssertEqual(card.items.first?.name, "Lantern")
        XCTAssertEqual(card.medals.first?.quantity, 1)
        XCTAssertEqual(card.epilogues.first?.line, "He waves from the pier.")
        XCTAssertEqual(card.exhibits, ["Torn ticket"])
        XCTAssertEqual(card.knownEndings, ["Dawn"])
        XCTAssertEqual(card.nextScene, "Harbour")
    }

    func testThemeStateIsGetWithTopicAndSessionAndKeepsReplayFacts() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(#"{"sessionId":88,"topicId":12,"replayAllowed":true,"playInstanceId":"replay:87","scope":"SOLO"}"#)
        let raw = try await advancedService(t).themeReplayState(topicID: 12, sessionID: 88, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/theme/state")
        XCTAssertEqual(advancedQuery(request), ["topicId": "12", "sessionId": "88"])
        let facts = try XCTUnwrap(PlayThemeReplayFacts(raw))
        XCTAssertEqual(facts.sessionID, 88)
        XCTAssertEqual(facts.topicID, 12)
        XCTAssertTrue(facts.replayAllowed)
        XCTAssertTrue(facts.confirmsReplay(of: 87))
        XCTAssertFalse(facts.isTeam)
    }

    func testThemeReplayIsJSONPostWithSessionIDOnly() async throws {
        let t = AdvancedRecorder()
        t.reply = advancedEnvelope(#"{"sessionId":89,"topicId":12,"playInstanceId":"replay:88"}"#)
        let raw = try await advancedService(t).themeReplay(sessionID: 88, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/theme/replay")
        XCTAssertNil(request.url?.query)
        let body = advancedJSON(request)
        XCTAssertEqual(Set(body.keys), ["sessionId"])
        XCTAssertEqual(body["sessionId"] as? Int, 88)
        XCTAssertEqual(raw["sessionId"].integer, 89)
        XCTAssertEqual(raw["playInstanceId"].text, "replay:88")
    }

    // MARK: character card

    private let characterCard = #"{"topicId":71,"created":true,"running":true,"attributes":[{"stateKey":"counter.str","label":"Strength","value":5,"min":0,"max":20,"displayType":"bar","persistScope":"run"},{"stateKey":"counter.wit","label":"Wit","value":3,"min":0,"max":10,"displayType":"number","persistScope":"topic"}],"rpg":{"enabled":true,"environment":{"weather":"rain","daypart":"afternoon"}}}"#

    func testCharacterIsGetWithTopicIDAndDecodesAttributesAndEnvironment() async throws {
        let t = AdvancedRecorder()
        t.byPath["/api/play/character"] = advancedEnvelope(characterCard)
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-play", token: "test-token")
        let model = try XCTUnwrap(CharacterCardReadback(topicID: 71, service: try advancedService(t), currentSession: { session }))
        await model.load()
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/character")
        XCTAssertEqual(advancedQuery(request), ["topicId": "71"])
        XCTAssertEqual(model.availability, .ready)
        let card = try XCTUnwrap(model.card)
        XCTAssertEqual(card.topicID, 71)
        XCTAssertTrue(card.created)
        XCTAssertTrue(card.running)
        XCTAssertEqual(card.attributes.map(\.stateKey), ["counter.str", "counter.wit"])
        XCTAssertEqual(card.attributes.first?.label, "Strength")
        XCTAssertEqual(card.attributes.first?.value, 5)
        XCTAssertEqual(card.attributes.last?.persistScope, "topic")
        XCTAssertEqual(card.environment.weather, .known("rain"))
    }

    func testRpgStatusIsGetWithTopicAndActivityAndOverlaysEnvironmentAndParty() async throws {
        let t = AdvancedRecorder()
        t.byPath["/api/play/character"] = advancedEnvelope(characterCard)
        t.byPath["/api/play/rpg/status"] = advancedEnvelope(#"{"topicId":71,"running":true,"rpg":{"enabled":true,"environment":{"weather":"fog","asOf":1000,"expiresAt":2000}},"party":{"members":[{"memberId":8,"displayName":"Mei","roleCode":"OBSERVER","status":"CONFIRMED"}]}}"#)
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-play", token: "test-token")
        let model = try XCTUnwrap(CharacterCardReadback(topicID: 71, activityID: 41, service: try advancedService(t), currentSession: { session }))
        await model.load()
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/play/character", "/api/play/rpg/status"])
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(advancedQuery(request), ["topicId": "71", "activityId": "41"])
        let card = try XCTUnwrap(model.card)
        XCTAssertEqual(card.environment.weather, .known("fog"))
        XCTAssertEqual(card.party.members.first?.id, 8)
        XCTAssertEqual(card.attributes.count, 2)
    }
}

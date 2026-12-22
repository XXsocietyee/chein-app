import XCTest
@testable import QuestifyCore

/// r17 L34 teammate signals and team phrases: request shapes match the mini-program, state decisions match
/// `signalView`, and an unanswered write keeps its request id.
@MainActor final class TeamSignalTests: XCTestCase {
    private final class Stub: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        /// nil = no answer (network failure).
        var reply: String?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard let reply else { throw URLError(.notConnectedToInternet) }
            return (Data(reply.utf8), 200)
        }
        func json(_ index: Int) -> [String: Any] {
            (try? JSONSerialization.jsonObject(with: requests[index].httpBody ?? Data())) as? [String: Any] ?? [:]
        }
    }
    private static let team = #"{"available":true,"ended":false,"mySlot":1,"peers":[{"slot":2,"name":"乙"},{"slot":3,"name":""}],"signals":[{"id":"11","fromSlot":2,"toSlot":1,"kind":"help","reported":true},{"id":"12","fromSlot":1,"toSlot":3,"kind":"thanks","reported":false},{"id":"13","fromSlot":3,"toSlot":1,"kind":"ready","reported":false}],"remaining":47,"mutedSlots":[3],"muteRevision":4,"phrases":[{"id":"need-hint","text":"这一步我需要一点提示。"}]}"#
    private func wire(_ json: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) }
    private func make(_ stub: Stub) -> TeamSignalCoordinator {
        let service = PlayerGapService(baseURL: URL(string: "https://example.test/native")!, accountID: 7,
                                       token: { "synthetic-token" }, transport: stub)
        var next = 0
        return TeamSignalCoordinator(service: service, activityID: 9) { next += 1; return "r\(next)" }
    }

    func testEveryPathIsGrantedInChinaGate() {
        XCTAssertEqual(PlayerGapService.teamSignalPaths.count, 5)
        for path in PlayerGapService.teamSignalPaths {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path), path)
        }
    }

    func testStateDecisions() throws {
        let state = try XCTUnwrap(TeamSignalState(try wire(Self.team)))
        XCTAssertEqual(state.kinds, [.help, .hint, .ready, .thanks])
        XCTAssertEqual(state.target(3), 3); XCTAssertEqual(state.target(9), 2, "a teammate who left falls back to the first")
        XCTAssertEqual(state.name(2), "乙"); XCTAssertNil(state.name(3))
        XCTAssertEqual(state.signals.map(state.canReport), [false, false, true], "only an unreported signal I received")
        XCTAssertEqual(state.lastIncoming?.id, "13"); XCTAssertEqual(state.mutedSlots, [3])
        let ended = try XCTUnwrap(TeamSignalState(try wire(#"{"available":true,"ended":true,"mySlot":1,"peers":[{"slot":2,"name":"乙"}],"signals":[],"phrases":[]}"#)))
        XCTAssertEqual(ended.kinds, [.thanks]); XCTAssertTrue(ended.phrases.isEmpty)
        XCTAssertFalse(try XCTUnwrap(TeamSignalState(try wire(#"{"available":false}"#))).available)
        XCTAssertFalse(try XCTUnwrap(TeamSignalState(try wire(#"{"available":true,"mySlot":1,"peers":[]}"#))).available)
        XCTAssertNil(TeamSignalState(try wire(#"{"available":true}"#)), "no seat is malformed")
    }

    func testWritesMatchMiniProgramShapesAndNeverCarryText() async {
        let stub = Stub(); stub.reply = #"{"code":200,"data":"# + Self.team + "}"
        let model = make(stub)
        await model.refresh()
        XCTAssertEqual(stub.requests[0].url?.absoluteString, "https://example.test/native/api/team/signal/state?activityId=9")
        await model.send(.help, to: 2)
        XCTAssertEqual(stub.requests[1].url?.path, "/native/api/team/signal/send")
        XCTAssertEqual(stub.json(1) as NSDictionary, ["activityId": 9, "toSlot": 2, "kind": "help", "requestId": "r1"])
        await model.setMuted(false, slot: 3)
        XCTAssertEqual(stub.json(2) as NSDictionary, ["activityId": 9, "slot": 3, "muted": false, "expectedRevision": 4, "requestId": "r2"])
        await model.report("13", reason: .harassment)
        XCTAssertEqual(stub.json(3) as NSDictionary, ["activityId": 9, "signalId": "13", "reason": "HARASSMENT", "requestId": "r3"])
        stub.reply = #"{"code":200,"data":{"messageId":61,"phraseId":"need-hint"}}"#
        await model.say("need-hint")
        XCTAssertEqual(stub.json(4) as NSDictionary, ["activityId": 9, "phraseId": "need-hint", "requestId": "r4"])
        XCTAssertEqual(model.sentPhraseID, "need-hint")
        XCTAssertTrue(model.state.available, "a phrase receipt never replaces the signal state")
    }

    func testUnansweredWriteKeepsItsRequestIDUntilTheServerAnswers() async {
        let stub = Stub(), model = make(stub)
        await model.send(.help, to: 2)
        XCTAssertEqual(model.failure, "")
        stub.reply = #"{"code":429,"msg":"请稍后再发"}"#
        await model.send(.help, to: 2)
        XCTAssertEqual(model.failure, "请稍后再发")
        await model.send(.help, to: 2)
        XCTAssertEqual((0..<3).map { stub.json($0)["requestId"] as? String }, ["r1", "r1", "r2"])
    }

    func testOnlySignalsThatArriveAfterOpeningLightTheChip() async {
        let stub = Stub(); stub.reply = #"{"code":200,"data":"# + Self.team + "}"
        let model = make(stub)
        await model.refresh()
        XCTAssertNil(model.fresh)
        stub.reply = stub.reply?.replacingOccurrences(of: #""id":"13""#, with: #""id":"14""#)
        await model.refresh()
        XCTAssertEqual(model.fresh?.id, "14")
        stub.reply = nil
        await model.refresh()
        XCTAssertEqual(model.fresh?.id, "14", "a failed poll keeps the last state")
        model.markSeen()
        XCTAssertNil(model.fresh)
    }

    func testLonePlayerStopsPollingButAFailedReadDoesNot() async {
        let stub = Stub(); let model = make(stub)
        await model.refresh(); XCTAssertFalse(model.alone, "offline is not alone")
        stub.reply = #"{"code":200,"data":{"available":false}}"#
        await model.refresh(); XCTAssertTrue(model.alone)
        stub.reply = #"{"code":200,"data":"# + Self.team + "}"
        await model.refresh(); XCTAssertFalse(model.alone)
    }
}

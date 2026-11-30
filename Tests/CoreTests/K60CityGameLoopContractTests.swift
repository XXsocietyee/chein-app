import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the CITY player read and game loop (`api/city-game/{current,participation,points}`,
/// `api/city-game/game/*`, `api/city-game/dice/*`; receipt `docs/release/receipts/k60-contracts-r3.md`, slice 8).
/// Drives the real `CityPlayerReader` and `CityGameHTTPService` through recording transports. Points are game
/// points, never money: nothing here prices or rolls on the client. No MP page exists for this native feature.
@available(macOS 14.0, *)
@MainActor final class K60CityGameLoopContractTests: XCTestCase {
    private final class ReplyQueue: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [Data]
        init(_ replies: [Data]) { self.replies = replies }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard !replies.isEmpty else { throw URLError(.networkConnectionLost) }
            return (replies.removeFirst(), 200)
        }
    }

    private let readBase = URL(string: "https://city.example.test/native")!
    private let gameBase = URL(string: "https://city.example.test/prod-api/")!
    private let rulesHex = String(repeating: "a", count: 64)

    private func okData(_ value: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": value])
    }

    private func query(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: Player read (current → participation → points)

    private func readApproval() throws -> CityPlayerReadApproval {
        let context = RuntimeDependencyContext(market: .china, baseURL: readBase, role: "player",
            session: try .init(accountID: 7, epoch: 1, namespace: "k60-city-read", token: "k60-city-token"))
        return try .init(context: context, regionID: "city-hz", expiresAt: Date().addingTimeInterval(600))
    }

    private var boardJSON: [String: Any] {
        ["gameId": "game-1", "boardId": "board-3", "regionId": "city-hz", "seasonId": "season-48", "rulesReleaseId": "release-3",
         "rulesHash": rulesHex, "lifecycle": "OPEN", "title": "西湖城市局", "revision": 3]
    }

    private func readReply(_ extra: [String: Any]) throws -> Data {
        var value: [String: Any] = ["contract": "CITY_PLAYER_READ_V1", "scope": "CITY", "status": "AVAILABLE", "board": boardJSON]
        value.merge(extra) { _, new in new }
        return try okData(value)
    }

    private func loadedReader() async throws -> (ReplyQueue, CityReadSnapshot?) {
        let wire = ReplyQueue([
            try readReply(["participationStatus": "JOINED", "pointsStatus": "AVAILABLE"]),
            try readReply(["participationStatus": "JOINED", "participation": ["participationId": "participation-9", "membershipVersion": 4]]),
            try readReply(["complete": true, "points": [["pointId": "pt-11", "title": "断桥咖啡", "latitude": 30.2591, "longitude": 120.1489, "mine": true],
                                                        ["pointId": "pt-12", "title": "湖滨书店", "latitude": 30.2602, "longitude": 120.1611, "mine": false]]])
        ])
        let reader = CityPlayerReader(approval: try readApproval(), transport: wire, isCurrent: { true })
        await reader.load()
        guard case .available(let snapshot) = reader.state else { return (wire, nil) }
        return (wire, snapshot)
    }

    func testCurrentIsGetWithRegionOnlyAndDecodesTheBoard() async throws {
        let (wire, snapshot) = try await loadedReader()
        XCTAssertEqual(wire.requests.count, 3)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/current")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-city-token")
        XCTAssertEqual(query(request), ["regionId": "city-hz"])
        let value = try XCTUnwrap(snapshot)
        XCTAssertEqual(value.board.gameId, "game-1")
        XCTAssertEqual(value.board.boardId, "board-3")
        XCTAssertEqual(value.board.seasonId, "season-48")
        XCTAssertEqual(value.board.rulesReleaseId, "release-3")
        XCTAssertEqual(value.board.lifecycle, "OPEN")
        XCTAssertEqual(value.board.title, "西湖城市局")
        XCTAssertEqual(value.board.revision, 3)
    }

    func testParticipationIsGetWithBoardTupleAndDecodesMembership() async throws {
        let (wire, snapshot) = try await loadedReader()
        XCTAssertEqual(wire.requests.count, 3)
        let request = wire.requests[1]
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/participation")
        XCTAssertEqual(query(request), ["regionId": "city-hz", "boardId": "board-3", "seasonId": "season-48", "rulesReleaseId": "release-3", "revision": "3"])
        let value = try XCTUnwrap(snapshot)
        XCTAssertEqual(value.membership, .joined)
        XCTAssertEqual(value.participation?.participationId, "participation-9")
        XCTAssertEqual(value.participation?.membershipVersion, 4)
    }

    func testPointsIsGetWithBoardTupleAndDecodesCompletePointList() async throws {
        let (wire, snapshot) = try await loadedReader()
        XCTAssertEqual(wire.requests.count, 3)
        let request = wire.requests[2]
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/points")
        XCTAssertEqual(Set(query(request).keys), ["regionId", "boardId", "seasonId", "rulesReleaseId", "revision"])
        let points = try XCTUnwrap(snapshot?.points)
        XCTAssertEqual(points.map(\.pointId), ["pt-11", "pt-12"])
        XCTAssertEqual(points.first?.title, "断桥咖啡")
        XCTAssertEqual(points.first?.latitude, 30.2591)
        XCTAssertEqual(points.first?.longitude, 120.1489)
        XCTAssertEqual(points.map(\.mine), [true, false])
    }

    // MARK: Game loop + dice (CityGameHTTPService)

    private func game(_ t: ReplyQueue) throws -> CityGameHTTPService {
        let lease = try XCTUnwrap(CityGameProductionLease(host: "city.example.test", regionID: "r1"))
        return try CityGameHTTPService(configuration: APIConfiguration(baseURL: gameBase), token: "k60-game-token", lease: lease,
                                       transport: t, isCurrent: { true })
    }

    private func read() -> CityReadSnapshot {
        CityReadSnapshot(board: CityReadBoard(gameId: "g1", boardId: "b1", regionId: "r1", seasonId: "s1", rulesReleaseId: "rr1",
                                              rulesHash: String(repeating: "f", count: 64), lifecycle: "OPEN", title: "Synthetic board", revision: 4),
                         membership: .joined, participation: CityParticipation(participationId: "p1", membershipVersion: 2),
                         points: [CityReadPoint(pointId: "pt-a", title: "A", latitude: 1, longitude: 2, mine: false)])
    }

    func testGameSnapshotIsGetWithBoardIDAndDecodesRulesPropertiesPointsAndTeam() async throws {
        let snapshotJSON: [String: Any] = [
            "contract": "CITY_GAME_SNAPSHOT_V1", "scope": "CITY", "boardId": "b1", "seasonId": "s1", "boardVersion": 4, "sequence": 9,
            "lifecycle": "OPEN", "roundSeq": 1,
            "rules": ["rulesReleaseId": "rr1", "ruleVersion": "synthetic-1", "validFromMillis": 1, "validUntilMillis": NSNull(),
                      "actionsRemaining": 3, "actionsPerRound": 3, "holdingLimit": 2],
            "properties": [["propertyId": "prop-a", "pointId": "pt-a", "role": "OPERABLE", "status": "AVAILABLE", "stateVersion": 7,
                            "heldByMyTeam": false, "protectedUntilMillis": NSNull(), "services": [], "challenge": NSNull(), "taskAttemptKept": true]],
            "memberPoints": 100, "neutralTasksAvailable": false,
            "team": ["trackPosition": 2, "landedPropertyId": "prop-a", "score": 0]]
        let t = ReplyQueue([try okData(snapshotJSON)])
        let value = try await game(t).snapshot(for: read())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/game/snapshot")
        XCTAssertEqual(query(request), ["boardId": "b1"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-game-token")
        XCTAssertEqual(value.boardVersion, 4)
        XCTAssertEqual(value.sequence, 9)
        XCTAssertEqual(value.roundSeq, 1)
        XCTAssertEqual(value.rules.ruleVersion, "synthetic-1")
        XCTAssertEqual(value.rules.actionsRemaining, 3)
        XCTAssertEqual(value.rules.holdingLimit, 2)
        XCTAssertEqual(value.properties.map(\.propertyId), ["prop-a"])
        XCTAssertEqual(value.properties.first?.status, .available)
        XCTAssertEqual(value.properties.first?.taskAttemptKept, true)
        XCTAssertEqual(value.memberPoints, 100)
        XCTAssertFalse(value.neutralTasksAvailable)
        XCTAssertEqual(value.team, CityTeamProgress(trackPosition: 2, landedPropertyId: "prop-a", score: 0))
        try value.validate(against: read())
    }

    func testGameDeltasIsGetWithBoardSeasonAfterAndDecodesEvents() async throws {
        let t = ReplyQueue([try okData([["eventId": "evt-10", "boardId": "b1", "seasonId": "s1", "aggregate": "board", "type": "TEAM_MOVED",
                                    "sequence": 10, "boardVersion": 5]])])
        let cursor = try CityStreamCursor(boardId: "b1", seasonId: "s1", rulesReleaseId: "rr1", boardVersion: 4, sequence: 9)
        let page = try await game(t).deltas(after: cursor)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/game/deltas")
        XCTAssertEqual(query(request), ["boardId": "b1", "seasonId": "s1", "after": "9"])
        XCTAssertEqual(page.count, 1)
        XCTAssertEqual(page.first?.eventId, "evt-10")
        XCTAssertEqual(page.first?.aggregate, "board")
        XCTAssertEqual(page.first?.type, "TEAM_MOVED")
        XCTAssertEqual(page.first?.sequence, 10)
        XCTAssertEqual(page.first?.boardVersion, 5)
    }

    func testGameQuoteIsPostJSONWithActionBoardTargetOnlyAndDecodesPayerAndCost() async throws {
        let t = ReplyQueue([try okData(["quoteId": "8c1d1f1e-0000-4000-8000-000000000001", "quoteVersion": 4, "boardId": "b1",
                                   "action": "ACQUIRE_PROPERTY", "targetId": "prop-a", "payerMemberId": "12", "ruleVersion": "synthetic-1",
                                   "memberPointsCost": 30, "actionCost": 1, "beneficiaryMemberIds": ["12"], "expiresAtMillis": 9_999_999_999_999])])
        let quote = try await game(t).quote(.acquireProperty, targetId: "prop-a", read: read())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/game/quote")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["action", "boardId", "targetId"])
        XCTAssertEqual(body["action"] as? String, "ACQUIRE_PROPERTY")
        XCTAssertEqual(quote.quoteVersion, 4)
        XCTAssertEqual(quote.payerMemberId, "12")
        XCTAssertEqual(quote.ruleVersion, "synthetic-1")
        XCTAssertEqual(quote.memberPointsCost, 30)
        XCTAssertEqual(quote.actionCost, 1)
        XCTAssertEqual(quote.beneficiaryMemberIds, ["12"])
        XCTAssertEqual(quote.expiresAtMillis, 9_999_999_999_999)
        XCTAssertNoThrow(try quote.validate())
    }

    func testGameActionIsPostJSONWithCanonicalIntentBodyAndDecodesServerFace() async throws {
        let r = read()
        let roll = try CityActionIntent(kind: .roll, board: r.board, lifecycle: .open, participation: r.participation, targetId: "b1",
                                        roundSeq: 1, expectedVersion: 4, consent: nil)
        let t = ReplyQueue([try okData(["requestId": roll.requestId, "boardId": "b1", "action": "ROLL_ROUND", "decision": "APPLIED", "currentVersion": 5,
                                   "reasonCode": NSNull(), "taskAttemptKept": false, "pointsCharged": 0, "diceFace": 4])])
        let receipt = try await game(t).submit(roll)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/game/action")
        XCTAssertEqual(request.httpBody, try roll.body())
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["action", "boardId", "participationId", "targetId", "roundSeq", "expectedVersion", "requestId"])
        XCTAssertEqual(body["participationId"] as? String, "p1")
        XCTAssertEqual(receipt.decision, .applied)
        XCTAssertEqual(receipt.currentVersion, 5)
        XCTAssertNil(receipt.reasonCode)
        XCTAssertEqual(receipt.taskAttemptKept, false)
        XCTAssertEqual(receipt.pointsCharged, 0)
        XCTAssertEqual(receipt.diceFace, 4)
        try receipt.validate(for: roll)
    }

    /// Slice 22: `GET api/city-game/game/action/{requestId}` reads the original action outcome; it never re-sends the intent.
    func testGameActionReceiptIsBareGetOnRequestIDPathAndDecodesTheOriginalOutcome() async throws {
        let r = read()
        let roll = try CityActionIntent(kind: .roll, board: r.board, lifecycle: .open, participation: r.participation, targetId: "b1",
                                        roundSeq: 1, expectedVersion: 4, consent: nil)
        let t = ReplyQueue([try okData(["requestId": roll.requestId, "boardId": "b1", "action": "ROLL_ROUND", "decision": "APPLIED", "currentVersion": 5,
                                   "reasonCode": NSNull(), "taskAttemptKept": false, "pointsCharged": 0, "diceFace": 6])])
        let found = try await game(t).receipt(for: roll)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/game/action/" + roll.requestId)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-game-token")
        let receipt = try XCTUnwrap(found)
        XCTAssertEqual(receipt.decision, .applied)
        XCTAssertEqual(receipt.currentVersion, 5)
        XCTAssertEqual(receipt.diceFace, 6)
        XCTAssertEqual(receipt.pointsCharged, 0)
        try receipt.validate(for: roll)
    }

    func testDiceRollIsPostJSONWithRequestBoardRegionVersionAndDecodesMove() async throws {
        let t = ReplyQueue([try okData(["requestId": "roll-req-1", "boardId": "b1", "action": "ROLL_ROUND", "decision": "APPLIED", "currentVersion": 5,
                                   "taskAttemptKept": false, "pointsCharged": 0, "diceFace": 4, "idempotentReplay": false, "teamId": "team-3",
                                   "roundSeq": 2, "faceIndex": 3, "faceValue": 4, "previousPosition": 2, "newPosition": 6, "landedPropertyId": "prop-a"])])
        let value = try await game(t).rollUnifiedDice(requestId: "roll-req-1", boardId: "b1", expectedVersion: 4)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/dice/roll")
        XCTAssertNil(request.url?.query)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "boardId", "regionId", "expectedVersion"])
        XCTAssertEqual(body["regionId"] as? String, "r1")
        XCTAssertEqual(body["expectedVersion"] as? Int, 4)
        XCTAssertEqual(value.requestId, "roll-req-1")
        XCTAssertEqual(value.decision, "APPLIED")
        XCTAssertEqual(value.currentVersion, 5)
        XCTAssertEqual(value.diceFace, 4)
        XCTAssertEqual(value.teamId, "team-3")
        XCTAssertEqual(value.roundSeq, 2)
        XCTAssertEqual(value.faceIndex, 3)
        XCTAssertEqual(value.faceValue, 4)
        XCTAssertEqual(value.previousPosition, 2)
        XCTAssertEqual(value.newPosition, 6)
        XCTAssertEqual(value.landedPropertyId, "prop-a")
        XCTAssertEqual(value.idempotentReplay, false)
    }

    func testDiceAuditIsGetWithBoardRegionLimitAndDecodesRolls() async throws {
        let t = ReplyQueue([try okData(["boardId": "b1", "regionId": "r1", "teamId": "team-3", "diceId": "d6-standard",
                                   "rolls": [["rollId": "roll-77", "requestId": "roll-req-1", "teamId": "team-3", "actorMemberId": 12, "roundSeq": 2,
                                              "diceId": "d6-standard", "faceIndex": 3, "faceValue": 4, "sourcePath": "UNIFIED", "randomTicket": 41,
                                              "totalWeight": 60, "previousPosition": 2, "newPosition": 6, "landedPropertyId": "prop-a",
                                              "beforeUnits": 3, "afterUnits": 2, "boardVersion": 5, "rolledAtMillis": 1_795_928_400_000]]])])
        let value = try await game(t).diceAudit(boardId: "b1", limit: 20)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/dice/audit")
        XCTAssertEqual(query(request), ["boardId": "b1", "regionId": "r1", "limit": "20"])
        XCTAssertEqual(value.boardId, "b1")
        XCTAssertEqual(value.teamId, "team-3")
        XCTAssertEqual(value.diceId, "d6-standard")
        XCTAssertEqual(value.rolls.map(\.id), ["roll-77"])
        let roll = try XCTUnwrap(value.rolls.first)
        XCTAssertEqual(roll.actorMemberId, 12)
        XCTAssertEqual(roll.faceValue, 4)
        XCTAssertEqual(roll.sourcePath, "UNIFIED")
        XCTAssertEqual(roll.randomTicket, 41)
        XCTAssertEqual(roll.totalWeight, 60)
        XCTAssertEqual(roll.newPosition, 6)
        XCTAssertEqual(roll.beforeUnits, 3)
        XCTAssertEqual(roll.afterUnits, 2)
        XCTAssertEqual(roll.boardVersion, 5)
        XCTAssertEqual(roll.rolledAtMillis, 1_795_928_400_000)
    }
}

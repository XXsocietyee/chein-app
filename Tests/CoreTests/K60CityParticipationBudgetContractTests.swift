import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for CITY player rules, team participation and the action budget
/// (`api/city-game/player-rules`, `api/city-game/team-participation/{state,invite,command}`,
/// `api/city-game/action-budget/{state,command}`; receipt `docs/release/receipts/k60-contracts-r3.md`, slice 9).
/// Drives the real `CityPlayerRulesClient`, `CityActionBudgetReader`, `CityActionBudgetRecovery`,
/// `CityParticipationStateReader`, `CityParticipationInvitationReader` and `CityParticipationCommandRecovery`
/// through a recording transport. Points and action units are game points, never money: these pins cover
/// request shape and decoded fields only; nothing here prices, rolls or grants on the client.
@available(macOS 14.0, *)
@MainActor final class K60CityParticipationBudgetContractTests: XCTestCase {
    @MainActor private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var answer: (URLRequest) throws -> (Data, Int)
        init(_ answer: @escaping (URLRequest) throws -> (Data, Int)) { self.answer = answer }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return try answer(request)
        }
    }

    private let cityBase = URL(string: "https://city.example.test/native/")!
    private let rulesHex = String(repeating: "a", count: 64)
    private static let teamID = "00000000-0000-0000-0000-000000000001"
    private static let sessionID = "00000000-0000-0000-0000-000000000002"
    private static let inviteCode = "00000000-0000-0000-0000-000000000004"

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

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    // MARK: Player rules (CityPlayerRulesClient)

    private var rulesBoard: CityReadBoard {
        .init(gameId: "game-1", boardId: "board-1", regionId: "city-1", seasonId: "season-1", rulesReleaseId: "release-1",
              rulesHash: rulesHex, lifecycle: "FROZEN", title: "Synthetic CITY", revision: 1)
    }

    private func rulesApproval() throws -> CityPlayerRulesApproval {
        try .init(context: .init(market: .china, baseURL: cityBase, role: "player",
                                 session: .init(accountID: 7, epoch: 1, namespace: "k60-city-rules", token: "k60-rules-token")),
                  regionID: "city-1", expiresAt: Date().addingTimeInterval(600))
    }

    private func rulesPayload(text: String) -> [String: Any] {
        func section(_ id: String, _ fields: [(String, String)]) -> [String: Any] { ["id": id, "status": "PUBLISHED", "rows": fields.map { ["key": $0.0, "value": $0.1] }] }
        let sections: [[String: Any]] = [
            section("rules", [("rulesId", "rules-1"), ("text", text)]), section("protection", [("challengeId", "protect-1"), ("text", "Stay on the path")]),
            section("safety", [("statement", "Use safe places")]), section("dice", [("diceId", "dice-1"), ("faces", "[1,2]")]),
            section("pointCost", [("unit", "POINT"), ("amount", "0")]), section("serviceFee", [("amountMinor", "100"), ("currency", "CNY")]),
            ["id": "participation", "status": "NOT_CONFIGURED", "rows": []], ["id": "actionBudget", "status": "NOT_CONFIGURED", "rows": []],
            ["id": "acquisition", "status": "NOT_CONFIGURED", "rows": []], section("season", [("seasonId", "season-1")]),
            ["id": "effectiveInterval", "status": "NOT_PUBLISHED", "rows": []], ["id": "settlement", "status": "INTERNAL_BUDGET_ONLY", "rows": []],
            ["id": "taskDetails", "status": "CONTEXTUAL_READ_ONLY", "rows": []], ["id": "locationDetails", "status": "CONTEXTUAL_READ_ONLY", "rows": []]
        ]
        return ["contract": "CITY_PLAYER_RULES_V1", "scope": "CITY", "status": "AVAILABLE", "releaseId": 11,
                "board": ["gameId": "game-1", "regionId": "city-1", "boardId": "board-1", "seasonId": "season-1", "rulesReleaseId": "release-1",
                          "rulesHash": rulesHex, "revision": 1, "title": "Synthetic CITY", "lifecycle": "FROZEN"],
                "sections": sections, "eligibility": ["status": "NOT_CONFIGURED"], "grantsAction": false, "grantsParticipation": false]
    }

    private func rulesClient(_ grant: CityPlayerRulesApproval, _ wire: Recorder, read: CityReadSnapshot) -> CityPlayerRulesClient {
        let transport = CityPlayerRulesTransport(approval: grant, underlying: wire, current: { grant.context }, selected: { _ in grant })
        return CityPlayerRulesClient(approval: grant, transport: transport, read: read)
    }

    func testPlayerRulesIsGetWithBoardTupleAndMembershipAndDecodesPublishedSections() async throws {
        let grant = try rulesApproval()
        let reply = try JSONSerialization.data(withJSONObject: ["code": 200, "data": rulesPayload(text: "西湖城市局公开规则")])
        let wire = Recorder { _ in (reply, 200) }
        let read = CityReadSnapshot(board: rulesBoard, membership: .notJoined, participation: nil, points: nil)
        let snapshot = try await rulesClient(grant, wire, read: read).load()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/player-rules")
        XCTAssertNil(request.httpBody)
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-rules-token")
        XCTAssertEqual(query(request), ["gameId": "game-1", "regionId": "city-1", "boardId": "board-1", "seasonId": "season-1",
                                        "rulesReleaseId": "release-1", "rulesHash": rulesHex, "revision": "1", "membership": "NOT_JOINED"])
        XCTAssertEqual(snapshot.contract, "CITY_PLAYER_RULES_V1")
        XCTAssertEqual(snapshot.releaseId, 11)
        XCTAssertEqual(snapshot.board, rulesBoard)
        XCTAssertEqual(snapshot.sections.count, 14)
        XCTAssertEqual(snapshot.sections.first?.id, "rules")
        XCTAssertEqual(snapshot.sections.first?.rows.last?.value, "西湖城市局公开规则")
        XCTAssertEqual(snapshot.sections.first(where: { $0.id == "pointCost" })?.rows.first?.value, "POINT")
        XCTAssertEqual(snapshot.eligibility.status, "NOT_CONFIGURED")
        XCTAssertFalse(snapshot.grantsAction)
        XCTAssertFalse(snapshot.grantsParticipation)
    }

    func testPlayerRulesJoinedAddsParticipationIdentityAndDecodesEligibility() async throws {
        let grant = try rulesApproval()
        var value = rulesPayload(text: "Complete public rules")
        var sections = try XCTUnwrap(value["sections"] as? [[String: Any]])
        let policy = ["mode": "CITY_TEAM", "minMembers": "1", "maxMembers": "3", "joinPolicy": "INVITE_CODE",
                      "rosterPolicy": "CAPTAIN_LOCK_THEN_EACH_MEMBER_CONFIRM", "replacementPolicy": "FORBIDDEN_AFTER_LOCK",
                      "reentryPolicy": "RESUME_ORIGINAL_SESSION", "roundPolicy": "FIXED_PUBLISHED_ROUND", "roundId": "round-1"]
        sections[6] = ["id": "participation", "status": "PUBLISHED", "rows": policy.keys.sorted().map { ["key": $0, "value": policy[$0]!] }]
        value["sections"] = sections
        value["eligibility"] = ["status": "MEMBERSHIP_CONFIRMED", "teamId": "team-1", "teamVersion": 4, "sessionId": "session-1", "sessionVersion": 1,
                                "present": true, "confirmed": true, "memberCount": 1, "presentCount": 1, "confirmedCount": 1]
        let reply = try JSONSerialization.data(withJSONObject: ["code": 200, "data": value])
        let wire = Recorder { _ in (reply, 200) }
        let read = CityReadSnapshot(board: rulesBoard, membership: .joined,
                                    participation: .init(participationId: "session-1", membershipVersion: 4), points: nil)
        let snapshot = try await rulesClient(grant, wire, read: read).load()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/player-rules")
        let sent = query(request)
        XCTAssertEqual(Set(sent.keys), ["gameId", "regionId", "boardId", "seasonId", "rulesReleaseId", "rulesHash", "revision", "membership",
                                        "participationId", "membershipVersion"])
        XCTAssertEqual(sent["membership"], "JOINED")
        XCTAssertEqual(sent["participationId"], "session-1")
        XCTAssertEqual(sent["membershipVersion"], "4")
        XCTAssertEqual(snapshot.eligibility.status, "MEMBERSHIP_CONFIRMED")
        XCTAssertEqual(snapshot.eligibility.teamId, "team-1")
        XCTAssertEqual(snapshot.eligibility.teamVersion, 4)
        XCTAssertEqual(snapshot.eligibility.sessionId, "session-1")
        XCTAssertEqual(snapshot.eligibility.memberCount, 1)
        XCTAssertEqual(snapshot.eligibility.confirmed, true)
        XCTAssertEqual(snapshot.sections.first(where: { $0.id == "participation" })?.status, "PUBLISHED")
    }

    // MARK: Action budget (CityActionBudgetReader / CityActionBudgetRecovery)

    private static let budgetBinding: [String: Any] = [
        "releaseId": 1, "regionId": "region", "boardId": "board", "seasonId": "season", "rulesReleaseId": "rules",
        "contentHash": String(repeating: "a", count: 64), "revision": 1, "title": "Fake original board",
        "rules": ["mode": "CITY_TEAM", "minMembers": 1, "maxMembers": 3, "joinPolicy": "INVITE_CODE", "rosterPolicy": "CAPTAIN_LOCK_THEN_EACH_MEMBER_CONFIRM",
                  "replacementPolicy": "FORBIDDEN_AFTER_LOCK", "reentryPolicy": "RESUME_ORIGINAL_SESSION", "roundPolicy": "FIXED_PUBLISHED_ROUND", "roundId": "round"]]

    private static func budgetState() -> [String: Any] {
        ["contract": "CITY_ACTION_BUDGET_V1", "scope": "CITY", "status": "AVAILABLE", "writeApproved": true, "binding": budgetBinding,
         "teamId": teamID, "sessionId": sessionID, "teamVersion": 3, "version": 0, "usedUnits": 0, "remainingUnits": 2, "rollCount": 0,
         "movementStatus": "UNAVAILABLE", "arrivalProof": "NOT_PROVIDED", "ownershipEffect": "NONE", "pointsEffect": "NONE", "effectsStatus": "NOT_EXECUTED", "recentResults": [],
         "rules": ["scope": "TEAM_ROUND", "unit": "ACTION", "totalUnits": 2, "rollCost": 1, "refillPolicy": "NONE_WITHIN_ROUND",
                   "chargeTiming": "COMMITTED_DICE_RESULT", "actionKind": "DICE_ROLL", "resultPolicy": "RECORD_ONLY_NO_EFFECTS"],
         "dice": ["diceId": "dice", "faces": [1, 9], "weights": [1, 3]]]
    }

    private func budgetScope() throws -> CityActionBudgetScope {
        try .init(market: .china, baseURL: cityBase, namespace: "k60-budget", accountID: 7, epoch: 1, token: "k60-budget-token")
    }

    func testActionBudgetStateIsGetWithRegionOnlyAndDecodesUnitsRulesAndDice() async throws {
        let scope = try budgetScope(), grant = CityActionBudgetReadGrant(scope: scope, region: "region")
        let reply = try okData(Self.budgetState())
        let wire = Recorder { _ in (reply, 200) }
        let reader = CityActionBudgetReader(configuration: try .init(baseURL: cityBase), transport: wire, current: { scope }, grant: { grant })
        let state = try await reader.state(scope, region: "region")
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/action-budget/state")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-budget-token")
        XCTAssertEqual(query(request), ["regionId": "region"])
        XCTAssertEqual(state.contract, "CITY_ACTION_BUDGET_V1")
        XCTAssertEqual(state.status, "AVAILABLE")
        XCTAssertTrue(state.writeApproved)
        XCTAssertEqual(state.binding?.releaseId, 1)
        XCTAssertEqual(state.binding?.boardId, "board")
        XCTAssertEqual(state.teamId, Self.teamID)
        XCTAssertEqual(state.sessionId, Self.sessionID)
        XCTAssertEqual(state.teamVersion, 3)
        XCTAssertEqual(state.version, 0)
        XCTAssertEqual(state.usedUnits, 0)
        XCTAssertEqual(state.remainingUnits, 2)
        XCTAssertEqual(state.rollCount, 0)
        XCTAssertEqual(state.rules?.unit, "ACTION")
        XCTAssertEqual(state.rules?.totalUnits, 2)
        XCTAssertEqual(state.rules?.rollCost, 1)
        XCTAssertEqual(state.dice?.diceId, "dice")
        XCTAssertEqual(state.dice?.faces, [1, 9])
        XCTAssertEqual(state.dice?.weights, [1, 3])
        XCTAssertEqual(state.pointsEffect, "NONE")
        XCTAssertEqual(state.recentResults.count, 0)
    }

    func testActionBudgetCommandIsPostJSONWithRollIntentOnlyAndDecodesServerResult() async throws {
        let scope = try budgetScope(), read = CityActionBudgetReadGrant(scope: scope, region: "region")
        var command: CityActionBudgetCommandGrant?
        let stateReply = try okData(Self.budgetState()), binding = Self.budgetBinding
        let team = Self.teamID, session = Self.sessionID
        let wire = Recorder { request in
            guard request.httpMethod == "POST" else { return (stateReply, 200) }
            let sent = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
            let id = sent?["requestId"] as? String ?? ""
            let result: [String: Any] = ["resultId": "00000000-0000-0000-0000-000000000003", "requestId": id, "rollNumber": 1, "budgetVersion": 1,
                "costUnits": 1, "beforeUnits": 2, "afterUnits": 1, "diceId": "dice", "faceIndex": 0, "faceValue": 1,
                "createdAt": "2026-11-05T12:00:00.123Z", "effectsStatus": "NOT_EXECUTED", "verifier": "SERVER_WEIGHTED_SECURE_RANDOM_V1"]
            let data: [String: Any] = ["requestId": id, "requestStatus": "COMPLETE", "contract": "CITY_ACTION_BUDGET_V1", "scope": "CITY",
                                       "binding": binding, "teamId": team, "sessionId": session, "result": result]
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": data]), 200)
        }
        let model = CityActionBudgetRecovery(configuration: try .init(baseURL: cityBase), region: "region", transport: wire,
                                             journal: try .init(directory: temporaryDirectory()), currentScope: { scope },
                                             readGrant: { read }, commandGrant: { command })
        await model.open()
        model.prepare()
        let prepared = try XCTUnwrap(model.prepared)
        command = try CityActionBudgetCommandGrant(scope: scope, prepared: prepared)
        await model.submit()
        XCTAssertEqual(wire.requests.map { $0.httpMethod ?? "" }, ["GET", "POST"])
        let request = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/action-budget/command")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-budget-token")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["kind", "requestId", "regionId", "teamId", "contentHash", "expectedTeamVersion", "releaseId", "expectedVersion"])
        XCTAssertEqual(body["kind"] as? String, "ROLL")
        XCTAssertEqual(body["requestId"] as? String, prepared.command.requestId)
        XCTAssertEqual(body["regionId"] as? String, "region")
        XCTAssertEqual(body["teamId"] as? String, Self.teamID)
        XCTAssertEqual(body["contentHash"] as? String, rulesHex)
        XCTAssertEqual(body["expectedTeamVersion"] as? Int, 3)
        XCTAssertEqual(body["releaseId"] as? Int, 1)
        XCTAssertEqual(body["expectedVersion"] as? Int, 0)
        XCTAssertEqual(model.display, .complete(200))
        let result = try XCTUnwrap(model.result)
        XCTAssertEqual(result.requestId, prepared.command.requestId)
        XCTAssertEqual(result.rollNumber, 1)
        XCTAssertEqual(result.budgetVersion, 1)
        XCTAssertEqual(result.costUnits, 1)
        XCTAssertEqual(result.beforeUnits, 2)
        XCTAssertEqual(result.afterUnits, 1)
        XCTAssertEqual(result.faceIndex, 0)
        XCTAssertEqual(result.faceValue, 1)
        XCTAssertEqual(result.effectsStatus, "NOT_EXECUTED")
        XCTAssertEqual(result.verifier, "SERVER_WEIGHTED_SECURE_RANDOM_V1")
    }

    // MARK: Team participation (state / invite / command)

    private static let participationBinding: [String: Any] = [
        "releaseId": 12, "regionId": "region-1", "boardId": "board-original", "seasonId": "season-original", "rulesReleaseId": "rules-original",
        "contentHash": String(repeating: "a", count: 64), "revision": 2, "title": "Original frozen board",
        "rules": ["mode": "CITY_TEAM", "minMembers": 1, "maxMembers": 6, "joinPolicy": "INVITE_CODE",
                  "rosterPolicy": "CAPTAIN_LOCK_THEN_EACH_MEMBER_CONFIRM", "replacementPolicy": "FORBIDDEN_AFTER_LOCK",
                  "reentryPolicy": "RESUME_ORIGINAL_SESSION", "roundPolicy": "FIXED_PUBLISHED_ROUND", "roundId": "round-original"]]

    private func commandScope() throws -> CityParticipationCommandScope {
        try .init(market: .china, baseURL: cityBase, namespace: "k60-participation", accountID: 7, epoch: 1, token: "k60-participation-token")
    }

    func testParticipationStateIsGetWithRegionOnlyAndDecodesBindingTeamAndSession() async throws {
        let scope = try CityParticipationReadScope(market: .china, baseURL: cityBase, namespace: "k60-participation", accountID: 7, epoch: 1,
                                                   token: "k60-participation-token", regionID: "region-1")
        let grant = CityParticipationReadGrant(scope: scope)
        let team: [String: Any] = ["teamId": Self.teamID, "version": 3, "state": "LOCKED", "captain": false, "memberCount": 2, "presentCount": 2,
                                   "confirmedCount": 2, "present": true, "confirmed": true,
                                   "session": ["sessionId": Self.sessionID, "version": 4, "state": "READY"]]
        let state: [String: Any] = ["contract": "CITY_TEAM_PARTICIPATION_V1", "scope": "CITY", "status": "JOINED", "writeApproved": false,
                                    "pointsStatus": "UNAVAILABLE", "taskExecutionStatus": "UNAVAILABLE", "actionBudgetStatus": "UNAVAILABLE",
                                    "binding": Self.participationBinding, "team": team]
        let reply = try okData(state)
        let wire = Recorder { _ in (reply, 200) }
        let reader = CityParticipationStateReader(configuration: try .init(baseURL: cityBase), transport: wire, currentScope: { scope }, grant: { grant })
        let value = try await reader.read(scope)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/team-participation/state")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-participation-token")
        XCTAssertEqual(query(request), ["regionId": "region-1"])
        XCTAssertEqual(value.contract, "CITY_TEAM_PARTICIPATION_V1")
        XCTAssertEqual(value.status, "JOINED")
        XCTAssertFalse(value.writeApproved)
        XCTAssertEqual(value.pointsStatus, "UNAVAILABLE")
        XCTAssertEqual(value.binding.releaseId, 12)
        XCTAssertEqual(value.binding.boardId, "board-original")
        XCTAssertEqual(value.binding.title, "Original frozen board")
        XCTAssertEqual(value.binding.rules.maxMembers, 6)
        XCTAssertEqual(value.binding.rules.roundId, "round-original")
        XCTAssertEqual(value.team?.teamId, Self.teamID)
        XCTAssertEqual(value.team?.version, 3)
        XCTAssertEqual(value.team?.state, "LOCKED")
        XCTAssertEqual(value.team?.memberCount, 2)
        XCTAssertEqual(value.team?.confirmedCount, 2)
        XCTAssertEqual(value.team?.session?.sessionId, Self.sessionID)
        XCTAssertEqual(value.team?.session?.state, "READY")
    }

    func testParticipationInviteIsGetWithRegionAndCodeAndDecodesPublicBindingOnly() async throws {
        let scope = try commandScope()
        let grant = CityParticipationInvitationGrant(scope: scope, regionID: "region-1", code: Self.inviteCode)
        let reply = try okData(["binding": Self.participationBinding, "teamId": Self.teamID, "version": 3, "memberCount": 2] as [String: Any])
        let wire = Recorder { _ in (reply, 200) }
        let reader = CityParticipationInvitationReader(configuration: try .init(baseURL: cityBase), transport: wire,
                                                       currentScope: { scope }, grant: { grant })
        let invitation = try await reader.read(scope: scope, regionID: "region-1", code: Self.inviteCode)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/team-participation/invite")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-participation-token")
        XCTAssertEqual(query(request), ["regionId": "region-1", "code": Self.inviteCode])
        XCTAssertEqual(invitation.teamId, Self.teamID)
        XCTAssertEqual(invitation.version, 3)
        XCTAssertEqual(invitation.memberCount, 2)
        XCTAssertEqual(invitation.binding.regionId, "region-1")
        XCTAssertEqual(invitation.binding.seasonId, "season-original")
        XCTAssertEqual(invitation.binding.rules.joinPolicy, "INVITE_CODE")
    }

    private func submitParticipation(_ command: CityParticipationCommand, kind: String) async throws -> (Recorder, CityParticipationCommandRecovery) {
        let scope = try commandScope(), grant = try CityParticipationCommandGrant(scope: scope, command: command)
        let reply = try JSONSerialization.data(withJSONObject: ["code": 200, "data": ["requestId": command.requestId, "requestStatus": "COMPLETE", "kind": kind]])
        let wire = Recorder { _ in (reply, 200) }
        let model = CityParticipationCommandRecovery(configuration: try .init(baseURL: cityBase), transport: wire,
                                                     journal: try .init(directory: temporaryDirectory()), currentScope: { scope }, grant: { grant })
        model.open()
        await model.submit(command)
        return (wire, model)
    }

    func testParticipationJoinCommandIsPostJSONWithInviteIntentAndDecodesCompleteReceipt() async throws {
        let command = try CityParticipationCommand(kind: .join, requestID: "k60-join-1", regionID: "region-1", releaseID: 12, contentHash: rulesHex,
                                                   expectedVersion: 3, teamID: Self.teamID, inviteCode: Self.inviteCode)
        let (wire, model) = try await submitParticipation(command, kind: "JOIN")
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/team-participation/command")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-participation-token")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["kind", "requestId", "regionId", "releaseId", "contentHash", "expectedVersion", "teamId", "inviteCode"])
        XCTAssertEqual(body["kind"] as? String, "JOIN")
        XCTAssertEqual(body["requestId"] as? String, "k60-join-1")
        XCTAssertEqual(body["regionId"] as? String, "region-1")
        XCTAssertEqual(body["releaseId"] as? Int, 12)
        XCTAssertEqual(body["contentHash"] as? String, rulesHex)
        XCTAssertEqual(body["expectedVersion"] as? Int, 3)
        XCTAssertEqual(body["teamId"] as? String, Self.teamID)
        XCTAssertEqual(body["inviteCode"] as? String, Self.inviteCode)
        XCTAssertEqual(model.display, .complete(200))
    }

    func testParticipationCreateCommandOmitsTeamAndInviteKeys() async throws {
        let command = try CityParticipationCommand(kind: .create, requestID: "k60-create-1", regionID: "region-1", releaseID: 12,
                                                   contentHash: rulesHex, expectedVersion: 0)
        let (wire, model) = try await submitParticipation(command, kind: "CREATE")
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/team-participation/command")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["kind", "requestId", "regionId", "releaseId", "contentHash", "expectedVersion"])
        XCTAssertEqual(body["kind"] as? String, "CREATE")
        XCTAssertEqual(body["expectedVersion"] as? Int, 0)
        XCTAssertEqual(model.display, .complete(200))
    }
}

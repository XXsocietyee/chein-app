import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60 API contract pins for CITY neutral tasks, onsite tasks and arrival evidence
/// (`api/city-game/neutral-tasks/*`, `api/city-game/onsite-tasks/*`, `api/city-game/arrival-evidence/*`;
/// receipt `docs/release/receipts/k60-contracts-r3.md`, slice 9). Drives the real `CityNeutralTaskService`,
/// `CityOnsiteTaskService` and `CityArrivalEvidenceService` through their real route-checking transports over a
/// recording wire. These are game writes: only the request shape is pinned, no switches or approvals are changed.
/// The merchant arrival read (`arrival-evidence/merchant`) is deferred-merchant and not pinned here.
@available(macOS 14.0, *)
@MainActor final class K60CityTaskEvidenceContractTests: XCTestCase {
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

    private let base = URL(string: "https://city.example.test/native")!
    private let contentHex = String(repeating: "a", count: 64)
    private let policyHex = String(repeating: "b", count: 64)
    private let taskHex = String(repeating: "c", count: 64)
    private let teamID = "11111111-1111-4111-8111-111111111111"
    private let sessionID = "22222222-2222-4222-8222-222222222222"
    private let evidenceID = "33333333-3333-4333-8333-333333333333"
    private let instanceID = "44444444-4444-4444-8444-444444444444"
    private let resultID = "55555555-5555-4555-8555-555555555555"
    private let challengeID = "66666666-6666-4666-8666-666666666666"
    private let requestUUID = UUID(uuidString: "7A1C2B3D-4E5F-4061-8273-8495A6B7C8D9")!
    private let acceptUUID = UUID(uuidString: "8B2D3C4E-5F60-4172-9384-95A6B7C8D9EA")!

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

    private var board: CityReadBoard {
        CityReadBoard(gameId: "game-1", boardId: "board-3", regionId: "city-hz", seasonId: "season-48", rulesReleaseId: "release-3",
                      rulesHash: String(repeating: "f", count: 64), lifecycle: "OPEN", title: "西湖城市局", revision: 3)
    }

    private func context() throws -> RuntimeDependencyContext {
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-city-task", token: "k60-task-token")
        return RuntimeDependencyContext(market: .china, baseURL: base, role: "player", session: session)
    }

    private var rulesJSON: [String: Any] {
        ["mode": "CITY_TEAM", "joinPolicy": "INVITE_CODE", "rosterPolicy": "CAPTAIN_LOCK_THEN_EACH_MEMBER_CONFIRM",
         "replacementPolicy": "FORBIDDEN_AFTER_LOCK", "reentryPolicy": "RESUME_ORIGINAL_SESSION", "roundPolicy": "FIXED_PUBLISHED_ROUND",
         "roundId": "round-a", "minMembers": 2, "maxMembers": 4]
    }

    private var bindingJSON: [String: Any] {
        ["releaseId": 12, "revision": 2, "regionId": "city-hz", "boardId": "board-3", "seasonId": "season-48", "rulesReleaseId": "release-3",
         "contentHash": contentHex, "title": "西湖城市局", "rules": rulesJSON]
    }

    private var optionsJSON: [[String: String]] {
        [["id": "opt-a", "label": "断桥"], ["id": "opt-b", "label": "白堤"]]
    }

    // MARK: Neutral tasks (CityNeutralTaskService)

    private func neutralService(_ wire: ReplyQueue) throws -> CityNeutralTaskService {
        let grant = try CityNeutralTaskApproval(context: try context(), regionID: "city-hz", allowsWrite: true, expiresAt: Date().addingTimeInterval(600))
        let port = CityNeutralTaskTransport(approval: grant, underlying: wire, current: { grant.context }, selected: { _ in grant })
        return CityNeutralTaskService(approval: grant, transport: port, board: board)
    }

    private var neutralDefinitionJSON: [String: Any] {
        ["taskId": "qa-hz-1", "title": "西湖问答", "type": "QA_PICK", "access": "REMOTE_NEUTRAL", "arrivalRequirement": "NONE",
         "scope": "TEAM_ROUND", "question": "断桥残雪在哪个湖？", "options": optionsJSON, "maxAttempts": 2,
         "pointCost": 0, "pointReward": 0, "actionCost": 0]
    }

    private func neutralStateData() throws -> Data {
        let task: [String: Any] = ["definition": neutralDefinitionJSON, "status": "NOT_ACCEPTED", "version": 0, "attempts": 0]
        let value: [String: Any] = ["contract": "CITY_NEUTRAL_TASK_V1", "scope": "CITY", "status": "AVAILABLE", "writeApproved": true,
                                    "binding": bindingJSON, "teamId": teamID, "teamVersion": 4, "sessionId": sessionID, "tasks": [task],
                                    "arrivalProof": "NOT_PROVIDED", "ownershipEffect": "NONE", "pointsEffect": "NONE"]
        return try okData(value)
    }

    func testNeutralStateIsGetWithRegionOnlyAndDecodesBindingAndTasks() async throws {
        let wire = ReplyQueue([try neutralStateData()])
        let value = try await neutralService(wire).state()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/neutral-tasks/state")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-task-token")
        XCTAssertEqual(query(request), ["regionId": "city-hz"])
        XCTAssertEqual(value.status, "AVAILABLE")
        XCTAssertTrue(value.writeApproved)
        XCTAssertEqual(value.binding?.releaseId, 12)
        XCTAssertEqual(value.binding?.title, "西湖城市局")
        XCTAssertEqual(value.binding?.rules.roundId, "round-a")
        XCTAssertEqual(value.teamId, teamID)
        XCTAssertEqual(value.teamVersion, 4)
        XCTAssertEqual(value.sessionId, sessionID)
        XCTAssertEqual(value.arrivalProof, "NOT_PROVIDED")
        XCTAssertEqual(value.pointsEffect, "NONE")
        let task = try XCTUnwrap(value.tasks.first)
        XCTAssertEqual(task.id, "qa-hz-1")
        XCTAssertEqual(task.status, "NOT_ACCEPTED")
        XCTAssertEqual(task.definition.title, "西湖问答")
        XCTAssertEqual(task.definition.question, "断桥残雪在哪个湖？")
        XCTAssertEqual(task.definition.options.map(\.label), ["断桥", "白堤"])
        XCTAssertEqual(task.definition.maxAttempts, 2)
        XCTAssertEqual(task.definition.pointReward, 0)
    }

    func testNeutralCommandIsPostJSONWithAcceptKeySetOnly() async throws {
        let wire = ReplyQueue([try neutralStateData(), try okData(["requestId": requestUUID.uuidString, "requestStatus": "COMPLETE"])])
        let client = try neutralService(wire)
        let snapshot = try await client.state()
        let command = CityNeutralTaskCommand(id: requestUUID, kind: .accept, binding: try XCTUnwrap(snapshot.binding), teamId: try XCTUnwrap(snapshot.teamId),
                                             teamVersion: try XCTUnwrap(snapshot.teamVersion), task: try XCTUnwrap(snapshot.tasks.first), optionId: nil)
        try await client.submit(command)
        XCTAssertEqual(wire.requests.count, 2)
        let request = wire.requests[1]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/neutral-tasks/command")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "regionId", "kind", "releaseId", "contentHash", "teamId", "expectedTeamVersion", "taskId", "expectedVersion"])
        XCTAssertEqual(body["requestId"] as? String, requestUUID.uuidString)
        XCTAssertEqual(body["kind"] as? String, "ACCEPT")
        XCTAssertEqual(body["regionId"] as? String, "city-hz")
        XCTAssertEqual(body["teamId"] as? String, teamID)
        XCTAssertEqual(body["taskId"] as? String, "qa-hz-1")
        XCTAssertEqual(body["releaseId"] as? Int, 12)
        XCTAssertEqual(body["expectedTeamVersion"] as? Int, 4)
        XCTAssertEqual(body["expectedVersion"] as? Int, 0)
        XCTAssertEqual(command.contentHash, contentHex)
    }

    func testNeutralRequestReceiptIsGetByRequestIDAndDecodesOriginalTask() async throws {
        let task: [String: Any] = ["definition": neutralDefinitionJSON, "status": "ACTIVE", "version": 1, "attempts": 0,
                                   "instanceId": instanceID, "acceptedAt": "2026-11-20T08:00:00Z"]
        let data: [String: Any] = ["requestId": requestUUID.uuidString, "requestStatus": "COMPLETE", "contract": "CITY_NEUTRAL_TASK_V1", "scope": "CITY", "task": task]
        let wire = ReplyQueue([try okData(data)])
        let receipt = try await neutralService(wire).receipt(requestUUID)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/neutral-tasks/request/" + requestUUID.uuidString)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.requestId, requestUUID.uuidString)
        XCTAssertTrue(receipt.succeeded)
        XCTAssertNil(receipt.errorCode)
        XCTAssertEqual(receipt.task?.status, "ACTIVE")
        XCTAssertEqual(receipt.task?.version, 1)
        XCTAssertEqual(receipt.task?.attempts, 0)
        XCTAssertEqual(receipt.task?.instanceId, instanceID)
        XCTAssertEqual(receipt.task?.acceptedAt, "2026-11-20T08:00:00Z")
        XCTAssertNil(receipt.task?.result)
    }

    // MARK: Onsite tasks (CityOnsiteTaskService)

    private func onsiteService(_ wire: ReplyQueue) throws -> CityOnsiteTaskService {
        let grant = try CityOnsiteTaskApproval(context: try context(), regionID: "city-hz", allowsWrite: true, expiresAt: Date().addingTimeInterval(600))
        let port = CityOnsiteTaskTransport(approval: grant, underlying: wire, current: { grant.context }, selected: { _ in grant })
        return CityOnsiteTaskService(approval: grant, transport: port, board: board)
    }

    private var onsiteDefinitionJSON: [String: Any] {
        ["taskId": "qa-onsite-1", "pointId": "pt-11", "title": "断桥咖啡问答", "type": "QA_PICK", "access": "ONSITE_ZERO_EFFECT",
         "arrivalRequirement": "MERCHANT_ATTESTED", "scope": "MEMBER_POINT_TEAM_ROUND", "question": "店里招牌是哪一款？",
         "acceptanceReason": "店员现场确认到店", "evidencePolicy": "SAME_EVIDENCE_VALID_ON_ACCEPT_AND_EACH_SUBMIT",
         "evidenceUse": "SINGLE_TASK_INSTANCE", "reviewerPolicy": "CURRENT_STORE_PERMISSION_AND_REVIEWER_VERIFY",
         "effectsPolicy": "NO_AUTOMATIC_EFFECTS", "options": optionsJSON, "maxAttempts": 2, "pointCost": 0, "pointReward": 0, "actionCost": 0]
    }

    private var onsiteEvidenceJSON: [String: Any] {
        ["evidenceId": evidenceID, "pointId": "pt-11", "teamId": teamID, "sessionId": sessionID, "contentHash": contentHex,
         "policyHash": policyHex, "roundId": "round-a", "expiresAt": "2099-01-01T00:00:00Z", "assurance": "MERCHANT_ATTESTED",
         "memberId": 7, "merchantId": 41, "placeId": 61, "releaseId": 12]
    }

    private func onsiteResultJSON(requestId: String, resultId: String) -> [String: Any] {
        ["resultId": resultId, "instanceId": instanceID, "taskId": "qa-onsite-1", "requestId": requestId, "acceptRequestId": acceptUUID.uuidString,
         "outcome": "PASSED", "createdAt": "2026-11-20T08:05:00Z", "evidenceCheckedAt": "2026-11-20T08:05:00Z", "evidenceExpiresAt": "2099-01-01T00:00:00Z",
         "evidenceId": evidenceID, "evidencePolicyHash": policyHex, "pointId": "pt-11", "teamId": teamID, "sessionId": sessionID,
         "regionId": "city-hz", "boardId": "board-3", "seasonId": "season-48", "roundId": "round-a", "rulesReleaseId": "release-3",
         "contentHash": contentHex, "taskHash": taskHex, "verifier": "NATIVE_OBJECTIVE_QA_PICK_V1", "arrivalAssurance": "MERCHANT_ATTESTED",
         "effectsStatus": "NOT_EXECUTED", "memberId": 7, "merchantId": 41, "placeId": 61, "releaseId": 12, "attemptNumber": 1]
    }

    private func onsiteStateData() throws -> Data {
        let task: [String: Any] = ["definition": onsiteDefinitionJSON, "status": "NOT_ACCEPTED", "eligibility": "ELIGIBLE", "canAct": true,
                                   "evidence": onsiteEvidenceJSON, "version": 0, "attempts": 0]
        let value: [String: Any] = ["contract": "CITY_ONSITE_TASK_V1", "scope": "CITY", "status": "AVAILABLE", "writeApproved": true,
                                    "binding": bindingJSON, "teamId": teamID, "teamVersion": 4, "sessionId": sessionID, "memberId": 7, "tasks": [task],
                                    "arrivalProof": "MERCHANT_ATTESTED_ONLY", "ownershipEffect": "NONE", "pointsEffect": "NONE", "effectsStatus": "NOT_EXECUTED"]
        return try okData(value)
    }

    func testOnsiteStateIsGetWithRegionOnlyAndDecodesEvidenceBoundTask() async throws {
        let wire = ReplyQueue([try onsiteStateData()])
        let value = try await onsiteService(wire).state()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/onsite-tasks/state")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-task-token")
        XCTAssertEqual(query(request), ["regionId": "city-hz"])
        XCTAssertEqual(value.status, "AVAILABLE")
        XCTAssertTrue(value.writeApproved)
        XCTAssertEqual(value.memberId, 7)
        XCTAssertEqual(value.teamVersion, 4)
        XCTAssertEqual(value.arrivalProof, "MERCHANT_ATTESTED_ONLY")
        XCTAssertEqual(value.effectsStatus, "NOT_EXECUTED")
        XCTAssertEqual(value.binding?.releaseId, 12)
        let task = try XCTUnwrap(value.tasks.first)
        XCTAssertEqual(task.id, "qa-onsite-1")
        XCTAssertEqual(task.status, "NOT_ACCEPTED")
        XCTAssertEqual(task.eligibility, "ELIGIBLE")
        XCTAssertTrue(task.canAct)
        XCTAssertEqual(task.definition.pointId, "pt-11")
        XCTAssertEqual(task.definition.title, "断桥咖啡问答")
        XCTAssertEqual(task.definition.acceptanceReason, "店员现场确认到店")
        XCTAssertEqual(task.definition.options.map(\.id), ["opt-a", "opt-b"])
        XCTAssertEqual(task.evidence?.evidenceId, evidenceID)
        XCTAssertEqual(task.evidence?.merchantId, 41)
        XCTAssertEqual(task.evidence?.placeId, 61)
        XCTAssertEqual(task.evidence?.assurance, "MERCHANT_ATTESTED")
        XCTAssertEqual(task.evidence?.expiresAt, "2099-01-01T00:00:00Z")
    }

    func testOnsiteCommandIsPostJSONWithAcceptKeySetIncludingEvidenceID() async throws {
        let wire = ReplyQueue([try onsiteStateData(), try okData(["requestId": requestUUID.uuidString, "requestStatus": "COMPLETE"])])
        let client = try onsiteService(wire)
        let snapshot = try await client.state()
        let command = CityOnsiteTaskCommand(id: requestUUID, kind: .accept, binding: try XCTUnwrap(snapshot.binding), teamId: try XCTUnwrap(snapshot.teamId),
                                            teamVersion: try XCTUnwrap(snapshot.teamVersion), task: try XCTUnwrap(snapshot.tasks.first), optionId: nil)
        try await client.submit(command)
        XCTAssertEqual(wire.requests.count, 2)
        let request = wire.requests[1]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/onsite-tasks/command")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "regionId", "kind", "releaseId", "contentHash", "teamId", "expectedTeamVersion", "taskId", "evidenceId", "expectedVersion"])
        XCTAssertEqual(body["requestId"] as? String, requestUUID.uuidString)
        XCTAssertEqual(body["kind"] as? String, "ACCEPT")
        XCTAssertEqual(body["evidenceId"] as? String, evidenceID)
        XCTAssertEqual(body["taskId"] as? String, "qa-onsite-1")
        XCTAssertEqual(body["teamId"] as? String, teamID)
        XCTAssertEqual(body["releaseId"] as? Int, 12)
        XCTAssertEqual(body["expectedTeamVersion"] as? Int, 4)
        XCTAssertEqual(body["expectedVersion"] as? Int, 0)
        XCTAssertEqual(command.evidenceId, evidenceID)
    }

    func testOnsiteRequestReceiptIsGetByRequestIDAndDecodesOriginalResult() async throws {
        let data: [String: Any] = ["requestId": requestUUID.uuidString, "requestStatus": "COMPLETE",
                                   "result": onsiteResultJSON(requestId: requestUUID.uuidString, resultId: resultID)]
        let wire = ReplyQueue([try okData(data)])
        let receipt = try await onsiteService(wire).receipt(requestUUID)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/onsite-tasks/request/" + requestUUID.uuidString)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.requestId, requestUUID.uuidString)
        XCTAssertTrue(receipt.succeeded)
        XCTAssertNil(receipt.errorCode)
        let result = try XCTUnwrap(receipt.result)
        XCTAssertEqual(result.resultId, resultID)
        XCTAssertEqual(result.requestId, requestUUID.uuidString)
        XCTAssertEqual(result.acceptRequestId, acceptUUID.uuidString)
        XCTAssertEqual(result.outcome, "PASSED")
        XCTAssertEqual(result.attemptNumber, 1)
        XCTAssertEqual(result.evidenceId, evidenceID)
        XCTAssertEqual(result.effectsStatus, "NOT_EXECUTED")
    }

    func testOnsiteResultIsGetByServerResultIDAndDecodesNotExecutedResult() async throws {
        let data: [String: Any] = ["contract": "CITY_ONSITE_TASK_V1", "effectsStatus": "NOT_EXECUTED",
                                   "result": onsiteResultJSON(requestId: requestUUID.uuidString, resultId: resultID)]
        let wire = ReplyQueue([try okData(data)])
        let result = try await onsiteService(wire).result(resultID)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/onsite-tasks/result/" + resultID)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(result.resultId, resultID)
        XCTAssertEqual(result.instanceId, instanceID)
        XCTAssertEqual(result.taskId, "qa-onsite-1")
        XCTAssertEqual(result.outcome, "PASSED")
        XCTAssertEqual(result.pointId, "pt-11")
        XCTAssertEqual(result.merchantId, 41)
        XCTAssertEqual(result.placeId, 61)
        XCTAssertEqual(result.arrivalAssurance, "MERCHANT_ATTESTED")
        XCTAssertEqual(result.evidenceExpiresAt, "2099-01-01T00:00:00Z")
        XCTAssertEqual(result.verifier, "NATIVE_OBJECTIVE_QA_PICK_V1")
    }

    // MARK: Arrival evidence (CityArrivalEvidenceService, player audience)

    private func arrivalService(_ wire: ReplyQueue) throws -> CityArrivalEvidenceService {
        let grant = try CityArrivalEvidenceApproval(context: try context(), audience: .player(regionID: "city-hz"), allowsWrite: true,
                                                    expiresAt: Date().addingTimeInterval(600))
        let port = CityArrivalEvidenceTransport(approval: grant, underlying: wire, current: { grant.context }, selected: { _, _ in grant })
        return CityArrivalEvidenceService(approval: grant, transport: port, board: board)
    }

    private func arrivalStateData() throws -> Data {
        let placeRef: [String: String] = ["domain": "POI", "source": "roam_poi", "id": "61"]
        let policy: [String: Any] = ["pointId": "pt-11", "method": "SERVER_CHALLENGE_MEMBER_SUBMIT_STAFF_CONFIRM", "assurance": "MERCHANT_ATTESTED",
                                     "assuranceReason": "店员当面核对到店码", "evidenceScope": "MEMBER_POINT_TEAM_ROUND",
                                     "effectsPolicy": "EVIDENCE_ONLY_NO_AUTOMATIC_EFFECTS", "renewalPolicy": "NO_REISSUE_AFTER_EVIDENCE",
                                     "placeRef": placeRef, "challengeTtlSeconds": 600, "evidenceTtlSeconds": 3600, "maxChallenges": 3]
        let point: [String: Any] = ["pointId": "pt-11", "title": "断桥咖啡", "availability": "AVAILABLE", "merchantId": 41, "placeId": 61,
                                    "rules": policy, "attemptVersion": 0, "canIssue": true]
        let value: [String: Any] = ["contract": "CITY_ARRIVAL_EVIDENCE_V1", "status": "READY", "scope": "CITY", "teamId": teamID, "sessionId": sessionID,
                                    "effectsStatus": "NOT_EXECUTED", "taskEligibility": "NOT_EVALUATED", "teamVersion": 4, "binding": bindingJSON,
                                    "writeApproved": true, "points": [point]]
        return try okData(value)
    }

    func testArrivalStateIsGetWithRegionOnlyAndDecodesIssuablePoint() async throws {
        let wire = ReplyQueue([try arrivalStateData()])
        let value = try await arrivalService(wire).player()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/arrival-evidence/state")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-task-token")
        XCTAssertEqual(query(request), ["regionId": "city-hz"])
        XCTAssertEqual(value.status, "READY")
        XCTAssertTrue(value.writeApproved)
        XCTAssertEqual(value.teamId, teamID)
        XCTAssertEqual(value.teamVersion, 4)
        XCTAssertEqual(value.effectsStatus, "NOT_EXECUTED")
        XCTAssertEqual(value.taskEligibility, "NOT_EVALUATED")
        XCTAssertEqual(value.binding?.releaseId, 12)
        let point = try XCTUnwrap(value.points.first)
        XCTAssertEqual(point.id, "pt-11")
        XCTAssertEqual(point.title, "断桥咖啡")
        XCTAssertEqual(point.availability, "AVAILABLE")
        XCTAssertEqual(point.merchantId, 41)
        XCTAssertEqual(point.placeId, 61)
        XCTAssertEqual(point.attemptVersion, 0)
        XCTAssertTrue(point.canIssue)
        XCTAssertNil(point.challenge)
        XCTAssertNil(point.evidence)
        XCTAssertEqual(point.rules.assuranceReason, "店员当面核对到店码")
        XCTAssertEqual(point.rules.placeRef.id, "61")
        XCTAssertEqual(point.rules.challengeTtlSeconds, 600)
        XCTAssertEqual(point.rules.maxChallenges, 3)
    }

    func testArrivalCommandIsPostJSONWithIssueKeySetOnly() async throws {
        let wire = ReplyQueue([try arrivalStateData(), try okData(["requestId": requestUUID.uuidString, "requestStatus": "COMPLETE"])])
        let client = try arrivalService(wire)
        let snapshot = try await client.player()
        let command = CityArrivalCommand(id: requestUUID, binding: try XCTUnwrap(snapshot.binding), team: try XCTUnwrap(snapshot.teamId),
                                         teamVersion: try XCTUnwrap(snapshot.teamVersion), point: try XCTUnwrap(snapshot.points.first))
        try await client.submit(command)
        XCTAssertEqual(wire.requests.count, 2)
        let request = wire.requests[1]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/arrival-evidence/command")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "kind", "regionId", "teamId", "pointId", "releaseId", "contentHash", "expectedTeamVersion", "expectedVersion"])
        XCTAssertEqual(body["requestId"] as? String, requestUUID.uuidString)
        XCTAssertEqual(body["kind"] as? String, "ISSUE")
        XCTAssertEqual(body["regionId"] as? String, "city-hz")
        XCTAssertEqual(body["pointId"] as? String, "pt-11")
        XCTAssertEqual(body["teamId"] as? String, teamID)
        XCTAssertEqual(body["contentHash"] as? String, contentHex)
        XCTAssertEqual(body["releaseId"] as? Int, 12)
        XCTAssertEqual(body["expectedTeamVersion"] as? Int, 4)
        XCTAssertEqual(body["expectedVersion"] as? Int, 0)
    }

    func testArrivalRequestReceiptIsGetByRequestIDAndDecodesChallengeAndDisplayCode() async throws {
        let id = requestUUID.uuidString
        let code = "0123456789ABCDEF0123456789ABCDEF"
        let challenge: [String: Any] = ["challengeId": challengeID, "requestId": id, "pointId": "pt-11", "teamId": teamID, "sessionId": sessionID,
                                        "contentHash": contentHex, "policyHash": policyHex, "state": "ISSUED", "expiresAt": "2099-01-01T00:00:00Z",
                                        "regionId": "city-hz", "boardId": "board-3", "seasonId": "season-48", "roundId": "round-a", "rulesReleaseId": "release-3",
                                        "pointTitle": "断桥咖啡", "memberId": 7, "merchantId": 41, "placeId": 61, "releaseId": 12, "version": 1, "ordinal": 1]
        let data: [String: Any] = ["requestId": id, "requestStatus": "COMPLETE", "challenge": challenge, "displayCode": code]
        let wire = ReplyQueue([try okData(data)])
        let receipt = try await arrivalService(wire).receipt(id)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/arrival-evidence/request/" + id)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.requestId, id)
        XCTAssertTrue(receipt.succeeded)
        XCTAssertEqual(receipt.displayCode, code)
        XCTAssertNil(receipt.evidence)
        let value = try XCTUnwrap(receipt.challenge)
        XCTAssertEqual(value.id, challengeID)
        XCTAssertEqual(value.state, "ISSUED")
        XCTAssertEqual(value.pointTitle, "断桥咖啡")
        XCTAssertEqual(value.expiresAt, "2099-01-01T00:00:00Z")
        XCTAssertEqual(value.merchantId, 41)
        XCTAssertEqual(value.version, 1)
        XCTAssertEqual(value.ordinal, 1)
    }

    func testArrivalEvidenceIsGetByServerEvidenceIDAndDecodesMerchantAttestedProof() async throws {
        let proof: [String: Any] = ["evidenceId": evidenceID, "challengeId": challengeID, "requestId": requestUUID.uuidString, "teamId": teamID,
                                    "sessionId": sessionID, "pointId": "pt-11", "contentHash": contentHex, "assurance": "MERCHANT_ATTESTED",
                                    "reason": "店员当面核对到店码", "reviewerRole": "MERCHANT_CHECKIN", "createdAt": "2026-11-20T08:00:00Z",
                                    "expiresAt": "2099-01-01T00:00:00Z", "timeStatus": "WITHIN_WINDOW", "currentTaskEligibility": "NOT_EVALUATED",
                                    "effectsStatus": "NOT_EXECUTED", "regionId": "city-hz", "boardId": "board-3", "seasonId": "season-48",
                                    "roundId": "round-a", "rulesReleaseId": "release-3", "policyHash": policyHex,
                                    "memberId": 7, "merchantId": 41, "placeId": 61, "releaseId": 12, "reviewerMemberId": 88]
        let data: [String: Any] = ["contract": "CITY_ARRIVAL_EVIDENCE_V1", "currentTaskEligibility": "NOT_EVALUATED", "effectsStatus": "NOT_EXECUTED", "evidence": proof]
        let wire = ReplyQueue([try okData(data)])
        let value = try await arrivalService(wire).evidence(evidenceID)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/arrival-evidence/evidence/" + evidenceID)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.id, evidenceID)
        XCTAssertEqual(value.challengeId, challengeID)
        XCTAssertEqual(value.assurance, "MERCHANT_ATTESTED")
        XCTAssertEqual(value.reason, "店员当面核对到店码")
        XCTAssertEqual(value.reviewerRole, "MERCHANT_CHECKIN")
        XCTAssertEqual(value.reviewerMemberId, 88)
        XCTAssertEqual(value.timeStatus, "WITHIN_WINDOW")
        XCTAssertEqual(value.createdAt, "2026-11-20T08:00:00Z")
        XCTAssertEqual(value.expiresAt, "2099-01-01T00:00:00Z")
        XCTAssertEqual(value.merchantId, 41)
    }
}

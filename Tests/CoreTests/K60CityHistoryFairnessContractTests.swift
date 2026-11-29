import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the CITY personal history, fairness, ordered map, acquisition state and territory
/// property reads (`api/city-game/task-history`, `api/city-game/fairness/{report,outing}`,
/// `api/city-game/state/{snapshot,deltas}`, `api/city-game/acquisition/state`, `api/city-game/territory/property/{}`;
/// receipt `docs/release/receipts/k60-contracts-r3.md`, slice 9). Drives the real `CityTaskHistoryService`,
/// `CityFairnessReader`, `CityOrderedMapReader`, `CityAcquisitionService` and `CityMonopolyService` through
/// recording transports. Points are game points, never money. These pin request shape only: nothing here
/// prices, writes or ranks on the client. No MP page exists for these native features.
@available(macOS 14.0, *)
@MainActor final class K60CityHistoryFairnessContractTests: XCTestCase {
    @MainActor private final class Wire: HTTPTransport {
        var requests: [URLRequest] = []
        var respond: ((URLRequest) throws -> (Data, Int))?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard let respond else { throw URLError(.networkConnectionLost) }
            return try respond(request)
        }
    }

    private let nativeBase = URL(string: "https://city.example.test/native")!

    private func query(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func reply(_ value: [String: Any]) throws -> (Data, Int) {
        (try JSONSerialization.data(withJSONObject: ["code": 200, "data": value]), 200)
    }

    private func playerContext(namespace: String) throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: nativeBase, role: "player",
            session: try PlayExperienceSession(accountID: 7, epoch: 1, namespace: namespace, token: "k60-history-token", role: "player"))
    }

    // MARK: Task history (CityTaskHistoryService)

    private let instanceID = "44444444-4444-4444-4444-444444444444"
    private let acceptID = "66666666-6666-6666-6666-666666666666"
    private let submitID = "77777777-7777-7777-7777-777777777777"

    private func historyService(_ wire: Wire) throws -> CityTaskHistoryService {
        let approval = try CityTaskHistoryApproval(context: try playerContext(namespace: "k60-city-history"), regionID: "city-1",
                                                   expiresAt: Date().addingTimeInterval(600))
        return CityTaskHistoryService(approval: approval, transport: CityTaskHistoryTransport(approval: approval, underlying: wire,
            current: { approval.context }, selected: { _ in approval }))
    }

    private func historyItem() -> [String: Any] {
        ["instanceId": instanceID, "regionId": "city-1", "boardId": "board-3", "seasonId": "season-47", "roundId": "round-a",
         "teamId": "11111111-1111-1111-1111-111111111111", "sessionId": "22222222-2222-2222-2222-222222222222", "taskId": "task-1",
         "pointId": "point-1", "rulesReleaseId": "rules-1", "contentHash": String(repeating: "a", count: 64), "taskHash": String(repeating: "b", count: 64),
         "status": "PASSED", "acceptRequestId": acceptID, "acceptedAt": "2026-10-21T00:00:00Z", "evidenceId": "33333333-3333-3333-3333-333333333333",
         "arrivalAssurance": "MERCHANT_ATTESTED", "effectsStatus": "NOT_EXECUTED", "memberId": 7, "releaseId": 1, "version": 2,
         "attempts": 1, "maxAttempts": 2, "title": "断桥问答"]
    }

    private func historyResult() -> [String: Any] {
        var value = historyItem()
        for key in ["title", "version", "attempts", "maxAttempts", "acceptedAt", "status"] { value.removeValue(forKey: key) }
        value.merge(["resultId": "55555555-5555-5555-5555-555555555555", "requestId": submitID, "outcome": "PASSED",
                     "createdAt": "2026-10-21T00:01:00Z", "evidenceCheckedAt": "2026-10-21T00:01:00Z", "evidenceExpiresAt": "2026-10-21T00:03:00Z",
                     "evidencePolicyHash": String(repeating: "c", count: 64), "verifier": "NATIVE_OBJECTIVE_QA_PICK_V1",
                     "merchantId": 41, "placeId": 61, "attemptNumber": 1]) { _, new in new }
        return value
    }

    private func historyBase() -> [String: Any] {
        ["contract": "CITY_PERSONAL_TASK_HISTORY_V1", "scope": "OWN_ONSITE_TASKS_ONLY", "regionId": "city-1", "readAt": "2026-10-21T01:00:00Z",
         "currentQualification": "NOT_EVALUATED", "memberId": 7, "readOnly": true]
    }

    func testTaskHistoryPageIsGetWithRegionOnlyAndDecodesOwnItems() async throws {
        let wire = Wire()
        wire.respond = { _ in
            var data = self.historyBase(); data["items"] = [self.historyItem()]; data["pageSize"] = 20
            return try self.reply(data)
        }
        let page = try await historyService(wire).page()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/task-history")
        XCTAssertNil(request.httpBody)
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-history-token")
        XCTAssertEqual(query(request), ["regionId": "city-1"])
        XCTAssertEqual(page.contract, "CITY_PERSONAL_TASK_HISTORY_V1")
        XCTAssertEqual(page.memberId, 7)
        XCTAssertTrue(page.readOnly)
        XCTAssertEqual(page.pageSize, 20)
        XCTAssertNil(page.nextBeforeInstanceId)
        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.instanceId, instanceID)
        XCTAssertEqual(item.seasonId, "season-47")
        XCTAssertEqual(item.status, "PASSED")
        XCTAssertEqual(item.attempts, 1)
        XCTAssertEqual(item.maxAttempts, 2)
        XCTAssertEqual(item.title, "断桥问答")
        XCTAssertEqual(item.effectsStatus, "NOT_EXECUTED")
    }

    func testTaskHistoryDetailIsGetOnInstancePathAndDecodesAttemptsAndResult() async throws {
        let wire = Wire()
        wire.respond = { _ in
            var data = self.historyBase(); data["instance"] = self.historyItem(); data["result"] = self.historyResult()
            data["attempts"] = [["attemptId": "88888888-8888-8888-8888-888888888888", "requestId": self.submitID, "optionId": "yes",
                                 "createdAt": "2026-10-21T00:01:00Z", "evidenceCheckedAt": "2026-10-21T00:01:00Z", "attemptNumber": 1, "passed": true]]
            return try self.reply(data)
        }
        let detail = try await historyService(wire).detail(instanceID)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/task-history/instance/" + instanceID)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(query(request), ["regionId": "city-1"])
        XCTAssertEqual(detail.instance.instanceId, instanceID)
        XCTAssertEqual(detail.attempts.count, 1)
        XCTAssertEqual(detail.attempts.first?.requestId, submitID)
        XCTAssertEqual(detail.attempts.first?.passed, true)
        XCTAssertEqual(detail.result?.outcome, "PASSED")
        XCTAssertEqual(detail.result?.requestId, submitID)
        XCTAssertEqual(detail.result?.attemptNumber, 1)
    }

    // MARK: Fairness (CityFairnessReader)

    private func fairnessReader(_ wire: Wire) throws -> CityFairnessReader {
        CityFairnessQueryStore.clearAll()
        let scope = try CityFairnessScope(boardID: "board-3", regionID: "city-hz", seasonID: "season-48", rulesVersion: "rules-3")
        let approval = try CityFairnessReadApproval(context: try playerContext(namespace: "k60-city-fairness"), scope: scope,
                                                    expiresAt: Date().addingTimeInterval(600))
        return CityFairnessReader(approval: approval, transport: wire, isCurrent: { true })
    }

    /// Echoes the client's own queryId/asOf back, as the server does for the original query.
    private func fairnessReply(_ request: URLRequest, _ extra: [String: Any]) throws -> (Data, Int) {
        let values = query(request)
        var payload: [String: Any] = ["accountId": 7, "queryId": values["queryId"] ?? "", "asOf": Int64(values["asOf"] ?? "") ?? -1,
                                      "boardId": "board-3", "regionId": "city-hz", "seasonId": "season-48", "rulesVersion": "rules-3",
                                      "status": "COMPUTABLE", "metricVersion": "metric-2", "factRevision": 5, "missing": [String](),
                                      "nextCursor": NSNull(), "cursor": NSNull()]
        payload.merge(extra) { _, new in new }
        let envelope: [String: Any] = ["code": 200, "msg": "操作成功", "candidate": true, "data": payload]
        return (try JSONSerialization.data(withJSONObject: envelope), 200)
    }

    func testFairnessReportIsGetWithScopeQueryAndAsOfAndDecodesCohortRatio() async throws {
        let wire = Wire()
        wire.respond = { request in
            try self.fairnessReply(request, [
                "maturity": "COUNTED", "formulaId": "city-fairness-cohort-v1", "matureCount": 3, "denominator": 5,
                "outingClasses": [["outingId": "outing-1", "actorId": 7, "maturity": "MATURE", "reason": "first-outing",
                                   "t0": 1_764_400_000_000 as Int64, "newbieQueue": "NEWBIE", "secondOutingId": "outing-2"]],
                "coverageGaps": ["gps-coverage"],
                "groups": [["joinTime": 3, "teamSize": 4, "newcomer": "NEWCOMER", "effectiveGain": 120]]])
        }
        let reader = try fairnessReader(wire)
        await reader.refresh()
        CityFairnessQueryStore.clearAll()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/fairness/report")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-history-token")
        let values = query(request)
        XCTAssertEqual(Set(values.keys), ["asOf", "boardId", "queryId", "regionId", "rulesVersion", "seasonId"])
        XCTAssertEqual(values["boardId"], "board-3")
        XCTAssertEqual(values["regionId"], "city-hz")
        XCTAssertEqual(values["seasonId"], "season-48")
        XCTAssertEqual(values["rulesVersion"], "rules-3")
        guard case .mature(let page) = reader.screen else { return XCTFail("Expected a counted cohort page") }
        XCTAssertEqual(page.queryID, values["queryId"])
        XCTAssertEqual(page.matureCount, 3)
        XCTAssertEqual(page.denominator, 5)
        XCTAssertEqual(page.ratioText, "3/5")
        XCTAssertTrue(page.showsRatio)
        XCTAssertEqual(page.metricVersion, "metric-2")
        XCTAssertEqual(page.factRevision, 5)
        XCTAssertEqual(page.formulaId, "city-fairness-cohort-v1")
        XCTAssertEqual(page.coverageGaps, ["gps-coverage"])
        XCTAssertNil(page.nextCursor)
        let member = try XCTUnwrap(page.members.first)
        XCTAssertEqual(member.outingId, "outing-1")
        XCTAssertEqual(member.actorId, 7)
        XCTAssertEqual(member.reason, "first-outing")
        XCTAssertEqual(member.t0, 1_764_400_000_000)
        XCTAssertEqual(member.secondOutingId, "outing-2")
        XCTAssertEqual(page.facts.first?.name, "joinTime")
        XCTAssertEqual(page.facts.first?.count, 3)
    }

    func testFairnessOutingIsGetWithSameScopeQueryAndDecodesOwnOutings() async throws {
        let wire = Wire()
        wire.respond = { request in
            try self.fairnessReply(request, [
                "maturity": "MATURE", "t0": 1_764_400_000_000 as Int64, "coverageGaps": [String](),
                "outings": [["outingId": "outing-1", "t0": 1_764_400_000_000 as Int64, "valid": true, "inWindow": true, "reason": "first-outing",
                             "maturity": "MATURE", "metricVersion": "metric-2", "factRevision": 5],
                            ["outingId": "outing-2", "t0": 1_764_486_400_000 as Int64, "valid": true, "inWindow": false, "reason": "after-horizon",
                             "maturity": "IMMATURE", "metricVersion": "metric-2", "factRevision": 5]]])
        }
        let reader = try fairnessReader(wire)
        await reader.loadOutings()
        CityFairnessQueryStore.clearAll()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/fairness/outing")
        XCTAssertNil(request.httpBody)
        let values = query(request)
        XCTAssertEqual(Set(values.keys), ["asOf", "boardId", "queryId", "regionId", "rulesVersion", "seasonId"])
        XCTAssertNil(values["outingId"])
        XCTAssertNil(reader.outingFailure)
        let page = try XCTUnwrap(reader.outingPage)
        XCTAssertEqual(page.queryID, values["queryId"])
        XCTAssertEqual(page.maturity, "MATURE")
        XCTAssertTrue(page.showsRatio)
        XCTAssertEqual(page.t0, 1_764_400_000_000)
        XCTAssertEqual(page.metricVersion, "metric-2")
        XCTAssertEqual(page.outings.map(\.outingId), ["outing-1", "outing-2"])
        XCTAssertEqual(page.outings.map(\.inWindow), [true, false])
        XCTAssertEqual(page.outings.first?.reason, .firstOuting)
        XCTAssertEqual(page.outings.last?.reason, .afterHorizon)
        XCTAssertEqual(page.outings.last?.maturity, "IMMATURE")
    }

    // MARK: Ordered map snapshot + deltas (CityOrderedMapReader)

    private func orderedSelection() throws -> CityOrderedMapRuntimeSelection {
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-city-map", token: "k60-map-token", role: "player")
        let context = RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://city.example.test/native/")!, role: "player", session: session)
        let q = try CityCurrentSnapshotQuery(regionID: "region-1", boardID: "board-1", seasonID: "season-1", rulesReleaseID: "rules-1", revision: 2,
            south: "30", west: "120", north: "30.1", east: "120.1", datum: "WGS84", zoom: 12, layers: ["POI"], limit: 50)
        let scope = try CityCurrentSnapshotScope(market: .china, baseURL: context.baseURL, namespace: session.namespace, accountID: 7, epoch: 1,
                                                 token: session.token, query: q)
        let grant = CityOrderedMapReadGrant(scope: scope)
        return try CityOrderedMapRuntimeSelection(context: context, revision: 1, query: q, expiresAt: Date().addingTimeInterval(60), grant: { grant })
    }

    private func mapPoint(availability: String = "AVAILABLE", merchantVersion: Int = 0) -> [String: Any] {
        ["pointId": "point-1", "title": "断桥咖啡", "latitude": NSDecimalNumber(string: "30.05"), "longitude": NSDecimalNumber(string: "120.05"),
         "domain": "POI", "datum": "WGS84", "collectedAt": "2023-01-01T00:00:00Z", "coordinateAssurance": "PLATFORM_REVIEWED_METADATA",
         "availability": availability, "merchantVersion": merchantVersion, "platformVersion": 0, "mine": false, "ownership": "UNOWNED",
         "grantsNavigation": false, "grantsAction": false]
    }

    private func mapSnapshot(now: Int64) -> [String: Any] {
        let bounds: [String: Any] = ["south": 30, "west": 120, "north": NSDecimalNumber(string: "30.1"), "east": NSDecimalNumber(string: "120.1")]
        return ["contract": "CITY_CURRENT_SNAPSHOT_V1", "scope": "CITY", "mode": "CURRENT_SNAPSHOT", "deltaStatus": "DELTAS_UNAVAILABLE",
                "deltaReason": "AUTHORIZATION_LIFETIME_UNAVAILABLE",
                "board": ["gameId": "game-1", "boardId": "board-1", "regionId": "region-1", "seasonId": "season-1", "rulesReleaseId": "rules-1",
                          "rulesHash": String(repeating: "a", count: 64), "lifecycle": "FROZEN", "title": "西湖城市局", "revision": 2],
                "boardVersion": 2, "membership": "NOT_JOINED", "participation": NSNull(), "points": [mapPoint()],
                "mapRead": ["contract": "CITY_BOUNDED_MAP_V1", "datum": "WGS84", "initialViewport": bounds, "initialZoom": 12,
                            "maxViewportSpanDegrees": 0.5, "minZoom": 0, "maxZoom": 22, "pageSize": 50, "maxPages": 4],
                "viewport": bounds, "datum": "WGS84", "zoom": 12, "layers": ["POI"], "complete": true, "capturedAtMillis": now,
                "validUntilMillis": now + 60000, "grantsNavigation": false, "grantsAction": false]
    }

    private func mapReply(kind: String, sequence: Int, now: Int64) throws -> (Data, Int) {
        var value: [String: Any] = ["contract": "CITY_TRANSACTIONAL_MAP_V1", "scope": "CITY", "mode": "TRANSACTIONAL_EVENTS_V1", "kind": kind,
            "streamId": "00000000-0000-0000-0000-000000000001", "scopeHash": String(repeating: "a", count: 64), "sequence": sequence,
            "cursor": "00000000-0000-0000-0000-000000000001.\(sequence)", "boardVersion": 2, "capturedAtMillis": now,
            "validUntilMillis": now + 30000, "grantsAction": false, "grantsNavigation": false]
        if kind == "SNAPSHOT" {
            value["snapshot"] = mapSnapshot(now: now)
            value["versions"] = ["point-1": ["SLOT": 0, "MERCHANT": 0, "PLATFORM": 0]]
        } else {
            let event: [String: Any] = ["eventId": String(repeating: "b", count: 64), "aggregate": "point-1", "component": "MERCHANT",
                "type": "POINT_REPLACED", "sequence": 1, "aggregateVersion": 1, "point": mapPoint(availability: "PAUSED", merchantVersion: 1)]
            value["afterSequence"] = 0
            value["batches"] = [["batchId": String(repeating: "c", count: 64), "firstSequence": 1, "lastSequence": 1, "events": [event]]]
        }
        return try reply(value)
    }

    func testOrderedMapDeltasIsGetWithOriginalScopeAndCursorAndDecodesReplacedPoint() async throws {
        let wire = Wire()
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let snapshot = try mapReply(kind: "SNAPSHOT", sequence: 0, now: now)
        let deltas = try mapReply(kind: "DELTAS", sequence: 1, now: now)
        wire.respond = { request in request.url?.lastPathComponent == "deltas" ? deltas : snapshot }
        let reader = CityOrderedMapReader(selection: try orderedSelection(), transport: wire, current: { true })
        let first = try await reader.load()
        let second = try await reader.load()
        XCTAssertEqual(wire.requests.count, 2)
        let opening = wire.requests[0]
        XCTAssertEqual(opening.httpMethod, "GET")
        XCTAssertEqual(opening.url?.path, "/native/api/city-game/state/snapshot")
        let scopeKeys: Set<String> = ["regionId", "boardId", "seasonId", "rulesReleaseId", "revision", "south", "west", "north", "east",
                                      "datum", "zoom", "layers", "limit", "sync"]
        XCTAssertEqual(Set(query(opening).keys), scopeKeys)
        XCTAssertEqual(first.snapshot.points.first?.availability, "AVAILABLE")
        let request = wire.requests[1]
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/state/deltas")
        XCTAssertNil(request.httpBody)
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-map-token")
        let values = query(request)
        XCTAssertEqual(Set(values.keys), scopeKeys.union(["cursor"]))
        XCTAssertEqual(values["cursor"], "00000000-0000-0000-0000-000000000001.0")
        XCTAssertEqual(values["sync"], "TRANSACTIONAL_EVENTS_V1")
        XCTAssertEqual(values["revision"], "2")
        XCTAssertEqual(values["datum"], "WGS84")
        XCTAssertEqual(values["layers"], "POI")
        XCTAssertEqual(second.snapshot.board.title, "西湖城市局")
        XCTAssertEqual(second.snapshot.boardVersion, 2)
        XCTAssertEqual(second.snapshot.points.map(\.pointId), ["point-1"])
        XCTAssertEqual(second.snapshot.points.first?.availability, "PAUSED")
        XCTAssertEqual(second.snapshot.points.first?.merchantVersion, 1)
        XCTAssertEqual(second.snapshot.points.first?.ownership, "UNOWNED")
        XCTAssertFalse(second.snapshot.grantsAction)
    }

    // MARK: Acquisition state (CityAcquisitionService)

    func testAcquisitionStateIsGetWithRegionOnlyAndDecodesBindingAndCandidates() async throws {
        let approval = try CityAcquisitionApproval(context: try playerContext(namespace: "k60-city-acquire"), regionID: "city-1",
                                                   expiresAt: Date().addingTimeInterval(600))
        let wire = Wire()
        wire.respond = { _ in
            let rules: [String: Any] = ["mode": "CITY_TEAM", "joinPolicy": "INVITE_CODE", "rosterPolicy": "CAPTAIN_LOCK_THEN_EACH_MEMBER_CONFIRM",
                "replacementPolicy": "FORBIDDEN_AFTER_LOCK", "reentryPolicy": "RESUME_ORIGINAL_SESSION", "roundPolicy": "FIXED_PUBLISHED_ROUND",
                "roundId": "round-a", "minMembers": 2, "maxMembers": 3]
            let binding: [String: Any] = ["releaseId": 1, "revision": 1, "regionId": "city-1", "boardId": "board-1", "seasonId": "season-1",
                "rulesReleaseId": "rules-1", "contentHash": String(repeating: "a", count: 64), "title": "西湖城市局", "rules": rules]
            return try self.reply(["contract": "CITY_ACQUISITION_V1", "memberId": 7, "regionId": "city-1", "writeApproved": false,
                "status": "AVAILABLE", "teamId": "11111111-1111-1111-1111-111111111111", "binding": binding,
                "candidates": [["instanceId": self.instanceID, "taskId": "qa-1", "pointId": "point-1", "eligibility": "QUOTE_AVAILABLE",
                                "pointCost": 30, "actionCost": 2, "maxHoldingsPerTeam": 1, "termSeconds": 600, "evidenceAcceptance": "MERCHANT_ATTESTED"]],
                "ownership": [Any](), "ownTitles": [Any]()])
        }
        let service = CityAcquisitionService(approval: approval, transport: CityAcquisitionTransport(approval: approval, underlying: wire,
            current: { approval.context }, selected: { _ in approval }))
        let state = try await service.state()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/acquisition/state")
        XCTAssertNil(request.httpBody)
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-history-token")
        XCTAssertEqual(query(request), ["regionId": "city-1"])
        XCTAssertEqual(state.contract, "CITY_ACQUISITION_V1")
        XCTAssertEqual(state.status, "AVAILABLE")
        XCTAssertEqual(state.memberId, 7)
        XCTAssertFalse(state.writeApproved)
        XCTAssertEqual(state.teamId, "11111111-1111-1111-1111-111111111111")
        XCTAssertEqual(state.binding?.title, "西湖城市局")
        XCTAssertEqual(state.binding?.rules.roundId, "round-a")
        XCTAssertEqual(state.binding?.rules.maxMembers, 3)
        let candidate = try XCTUnwrap(state.candidates.first)
        XCTAssertEqual(candidate.instanceId, instanceID)
        XCTAssertEqual(candidate.eligibility, "QUOTE_AVAILABLE")
        XCTAssertEqual(candidate.pointCost, 30)
        XCTAssertEqual(candidate.actionCost, 2)
        XCTAssertEqual(candidate.termSeconds, 600)
        XCTAssertTrue(state.ownership.isEmpty)
        XCTAssertTrue(state.ownTitles.isEmpty)
    }

    // MARK: Territory property card (CityMonopolyService)

    func testTerritoryPropertyIsGetOnIDPathAndDecodesPropertyCard() async throws {
        let wire = Wire()
        let card = #"{"code":200,"msg":"ok","data":{"propertyId":"prop-11","title":"断桥咖啡","tier":"T3","lvl":2,"status":"HELD","districtId":"d-xihu","holder":{"maskedName":"阿*","isMe":true,"isMyTeam":true},"protectedUntil":1764489600000,"decayState":"FRESH","deedPhoto":"https://cdn.example.test/deed/prop-11.jpg","visitsThisWeek":4,"lat":30.2591,"lng":120.1489,"levelMultiplier":1.5,"invested":240,"baseYield":8,"estimatedYield":12,"challengesToday":1,"version":6,"multipliers":{"U":1.5,"S_set":1.2},"districtName":"西湖","districtColorToken":"district.c3","deedSerial":17}}"#
        wire.respond = { _ in (Data(card.utf8), 200) }
        let lease = try XCTUnwrap(CityGameProductionLease(host: "territory.example.test", regionID: "r1"))
        let configuration = try APIConfiguration(baseURL: URL(string: "https://territory.example.test/prod-api/")!)
        let service = try CityMonopolyService(configuration: configuration, token: "territory-k60-token", lease: lease, transport: wire, isCurrent: { true })
        let value = try await service.property("prop-11")
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/property/prop-11")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "territory-k60-token")
        XCTAssertEqual(value.propertyId, "prop-11")
        XCTAssertEqual(value.title, "断桥咖啡")
        XCTAssertEqual(value.tier, .t3)
        XCTAssertEqual(value.lvl, 2)
        XCTAssertEqual(value.status, "HELD")
        XCTAssertEqual(value.holder?.maskedName, "阿*")
        XCTAssertEqual(value.holder?.isMe, true)
        XCTAssertEqual(value.protectedUntil?.millis, 1_764_489_600_000)
        XCTAssertEqual(value.photoURL, "https://cdn.example.test/deed/prop-11.jpg")
        XCTAssertEqual(value.visits, 4)
        XCTAssertEqual(value.invested, 240)
        XCTAssertEqual(value.baseYield, 8)
        XCTAssertEqual(value.estimatedYield, 12)
        XCTAssertEqual(value.version, 6)
        XCTAssertEqual(value.multipliers?["U"], 1.5)
        XCTAssertEqual(value.districtName, "西湖")
        XCTAssertEqual(value.districtColorToken, "district.c3")
        XCTAssertEqual(value.deedSerial, 17)
    }
}

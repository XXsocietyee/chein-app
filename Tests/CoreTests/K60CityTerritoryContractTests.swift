import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the City Monopoly territory and season routes (`api/city-game/territory/*`,
/// `api/city-game/season/*`; receipt `docs/release/receipts/k60-contracts-r3.md`, slice 8).
/// Drives the real `CityMonopolyService` through a recording transport. Every price is member points
/// (one-currency ruling), so these are game writes, not money writes. No MP page exists for this native
/// feature; fields follow CITY-MONOPOLY-SPEC §6.2 as decoded by `CityMonopolyContracts.swift`.
@MainActor final class K60CityTerritoryContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let fixedRequestID = "6F1C2B9E-3D4A-4B5C-8D7E-0A1B2C3D4E5F"

    private func service(_ t: Recorder) throws -> CityMonopolyService {
        let lease = try XCTUnwrap(CityGameProductionLease(host: "territory.example.test", regionID: "r1"))
        let configuration = try APIConfiguration(baseURL: URL(string: "https://territory.example.test/prod-api/")!)
        return try CityMonopolyService(configuration: configuration, token: "territory-k60-token", lease: lease, transport: t, isCurrent: { true })
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func onlyRequest(_ t: Recorder) throws -> URLRequest {
        XCTAssertEqual(t.requests.count, 1)
        return try XCTUnwrap(t.requests.first)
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

    private func evidence() -> CityTerritoryEvidence {
        CityTerritoryEvidence(photoAssetId: "asset-77", capturedAt: 1_764_400_000_000, lat: 30.2591, lng: 120.1489, hAcc: 12,
                              samples: [CityTerritoryLocationSample(t: 1_764_399_990_000, lat: 30.2590, lng: 120.1488, hAcc: 15)],
                              inAppCamera: true, captureLat: 30.2591, captureLng: 120.1489)
    }

    private func command() -> CityTerritoryCommandRequest {
        CityTerritoryCommandRequest(requestId: fixedRequestID, propertyId: "prop-11", quoteId: "q-501", quoteHash: "sha256-abc123",
                                    expectedVersion: 6, evidence: evidence())
    }

    private func assertCommandBody(_ request: URLRequest, path: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "territory-k60-token", file: file, line: line)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "propertyId", "quoteId", "quoteHash", "expectedVersion", "evidence"], file: file, line: line)
        XCTAssertEqual(body["requestId"] as? String, fixedRequestID, file: file, line: line)
        XCTAssertEqual(body["propertyId"] as? String, "prop-11", file: file, line: line)
        XCTAssertEqual(body["quoteId"] as? String, "q-501", file: file, line: line)
        XCTAssertEqual(body["quoteHash"] as? String, "sha256-abc123", file: file, line: line)
        XCTAssertEqual(body["expectedVersion"] as? Int, 6, file: file, line: line)
        let proof = try XCTUnwrap(body["evidence"] as? [String: Any], file: file, line: line)
        XCTAssertEqual(Set(proof.keys), ["photoAssetId", "capturedAt", "lat", "lng", "hAcc", "samples", "simulated", "inAppCamera", "captureLat", "captureLng"], file: file, line: line)
        XCTAssertEqual(proof["photoAssetId"] as? String, "asset-77", file: file, line: line)
        XCTAssertEqual(proof["simulated"] as? Bool, false, file: file, line: line)
        XCTAssertEqual(proof["inAppCamera"] as? Bool, true, file: file, line: line)
        let samples = try XCTUnwrap(proof["samples"] as? [[String: Any]], file: file, line: line)
        XCTAssertEqual(samples.count, 1, file: file, line: line)
        XCTAssertEqual(Set(samples.first?.keys.map { $0 } ?? []), ["t", "lat", "lng", "hAcc"], file: file, line: line)
    }

    private let mapJSON = #"{"boardId":"b-hz","seasonId":"s-2026w48","currency":"POINTS","properties":[{"propertyId":"prop-11","pointId":"pt-11","tier":"T3","districtId":"d-xihu","status":"HELD","lvl":2,"holder":{"maskedName":"阿*","isMe":true,"isMyTeam":true,"title":{"code":"explore_10","name":"街巷寻踪"}},"protectedUntil":"2026-11-30T08:00:00Z","decayState":"FRESH","title":"断桥咖啡","lat":30.2591,"lng":120.1489,"poiId":9001,"boardId":"b-hz","invested":240,"baseYield":8,"levelMultiplier":1.5,"districtName":"西湖","districtColorToken":"district.c3","deedSerial":17},{"districtId":"d-xihu","tier":2,"districtName":"西湖","districtColorToken":"district.c3"}],"districts":[{"boardId":"b-hz","districtId":"d-xihu","name":"西湖","colorToken":"district.c3","ownableCount":12,"safetyBlocked":false}]}"#

    private func assertMap(_ value: CityTerritoryMapResponse, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(value.boardId, "b-hz", file: file, line: line)
        XCTAssertEqual(value.seasonId, "s-2026w48", file: file, line: line)
        XCTAssertEqual(value.currency, "POINTS", file: file, line: line)
        XCTAssertEqual(value.properties.count, 2, file: file, line: line)
        guard value.properties.count == 2 else { return }
        let held = value.properties[0]
        XCTAssertEqual(held.propertyId, "prop-11", file: file, line: line)
        XCTAssertEqual(held.pointId, "pt-11", file: file, line: line)
        XCTAssertEqual(held.tier, .t3, file: file, line: line)
        XCTAssertEqual(held.status, "HELD", file: file, line: line)
        XCTAssertEqual(held.lvl, 2, file: file, line: line)
        XCTAssertEqual(held.holder?.maskedName, "阿*", file: file, line: line)
        XCTAssertEqual(held.holder?.title?.name, "街巷寻踪", file: file, line: line)
        XCTAssertTrue(held.isMine, file: file, line: line)
        XCTAssertEqual(held.protectedUntil?.millis, 1_796_025_600_000, file: file, line: line)
        XCTAssertEqual(held.decayState, "FRESH", file: file, line: line)
        XCTAssertEqual(held.title, "断桥咖啡", file: file, line: line)
        XCTAssertEqual(held.lat, 30.2591, file: file, line: line)
        XCTAssertEqual(held.poiId, 9001, file: file, line: line)
        XCTAssertEqual(held.invested, 240, file: file, line: line)
        XCTAssertEqual(held.baseYield, 8, file: file, line: line)
        XCTAssertEqual(held.levelMultiplier, 1.5, file: file, line: line)
        XCTAssertEqual(held.districtName, "西湖", file: file, line: line)
        XCTAssertEqual(held.deedSerial, 17, file: file, line: line)
        let fogged = value.properties[1]
        XCTAssertTrue(fogged.isFogged, file: file, line: line)
        XCTAssertEqual(fogged.tier, .t2, file: file, line: line)
        XCTAssertNil(fogged.holder, file: file, line: line)
        XCTAssertEqual(value.districts.count, 1, file: file, line: line)
        XCTAssertEqual(value.districts.first?.name, "西湖", file: file, line: line)
        XCTAssertEqual(value.districts.first?.colorSlot, 3, file: file, line: line)
        XCTAssertEqual(value.districts.first?.ownableCount, 12, file: file, line: line)
        XCTAssertEqual(value.districts.first?.safetyBlocked, false, file: file, line: line)
    }

    func testTerritoryMapIsGetWithRegionBBoxZoomAndDecodesHeldAndFoggedTiles() async throws {
        let t = Recorder()
        t.reply = envelope(mapJSON)
        let value = try await service(t).territoryMap(bbox: "120.1,30.2,120.2,30.3", zoom: 15)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/map")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(query(request), ["regionId": "r1", "bbox": "120.1,30.2,120.2,30.3", "zoom": "15"])
        assertMap(value)
    }

    func testTerritoryMapBoundsIsGetWithFourSixDecimalCornersOnly() async throws {
        let t = Recorder()
        t.reply = envelope(mapJSON)
        let bounds = CityMapBounds(minLat: 30.2, minLng: 120.1, maxLat: 30.3, maxLng: 120.2)
        let value = try await service(t).territoryMap(bounds: bounds)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/map")
        let values = query(request)
        XCTAssertEqual(Set(values.keys), ["minLat", "minLng", "maxLat", "maxLng"])
        XCTAssertEqual(values["minLat"], "30.200000")
        XCTAssertEqual(values["maxLng"], "120.200000")
        assertMap(value)
    }

    func testPointsIsGetWithoutQueryAndDecodesTheHUD() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"currency":"POINTS","balance":1280,"pending":36,"seasonId":"s-2026w48","earnedSeason":420,"spentSeason":360,"holdings":3,"holdingLimit":5}"#)
        let value = try await service(t).pointsSummary()
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/points")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(value.currency, "POINTS")
        XCTAssertEqual(value.balance, 1280)
        XCTAssertEqual(value.pending, 36)
        XCTAssertEqual(value.seasonId, "s-2026w48")
        XCTAssertEqual(value.earnedSeason, 420)
        XCTAssertEqual(value.spentSeason, 360)
        XCTAssertEqual(value.holdings, 3)
        XCTAssertEqual(value.holdingLimit, 5)
    }

    func testClaimQuoteIsPostJSONWithPropertyFixAndPOIAndDecodesPrice() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"quoteId":"q-501","quoteHash":"sha256-abc123","propertyId":"prop-11","cost":240,"protectionHours":24,"expiresAt":1764400300000,"currency":"POINTS","version":6}"#)
        let payload = CityTerritoryQuoteRequest(propertyId: "prop-11", lat: 30.2591, lng: 120.1489, hAcc: 12, poiId: 9001)
        let value = try await service(t).claimQuote(payload)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/claim/quote")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["propertyId", "lat", "lng", "hAcc", "poiId"])
        XCTAssertEqual(body["propertyId"] as? String, "prop-11")
        XCTAssertEqual(body["poiId"] as? Int, 9001)
        XCTAssertEqual(value.quoteId, "q-501")
        XCTAssertEqual(value.quoteHash, "sha256-abc123")
        XCTAssertEqual(value.cost, 240)
        XCTAssertEqual(value.price, 240)
        XCTAssertEqual(value.protectionHours, 24)
        XCTAssertEqual(value.expiresAt?.millis, 1_764_400_300_000)
        XCTAssertEqual(value.currency, "POINTS")
        XCTAssertEqual(value.version, 6)
    }

    func testClaimCommandIsPostJSONWithRequestQuoteVersionAndEvidenceAndDecodesProperty() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"outcome":"CLAIMED","property":{"propertyId":"prop-11","tier":3,"status":"PROTECTED","lvl":0,"holder":{"isMe":true}},"balance":1040,"protectionHours":24,"idempotentReplay":false}"#)
        let value = try await service(t).claim(command())
        let request = try onlyRequest(t)
        try assertCommandBody(request, path: "/prod-api/api/city-game/territory/claim/command")
        XCTAssertEqual(value.kind, .applied)
        XCTAssertEqual(value.property?.propertyId, "prop-11")
        XCTAssertEqual(value.property?.isMine, true)
        XCTAssertEqual(value.balance, 1040)
        XCTAssertEqual(value.protectionHours, 24)
        XCTAssertEqual(value.idempotentReplay, false)
    }

    func testUpgradeQuoteIsPostJSONWithTerritoryIDAndDecodesTargetLevel() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"quoteId":"q-502","quoteHash":"sha256-def456","propertyId":"prop-11","cost":120,"toLevel":3,"expiresAt":"2026-11-29T05:00:00Z","version":7}"#)
        let payload = CityTerritoryQuoteRequest(propertyId: "prop-11", territoryId: "terr-11")
        let value = try await service(t).upgradeQuote(payload)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/upgrade/quote")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["propertyId", "territoryId"])
        XCTAssertEqual(body["territoryId"] as? String, "terr-11")
        XCTAssertEqual(value.quoteId, "q-502")
        XCTAssertEqual(value.toLevel, 3)
        XCTAssertEqual(value.price, 120)
        XCTAssertEqual(value.expiresAt?.millis, 1_795_928_400_000)
    }

    func testUpgradeCommandIsPostJSONWithTheSharedCommandBodyAndDecodesUpgraded() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"outcome":"UPGRADED","property":{"propertyId":"prop-11","lvl":3},"balance":920}"#)
        let value = try await service(t).upgrade(command())
        let request = try onlyRequest(t)
        try assertCommandBody(request, path: "/prod-api/api/city-game/territory/upgrade/command")
        XCTAssertEqual(value.kind, .applied)
        XCTAssertEqual(value.property?.lvl, 3)
        XCTAssertEqual(value.balance, 920)
    }

    func testChallengeQuoteIsPostJSONWithTerritoryIDAndDecodesFeeDCAndTask() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"quoteId":"q-503","quoteHash":"sha256-ghi789","propertyId":"prop-12","fee":80,"dc":14,"task":{"taskId":"task-3","kind":"PHOTO","title":"拍下店招"}}"#)
        let payload = CityTerritoryQuoteRequest(propertyId: "prop-12", lat: 30.26, lng: 120.15, hAcc: 9, territoryId: "terr-12")
        let value = try await service(t).challengeQuote(payload)
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/challenge/quote")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["propertyId", "lat", "lng", "hAcc", "territoryId"])
        XCTAssertEqual(value.fee, 80)
        XCTAssertEqual(value.price, 80)
        XCTAssertEqual(value.dc, 14)
        XCTAssertEqual(value.task?.taskId, "task-3")
        XCTAssertEqual(value.task?.kind, "PHOTO")
        XCTAssertEqual(value.task?.title, "拍下店招")
    }

    func testChallengeCommandIsPostJSONAndDecodesD20RollModsAndFeeSplit() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"outcome":"WON","roll":17,"nat":15,"mods":{"insight":0,"task":2},"dc":14,"total":17,"feeSplit":{"fee":80,"defenderComp":40,"burned":40,"refund":0},"balance":1200,"reasons":["TASK_DONE"]}"#)
        let value = try await service(t).challenge(command())
        let request = try onlyRequest(t)
        try assertCommandBody(request, path: "/prod-api/api/city-game/territory/challenge/command")
        XCTAssertEqual(value.kind, .challengerWon)
        XCTAssertEqual(value.roll, 17)
        XCTAssertEqual(value.nat, 15)
        XCTAssertEqual(value.mods?.map(\.source), ["insight", "task"])
        XCTAssertEqual(value.modifierTotal, 2)
        XCTAssertEqual(value.dc, 14)
        XCTAssertEqual(value.total, 17)
        XCTAssertEqual(value.feeSplit?.toDefender, 40)
        XCTAssertEqual(value.feeSplit?.burned, 40)
        XCTAssertEqual(value.balance, 1200)
        XCTAssertEqual(value.reasons, ["TASK_DONE"])
    }

    func testScoutIsPostJSONWithPropertyAndTerritoryIDAndDecodesDC() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"propertyId":"prop-12","territoryId":"prop-12","dc":14,"cost":10,"balance":1190}"#)
        let value = try await service(t).scout(CityPropertyActionRequest(requestId: fixedRequestID, propertyId: "prop-12", expectedVersion: 3))
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/scout")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "propertyId", "territoryId", "expectedVersion"])
        XCTAssertEqual(body["territoryId"] as? String, "prop-12")
        XCTAssertEqual(body["expectedVersion"] as? Int, 3)
        XCTAssertEqual(value.propertyId, "prop-12")
        XCTAssertEqual(value.territoryId, "prop-12")
        XCTAssertEqual(value.dc, 14)
        XCTAssertEqual(value.cost, 10)
        XCTAssertEqual(value.balance, 1190)
    }

    func testShieldIsPostJSONWithoutVersionWhenAbsentAndDecodesShieldUntil() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"propertyId":"prop-11","shieldUntil":1796025600000,"protectedUntil":"2026-11-30T08:00:00Z","cost":60,"balance":1130}"#)
        let value = try await service(t).shield(CityPropertyActionRequest(requestId: fixedRequestID, propertyId: "prop-11"))
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/shield")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "propertyId", "territoryId"])
        XCTAssertEqual(value.shieldUntil?.millis, 1_796_025_600_000)
        XCTAssertEqual(value.protectedUntil?.millis, 1_796_025_600_000)
        XCTAssertEqual(value.cost, 60)
        XCTAssertEqual(value.balance, 1130)
    }

    func testRevenueIsGetWithCursorAndDayAndDecodesRentEventsAndCaps() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"events":[{"eventId":"y-31","visitorMasked":"小*","propertyId":"prop-11","base":8,"multipliers":{"U":1.5,"S_set":1.2},"granted":14,"capReason":"DAILY_CAP","state":"pending","createdAt":1764380000000}],"todayPending":14,"todayAvailable":22,"threshold":200,"nextCursor":"c-30"}"#)
        let value = try await service(t).revenue(cursor: "c-32", day: "2026-11-28")
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/territory/revenue")
        XCTAssertEqual(query(request), ["cursor": "c-32", "day": "2026-11-28"])
        XCTAssertEqual(value.events.count, 1)
        XCTAssertEqual(value.events.first?.id, "y-31")
        XCTAssertEqual(value.events.first?.visitorMasked, "小*")
        XCTAssertEqual(value.events.first?.base, 8)
        XCTAssertEqual(value.events.first?.multipliers?["U"], 1.5)
        XCTAssertEqual(value.events.first?.granted, 14)
        XCTAssertEqual(value.events.first?.capReason, "DAILY_CAP")
        XCTAssertEqual(value.events.first?.yieldState, .pending)
        XCTAssertEqual(value.events.first?.createdAt?.millis, 1_764_380_000_000)
        XCTAssertEqual(value.todayPending, 14)
        XCTAssertEqual(value.todayAvailable, 22)
        XCTAssertEqual(value.threshold, 200)
        XCTAssertEqual(value.nextCursor, "c-30")
    }

    func testSeasonCurrentIsGetWithLeaseRegionAndDecodesDayRankAndHoldings() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"seasonId":"s-2026w48","phase":"MID","day":9,"startsAt":"2026-11-20T00:00:00Z","endsAt":1765584000000,"freezesAt":1765497600000,"myScore":312.5,"myRank":7,"participants":480,"holdingCount":3,"holdingLimit":5}"#)
        let value = try await service(t).seasonCurrent()
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/season/current")
        XCTAssertEqual(query(request), ["regionId": "r1"])
        XCTAssertEqual(value.seasonId, "s-2026w48")
        XCTAssertEqual(value.phase, "MID")
        XCTAssertEqual(value.seasonDay, 9)
        XCTAssertEqual(value.startsAt?.millis, 1_795_132_800_000)
        XCTAssertEqual(value.endsAt?.millis, 1_765_584_000_000)
        XCTAssertEqual(value.freezesAt?.millis, 1_765_497_600_000)
        XCTAssertEqual(value.myScore, 312.5)
        XCTAssertEqual(value.myRank, 7)
        XCTAssertEqual(value.participants, 480)
        XCTAssertEqual(value.holdingCount, 3)
        XCTAssertEqual(value.holdingLimit, 5)
    }

    func testSeasonLeaderboardIsGetWithScopeSeasonAroundMeAndDecodesTopAndWindow() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"seasonId":"s-2026w48","scope":"team","entries":[{"rank":1,"subjectId":"team-9","name":"湖滨队","score":980.5,"isMe":false}],"aroundMe":[{"rank":1,"subjectId":"team-9","name":"湖滨队","score":980.5},{"rank":7,"subjectId":"team-3","name":"夜行队","score":312.5,"isMe":true}]}"#)
        let value = try await service(t).seasonLeaderboard(scope: .team, seasonId: "s-2026w48")
        let request = try onlyRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/city-game/season/leaderboard")
        XCTAssertEqual(query(request), ["scope": "team", "seasonId": "s-2026w48", "around": "me"])
        XCTAssertEqual(value.seasonId, "s-2026w48")
        XCTAssertEqual(value.scope, "team")
        XCTAssertEqual(value.top.map(\.rank), [1])
        XCTAssertEqual(value.top.first?.name, "湖滨队")
        XCTAssertEqual(value.top.first?.score, 980.5)
        XCTAssertEqual(value.around.count, 2)
        XCTAssertEqual(value.rows.map(\.rank), [1, 7])
        XCTAssertEqual(value.rows.last?.isMe, true)
    }
}

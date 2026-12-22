import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// Every JSON example in chengyin docs/api/passport.md (#424) and docs/api/recap.md (#430), copied verbatim.
final class PassportRecapContractTests: XCTestCase {
    private func envelope<T: Decodable>(_ type: T.Type, _ json: String, status: Int = 200) throws -> T {
        try PassportRecapEnvelope.decode(type, from: Data(json.utf8), httpStatus: status)
    }

    private func raw<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    // MARK: passport.md examples

    func testSetListExample() throws {
        let list = try envelope(PassportSetList.self, """
        { "code": 200, "data": { "items": [
          { "setId": 11, "setCode": "sh-winter-old-2026", "name": "冬季·老城", "nameEn": "Old Town · Winter",
            "regionCode": "CN", "cityCode": "310100", "timeZone": "Asia/Shanghai",
            "kind": "LIMITED", "phase": "LIVE", "startsAt": "2026-11-30T16:00:00Z", "endsAt": "2027-02-28T16:00:00Z",
            "glyph": "园", "tone": "#C8102E", "coverUrl": null,
            "total": 12, "got": 9, "hasHidden": true, "hiddenFound": false, "completed": false }
        ] } }
        """)
        let set = try XCTUnwrap(list.items.first)
        XCTAssertEqual(set.setId, 11)
        XCTAssertEqual(set.kind, .limited)
        XCTAssertEqual(set.phase, .live)
        XCTAssertNil(set.coverUrl)
        XCTAssertEqual(set.total, 12)
        XCTAssertEqual(set.got, 9)
        XCTAssertEqual(set.hasHidden, true)
        XCTAssertEqual(PassportRecapInstant.date(set.startsAt), Date(timeIntervalSince1970: 1_796_054_400))
    }

    func testSetDetailExample() throws {
        let detail = try envelope(PassportSetDetail.self, """
        { "code": 200, "data": {
          "set": { "setId": 11, "name": "冬季·老城", "phase": "LIVE", "…": "same fields as the list item" },
          "progress": { "got": 9, "total": 12, "completed": false, "hiddenFound": false, "tier": null },
          "stations": [
            { "stationId": 101, "code": "yuyuan", "name": "豫园", "placeName": "豫园站", "glyph": "园", "sortNo": 1,
              "lat": 31.2272, "lng": 121.4921, "coordSystem": "WGS84", "radiusM": 50,
              "got": true, "earnedAt": "2026-12-10T07:42:00Z", "collectors": 2318,
              "merchant": { "merchantId": 7, "name": "绿波廊", "tone1": "#1F6E5A", "tone2": "#C9A227",
                            "unlocked": true, "colourEarnedAt": "2026-12-14T06:00:00Z" } }
          ],
          "hidden": { "stationId": 113, "found": false, "glyph": "?", "name": null, "hint": "下雪的夜里，去九曲桥走一走",
                      "collectors": 37, "activeNow": false },
          "rewards": [ { "tier": "WHITE", "itemKind": "PIN", "name": "珐琅徽章", "stock": 500, "left": 123,
                         "soldOut": false, "eligible": false } ],
          "myClaim": null
        } }
        """)
        XCTAssertEqual(detail.set.phase, .live)
        XCTAssertNil(detail.progress.tier)
        let station = try XCTUnwrap(detail.stations.first)
        XCTAssertEqual(station.coordSystem, .wgs84)
        XCTAssertEqual(station.merchant?.unlocked, true)
        XCTAssertEqual(detail.hidden?.glyph, "?")
        XCTAssertNil(detail.hidden?.name)
        XCTAssertEqual(detail.rewards.first?.tier, .white)
        XCTAssertNil(detail.rewards.first?.rewardId)
        XCTAssertNil(detail.myClaim)
    }

    func testEarnRequestAndResultExamples() throws {
        let request = try raw(PassportEarnRequest.self, """
        { "stationId": 101, "plateCode": "YY-7Q2K", "lat": 31.22715, "lng": 121.49204, "coordSystem": "GCJ02",
          "accuracyM": 12, "idemKey": "6b0c8f5e-…" }
        """)
        XCTAssertEqual(request.coordSystem, .gcj02)
        XCTAssertEqual(request.accuracyM, 12)

        let result = try envelope(PassportEarnResult.self, """
        { "code": 200, "data": {
          "already": false,
          "stamp": { "stampId": 9001, "stationId": 101, "variant": "BASE", "earnedAt": "2026-12-18T08:20:00Z",
                     "distanceM": 12 },
          "progress": { "got": 10, "total": 12, "completed": false, "hiddenFound": false, "tier": null },
          "newlyCompleted": false, "newlyGold": false } }
        """)
        XCTAssertFalse(result.already)
        XCTAssertEqual(result.stamp.variant, .base)
        XCTAssertEqual(result.stamp.distanceM, 12)
        XCTAssertEqual(result.progress.got, 10)
    }

    func testMerchantCodeExample() throws {
        let code = try envelope(PassportMerchantCode.self, """
        { "code": 200, "data": { "code": "CYP1-35-9-1BQ4L8-K3J9QW7M2P", "expiresAt": "2026-12-18T08:30:00Z",
                                 "merchantName": "绿波廊" } }
        """)
        XCTAssertEqual(code.code, "CYP1-35-9-1BQ4L8-K3J9QW7M2P")
        XCTAssertEqual(code.merchantName, "绿波廊")
    }

    func testRewardsExample() throws {
        let page = try envelope(PassportRewardsPage.self, """
        { "code": 200, "data": {
          "progress": { "got": 12, "total": 12, "completed": true, "hiddenFound": true, "tier": "GOLD" },
          "rewards": [ { "rewardId": 21, "tier": "WHITE", "itemKind": "PIN", "name": "珐琅徽章 · 白卡", "stock": 500,
                         "left": 123, "soldOut": false, "eligible": true, "holdDays": 14, "claimEndsAt": null },
                       { "rewardId": 22, "tier": "GOLD", "…": "…" } ],
          "shops": [ { "merchantId": 7, "name": "城隍庙文创店", "address": "方浜中路 249 号", "businessTime": "10:00 – 21:00" } ],
          "myClaim": null } }
        """)
        XCTAssertEqual(page.progress.tier, .gold)
        XCTAssertEqual(page.rewards.map(\.tier), [.white, .gold])
        XCTAssertEqual(page.rewards.first?.holdDays, 14)
        XCTAssertEqual(page.shops.first?.businessTime, "10:00 – 21:00")
    }

    func testClaimRequestAndResultExamples() throws {
        let request = try raw(PassportClaimRequest.self, """
        { "tier": "GOLD", "pickupMerchantId": 7, "idemKey": "c1d2…" }
        """)
        XCTAssertEqual(request.tier, .gold)

        let result = try envelope(PassportClaimResult.self, """
        { "code": 200, "data": { "claim": {
          "claimId": 501, "setId": 11, "tier": "GOLD", "itemKind": "PIN", "claimNo": 378, "stock": 500,
          "status": "HELD", "pickupCode": "739201", "holdUntil": "2027-01-01T08:20:00Z",
          "pickupMerchant": { "merchantId": 7, "name": "城隍庙文创店", "address": "方浜中路 249 号" },
          "gifted": false, "mine": true } } }
        """)
        XCTAssertEqual(result.claim.claimNo, 378)
        XCTAssertEqual(result.claim.status, .held)
        XCTAssertEqual(result.claim.pickupCode, "739201")
        XCTAssertEqual(result.claim.pickupMerchant?.merchantId, 7)
        XCTAssertNil(result.already)
    }

    func testMyClaimsUsesTheClaimShape() throws {
        let list = try envelope(PassportClaimList.self, """
        { "code": 200, "data": { "items": [ {
          "claimId": 502, "setId": 11, "tier": "WHITE", "itemKind": "PIN", "claimNo": 12, "stock": 500,
          "status": "HELD", "pickupCode": "120044", "holdUntil": "2027-01-01T08:20:00Z", "pickedUpAt": null,
          "pickupMerchant": null, "gifted": true, "mine": false } ] } }
        """)
        XCTAssertEqual(list.items.first?.mine, false)
        XCTAssertEqual(list.items.first?.gifted, true)
    }

    func testMerchantExamples() throws {
        let unlock = try envelope(PassportColourUnlockResult.self, """
        { "code": 200, "data": { "already": false, "stationName": "豫园", "setName": "冬季·老城",
                                 "colourEarnedAt": "2026-12-18T08:22:00Z" } }
        """)
        XCTAssertEqual(unlock.stationName, "豫园")

        let lookup = try envelope(PassportPickupView.self, """
        { "code": 200, "data": { "claimNo": 378, "stock": 500, "tier": "GOLD", "itemKind": "PIN",
                                 "setName": "冬季·老城", "status": "HELD", "holdUntil": "2027-01-01T08:20:00Z",
                                 "thisShop": true } }
        """)
        XCTAssertEqual(lookup.status, .held)
        XCTAssertEqual(lookup.thisShop, true)
    }

    func testUnknownEnumValuesDoNotFailDecoding() throws {
        let progress = try raw(PassportProgress.self, """
        { "got": 1, "total": 2, "completed": false, "hiddenFound": false, "tier": "PLATINUM" }
        """)
        XCTAssertEqual(progress.tier, .unknown)
    }

    // MARK: recap.md examples

    private let gameJSON = """
    { "kind": "GAME", "routeSessionId": 7001, "topicId": 52, "topicTitle": "外滩夜行",
      "startedAt": "2026-12-18T10:02:11Z", "finishedAt": "2026-12-18T11:48:40Z", "durationSec": 6389,
      "stations": { "count": 6 }, "stamps": { "roamStamps": 2, "passportStamps": 1 },
      "photos": [ { "kind": "ROAM_STAMP", "id": 3301 } ],
      "distanceM": 3420, "distanceSource": "STATION_TO_STATION",
      "persona": { "code": "NIGHT_WALKER", "evidence": { "nightShare": 1.0 } },
      "share": { "title": "外滩夜行", "subtitle": "城瘾 · 本局回顾", "ratios": ["916", "34"], "trimStartEndMeters": 150 },
      "trace": { "stations": [ { "nodeId": 901, "name": "外白渡桥", "arrivedAt": "2026-12-18T10:05:00Z" } ] } }
    """

    func testGameExample() throws {
        let game = try raw(RecapGame.self, gameJSON)
        XCTAssertEqual(game.kind, .game)
        XCTAssertEqual(game.stations?.count, 6)
        XCTAssertEqual(game.stamps?.passportStamps, 1)
        XCTAssertEqual(game.persona?.code, .nightWalker)
        XCTAssertEqual(game.persona?.evidence?["nightShare"], 1.0)
        XCTAssertEqual(game.share?.ratios, ["916", "34"])
        XCTAssertEqual(game.share?.trimStartEndMeters, 150)
        XCTAssertEqual(game.trace?.stations?.first?.name, "外白渡桥")

        let list = try envelope(RecapGameList.self, "{ \"code\": 200, \"data\": { \"items\": [\(gameJSON)] } }")
        XCTAssertEqual(list.items.first?.routeSessionId, 7001)
    }

    func testGameAfterLocationDeleteHasNoTrace() throws {
        let json = gameJSON.replacingOccurrences(
            of: "\"trace\": { \"stations\": [ { \"nodeId\": 901, \"name\": \"外白渡桥\", \"arrivedAt\": \"2026-12-18T10:05:00Z\" } ] }",
            with: "\"trace\": null")
        XCTAssertNil(try raw(RecapGame.self, json).trace)
    }

    func testWeekExample() throws {
        let week = try raw(RecapWeek.self, """
        { "kind": "WEEK", "week": "2026-W51", "games": 2, "stations": 9, "roamPois": 3, "stamps": 4, "fogTiles": 41,
          "distanceM": 8120, "activeDays": [true, false, false, true, false, true, true],
          "photos": [ { "kind": "ROAM_STAMP", "id": 3301 } ], "photoChoice": [3301],
          "persona": { "code": "STATION_HOPPER", "evidence": { "stations": 9 } },
          "share": { "…": "…" },
          "trace": { "stations": [ { "nodeId": 901, "name": "外白渡桥" } ], "places": [ { "poiId": 77, "name": "外滩源" } ] } }
        """)
        XCTAssertEqual(week.week, "2026-W51")
        XCTAssertEqual(week.activeDays?.count, 7)
        XCTAssertEqual(week.photoChoice, [3301])
        XCTAssertEqual(week.persona?.code, .stationHopper)
        XCTAssertNil(week.share?.title)
        XCTAssertEqual(week.trace?.places?.first?.poiId, 77)
    }

    func testYearExample() throws {
        let year = try raw(RecapYear.self, """
        { "kind": "YEAR", "year": 2026, "few": false, "games": 31, "stations": 142, "roamPois": 40, "stamps": 63,
          "fogTiles": 1204, "distanceM": 186400, "clubs": 3, "activeDays": 88, "topMonth": 10,
          "firsts": { "firstGameAt": "2026-03-02T06:11:00Z", "firstGameTitle": "老城厢", "firstStampAt": "2026-03-09T09:00:00Z" },
          "persona": { "code": "NIGHT_WALKER", "evidence": { "nightShare": 0.61 } },
          "share": { "…": "…" } }
        """)
        XCTAssertEqual(year.year, 2026)
        XCTAssertEqual(year.few, false)
        XCTAssertEqual(year.activeDays, 88)
        XCTAssertEqual(year.firsts?.firstGameTitle, "老城厢")
        XCTAssertEqual(year.persona?.evidence?["nightShare"], 0.61)
    }

    func testCrewExample() throws {
        let crew = try envelope(RecapCrew.self, """
        { "code": 200, "data": {
          "group": { "type": "CLUB", "id": 12, "name": "外滩夜行俱乐部", "memberCount": 23 },
          "week": "2026-W51", "viewerSharing": true, "sharingCount": 5,
          "totals": { "stations": 31, "stamps": 12, "distanceM": 40210, "activeDays": [true, true, false, true, false, true, true] },
          "members": [ { "memberId": 9, "nickname": "林夕", "avatar": "https://…", "stations": 9, "stamps": 4,
                         "activeDays": [true, false, false, true, false, true, true],
                         "places": ["外白渡桥", "外滩源"], "photos": [ { "kind": "ROAM_STAMP", "id": 3301 } ] } ] } }
        """)
        XCTAssertEqual(crew.group.type, .club)
        XCTAssertTrue(crew.viewerSharing)
        XCTAssertEqual(crew.totals?.distanceM, 40210)
        XCTAssertEqual(crew.members.first?.places, ["外白渡桥", "外滩源"])
    }

    func testConsentPhotoAndPurgeExamples() throws {
        let consent = try envelope(RecapFootprintConsent.self, "{ \"code\": 200, \"data\": { \"sharing\": false, \"updatedAt\": null } }")
        XCTAssertFalse(consent.sharing)
        XCTAssertNil(consent.updatedAt)

        let request = try raw(RecapFootprintConsentRequest.self, "{ \"share\": true, \"requestId\": \"uuid\" }")
        XCTAssertTrue(request.share)

        let photos = try raw(RecapPhotoChoiceRequest.self, "{ \"week\": \"2026-W51\", \"roamStampIds\": [3301, 3302] }")
        XCTAssertEqual(photos.roamStampIds, [3301, 3302])

        let purge = try envelope(RecapLocationPurge.self, "{ \"code\": 200, \"data\": { \"purgedSnapshots\": 12, \"purgedAt\": \"…\" } }")
        XCTAssertEqual(purge.purgedSnapshots, 12)
    }

    // MARK: Error codes

    /// Every errorCode named in either contract's tables or prose.
    private let contractCodes = [
        "FEATURE_OFF", "NOT_FOUND", "SET_NOT_ACTIVE", "LOCATION_REQUIRED", "ACCURACY_LOW", "TOO_FAR", "BAD_PLATE_CODE",
        "HIDDEN_NOT_ACTIVE", "NO_MERCHANT_VERSION", "BASE_REQUIRED", "ALREADY_UNLOCKED", "NOT_ELIGIBLE", "SOLD_OUT",
        "CLAIM_CLOSED", "BAD_SHOP", "ALREADY_CLAIMED_SET", "NOT_HELD", "ALREADY_GIFTED", "NOT_FRIENDS", "SELF_GIFT",
        "BAD_CODE", "CODE_EXPIRED", "WRONG_MERCHANT", "EXPIRED", "NOT_FINISHED", "BAD_PERIOD", "NOT_READY", "BAD_PHOTO",
        "TOO_MANY",
        // Service sources: request validation, sign-in and idempotency-key reuse.
        "BAD_REQUEST", "UNAUTHORIZED", "IDEM_REUSED"
    ]

    func testEveryContractCodeMapsToBilingualCopy() {
        for raw in contractCodes {
            let code = PassportRecapErrorCode(rawValue: raw)
            XCTAssertNotNil(code, raw)
            guard let code else { continue }
            let text = PassportRecapCopy.text(for: code)
            XCTAssertFalse(text.zh.isEmpty, raw)
            XCTAssertFalse(text.en.isEmpty, raw)
            XCTAssertNotEqual(text.zh, text.en, raw)
            XCTAssertNotEqual(text, PassportRecapCopy.text(for: .unknown), raw)
        }
        XCTAssertEqual(Set(PassportRecapErrorCode.allCases.map(\.rawValue)).subtracting(contractCodes), ["unknown"])
    }

    func testRejectionCarriesCodeAndContext() {
        let json = """
        { "code": 500, "msg": "进入站点 50 米内才能盖章", "errorCode": "TOO_FAR", "data": { "distanceM": 340, "radiusM": 50 } }
        """
        XCTAssertThrowsError(try envelope(PassportEarnResult.self, json)) { error in
            XCTAssertEqual(error as? PassportRecapError,
                           .rejected(.tooFar, rawCode: "TOO_FAR", context: PassportRecapRejectionContext(distanceM: 340, radiusM: 50)))
            let text = PassportRecapCopy.text(for: error as! PassportRecapError)
            XCTAssertTrue(text.zh.contains("50 米"))
            XCTAssertTrue(text.en.contains("50 m"))
        }
        XCTAssertThrowsError(try envelope(RecapYear.self, """
        { "code": 500, "msg": "年度报告还在准备中", "errorCode": "NOT_READY", "data": { "readyAt": "2026-12-27T16:00:00Z" } }
        """)) { error in
            guard case let .rejected(code, _, context)? = error as? PassportRecapError else { return XCTFail("\(error)") }
            XCTAssertEqual(code, .notReady)
            XCTAssertEqual(context?.readyAt, "2026-12-27T16:00:00Z")
        }
        XCTAssertThrowsError(try envelope(PassportMerchantCode.self, """
        { "code": 500, "msg": "商家彩色版已解锁", "errorCode": "ALREADY_UNLOCKED", "data": { "colourEarnedAt": "2026-12-14T06:00:00Z" } }
        """)) { error in
            guard case let .rejected(code, _, context)? = error as? PassportRecapError else { return XCTFail("\(error)") }
            XCTAssertEqual(code, .alreadyUnlocked)
            XCTAssertEqual(context?.colourEarnedAt, "2026-12-14T06:00:00Z")
        }
    }

    func testUnknownCodeKeepsRawAndShowsGenericCopy() {
        XCTAssertThrowsError(try envelope(PassportSetList.self, "{ \"code\": 500, \"msg\": \"x\", \"errorCode\": \"NEW_THING\" }")) { error in
            XCTAssertEqual(error as? PassportRecapError, .rejected(.unknown, rawCode: "NEW_THING", context: nil))
            XCTAssertEqual(PassportRecapCopy.text(for: error as! PassportRecapError), PassportRecapCopy.text(for: .unknown))
        }
    }

    func testUnauthorizedAndGarbageAreNotBusinessRejections() {
        XCTAssertThrowsError(try envelope(PassportSetList.self, "{ \"code\": 500, \"msg\": \"请先登录\", \"errorCode\": \"UNAUTHORIZED\" }")) {
            XCTAssertEqual($0 as? PassportRecapError, .signedOut)
        }
        XCTAssertThrowsError(try envelope(PassportSetList.self, "{}", status: 401)) { XCTAssertEqual($0 as? PassportRecapError, .signedOut) }
        XCTAssertThrowsError(try envelope(PassportSetList.self, "<html>")) { XCTAssertEqual($0 as? PassportRecapError, .outcomeUnknown) }
        XCTAssertThrowsError(try envelope(PassportSetList.self, "{ \"code\": 200, \"data\": null }")) {
            XCTAssertEqual($0 as? PassportRecapError, .outcomeUnknown)
        }
    }

    func testPersonaCopyIsBilingual() {
        for code in [RecapPersonaCode.nightWalker, .earlyBird, .stationHopper, .longHauler, .stampCollector, .explorer, .unknown] {
            let text = PassportRecapCopy.persona(code)
            XCTAssertFalse(text.zh.isEmpty)
            XCTAssertFalse(text.en.isEmpty)
        }
    }
}

// MARK: - Client: flag gating, routes, idempotent replay

final class PassportRecapClientTests: XCTestCase {
    private final class Wire: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Result<(Data, Int), Error>] = []

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard !replies.isEmpty else { throw URLError(.notConnectedToInternet) }
            return try replies.removeFirst().get()
        }

        func reply(_ json: String, status: Int = 200) { replies.append(.success((Data(json.utf8), status))) }
        func drop() { replies.append(.failure(URLError(.timedOut))) }

        func body(_ index: Int) -> [String: Any] {
            guard let data = requests[index].httpBody,
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
            return object
        }
    }

    private let earnOK = """
    { "code": 200, "data": { "already": false,
      "stamp": { "stampId": 9001, "stationId": 101, "variant": "BASE", "earnedAt": "2026-12-18T08:20:00Z", "distanceM": 12 },
      "progress": { "got": 10, "total": 12, "completed": false, "hiddenFound": false, "tier": null },
      "newlyCompleted": false, "newlyGold": false } }
    """
    private let claimOK = """
    { "code": 200, "data": { "claim": { "claimId": 501, "setId": 11, "tier": "GOLD", "itemKind": "PIN", "claimNo": 378,
      "stock": 500, "status": "HELD", "pickupCode": "739201", "holdUntil": "2027-01-01T08:20:00Z",
      "pickupMerchant": null, "gifted": false, "mine": true }, "already": false } }
    """

    private func client(_ wire: Wire, flags: Set<String> = ["passportSets", "recapStories"],
                        base: String = "https://test.example.com/api-root", token: String? = "Bearer t",
                        keys: PassportRecapKeyStoring = PassportRecapMemoryKeyStore()) throws -> PassportRecapClient {
        PassportRecapClient(configuration: try APIConfiguration(baseURL: URL(string: base)!), transport: wire,
                            flags: { LaunchFeatureFlags(enabled: flags) }, token: { token }, member: { "990001" }, keys: keys)
    }

    func testFlagKeysAreKnown() {
        for feature in PassportRecapFeature.allCases {
            XCTAssertTrue(LaunchFeatureFlags.knownKeys.contains(feature.rawValue))
        }
        let flags = try? LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"passportSets":true,"recapStories":false}}"#.utf8))
        XCTAssertEqual(flags?.isOn("passportSets"), true)
        XCTAssertEqual(flags?.isOn("recapStories"), false)
    }

    func testFlagOffSendsNothing() async throws {
        let wire = Wire()
        let passportOff = try client(wire, flags: ["recapStories"])
        do { _ = try await passportOff.sets(); XCTFail() } catch { XCTAssertEqual(error as? PassportRecapError, .notAdmitted) }
        let recapOff = try client(wire, flags: ["passportSets"])
        do { _ = try await recapOff.week(); XCTFail() } catch { XCTAssertEqual(error as? PassportRecapError, .notAdmitted) }
        XCTAssertTrue(wire.requests.isEmpty)
        let enabled = await passportOff.isEnabled(.passportSets)
        XCTAssertFalse(enabled)
    }

    func testChinaProductionIsNotAdmittedWhileBackendIsDraft() async throws {
        XCTAssertFalse(PassportRecapRoutes.productionAdmitted)
        let wire = Wire()
        let production = try client(wire, base: ReviewedMarketLaunch.chinaProductionBaseURL)
        do { _ = try await production.sets(); XCTFail() } catch { XCTAssertEqual(error as? PassportRecapError, .notAdmitted) }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    func testSignedOutSendsNothing() async throws {
        let wire = Wire()
        do { _ = try await client(wire, token: nil).myClaims(); XCTFail() } catch { XCTAssertEqual(error as? PassportRecapError, .signedOut) }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    func testRowsAreNewBackendOnlyAndOutsideThePinnedTable() {
        XCTAssertEqual(PassportRecapRoutes.rows.count, 22)
        XCTAssertEqual(Set(PassportRecapRoutes.rows.map { "\($0.method) \($0.path)" }).count, 22)
        for row in PassportRecapRoutes.rows {
            XCTAssertEqual(row.mark, .newBackendOnly)
            XCTAssertNil(ChinaReviewedRouteCapability.mark(for: row.path), row.path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(row.path), row.path)
        }
        XCTAssertEqual(PassportRecapRoutes.rows.filter(\.merchant).count, 3)
        XCTAssertEqual(PassportRecapRoutes.rows.compactMap(\.idempotencyField).sorted(), ["idemKey", "idemKey", "requestId"])
    }

    func testRequestShapes() async throws {
        let wire = Wire()
        let api = try client(wire)
        wire.reply(#"{"code":200,"data":{"items":[]}}"#)
        _ = try await api.sets(cityCode: "310100")
        wire.reply(earnOK)
        _ = try await api.earn(stationID: 101, plateCode: " YY-7Q2K ", lat: 31.22715, lng: 121.49204, coordSystem: .gcj02, accuracyM: 12)
        wire.reply(#"{"code":200,"data":{"group":{"type":"TEAM","id":3},"week":"2026-W51","viewerSharing":false,"members":[]}}"#)
        _ = try await api.crew(groupType: .team, groupID: 3, week: "2026-W51")

        XCTAssertEqual(wire.requests[0].httpMethod, "GET")
        XCTAssertEqual(wire.requests[0].url?.absoluteString, "https://test.example.com/api-root/api/passport/sets?cityCode=310100")
        XCTAssertEqual(wire.requests[0].value(forHTTPHeaderField: "Authorization"), "Bearer t")
        XCTAssertEqual(wire.requests[1].httpMethod, "POST")
        XCTAssertEqual(wire.requests[1].url?.path, "/api-root/api/passport/stamps/earn")
        let body = wire.body(1)
        XCTAssertEqual(body["plateCode"] as? String, "YY-7Q2K")
        XCTAssertEqual(body["coordSystem"] as? String, "GCJ02")
        XCTAssertEqual(body["stationId"] as? Int, 101)
        let key = try XCTUnwrap(body["idemKey"] as? String)
        XCTAssertNotNil(key.range(of: "^[A-Za-z0-9_-]{8,64}$", options: .regularExpression))
        XCTAssertEqual(wire.requests[2].url?.query, "groupType=TEAM&groupId=3&week=2026-W51")
    }

    func testEarnRetryAfterUnknownOutcomeReplaysTheSameKey() async throws {
        let wire = Wire()
        let api = try client(wire)
        func press() async throws -> PassportEarnResult {
            try await api.earn(stationID: 101, plateCode: "YY-7Q2K", lat: 31.2, lng: 121.4, coordSystem: .wgs84, accuracyM: 10)
        }
        wire.drop()
        do { _ = try await press(); XCTFail() } catch { XCTAssertEqual(error as? PassportRecapError, .outcomeUnknown) }
        wire.reply(earnOK)
        _ = try await press()
        XCTAssertEqual(wire.body(0)["idemKey"] as? String, wire.body(1)["idemKey"] as? String)

        wire.reply(earnOK)
        _ = try await press()
        XCTAssertNotEqual(wire.body(1)["idemKey"] as? String, wire.body(2)["idemKey"] as? String)
    }

    func testEarnRejectionReleasesTheKey() async throws {
        let wire = Wire()
        let api = try client(wire)
        wire.reply(#"{"code":500,"msg":"x","errorCode":"TOO_FAR","data":{"distanceM":340,"radiusM":50}}"#)
        do {
            _ = try await api.earn(stationID: 101, plateCode: "YY-7Q2K", lat: 31.2, lng: 121.4, coordSystem: .wgs84, accuracyM: nil)
            XCTFail()
        } catch {
            XCTAssertEqual((error as? PassportRecapError)?.code, .tooFar)
        }
        wire.reply(earnOK)
        _ = try await api.earn(stationID: 101, plateCode: "YY-7Q2K", lat: 31.2, lng: 121.4, coordSystem: .wgs84, accuracyM: nil)
        XCTAssertNotEqual(wire.body(0)["idemKey"] as? String, wire.body(1)["idemKey"] as? String)
    }

    func testKeysAreScopedPerStationAndSurviveAClientRebuild() async throws {
        let wire = Wire()
        let keys = PassportRecapMemoryKeyStore()
        wire.drop()
        _ = try? await client(wire, keys: keys).earn(stationID: 101, plateCode: "A", lat: 1, lng: 1, coordSystem: .wgs84, accuracyM: nil)
        wire.reply(earnOK)
        _ = try await client(wire, keys: keys).earn(stationID: 102, plateCode: "B", lat: 1, lng: 1, coordSystem: .wgs84, accuracyM: nil)
        XCTAssertNotEqual(wire.body(0)["idemKey"] as? String, wire.body(1)["idemKey"] as? String)
        wire.reply(earnOK)
        _ = try await client(wire, keys: keys).earn(stationID: 101, plateCode: "A", lat: 1, lng: 1, coordSystem: .wgs84, accuracyM: nil)
        XCTAssertEqual(wire.body(0)["idemKey"] as? String, wire.body(2)["idemKey"] as? String)
    }

    func testClaimReplayAndRepeatClaimReturnsTheSameNumber() async throws {
        let wire = Wire()
        let api = try client(wire)
        wire.drop()
        _ = try? await api.claim(setID: 11, tier: .gold, pickupMerchantID: 7)
        wire.reply(claimOK)
        let first = try await api.claim(setID: 11, tier: .gold, pickupMerchantID: 7)
        XCTAssertEqual(wire.body(0)["idemKey"] as? String, wire.body(1)["idemKey"] as? String)
        XCTAssertEqual(wire.body(1)["tier"] as? String, "GOLD")
        XCTAssertEqual(wire.body(1)["pickupMerchantId"] as? Int, 7)
        wire.reply(claimOK.replacingOccurrences(of: "\"already\": false", with: "\"already\": true"))
        let again = try await api.claim(setID: 11, tier: .gold, pickupMerchantID: 7)
        XCTAssertEqual(first.claim.claimNo, again.claim.claimNo)
        XCTAssertEqual(again.already, true)
    }

    func testConsentReplayAndOppositeChoiceDropsThePendingKey() async throws {
        let wire = Wire()
        let api = try client(wire)
        let consentOK = #"{"code":200,"data":{"sharing":true,"updatedAt":"2026-12-18T08:00:00Z"}}"#
        wire.drop()
        _ = try? await api.setFootprintConsent(share: true)
        wire.reply(consentOK)
        _ = try await api.setFootprintConsent(share: true)
        let agree = wire.body(0)["requestId"] as? String
        XCTAssertEqual(agree, wire.body(1)["requestId"] as? String)

        wire.drop()
        _ = try? await api.setFootprintConsent(share: true)
        wire.reply(#"{"code":200,"data":{"sharing":false,"updatedAt":"2026-12-18T08:01:00Z"}}"#)
        _ = try await api.setFootprintConsent(share: false)
        XCTAssertEqual(wire.body(3)["share"] as? Bool, false)
        wire.reply(consentOK)
        _ = try await api.setFootprintConsent(share: true)
        XCTAssertNotEqual(wire.body(2)["requestId"] as? String, wire.body(4)["requestId"] as? String)
    }

    func testInvalidInputSendsNothing() async throws {
        let wire = Wire()
        let api = try client(wire)
        let calls: [() async throws -> Void] = [
            { _ = try await api.set(id: 0) },
            { _ = try await api.earn(stationID: 101, plateCode: "  ", lat: 1, lng: 1, coordSystem: .wgs84, accuracyM: nil) },
            { _ = try await api.earn(stationID: 101, plateCode: "A", lat: .nan, lng: 1, coordSystem: .wgs84, accuracyM: nil) },
            { _ = try await api.claim(setID: 11, tier: .unknown, pickupMerchantID: 7) },
            { _ = try await api.choosePhotos(week: "2026-W51", roamStampIDs: Array(1...10)) },
            { _ = try await api.crew(groupType: .unknown, groupID: 1) },
            { _ = try await api.gift(claimID: 501, toMemberID: 0) },
            { _ = try await api.pickupRedeem(pickupCode: " ") }
        ]
        for call in calls {
            do { try await call(); XCTFail() } catch { XCTAssertEqual(error as? PassportRecapError, .invalidRequest) }
        }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    func testEveryClientCallHitsARow() async throws {
        let wire = Wire()
        let api = try client(wire)
        let calls: [() async throws -> Void] = [
            { _ = try await api.sets() }, { _ = try await api.set(id: 11) },
            { _ = try await api.earn(stationID: 1, plateCode: "A", lat: 1, lng: 1, coordSystem: .bd09, accuracyM: nil) },
            { _ = try await api.merchantCode(stationID: 1) }, { _ = try await api.rewards(setID: 11) },
            { _ = try await api.claim(setID: 11, tier: .white, pickupMerchantID: 7) }, { _ = try await api.myClaims() },
            { _ = try await api.changeShop(claimID: 1, pickupMerchantID: 9) }, { _ = try await api.forfeit(claimID: 1) },
            { _ = try await api.gift(claimID: 1, toMemberID: 88) }, { _ = try await api.colourUnlock(code: "CYP1-x") },
            { _ = try await api.pickupLookup(pickupCode: "739201") }, { _ = try await api.pickupRedeem(pickupCode: "739201") },
            { _ = try await api.game(routeSessionID: 7001) }, { _ = try await api.games(limit: 20) },
            { _ = try await api.week("2026-W51") }, { _ = try await api.choosePhotos(week: "2026-W51", roamStampIDs: [3301]) },
            { _ = try await api.crew(groupType: .club, groupID: 12) }, { _ = try await api.footprintConsent() },
            { _ = try await api.setFootprintConsent(share: true) }, { _ = try await api.deleteLocationHistory() },
            { _ = try await api.year(2026) }
        ]
        for call in calls {
            wire.reply(#"{"code":500,"msg":"off","errorCode":"FEATURE_OFF"}"#)
            do { try await call(); XCTFail() } catch { XCTAssertEqual((error as? PassportRecapError)?.code, .featureOff) }
        }
        let hit = Set(wire.requests.compactMap { request -> String? in
            guard let path = request.url?.path.replacingOccurrences(of: "/api-root", with: ""),
                  let row = PassportRecapRoutes.row(method: request.httpMethod ?? "", path: path) else { return nil }
            return "\(row.method) \(row.path)"
        })
        XCTAssertEqual(wire.requests.count, PassportRecapRoutes.rows.count)
        XCTAssertEqual(hit.count, PassportRecapRoutes.rows.count)
    }
}

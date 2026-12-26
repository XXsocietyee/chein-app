import XCTest
import SwiftUI
import CoreLocation
@testable import Questify

/// xfer-20261207 wave 2: 圣诞寻树 entry data (bundled catalogue, map datum, 继续, 领取码 issuing), the 末世 climate
/// override, per-look chapter gates, the souvenir card turn, walk mode rules, kind badges, the 每一站 recap and
/// the OSS art helpers.
@MainActor final class XferWave2XmasEntryTests: XCTestCase {
    /// Topic ids name a ticket, so a route may only carry the topic of its own area as it is sold now.
    func testBundledCatalogueOpensOnlyTopicsOfItsOwnCity() throws {
        let catalog = try XCTUnwrap(XmasHuntCatalogSource.bundled(Bundle(for: Self.self)) ?? XmasHuntCatalogSource.bundled())
        XCTAssertFalse(XmasHuntTopics.isOld(catalog))
        XCTAssertEqual(Set(catalog.topicIDs), Set((0...16).map { 9_920_001 + $0 * 100 }))
        XCTAssertEqual(catalog.route(topicID: 9_920_101).map { $0.city.trees(of: $0.route).map(\.shortName) }, ["大馆", "中环街市到IFC一带", "皇后像广场"])
        XCTAssertEqual(Set(catalog.topicIDs).count, catalog.topicIDs.count)
        XCTAssertTrue(XmasHuntTopics.all.isSuperset(of: catalog.topicIDs))
        let cities: [String: ClosedRange<Int>] = ["hk": 9_920_101...9_920_401, "mo": 9_920_501...9_920_701, "bj": 9_920_801...9_920_801,
                                                  "sz": 9_920_901...9_921_001, "gz": 9_921_101...9_921_101, "cd": 9_921_201...9_921_201,
                                                  "qd": 9_921_301...9_921_301, "tj": 9_921_401...9_921_401, "xa": 9_921_501...9_921_501]
        for city in catalog.cities {
            for topic in city.routes.compactMap(\.topicId) {
                XCTAssertTrue(city.id == "sh" ? [9_920_001, 9_921_601].contains(topic) : cities[city.id]?.contains(topic) == true, "\(city.id) \(topic)")
            }
        }
        for city in catalog.cities {
            for route in city.routes {
                XCTAssertEqual(city.trees(of: route).count, route.stops.count, route.id)
                XCTAssertGreaterThan(route.line(in: city).count, 1, route.id)
            }
        }
        XCTAssertEqual(catalog.route(topicID: 9_920_001)?.city.id, "sh")
    }

    func testOnlyTheOldNumberingIsCorrected() {
        func catalog(_ rows: [(String, String, Int)]) -> XmasHuntCatalog {
            XmasHuntCatalog(cities: rows.map { city, route, topic in
                XmasCity(id: city, name: city, trees: [], routes: [
                    XmasRoute(id: route, name: route, km: 1, mins: 1, start: .init(name: "", lat: 0, lng: 0), stops: [], topicId: topic)
                ])
            })
        }
        let old = XmasHuntTopics.current(catalog([("sh", "sh-b", 9_920_101), ("hk", "hk-a", 9_920_401), ("hrb", "hrb-a", 9_921_201)]))
        XCTAssertEqual(old.cities.map { $0.routes[0].topicId }, [nil, 9_920_101, nil])
        let new = catalog([("hk", "hk-a", 9_920_101), ("cd", "cd-f", 9_921_201)])
        XCTAssertEqual(XmasHuntTopics.current(new), new)
        XCTAssertEqual(XmasHuntTopics.all.count, 17)
        XCTAssertTrue(XmasHuntTopics.all.isSuperset(of: XmasHuntTopics.ofOldRoute.values))
    }

    /// WGS-84 → GCJ-02 for the mainland (Apple Maps draws GCJ-02 there); Hong Kong / Macau and GCJ catalogues stay.
    func testMainlandWGSIsProjectedToGCJForDisplay() {
        // Shanghai People's Square: the GCJ-02 offset is about +0.0020 lng / -0.0020 lat (a few hundred metres).
        let shanghai = XmasMapDatum.display(latitude: 31.2304, longitude: 121.4737, cityID: "sh")
        XCTAssertEqual(shanghai.longitude - 121.4737, 0.0045, accuracy: 0.0015)
        XCTAssertEqual(shanghai.latitude - 31.2304, -0.0020, accuracy: 0.0015)
        let moved = XmasRouteFacts.meters(shanghai, CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737))
        XCTAssertGreaterThan(moved, 300)
        XCTAssertLessThan(moved, 700)

        let hongKong = XmasMapDatum.display(latitude: 22.2819, longitude: 114.1582, cityID: "hk")
        XCTAssertEqual(hongKong.latitude, 22.2819)
        XCTAssertEqual(hongKong.longitude, 114.1582)

        let wgs = XmasHuntCatalog(datum: nil, cities: [XmasCity(id: "sh", name: "上海", trees: [
            XmasTree(id: "t", name: "树", lat: 31.2304, lng: 121.4737)
        ], routes: [XmasRoute(id: "r", name: "R", km: 1, mins: 10, start: .init(name: "s", lat: 31.2304, lng: 121.4737),
                              stops: ["t"], path: [[121.4737, 31.2304], [121.4740, 31.2310]], topicId: 1)])])
        let shown = XmasMapDatum.forDisplay(wgs)
        XCTAssertEqual(shown.datum, "gcj02")
        XCTAssertEqual(shown.cities[0].trees[0].lng, shanghai.longitude, accuracy: 1e-9)
        XCTAssertEqual(shown.cities[0].routes[0].start.lat, shanghai.latitude, accuracy: 1e-9)
        XCTAssertEqual(shown.cities[0].routes[0].path?[0][0] ?? 0, shanghai.longitude, accuracy: 1e-9)
        // Already in display datum: untouched.
        XCTAssertEqual(XmasMapDatum.forDisplay(shown), shown)
    }

    func testResumeStoreIsPerAccountAndRemembersDone() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "xfer-wave2-resume"))
        defaults.removePersistentDomain(forName: "xfer-wave2-resume")
        let store = XmasResumeStore(account: "7", defaults: defaults)
        XCTAssertNil(store.read())
        store.note(topicID: 9_920_001)
        store.note(topicID: 9_920_001, chapter: "第二节")
        store.note(topicID: 9_920_001, done: true)
        store.note(topicID: 9_920_001)
        let record = try XCTUnwrap(store.read())
        XCTAssertEqual(record.chapter, "第二节")
        XCTAssertTrue(record.done)
        XCTAssertNil(XmasResumeStore(account: "8", defaults: defaults).read())
        store.note(topicID: 9_920_101)
        XCTAssertEqual(store.read()?.topicID, 9_920_101)
        XCTAssertEqual(store.read()?.done, false)
        let catalog = XmasHuntCatalogSource.bundled(Bundle(for: Self.self)) ?? XmasHuntCatalogSource.bundled()
        XCTAssertEqual(store.row(in: catalog)?.city, "香港")
    }

    private struct Issuer: XmasCardIssuing {
        let code: String
        func claimCode(routeSessionID: Int) async throws -> String { code }
    }
    private struct Offline: XmasCardIssuing {
        func claimCode(routeSessionID: Int) async throws -> String { throw URLError(.notConnectedToInternet) }
    }

    func testClaimCodeComesFromTheServerElseLocal() async {
        let server = await XmasCardIssue.serial(routeSessionID: 4242, issuer: Issuer(code: "F3K-HM3X-9PZA"))
        XCTAssertTrue(server.verified)
        XCTAssertEqual(server.serial.code, "F3K-HM3X-9PZA")
        XCTAssertTrue(server.serial.number.hasPrefix("No."))
        let malformed = await XmasCardIssue.serial(routeSessionID: 4242, issuer: Issuer(code: "no-0O1I"))
        XCTAssertFalse(malformed.verified)
        XCTAssertTrue(XmasCardSerial.isValidCode(malformed.serial.code))
        let offline = await XmasCardIssue.serial(routeSessionID: 4242, issuer: Offline())
        XCTAssertFalse(offline.verified)
        let noRun = await XmasCardIssue.serial(routeSessionID: nil, issuer: Issuer(code: "F3K-HM3X-9PZA"))
        XCTAssertFalse(noRun.verified)
    }

    /// Backend lane contract (chengyin xfer/backend, design notes A2).
    func testClaimContractParsesTheAjaxResult() throws {
        XCTAssertEqual(XmasCardClaimContract.path, "api/xmas-card/claim-code")
        XCTAssertEqual(XmasCardClaimContract.form(routeSessionID: 4242), ["routeSessionId": "4242"])
        let ok = #"{"code":200,"msg":"操作成功","data":{"code":"F3K-HM3X-9PZA","topicId":9920001,"city":"上海","redeemed":false,"redeemedAt":null,"routeSessionId":4242}}"#
        XCTAssertEqual(try XmasCardClaimContract.parse(Data(ok.utf8)), .init(code: "F3K-HM3X-9PZA", topicID: 9_920_001, redeemed: false))
        let refused = #"{"code":500,"msg":"走完全程后才有领取码"}"#
        XCTAssertThrowsError(try XmasCardClaimContract.parse(Data(refused.utf8))) { error in
            XCTAssertEqual(error as? XmasCardClaimContract.Failure, .rejected("走完全程后才有领取码"))
        }
        XCTAssertTrue(XmasCardClaimContract.isServerCode("ABCD-EFGH"))
        XCTAssertFalse(XmasCardClaimContract.isServerCode("ABCDEFGH"))
        XCTAssertFalse(XmasCardClaimContract.isServerCode("AB0D-EFGH"))
    }
}

@MainActor final class XferWave2LookTests: XCTestCase {
    /// Wave-2 default: the 末世 palette only suggests the weather; an author's climate wins.
    func testAuthoredClimateWinsOverThePaletteSky() throws {
        let snowSky = try XCTUnwrap(CYThemeLook(style: "SURVIVAL", palette: "BLUE", climate: "SAND", volatility: nil))
        XCTAssertEqual(snowSky.sky, .snow)
        XCTAssertEqual(snowSky.weatherScene?.story, snowSky.storyClimate)
        XCTAssertEqual(snowSky.weatherScene?.story?.kind, StoryClimate(style: "SURVIVAL", climate: "SAND", volatility: nil)?.kind)
        let fog = try XCTUnwrap(CYThemeLook(style: "SURVIVAL", palette: "YELLOW", climate: "fog", volatility: nil))
        XCTAssertEqual(fog.weatherScene?.kind, .fog)
        let snow = try XCTUnwrap(CYThemeLook(style: "SURVIVAL", palette: "RED", climate: "SNOW", volatility: nil))
        XCTAssertEqual(snow.weatherScene?.kind, .snow)
        // No climate, or an unknown one: the palette's sky.
        XCTAssertEqual(CYThemeLook(style: "SURVIVAL", palette: "BLUE")?.weatherScene?.kind, .snow)
        XCTAssertEqual(CYThemeLook(style: "SURVIVAL", palette: "WHITE", climate: "HAIL", volatility: nil)?.weatherScene?.kind, .fog)
    }

    func testCityStyleIsLabelledCity() {
        XCTAssertEqual(appLocalized("mpd.look.style.cyber", locale: Locale(identifier: "zh-Hans")), "城市")
    }

    func testGateVariantPerLook() {
        XCTAssertEqual(CYChapterGateVariant.variant(for: nil), .dots)
        XCTAssertEqual(CYChapterGateVariant.variant(for: CYThemeLook(style: .stardust)), .pyramid)
        XCTAssertEqual(CYChapterGateVariant.variant(for: CYThemeLook(style: .stardust, palette: .xmas)), .knit)
        XCTAssertEqual(CYChapterGateVariant.variant(for: CYThemeLook(style: .cyber, palette: .white)), .board)
        XCTAssertEqual(CYChapterGateVariant.variant(for: CYThemeLook(style: .paper, palette: .red)), .brush)
        XCTAssertEqual(CYChapterGateVariant.variant(for: CYThemeLook(style: .survival, palette: .blue)), .fog)
    }

    func testChineseChapterNumerals() {
        XCTAssertEqual(CYChineseNumeral.text(1), "一")
        XCTAssertEqual(CYChineseNumeral.text(10), "十")
        XCTAssertEqual(CYChineseNumeral.text(12), "十二")
        XCTAssertEqual(CYChineseNumeral.text(20), "二十")
        XCTAssertEqual(CYChineseNumeral.text(35), "三十五")
    }

    func testBoardFontDrawsTwoDigitsOnFiveBySeven() {
        let cells = CYGateBoardFont.cells(3)
        XCTAssertEqual(cells.count, 70)
        // "0" then "3": the first digit's top row is .###.
        XCTAssertEqual(cells.prefix(5).map(\.on), [false, true, true, true, false])
        XCTAssertEqual(cells.filter(\.on).count, CYGateBoardFont.glyphs["0"]!.filter { $0 == "1" }.count + CYGateBoardFont.glyphs["3"]!.filter { $0 == "1" }.count)
        XCTAssertEqual(cells.map(\.column).max(), 10)
        XCTAssertEqual(CYGateBoardFont.cells(123).count, 70)
    }

    func testSouvenirCardSettlesOnTheNearerFace() {
        XCTAssertEqual(CYSouvenirCardTurn.settle(from: 60, velocity: 0), 0)
        XCTAssertEqual(CYSouvenirCardTurn.settle(from: 100, velocity: 0), 180)
        XCTAssertEqual(CYSouvenirCardTurn.settle(from: 60, velocity: 400), 180)
        XCTAssertEqual(CYSouvenirCardTurn.settle(from: 200, velocity: -800), 0)
        XCTAssertFalse(CYSouvenirCardTurn(angle: 0).showsBack)
        XCTAssertTrue(CYSouvenirCardTurn(angle: 180).showsBack)
        XCTAssertTrue(CYSouvenirCardTurn(angle: -180).showsBack)
        XCTAssertFalse(CYSouvenirCardTurn(angle: 360).showsBack)
    }
}

@MainActor final class XferWave2PlayTests: XCTestCase {
    func testWalkModeRules() {
        XCTAssertNil(PlayWalkMode.minutes(nil))
        XCTAssertEqual(PlayWalkMode.minutes(10), 1)
        XCTAssertEqual(PlayWalkMode.minutes(800), 10)
        XCTAssertEqual(PlayWalkMode.minutes(801), 11)
        XCTAssertTrue(PlayWalkMode.shouldPing(stopID: 1, distance: 25, pinged: []))
        XCTAssertFalse(PlayWalkMode.shouldPing(stopID: 1, distance: 25, pinged: [1]))
        XCTAssertFalse(PlayWalkMode.shouldPing(stopID: 1, distance: 31, pinged: []))
        XCTAssertFalse(PlayWalkMode.shouldPing(stopID: 1, distance: nil, pinged: []))
        XCTAssertEqual(PlayWalkMode.progress(done: 3, total: 6), 0.5)
        XCTAssertEqual(PlayWalkMode.progress(done: 3, total: 0), 0)
    }

    func testKindBadgesFollowTheSixPrototypeKinds() {
        XCTAssertEqual(PlayKitKindBadge.badge(for: .qa), .qa)
        XCTAssertEqual(PlayKitKindBadge.badge(for: .qa, mode: "SHOT"), .challenge)
        XCTAssertEqual(PlayKitKindBadge.badge(for: .musicCorner), .qa)
        XCTAssertEqual(PlayKitKindBadge.badge(for: .sort), .reason)
        XCTAssertEqual(PlayKitKindBadge.badge(for: .photoCheck), .challenge)
        XCTAssertEqual(PlayKitKindBadge.badge(for: .diceRoll), .luck)
        XCTAssertEqual(PlayKitKindBadge.badge(for: .scan), .scan)
        XCTAssertEqual(PlayKitKindBadge.badge(for: .bingo), .play)
        for badge in PlayKitKindBadge.allCases {
            XCTAssertNotEqual(appLocalized(String.LocalizationValue("playkit.badge." + badge.rawValue), locale: Locale(identifier: "zh-Hans")),
                              "playkit.badge." + badge.rawValue)
        }
    }

    func testStopRecapRowsFollowTheRun() throws {
        let raw: [String: Any] = ["topicId": 71, "mode": 1, "registered": true, "playable": true, "nodes": [
            ["nodeId": 1, "name": "钟楼", "done": true, "completionMode": "SOLVED", "puzzleScore": 90, "arrived": true, "locked": false],
            ["nodeId": 2, "name": "老街", "done": true, "completionMode": "REVEALED", "arrived": true, "locked": false],
            ["nodeId": 3, "name": " ", "done": false, "arrived": false, "locked": false],
        ]]
        let data = try JSONSerialization.data(withJSONObject: raw)
        let snapshot = try PlaySnapshot(scope: .topic(71), result: JSONDecoder().decode(PlayNodesResult.self, from: data))
        let rows = CYStopRecap.rows(snapshot, unnamed: "—")
        XCTAssertEqual(rows.map(\.outcome), [.solved, .revealed, .open])
        XCTAssertEqual(rows.first?.score, 90)
        XCTAssertEqual(rows.last?.name, "—")
    }

    func testArtURLs() {
        XCTAssertEqual(PlayXferArt.item(named: "桂花糕")?.lastPathComponent, "cake.png")
        XCTAssertEqual(PlayXferArt.item(named: "一张旧车票")?.lastPathComponent, "ticket.png")
        XCTAssertNil(PlayXferArt.item(named: "钥匙"))
        XCTAssertEqual(PlayXferArt.pet(topicID: 9_913_301, happy: true).lastPathComponent, "postman-happy.png")
        XCTAssertEqual(PlayXferArt.pet(topicID: nil, happy: false).lastPathComponent, "cat-idle.png")
        XCTAssertTrue(PlayXferArt.base.hasPrefix("https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261207/"))
    }

    func testWaveformIsStableAndTimeReads() {
        XCTAssertEqual(CYMusicWaveform.heights(seed: "a", count: 8), CYMusicWaveform.heights(seed: "a", count: 8))
        XCTAssertNotEqual(CYMusicWaveform.heights(seed: "a", count: 8), CYMusicWaveform.heights(seed: "b", count: 8))
        XCTAssertTrue(CYMusicWaveform.heights(seed: "x", count: 36).allSatisfy { (0.25...1).contains($0) })
        XCTAssertEqual(CYMusicWaveform.timeText(75.9), "1:15")
        XCTAssertEqual(CYMusicWaveform.timeText(0), "0:00")
    }
}

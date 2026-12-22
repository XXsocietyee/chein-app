import CryptoKit
import XCTest
import SwiftUI
import CoreLocation
@testable import Questify

/// xfer-20261207 (owner decisions 1 and 4): the prototype palettes, the 圣诞 look (STARDUST + XMAS), the 末世 sky
/// mapping, and every text pair at WCAG 4.5:1.
@MainActor final class CYThemeLookPaletteTests: XCTestCase {
    private var allLooks: [CYThemeLook] {
        CYThemeLook.Style.allCases.flatMap { style in
            CYThemeLook.Palette.allCases.compactMap { palette in
                palette == .xmas && style != .stardust ? nil : CYThemeLook(style: style, palette: palette)
            }
        }
    }

    func testEveryTextPairReadsAtFourAndAHalf() {
        XCTAssertEqual(allLooks.count, 21)
        for look in allLooks {
            let c = look.colors
            let name = "\(look.style.rawValue)/\(look.palette.rawValue)"
            let pairs: [(String, CYRGB, CYRGB)] = [
                ("ink/bg", c.ink, c.bg), ("mute/bg", c.mute, c.bg), ("ink/card", c.ink, c.card), ("ink/pop", c.ink, c.pop),
                ("mute/card", c.mute, c.card), ("ink/ctl", c.ink, c.ctl), ("dim/bg", c.dim, c.bg),
                ("link/bg", c.readableAccent, c.bg),
            ]
            for (label, fg, bg) in pairs {
                XCTAssertGreaterThanOrEqual(fg.contrastRatio(against: bg), CYThemeLookColors.minimumTextContrast, "\(name) \(label)")
            }
        }
    }

    func testStoryTextReadsOnEachPaperTexture() {
        for palette in CYThemeLook.Palette.allCases where palette != .xmas {
            let look = CYThemeLook(style: .paper, palette: palette)
            let paper = CYPaperTexture.spec(try! XCTUnwrap(look.paper)).base
            XCTAssertGreaterThanOrEqual(look.colors.ink.contrastRatio(against: paper), 7, "paper \(palette)")
        }
    }

    func testPrototypePaletteValues() {
        let kraft = CYThemeLook(style: .paper, palette: .blue).colors
        XCTAssertEqual(kraft.bg, CYRGB(hex: 0xB08C62))
        XCTAssertEqual(kraft.ink, CYRGB(hex: 0x2A1E12))
        let fog = CYThemeLook(style: .survival, palette: .white).colors
        XCTAssertEqual(fog.mute, CYRGB(hex: 0x3B4753))
        let dawn = CYThemeLook(style: .cyber, palette: .red).colors
        XCTAssertEqual(dawn.bg, CYRGB(hex: 0x2A2442))
        XCTAssertEqual(dawn.a, CYRGB(hex: 0xFF9E7A))
        XCTAssertEqual(CYThemeLook(style: .stardust, palette: .white).colors.mute, CYRGB(hex: 0x515764)) // r17-L25 / L32: the mini-program look-tokens value (WCAG AA)
        // A mark-only accent never becomes link text: 牛皮纸 seal red falls back to the ink.
        XCTAssertEqual(kraft.readableAccent, kraft.ink)
        XCTAssertEqual(dawn.readableAccent, dawn.a)
    }

    func testXmasIsStardustOnly() throws {
        let xmas = CYThemeLook(style: .stardust, palette: .xmas)
        XCTAssertTrue(xmas.isXmas)
        XCTAssertEqual(xmas.colors.bg, CYRGB(hex: 0x1A2550))
        XCTAssertEqual(xmas.colorScheme, .dark)
        XCTAssertEqual(CYThemeLook(style: .paper, palette: .xmas).palette, .black)
        let tokens = try XCTUnwrap(PlayThemeLookTokens(style: "STARDUST", palette: "xmas", neon: nil))
        XCTAssertEqual(tokens.palette, "XMAS")
        XCTAssertTrue(try XCTUnwrap(CYThemeLook(tokens: tokens)).isXmas)
        let paper = try XCTUnwrap(CYThemeLook(tokens: try XCTUnwrap(PlayThemeLookTokens(style: "PAPER", palette: "XMAS", neon: nil))))
        XCTAssertEqual(paper.palette, .black)
        XCTAssertFalse(paper.isXmas)
        XCTAssertEqual(xmas.weatherScene?.kind, .snow)
    }

    func testPaletteMeaningsPerLook() {
        XCTAssertEqual(CYThemeLook(style: .paper, palette: .red).paper, .ruled)
        XCTAssertEqual(CYThemeLook(style: .paper, palette: .white).paper, .xuan)
        XCTAssertEqual(CYThemeLook(style: .survival, palette: .blue).sky, .snow)
        XCTAssertEqual(CYThemeLook(style: .survival, palette: .yellow).sky, .clear)
        XCTAssertEqual(CYThemeLook(style: .cyber, palette: .yellow).dayTime, .dusk)
        XCTAssertNil(CYThemeLook(style: .stardust).sky)
        XCTAssertEqual(CYThemeLook.paletteTitleKeyName(style: .paper, palette: .yellow), "mpd.look.palette.paper.yellow")
        XCTAssertEqual(CYThemeLook.paletteTitleKeyName(style: .stardust, palette: .black), "mpd.look.palette.default")
    }

    func testSurvivalSkyDrivesTheWeather() throws {
        XCTAssertEqual(CYThemeLook(style: .survival, palette: .blue).weatherScene?.kind, .snow)
        XCTAssertEqual(CYThemeLook(style: .survival, palette: .white).weatherScene?.kind, .fog)
        XCTAssertNotNil(CYThemeLook(style: .survival, palette: .black).weatherScene?.story)
        XCTAssertNil(CYThemeLook(style: .cyber, palette: .black).weatherScene)
        // No palette set: the author's params.climate stays.
        let unset = try XCTUnwrap(CYThemeLook(style: "SURVIVAL", palette: nil, climate: "SAND", volatility: "CALM"))
        XCTAssertEqual(unset.weatherScene?.story, unset.storyClimate)
    }

    func testPopSurfaceKindsHaveNoOutlineForms() {
        XCTAssertEqual(CYDSSurface(look: CYThemeLook(style: .survival)).popKind, .survivalFrost)
        XCTAssertEqual(CYDSSurface(look: CYThemeLook(style: .cyber)).popKind, .transitCard)
        XCTAssertEqual(CYDSSurface(look: CYThemeLook(style: .stardust, palette: .xmas)).popKind, .stardustGlass)
    }
}

/// 圣诞寻树 client logic: serial / 领取码, card layout, card store, route facts.
@MainActor final class XmasHuntLogicTests: XCTestCase {
    private struct Fixed: RandomNumberGenerator {
        var values: [UInt64]
        mutating func next() -> UInt64 { values.isEmpty ? 0 : values.removeFirst() }
    }

    func testSerialIsDeterministicAndWellFormed() {
        var a = Fixed(values: [0x1234_5678_9ABC_DEF0, 0x0FED_CBA9_8765_4321, 7, 8])
        var b = Fixed(values: [0x1234_5678_9ABC_DEF0, 0x0FED_CBA9_8765_4321, 7, 8])
        let first = XmasCardSerial.make(using: &a)
        XCTAssertEqual(first, XmasCardSerial.make(using: &b))
        XCTAssertTrue(first.number.hasPrefix("No."))
        let number = Int(first.number.dropFirst(3))!
        XCTAssertTrue((10_000...99_999).contains(number))
        XCTAssertTrue(XmasCardSerial.isValidCode(first.code), first.code)
        for _ in 0..<200 {
            let serial = XmasCardSerial.make()
            XCTAssertTrue(XmasCardSerial.isValidCode(serial.code), serial.code)
            XCTAssertFalse(serial.code.contains { "IO01".contains($0) })
        }
    }

    func testCodeValidation() {
        XCTAssertTrue(XmasCardSerial.isValidCode("K7QD-3MZP"))
        XCTAssertFalse(XmasCardSerial.isValidCode("K7QD3MZP"))
        XCTAssertFalse(XmasCardSerial.isValidCode("K7QO-3MZP"))
        XCTAssertFalse(XmasCardSerial.isValidCode("K7Q-D3MZP"))
    }

    func testCardRows() {
        XCTAssertEqual(XmasCardLayout.rows(0), [])
        XCTAssertEqual(XmasCardLayout.rows(1), [1])
        XCTAssertEqual(XmasCardLayout.rows(4), [2, 2])
        XCTAssertEqual(XmasCardLayout.rows(5), [2, 3])
        XCTAssertEqual(XmasCardLayout.rows(7), [3, 3, 1])
        for n in 0...12 { XCTAssertEqual(XmasCardLayout.rows(n).reduce(0, +), n) }
    }

    func testStoreIsPerAccountNewestFirstAndDeduplicated() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "xmas-test-\(UUID().uuidString)"))
        let mine = XmasCardStore(account: "42", defaults: defaults)
        let other = XmasCardStore(account: "7", defaults: defaults)
        func card(_ n: Int) -> XmasCardRecord {
            XmasCardRecord(serial: XmasCardSerial(number: "No.\(10_000 + n)", code: "AAAA-BBBB"), city: "c", route: "r",
                           date: "2026.12.24", ending: nil, tiles: [], prize: "p")
        }
        mine.add(card(1)); mine.add(card(2)); mine.add(card(1))
        XCTAssertEqual(mine.all().map(\.serial.number), ["No.10001", "No.10002"])
        XCTAssertTrue(other.all().isEmpty)
        for n in 0..<50 { mine.add(card(100 + n)) }
        XCTAssertEqual(mine.all().count, XmasCardStore.limit)
        XCTAssertEqual(XmasCardRecord.dateText(Date(timeIntervalSince1970: 1_798_070_400)).count, 10)
    }

    func testRouteFactsAndRestHints() {
        let city = XmasHuntFixtures.city
        let route = city.routes[0]
        XCTAssertEqual(city.trees(of: route).count, 5)
        XCTAssertEqual(XmasRouteFacts.paidTrees(city: city, route: route).map(\.id), ["demo-4"])
        let hints = XmasRouteFacts.restHints(city: city, route: route)
        XCTAssertFalse(hints.isEmpty)
        XCTAssertTrue(hints.allSatisfy { Double($0.meters) > XmasRouteFacts.longStretch })
        XCTAssertEqual(route.line(in: city).count, 6)
        XCTAssertEqual(XmasRouteStyle.letter(at: 2), "C")
        let zh = Locale(identifier: "zh-Hans"), en = Locale(identifier: "en_US")
        XCTAssertEqual(XmasRouteStyle.duration(minutes: 99, locale: zh), "1.5 小时")
        XCTAssertEqual(XmasRouteStyle.duration(minutes: 120, locale: zh), "2 小时")
        XCTAssertEqual(XmasRouteStyle.duration(minutes: 45, locale: zh), "45 分钟")
        XCTAssertEqual(XmasRouteStyle.duration(minutes: 99, locale: en), "1.5 hr")
        XCTAssertEqual(XmasRouteStyle.duration(minutes: 45, locale: en), "45 min")
        // The row line: Chinese keeps 公里, US English reads miles; paid stops are counted.
        XCTAssertTrue(XmasRouteStyle.summary(city: city, route: route, locale: zh).hasPrefix("走路 "))
        XCTAssertTrue(XmasRouteStyle.summary(city: city, route: route, locale: zh).contains("5 棵树"))
        XCTAssertTrue(XmasRouteStyle.summary(city: city, route: route, locale: en).contains("5 trees"))
        XCTAssertTrue(XmasRouteStyle.summary(city: city, route: route, locale: en).hasSuffix("1 paid stop"))
    }

    func testNearestRouteTap() {
        let a = [CLLocationCoordinate2D(latitude: 0, longitude: 0), CLLocationCoordinate2D(latitude: 0, longitude: 1)]
        let b = [CLLocationCoordinate2D(latitude: 1, longitude: 0), CLLocationCoordinate2D(latitude: 1, longitude: 1)]
        let project: (CLLocationCoordinate2D) -> CGPoint? = { CGPoint(x: $0.longitude * 100, y: $0.latitude * 100) }
        XCTAssertEqual(PlayXmasRoutePicker.nearestRoute(to: CGPoint(x: 50, y: 95), routes: [a, b], slop: 16, project: project), 1)
        XCTAssertEqual(PlayXmasRoutePicker.nearestRoute(to: CGPoint(x: 50, y: 4), routes: [a, b], slop: 16, project: project), 0)
        XCTAssertNil(PlayXmasRoutePicker.nearestRoute(to: CGPoint(x: 50, y: 50), routes: [a, b], slop: 16, project: project))
    }

    func testCatalogDecodes() throws {
        let json = #"{"cities":[{"id":"sh","name":"上海","trees":[{"id":"t","name":"树 · 地点","lat":31.2,"lng":121.4,"kind":"mall"}],"routes":[{"id":"sh-a","name":"A","km":4,"mins":99,"start":{"name":"s","lat":31.2,"lng":121.4},"stops":["t"],"topicId":12}]}]}"#
        let catalog = try XmasHuntCatalog.decode(Data(json.utf8))
        XCTAssertEqual(catalog.cities.first?.routes.first?.topicId, 12)
        XCTAssertEqual(catalog.cities.first?.trees.first?.shortName, "树")
        XCTAssertTrue(catalog.cities.first?.trees.first?.isRestPlace == true)
    }

    // cloud-1209 xmas-en: the `en` overlays decode, English is picked under an English app locale, Chinese stays
    // under zh-Hans and wherever an overlay is missing.
    func testCatalogEnglishOverlay() throws {
        let zh = Locale(identifier: "zh-Hans"), en = Locale(identifier: "en_US")
        let plain = #"{"cities":[{"id":"sh","name":"上海","blurb":"江边","trees":[{"id":"t","name":"恒隆广场","lat":31.2,"lng":121.4,"kind":"landmark"}],"routes":[{"id":"sh-a","name":"南京西路","km":4,"mins":99,"fit":"室内多","start":{"name":"张园","lat":31.2,"lng":121.4,"how":"地铁"},"stops":["t"],"topicId":12}]}]}"#
        let withoutEN = try XmasHuntCatalog.decode(Data(plain.utf8))
        XCTAssertNil(withoutEN.cities[0].en)
        XCTAssertEqual(withoutEN.localized(for: en).cities[0].name, "上海")
        XCTAssertEqual(withoutEN.localized(for: en).cities[0].routes[0].start.name, "张园")

        let json = #"{"en":{"credit":"Adapted from Dickens."},"credit":"改编自狄更斯。","cities":[{"id":"sh","name":"上海","blurb":"江边","bestTime":"16:00 出发","en":{"name":"Shanghai","blurb":"By the river"},"trees":[{"id":"t","name":"恒隆广场","lat":31.2,"lng":121.4,"kind":"landmark","address":"南京西路1266号","en":{"name":"Plaza 66","address":"1266 West Nanjing Road"}}],"routes":[{"id":"sh-a","name":"南京西路","km":4,"mins":99,"fit":"室内多","start":{"name":"张园","lat":31.2,"lng":121.4,"how":"地铁","en":{"name":"Zhangyuan","how":"Metro"}},"stops":["t"],"topicId":12,"en":{"name":"West Nanjing Road","fit":"Lots indoors"}}]}]}"#
        let catalog = try XmasHuntCatalog.decode(Data(json.utf8))
        XCTAssertEqual(catalog.cities[0].en?.name, "Shanghai")
        XCTAssertEqual(catalog.cities[0].name, "上海")

        let english = catalog.localized(for: en)
        let city = english.cities[0], tree = city.trees[0], route = city.routes[0]
        XCTAssertEqual(english.credit, "Adapted from Dickens.")
        XCTAssertEqual(city.name, "Shanghai")
        XCTAssertEqual(city.blurb, "By the river")
        XCTAssertEqual(city.bestTime, "16:00 出发", "a missing overlay field falls back to Chinese")
        XCTAssertEqual(tree.name, "Plaza 66")
        XCTAssertEqual(tree.address, "1266 West Nanjing Road")
        XCTAssertTrue(tree.isRestPlace, "the rest-word lookup still reads the Chinese name")
        XCTAssertEqual(route.name, "West Nanjing Road")
        XCTAssertEqual(route.fit, "Lots indoors")
        XCTAssertEqual(route.start.name, "Zhangyuan")
        XCTAssertEqual(route.start.how, "Metro")
        XCTAssertEqual(city.localized(for: en), city, "localizing twice changes nothing")
        XCTAssertEqual(english.route(topicID: 12)?.route.name, "West Nanjing Road")

        XCTAssertEqual(catalog.localized(for: zh), catalog)
        XCTAssertEqual(catalog.localized(for: zh).cities[0].trees[0].name, "恒隆广场")

        // The projection to display coordinates keeps the overlays.
        let wgs = XmasMapDatum.forDisplay(XmasHuntCatalog(datum: "wgs84", cities: catalog.cities))
        XCTAssertEqual(wgs.localized(for: en).cities[0].trees[0].name, "Plaza 66")
        XCTAssertEqual(wgs.localized(for: en).cities[0].routes[0].start.how, "Metro")
    }

    func testBundledShanghaiRouteAsSignedPreviewDoesNotAwardProgress() throws {
        let catalog = try XmasHuntCatalog.decode(Data(contentsOf: XCTUnwrap(XmasHuntCatalogSource.bundledURL())))
        XCTAssertEqual(catalog.datum, "gcj02")
        let city = try XCTUnwrap(catalog.cities.first { $0.id == "sh" })
        let route = try XCTUnwrap(city.routes.first { $0.id == "sh-a" })
        let topic = try XCTUnwrap(route.topicId)
        let stops = try route.stops.map { id in try XCTUnwrap(city.trees.first { $0.id == id }) }
        XCTAssertEqual(stops.count, 7)
        // Only the catalogue is real. Node numbers, radii, version and signing key are private to this test.
        var stations = [[String: Any]](), nodes = [[String: Any]]()
        for (index, tree) in stops.enumerated() {
            let point = ["lat": tree.lat, "lng": tree.lng, "unlockRadiusM": 30.0, "accuracyMaxM": 15.0]
            let trigger: [String: Any] = ["triggerMode": "gps", "nonSequential": false, "geo": point]
            stations.append(["nodeId": index + 1, "task": "game.walk@1", "before": tree.name, "after": "", "trigger": trigger])
            nodes.append(["nodeId": index + 1, "latitude": tree.lat, "longitude": tree.lng, "done": false])
        }
        let chapter: [String: Any] = ["id": 1, "stations": stations]
        let theme = try JSONSerialization.data(withJSONObject: [
            "topicId": topic, "contentVersion": "p1", "style": "STARDUST", "chapters": [chapter]
        ] as [String: Any])
        let asset: [String: Any] = ["path": "theme.json", "tier": "base", "required": true,
            "size": theme.count, "sha256": SHA256.hash(data: theme).map { String(format: "%02x", $0) }.joined()]
        let manifest = try JSONSerialization.data(withJSONObject: [
            "id": route.id, "semver": "1.0.0", "schemaVersion": 1, "minAppVersion": "1.0.0",
            "locales": ["zh-Hans"], "ageRating": "12+", "capabilities": ["theme.runtime@1", "game.walk@1"],
            "previewPack": true, "offlineTier": "base", "signer": "preview", "assets": [asset]
        ] as [String: Any])
        let key = Curve25519.Signing.PrivateKey()
        let envelope = try JSONSerialization.data(withJSONObject: [
            "manifest": manifest.base64EncodedString(), "signature": key.signature(for: manifest).base64EncodedString()
        ])
        let package = try QuestPackage.verify(envelope, trustedKeys: ["preview": key.publicKey.rawRepresentation],
            appVersion: "1.0", capabilities: Set(PlayClientCapabilities.tokens), assets: ["theme.json": theme])
        let runtime = try QuestRuntime(package: package, id: route.id, version: "1.0.0", preview: true)
        let response = try JSONSerialization.data(withJSONObject: ["topicId": topic, "publishedConfigVersion": 1,
            "look": ["style": "STARDUST"], "playable": true, "nodes": nodes] as [String: Any])
        let snapshot = try PlaySnapshot(scope: .topic(topic), result: JSONDecoder().decode(PlayNodesResult.self, from: response))
        for (index, tree) in stops.enumerated() {
            let step = try XCTUnwrap(runtime.step(nodeID: index + 1, in: snapshot))
            XCTAssertEqual(step.text, tree.name)
            XCTAssertEqual(step.task, "game.walk@1")
            let hint = step.trigger?.hint(in: snapshot, method: .gps, attempts: 0, nextNodeID: 1)
            XCTAssertEqual(hint, index == 0 ? .refused(.invalidLocation) : .refused(.outOfOrder))
        }
        XCTAssertFalse(snapshot.visibleNodes.contains(where: snapshot.isDone))
    }

    func testBundledCatalogHasEnglishForEveryObject() throws {
        let url = try XCTUnwrap(XmasHuntCatalogSource.bundledURL())
        let catalog = try XmasHuntCatalog.decode(Data(contentsOf: url))
        XCTAssertFalse(catalog.cities.isEmpty)
        for city in catalog.cities {
            XCTAssertNotNil(city.en?.name, city.id)
            for tree in city.trees { XCTAssertNotNil(tree.en?.name, tree.id) }
            for route in city.routes {
                XCTAssertNotNil(route.en?.name, route.id)
                XCTAssertNotNil(route.start.en?.name, route.id)
            }
        }
        let english = catalog.localized(for: Locale(identifier: "en"))
        XCTAssertEqual(english.cities.first { $0.id == "sh" }?.name, "Shanghai")
        XCTAssertEqual(XmasHuntFixtures.city.localized(for: Locale(identifier: "en")).name, "Sample City")
        XCTAssertEqual(XmasHuntFixtures.city.localized(for: Locale(identifier: "zh-Hans")).name, "示例城")
    }
}

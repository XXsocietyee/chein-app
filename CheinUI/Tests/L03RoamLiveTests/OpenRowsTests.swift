import Foundation
import Testing
@testable import L03RoamLive

/// Batch 28, roam open rows. Source checks read the lane's own files next to this test.
private let l03Sources = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // L03RoamLiveTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // CheinUI
    .appendingPathComponent("Sources/L03RoamLive")

private func l03Source(_ name: String) throws -> String {
    try String(contentsOf: l03Sources.appendingPathComponent(name), encoding: .utf8)
}

/// Row 6: every 导航 menu of the lane hands the place to the kit's `CheinMapApp` rows (`L03Chrome.maps`);
/// none of them only shows a message any more.
@Test func mapMenusOpenTheMapApps() throws {
    for file in ["L03Map.swift", "L03NearbySheets.swift", "OfficialViews.swift", "RoamNearbyView.swift"] {
        let text = try l03Source(file)
        #expect(!text.contains("L03Text.openApple"), "\(file) still answers 苹果地图 with a message")
        #expect(!text.contains("L03Text.openAmap"), "\(file) still answers 高德地图 with a message")
        #expect(!text.contains("L03Text.openTencent"), "\(file) still answers 腾讯地图 with a message")
    }
    #expect(try l03Source("L03Map.swift").contains("chrome.maps(for: poi.name.text(lang), lang: lang)"))
    #expect(try l03Source("OfficialViews.swift").contains("chrome.maps(for: name, address: stop.address.text(lang), lang: lang, apple: apple)"))
    #expect(try l03Source("RoamNearbyView.swift").contains("chrome.maps(for: L03NearbyPlace.sample.name.text(lang)"))
}

/// Row 6: a live route stop with a point opens Apple Maps at that point.
@Test func routeStopOpensAppleMapsAtItsPoint() throws {
    let url = try #require(L03RouteMaps.apple(lat: 31.2, lng: 121.5, name: "外滩"))
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    #expect(items.first(where: { $0.name == "ll" })?.value == "31.2,121.5")
    #expect(items.first(where: { $0.name == "q" })?.value == "外滩")
}

import Foundation
import Testing
import CheinDesign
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

private func nearbyTeam(activity: String?) -> L03LiveTeam {
    L03LiveTeam(id: "41", name: "夜行小队", sub: CheinCopy(zh: "", en: ""), blurb: "", faces: [], latitude: nil, longitude: nil,
                status: .needsTicket, activityID: activity)
}

/// Row 2: 去买这场的票 / 去买票 open `activity-detail` only with the team's own activity id.
@Test func ticketButtonsNeedTheTeamsActivity() {
    #expect(nearbyTeam(activity: "88").activityID == "88")
    #expect(nearbyTeam(activity: "0").activityID == nil)
    #expect(nearbyTeam(activity: " ").activityID == nil)
    #expect(nearbyTeam(activity: nil).activityID == nil)
    #expect(L03NearbyTicket.activity(isLive: true, live: nearbyTeam(activity: "88")) == "88")
    #expect(L03NearbyTicket.activity(isLive: true, live: nearbyTeam(activity: nil)) == nil)
    #expect(L03NearbyTicket.activity(isLive: true, live: nil) == nil)
    #expect(L03NearbyTicket.activity(isLive: false, live: nil) == L03NearbyTicket.sampleActivity)
}

/// Row 2: the page never pushes `activity-detail` without params any more.
@Test func nearbyNeverOpensActivityDetailWithoutAnID() throws {
    let text = try l03Source("RoamNearbyView.swift")
    #expect(!text.contains("chrome.go(CheinLink.to(\"activity-detail\"))"))
}

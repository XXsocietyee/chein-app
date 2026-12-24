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

private func routeDetail(_ stops: [(Double?, Double?)]) -> L03LiveRouteDetail {
    let route = L03LiveRoute(id: "77", name: "外滩到苏州河", city: "上海", cover: "", km: 2.4, mins: 50, isTopic: false)
    var rows: [L03LiveStop] = []
    for (index, point) in stops.enumerated() {
        rows.append(L03LiveStop(id: "s\(index)", order: index, name: "第\(index + 1)站", address: "", image: "", stay: 0,
                                latitude: point.0, longitude: point.1))
    }
    return L03LiveRouteDetail(route: route, stops: rows)
}

/// Row 1: the route the walk draws comes only from the route read's coordinates; no coordinates, no line.
@Test func walkRouteKeepsOnlyLocatedStops() {
    let full = L03WalkRoute(detail: routeDetail([(31.240, 121.487), (nil, 121.4), (31.243, 121.486)]))
    #expect(full.id == "77")
    #expect(full.name == "外滩到苏州河")
    #expect(full.stops.map(\.name) == ["第1站", "第3站"])
    #expect(full.drawsLine)
    #expect(full.line.count == 2)
    let one = L03WalkRoute(detail: routeDetail([(31.240, 121.487), (nil, nil)]))
    #expect(!one.drawsLine)
    #expect(one.line.isEmpty)
    let none = L03WalkRoute(detail: routeDetail([(nil, nil)]))
    #expect(none.stops.isEmpty)
    #expect(!L03WalkRoute(detail: routeDetail([(91, 121.4), (31.2, 121.4)])).drawsLine)
}

/// Row 1: 沿这条线路漫游 is back wherever the walk can draw the route; a live route without a line keeps 开始漫游.
@Test func officialRouteButtonWords() {
    #expect(L03OfficialAlong.title(isLive: true, drawsLine: true) == L03Text.along)
    #expect(L03OfficialAlong.title(isLive: true, drawsLine: false) == L03Text.start)
    #expect(L03OfficialAlong.title(isLive: false, drawsLine: false) == L03Text.along)
}

/// Row 1: roam-start offers the routes again and hands the picked one to the walk.
@Test func roamStartHandsThePickedRouteToTheWalk() {
    #expect(L03StartLive.walkFollowsRoutes)
    #expect(L03StartLive.sessionParams(isLive: true, picked: "77") == ["route": "77"])
    #expect(L03StartLive.sessionParams(isLive: true, picked: L03StartLive.free.id).isEmpty)
    #expect(L03StartLive.sessionParams(isLive: true, picked: nil).isEmpty)
    #expect(L03StartLive.sessionParams(isLive: false, picked: "77").isEmpty)
}

/// Row 1: the walk shows its own stored route; the picked one only before the walk exists; never over another walk.
@Test func walkShowsNoWrongRoute() {
    let picked = L03WalkRoute(detail: routeDetail([(31.240, 121.487), (31.243, 121.486)]))
    let stored = L03WalkRoute(id: "5", name: "老城慢行", stops: [])
    #expect(L03WalkRouteRule.shown(L03WalkSnapshot(phase: .ready), planned: picked) == picked)
    #expect(L03WalkRouteRule.shown(L03WalkSnapshot(phase: .acquiring), planned: picked) == picked)
    #expect(L03WalkRouteRule.shown(L03WalkSnapshot(phase: .active, route: stored), planned: picked) == stored)
    // A recovered walk without a stored route, or one waiting for its check, shows none.
    #expect(L03WalkRouteRule.shown(L03WalkSnapshot(phase: .active), planned: picked) == nil)
    #expect(L03WalkRouteRule.shown(L03WalkSnapshot(phase: .paused), planned: picked) == nil)
    #expect(L03WalkRouteRule.shown(L03WalkSnapshot(phase: .recoveryRequired), planned: picked) == nil)
}

/// Row 1: the app keeps the route with the walk's client key in memory only, so a walk recovered after a restart
/// (or any other walk) shows no route.
@Test func appKeepsTheRouteWithItsWalkOnly() throws {
    let app = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("App/CheinDataL03RoamWalkLive.swift")
    let text = try String(contentsOf: app, encoding: .utf8)
    #expect(text.contains("guard let followed, let record = owner.record, record.clientSessionKey == followed.key else { return nil }"))
    #expect(text.contains("followed = route.map { (picked: L03WalkRoute) in (key: record.clientSessionKey, route: picked) }"))
    #expect(!text.contains("UserDefaults.standard.set(route"))
}

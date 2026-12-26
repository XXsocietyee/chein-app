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
    #expect(try l03Source("L03Map.swift").contains("chrome.maps(for: poi.name.text(lang), address: point == nil ? \"\" : poi.sub.text(lang), point: point, lang: lang)"))
    #expect(try l03Source("OfficialViews.swift").contains("chrome.maps(for: name, address: stop.address.text(lang), point: L03RouteStopPoint.of(live), lang: lang)"))
    // poi-detail hands its node's point to the rows too (Amap and Tencent open the node; Apple keeps walking directions).
    #expect(try l03Source("POIDetailLiveView.swift").contains("point: CheinMapPoint(latitude: place.latitude, longitude: place.longitude), lang: lang)"))
    // Every row gets the point (#1062), not only Apple Maps.
    #expect(try l03Source("L03Chrome.swift").contains("guard await !app.open(name: name, address: address, point: point) else { return }"))
    #expect(try l03Source("RoamNearbyView.swift").contains("chrome.maps(for: L03NearbyPlace.sample.name.text(lang)"))
}

/// Row 6: a live route stop hands its own point to every map app; without one the apps search its address.
@Test func routeStopHandsItsPointToEveryMapApp() throws {
    let stop = L03LiveStop(id: "1", order: 0, name: "外滩源", address: "圆明园路", image: "", stay: 0, latitude: 31.2406, longitude: 121.4878)
    let point = try #require(L03RouteStopPoint.of(stop))
    #expect(point.latitude == 31.2406)
    #expect(point.longitude == 121.4878)
    for app in CheinMapApp.allCases {
        let url = try #require(app.url(name: stop.name, address: stop.address, point: point))
        #expect(url.absoluteString.contains("31.2406"))
    }
    let unlocated = L03LiveStop(id: "2", order: 1, name: "老门柱", address: "", image: "", stay: 0, latitude: nil, longitude: nil)
    #expect(L03RouteStopPoint.of(unlocated) == nil)
    #expect(L03RouteStopPoint.of(nil) == nil)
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
    #expect(text.contains("followed = kept.map { (picked: L03WalkRoute) in (key: record.clientSessionKey, route: picked) }"))
    // A late route read during the start joins the walk that start creates; after it, only that walk (same key rule).
    #expect(text.contains("let kept: L03WalkRoute? = route ?? lateRoute"))
    #expect(text.contains("guard L03WalkRouteHandover.accepts(started: startedKey, current: current, following: following)"))
    #expect(!text.contains("UserDefaults.standard.set(route"))
}

/// Review 12-24: GO before the route read answered. The route joins the walk that GO started once the read is back;
/// it waits while the walk does not exist yet, and never joins a walk that has one or is over.
@Test func lateRouteJoinsTheWalkThatGoStarted() {
    #expect(L03WalkRouteHandover.step(awaiting: true, routeRead: false, walkHasRoute: false, phase: .active) == .wait)
    #expect(L03WalkRouteHandover.step(awaiting: true, routeRead: true, walkHasRoute: false, phase: .acquiring) == .wait)
    #expect(L03WalkRouteHandover.step(awaiting: true, routeRead: true, walkHasRoute: false, phase: .active) == .handOver)
    #expect(L03WalkRouteHandover.step(awaiting: true, routeRead: true, walkHasRoute: false, phase: .paused) == .handOver)
    #expect(L03WalkRouteHandover.step(awaiting: true, routeRead: true, walkHasRoute: true, phase: .active) == .drop)
    #expect(L03WalkRouteHandover.step(awaiting: true, routeRead: true, walkHasRoute: false, phase: .finished) == .drop)
    #expect(L03WalkRouteHandover.step(awaiting: false, routeRead: true, walkHasRoute: false, phase: .active) == .drop)
    // The walk source keeps it only for that walk while it is current and has no route.
    #expect(L03WalkRouteHandover.accepts(started: "k1", current: "k1", following: false))
    #expect(!L03WalkRouteHandover.accepts(started: "k1", current: "k2", following: false))
    #expect(!L03WalkRouteHandover.accepts(started: "k1", current: "k1", following: true))
    #expect(!L03WalkRouteHandover.accepts(started: nil, current: "k1", following: false))
    #expect(!L03WalkRouteHandover.accepts(started: "k1", current: nil, following: false))
}

/// Review 12-24: a failed route read leaves a free walk and shows one line, 线路加载失败 with 重试; the retry reads the
/// route again, and a route read then still joins the walk GO started.
@Test func failedRouteReadShowsRetry() throws {
    #expect(L03WalkRouteHandover.saysFailure(awaitingOrBeforeGo: true, walkHasRoute: false))
    #expect(!L03WalkRouteHandover.saysFailure(awaitingOrBeforeGo: false, walkHasRoute: false))
    #expect(!L03WalkRouteHandover.saysFailure(awaitingOrBeforeGo: true, walkHasRoute: true))
    #expect(L03Text.routeFail.zh == "线路加载失败")
    let page = try l03Source("RoamWalkLiveView.swift")
    #expect(page.contains("L03Banner(text: L03Text.routeFail.text(lang)"))
    #expect(page.contains("actionTitle: L03Text.retry.text(lang), action: { Task { await loadPlannedRoute() } })"))
    // The failed branch keeps waiting for the route, so a successful retry can still hand it over.
    #expect(!page.contains("chrome.say(L03WalkText.routeFailed"))
}

/// Review 12-24 (#1060): the live roam-start never shows the sample routes, not even for the first frame.
@Test func roamStartLiveNeverShowsSampleRoutes() {
    #expect(L03StartLive.choices(live: nil, isLive: true).isEmpty)
    #expect(L03StartLive.choices(live: [L03StartLive.free], isLive: true).map(\.id) == [L03StartLive.free.id])
    #expect(L03StartLive.choices(live: nil, isLive: false).count == L03Data.choices.count)
    #expect(L03StartLive.firstState("normal", isLive: true, loaded: false) == "loading")
    #expect(L03StartLive.firstState("normal", isLive: true, loaded: true) == "normal")
    #expect(L03StartLive.state(walk: .unfinished, locationAllowed: false) == "in-progress")
    #expect(L03StartLive.state(walk: .finishPending, locationAllowed: true) == "in-progress")
    #expect(L03StartLive.state(walk: .none, locationAllowed: true) == "normal")
    #expect(L03StartLive.state(walk: .none, locationAllowed: false) == "no-permission")
    #expect(L03StartLive.firstState("offline", isLive: false, loaded: false) == "offline")
}

/// QA-507: only a newly opened walk page may put a settled walk away; coming back from 查看本次记录 keeps the results.
@MainActor private final class OpenedCounter: L03RoamWalkData {
    var openings = 0
    var purposeAccepted: Bool { true }
    func opened() { openings += 1 }
    func snapshot() -> L03WalkSnapshot { .signedOut }
    func appear(foreground: Bool, onChange: @escaping @MainActor () -> Void) {}
    func disappear() {}
    func setForeground(_ foreground: Bool) {}
    func start(presence: Bool) async {}
    func pulse() async {}
    func pause() {}
    func resume(presence: Bool) async {}
    func recover() async {}
    func continueUnstarted() {}
    func finish() async {}
    func retryPlaces() async {}
    func visit(placeID: String) async -> L03WalkVisitResult { .failed }
    func setPresence(visible: Bool) async -> Bool? { nil }
}

@MainActor @Test func returningToTheResultsIsNotANewWalkPage() {
    let data = OpenedCounter()
    let page = L03WalkModel()
    page.bind(data, foreground: true)
    page.unbind()
    page.bind(data, foreground: true)
    #expect(data.openings == 1)
    L03WalkModel().bind(data, foreground: true)
    #expect(data.openings == 2)
}

import Foundation
import Testing
@testable import L03RoamLive

enum L03RoamLiveContract {
    static let ids = [
        "roam-start",
        "roam-session",
        "roam-map",
        "roam-nearby",
        "poi-detail",
        "official-routes",
        "official-route",
        "place-card"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L03RoamLive.pages.map(\.id) == L03RoamLiveContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L03RoamLive.pages.count == L03RoamLiveContract.ids.count)
    for page in L03RoamLive.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func l03Host() {
    for id in ["roam-map", "roam-start", "official-routes"] {
        #expect(L03Entry.resolve(id, hosted: true) == .session(id))
    }
    #expect(L03Entry.resolve("roam-session", hosted: true) == .session("roam-start"))
    #expect(L03Entry.resolve("poi-detail", hosted: true) == .missingPOI)
    #expect(L03Entry.resolve("official-route", hosted: true) == .missingRoute)
    for id in L03RoamLiveContract.ids {
        #expect(L03Entry.resolve(id, hosted: false) == .local)
    }
    // Signed in with live data: only the walk itself stays on the app's walk recorder.
    for id in ["roam-map", "roam-start", "official-routes", "official-route", "roam-nearby"] {
        #expect(L03Entry.resolve(id, hosted: true, live: true) == .local)
    }
    #expect(L03Entry.resolve("roam-session", hosted: true, live: true) == .session("roam-start"))
    #expect(L03Entry.resolve("poi-detail", hosted: true, live: true) == .missingPOI)
    // Live walk registered (and the rollback switch off): the walk is native too.
    #expect(L03Entry.resolve("roam-session", hosted: true, live: true, walk: true) == .local)
    #expect(L03Entry.resolve("roam-session", hosted: false, live: true, walk: true) == .local)
}

@Test func walkProjectionStaysOnTheMap() {
    let points: [L03WalkPoint] = [
        L03WalkPoint(latitude: 31.2304, longitude: 121.4737),
        L03WalkPoint(latitude: 31.2350, longitude: 121.4800)
    ]
    let projection = L03WalkProjection(points: points)
    for point in points {
        let unit = projection.unit(point)
        #expect(unit.0 >= 0.15 && unit.0 <= 0.85)
        #expect(unit.1 >= 0.3 && unit.1 <= 0.7)
    }
    // North is up: the northern point sits higher (smaller y).
    #expect(projection.unit(points[1]).1 < projection.unit(points[0]).1)
}

@Test func walkSwitchDefaultsToNative() {
    #expect(L03WalkSwitch.useAppRecorder == false)
}

/// V54: a too-far 打卡 names the distance left, as the MP `.zc-far` line and aria-label do.
@Test func walkTooFarHintNamesTheDistanceLeft() {
    #expect(L03WalkText.farHint(42, .zh) == "还差 42 米才能打卡")
    #expect(L03WalkText.farLabel(42, .zh) == "还差 42 米才能打卡，走近后再试")
    #expect(L03WalkText.farHint(1_250, .zh) == "还差 1.2 公里才能打卡" || L03WalkText.farHint(1_250, .zh) == "还差 1.3 公里才能打卡")
    #expect(L03WalkText.farHint(42, .en) == "42 m to go before you can check in")
}

/// CheinZone rule 1 (replaces QA-260): 开始漫游's 今天 line is the phone's day. 2026-12-20 20:00 UTC is the evening of
/// Dec 20 in California and Dec 21 in China.
@Test func roamStartTodayIsThePhonesDay() {
    let instant = Date(timeIntervalSince1970: 1_797_796_800)
    let shanghai = TimeZone(identifier: "Asia/Shanghai")!
    let california = TimeZone(identifier: "America/Los_Angeles")!
    #expect(L03StartLive.today(.zh, now: instant, zone: shanghai).contains("21"))
    #expect(L03StartLive.today(.en, now: instant, zone: shanghai).contains("21"))
    #expect(L03StartLive.today(.zh, now: instant, zone: california).contains("20"))
    #expect(L03StartLive.today(.en, now: instant, zone: california).contains("20"))
    // 19:40 on Dec 20 in New York is 08:40 on Dec 21 in Shanghai.
    let evening = Date(timeIntervalSince1970: 1_797_813_600)
    #expect(L03StartLive.today(.zh, now: evening, zone: TimeZone(identifier: "America/New_York")!) == "今天 12月20日")
    #expect(L03StartLive.today(.zh, now: evening, zone: shanghai) == "今天 12月21日")
}

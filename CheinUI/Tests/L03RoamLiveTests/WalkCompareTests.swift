import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L03RoamLive

private func place(_ id: String, gap: Int?, confirmed: Bool = false, unresolved: Bool = false) -> L03WalkPlace {
    L03WalkPlace(id: id, name: "P" + id, isShop: false, point: nil, gapMeters: gap, confirmed: confirmed, unresolved: unresolved)
}

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

/// 到达 X: the first place in range that still waits for its check-in, never one that was put off.
@Test func theArrivalCardTakesThePlaceInRange() {
    let snap = L03WalkSnapshot(phase: .active, places: [place("1", gap: 0, confirmed: true), place("2", gap: 40), place("3", gap: 0)])
    #expect(L03WalkArrivalRule.place(snap, later: [], visiting: nil)?.id == "3")
    #expect(L03WalkArrivalRule.place(snap, later: ["3"], visiting: nil) == nil)
    #expect(L03WalkArrivalRule.place(snap, later: [], visiting: "2")?.id == "2")
    let paused = L03WalkSnapshot(phase: .paused, places: [place("3", gap: 0)])
    #expect(L03WalkArrivalRule.place(paused, later: [], visiting: nil) == nil)
}

/// 下一站: the nearest place ahead; without one there is no line.
@Test func theNextStopIsTheNearestPlaceAhead() {
    let snap = L03WalkSnapshot(phase: .active, places: [place("1", gap: 300), place("2", gap: 40), place("3", gap: 10, confirmed: true)])
    #expect(L03WalkNextRule.line(snap)?.zh == "下一站 · P2")
    #expect(L03WalkNextRule.line(L03WalkSnapshot(phase: .active, places: [place("1", gap: nil)])) == nil)
}

/// On a followed route the next stop is the first the track has not passed.
@Test func theNextStopFollowsTheRoute() {
    let first = L03WalkPoint(latitude: 31.2400, longitude: 121.4870)
    let second = L03WalkPoint(latitude: 31.2430, longitude: 121.4866)
    let route = L03WalkRoute(id: "5", name: "R", stops: [.init(name: "A", point: first), .init(name: "B", point: second)])
    #expect(L03WalkNextRule.line(L03WalkSnapshot(phase: .active, route: route))?.zh == "下一站 · A")
    #expect(L03WalkNextRule.line(L03WalkSnapshot(phase: .active, track: [first], route: route))?.zh == "下一站 · B")
    #expect(L03WalkNextRule.line(L03WalkSnapshot(phase: .active, track: [first, second], route: route))?.zh == L03Text.almost.zh)
    #expect(!L03WalkRoutePassed.all(route, track: [first]))
    #expect(L03WalkRoutePassed.all(route, track: [first, second]))
    #expect(!L03WalkRoutePassed.all(L03WalkRoute(id: "6", name: "R", stops: []), track: [first]))
}

/// 继续漫游 goes on by itself only when nothing else needs an answer.
@Test func aReopenedWalkGoesOnOnlyWhenNothingIsOpen() {
    #expect(L03WalkRecoverRule.goesOn(L03WalkSnapshot(phase: .paused), purposeAccepted: true))
    #expect(!L03WalkRecoverRule.goesOn(L03WalkSnapshot(phase: .paused), purposeAccepted: false))
    #expect(!L03WalkRecoverRule.goesOn(L03WalkSnapshot(phase: .paused, endRequested: true), purposeAccepted: true))
    #expect(!L03WalkRecoverRule.goesOn(L03WalkSnapshot(phase: .paused, canContinueUnstarted: true), purposeAccepted: true))
    #expect(!L03WalkRecoverRule.goesOn(L03WalkSnapshot(phase: .finished), purposeAccepted: true))
    #expect(L03WalkRecoverRule.ends(L03WalkSnapshot(phase: .paused, endRequested: true)))
    #expect(!L03WalkRecoverRule.ends(L03WalkSnapshot(phase: .recoveryRequired)))
}

@Test func theLineOfAReopenedWalk() {
    let now = Date(timeIntervalSince1970: 1_798_200_000)
    let yesterday = now.addingTimeInterval(-86_400)
    let line = L03WalkText.recoverLine(startedAt: yesterday, meters: 1_840, tiles: 6, lang: .zh, now: now, zone: shanghai)
    #expect(line.hasPrefix("昨天 "))
    #expect(line.hasSuffix(" · 已走 1.8 公里 · 点亮 6 个地块"))
    #expect(L03WalkText.recoverLine(startedAt: nil, meters: 0, tiles: 0, lang: .zh, now: now, zone: shanghai) == "已走 0.0 公里")
}

/// 用时 is the walk's own, not the sample's 72 minutes and more.
@Test func theTimeTakenIsTheWalksOwn() {
    #expect(L03WalkText.took(4_320) == "1:12")
    #expect(L03WalkText.took(30) == "0:01")
    #expect(L03WalkText.took(0) == "0:00")
    #expect(L03WalkText.took(360_000) == "100:00")
}

/// An approximate position has its own card, so no banner says it a second time.
@Test func anApproximatePositionIsSaidOnce() {
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .paused, issue: .locationApproximate)) == L03WalkIssue.none)
}

@Test func theOpenWalkLineOfTheStartPage() {
    #expect(L03StartLive.unfinished(meters: 1_400).zh == "上一次漫游还没结束 · 已走 1.4 km")
    #expect(L03StartLive.unfinished(meters: nil).zh == "上一次漫游还没结束")
}

/// 原地停留中 after a minute within 3 m; a step or a lost position starts again.
@Test func standingStillNeedsAMinute() {
    var still = L03WalkIdle()
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let here = L03WalkPoint(latitude: 31.24310, longitude: 121.48660)
    let step = L03WalkPoint(latitude: 31.24320, longitude: 121.48660)
    #expect(still.update(here, now: start) == false)
    #expect(still.update(here, now: start.addingTimeInterval(59)) == false)
    #expect(still.update(here, now: start.addingTimeInterval(60)) == true)
    #expect(still.update(step, now: start.addingTimeInterval(63)) == false)
    #expect(still.update(nil, now: start.addingTimeInterval(200)) == false)
    #expect(still.update(step, now: start.addingTimeInterval(201)) == false)
}

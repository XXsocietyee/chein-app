import CheinDesign
import Foundation
import Testing
@testable import L03RoamLive

private func paused(_ issue: L03WalkIssue) -> L03WalkSnapshot { L03WalkSnapshot(phase: .paused, issue: issue) }

/// Location switched off or made approximate during a walk: the walk pauses and the page says why, with the way to Settings.
@Test func aWalkPausedByTheLocationSaysWhy() {
    #expect(L03WalkNoticeRule.shown(paused(.locationOff)) == .locationOff)
    #expect(L03WalkNoticeRule.shown(paused(.locationQuality)) == .locationQuality)
    // Refused at the start: the card itself says it.
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .locationDenied, issue: .locationOff)) == L03WalkIssue.none)
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .locationDenied, issue: .locationQuality)) == L03WalkIssue.none)
}

/// The recorder keeps its last error after the walk goes on: a walk under way shows no old reason.
@Test func aWalkUnderWayShowsNoOldReason() {
    for issue in [L03WalkIssue.offline, .foregroundRequired, .consentRequired, .locationOff, .locationQuality] {
        #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .active, issue: issue)) == L03WalkIssue.none)
    }
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .recoveryRequired, issue: .offline)) == .offline)
    #expect(L03WalkNoticeRule.shown(paused(.foregroundRequired)) == .foregroundRequired)
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .ready, issue: .consentRequired)) == .consentRequired)
    #expect(L03WalkNoticeRule.shown(paused(.other)) == L03WalkIssue.none)
}

/// Without a connection the walk goes on, and the page says that its tiles wait on this phone.
@Test func aWalkWithoutAConnectionSaysSoAndGoesOn() {
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .active, uploadOffline: true)) == .offline)
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .paused, uploadOffline: true)) == L03WalkIssue.none)
}

/// 附近还没有据点 only after the places were read.
@Test func noSpotsIsSaidOnlyAfterTheRead() {
    let paused = L03WalkPlacesRule.emptyLine(L03WalkSnapshot(phase: .paused))
    #expect(paused.zh == L03WalkText.paused.zh)
    #expect(L03WalkPlacesRule.emptyLine(L03WalkSnapshot(phase: .active)).zh == L03Text.loading.zh)
    #expect(L03WalkPlacesRule.emptyLine(L03WalkSnapshot(phase: .paused, placesRead: true)).zh == L03WalkText.noPlaces.zh)
    #expect(L03WalkPlacesRule.emptyLine(L03WalkSnapshot(phase: .active, placesFailed: true, placesRead: true)).zh == L03WalkText.placesFailed.zh)
}

/// A tapped pin shows its own place; a place the walk no longer lists shows the list.
@Test func aTappedPinShowsItsOwnPlace() {
    let place = L03WalkPlace(id: "7", name: "A", isShop: false, point: nil, gapMeters: 0, confirmed: false, unresolved: false, detailID: "7")
    let snap = L03WalkSnapshot(phase: .active, places: [place])
    #expect(L03WalkPlacesRule.picked(snap, id: "7") == place)
    #expect(L03WalkPlacesRule.picked(snap, id: "8") == nil)
    #expect(L03WalkPlacesRule.picked(snap, id: nil) == nil)
}

/// The visitor count stands beside the kind of place, only when the server sent one.
@Test func aShopSaysHowManyPeopleWereThere() {
    func shop(_ visitors: Int?) -> L03WalkPlace {
        L03WalkPlace(id: "7", name: "A", isShop: true, point: nil, gapMeters: 0, confirmed: false, unresolved: false, visitors: visitors)
    }
    #expect(L03WalkPlacesRule.line(shop(12)).zh == "商户 · 12 人来过")
    #expect(L03WalkPlacesRule.line(shop(1)).en == "Shop · 1 person was here")
    #expect(L03WalkPlacesRule.line(shop(0)).zh == "商户")
    #expect(L03WalkPlacesRule.line(shop(nil)).zh == "商户")
}

/// 首次发现 shows only a safe picture of the place.
@Test func aDiscoveryTakesOnlyASafePicture() {
    #expect(L03WalkDiscovery(id: "7", name: "A", cover: URL(string: "https://example.com/a.jpg"), hasCoupon: true).cover != nil)
    #expect(L03WalkDiscovery(id: "7", name: "A", cover: URL(string: "http://example.com/a.jpg"), hasCoupon: true).cover == nil)
    #expect(L03WalkDiscovery(id: "7", name: "A", cover: URL(string: "a.jpg"), hasCoupon: false).cover == nil)
}

/// A walk whose end was confirmed is told apart from a paused one.
@Test func anEndThatDidNotSettleIsMarked() {
    #expect(!L03WalkSnapshot(phase: .paused).endRequested)
    #expect(L03WalkSnapshot(phase: .paused, endRequested: true).endRequested)
}

/// 开始漫游 and 漫游地图: a route read without an answer is a failure with 重试, not an empty list.
@Test func aRouteReadWithoutAnAnswerIsNotAnEmptyList() {
    #expect(L03StartLive.routesFailed(.failed(message: "")))
    #expect(L03StartLive.routesFailed(.loading))
    #expect(!L03StartLive.routesFailed(.empty))
    #expect(!L03StartLive.routesFailed(.loaded([])))
}

import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L03RoamLive

// Places and routes with live data (ui-1 allin-04, 12-26): the rules a live player depends on.

/// 重试 after a lost network reuses the open attempt; without one it is a fresh check-in.
@Test func retryReusesTheOpenAttempt() {
    #expect(L03CheckInAgain.reusesOpenAttempt(L03ProgressSnapshot(failure: .network, pending: true)))
    #expect(!L03CheckInAgain.reusesOpenAttempt(L03ProgressSnapshot(failure: .rejected("答案不正确"))))
}

/// Back on 附近的局: a read that was cut off starts again, the sign-in box goes after 登录, a list that is there stays.
@Test func nearbyReadsAgainWhenItComesBack() {
    #expect(L03NearbyRule.readsOnReturn(mode: "loading", signedIn: true))
    #expect(L03NearbyRule.readsOnReturn(mode: "signed-out", signedIn: true))
    #expect(!L03NearbyRule.readsOnReturn(mode: "signed-out", signedIn: false))
    #expect(!L03NearbyRule.readsOnReturn(mode: "normal", signedIn: true))
    #expect(!L03NearbyRule.readsOnReturn(mode: "error", signedIn: true))
    #expect(!L03NearbyRule.readsOnReturn(mode: nil, signedIn: true))
}

/// A read without an answer: loading only while the page is away, else the error with 重试.
@Test func aCutReadNeverLoadsForEver() {
    #expect(L03CutRead.mode(left: true) == "loading")
    #expect(L03NearbyRule.readsOnReturn(mode: L03CutRead.mode(left: true), signedIn: true))
    #expect(L03CutRead.mode(left: false) == "error")
}

/// A count, the list and the map view exist only once the read has answered.
@Test func nearbyCountsOnlyAnAnswer() {
    for mode in ["loading", "error", "signed-out", "no-permission"] {
        #expect(!L03NearbyRule.answered(mode: mode))
    }
    #expect(!L03NearbyRule.answered(mode: nil))
    for mode in ["normal", "empty", "list"] {
        #expect(L03NearbyRule.answered(mode: mode))
    }
}

private func liveTeam(faces: [String], joined: Int?, seats: Int?) -> L03LiveTeam {
    L03LiveTeam(id: "41", name: "夜行小队", sub: CheinCopy(zh: "", en: ""), blurb: "", faces: faces, latitude: nil, longitude: nil,
                status: .open, joined: joined, seats: seats)
}

/// The number on a marker and the seats badge are the server's counts, never the number of pictures.
@Test func teamCountsComeFromTheServer() {
    let area = L03LiveNearby(latitude: 31.23, longitude: 121.47, radiusMeters: 3000, teams: [])
    let counted = L03NearbyLive.team(liveTeam(faces: ["a"], joined: 5, seats: 8), around: area)
    #expect(counted.faces == 5)
    #expect(counted.capacity == 8)
    let silent = L03NearbyLive.team(liveTeam(faces: [], joined: nil, seats: 8), around: area)
    #expect(silent.faces == 0)
    #expect(silent.capacity == nil)
    #expect(liveTeam(faces: [], joined: 0, seats: 0).joined == nil)
}

/// Only the sheets drawn from the read close when their team is gone.
@Test func onlyTeamSheetsNeedTheirTeam() {
    #expect(NearbySheet.team("41").teamID == "41")
    #expect(NearbySheet.apply("41").teamID == "41")
    #expect(NearbySheet.fail("41").teamID == nil)
    #expect(NearbySheet.range.teamID == nil)
}

/// A route and a topic with the same number stay two rows, each opening its own page.
@Test func routeAndTopicMayShareANumber() {
    func row(_ name: String, topic: Bool) -> L03LiveRoute {
        L03LiveRoute(id: "7", name: name, city: "上海", cover: "", km: 1, mins: 10, isTopic: topic)
    }
    let plan = L03OfficialHunt.plan([row("外滩到苏州河", topic: false), row("末日寒冬", topic: true)])
    #expect(plan.routes.map(\.name) == ["外滩到苏州河"])
    #expect(plan.topics.map(\.name) == ["末日寒冬"])
}

/// A node handed over without its saved flag is unknown, not "not saved".
@Test func placeCardKnowsWhetherTheFlagCame() throws {
    let base = ["name": "A", "lat": "31.2", "lng": "121.4"]
    let bare = try #require(PlaceCardPlace(params: base.merging(["poi": "3"]) { $1 }))
    #expect(!bare.favouritedKnown)
    #expect(bare.params["fav"] == nil)
    #expect(PlaceCardPlace(params: bare.params) == bare)
    let saved = try #require(PlaceCardPlace(params: base.merging(["poi": "3", "fav": "1"]) { $1 }))
    #expect(saved.favouritedKnown)
    #expect(saved.favourited)
    // Not a city node: there is no flag to read.
    let plain = try #require(PlaceCardPlace(params: base))
    #expect(plain.favouritedKnown)
}

/// 删除 stands only on the player's own review, and 评价已删除 only follows the server's yes.
@MainActor @Test func onlyMyOwnReviewCanBeDeleted() async {
    func review(_ id: String, by member: Int?) -> L03LiveReview {
        L03LiveReview(id: id, memberID: member, name: nil, time: nil, stars: 4, text: "好")
    }
    #expect(L03OwnReview.deletable(review("31", by: 7), viewerID: 7, open: true))
    #expect(!L03OwnReview.deletable(review("31", by: 7), viewerID: 7, open: false))
    #expect(!L03OwnReview.deletable(review("31", by: 8), viewerID: 7, open: true))
    #expect(!L03OwnReview.deletable(review("31", by: nil), viewerID: nil, open: true))
    #expect(!L03OwnReview.deletable(review("r-1", by: 7), viewerID: 7, open: true))
    #expect(L03OwnReview.reply(.done) == L03Text.deleted)
    #expect(L03OwnReview.reply(.unconfirmed) != L03Text.deleted)
    // Without the app's provider nothing is deleted.
    let base = L03PlaceExtras()
    #expect(!base.canDeleteReviews)
    #expect(await base.delete(review("31", by: 7)) == .failed(message: nil))
}

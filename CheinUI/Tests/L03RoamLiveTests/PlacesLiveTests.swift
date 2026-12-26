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

private func livePlace(_ id: String, shop: Bool = false, tags: [String] = [], at point: (Double, Double)? = nil) -> L03LivePlace {
    L03LivePlace(id: id, name: "地点" + id, isShop: shop, address: "", found: false, pendingRedeem: false,
                 latitude: point?.0, longitude: point?.1, tags: tags)
}

/// 附近的局: each chip shows its own layer; the kinds under 地点玩法 are the read places' own tags.
@Test func nearbyChipsPickTheirPlaces() {
    let rows = [livePlace("1", tags: ["里弄建筑", "街巷漫步"]), livePlace("2", shop: true, tags: ["咖啡"]), livePlace("3", tags: ["街巷漫步"])]
    #expect(L03NearbyPlaces.shown(rows, filter: 0, tag: "").map(\.id) == ["1", "2", "3"])
    #expect(L03NearbyPlaces.shown(rows, filter: 1, tag: "").isEmpty)
    #expect(L03NearbyPlaces.shown(rows, filter: 2, tag: "").map(\.id) == ["1", "3"])
    #expect(L03NearbyPlaces.shown(rows, filter: 2, tag: "里弄建筑").map(\.id) == ["1"])
    #expect(L03NearbyPlaces.shown(rows, filter: 3, tag: "").map(\.id) == ["2"])
    #expect(L03NearbyPlaces.tags(rows) == ["里弄建筑", "街巷漫步"])
    #expect(L03NearbyPlaces.badge(rows[0]).zh == "里弄建筑")
    #expect(L03NearbyPlaces.badge(rows[1]) == L03NearbyCopy.shop)
}

/// The header counts as the HTML's `nbHeader`: places and shops only when there are any.
@Test func nearbyHeaderCountsTeamsPlacesAndShops() {
    let rows = [livePlace("1"), livePlace("2", shop: true), livePlace("3")]
    #expect(L03NearbyPlaces.header(teams: 2, places: rows, lang: .zh) == "附近 · 2 支队伍 · 2 处地点 · 1 家商家")
    #expect(L03NearbyPlaces.header(teams: 1, places: [], lang: .en) == "Nearby · 1 team")
    #expect(L03NearbyPlaces.header(teams: 0, places: [], lang: .zh) == "附近 · 0 个节点")
}

/// Nearest first; a place without a point is listed last and is not on the map.
@Test func nearbyPlacesComeNearestFirst() {
    let rows = [livePlace("far", at: (31.30, 121.47)), livePlace("none"), livePlace("near", at: (31.231, 121.471))]
    let sorted = L03NearbyPlaces.nearestFirst(rows, latitude: 31.23, longitude: 121.47)
    #expect(sorted.map(\.id) == ["near", "far", "none"])
    #expect(L03NearbyPlaces.pins(sorted).map(\.id) == ["near", "far"])
}

/// Without a team the places decide; places that did not answer are not an empty area.
@Test func nearbyIsEmptyOnlyWhenBothReadsSaidSo() {
    #expect(L03NearbyPlaces.modeWithoutTeams(places: 0, failed: false) == "empty")
    #expect(L03NearbyPlaces.modeWithoutTeams(places: 3, failed: false) == "normal")
    #expect(L03NearbyPlaces.modeWithoutTeams(places: 0, failed: true) == "error")
}

/// The card's button is the one the place can really do.
@Test func placeCardStartsWhatThePlaceAsksFor() {
    func facts(_ method: L03CheckInMethod, photo: Bool = false, completed: Bool = false, redeem: Bool = false,
               published: Bool = true, open: Bool = true) -> L03NearbyPlaceFacts {
        let rule = L03CheckInRule(method: method, photoFirst: photo, question: nil,
                                  options: [L03CheckInOption(id: "A", text: "3")], photoNote: nil, radiusMeters: 50)
        let place = L03LivePlaceDetail(
            id: 42, name: "外白渡桥", merchantName: nil, address: nil, description: nil, tags: [], challengeTitle: nil,
            completed: completed, pendingRedeem: redeem, favourited: false, rating: nil, latitude: nil, longitude: nil,
            published: published, checkIn: rule
        )
        return L03NearbyPlaceFacts(place, challengeOpen: open)
    }
    #expect(facts(.choice).start == .challenge)
    #expect(facts(.choice, open: false).start == .checkIn)
    #expect(facts(.code).start == .checkIn)
    #expect(facts(.choice, completed: true).start == .done)
    #expect(facts(.choice, completed: true, redeem: true).start == .redeem)
    #expect(!facts(.choice, published: false).hasGame)
    #expect(facts(.choice, photo: true).parts == [L03PartsCopy.photoPart, L03PartsCopy.quizPart])
}

// MARK: ui-1 allin5-06, 12-26

@Test func nearbyKeepsTheListOpenAfterAReread() {
    #expect(L03NearbyRule.reread("normal", list: true) == "list")
    #expect(L03NearbyRule.reread("empty", list: true) == "list")
    #expect(L03NearbyRule.reread("error", list: true) == "error")
    #expect(L03NearbyRule.reread("normal", list: false) == "normal")
    #expect(L03NearbyRule.reread("empty", list: false) == "empty")
}

@Test func nearbyRangesFollowTheHTML() {
    #expect(L03NearbyCopy.ranges.map { $0.zh } == ["1 km", "3 km", "5 km", "10 km", "20 km"])
    #expect(L03NearbyCopy.rangeText(20_000) == CheinCopy(zh: "20 公里", en: "20 km"))
    #expect(L03NearbyStateCopy.listHeader("20 公里", all: false, count: 3, lang: .zh) == "范围 20 公里内 · 3 个")
}

@Test func officialLinesLeaveOutAMissingCity() {
    #expect(L03OfficialFixture.topicLine("上海", .zh) == "上海 · 主题")
    #expect(L03OfficialFixture.topicLine("", .zh) == "主题")
    #expect(L03OfficialFixture.kickerLine("上海", .zh) == "官方线路 · 上海")
    #expect(L03OfficialFixture.kickerLine("", .en) == "Official route")
}

// MARK: ui-1 allin9-02, 12-26

@Test func anEnglishPageShowsNoChineseServerLine() {
    #expect(L03ServerLine.shown("队伍已满员", .zh) == "队伍已满员")
    #expect(L03ServerLine.shown("队伍已满员", .en) == nil)
    #expect(L03ServerLine.shown("Team is full", .en) == "Team is full")
    #expect(L03ServerLine.shown("  ", .zh) == nil)
    #expect(L03ServerLine.shown("队伍已满员", .en, own: L03NearbyLive.applyFailed) == L03NearbyLive.applyFailed.en)
}

/// 商家 has the kinds of the read shops under it, as 地点玩法 has those of the places.
@Test func nearbyShopsAreFilteredByKind() {
    let rows = [livePlace("1", tags: ["里弄建筑"]), livePlace("2", shop: true, tags: ["咖啡"]), livePlace("3", shop: true, tags: ["书店", "咖啡"])]
    #expect(L03NearbyPlaces.tags(rows, shops: true) == ["咖啡", "书店"])
    #expect(L03NearbyPlaces.shown(rows, filter: 3, tag: "书店").map(\.id) == ["3"])
    #expect(L03NearbyPlaces.shown(rows, filter: 3, tag: "").map(\.id) == ["2", "3"])
}

/// Themes and events of the mini-program's nearby map: listed under 地点玩法 by kind, opened on their own page.
@Test func nearbyThemesAndEventsStandUnderPlaces() {
    let theme = L03LivePlace(id: "1", name: "胶片计划", isShop: false, address: "", found: false, pendingRedeem: false, kind: .theme(free: true))
    let event = L03LivePlace(id: "1", name: "夜行", isShop: false, address: "", found: false, pendingRedeem: false, kind: .event)
    let rows = [livePlace("1", tags: ["里弄建筑"]), theme, event]
    #expect(Set(rows.map(\.nearbyID)).count == 3)
    #expect(L03NearbyPlaces.tags(rows) == ["主题", "活动", "里弄建筑"])
    #expect(L03NearbyPlaces.shown(rows, filter: 2, tag: "活动").map(\.nearbyID) == ["event-1"])
    #expect(L03NearbyPlaces.shown(rows, filter: 3, tag: "").isEmpty)
    #expect(theme.ownPage == "topic-detail")
    #expect(event.ownPage == "activity-detail")
    #expect(rows[0].ownPage == nil)
    #expect(L03NearbyPlaces.badge(theme) == L03NearbyCopy.freeExplore)
    #expect(L03NearbyPlaces.word("主题").en == "Theme")
}

/// One read without an answer keeps the rows of the other and says that something is missing.
@Test func nearbyJoinsItsTwoReads() {
    let one = L03NearbyPlaces.joined(.loaded([livePlace("1")]), .failed(message: ""))
    #expect(one.cut)
    if case .loaded(let rows) = one.load { #expect(rows.count == 1) } else { Issue.record("rows are lost") }
    let none = L03NearbyPlaces.joined(.empty, .failed(message: ""))
    if case .failed = none.load {} else { Issue.record("a failed read is not an empty area") }
    let empty = L03NearbyPlaces.joined(.empty, .empty)
    if case .empty = empty.load {} else { Issue.record("two empty answers are an empty area") }
}

/// 4.8 分 · 12 条评价: only what the server sent.
@Test func theRatingLineInventsNothing() {
    #expect(L03PartsCopy.score(nil, count: 3) == nil)
    #expect(L03PartsCopy.score("4.8", count: 12) == CheinCopy(zh: "4.8 分 · 12 条评价", en: "★ 4.8 · 12 reviews"))
    #expect(L03PartsCopy.score("5.0", count: 1)?.en == "★ 5.0 · 1 review")
    #expect(L03NearbyPlaceFacts.line(nil, visited: true, lang: .zh) == "到过")
    #expect(L03NearbyPlaceFacts.line(nil, visited: false, lang: .zh).isEmpty)
}

/// `api/team/report` takes one text of at most 200 characters.
@Test func aTeamReportFitsTheServer() {
    #expect(L03TeamReport.text("其他", note: "") == "其他")
    #expect(L03TeamReport.text("其他", note: "队名不当") == "其他：队名不当")
    #expect(L03TeamReport.text("其他", note: String(repeating: "长", count: 300)).count == 200)
}

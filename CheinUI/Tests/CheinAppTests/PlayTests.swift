import Testing
@testable import CheinApp
@testable import L19Games
@testable import L20Play

@MainActor @Test func merchantRouteKeepsItsOwnSelection() {
    let session = L20Session(pageID: "play-merchant", state: "normal", params: ["id": "3"])
    #expect(session.shopID == 3)
    session.open("play-merchant", state: "photo", params: ["id": "5"])
    #expect(session.shopID == 5)
    session.back()
    #expect(session.shopID == 3)
    #expect(session.state == "normal")
    for id in ["", "-1", "6", "bad", "99999999999999999999999"] {
        let invalid = L20Session(pageID: "play-merchant", state: "normal", params: ["id": id])
        #expect(invalid.shopID == 0)
    }
}

@MainActor @Test func directExplorationPreservesTheDealtBoard() {
    let direct = L20Session(pageID: "fe-play", state: "normal")
    #expect(direct.state == "dealt")
    let fresh = L20Session(pageID: "fe-play", state: "pack")
    #expect(fresh.state == "pack")
}

@MainActor @Test func huntProgressBelongsToTheSelectedCity() async throws {
    let model = L19Session(pageID: "xmas-hunt", state: "hunting", cityID: "hk")
    #expect(model.city?.id == "hk")
    model.arriveTree()
    model.arriveTree()
    for _ in 0..<60 where model.busy {
        try await Task.sleep(for: .milliseconds(50))
    }
    #expect(model.xmasGot == 1)
    model.xmasCityID = "sh"
    #expect(model.xmasGot == 0)
    model.xmasCityID = "hk"
    #expect(model.xmasGot == 1)
    let fallback = L19Session(pageID: "xmas-hunt", state: "normal", cityID: "unknown")
    #expect(fallback.city?.id == "sh")
}

@Test func walletPlayScopeReachesThePlaySession() {
    let pushed = ["topicId": "992001", "id": "992240", "title": "外滩钟声"]
    #expect(L19RootParams.filter("play-session", pushed) == ["topicId": "992001"])
    #expect(L19RootParams.filter("play-session", ["activityId": "7", "id": "1"]) == ["activityId": "7"])
    #expect(L19RootParams.filter("theme-picker", pushed).isEmpty)
    #expect(L19RootParams.filter("play-nav", ["tn": "team", "topicId": "1"]) == ["tn": "team"])
}

/// links-1226c: 查看徽章墙 after a check-in hands over the code of the new badge, only in the form of a server code.
@Test func theBadgeWallGetsOnlyABadgeCode() {
    let wall = "p3-badge-wall"
    #expect(L05RootParams.filter(wall, ["badgeCode": "ROAM_POI_12", "id": "3"]) == ["badgeCode": "ROAM_POI_12"])
    for bad in ["", "a b", "x/y", "徽章", String(repeating: "A", count: 65)] {
        #expect(L05RootParams.filter(wall, ["badgeCode": bad]).isEmpty)
    }
    #expect(L05RootParams.filter(wall, [:]).isEmpty)
    #expect(L05RootParams.filter("p3-stamp-album", ["badgeCode": "ROAM_POI_12"]).isEmpty)
}

/// journey-ways-in-1224: the live play page reads only its scope. `registrationId` (plain digits) comes along with a
/// scope for the finish page's 查看成绩 and never opens a play alone. games-1226: `inviteCode` comes along only with a
/// topic's play (`NotificationTapPage.playSessionReadsInvite` is on), never with an activity's or alone.
@Test func playSessionTakesARegistrationAndAnInviteOnlyWithTheirScope() {
    let pushed = ["activityId": "9", "topicId": "4", "registrationId": "77", "inviteCode": "ab-12"]
    #expect(L19RootParams.filter("play-session", pushed) == ["activityId": "9", "topicId": "4", "registrationId": "77"])
    #expect(L19RootParams.filter("play-session", ["activityId": "9", "registrationId": "07x"]) == ["activityId": "9"])
    #expect(L19RootParams.filter("play-session", ["registrationId": "77"]).isEmpty)
    #expect(L19FinishRecordView.reportParams(["activityId": "9", "registrationId": "77", "title": "x"])
        == ["activityId": "9", "registrationId": "77"])
    #expect(L19RootParams.filter("play-session", ["inviteCode": "ab-12"]).isEmpty)
    #expect(L19RootParams.filter("play-session", ["topicId": "4", "inviteCode": "ab-12"]) == ["topicId": "4", "inviteCode": "ab-12"])
    #expect(L19RootParams.filter("theme-picker", ["topicId": "4", "inviteCode": "ab-12"]).isEmpty)
}

/// std-roam-1223: a place opened from search, the passport or a topic keeps its node id; a walk's 查看本次记录 keeps
/// the record id. Nothing else crosses into the roam and passport lanes.
@Test func roamPagesKeepTheirOwnSelection() {
    let pushed = ["id": "42", "name": "河畔咖啡"]
    #expect(L03RootParams.filter("poi-detail", pushed) == ["id": "42"])
    #expect(L03RootParams.filter("poi-detail", ["poiId": "7", "name": "x"]) == ["poiId": "7"])
    // std-poi-parts-1224: a shop id from search rows crosses too; the page lets `id` / `poiId` win.
    #expect(L03RootParams.filter("poi-detail", ["merchantId": "12", "name": "x"]) == ["merchantId": "12"])
    #expect(L03RootParams.filter("roam-start", pushed) == ["id": "42"])
    #expect(L03RootParams.filter("official-route", pushed) == ["id": "42"])
    #expect(L03RootParams.filter("roam-map", pushed).isEmpty)
    #expect(L04RootParams.filter("roam-record", ["ts": "server:9001", "id": "1"]) == ["ts": "server:9001"])
    #expect(L04RootParams.filter("citynode-code", ["poiId": "3", "id": "1"]) == ["poiId": "3"])
    #expect(L04RootParams.filter("roam-passport", ["ts": "1"]).isEmpty)
    // params-1226: the stamp written after a place challenge carries that place.
    #expect(L04RootParams.filter("city-stamp", ["kind": "sign", "place": "河畔咖啡", "id": "1"]) == ["kind": "sign", "place": "河畔咖啡"])
}

/// std-poi-detail-1223: the place page's challenge card opens poi-challenge with the node; play-merchant keeps its id.
/// No other key reaches the play lane.
@Test func placeChallengeKeepsItsNode() {
    #expect(L20RootParams.filter("poi-challenge", ["poiId": "42", "id": "1", "name": "河畔咖啡"]) == ["poiId": "42"])
    #expect(L20RootParams.filter("play-merchant", ["id": "7", "poiId": "42"]) == ["id": "7"])
    #expect(L20RootParams.filter("play-circle", ["poiId": "42", "id": "1"]).isEmpty)
    #expect(L20RootParams.filter("poi-challenge", [:]).isEmpty)
}

/// free-explore keeps the play's scope (旅程手记) and the node (入场码), and nothing else.
@Test func freeExploreKeepsItsScopeAndNode() {
    let pushed = ["activityId": "11", "topicId": "22", "registrationId": "33", "poiId": "44",
                  "id": "1", "inviteCode": "x", "name": "河畔咖啡"]
    #expect(L20RootParams.filter("free-explore", pushed) == ["activityId": "11", "topicId": "22", "registrationId": "33", "poiId": "44"])
    #expect(L20RootParams.filter("free-explore", ["topicId": "22"]) == ["topicId": "22"])
    #expect(L20RootParams.filter("free-explore", ["id": "1"]).isEmpty)
    // fe-play is not widened.
    #expect(L20RootParams.filter("fe-play", pushed).isEmpty)
}

/// A place card opened from another area gets every key of `PlaceCardPlace.Key`, and nothing else.
@Test func placeCardKeepsExactlyItsPlaceKeys() {
    let keys = ["name", "sub", "lat", "lng", "addr", "phone", "open", "photo", "meet", "tz", "poi", "fav", "roam"]
    var pushed: [String: String] = [:]
    for (index, key) in keys.enumerated() { pushed[key] = "v\(index)" }
    pushed["id"] = "1"
    pushed["unknown"] = "x"
    let passed = L03RootParams.filter("place-card", pushed)
    #expect(Set(passed.keys) == Set(keys))
    #expect(passed["lat"] == pushed["lat"])
    #expect(passed["unknown"] == nil)
    #expect(passed["id"] == nil)
}

@Test func homeOrderCardReachesTheOrderDetail() {
    let pushed = ["id": "992240", "title": "外滩钟声"]
    #expect(L13RootParams.filter("order-detail", pushed) == ["id": "992240"])
    #expect(L13RootParams.filter("refund", pushed) == ["id": "992240"])
    #expect(L13RootParams.filter("ticket-detail", pushed) == ["id": "992240"])
    #expect(L13RootParams.filter("order-list", pushed).isEmpty)
}

/// links-native-1224: a link's `focusId` reaches 票夹 (L13TicketWalletView turns to that ticket); nothing else does.
@Test func ticketWalletLinkKeepsOnlyItsFocus() {
    let pushed = ["focusId": "41", "id": "992240", "topicId": "7", "arrive": "1"]
    #expect(L13RootParams.filter("ticket-wallet", pushed) == ["focusId": "41"])
    #expect(L13RootParams.filter("ticket-wallet", ["id": "992240"]).isEmpty)
    #expect(L13RootParams.filter("ticket-detail", pushed) == ["id": "992240"])
}

/// params-1226: 本场名册 keeps the date line of its session; every other office page keeps ids only. Made-up values.
@Test func rosterKeepsTheDateOfItsSession() {
    let pushed = ["clubId": "7", "activityId": "41", "when": "12月26日 19:30", "name": "x"]
    #expect(L09RootParams.filter("club-event-ops", pushed) == ["clubId": "7", "activityId": "41", "when": "12月26日 19:30"])
    #expect(L09RootParams.filter("club-customers", pushed) == ["clubId": "7", "activityId": "41"])
    #expect(L09RootParams.filter("club-event-ops", ["clubId": "c1"]).isEmpty)
}

/// params-1226: 去申请 on an order opens the form with that order; an invoice link opens that invoice. Made-up ids.
@Test func invoicePagesKeepTheirOrderAndInvoice() {
    let pushed = ["id": "8797", "order": "41", "title": "x"]
    #expect(L14RootParams.filter("invoice-apply", pushed) == ["order": "41"])
    #expect(L14RootParams.filter("invoice-detail", pushed) == ["id": "8797"])
    #expect(L14RootParams.filter("invoice-list", pushed).isEmpty)
    #expect(L14RootParams.filter("withdraw-apply", pushed).isEmpty)
}

/// params-1226: 定价 keeps the theme it was opened for; no other key crosses. Made-up values.
@Test func pricingKeepsItsTheme() {
    #expect(L18RootParams.filter("topic-pricing", ["id": "41", "name": "x"]) == ["id": "41"])
    #expect(L18RootParams.filter("topic-pricing", ["topicId": "41"]) == ["topicId": "41"])
    #expect(L18RootParams.filter("publish-map", ["id": "41"]).isEmpty)
}

/// links-next-1224: a team code reaches team-join and my-teams (both look the invitation up); the two 项目 console pages
/// keep their topic id (#935); nothing else but a team's own id crosses into L10. Made-up values.
@Test func teamPagesKeepOnlyTheirCodeAndTeam() {
    let pushed = ["code": "AB23CD", "tab": "recruit", "teamId": "7", "topicId": "8", "ownerId": "9"]
    #expect(L10RootParams.filter("team-join", pushed) == ["code": "AB23CD"])
    #expect(L10RootParams.filter("my-teams", pushed) == ["code": "AB23CD"])
    #expect(L10RootParams.filter("club-topic-detail", pushed) == ["topicId": "8"])
    #expect(L10RootParams.filter("club-topic-story", pushed) == ["topicId": "8"])
    // params-1226: a team row of another lane names its team; 创建队伍 keeps the size and visibility it was opened with.
    #expect(L10RootParams.filter("team-detail", pushed) == ["teamId": "7"])
    #expect(L10RootParams.filter("team-create", pushed).isEmpty)
    #expect(L10RootParams.filter("team-create", ["size": "3", "inviteOnly": "1", "order": "o1"]) == ["size": "3", "inviteOnly": "1"])
    #expect(L10RootParams.filter("pickup-teams", pushed).isEmpty)
    #expect(L10RootParams.filter("team-join", ["tab": "recruit"]).isEmpty)
}

@MainActor @Test func backAtAPushedRootLeavesThroughThePushingLane() {
    let model = L19Session(pageID: "play-session", state: "missing-param", params: ["topicId": "992001"])
    var left = 0
    model.leave = { left += 1 }
    model.back()
    #expect(left == 1)
    #expect(model.pageID == "play-session")
}

@MainActor @Test func anInLaneStepIsAPushWithItsOwnSession() {
    let picker = L19Session(pageID: "theme-picker", state: "normal")
    picker.themeIndex = 2
    picker.go("monopoly")
    picker.go("order-list")
    #expect(picker.pageID == "theme-picker")
    #expect(picker.pushes.map(\.pageID) == ["monopoly", "order-list"])
    let game = picker.child(picker.pushes[0])
    #expect(game.pageID == "monopoly")
    #expect(game.themeIndex == 2)
    #expect(game.pushes.isEmpty)
    picker.pop(picker.pushes[0])
    #expect(picker.pushes.isEmpty)
}
